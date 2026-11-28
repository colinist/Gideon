# Messaging Integration Playbook

Unified messaging archive (WhatsApp, Google Messages SMS + RCS) via self-hosted Matrix bridges -> Postgres, bge-m3 semantic search, Whisper voice-note transcription on Gideon_AI (M5 Max), cross-domain joins via `ai.thecol.in`. Companion to `architecture/`, `pipelines/receipts.md`.

**Status:** Spec ready. Builds in SoT Phase 6 (M1-M9 are its sub-phases). Deploys after receipt playbook Phase D (Postgres + Metabase) is live (shares Postgres on colinade). Voice-note transcription (M5) needs Gideon_AI (M5 Max) delivered; until then the queue holds (see `architecture/03b-gideon-ai-stack.md` §3b).

**Privacy:** class S2 (`architecture/07-data-governance-privacy.md` §7.1), strictest: never external, excluded from Sheets sync, Tailscale + CF Access only, encrypted at rest, "sensitive scope" in MCP wrapper (§12).

## Table of contents

1 Architecture overview · 2 Why Matrix + mautrix bridges · 3 Data model · 4 M1 Synapse · 5 M2 WhatsApp · 6 M3 Google Messages · 7 M4 n8n extractor · 8 M5 Voice notes · 9 M6 Identity graph · 10 M7 MCP wrapper · 11 M8 Cross-domain queries · 12 M9 Privacy · 13 What works, what's fragile · 14 Deployment order

## 1. Architecture overview

```
   Pixel 10 Pro Fold (your phone, source of truth)
     - WhatsApp app (Multi-device mode) -> linked device -> mautrix-whatsapp on colinade
     - Google Messages app -> Messages-for-Web QR pair -> mautrix-gmessages on colinade
   colinade (Docker stack):
     Synapse (Matrix homeserver) <- appservice protocol <- mautrix-whatsapp + mautrix-gmessages
       -> each conversation = one Matrix room; each message = one Matrix event
   n8n on colinade: Client-Server API /sync subscriber loop; per new event parse
     platform/direction/counterparty/body/media, branch:
       - Text -> bge-m3 embed -> INSERT messages
       - Image -> save to Paperless or /mnt/storage/media
       - Voice -> enqueue transcription_queue (Gideon_AI consumes)
       - Video/doc -> save to media store
   Postgres on colinade (same instance as receipts):
     messages, contacts, message_attachments, transcription_queue
     + shared: receipts, transactions, biometric_daily — all joinable
   Gideon_AI (M5 Max) serves transcription_queue jobs dispatched from colinade:
     Whisper (large-v3) -> transcribe ->
     write back message_attachments.transcript + bge-m3 embed via Gideon_AI inference endpoint
   MCP wrapper (mcp-messages.thecol.in), Tailscale-only or CF Access single-user
     -> ai.thecol.in / Claude Desktop
   "What did Sarah say about the Tahoe trip?" / "Voice notes mentioning the homelab build" /
   "When did I last talk to mom?" / "Did anyone text me on the day I bought that $312 thing?"
```

- **Added:** Synapse, mautrix-whatsapp, mautrix-gmessages (Docker); DBs `synapse`, `mautrix_whatsapp`, `mautrix_gmessages`; `receipts` tables `messages`, `contacts`, `message_attachments`, `transcription_queue`; n8n workflows (sync subscriber, dispatcher); Whisper on Gideon_AI; `chat.thecol.in` (Tailscale-only, never CF).
- **Reused:** Postgres, bge-m3, Paperless-ngx, Cloudflare Workers, Tailscale, ntfy, Vaultwarden (tokens), Restic.
- **Not used:** Beeper/Texts.com/commercial aggregators; Synapse federation DISABLED; no CF Tunnel for Matrix.

## 2. Why Matrix + mautrix bridges

- Puppeting bridges log into real accounts via official multi-device protocols (WhatsApp Web, Messages-for-Web): conversation -> room, message -> event; Synapse stores in Postgres; n8n reads via Client-Server API.
- Self-hosted (Beeper = SaaS of these); maintained (Tulir/mau.fi, bridgev2 stable since 2024); extensible (iMessage needs Mac relay; Signal exists). Passive mirror, not federated.
- Caveats: WhatsApp ToS prohibits non-official clients (detection risk low, nonzero: stable IP, no mass-messaging, behave normally). Google Messages needs phone online. Groups noisy. Encrypted chats stored decrypted in Postgres (disk-encrypted).

## 3. Data model

### Postgres databases (3 new + extension to existing)

"Shared Postgres instance is fine, shared database is NOT": existing instance, separate DBs `synapse` (collation `C`, template0), `mautrix_whatsapp`, `mautrix_gmessages`, all `OWNER receipts`; created in §4 M1.2. Synapse/bridge-managed: don't touch.

### Application-level tables (in the `receipts` database)

```sql
CREATE TABLE contacts (
    id              SERIAL PRIMARY KEY,
    canonical_name  TEXT NOT NULL,
    short_name      TEXT,
    relationship    TEXT,                    -- 'family','close_friend','friend','colleague','acquaintance','business'
    notes           TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX idx_contacts_name_trgm ON contacts USING GIN (canonical_name gin_trgm_ops);

CREATE TABLE contact_handles (
    id              SERIAL PRIMARY KEY,
    contact_id      INT NOT NULL REFERENCES contacts(id) ON DELETE CASCADE,
    handle_type     TEXT NOT NULL CHECK (handle_type IN
                    ('phone','whatsapp_jid','matrix_user_id','email','venmo_handle','other')),
    handle          TEXT NOT NULL,           -- '+14155551234', 'sarah@...', etc
    is_primary      BOOLEAN DEFAULT FALSE,
    UNIQUE (handle_type, handle)
);
CREATE INDEX idx_handles_handle ON contact_handles(handle);

CREATE TABLE messages (
    id              BIGSERIAL PRIMARY KEY,
    matrix_event_id TEXT NOT NULL UNIQUE,    -- dedup key
    matrix_room_id  TEXT NOT NULL,
    platform        TEXT NOT NULL CHECK (platform IN ('whatsapp','gmessages_sms','gmessages_rcs')),
    sent_at         TIMESTAMPTZ NOT NULL,
    received_at     TIMESTAMPTZ DEFAULT NOW(),
    direction       TEXT NOT NULL CHECK (direction IN ('incoming','outgoing')),
    sender_handle   TEXT NOT NULL,           -- raw handle (phone, JID)
    sender_contact_id INT REFERENCES contacts(id),  -- resolved via contact_handles
    chat_id         TEXT NOT NULL,           -- groups conversations across messages
    chat_name       TEXT,                    -- display name (group name or DM partner)
    is_group        BOOLEAN DEFAULT FALSE,
    group_member_count INT,
    body            TEXT,                    -- text; NULL for media-only messages
    body_embedding  vector(1024),
    has_attachment  BOOLEAN DEFAULT FALSE,
    reply_to_event_id TEXT,
    edited          BOOLEAN DEFAULT FALSE,
    metadata        JSONB,                   -- platform-specific extras
    keep            BOOLEAN NOT NULL DEFAULT FALSE,
    indexed_at      TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX idx_messages_sent ON messages(sent_at DESC);
CREATE INDEX idx_messages_chat ON messages(chat_id, sent_at DESC);
CREATE INDEX idx_messages_sender ON messages(sender_contact_id) WHERE sender_contact_id IS NOT NULL;
CREATE INDEX idx_messages_platform ON messages(platform);
CREATE INDEX idx_messages_body_trgm ON messages USING GIN (body gin_trgm_ops);
CREATE INDEX idx_messages_body_embedding ON messages USING ivfflat (body_embedding vector_cosine_ops);

CREATE TABLE room_retention_policy (matrix_room_id TEXT PRIMARY KEY, ttl_days INT NOT NULL CHECK (ttl_days IN (90,365)), updated_at TIMESTAMPTZ DEFAULT NOW());

CREATE TABLE message_attachments (
    id              SERIAL PRIMARY KEY,
    message_id      BIGINT NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
    attachment_type TEXT NOT NULL CHECK (attachment_type IN
                    ('image','audio','video','document','sticker','location')),
    mime_type       TEXT,
    file_size_bytes BIGINT,
    local_path      TEXT,                    -- e.g. 'media/messages/2026/05/abc123.jpg'
    paperless_doc_id INT,                    -- if image was sent to Paperless
    transcript      TEXT,
    transcript_embedding vector(1024),
    transcript_lang TEXT,
    transcript_confidence NUMERIC(3,2),
    description     TEXT,                    -- AI-generated alt text (optional, via local VLM only; never Anthropic)
    description_embedding vector(1024),
    metadata        JSONB,
    keep            BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX idx_attachments_message ON message_attachments(message_id);
CREATE INDEX idx_attachments_type ON message_attachments(attachment_type);
CREATE INDEX idx_attachments_transcript_trgm ON message_attachments
    USING GIN (transcript gin_trgm_ops) WHERE transcript IS NOT NULL;

CREATE TABLE transcription_queue (
    id              SERIAL PRIMARY KEY,
    attachment_id   INT NOT NULL REFERENCES message_attachments(id) ON DELETE CASCADE,
    status          TEXT NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending','processing','done','failed')),
    queued_at       TIMESTAMPTZ DEFAULT NOW(),
    started_at      TIMESTAMPTZ,
    completed_at    TIMESTAMPTZ,
    error           TEXT,
    retry_count     INT DEFAULT 0
);
CREATE INDEX idx_queue_status ON transcription_queue(status, queued_at);

CREATE TABLE group_filter_rules (
    chat_id         TEXT PRIMARY KEY,
    chat_name       TEXT,
    filter_mode     TEXT NOT NULL DEFAULT 'index' CHECK (filter_mode IN
                    ('index','metadata_only','skip')),
    notes           TEXT,
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);
```

- bge-m3 = 1024-dim; `pgvector` required. `messages` derived (Synapse DB = canonical log).
- `contacts` + `contact_handles` = join key across homelab (Venmo handle = WhatsApp JID = phone, same `contact_id`).
- Per-room filter: `index` DMs, `metadata_only` groups, `skip` noisy rooms.

## 4. Phase M1 — Synapse homeserver

### M1.1 Subdomain + DNS

Cloudflare DNS: `chat.thecol.in A <Tailscale IP of colinade>` (Proxy: OFF). Tailscale-only; never CF-proxied.

### M1.2 Postgres preparation

```bash
docker exec -it postgres-receipts psql -U postgres <<'EOF'
CREATE DATABASE synapse TEMPLATE template0 LC_COLLATE 'C' LC_CTYPE 'C' ENCODING 'UTF8' OWNER receipts;
CREATE DATABASE mautrix_whatsapp OWNER receipts;
CREATE DATABASE mautrix_gmessages OWNER receipts;
\c receipts
CREATE EXTENSION IF NOT EXISTS vector;
EOF
```

### M1.3 Synapse Docker stack

```yaml
services:
  synapse:
    image: matrixdotorg/synapse:<PINNED_VERSION>
    container_name: synapse
    restart: unless-stopped
    environment:
      SYNAPSE_SERVER_NAME: chat.thecol.in
      SYNAPSE_REPORT_STATS: "no"
    volumes:
      - /opt/homelab/data/synapse:/data
    ports:
      - "127.0.0.1:8008:8008"   # localhost only
    depends_on:
      - postgres-receipts
    networks:
      - homelab
    healthcheck:
      test: ["CMD", "curl", "-fSs", "http://localhost:8008/health"]
      interval: 30s
      timeout: 5s
```

Generate config: `docker run -it --rm -v /opt/homelab/data/synapse:/data -e SYNAPSE_SERVER_NAME=chat.thecol.in -e SYNAPSE_REPORT_STATS=no matrixdotorg/synapse:<PINNED_VERSION> generate`.

### M1.4 Lock down homeserver.yaml

Federation disabled (`federation_domain_whitelist: []`), Postgres on same Docker network, `enable_registration: false`, listener 8008 (client+federation resources), `allow_public_rooms_over_federation: false`, `url_preview_enabled: false`, appservice registration files for both bridges, E2EE experimental features (`msc3202_*`), reduced logging.

### M1.5 Create admin user

```bash
docker exec -it synapse register_new_matrix_user -c /data/homeserver.yaml -u colin -a http://localhost:8008
```

Password + admin token (`POST /_matrix/client/r0/login`) to Vaultwarden (n8n + MCP wrapper use it).

### M1.6 First-run Element client (optional but recommended)

Element -> homeserver `https://chat.thecol.in` (Caddy on colinade bound to the Tailscale address only, reverse_proxy 127.0.0.1:8008; Synapse port stays localhost-bound), login `@colin:chat.thecol.in`; for debugging.

## 5. Phase M2 — WhatsApp bridge

Deploy `dock.mau.dev/mautrix/whatsapp:<PINNED_VERSION>` (`/opt/homelab/data/mautrix-whatsapp:/data`). Run once to generate config; edit `config.yaml`: homeserver `http://synapse:8008` domain `chat.thecol.in`; appservice `mautrix-whatsapp:29318`; database `postgresql://receipts:<pw>@postgres-receipts/mautrix_whatsapp`; `username_template: whatsapp_{{.}}`; encryption allow+default (stored decrypted); permissions `'@colin:chat.thecol.in': admin`, `'*': relay`; `initial_chat_sync_count: 50`, `history_sync.request_full_sync: true`, `max_initial_conversations: 100`.

Generate registration (`-g`), copy to Synapse data dir as `mautrix-whatsapp-registration.yaml`, `docker compose restart synapse`, start bridge. Element: chat `@whatsappbot:chat.thecol.in`, `login`, scan QR (WhatsApp -> Settings -> Linked Devices -> Link a Device). Backfills 50 convos x 100 msgs (`!wa backfill` for more). Verify portal rooms appear with correct names; new messages arrive in seconds.

## 6. Phase M3 — Google Messages bridge

Same way: `dock.mau.dev/mautrix/gmessages:<PINNED_VERSION>`, database `mautrix_gmessages`, bot `gmessagesbot`. In Element chat `@gmessagesbot:chat.thecol.in`, `login`, scan QR (Google Messages -> Device pairing). SMS + RCS mirror; n8n sets `platform = 'gmessages_sms'` vs `'gmessages_rcs'` from bridge metadata.

**Phone-online dependency:** syncs only while phone online + Messages-for-Web active; offline -> queues until reconnect. Connection occasionally stops silently -> re-pair (logout + new QR), ~every 2-3 months (~4-6x/year). n8n detects "no new gmessages events in 24h despite phone activity" -> ntfy.

## 7. Phase M4 — n8n message extractor -> Postgres

Use long-polling `/sync` (Option 1; 1-3s delay, no Synapse config changes), not appservice (lower latency, more complex).

**Workflow:** Cron 5s -> `GET /_matrix/client/r0/sync?since={last_token}&timeout=30000` (Bearer admin_token) -> save `next_batch` -> iterate `rooms.join.{room_id}.timeline.events` -> keep `m.room.message` (skip own old) -> `group_filter_rules` lookup by `chat_id` (skip/metadata_only/index) -> platform from room metadata -> resolve sender (strip `@whatsapp_14155551234:...` -> `14155551234` -> `contact_handles` -> contact_id; stub contact if none) -> by msgtype:
- `m.text`: bge-m3 embed, INSERT messages
- `m.image`: download `/_matrix/media/r0/download/...` to `/mnt/storage/media/messages/{year}/{month}/{hash}.{ext}`, INSERT + attachment, optionally -> Paperless if receipt-like
- `m.audio`: download `.ogg`, INSERT + attachment, INSERT transcription_queue pending, ntfy "voice note queued"
- `m.video`/`m.file`: download, INSERT
- ON CONFLICT (matrix_event_id) DO NOTHING.

**Embedding:** `POST http://gideon-ai:<port>/<path per architecture/03b-gideon-ai-stack.md>` with model bge-m3 (Gideon_AI inference endpoint over LAN/tailnet; runtime TBD, `architecture/03b-gideon-ai-stack.md` §3b) -> 1024-dim, cast `vector(1024)`; `metadata_only` skips it.

**One-way only** (WhatsApp/Gmessages -> Matrix -> Postgres); no "reply via AI brain" (ban risk; Element can send). AI drafts copy-pasted into real apps: zero ToS risk.

**Backfill:** after bridge initial backfill, one-time n8n workflow walks all rooms (`/messages?from=START&dir=b`) to a cutoff date via same parser.

## 8. Phase M5 — Voice note transcription (Whisper on Gideon_AI)

Whisper-large-v3 runs on Gideon_AI (M5 Max, unified memory) alongside bge-m3 and Qwen 3.8 Flash (`architecture/03b-gideon-ai-stack.md` §3b). Gideon_Beast has no AI duties and is not involved.

Whisper-large-v3 served on Gideon_AI (runtime per `architecture/03b-gideon-ai-stack.md` §3b). Dispatcher (n8n on colinade, cron 60s): `SELECT * FROM transcription_queue WHERE status='pending' ORDER BY queued_at LIMIT 5` -> Gideon_AI reachable? (down -> skip, retry in 1h) -> per attachment: mark processing -> send `/mnt/storage/media/messages/{path}` (read-only) to the Gideon_AI Whisper endpoint -> parse text/language/segments/confidence -> UPDATE message_attachments (transcript, lang, avg confidence) -> embedding via Gideon_AI -> UPDATE transcript_embedding -> mark done -> ntfy "voice note transcribed: {first 100 chars}".

- **Gideon_AI unreachable:** fail closed; jobs stay `pending` and drain on reconnect. No cloud fallback, no smaller-model fallback on another machine.
- **Before M5 Max delivery:** transcription waits (queue holds). Any colinade stopgap is an open question (`architecture/15-open-questions.md`).

## 9. Phase M6 — Counterparty identity graph

- **Dedup:** one person, many handles (WhatsApp/SMS phone, iMessage, Venmo `@sarah-chen`, email) unified via `contacts` + `contact_handles`.
- **Population:** (1) phone contacts via DAVx5/vCard export -> n8n (FN -> canonical_name; TEL -> phone handles E.164). (2) Any sender_handle without contact_id creates stub contact + handle; manual cleanup (merge stubs, canonical names, Venmo/email handles) ~30 min one-time + 5 min/month.
- **AI merging:** "Suggest contact merges" (similar display names across stubs); "Find contacts mentioned in receipts" (join `receipts.counterparty` Venmo with `contacts.canonical_name`). After 1-2 months the graph is largely accurate.
- **Relationship field** (manual, ~30 min one-time): "When did I last hear from family?", "Close friends not talked to in 30 days", "Business contacts active this quarter".

## 10. Phase M7 — MCP wrapper extension

**Decision: separate `mcp-messages.thecol.in` wrapper** (stricter privacy posture; one extra tool entry is no real cost).

### M7.2 / M7.4 Cloudflare Worker + sensitive scope + lockdown

```typescript
// mcp-messages worker enforces base auth + sensitive scope
export default {
  async fetch(request, env) {
    const claims = await verifyAccessJWT(request, env);
    if (claims.email !== 'colin@thecol.in') return new Response('forbidden', { status: 403 });
    if (!claims.scopes?.includes('messages:read')) return new Response('messages:read scope required', { status: 403 });
    if (await env.LOCKDOWN_KV.get('lockdown') === '1') return new Response('lockdown active', { status: 503 });
    if (!(await checkPerCallGrant(request, env))) return new Response('per-call grant required (§7.10)', { status: 403 }); // S3 MCPs plus mcp-messages
    return handleMCP(request, env);
  }
};
```

Tailnet devices auto-grant `messages:read` (scope auto-granted; each tool call needs a §7.10 grant; mcp-messages is grant-required although data class is S2); work laptop default-denies (upgrade via `scope-grant.thecol.in` from a Tailnet device). Guards against shared-screen disclosure.

### M7.3 MCP tools

`search_messages` (keyword + bge-m3 semantic, counterparty/platform/date filters, include_groups, include_attachments), `recent_messages`, `last_contact`, `conversation_summary`, `communication_stats`, `people_overdue` (personal-CRM nudges), `find_attachment`, `voice_note_transcripts`, `person_profile`.

### M7.4.1 Data-class tagging for LiteLLM routing (per §7.2)

Every `mcp-messages` result carries `x-data-class: S2`; LiteLLM pre-routing hook pins any conversation touching S2 to local Qwen 3.8 Flash on Gideon_AI (no Anthropic cloud escalation regardless of complexity).

```typescript
function tagDataClass(response: Response): Response {
  const newHeaders = new Headers(response.headers);
  newHeaders.set('x-data-class', 'S2');
  return new Response(response.body, { status: response.status, headers: newHeaders });
}
```

```python
# LiteLLM pre_call_hook (Python config)
async def pre_call_hook(user_api_key_dict, cache, data, call_type):
    msgs = data.get("messages", [])
    tainted = any(
        m.get("role") == "tool" and "x-data-class" in (m.get("metadata") or {})
        and m["metadata"]["x-data-class"] in ("S2", "S3")
        for m in msgs
    )
    if tainted:
        data["model"] = "<gideon-ai Qwen 3.8 Flash alias per architecture/03b-gideon-ai-stack.md §3b>"  # Pin to local (Gideon_AI endpoint; fail closed if unreachable)
        await log_audit(user_api_key_dict, "routing_pinned_local", "S2_taint")
    return data
```

## 11. Phase M8 — Cross-domain queries (the magic)

```sql
-- M8.1 Messages x Transactions: "Did anyone text me on the day I bought that $312 thing?"
SELECT t.transaction_date, t.merchant_clean, t.amount, m.sent_at, c.canonical_name AS sender, m.body
FROM transactions t
LEFT JOIN messages m ON m.sent_at::date = t.transaction_date AND m.direction = 'incoming'
LEFT JOIN contacts c ON c.id = m.sender_contact_id
WHERE t.amount = 312.50 ORDER BY m.sent_at;

-- Sarah's Venmo payments + the WhatsApp messages around them
SELECT r.transaction_date, r.amount, r.metadata->>'note' AS venmo_note, m.sent_at, m.body AS message_around_payment
FROM receipts r
LEFT JOIN contact_handles ch_v ON ch_v.handle_type = 'venmo_handle' AND ch_v.handle = r.counterparty_handle
LEFT JOIN messages m ON m.sender_contact_id = ch_v.contact_id
     AND m.sent_at BETWEEN r.transaction_date - INTERVAL '2 hours' AND r.transaction_date + INTERVAL '2 hours'
WHERE r.vendor = 'Venmo' AND ch_v.contact_id = (SELECT id FROM contacts WHERE canonical_name = 'Sarah Chen')
ORDER BY r.transaction_date DESC;

-- M8.2 Messages x Travel: "What were people saying during the Berlin trip?"
SELECT m.sent_at, c.canonical_name AS sender, m.platform, m.body
FROM messages m JOIN contacts c ON c.id = m.sender_contact_id
WHERE m.sent_at BETWEEN '2024-11-04' AND '2024-11-18'
  AND m.direction = 'incoming' AND m.is_group = false
ORDER BY m.sent_at;

-- M8.3 Messages x Biometrics: "Did sleep correlate with high-volume texting days?"
SELECT s.sleep_date, s.duration_min, COUNT(m.id) AS messages_sent_that_day
FROM v_biometric_sleep_by_date s
LEFT JOIN messages m ON m.sent_at::date = s.sleep_date AND m.direction = 'outgoing'
GROUP BY s.sleep_date, s.duration_min ORDER BY s.sleep_date DESC LIMIT 90;

-- M8.4 Messages x People (personal CRM): "Close contacts I haven't messaged in 30+ days"
SELECT c.canonical_name, c.relationship, MAX(m.sent_at) AS last_contact, NOW() - MAX(m.sent_at) AS time_since
FROM contacts c
LEFT JOIN messages m ON m.sender_contact_id = c.id OR
     (m.direction = 'outgoing' AND m.matrix_room_id IN
       (SELECT DISTINCT matrix_room_id FROM messages WHERE sender_contact_id = c.id))
WHERE c.relationship IN ('family','close_friend')
GROUP BY c.id, c.canonical_name, c.relationship
HAVING MAX(m.sent_at) < NOW() - INTERVAL '30 days' OR MAX(m.sent_at) IS NULL
ORDER BY last_contact ASC NULLS FIRST;

-- M8.5 Voice note semantic search: "Voice notes mentioning the homelab build"
WITH query_embedding AS (SELECT bge_m3_embed('homelab build server room')::vector AS vec)
SELECT m.sent_at, c.canonical_name AS sender, ma.transcript, 1 - (ma.transcript_embedding <=> q.vec) AS similarity
FROM message_attachments ma
JOIN messages m ON m.id = ma.message_id
LEFT JOIN contacts c ON c.id = m.sender_contact_id
CROSS JOIN query_embedding q
WHERE ma.attachment_type = 'audio' AND ma.transcript IS NOT NULL
ORDER BY ma.transcript_embedding <=> q.vec LIMIT 10;
```

bge-m3 embed computed by n8n / MCP wrapper at query time, not Postgres. **M8.6 dashboards (Metabase):** messages/day by platform; top-20 counterparties; response latency per contact; active-hours heatmap; voice-note volume; group vs DM ratio; cross-domain panel (message volume vs sleep score / HRV / travel days).

## 12. Phase M9 — Privacy hardening

- **Network:** `chat.thecol.in` Tailscale-only (never CF Tunnel); `mcp-messages.thecol.in` CF Access single-user, MFA, 12h expiry; inter-container on homelab Docker network; Postgres/Synapse localhost-bound.
- **Encryption:** LUKS disk; Postgres inherits; Restic client-side. Matrix E2EE decrypted at Synapse for indexing (single-user tradeoff).
- **Backup (Restic):** `/opt/homelab/data/synapse/data`, both mautrix dirs, `/mnt/storage/media/messages`; Postgres dump already in scope. 30 daily / 12 monthly / 5 yearly.
- **Never syncs externally:** Google Sheets sync WHERE-excludes `messages`/`message_attachments`; XLSX exports allowlist tables (messages not on it); Open WebUI/AnythingLLM shared mode: `messages` schema invisible.
- **Right-to-delete:** stop bridges -> purge structured rows for room -> `synapse ... purge_room <room_id>` -> Restic forget+prune -> restart bridges.
- **Retention (§7.4):** `messages` indefinite (`room_retention_policy.ttl_days` per marked room, e.g. 90/365 for chatty groups); `message_attachments` inherit parent; voice transcripts + `.ogg` **2 years** (incoming and outgoing alike). Nightly n8n purge honoring `keep` flags; weekly Tier 3 digest of purges. "keep my conversation with mom" -> AI sets `keep=true`.
- **LiteLLM (§7.2):** context incl. `messages`/`message_attachments` stays on local Qwen 3.8 Flash (Gideon_AI), pinned sticky; Gideon_AI unreachable -> queue/error, never cloud; no carve-outs (§14).
- **Operational:** never log message bodies (IDs only; ntfy "voice note from {sender}"); `mcp_audit` logs tool name/query/result-count, not content; Element session hygiene.

## 13. What works, what's fragile

- **Reliable:** mautrix-whatsapp; Synapse + Postgres; /sync subscriber; bge-m3 search; Whisper-large-v3 on Gideon_AI; cross-domain joins once contacts clean.
- **Fragile:** mautrix-gmessages drift (silent stop after days/weeks; re-pair ~every 2-3 months (~4-6x/year)); phone offline = SMS gap (catches up on reconnect); contact dedup (5 min/month); WhatsApp ToS gray zone (safe in practice, not 100% policy-safe); group noise (`metadata_only` on first encounter); Whisper on accented/code-switched/low-quality audio (filter by confidence).
- **Out of scope:** iMessage (Mac relay); sending via bridge (ToS risk); real-time push to AI brain (~5s latency); Whisper while Gideon_AI unreachable (queue holds, no fallback); per-row encryption with AI-only decrypt (much bigger).

### Estimated build time

M1 2-3h; M2 1-2h; M3 1-2h; M4 4-6h (meatiest); M5 2-3h; M6 30 min + ongoing; M7 3-4h; M8 1h; M9 1-2h. **Total ~15-23h active, 3-4 weekends.** (serial, pre-multi-agent manual estimate from 2026-05-03; the Phase 6 budget in `architecture/` Phase model / §12.3 is authoritative)

### Estimated ongoing cost

**$0/month**; Whisper electricity on Gideon_AI negligible. Storage: voice notes heaviest (~1MB/min; ~50MB/year/platform).

## 14. Deployment order

1. **M1** (verify with Element before bridges). 2. **M2** (one bridge stable first; let flow a few days). Get M1+M2 running first, let WhatsApp flow a few days, confirm reliability, then add the rest. 3. **M3**. 4. **M6 parallel with M4** (vCard import). 5. **M4** (test on one low-volume DM first, expand once stable). 6. **M5** (once voice notes exist). 7. **M7** last (needs populated `messages` + `contacts`). 8. **M8**. 9. **M9** (verify throughout, formal pass at end).

*Last built: 2026-05-03. v1.0.*
