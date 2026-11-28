# Gideon architecture — 15. Open questions / deferred decisions

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 15. Open questions / deferred decisions

### Open / deferred / locked

|Item|Status|
|---|---|
|Hotel/Google TV remote access setup|Open — confirm current configuration|
|Caddy vs Traefik|**Locked: Caddy** (May 2026; <30 routes, all CF-fronted)|
|Authelia vs Authentik vs none|**Defer indefinitely** — Vaultwarden passkeys + Authy TOTP enough for one user; revisit if non-technical user onboarded|
|Photo strategy|Google Photos stays primary; Immich as passive backup later if migrated|
|Kapton tape|Only if shucking 12TB WD Elements|
|5th Exos X20 (now 2nd parity, not cold spare)|**Locked trajectory: buy as the 5th drive overall, deploy as 2nd parity (3+2) before any 4th data drive**|
|coliNAS RAM upgrade 8GB → 64GB|Wait for DDR5 SODIMM prices to ease|
|WD external disposition post-migration|Shuck and add vs keep as cold backup|
|DrunkenSlug indexer invite|Passive wait|
|Tube Archivist vs Pinchflat|Stay Tube Archivist; switch only if too heavy|
|AI brain Reviewer model|Haiku 4.5 default; Sonnet 4.6 reserved for Tier B escalation|
|Pangolin (CF Tunnel alternative)|Watch-list only; revisit if CF policies turn hostile|
|`mcp-calendar.thecol.in` — when to add|After Radicale stable AND messaging+biometrics MCP wrappers stable|
|`mcp-media-history.thecol.in` — when to add|After Tautulli MCP shows join value to Plex history|
|Voice diarization, third-party voice notes|Add `pyannote` to Whisper pipeline if privacy concern; deferred until volume justifies|
|Frigate + Coral M.2 NVR|Defer until cameras enter scope|
|thecol.in registrar migration|**Locked post-build cleanup.** Registered via Google Workspace fronting GoDaddy; Cloudflare Registrar can't take .in; migrate to Porkbun or Namecheap after build stabilizes; not urgent|
|Smart scale decision|**Deferred (May 21 2026).** Manual weight entry via Health Connect; candidates Withings Body+ / Renpho Elis / Eufy P3; revisit after 2-3 months|
|Doctor-defined BP thresholds|**Open.** `bp_readings.flagged_high` defaults 140/90; confirm with doctor; consider two-tier (flag 140/90, urgent 180/110); HA config item, not hardcoded|
|Omron Evolv accuracy vs clinic cuff|**Open.** Doctor compares next visit; one-time calibration; not blocking|
|Vacation-mode pause flag (`architecture/07-data-governance-privacy.md` §7.11)|Open — pause quarterly check-in during long international travel; 14-day pause, phone-tap to enable; Phase 3 build detail|
|Ring / Ecobee / Pixel Watch / Bambu printer / Omron Evolv models|Open — inventory exact model numbers (and Ring device count) for `reference/bom.md`; Omron Evolv model + firmware captured at first pairing|
|Gideon_Beast WoL for the Moonlight wake path|Open — verify during build (`architecture/05-gideon-beast-stack.md` §5 Sleep + wake policy)|

### Closed decisions

Closed May 2026 (cuts/locks):

- FIDO2 key — no hardware key; Authy TOTP + Vaultwarden passkeys (`architecture/07-data-governance-privacy.md` §7.5)
- Monica vs Cartas CRM — Monica cut; `contacts` table (messaging playbook) IS the CRM; CRMs decay without manual entry
- Wazuh — cut; overkill for one user; Falco + CrowdSec + AdGuard egress filter cover it; saves ~6-10hr + 8GB RAM
- ActivityWatch — cut; fragmented per-device data, dubious value; add only for a specific use case
- Wyoming Whisper/Piper for HA voice — cut; Google Home → HA Assist covers it, offline switch never happens; Whisper-large-v3 stays for voice-note transcription (separate pipeline)
- Predictive gaming-intent model — cut; `architecture/05-gideon-beast-stack.md` §5.7.4 segmented transcoding + time-of-day gating leave small residual loss
- ffmpeg seek-resume mid-chunk — cut; NVENC keyframe placement makes arbitrary-timestamp concat fragile
- Roommate fix-Plex trigger button — cut; remediation Colin-only; read-only `plex-status.thecol.in` fine
- Locked: GPU/network preemption when gaming/streaming (`architecture/05-gideon-beast-stack.md` §5.7); self-healing Plex fast-path (`architecture/06-cross-machine-systems.md` §6.2); three-topic ntfy split (superseded: four topics after May 14, see `architecture/06-cross-machine-systems.md` §6.1 and the L1894 entry) + healthchecks.io dead-man's-switch (`architecture/06-cross-machine-systems.md` §6.1)

Closed May 13-17 2026:

- `gideon-approvals` ntfy topic (May 14, `architecture/06-cross-machine-systems.md` §6.1) — fourth topic: non-sensitive destructive-op + interlock + check-in approvals
- Memory subsystem (May 13, `architecture/06-cross-machine-systems.md` §6.3) — gideon-vault + colin-vault, mem0→vault promotion, no-daily-scan, local-only compute pin, engagement-floor safeguard; Stage 1 reactive (Phase 2), Stage 2 formal (Phase 3)
- Personal finance (May 14, `architecture/06-cross-machine-systems.md` §6.4) — Firefly III on receipt pipeline, Phase 4; cut Maybe Finance, Actual Budget, GnuCash/Beancount
- Restaurant tracking (May 14) — Obsidian `places/restaurants/` via HA Companion + n8n + Google Places; Phase 4; `pipelines/receipts.md`
- Ring camera, Ecobee (May 14, `architecture/07-data-governance-privacy.md` §7.12) — Ring: cloud-mediated HA integration, known exception; Ecobee: official HA integration, mostly local after pairing; Phase 7
- S3 egress (May 14, `architecture/07-data-governance-privacy.md` §7.10) — per-call phone-tap auth; supersedes `architecture/07-data-governance-privacy.md` §7.2/`architecture/07-data-governance-privacy.md` §7.3 auto-grant
- Gemini routing (May 17, `architecture/07-data-governance-privacy.md` §7.2) — cut; two lanes (local Qwen3-14B + Anthropic); only use was shopping (browser task); no API account; third lane provisioned-but-empty
- S4-shared / AI-Shared (May 17, `architecture/07-data-governance-privacy.md` §7.1) — retained as **S4-reserved**: dormant, Gideon-private, cloud-excluded `Vault/AI-Shared/`, empty; `mcp-obsidian-shared` not built until a third model greenlit
- Per-model data access (May 17, `architecture/07-data-governance-privacy.md` §7.1) — each model own ACL subject; Anthropic = S4 only (revisable); local Qwen = S2/S3/S4 + reserved zone
- Quarterly check-in (May 14, `architecture/07-data-governance-privacy.md` §7.11) — all personal-data capabilities (S2 + S3) re-confirmed every 90 days; auto-disable on lapse
- Phase model (May 14) — 8 phases locked; Phase 1-2 scope locked, Phase 3+ designed
- Build pacing (May 14) — flexible per-session sizing (30min–5h), not fixed 1-2h
- Build automation (May 14) — Claude Code primary executor on Gideon_AI from Phase 1+: pre-deploy gate, post-deploy verifier, self-heal supervisor, weekly doc-drift checker, destructive-op approval via `gideon-approvals`
- "Basic Gideon AI tools" Phase 1 criteria (May 14) — moved to Phase 2 criteria (AI + Plex/*arr + Obsidian + demonstrable self-heal); Phase 1 = invisible security foundation

Closed May 21 2026:

- Phase 5 priority — BP diagnosis = strong clinical case; Phase 5 ahead of 6 (messaging) and 7 (smart home): 1→2→3→4→5→(6/7); needs Phase 4 Postgres + Metabase; third "judge Gideon" milestone
- Fitbit gap for Workspace identity — dedicated `colinist@gmail.com`, Fitbit only; Health Connect account-agnostic, HC→HA bridge reads regardless; HR / RHR / HRV / sleep stages / sleep score in pipeline; Fitbit-app-only scores (Daily Readiness / Stress / Cardio Fitness) may not export to HC — verify (biometrics playbook `architecture/02-network.md` §2)
- Hypertension automation — Omron Evolv → HC → bp_readings; HA threshold ntfy on flagged_high; HA input_boolean med tracking + n8n medication_log; missed-dose detector; hypertension dashboard (8 cards); mcp-biometrics gains bp_query / medication_query / hypertension_correlation (S3, `architecture/07-data-governance-privacy.md` §7.10 per-call grant) (`pipelines/biometrics.md` §B9 and `pipelines/biometrics.md` §B10)
- Food/nutrition capture — four paths (Mealie cook-time, barcode/label OCR, receipt-extension, photo+VLM clarify) → food_log (S2); OpenFoodFacts + USDA mirrors on coliNAS; Nutritionix free tier for chains; Phase 5 (`architecture/06-cross-machine-systems.md` §6.6, `pipelines/nutrition.md`)

