# Gideon architecture — 6. Cross-machine systems

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 6. Cross-machine systems

### 6.5 Self-healing repair agents

**Architecture:** 2 agents + n8n orchestrator + tiered allowlist + cost guards + kill switches.

```
Alert fires (Uptime Kuma / Beszel / Loki pattern detector)
        ↓
n8n orchestrator (deterministic flow control, NOT an agent)
        ↓
   Pre-checks: cost cap not hit? cooldown not active? alert storm not in progress?
        ↓
   Fixer (local Qwen 3.8 Flash on Gideon_AI, via LiteLLM)
   reads alert + logs + past Obsidian notes for similar incidents,
   proposes fix from allowlist
        ↓
   Reviewer (Claude Haiku 4.5 via API)
   examines proposal — second perspective from different model family
        ↓
   Approve / Reject / Escalate
        ↓
   If approve → execute via MCP tools (mcp-docker via socket-proxy; mcp-ssh / mcp-systemd NOT built until specified in §6 MCP coverage)
        ↓
   Wait 5 min → verify fix worked
        ↓
   If verify fails: ONE retry max with new diagnosis. Then escalate.
        ↓
   All actions logged to Obsidian (Self-Healing Log/YYYY-MM-DD-HHMM-action.md)
   with pre-state snapshot for replay/audit
```

- **Cross-family split:** Fixer = local Qwen 3.8 Flash (Gideon_AI); Reviewer = Claude Haiku 4.5.
- **Tier A** (autonomous after approval window): restart container, clear cache, reload service, ping/curl checks, re-pull image, clear logs, restart cron jobs.
- **Tier B** (propose, wait for human): config modifications, multi-container restarts, image updates, credential rotation.
- **Tier C** (always escalate, never auto-execute): storage pool changes, network changes, firewall changes, /etc writes, disk format, anything Vaultwarden-related, kernel-level.
- **Cost circuit breakers** (hard caps; system pauses, manual reset): $0.50 per incident · $5 per day · $30 per month.
- **Loop prevention:** 1 retry max per incident; per-service cooldown (no Sonarr auto-fix twice within 30 min); per-fix-type cooldown (no container restart twice within 5 min); alert storm detector >5 alerts in 5 min -> pause, escalate.
- **Kill switches:** (1) manual `~/homelab/scripts/kill-self-healing.sh` (touches flag file n8n checks); (2) automatic: excessive escalation count; (3) cost: daily/monthly cap.
- **Learning loop:** every action writes a structured Obsidian note, used as context for future incidents. Daily summary 07:00 to `gideon-digest` + Obsidian regardless of activity (silence hides broken auto-remediation).
- **Rollout:** wk 1 shadow mode (Fixer/Reviewer run on real alerts, n8n logs proposed fixes only); wk 2 Tier A only, manual approval per incident; wk 3 Tier A autonomous, Tier B proposal-only; wk 4+ final, kill switches armed. Test with controlled failures (stop Karakeep, corrupt a Plex DB symlink).

### 6.1 Baseline service robustness + notification topology (locked May 2026)

Deterministic baseline handles the routine 95% of failures with no LLM in the path; self-healing (§6.5) is the LLM layer for novel/multi-step recovery.

**Baseline mechanisms:**

- **`restart: unless-stopped`** on every Docker container — non-negotiable.
- **Healthchecks** on every service with a sane endpoint (Plex `/identity`, Sonarr `/api/v3/system/status`, etc.): 3 consecutive failures -> Docker restart.
- **NFS as systemd automount** (not hard mount): `/mnt/storage/media` etc. automount on access, unmount after idle, auto-remount if export drops; survives coliNAS reboots.
- **Monthly maintenance window** (calendar block set by Colin): Homepage / Beszel / Scrutiny / ntfy backlog, apply pending Diun-noticed updates, confirm latest Restic restore-drill result (cadence: `architecture/03-colinade-stack.md` §3 Backup).
- **AI brain spend guards:** cloud LLM caps at LiteLLM router on colinade (separate from §6.5 breakers). Default $5/day, $30/month, Tier 2 ntfy at 70%, hard halt at 100% until manual reset.
- **Lockdown:** every baseline check and notification stream honors `~/homelab/.lockdown` (`architecture/07-data-governance-privacy.md` §7.5); lockdown freezes auto-recovery, not observability.

**Notification topology (locked May 2026):** four self-hosted ntfy topics + one external dead-man's-switch. No hourly heartbeat to phone; it buzzes only when something is wrong or needs a decision ("when phone buzzes, it's real"). Heartbeat absence alerts; presence does not.

|Topic|Purpose|Phone behavior|
|---|---|---|
|`gideon-alerts`|Real alerts incl. heartbeat-missed. Tier 1/2 only.|**Sound + push**|
|`gideon-incidents`|Live commentary during active fires (self-healing in flight, suspend/resume notices)|Silent, pull-to-view|
|`gideon-digest`|Weekly Sunday 7am roll-up: Tier A handled, retention purges, routine backups, AI brain spend, drive scrub results; plus unconditional daily 07:00 posts: self-heal daily summary (§6.5) and Uptime Kuma probe-of-probes heartbeat (`architecture/07-data-governance-privacy.md` §7.9)|Silent|
|`gideon-approvals`|Approval queue (non-sensitive items: watch or phone tap; S3 egress grants `architecture/07-data-governance-privacy.md` §7.10 also post here but are phone + biometric only): destructive-op confirmations, 3D-job soft interlock (undecided; `architecture/15-open-questions.md` §15), self-heal confirmations, S2 capability check-ins (`architecture/07-data-governance-privacy.md` §7.11; S3 check-ins are phone-only). Actionable decisions, distinct from `gideon-alerts` (things wrong)|**Sound + push**|

**External watchman (dead-man's-switch):** colinade pings `healthchecks.io` (free tier) hourly from cron. Pings stop -> healthchecks.io fires `gideon-alerts` ntfy "Gideon heartbeat missed" (catches total failure when internal observability is down). Check-in URL ping only; no data leaves.

**Network-layer monitoring (substrate for `architecture/07-data-governance-privacy.md` §7.12 cloud-exception policy):** AdGuard DNS query logging (every query, every device); ntopng on colinade (flow-level device → destination graphs); Router (GT6) flow logging where supported; Falco + CrowdSec (host-level; catches Gideon → third-party API calls, e.g. Ring API via HA). Policy (`architecture/07-data-governance-privacy.md` §7.12): all traffic monitored regardless of cloud-exception status.

**Approval-surface tiering (locked May 2026):** ntfy bridges to paired Pixel Watch (generation TBD, `reference/bom.md` §5) over Wear OS. Watch taps non-sensitive approvals but cannot do biometric re-auth, so it is NOT a valid surface for S3 egress grants.

| Tier | Topics | Approval surface | Auth |
|------|--------|------------------|------|
| Non-sensitive | `gideon-approvals` (destructive-op confirmations, 3D-job interlock, self-heal confirmations, capability check-ins) | Pixel Watch OR phone — ntfy `http` action buttons | Tap only |
| S3 egress (`architecture/07-data-governance-privacy.md` §7.10) | S3 grant requests | Phone ONLY | Biometric (Pixel face unlock / Vaultwarden passkey) |

Watch may *display* a pending S3 grant; approve is phone + biometric. Verify Wear OS action-button rendering during build (bridged-notification buttons can collapse depending on OS version) — verify-don't-trust.

### 6.2 Plex Resilience subsystem (locked May 2026)

Roommate (non-Colin, no SSH access) expects 24/7 Plex; failures during travel windows can't wait for Colin. §6.5 covers Plex, plus a deterministic no-LLM fast-path recovering in seconds.

**Principle:** auto-recovery deterministic; remediation agency Colin-only. **Roommate is a viewer, not an operator** — no fix-Plex button for non-Colin users, only a public read-only status page.

**Seven pieces:**

1. **Container healthcheck + auto-restart** (3 consecutive failures -> restart; ~90% of incidents):

```yaml
healthcheck:
  test: ["CMD", "curl", "-f", "http://localhost:32400/identity"]
  interval: 30s
  timeout: 10s
  retries: 3
  start_period: 90s
restart: unless-stopped
```

1. **NFS automount for `/mnt/storage/media`** (§6.1) — survives coliNAS reboot or network blip.
1. **Disk-fill watchdog (n8n hourly).** If `/var/lib/docker` or `/mnt/storage` >85%:
- Clear Plex transcode cache (`Library/Application Support/Plex Media Server/Cache/PhotoTranscoder`)
- Clear container logs older than 7d
- Clear `/tmp/tdarr_*` temp files
- Log to `gideon-digest` (Tier 3)
- Still >90% after autoclean -> `gideon-alerts` Tier 1
1. **Beast wake-on-demand for transcodes.** Plex requests transcode while Beast asleep -> n8n fires WoL, polls every 15s for SSH up, signals Plex to retry. Worst case roommate sees "Loading…" 60-90s on first 4K transcode of the night.
1. **Image rollback on failed update.** Diun notifies new Plex image -> Colin approves -> n8n pulls new tag, tags current `:lkg-YYYYMMDD` (last-known-good) before deploying. Fails healthcheck 5 min post-deploy -> n8n auto-reverts to `:lkg-*` with Tier 1 ntfy.
1. **Public read-only status page** `plex-status.thecol.in` (Cloudflare Tunnel -> Uptime Kuma public status page, no auth): up/down, last restart timestamp, current version, last successful playback test. No write capability.
1. **Circuit breakers.** Auto-restart cap 5/hour -> Tier 1 ntfy, stop auto-restarting, wait for human (prevents boot loops). Per-fix-type cooldown: same recovery action not twice within 5 min. If `~/homelab/.lockdown` set, Plex resilience pauses (manual recovery only).

**Deterministic fast-path — failure signatures** route straight to a repair recipe, skipping §6.5 Fixer/Reviewer; unmatched falls through to §6.5.

| Signature | Fast-path action |
|-----------|-----------------|
| Plex container exited unexpectedly | `docker restart plex` + verify 200 on `/web/index.html` within 30s |
| Plex DB lock detected | Stop Plex, check filesystem, restart, verify |
| Transcoder hung (>5min on single segment) | Kill transcoder PID, restart Plex if user count > 0 |
| NFS mount to coliNAS stale | Remount, verify directory listing, restart Plex if necessary |

Every fast-path action writes incident note `gideon/incidents/YYYY-MM-DD-plex-<signature>.md` (§6.3). Recurring same-signature -> Tier 2 alert.

**Explicitly NOT included:** roommate fix-trigger button or URL (status page only); auto-recovery for Sonarr/Radarr/Tdarr/Bazarr/etc. (Colin fixes when back); auto-recovery for AI brain / MCPs / observability (ntfy -> Colin later; no roommate-playback impact); LLM in critical path (runs even when Anthropic API is down; diagnosis goes to §6.5).

**Notifications:** Tier 1 only for: Plex down >5 min after auto-recovery attempts, image rollback fired, healthcheck loop hit cap. Tier 2: NFS remount triggered, autoclean ran, Beast wake took >2 min. Tier 3 (weekly digest): routine container restart, healthy autoclean runs.

### 6.3 Memory subsystem under self-healing (locked May 2026)

Memory (mem0, Obsidian vaults, Postgres S2/S3 row state) has same tiered governance/logging/digest as self-healing. `architecture/07-data-governance-privacy.md` §7.4 governs retention TTLs.

**Two stages:** Stage 1 substrate (Obsidian + mcp-obsidian + folder convention, delivered in Phase 2) = reactive memory; Stage 2 formal automation (delivered in Phase 3) (mem0 + nightly promotion + content classifier) on top.

#### Stage 1 — Reactive memory (Phase 2 deliverable)

- **Mechanism:** Obsidian LiveSync (CouchDB) on colinade + mcp-obsidian (AI read/write) + structured-notes convention.

```
gideon/
  sessions/YYYY-MM-DD-<topic>.md       ← Claude Code session summaries
  incidents/YYYY-MM-DD-<service>.md    ← self-heal actions + manual fixes (§6.2 fast-path logs here)
  decisions/<topic>.md                 ← locked decisions with rationale
  runbooks/<service>.md                ← operational knowledge per service
  journal/YYYY-WW.md                   ← weekly journal (user-curated highlights)
  places/restaurants/<name>.md         ← restaurant tracking per Phase 4 workflow
```

**Bootstrap path:**

- Phase 1 chunks still open (vendor signups, identity ceremony; colinade OS install already done): local Obsidian vault on Mac, iCloud-sync'd, manual summaries.
- LiveSync up on colinade (Phase 2): migrate to CouchDB.
- AI brain up (end Phase 2): mcp-obsidian online; Claude Code writes session summaries automatically.
- Result: reactive (ask -> AI searches vault); NOT proactive until Phase 3.

**Note hygiene:** never paste credentials into notes (reference as `<PROTON_VPN_USER>`; real values in Vaultwarden only); weekly gitleaks scan over vault as Tier 2 self-heal task, findings -> `gideon-alerts`; vault on LUKS volume + LiveSync behind CF Access (locked in `architecture/07-data-governance-privacy.md` §7).

#### Stage 2 — Formal automation (Phase 3)

**Vault topology:**

- `gideon-vault/` — Gideon's persistent memory; cyanheads/obsidian-mcp-server #1, r/w; 5y retention.
- `colin-vault/` — Colin's personal notes; cyanheads/obsidian-mcp-server #2, r/w; indefinite retention.
- Separate CouchDB databases (independent LiveSync state); distinct MCP namespaces `obsidian-gideon-*` vs `obsidian-colin-*` so the LLM cannot write to the wrong vault.
- Gideon defaults writes to `gideon-vault`; writes `colin-vault` only on explicit Colin request or clearly-personal action ("add to my reading list," "save this recipe").
- `colin-vault` backup floor: Forgejo hourly auto-commit + LiveSync revision history + Restic 6h cadence.

**Memory hierarchy:**

|Layer|Role|Retention|Notes|
|---|---|---|---|
|**mem0**|Working memory; default landing for AI-inferred facts about Colin|3y TTL (`architecture/07-data-governance-privacy.md` §7.4)|~90% of learned facts|
|**gideon-vault**|Consolidated memory promoted from mem0|5y|Structured markdown, git-mirrored via Forgejo|
|**Postgres S2/S3**|Structured pipeline output|Per-table TTL (`architecture/07-data-governance-privacy.md` §7.4)|Receipts, messages, biometric_*, calendar_events; pipelines write, no "learning"|

**Retrieval order: `gideon-vault` → `mem0` → `Postgres`** (authoritative → recent context → raw rows).

**Promotion (mem0 → gideon-vault):** nightly n8n workflow promotes when ANY of: reference count ≥3 (surfaced in 3+ separate LLM conversations); explicit `permanent` tag (Gideon at creation, or Colin on review); category ∈ `{long-term-preference, security-event}`; medical/family promotion only after S2/S3 filter and Colin decision (see `architecture/07-data-governance-privacy.md` §7.10). Target `gideon-vault/Knowledge about Colin/<topic>.md`; mem0 entry gets backlink, TTL becomes irrelevant.

**Graph linking and naming:**

- Every `gideon-vault` write embeds `[[wikilinks]]`; hierarchical paths required: `People/`, `Topics/`, `Events/`, `Decisions/`, `Knowledge about Colin/`.
- Stub notes permitted (backlinks, no body); auto-delete at 90d untouched.
- No renames; deprecate via redirect-stub (`OldName.md` containing only `→ [[NewName]]`).
- No cross-vault wikilinks; reference colin-vault content as plain-text paths only.

**Hygiene cadence — NO daily scan (locked design choice, not omission):**

|Cadence|What happens|Tier|
|---|---|---|
|**Write-time**|MCP wrapper validates casing, follows redirect-stubs, checks hierarchy (~10ms)|Tier A auto|
|**Weekly**|n8n Sunday 7am digest: consolidation candidates, aging stubs, conflicts, orphan stubs >30d, colin-vault writes by Gideon -> `gideon-digest`|Tier B propose|
|**Monthly**|Structural audit (cluster isolation, hub overload >50 backlinks, naming drift) at `gideon-vault/Audits/YYYY-MM-vault-audit.md`; top-3 findings to `gideon-digest`|Tier B propose|

**Sunday 7am digest:** (1) ntfy push to `gideon-digest`, <10 lines, review queue (promotions, orphans, colin-vault writes, conflicts); (2) full file `gideon-vault/Digests/YYYY-Www.md`, permanent, git-mirrored.

**Tier mapping (§6 governance):**

- **A (auto):** write-time validation, redirect-stub following, mem0→vault promotion when criteria met, stub aging cleanup.
- **B (propose via weekly digest):** duplicate consolidation, hub splits, mem0 entry rewrites, hierarchy reorganization.
- **C (escalate immediately):** bulk note deletion, mem0 wipe, vault import/export, schema-level changes to `Knowledge about Colin/`.

**Compute pin (HARD rule):** all memory-subsystem reasoning runs exclusively on local Qwen 3.8 Flash on Gideon_AI (Fixer agent). NO LiteLLM cloud-escalation for memory ops regardless of complexity; ambiguous Tier B cases go to Colin via weekly digest, never Sonnet. Reason: memory holds insights derived from S2/S3 rows; cloud escalation defeats `architecture/07-data-governance-privacy.md` §7.2 pin.

**Engagement floor (black-box safeguard):** Colin skips weekly digest 3 consecutive weeks -> `gideon-alerts` Tier 2: *"You've stopped reading the memory digest — the pipeline is now a black box."* Acknowledging silences it 4 weeks; ignoring disables auto-promotion (mem0 stops graduating to vault) until Colin opens a digest. Reason: unsupervised auto-promotion becomes an unverifiable knowledge base.

**Cross-references:** `architecture/07-data-governance-privacy.md` §7.4 (mem0 3y; S4-reserved `Vault/AI-Shared/` dormant, no auto-purge); `architecture/07-data-governance-privacy.md` §7.2 (memory LLM calls pin to local Qwen 3.8 Flash); §6.1 (digest extends `gideon-digest`, no new stream).

### 6.4 Personal finance manager (Firefly III) (locked May 14, 2026)

Phase 4 component layered on receipt pipeline (sub-phases A-G of `pipelines/receipts.md`). Receipts table canonical for events; Firefly = bookkeeping layer (accounts, balances, budgets, bills, forecasting, manual-edit UI). Why: receipts lack balance / budget / net worth / Dec 31 checking; Metabase is read-only.

**Cuts (do not re-pitch):** Maybe Finance (repo archived 2025, dead), Actual Budget (envelope-only, too narrow), GnuCash/Beancount (desktop or plain-text, wrong shape).

**Components:**

- **firefly-iii** (Docker, colinade) — `firefly.thecol.in` behind CF Access, ~500MB RAM; accounts/transactions/budgets/bills/piggy banks/rules.
- **firefly-postgres** — dedicated Postgres DB (separate container or separate DB in shared instance; decide at build).
- **firefly-importer** — Firefly III Data Importer for CSV bank exports.
- **mcp-firefly.thecol.in** — Cloudflare Worker wrapping fabianonetto/mcp-server-firefly-iii (66 tools, 100% API coverage). Scopes `firefly:read`, `firefly:write`, both governed by `architecture/07-data-governance-privacy.md` §7.10 per-call egress auth.
- **n8n sync workflow** — one-way `receipts` → Firefly via API, on receipts-table inserts.

```
Receipts pipeline → receipts table (canonical) → n8n one-way sync →
Firefly III → accounts with running balances + budgets + bills + forecasts →
├── Firefly UI (manual edit/tag/reconcile)
└── ai.thecol.in via mcp-firefly (Claude natural language, architecture/07-data-governance-privacy.md §7.10 per-call grant)
```

- Receipts edits propagate only via re-sync; Firefly edits never propagate back. Manual entries (cash, splits) go straight into Firefly UI, no receipts counterpart.
- **Governance (extends `architecture/07-data-governance-privacy.md` §7):** Firefly Postgres DB is **S3** (with receipts/transactions, `architecture/07-data-governance-privacy.md` §7.1); LiteLLM routes all queries to local Qwen 3.8 Flash (Gideon_AI) (`architecture/07-data-governance-privacy.md` §7.2); LUKS at rest; restic encrypted backups; indefinite retention (tax/audit); mcp-firefly inherits `architecture/07-data-governance-privacy.md` §7.10 per-call egress + `architecture/07-data-governance-privacy.md` §7.11 quarterly check-in.
- **Self-healing:** Tier 2 per §6.5. Firefly down -> no bookkeeping UI, receipts pipeline continues (no shared failure path). Restart container, retry; no fast-path.
- **Build cost:** ~8h within Phase 4.

### 6.6 Food / nutrition capture (locked May 2026)

Phase 5 component; why: BP diagnosis (May 2026) — sodium tracking is the headline goal (highest-leverage BP variable the rest of the stack misses). Full spec: `pipelines/nutrition.md`.

**Cuts (do not re-pitch):** cloud-only photo nutrition APIs (LogMeal, Bitesnap, Foodvisor) — S2 data + cloud LLM hop violates `architecture/07-data-governance-privacy.md` §7.2; Cronometer Premium without HC writeback — defeats local-first; MyFitnessPal — same.

**Input paths** (unified `food_log` table, S2):

- **A — Mealie cook-time:** recipes carry pre-computed nutrition per serving; highest accuracy.
- **B — Barcode / label OCR** (OpenFoodFacts barcode lookup).
- **C — Receipt-extension:** food-category receipt lines looked up per item, `receipt_id` reference.
- **D — Photo + VLM clarify:** Qwen-VL (Phase 2 stretch; only needed for the prepared-dish-photo path, barcode/label/receipt work without it); 3-question clarification cap, local Qwen 3.8 Flash; the VLM runs on Gideon_AI (`architecture/03b-gideon-ai-stack.md` §3b).

**Data flow:**

```
Photo / barcode scan / Mealie cook event / receipt → n8n router → path-specific extractor
  ↓
food_log table (S2 class) — one row per eating event
  ↓
nightly rollup → biometric_daily.{sodium_total, calories_consumed, carbs_g, protein_g, fat_g, ...}
  ↓
cross-domain joins: food_log × bp_readings × medication_log × biometric_sleep × receipts
  ↓
ai.thecol.in via mcp-biometrics (food queries inherit S2 pin per architecture/07-data-governance-privacy.md §7.2; food×BP queries inherit S3 + architecture/07-data-governance-privacy.md §7.10 per-call grant)
```

- Tables: `food_log` (S2), `food_clarification` (S2), `food_cache` (S0).
- Mirrors on coliNAS: OpenFoodFacts (~2.4M products, ~40GB, weekly refresh); USDA FoodData Central (~9000 foundational + 380k branded, ~2GB, quarterly refresh).
- Nutritionix API (cloud, free tier) for chain restaurants only. Nutrition DB lookups (OpenFoodFacts / USDA / Nutritionix) are NOT S2/S3 egress (queries are food names): no per-call grant, logged in `mcp_audit`.
- Queries via `ai.thecol.in` mcp-biometrics (extended with nutrition tools): food queries inherit S2 pin (`architecture/07-data-governance-privacy.md` §7.2); food×BP queries inherit S3 + `architecture/07-data-governance-privacy.md` §7.10 per-call grant; also inherits `architecture/07-data-governance-privacy.md` §7.11 quarterly check-in.
- Food entries never propagate back to receipts.
- **Self-healing:** Tier 3 per §6.5. Pipeline down -> entries queue on phone (HA Companion fallback to Obsidian note, catch-up sync on restore). Restart container, retry sync; no deterministic fast-path needed.
- **Build cost:** ~14–18h within Phase 5 (skipping photo+VLM Path D; +4h if VLM stretch ships); critical-path subset (Mealie + barcode/label) ~7–9h.

### MCP (Model Context Protocol) coverage

Hosted via Cloudflare Workers MCP gateway, single OAuth boundary via Cloudflare Access. **Sensitive scope discipline per `architecture/07-data-governance-privacy.md` §7.3.**

**Tier 1 — Off-the-shelf, configure only:**

- niavasha/plex-mcp-server — bundled Plex + Sonarr + Radarr + Trakt (use for Plex only; *arr go through mcp-arr)
- HA native MCP (built-in 2025.2+) for runtime control
- homeassistant-ai/ha-mcp for config-as-code (runs alongside native)
- schwarztim/bambu-mcp — 25 tools, MQTT+FTPS+X.509
- cyanheads/obsidian-mcp-server — read/write/search vault
- Anthropic official: GitHub, Cloudflare, Filesystem
- BlenderMCP (Mac-side)
- aplaceforallmystuff/mcp-arr — instead of custom Sonarr/Radarr/Lidarr/Prowlarr wrappers

**Tier 2 — Cloudflare Workers wrappers (~30-60 LOC each):**

- Media: Lidarr (features beyond mcp-arr), Bazarr, Mylar3, Overseerr, Jellyseerr, Tautulli, Streamystats, SABnzbd, qBittorrent, Tdarr, Kavita, Calibre, Tube Archivist
- Library curation: Kometa, Maintainerr, Janitorr, Notifiarr, Unpackerr, Decluttarr, Watchstate
- Productivity: Paperless-ngx, Mealie, Karakeep (replaces Linkding/Readeck/ArchiveBox), Miniflux, Seafile, Immich
- Smart home / 3D: Spoolman, OctoEverywhere
- Network/observability/infra: AdGuard Home, Crowdsec, Uptime Kuma, Beszel, Scrutiny, Docker control (via socket-proxy), Restic, n8n, Diun (read-only), Tailscale, ntfy
- **Sensitive-domain wrappers (per playbooks):** mcp-receipts, mcp-messages, mcp-biometrics (extended with §6.6 nutrition/`food_*` tools), mcp-calendar (when added), mcp-media-history (when added)
- **Obsidian vault:** `cyanheads/obsidian-mcp-server` — canonical full-vault wrapper, read/write, emits `x-data-class: S4`; used by local Qwen 3.8 Flash and Anthropic. Wrapper path deny-list (proposed): gideon/health/**, incidents/bp/**. Per-instance class: gideon-vault S4; colin-vault class undecided (S2 proposed, needs Colin decision). §6.3 lists colin-vault as instance #2 of the same wrapper package, so the emitted class must be stated per instance.
- **S4-reserved zone:** `Vault/AI-Shared/` dormant partition for possible future third model (`architecture/07-data-governance-privacy.md` §7.1/`architecture/07-data-governance-privacy.md` §7.2); its `mcp-obsidian-shared` wrapper is **not built** (an MCP reachable by nothing is pure attack surface); build only when a third model is greenlit and access parameters defined.
- Image-to-3D: Tripo3D API wrapper (Phase 8, optional, after main build)

**Tier 3 — Intentionally NOT built:**

- **Vaultwarden** — passwords NEVER in AI context (locked, non-negotiable)
- Recyclarr — disabled in favor of Notifiarr
- All GUI-only tools — Bambu Studio, OrcaSlicer, Stirling-PDF, IINA, Handbrake, LibreOffice, interactive Blender, Posterizarr, Wizarr, cbr2cbz

### AI brain architecture

The AI brain spans two machines (owner decision 2026-11-28). Gideon_AI (BOSGAME M5 Max, `gideon-ai`) runs all model inference: `architecture/03b-gideon-ai-stack.md` §3b. colinade (`colinade`) runs LiteLLM, Open WebUI, AnythingLLM, mem0 and the MCPs: `architecture/03-colinade-stack.md` §3. Lane policy: `architecture/07-data-governance-privacy.md` §7.2.

```
┌─────────────────────────────────────────────────────────────┐
│  LiteLLM router (on colinade), lane 1 (data rules: arch/07) │
│   ├── Anthropic API (Sonnet 4.6 / Haiku 4.5) — S4 only      │
│   │     └── BLOCKED for queries touching S2/S3 domains      │
│   └── Gideon_AI (M5 Max) inference endpoints, LAN/tailnet   │
│        ├── Qwen 3.8 Flash (Fixer + S2/S3 lane)              │
│        ├── VLM, Whisper-large-v3                            │
│        └── bge-m3 embeddings (always local)                 │
│   (routing stays extensible — a 3rd model can slot in later │
│    without a rebuild; none occupies the slot now)           │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│  AckTalk server (on colinade), lane 2                       │
│   ├── Subscription seats (Claude Code, Codex; Mac mini:     │
│   │    Inkling/Gemini/Copilot) — S4 (+ code) only           │
│   │     └── SENDER CHECK: no S1-S3 to cloud seats           │
│   │         (Gideon's senders; AckTalk only carries)        │
│   └── Gideon_AI Qwen 3.8 Flash seat (local; S2/S3 stay here)│
└─────────────────────────────────────────────────────────────┘
        ▲                        ▲
        │                        │
   Open WebUI                AnythingLLM
   (chat + RAG)              (NotebookLM-style RAG)
        ▲                        ▲
        └────── mem0 (persistent memory layer) ──────┘
                (S2/S3 taint inherits — never surfaces to Anthropic;
                 subject to retention policy architecture/07-data-governance-privacy.md §7.4)
```

- **Two cloud lanes (owner decision 2026-11-28):** AckTalk (owner's own agent-messaging server, repo `~/Github/AckTalk`; on colinade from AckTalk's step 5, `architecture/03-colinade-stack.md` §3) is used in addition to LiteLLM, not instead of it.
  - **Lane 1, LiteLLM + API keys:** small programmatic high-frequency calls (n8n/script calls, parsing, classification, Haiku Tier-B reviewer); billed per token.
  - **Lane 2, AckTalk + subscription seats:** larger agentic work (build tasks, engineering, long sessions) by subscription-backed sessions (Claude Code, Codex; Inkling/Gemini/Copilot on the Mac mini, `architecture/03c-software-factory.md` §3c). Offloads API spend.
  - Local Qwen 3.8 Flash on Gideon_AI serves both lanes (as an AckTalk seat on lane 2); S2/S3 work stays local in either lane.
  - **Lane-2 data-gate (REQUIREMENT):** AckTalk messages or rooms addressed to cloud seats must never carry S1-S3 content. LiteLLM gates lane 1. AckTalk is a transport (a comms channel, owner 2026-11-28) and does not police content, so the check is the sender's job: Gideon's dispatchers (orchestrator, n8n, seat wrappers) classify content and refuse to post S1-S3 to a cloud seat. Design the sender-side check before lane 2 carries any Gideon data. Rule: `architecture/07-data-governance-privacy.md` §7.2; open items: `architecture/15-open-questions.md`.
- **bge-m3 embeddings** always local (privacy floor: embeddings never leave the homelab).
- **Fail closed:** if Gideon_AI is unreachable, S2/S3 requests queue or error; never fall back to cloud.
- **Reviewer = Haiku 4.5** (cheaper than Sonnet, same quality for repair review); Sonnet 4.6 only for final escalation review of Tier B fixes.
- **Fixer = Qwen 3.8 Flash** on Gideon_AI. Interim stopgap, only if Phase 2 starts before the M5 Max arrives (owner decision 2026-11-28): colinade may run Ollama + Qwen3-14B Q4 (~9GB); see `architecture/03b-gideon-ai-stack.md` §3b.
- Domain-aware routing: see `architecture/07-data-governance-privacy.md` §7.2 (queries with sensitive Postgres rows in retrieved context stay on local Qwen 3.8 Flash; never escalate to Anthropic API regardless of complexity).
