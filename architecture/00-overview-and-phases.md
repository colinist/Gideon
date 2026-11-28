# Gideon architecture — overview, status and phase model

**Project:** Gideon (homelab/AI system at thecol.in)
**Last updated:** November 28, 2026 (owner decisions 2026-11-28: Minisforum renamed colinade; Gideon_AI = BOSGAME M5 Max AI brain; Beast AI duties retired; Mac mini software factory planned)
**Status:** Phase 1 IN PROGRESS (start date unknown). Done on colinade (delivered and smoke-tested May 14): Debian 13 Trixie + LUKS installed; `gideon-phase0-setup.sh` run; Tailscale joined; key-only SSH working; build kit installed (`install-claude-build-kit.sh`). Pending: rename host `gideon-ai` -> `colinade` (OS hostname + Tailscale machine name) before the M5 Max joins as `gideon-ai`. UNVERIFIED (owner unsure; audit and confirm before Phase 1 closes): Phase-1 vendor signups and identity ceremony (Authy, Vaultwarden master diceware, recovery codes, Shamir 2-of-3 split, registrar lock/DNSSEC, Advanced Protection). Gideon_AI (BOSGAME M5 Max, `architecture/03b-gideon-ai-stack.md` §3b) pre-ordered, not shipped (ship date TBD; install runbook and OS not yet decided). coliNAS burn-in complete (extended SMART + badblocks clean, all four Exos X20, defect counters zero). Gideon_Beast on hand (`colinseum`, pre-Bazzite reformat). Mac mini (software factory, `architecture/03c-software-factory.md` §3c): planned purchase. Next action: finish Phase 1 (pre-Phase-1 order in `architecture/13-pre-deployment-tasks.md` §13).

**Priority stack:** (1) privacy/security first; (2) Plex + AI brain (Phase 2) = success criteria Colin judges Gideon on; (3) anything serving neither -> defer. Phase 5 jumps ahead of 6/7 on clinical (BP) grounds.
**Resuming after a gap:** re-read Status + Phase model + `architecture/12-build-execution.md` §12 + `architecture/13-pre-deployment-tasks.md` §13; confirm scope unchanged (Anthropic/Cowork/Claude Code updates, vendor pricing, AT&T). Vendor-signup batch + identity ceremony are pre-hardware; fit in any two weekend slots.
This doc supersedes all prior summaries and artifacts. Most recent locked decision wins.

**Doc set:** `reference/bom.md` (identifiers) · `reference/external-docs.md` (doc URLs) · `architecture/03-colinade-stack.md` §3 (colinade services) · `architecture/03b-gideon-ai-stack.md` §3b (Gideon_AI AI brain) · `architecture/03c-software-factory.md` §3c (Mac mini software factory) · `build/phase1-install-runbook.md` + `gideon-phase0-setup.sh` (colinade install) · `build/orchestration.md` · `build/build-kit.md` (+ `install-claude-build-kit.sh`, `revoke-claude-sudo.sh`) · `build/claude-code-permissions.md` · `pipelines/receipts.md` · `pipelines/messaging.md` · `pipelines/biometrics.md` (v2.0) · `pipelines/nutrition.md` (v1.0)

**Naming (locked May 2026):**
- Gideon — umbrella project
- Gideon_AI — BOSGAME M5 Max (Ryzen AI Max+ PRO 495, 192 GB unified memory), AI brain: all model inference (owner decision 2026-11-28; pre-ordered)
- colinade — Minisforum AI X1 Pro-370, always-on services backbone (formerly called Gideon_AI)
- Gideon_Beast — NUC11 Beast Canyon, gaming/streaming (Bazzite, Steam, Sunshine) + Tdarr node; no AI duties
- Mac mini (name TBD) — M4 software factory, planned purchase
- coliNAS — UGREEN DXP8800 Plus, storage
- Tailscale hostnames (lowercase, dashes): `gideon-ai` (M5 Max), `colinade`, `gideon-beast`, `colinas`, Mac mini TBD



## Phase model

*Locked May 14, 2026.* Order 1 -> 2 -> 3 -> 4 -> 5 -> (6 and 7, either order, independent of each other); 8 optional. Phases 5 and 6 require receipt-playbook Phase D (shared Postgres + Metabase) from Phase 4. There is no Phase 0: "phase0" in `gideon-phase0-setup.sh` means the Phase 1 entry bootstrap (`architecture/13-pre-deployment-tasks.md` §13 order). Playbook sub-phase labels: receipt A-G = Phase 4; biometrics B1-B10 = Phase 5; nutrition N1-N11 = Phase 5 (after B3); messaging M1-M9 = Phase 6; bare "Phase A/B/D" always means a playbook sub-phase, never an SoT phase. Phase 5 priority elevated May 21 (BP diagnosis, `architecture/15-open-questions.md` §15). `architecture/12-build-execution.md` §12 = execution view; this section = scope/success-criteria authority.

### Phase 1 — Privacy / Security foundation
- Components: LUKS (root + data); Tailscale + Tailnet Lock; Cloudflare Tunnel + CF Access; Vaultwarden service deploy + Authy + Shamir-split paper recovery (ceremony done pre-hardware, `architecture/13-pre-deployment-tasks.md` §13); AdGuard DNS egress filtering; Falco + CrowdSec; restic encrypted backups to coliNAS; `lockdown.sh` travel posture; coliNAS storage finalized (mergerfs + SnapRAID); observability (ntfy + healthchecks.io + Uptime Kuma + Beszel + Scrutiny + ntopng); HA Companion app on Pixel (UPS coordination only; requires HA base onboarded in this phase); self-heal primitives (Autoheal, n8n container, alert->action templates).
- Success: SSH via Tailscale; Falco alerts on tampering; nightly backups reach coliNAS; phone gets ntfy on every security event; `lockdown.sh` tested end-to-end; ntopng shows all device->destination flows.
- Time 35-50h.
- Output to user: invisible foundation, no user-facing apps; perimeter exists, nothing runs behind it yet.

### Phase 2 — AI brain + Plex/*arr + dependencies
- Placement: models and inference (Qwen 3.8 Flash, VLM, Whisper-large-v3, bge-m3) on Gideon_AI (`architecture/03b-gideon-ai-stack.md` §3b); LiteLLM, Open WebUI, mcp-* and all other services on colinade; LiteLLM routes to Gideon_AI over LAN/tailnet. Interim if Phase 2 starts before the M5 Max arrives: colinade may run Ollama + Qwen3-14B as a stopgap (open question, `architecture/15-open-questions.md` §15).
- Components: Ollama/Qwen 3.8 Flash (Gideon_AI) + Open WebUI (colinade) at `ai.thecol.in` (CF Access gated); LiteLLM (basic routing, structured for Phase 3 S3 rules); SearXNG (`architecture/03-colinade-stack.md` §3) + Open WebUI web search + mcp-searxng; Obsidian LiveSync (CouchDB) + mcp-obsidian; Plex + Sonarr/Radarr/Prowlarr/Bazarr/Lidarr + Radarr-4K (TRaSH profiles via Notifiarr; no Recyclarr); qBittorrent + SABnzbd routed via Proton VPN at GT6 VPN Fusion (no gluetun); indexers Newshosting/NZBgeek/DrunkenSlug; Overseerr + Tautulli (UI only) + Tdarr (server on colinade; nodes on Gideon_Beast + colinade) + Posterizarr (after Kometa stable); 40TB media migration from WD Passports (rsync); Plex Resilience (`architecture/06-cross-machine-systems.md` §6.2); mcp-plex (Plex only), mcp-arr (Sonarr/Radarr/Lidarr/Prowlarr), mcp-{bazarr,overseerr,qbittorrent,sabnzbd}; Obsidian notes convention (gideon/sessions/, incidents/, decisions/, runbooks/, journal/).
- Success: Plex serves roommate; *arr auto-downloads; Overseerr request -> *arr; "Hey Gideon, what's downloading?" answered by local Qwen 3.8 Flash on Gideon_AI; AI reads/writes Obsidian; killed container auto-recovers (manufactured failure).
- Time 25-35h.
- Output to user: working media server + AI brain. **First "judge Gideon" milestone.**

### Phase 3 — Sensitive-data infrastructure
- Components: memory subsystem (`architecture/06-cross-machine-systems.md` §6.3) — mem0 + nightly vault promotion to gideon-vault + colin-vault, content classifier filtering S3; LiteLLM full domain-aware routing per `architecture/07-data-governance-privacy.md` §7.2; S3 egress per-call auth (`architecture/07-data-governance-privacy.md` §7.10, Cloudflare Worker grant flow); quarterly check-in (`architecture/07-data-governance-privacy.md` §7.11) — `personal_data_capabilities` table + n8n cron + 7-day warning + auto-disable; mcp-memory.
- Success: S3 routes only to local Qwen 3.8 Flash on Gideon_AI (verified; fails closed if Gideon_AI is unreachable); per-call grant works end-to-end via phone tap; 90-day check-in simulation auto-disables; classifier filters S3; AI recalls from gideon-vault.
- Time 20-25h.
- Output to user: secure plumbing only, no user-facing apps; prerequisite for Phase 4-7 sensitive data.

### Phase 4 — Personal finance
- Components: receipt pipeline (sub-phases A-G of `pipelines/receipts.md`; sub-phase D = Postgres + Metabase is the prerequisite for Phases 5-6) — Gmail parser, Adobe backfill, Postgres receipts/transactions tables, Metabase dashboards (12 pre-spec'd), mcp-receipts; Firefly III (`architecture/06-cross-machine-systems.md` §6.4) — accounts, budgets, bills, forecasting, mcp-firefly (66 tools via fabianonetto) + Data Importer; n8n sync receipts -> Firefly; bank email alert parsing; `exports.thecol.in` webhook; restaurant capture (HA Companion tile + n8n + Google Places + Obsidian `places/restaurants/` auto-stub).
- Success: receipts auto-parsed from Gmail; Firefly running balances; budget burn-down dashboard; projection queries; monthly reconciliation chore documented in journal; restaurants captured via 10-15s phone workflow.
- Time 18-26h (incl. restaurant capture +3-4h).
- Output to user: full bookkeeping. **Second "judge Gideon" milestone.**

### Phase 5 — Health & wellness
*Scope expanded May 2026 after BP diagnosis (hypertension automation, medication tracking, food/nutrition capture). **No longer deprioritized.***
- Components:
  - Pixel Watch + Fitbit (via `colinist@gmail.com` personal account, biometrics playbook `architecture/02-network.md` §2) -> Google Fit/Health Connect -> `biometric_*` tables (S3 per `architecture/07-data-governance-privacy.md` §7.10/`architecture/07-data-governance-privacy.md` §7.11; `bp_readings`/`medication_log` also S3) per `pipelines/biometrics.md`.
  - Omron Evolv BP monitor -> Omron Connect -> Fit -> HC -> `bp_readings` (S3).
  - Medication: HA `input_boolean.bp_med_*` + n8n -> `medication_log` (S3), `pipelines/biometrics.md` §B9; BP threshold alerts HA -> ntfy `gideon-alerts`, `pipelines/biometrics.md` §B9.1.
  - mcp-biometrics extended with `bp_query`, `medication_query`, `hypertension_correlation`, `food_*`; hypertension dashboard (Metabase), `pipelines/biometrics.md` §B10.
  - Food/nutrition per `pipelines/nutrition.md`: four input paths (Mealie cook-time, barcode/label OCR, receipt-extension, photo + VLM clarify on Gideon_AI) -> `food_log` (S2); OpenFoodFacts + USDA FoodData Central self-hosted mirrors on coliNAS; nightly rollup -> `biometric_daily.sodium_total`/`calories_consumed`/etc.; cross-domain joins to receipts/sleep/BP/medication.
  - Smart-scale deferred — manual weight entry.
- Success: RHR/HRV/sleep score/activity flow nightly (Fitbit gap closed via colinist workaround, biometrics `architecture/02-network.md` §2); BP auto-ingested from Omron with configurable-threshold ntfy; medication adherence in hypertension dashboard; food logged via at least Mealie + barcode, sodium rolling up to `biometric_daily`; trend queries via mcp-biometrics with phone-tap auth per `architecture/07-data-governance-privacy.md` §7.10; "BP vs prior-night sleep vs prior-day sodium vs same-day med adherence" returns a usable chart.
- Time 29-38h (biometrics baseline ~10-14h, hypertension addendum +4-5h, BP/medication data model +1h, nutrition +14-18h).
- Output to user: clinical-grade tracking for an actual diagnosed condition. **Third "judge Gideon" milestone.**

### Phase 6 — Messaging & contacts
- Components: messaging per `pipelines/messaging.md` (Synapse + mautrix WhatsApp and Google Messages SMS/RCS bridges, Whisper-large-v3 voice-note transcription on Gideon_AI; iMessage out of scope); contacts table (homelab CRM, replaces Monica); mcp-messages + mcp-contacts; CardDAV via Radicale.
- Success: message history searchable; contacts canonical; "When did I last talk to X about Y?" answered. Time 10-15h.
- Output to user: communication memory integrated.

### Phase 7 — Smart home expansion
- Components: full HA expansion (lights, sensors, climate, presence); Bambu printer (ha-bambulab, bambu-mcp, BlenderMCP, Bambu Studio Flatpak); Ring HA (cloud API, `architecture/07-data-governance-privacy.md` §7.12); Ecobee HA (local after cloud pairing, `architecture/07-data-governance-privacy.md` §7.12); Google Home -> HA Assist voice; mcp-ha, mcp-n8n, mcp-homepage; mcp-tautulli (S3 watch history, requires Phase 3).
- Success: voice commands; HA automations fire; 3D prints submittable via Claude; watch-history queries (post-Phase 3); Ring/ecobee egress logged in ntopng per `architecture/07-data-governance-privacy.md` §7.12. Time 10-20h.
- Output to user: full smart home + printer + watch history.

### Phase 8 — Advanced polish (optional)
- 4K curation workflow (if needed), picture-to-3D (Tripo3D wrapper), Pulsarr/Subgen, AI music curation (`architecture/03-colinade-stack.md` §3), registrar migration to Porkbun/Namecheap, performance tuning, anything uncovered. *Likely never built.* Time 5-10h or skipped.

### Cumulative estimate
| Phase | Hours | Cumulative | Judge milestone? |
|-------|-------|------------|------------------|
| 1 | 35-50h | 35-50h | No |
| 2 | 25-35h | 60-85h | **YES — Plex + AI** |
| 3 | 20-25h | 80-110h | No |
| 4 | 18-26h | 98-136h | **YES — finance** |
| 5 | 29-38h | 127-174h | **YES — health/BP** |
| 6 | 10-15h | 137-189h | Messaging |
| 7 | 10-20h | 147-209h | Smart home |
| 8 | 5-10h | 152-219h | Optional |

Elapsed: 6-12 months for full plan given international work travel; Phase 1 alone 2-3 months.

-----

