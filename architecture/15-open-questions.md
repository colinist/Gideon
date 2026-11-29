# Gideon architecture — 15. Open questions / deferred decisions

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 15. Open questions / deferred decisions

### Open / deferred / locked

|Item|Status|
|---|---|
|Hotel/Google TV remote access setup|Open — confirm current configuration|
|Phone at work (no Tailscale on any network)|Decided, detail open — owner: "I can't use tailscale on either my work laptop at all and not on my phone when at work" (2026-11-28). Answer: the Cloudflare route. ntfy and Vaultwarden go back on Cloudflare (the original design had them behind Access), via the Tunnel with the app's own auth on client paths and Access on admin paths (`architecture/09-cloudflare-and-subdomains.md` §10). To confirm: the exact Access path split per app, and that the stock Bitwarden and ntfy apps work through it. Chat, scope-grant and SSH stay Tailscale-only, so at work there is no chat and no sensitive-scope grant for the work laptop. Also verify that the Health Connect bridge backfills the biometric readings it could not push while at work (`pipelines/biometrics.md` §2). See `architecture/02-network.md` §2 (Reaching Gideon from outside the home)|
|Work-laptop SSH builder hand-off|Open — the work laptop cannot run Tailscale and SSH is never public, so the hand-off in `build/build-kit.md` §2 works only on the home LAN. Confirm home-only, or drive builds from a personal Mac|
|AckTalk reach from outside the home|Decided 2026-11-28 (owner deferred; "stability and responsiveness is imperetive"): the Cloudflare Tunnel from colinade on an AckTalk subdomain, Access bypass on the app's client paths with AckTalk's signed device keys as the gate, Access on any admin pages (`architecture/09-cloudflare-and-subdomains.md` §10); off work Tailscale too. Still AckTalk's work: whether the tunnel keeps long-lived connections open, and end-to-end encryption inside it (Cloudflare ends TLS)|
|Travel abroad: VPN-hostile networks|Open — test Tailscale from the kind of networks used abroad (it falls back to relays over HTTPS) before relying on it on a trip; the Cloudflare Access paths are the fallback|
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
|Voice diarization, third-party voice notes|Add `pyannote` to Whisper pipeline (on Gideon_AI, `architecture/03b-gideon-ai-stack.md` §3b) if privacy concern; deferred until volume justifies|
|Frigate + Coral M.2 NVR|Defer until cameras enter scope|
|thecol.in registrar migration|**Locked post-build cleanup.** Registered via Google Workspace fronting GoDaddy; Cloudflare Registrar can't take .in; migrate to Porkbun or Namecheap after build stabilizes; not urgent|
|Smart scale decision|**Deferred (May 21 2026).** Manual weight entry via Health Connect; candidates Withings Body+ / Renpho Elis / Eufy P3; revisit after 2-3 months|
|Doctor-defined BP thresholds|**Open.** `bp_readings.flagged_high` defaults 140/90; confirm with doctor; consider two-tier (flag 140/90, urgent 180/110); HA config item, not hardcoded|
|Omron Evolv accuracy vs clinic cuff|**Open.** Doctor compares next visit; one-time calibration; not blocking|
|Vacation-mode pause flag (`architecture/07-data-governance-privacy.md` §7.11)|Open — pause quarterly check-in during long international travel; 14-day pause, phone-tap to enable; Phase 3 build detail|
|Ring / Ecobee / Pixel Watch / Bambu printer / Omron Evolv models|Open — inventory exact model numbers (and Ring device count) for `reference/bom.md`; Omron Evolv model + firmware captured at first pairing|
|Gideon_Beast WoL for the Moonlight wake path|Open — verify during build (`architecture/05-gideon-beast-stack.md` §5 Sleep + wake policy)|
|**Interim stopgap:** colinade runs Ollama + Qwen3-14B Q4 before the M5 Max arrives|Open — if Phase 2 starts first, decide whether to allow it (LiteLLM alias `qwen3-14b-q4` -> `qwen3:14b`; serves Fixer, S2/S3, build-kit Tier B reviewer / plan-review, receipt LLM lane; S3 stays local-only). Alternatives: Tier B escalates to terminal; voice-note transcription and nutrition path D (VLM) defer with queue held, or a temporary Whisper stopgap. If allowed, define how it is retired (Phase 2 sequencing, `architecture/12-build-execution.md` §12.3)|
|Gideon_AI (BOSGAME M5 MAX) price and ship date|Open — pre-order list US$6,199; confirm price actually paid (record in `architecture/01-hardware-inventory.md` §1). Ship date TBD (Nov 2026 to early 2027); gates the Phase 2 AI-brain schedule and Phase 1-2 MVP estimate. Also verify against order confirmation: power profiles (120 W / 85 W / 55 W) and memory type (LPDDR5, soldered); capture serial, MAC, IP reservation in `reference/bom.md`|
|Gideon_AI OS|Open — Debian 13 Trixie (fleet match) vs Ubuntu/Windows; first verify kernel/ROCm support for Strix-Halo unified-memory GPU allocation. Install runbook not written (write once OS settled)|
|Gideon_AI inference runtime and models|Open — runtime (Ollama carried over, final TBD), ROCm, endpoint port and firewall exposure, keep-alive; Qwen 3.8 Flash size/quantization and memory budget; VLM choice (Qwen-VL 7B class, Llama 3.2 Vision 11B, or larger given 160 GB GPU-allocatable) and whether VLM is Phase 2 stretch or core; inference health-probe URL for `architecture/07-data-governance-privacy.md` §7.9 (`architecture/03b-gideon-ai-stack.md` §3b)|
|LiteLLM alias for Qwen 3.8 Flash|Open — placeholders in use (`qwen3.8-flash`, `qwen-3.8-flash`, `gideon-ai/qwen-3.8-flash`); confirm final alias, model tag and serving runtime in `architecture/03b-gideon-ai-stack.md` §3b and the LiteLLM config|
|Fail-closed when Gideon_AI is unreachable|Open — S2/S3 fail closed (never cloud); decide queue vs error, whether the self-healing Fixer pauses (Fixer depends on Gideon_AI, so repairing Gideon_AI needs a non-LLM path), and whether text-ingest bge-m3 embedding queues (insert body, embed later)|
|Whisper schedule on Gideon_AI|Open — currently queue-driven via the n8n dispatcher; schedule (fixed window vs near-real-time) undecided now that GPU preemption is retired|
|Phase 8 picture-to-3D Tier 1 (single-image GPU jobs)|Open — must leave Gideon_Beast under the no-AI-on-Beast rule (`architecture/05-gideon-beast-stack.md` §5.7); decide the target host (Gideon_AI or other)|
|3D-job soft interlock|Undecided — dropped or kept: `architecture/05-gideon-beast-stack.md` §5.7 retired GPU-sharing, but `architecture/06-cross-machine-systems.md` §6.1 (`gideon-approvals`) still references the interlock; resolve and align both|
|Tdarr busy signal on Gideon_Beast|Open — re-specify how Tdarr detects gaming/streaming and yields (old detection in commit `8ec585f`, `architecture/05-gideon-beast-stack.md` §5.7); see `architecture/05-gideon-beast-stack.md` §5.7|
|Plex transcode offload to Beast (WoL)|Open — Beast is gaming/streaming + Tdarr only; confirm Plex transcodes still offload to Beast (`architecture/06-cross-machine-systems.md` §6.2) or move to colinade iGPU|
|colinade rename `gideon-ai` -> `colinade`|Open (pending) — OS hostname + Tailscale machine name must change BEFORE the M5 Max joins as `gideon-ai`; update `build/phase1-install-runbook.md`, `gideon-phase0-setup.sh`, `reference/bom.md`, GT6 DHCP reservation (IP/MAC record still TBD)|
|colinade desktop environment|Open — XFCE inherited from the old Gideon_AI description; confirm OS/desktop on colinade (`architecture/05-gideon-beast-stack.md` 5b)|
|Phase 1 status: vendor signups and identity ceremony|**Unverified (owner unsure).** Authy, Vaultwarden master diceware, recovery codes, Shamir 2-of-3, registrar lock/DNSSEC, Advanced Protection; audit and confirm before Phase 1 closes. Phase 1 is in progress (2026-11-28): colinade has Debian 13 + LUKS, `gideon-phase0-setup.sh` run, Tailscale + key-only SSH, build kit installed|
|UPS runtime and outlet plan (APC BR1500MS2)|Open — runtime not computed; no figure claimed (`architecture/08-system-health-power-observability.md` §8). The ~150 W / 40-60 min estimate in `architecture/04-colinas-stack.md` covers coliNAS + colinade only, excluding M5 Max (up to 120 W; 120/85/55 W profiles) and later Mac mini. Needs battery Wh, measured per-device draw, chosen power profile. Confirm colinade, M5 Max, coliNAS, network gear and Mac mini fit the battery-backed outlets, or a larger UPS is needed|
|Gideon_AI power and shutdown behavior|Open — shutdown order is PROPOSED in `architecture/08-system-health-power-observability.md` §8 (Gideon_AI over SSH first, before colinade services and coliNAS), pending the UPS runtime recompute; still to verify: BIOS "Restore on AC Power Loss" across 120/85/55 W profiles and WoL support; whether it waits for coliNAS NFS before starting inference; boot time unknown until delivery; whether the Kasa out-of-band power-cycle plug covers it (rating vs 120 W)|
|Network: switch and ports|Open — M5 Max has dual 10GbE but Netgear MS305 (5-port, assumed) and coliNAS links are 2.5GbE, so it links at 2.5GbE; decide whether/when to upgrade to 10GbE (does colinade have a 10GbE NIC?). Ports: coliNAS, colinade, Gideon_AI, Gideon_Beast fill the MS305 (no spare), so the Mac mini needs a switch swap or other change|
|Tailnet Lock|Open — is `gideon-ai` (M5 Max) a signing node alongside colinade and Gideon_Beast; should `--hardlock` also cover the Mac mini once bought|
|Gideon_AI admin and Claude Code access|Open — does the M5 Max get a `claude` user, Gate 1 per-host extension and Gate 2 build-kit enrollment, or is it administered only via ssh from colinade/laptop (`build/claude-code-permissions.md` assumes colinade only); confirm the `ssh gideon-ai*` allowlist entry is wanted before it exists on the tailnet; Falco/monitoring agent coverage on Gideon_AI|
|Dual-model Tier B review (`architecture/14-dont-list.md`)|Open — confirm the local reviewer model and host after the move (Qwen 3.8 Flash on Gideon_AI?) and behavior during the interim before the M5 Max ships|
|Mac mini (name TBD, software factory)|Open — M4 planned purchase; spec, cost, purchase date, Tailscale hostname, IP reservation TBD; local coding model (Inkling 2 or equivalent) and runtime; how agent handoffs between Inkling, Gideon_AI, Claude, Codex, Gemini and Copilot are orchestrated; auto-power-on and SSH-driven apcupsd shutdown to verify at purchase (`architecture/03c-software-factory.md` §3c)|
|AckTalk lane routing rule|Open — which work goes to lane 1 (LiteLLM + API keys: small programmatic calls, parsing, classification, Haiku Tier-B reviewer) vs lane 2 (AckTalk + subscription seats: build tasks, engineering, long sessions); local Qwen 3.8 Flash serves both lanes|
|AckTalk provider subscription terms|Open — verify (do not assume) that Claude/Codex (and Inkling/Gemini/Copilot on the Mac mini) subscription terms allow this automated, hub-coordinated use|
|AckTalk subscription-account training/retention settings|Open — consumer-plan privacy terms differ from API terms; check training/retention settings on each subscription account before lane 2 carries Gideon data|
|AckTalk server on colinade (AckTalk step 5)|Decided 2026-11-28: Docker (owner leaned Docker, deferred); data directory in colinade's restic → B2 set (owner: "I guess I have to consider how big that is": expected hundreds of MB to a few GB, cost well under $0.10/month; measure once running); AckTalk keeps its own alerting service (owner leaning). Open: a home-LAN UFW allow for its port; AckTalk adapting its systemd-credential key store to Docker (`architecture/03-colinade-stack.md` §3)|
|`claude` user in the docker group (security)|Open — `build/build-kit.md` adds `claude` to the `docker` group, which is root-equivalent: it can bind-mount any host path or exec into any container (AckTalk's keys, Vaultwarden data, SOPS age keys) without passing the sudo reviewer, and the docker-socket-proxy with CONTAINERS=1 POST=1 can create containers with host binds too. Options: remove `claude` from the group and route Docker through reviewer-gated sudo; rootless Docker per service user for secret-holding services; accept for build phases only and revoke with `revoke-claude-sudo`. Decide before secret-holding services deploy. **Blocks AckTalk's step 5:** AckTalk accepted Docker on colinade but will not hold its real server keys there until this is settled (AckTalk orchestrator, 2026-11-28)|
|AckTalk Task `failed` state|Open — AckTalk's proposal: add `failed` with a reason as an end state of its Task item, so a failed work unit is reported as such (`build/orchestration.md` §3)|
|Lane-2 data-rule enforcement (Gideon sender side)|Open — cloud seats may receive only what `architecture/07-data-governance-privacy.md` §7.2 allows (S4, plus code in the Mac mini factory); AckTalk messages/rooms to cloud seats must never carry S1-S3. LiteLLM gates lane 1; on lane 2 the check sits with Gideon's senders (orchestrator, n8n, seat wrappers), not AckTalk, which is only a transport; design before lane 2 carries any Gideon data|

### Closed decisions

Closed May 2026 (cuts/locks):

- FIDO2 key — no hardware key; Authy TOTP + Vaultwarden passkeys (`architecture/07-data-governance-privacy.md` §7.5)
- Monica vs Cartas CRM — Monica cut; `contacts` table (messaging playbook) IS the CRM; CRMs decay without manual entry
- Wazuh — cut; overkill for one user; Falco + CrowdSec + AdGuard egress filter cover it; saves ~6-10hr + 8GB RAM
- ActivityWatch — cut; fragmented per-device data, dubious value; add only for a specific use case
- Wyoming Whisper/Piper for HA voice — cut; Google Home → HA Assist covers it, offline switch never happens; Whisper-large-v3 stays for voice-note transcription (separate pipeline; runs on Gideon_AI, `architecture/03b-gideon-ai-stack.md` §3b)
- Predictive gaming-intent model — cut; `architecture/05-gideon-beast-stack.md` §5.7 segmented transcoding + time-of-day gating leave small residual loss
- ffmpeg seek-resume mid-chunk — cut; NVENC keyframe placement makes arbitrary-timestamp concat fragile
- Roommate fix-Plex trigger button — cut; remediation Colin-only; read-only `plex-status.thecol.in` fine
- Locked: network preemption for gaming/streaming vs Tdarr / network-heavy jobs (`architecture/05-gideon-beast-stack.md` §5.7); AI/gaming GPU-sharing preemption retired (owner decision 2026-11-28, no AI on Beast); self-healing Plex fast-path (`architecture/06-cross-machine-systems.md` §6.2); three-topic ntfy split (superseded: four topics after May 14, see `architecture/06-cross-machine-systems.md` §6.1 and the L1894 entry) + healthchecks.io dead-man's-switch (`architecture/06-cross-machine-systems.md` §6.1)

Closed May 13-17 2026:

- `gideon-approvals` ntfy topic (May 14, `architecture/06-cross-machine-systems.md` §6.1) — fourth topic: non-sensitive destructive-op + interlock + check-in approvals
- Memory subsystem (May 13, `architecture/06-cross-machine-systems.md` §6.3) — gideon-vault + colin-vault, mem0→vault promotion, no-daily-scan, local-only compute pin, engagement-floor safeguard; Stage 1 reactive (Phase 2), Stage 2 formal (Phase 3)
- Personal finance (May 14, `architecture/06-cross-machine-systems.md` §6.4) — Firefly III on receipt pipeline, Phase 4; cut Maybe Finance, Actual Budget, GnuCash/Beancount
- Restaurant tracking (May 14) — Obsidian `places/restaurants/` via HA Companion + n8n + Google Places; Phase 4; `pipelines/receipts.md`
- Ring camera, Ecobee (May 14, `architecture/07-data-governance-privacy.md` §7.12) — Ring: cloud-mediated HA integration, known exception; Ecobee: official HA integration, mostly local after pairing; Phase 7
- S3 egress (May 14, `architecture/07-data-governance-privacy.md` §7.10) — per-call phone-tap auth; supersedes `architecture/07-data-governance-privacy.md` §7.2/`architecture/07-data-governance-privacy.md` §7.3 auto-grant
- Gemini routing (May 17, `architecture/07-data-governance-privacy.md` §7.2) — cut; routing had two providers (local Qwen 3.8 Flash on Gideon_AI + Anthropic); only use was shopping (browser task); no API account; third lane provisioned-but-empty. Rule stands (owner decision 2026-11-28): Gemini stays cut from all Gideon data routing; allowed only for software development on the Mac mini (`architecture/03c-software-factory.md` §3c), not part of the Gideon build
- S4-shared / AI-Shared (May 17, `architecture/07-data-governance-privacy.md` §7.1) — retained as **S4-reserved**: dormant, Gideon-private, cloud-excluded `Vault/AI-Shared/`, empty; `mcp-obsidian-shared` not built until a third model greenlit
- Per-model data access (May 17, `architecture/07-data-governance-privacy.md` §7.1) — each model own ACL subject; Anthropic = S4 only (revisable); local Qwen 3.8 Flash = S2/S3/S4 + reserved zone
- Quarterly check-in (May 14, `architecture/07-data-governance-privacy.md` §7.11) — all personal-data capabilities (S2 + S3) re-confirmed every 90 days; auto-disable on lapse
- Phase model (May 14) — 8 phases locked; Phase 1-2 scope locked, Phase 3+ designed
- Build pacing (May 14) — flexible per-session sizing (30min–5h), not fixed 1-2h
- Build automation (May 14) — Claude Code primary executor on colinade from Phase 1+: pre-deploy gate, post-deploy verifier, self-heal supervisor, weekly doc-drift checker, destructive-op approval via `gideon-approvals`
- "Basic Gideon AI tools" Phase 1 criteria (May 14) — moved to Phase 2 criteria (AI + Plex/*arr + Obsidian + demonstrable self-heal); Phase 1 = invisible security foundation

Closed May 21 2026:

- Phase 5 priority — BP diagnosis = strong clinical case; Phase 5 ahead of 6 (messaging) and 7 (smart home): 1→2→3→4→5→(6/7); needs Phase 4 Postgres + Metabase; third "judge Gideon" milestone
- Fitbit gap for Workspace identity — dedicated `colinist@gmail.com`, Fitbit only; Health Connect account-agnostic, HC→HA bridge reads regardless; HR / RHR / HRV / sleep stages / sleep score in pipeline; Fitbit-app-only scores (Daily Readiness / Stress / Cardio Fitness) may not export to HC — verify (biometrics playbook `pipelines/biometrics.md` §2)
- Hypertension automation — Omron Evolv → HC → bp_readings; HA threshold ntfy on flagged_high; HA input_boolean med tracking + n8n medication_log; missed-dose detector; hypertension dashboard (8 cards); mcp-biometrics gains bp_query / medication_query / hypertension_correlation (S3, `architecture/07-data-governance-privacy.md` §7.10 per-call grant) (`pipelines/biometrics.md` §B9 and `pipelines/biometrics.md` §B10)
- Food/nutrition capture — four paths (Mealie cook-time, barcode/label OCR, receipt-extension, photo+VLM clarify) → food_log (S2); OpenFoodFacts + USDA mirrors on coliNAS; Nutritionix free tier for chains; Phase 5 (`architecture/06-cross-machine-systems.md` §6.6, `pipelines/nutrition.md`)
