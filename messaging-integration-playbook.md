# Messaging Integration Playbook

Companion to `thecolinsourceoftruth.md` and `receipt-workflow-playbook.md`. Builds a unified messaging archive across WhatsApp, Google Messages (SMS + RCS) using self-hosted Matrix bridges, with structured ingestion into Postgres, semantic search via bge-m3, voice-note transcription via Whisper on Gideon_Beast, and cross-domain joins to your financial, travel, and biometric data through `ai.thecol.in`.

**Status:** Spec ready. Deploys after receipt playbook Phase D (Postgres + Metabase) is live, since it shares Postgres on Gideon_AI.

**Privacy note:** Messages are the most sensitive data class in the homelab. This playbook treats them with the strictest privacy posture: never exposed externally, excluded from any Google Sheets sync, gated behind Tailscale + Cloudflare Access, encrypted at rest, and isolated in a "sensitive scope" within the MCP wrapper. Class S2 per source-of-truth §7.1.

---

## Table of contents

1. Architecture overview
2. Why Matrix + mautrix bridges
3. Data model
4. Phase M1 — Synapse homeserver
5. Phase M2 — WhatsApp bridge
6. Phase M3 — Google Messages bridge
7. Phase M4 — n8n message extractor -> Postgres
8. Phase M5 — Voice note transcription (Whisper on Gideon_Beast)
9. Phase M6 — Counterparty identity graph
10. Phase M7 — MCP wrapper extension
11. Phase M8 — Cross-domain queries (the magic)
12. Phase M9 — Privacy hardening
13. What works, what's fragile
14. Build time and deployment order

---

## 1. Architecture overview

```
   Pixel 10 Pro Fold (your phone, source of truth)
     - WhatsApp app (Multi-device mode) -> linked device -> mautrix-whatsapp on Gideon_AI
     - Google Messages app -> Messages-for-Web QR pair -> mautrix-gmessages on Gideon_AI
   Gideon_AI (Docker stack):
     Synapse (Matrix homeserver) <- appservice protocol <- mautrix-whatsapp + mautrix-gmessages
       -> each conversation = one Matrix room; each message = one Matrix event
   n8n on Gideon_AI: Client-Server API /sync subscriber loop; per new event parse
     platform/direction/counterparty/body/media, branch:
       - Text -> bge-m3 embed -> INSERT messages
       - Image -> save to Paperless or /mnt/storage/media
       - Voice -> enqueue transcription_queue (Gideon_Beast consumes)
       - Video/doc -> save to media store
   Postgres on Gideon_AI (same instance as receipts):
     messages, contacts, message_attachments, transcription_queue
     + shared: receipts, transactions, biometric_daily — all joinable
   Gideon_Beast (Bazzite) when awake polls transcription_queue:
     Whisper (large-v3) via faster-whisper on RTX 3080 -> transcribe ->
     write back message_attachments.transcript + bge-m3 embed via Gideon_AI API
   MCP wrapper (mcp-messages.thecol.in), Tailscale-only or CF Access single-user
     -> ai.thecol.in / Claude Desktop
   "What did Sarah say about the Tahoe trip?" / "Voice notes mentioning the homelab build" /
   "When did I last talk to mom?" / "Did anyone text me on the day I bought that $312 thing?"
```

**Components added:** Synapse (Docker), mautrix-whatsapp, mautrix-gmessages, 3 new Postgres databases (`synapse`, `mautrix_whatsapp`, `mautrix_gmessages`), new tables in `receipts` DB (`messages`, `contacts`, `message_attachments`, `transcription_queue`), n8n workflows (sync subscriber, transcription dispatcher), Whisper container on Gideon_Beast, subdomain `chat.thecol.in` (Tailscale-only, never CF).

**Reused:** Postgres, bge-m3 embeddings, Paperless-ngx, Cloudflare Workers, Tailscale, ntfy, Vaultwarden (tokens), Restic.

**Explicit non-dependencies:** No Beeper/Texts.com/commercial aggregators. Synapse federation DISABLED. No CF Tunnel exposure for the Matrix server.

---

## 2. Why Matrix + mautrix bridges

mautrix bridges are "puppeting" bridges — they log into your real WhatsApp/Google Messages account via the official multi-device protocols (WhatsApp Web, Messages-for-Web) and mirror every message into Matrix rooms. Each conversation -> a room; each message -> an event. Synapse stores them in Postgres; n8n subscribes via the Client-Server API and writes structured `messages` rows.

**Why right:** self-hosted (no SaaS; Beeper is the SaaS productization of these same bridges); maintained (Tulir/mau.fi, bridgev2 stable since 2024); Postgres-backed; Matrix as a queryable layer; extensible (iMessage requires a Mac relay; Signal exists).

**Not:** a WhatsApp/Google Messages replacement (you still use the apps; Matrix is a passive mirror); iMessage-compatible without a Mac; federated (Synapse runs with federation disabled — your private mirror).

**Honest caveats:** WhatsApp ToS prohibits non-official clients (mautrix uses the official multi-device protocol; detection risk low but nonzero — bridge from a stable IP, don't mass-message, behave normally). Google Messages requires phone presence (offline phone -> SMS/RCS queues until reconnect). Group chats are noisy (filter at ingestion, per-room). Encrypted chats: mautrix supports end-to-bridge encryption; once at Synapse it's stored decrypted in Postgres so we can index it (encrypted at rest via disk encryption; same trust model as a desktop email client).

---

## 3. Data model

### Postgres databases (3 new + extension to existing)

The mautrix project states "shared Postgres instance is fine, shared database is NOT." Use the existing instance with separate databases:

```sql
-- Run as Postgres superuser on the existing instance
CREATE DATABASE synapse OWNER receipts;
CREATE DATABASE mautrix_whatsapp OWNER receipts;
CREATE DATABASE mautrix_gmessages OWNER receipts;

-- Synapse needs specific collation (drop/recreate if you ran the above without these)
DROP DATABASE synapse;
CREATE DATABASE synapse
  TEMPLATE template0 LC_COLLATE 'C' LC_CTYPE 'C' ENCODING 'UTF8' OWNER receipts;
```

These three are managed by Synapse and the bridges — you don't touch them directly. The interesting tables live in the existing `receipts` database.

### Application-level tables (in the `receipts` database)

```sql
-- ============================================================
-- contacts: identity graph mapping handles -> canonical people
-- ============================================================
CREATE TABLE contacts (
    id              SERIAL PRIMARY KEY,
    canonical_name  TEXT NOT NULL,           -- "Sarah Chen"
    short_name      TEXT,                    -- "Sarah" (for display)
    relationship    TEXT,                    -- 'family','close_friend','friend','colleague','acquaintance','business'
    notes           TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX idx_contacts_name_trgm ON contacts USING GIN (canonical_name gin_trgm_ops);

-- ============================================================
-- contact_handles: phone numbers, JIDs, emails, all -> contact_id
-- ============================================================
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

-- ============================================================
-- messages: structured row per Matrix event we care about
-- ============================================================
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
    body_embedding  vector(1024),            -- bge-m3 embedding for semantic search
    has_attachment  BOOLEAN DEFAULT FALSE,
    reply_to_event_id TEXT,                  -- threading (Matrix event reference)
    edited          BOOLEAN DEFAULT FALSE,
    metadata        JSONB,                   -- platform-specific extras
    indexed_at      TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX idx_messages_sent ON messages(sent_at DESC);
CREATE INDEX idx_messages_chat ON messages(chat_id, sent_at DESC);
CREATE INDEX idx_messages_sender ON messages(sender_contact_id) WHERE sender_contact_id IS NOT NULL;
CREATE INDEX idx_messages_platform ON messages(platform);
CREATE INDEX idx_messages_body_trgm ON messages USING GIN (body gin_trgm_ops);
CREATE INDEX idx_messages_body_embedding ON messages USING ivfflat (body_embedding vector_cosine_ops);

-- ============================================================
-- message_attachments: media files + voice transcripts
-- ============================================================
CREATE TABLE message_attachments (
    id              SERIAL PRIMARY KEY,
    message_id      BIGINT NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
    attachment_type TEXT NOT NULL CHECK (attachment_type IN
                    ('image','audio','video','document','sticker','location')),
    mime_type       TEXT,
    file_size_bytes BIGINT,
    local_path      TEXT,                    -- e.g. 'media/messages/2026/05/abc123.jpg'
    paperless_doc_id INT,                    -- if image was sent to Paperless
    transcript      TEXT,                    -- Whisper output
    transcript_embedding vector(1024),       -- bge-m3 embedding of transcript
    transcript_lang TEXT,                    -- detected language
    transcript_confidence NUMERIC(3,2),
    description     TEXT,                    -- AI-generated alt text (optional, via Haiku)
    description_embedding vector(1024),
    metadata        JSONB,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX idx_attachments_message ON message_attachments(message_id);
CREATE INDEX idx_attachments_type ON message_attachments(attachment_type);
CREATE INDEX idx_attachments_transcript_trgm ON message_attachments
    USING GIN (transcript gin_trgm_ops) WHERE transcript IS NOT NULL;

-- ============================================================
-- transcription_queue: Gideon_Beast pulls from this when awake
-- ============================================================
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

-- ============================================================
-- group_filter_rules: skip noisy groups
-- ============================================================
CREATE TABLE group_filter_rules (
    chat_id         TEXT PRIMARY KEY,
    chat_name       TEXT,
    filter_mode     TEXT NOT NULL DEFAULT 'index' CHECK (filter_mode IN
                    ('index','metadata_only','skip')),
    notes           TEXT,
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);
```

Notes: embeddings stored on the row (bge-m3 = 1024-dim; `pgvector` required). `messages` is the analytics table (Synapse's own DB is the canonical event log; this is a derived query-optimized view). `contacts` + `contact_handles` are the join key between messaging and the rest of the homelab (a Venmo handle -> same `contact_id` as a WhatsApp JID -> as a phone number). Group filtering is per-room (default `index` for DMs, `metadata_only` for groups; mark noisy rooms `skip`).

---

## 4. Phase M1 — Synapse homeserver

### M1.1 Subdomain + DNS

Cloudflare DNS: `chat.thecol.in A <Tailscale IP of Gideon_AI>` (Proxy: OFF). Tailscale-only; never proxied through CF.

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
    image: matrixdotorg/synapse:latest
    container_name: synapse
    restart: unless-stopped
    environment:
      SYNAPSE_SERVER_NAME: chat.thecol.in
      SYNAPSE_REPORT_STATS: "no"
    volumes:
      - /mnt/local-fast/synapse:/data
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

Generate initial config: `docker run -it --rm -v /mnt/local-fast/synapse:/data -e SYNAPSE_SERVER_NAME=chat.thecol.in -e SYNAPSE_REPORT_STATS=no matrixdotorg/synapse:latest generate`.

### M1.4 Lock down homeserver.yaml

Federation disabled (`federation_domain_whitelist: []`), Postgres on the same Docker network, `enable_registration: false`, listener on 8008 (client+federation resources), `allow_public_rooms_over_federation: false`, `url_preview_enabled: false`, appservice registration files for both bridges, E2EE support experimental features (`msc3202_*`), reduced logging.

### M1.5 Create admin user

```bash
docker exec -it synapse register_new_matrix_user -c /data/homeserver.yaml -u colin -a http://localhost:8008
```

Save the password in Vaultwarden; generate an admin access token via `POST /_matrix/client/r0/login` and save it in Vaultwarden (n8n + the MCP wrapper use it).

### M1.6 First-run Element client (optional but recommended)

Element (web/Android) pointed at custom homeserver `http://chat.thecol.in:8008`, login `@colin:chat.thecol.in`. After bridges run you'll mostly query via the AI brain, but Element is useful for debugging.

---

## 5. Phase M2 — WhatsApp bridge

Deploy `dock.mau.dev/mautrix/whatsapp:latest` (Docker, `/mnt/local-fast/mautrix-whatsapp:/data`). Run once to generate config; edit `config.yaml`: homeserver `http://synapse:8008` domain `chat.thecol.in`; appservice on `mautrix-whatsapp:29318`, database `postgresql://receipts:<pw>@postgres-receipts/mautrix_whatsapp`; `username_template: whatsapp_{{.}}`; encryption allow+default (stored decrypted); permissions `'@colin:chat.thecol.in': admin`, `'*': relay`; `initial_chat_sync_count: 50`, `history_sync.request_full_sync: true`, `max_initial_conversations: 100`.

Generate appservice registration (`-g`), copy to Synapse's data dir as `mautrix-whatsapp-registration.yaml`, `docker compose restart synapse`. Start bridge; in Element start a chat with `@whatsappbot:chat.thecol.in`, type `login`, scan the QR from WhatsApp -> Settings -> Linked Devices -> Link a Device. Bridge backfills recent conversations (default last 50 convos, last 100 msgs each; `!wa backfill` for more). Verify portal rooms appear in Element with correct names and new messages arrive within seconds.

---

## 6. Phase M3 — Google Messages bridge

Deploy `dock.mau.dev/mautrix/gmessages:latest` the same way (database `mautrix_gmessages`, bot `gmessagesbot`). In Element, chat `@gmessagesbot:chat.thecol.in`, `login`, scan QR from Google Messages -> Device pairing. All SMS + RCS mirror to Matrix; bridge tags metadata so n8n sets `platform = 'gmessages_sms'` vs `'gmessages_rcs'`.

**Phone-online dependency:** this bridge only syncs while the phone is online and Messages-for-Web is active. Phone dead/offline (international flight) -> queues until reconnect. Known issue: connection occasionally stops cleanly without error -> re-pair (logout + new QR); plan ~one re-pair every 3-6 months. n8n detects via "no new gmessages events in 24h despite phone activity" -> ntfy.

---

## 7. Phase M4 — n8n message extractor -> Postgres

Turn raw Matrix events into structured `messages` rows with embeddings. Two subscription options: (1) long-polling `/sync` API (standard client approach), (2) appservice (lower latency, more complex). Use Option 1 — simpler, 1-3s delay, no Synapse config changes.

**Workflow:** Cron every 5s -> `GET /_matrix/client/r0/sync?since={last_token}&timeout=30000` (Bearer admin_token) -> save `next_batch` token -> iterate `rooms.join.{room_id}.timeline.events` -> filter to `m.room.message` (skip own old messages) -> lookup `chat_id` in `group_filter_rules` (skip/metadata_only/index) -> determine platform from room metadata -> resolve sender (strip `@whatsapp_14155551234:...` prefix -> `14155551234` -> lookup `contact_handles` -> contact_id; create stub contact if no match) -> branch by msgtype: `m.text` (bge-m3 embed, INSERT messages); `m.image` (download via `/_matrix/media/r0/download/...`, save to `/mnt/storage/media/messages/{year}/{month}/{hash}.{ext}`, INSERT + attachment, optionally -> Paperless if receipt-like); `m.audio` (download `.ogg`, INSERT + attachment, INSERT transcription_queue pending, ntfy "voice note queued"); `m.video`/`m.file` (download, INSERT). ON CONFLICT (matrix_event_id) DO NOTHING.

**bge-m3 embedding call:** `POST http://ollama:11434/api/embeddings {"model":"bge-m3","prompt":$body}` -> 1024-dim vector, cast to `vector(1024)`. ~50ms on the iGPU; for chatty groups use `metadata_only` (skips embedding).

**Bidirectional? No.** One-way indexing (WhatsApp/Gmessages -> Matrix -> Postgres). Not building "reply via AI brain" — reply raises ban risk, most queries are retrieval, and Element is available for sending. AI-assisted drafts (copy-paste into the real apps) are zero-ToS-risk if wanted.

**Backfill:** after bridge initial backfill, run a one-time n8n historical workflow that walks all rooms (`/messages?from=START&dir=b`) back to a cutoff date through the same parser.

---

## 8. Phase M5 — Voice note transcription (Whisper on Gideon_Beast)

Whisper-large-v3 wants ~10GB VRAM; Gideon_AI's iGPU is busy with bge-m3 + Qwen3-14B, so the RTX 3080 (10GB dedicated) is the home — when awake.

Whisper container on Gideon_Beast (`lscr.io/linuxserver/faster-whisper:gpu`, `runtime: nvidia`, `WHISPER_MODEL: large-v3`, mounts `/mnt/storage/media/messages:/input:ro`). Dispatcher (n8n on Gideon_AI, cron 60s): `SELECT * FROM transcription_queue WHERE status='pending' ORDER BY queued_at LIMIT 5` -> check Beast awake (ping tailscale IP; if down, WoL, wait 30s, retry once; if still down skip, retry in 1h) -> per attachment: mark processing -> SSH to Beast `docker exec whisper-worker faster-whisper-cli /input/{path} --output-format json` -> parse text/language/segments/confidence -> UPDATE message_attachments (transcript, lang, avg confidence) -> POST to Ollama for embedding -> UPDATE transcript_embedding -> mark done -> ntfy "voice note transcribed: {first 100 chars}".

**Sleep handling:** don't WoL Beast for transcription alone (not urgent). Daily 3am cron WoLs Beast, drains the queue, lets it sleep. Urgent: manual "transcribe voice notes now" from the AI brain. **Backup model:** if Beast unreachable >24h, fall back to whisper-base/small on Gideon_AI (worse quality; mark `transcript_confidence < 0.7`).

---

## 9. Phase M6 — Counterparty identity graph

**Dedup problem:** same person, multiple handles (WhatsApp/SMS phone, iMessage, Venmo `@sarah-chen`, email). The `contacts` + `contact_handles` schema unifies them so "what did Sarah say" spans all platforms and joins the Venmo payment context.

**Initial population:** Source 1 — phone contacts via DAVx5/vCard export -> n8n ingests (FN -> canonical_name; TEL -> phone handles E.164). Source 2 — messages themselves: any sender_handle without a contact_id creates a stub contact + handle; you manually clean up (merge stubs, set canonical names, add Venmo/email handles) — ~30 min one-time + 5 min/month.

**AI-assisted merging:** "Suggest contact merges" (similar display names across stubs); "Find contacts mentioned in receipts" (join `receipts.counterparty` Venmo with `contacts.canonical_name`). After 1-2 months the graph is largely accurate. **Relationship field** enables "When did I last hear from family?", "Close friends I haven't talked to in 30 days", "Business contacts active this quarter" — manual annotation, ~30 min one-time.

---

## 10. Phase M7 — MCP wrapper extension

**Decision: separate `mcp-messages.thecol.in` wrapper** (privacy posture is meaningfully stricter; one extra tool entry is not a real cost).

### M7.2 / M7.4 Cloudflare Worker + sensitive scope + lockdown

```typescript
// mcp-messages worker enforces base auth + sensitive scope
export default {
  async fetch(request, env) {
    const claims = await verifyAccessJWT(request, env);
    if (claims.email !== 'colin@thecol.in') return new Response('forbidden', { status: 403 });
    if (!claims.scopes?.includes('messages:read')) return new Response('messages:read scope required', { status: 403 });
    if (await env.LOCKDOWN_KV.get('lockdown') === '1') return new Response('lockdown active', { status: 503 });
    return handleMCP(request, env);
  }
};
```

Tailnet devices auto-grant `messages:read`; work laptop default-denies (upgrade via `scope-grant.thecol.in` from a Tailnet device). This is the safeguard against accidental disclosure on a shared screen — the scope simply isn't there.

### M7.3 MCP tools

`search_messages` (keyword + bge-m3 semantic, counterparty/platform/date filters, include_groups, include_attachments), `recent_messages`, `last_contact`, `conversation_summary`, `communication_stats`, `people_overdue` (personal-CRM nudges), `find_attachment`, `voice_note_transcripts`, `person_profile`.

### M7.4.1 Data-class tagging for LiteLLM routing (per §7.2)

Every `mcp-messages` tool result carries `x-data-class: S2`. LiteLLM's pre-routing hook pins any conversation that has touched an S2 result to local Qwen3-14B — cloud escalation to Anthropic is blocked for messaging-tainted conversations regardless of complexity.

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
        data["model"] = "ollama/qwen3:14b-q4"  # Pin to local
        await log_audit(user_api_key_dict, "routing_pinned_local", "S2_taint")
    return data
```

---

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
--   NOTE: sleep view is v_biometric_sleep_by_date (biometrics playbook), not v_health_sleep_by_date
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

(In practice the bge-m3 embed is computed by n8n / the MCP wrapper at query time, not by Postgres directly.) **M8.6 dashboards (Metabase):** messages/day by platform; top-20 counterparties; response latency per contact; active-hours heatmap; voice-note volume; group vs DM ratio; cross-domain panel (message volume vs sleep score / HRV / travel days).

---

## 12. Phase M9 — Privacy hardening

- **Network:** `chat.thecol.in` Tailscale-only (never CF Tunnel); `mcp-messages.thecol.in` CF Access single-user, MFA, 12h expiry; inter-container on the homelab Docker network; Postgres/Synapse localhost-bound.
- **Encryption:** LUKS disk; Postgres inherits; Restic client-side. Matrix E2EE decrypted at Synapse to enable indexing (single-user tradeoff).
- **Backup scope (Restic):** `/mnt/local-fast/synapse/data`, both mautrix dirs, `/mnt/storage/media/messages`; Postgres dump already in scope. 30 daily / 12 monthly / 5 yearly.
- **Never syncs externally:** Google Sheets sync WHERE-excludes `messages`/`message_attachments`; XLSX exports allowlist tables (messages not on it); Open WebUI/AnythingLLM shared mode: `messages` schema invisible.
- **Right-to-delete:** stop bridges -> purge structured rows for a room -> `synapse ... purge_room <room_id>` -> Restic forget+prune -> restart bridges.
- **Retention (per §7.4):** `messages` indefinite by default (`room_retention_policy.ttl_days` per marked room, e.g. 90/365 for chatty groups); `message_attachments` inherit parent; voice transcripts + `.ogg` **2 years** (incoming and outgoing alike, out of fairness). Nightly n8n purge with `keep` flags; weekly Tier 3 digest of purges. "keep my conversation with mom" -> AI sets `keep=true` on the room.
- **LiteLLM routing (§7.2):** any call whose context includes `messages`/`message_attachments` stays on local Qwen3-14B; `x-data-class: S2` on every response; pinned sticky. No carve-outs (§14).
- **Operational disciplines:** never log message bodies (IDs only; ntfy says "voice note from {sender}" not content); `mcp_audit` logs tool name/query/result-count (not content); Element session hygiene.

---

## 13. What works, what's fragile

**Works reliably:** mautrix-whatsapp (years stable); Synapse + Postgres; n8n /sync subscriber; bge-m3 semantic search; Whisper-large-v3 on RTX 3080 (~10x realtime, queue-based around Beast sleep); cross-domain joins once the contacts graph is clean.

**Fragile:** mautrix-gmessages connection drift (silently stops after days/weeks; detect via "no events in 24h despite phone activity"; re-pair ~6x/year); phone offline = SMS gap (catches up on reconnect); contact dedup quality (budget 5 min/month); WhatsApp ToS gray zone (safe in practice, not 100% policy-safe); group-chat noise (`metadata_only` on first encounter); Whisper accuracy on accented/code-switched/low-quality audio (confidence scores let you filter).

**Doesn't work / out of scope:** iMessage (needs a Mac relay); sending via the bridge (ToS risk); real-time push to AI brain (~5s latency); Whisper while Beast offline >24h (small-model fallback, quality drops); per-row encryption with AI-only decrypt (much bigger project).

### Estimated build time

M1 Synapse 2-3h; M2 WhatsApp 1-2h; M3 Google Messages 1-2h; M4 n8n extractor 4-6h (meatiest); M5 Whisper + dispatcher 2-3h; M6 identity graph 30 min + ongoing; M7 MCP 3-4h; M8 cross-domain 1h; M9 privacy 1-2h. **Total ~15-23 hours active, spread over 3-4 weekends.**

### Estimated ongoing cost

All self-hosted: **$0/month**. Whisper electricity (Beast wakes once daily ~5 min): negligible. bge-m3 already running. Storage: voice notes heaviest (~1MB/min; ~50MB/year/platform). Net: zero recurring beyond electricity.

---

## 14. Deployment order

1. **M1** (Synapse) — verify with Element before bridges. 2. **M2** (WhatsApp) — get one bridge stable first. 3. **M3** (Google Messages). 4. **M6 in parallel with M4** — start vCard import while building the extractor. 5. **M4** (n8n extractor) — test against one low-volume DM first, expand once stable. 6. **M5** (Whisper) — once messages flow and voice notes exist. 7. **M7** (MCP) — last; wants populated `messages` + `contacts`. 8. **M8** (dashboards). 9. **M9** (privacy) — verify throughout, formal pass at the end. Get M1+M2 running first, let WhatsApp flow for a few days, confirm reliability, then add the rest.

---

*Last built: 2026-05-03. Companion to thecolinsourceoftruth.md and receipt-workflow-playbook.md. v1.0 — initial. (Cross-domain sleep view name corrected to v_biometric_sleep_by_date per biometrics playbook, 2026-07.)*
