# Project Gideon — Source of Truth

**Project:** Gideon (homelab/AI system at thecol.in)
**Last updated:** July 19, 2026 (Phase-5/BP patch set merged; Gideon_AI OS -> Debian 13 Trixie; Phase-1 runbook + phase-0 script added)
**Status:** Hardware procurement complete. Gideon_AI delivered + smoke-tested May 14. coliNAS burn-in complete (extended SMART + badblocks clean, all four Exos X20, defect counters zero). Gideon_Beast on hand (`colinseum`, pre-Bazzite reformat). No services deployed — Phase 1 not started. Next action: Phase 1 (pre-Phase-1 order in §13). Docs reconciled through 2026-07-19 (May 4, May 14, May 21 patch sets merged).

**Priority stack:** (1) privacy/security first; (2) Plex + AI brain (Phase 2) = success criteria Colin judges Gideon on; (3) anything serving neither -> defer. Phase 5 jumps ahead of 6/7 on clinical (BP) grounds.
**Resuming after a gap:** re-read Status + Phase model + §12 + §13; confirm scope unchanged (Anthropic/Cowork/Claude Code updates, vendor pricing, AT&T). Vendor-signup batch + identity ceremony are pre-hardware; fit in any two weekend slots.
This doc supersedes all prior summaries and artifacts. Most recent locked decision wins.

**Doc set:** `gideon-BOM.md` (identifiers) · `thecolindocsindex.md` (doc URLs) · `PHASE1-INSTALL-RUNBOOK.md` + `gideon-phase0-setup.sh` (Gideon_AI install) · `orchestration-playbook.md` · `build-kit-playbook.md` (+ `install-claude-build-kit.sh`, `revoke-claude-sudo.sh`) · `claude-code-permissions-playbook.md` · `receipt-workflow-playbook.md` · `messaging-integration-playbook.md` · `biometrics-integration-playbook.md` (v2.0) · `nutrition-integration-playbook.md` (v1.0)

**Naming (locked May 2026):**
- Gideon — umbrella project
- Gideon_AI — Minisforum AI X1 Pro-370, always-on backbone
- Gideon_Beast — NUC11 Beast Canyon, on-demand GPU + Steam
- coliNAS — UGREEN DXP8800 Plus, storage
- Tailscale hostnames (lowercase, dashes): `gideon-ai`, `gideon-beast`, `colinas`

-----

## Table of contents

Phase model · 1 Hardware inventory · 2 Network stack · 3 Software stack — Gideon_AI · 4 Software stack — coliNAS · 5 Software stack — Gideon_Beast (5b user-specified apps; 5.7 GPU/network preemption) · 6 Cross-machine systems (6.1 robustness + notification topology; 6.2 Plex Resilience; 6.3 Memory subsystem; 6.4 Firefly III; 6.6 Food/nutrition capture) · 7 Data governance and privacy policy · 8 Health stack (UPS, auto-power-on, observability) · 9 Cloudflare role · 10 Subdomain map and access policy · 11 Data flow diagrams · 12 Build sequence and execution model · 13 Pre-deployment task list · 14 Locked-in DON'T list · 15 Open questions / deferred decisions · Subscription cost summary

-----

## Phase model

*Locked May 14, 2026.* Order 1 -> 2 -> 3 -> 4 -> 5 -> (6 and 7, either order, independent of each other); 8 optional. Phases 5 and 6 require receipt-playbook Phase D (shared Postgres + Metabase) from Phase 4. There is no Phase 0: "phase0" in `gideon-phase0-setup.sh` means the Phase 1 entry bootstrap (§13 order). Playbook sub-phase labels: receipt A-G = Phase 4; biometrics B1-B10 = Phase 5; nutrition N1-N11 = Phase 5 (after B3); messaging M1-M9 = Phase 6; bare "Phase A/B/D" always means a playbook sub-phase, never an SoT phase. Phase 5 priority elevated May 21 (BP diagnosis, §15). §12 = execution view; this section = scope/success-criteria authority.

### Phase 1 — Privacy / Security foundation
- Components: LUKS (root + data); Tailscale + Tailnet Lock; Cloudflare Tunnel + CF Access; Vaultwarden service deploy + Authy + Shamir-split paper recovery (ceremony done pre-hardware, §13); AdGuard DNS egress filtering; Falco + CrowdSec; restic encrypted backups to coliNAS; `lockdown.sh` travel posture; coliNAS storage finalized (mergerfs + SnapRAID); observability (ntfy + healthchecks.io + Uptime Kuma + Beszel + Scrutiny + ntopng); HA Companion app on Pixel (UPS coordination only; requires HA base onboarded in this phase); self-heal primitives (Autoheal, n8n container, alert->action templates).
- Success: SSH via Tailscale; Falco alerts on tampering; nightly backups reach coliNAS; phone gets ntfy on every security event; `lockdown.sh` tested end-to-end; ntopng shows all device->destination flows.
- Time 35-50h.
- Output to user: invisible foundation, no user-facing apps; perimeter exists, nothing runs behind it yet.

### Phase 2 — AI brain + Plex/*arr + dependencies
- Components: Ollama + Qwen3-14B + Open WebUI at `ai.thecol.in` (CF Access gated); LiteLLM (basic routing, structured for Phase 3 S3 rules); SearXNG (§3) + Open WebUI web search + mcp-searxng; Obsidian LiveSync (CouchDB) + mcp-obsidian; Plex + Sonarr/Radarr/Prowlarr/Bazarr/Lidarr + Radarr-4K (TRaSH profiles via Notifiarr; no Recyclarr); qBittorrent + SABnzbd routed via Proton VPN at GT6 VPN Fusion (no gluetun); indexers Newshosting/NZBgeek/DrunkenSlug; Overseerr + Tautulli (UI only) + Tdarr (server on Gideon_AI; nodes on Gideon_Beast + Gideon_AI) + Posterizarr (after Kometa stable); 40TB media migration from WD Passports (rsync); Plex Resilience (§6.2); mcp-plex (Plex only), mcp-arr (Sonarr/Radarr/Lidarr/Prowlarr), mcp-{bazarr,overseerr,qbittorrent,sabnzbd}; Obsidian notes convention (gideon/sessions/, incidents/, decisions/, runbooks/, journal/).
- Success: Plex serves roommate; *arr auto-downloads; Overseerr request -> *arr; "Hey Gideon, what's downloading?" answered by local LLM; AI reads/writes Obsidian; killed container auto-recovers (manufactured failure).
- Time 25-35h.
- Output to user: working media server + AI brain. **First "judge Gideon" milestone.**

### Phase 3 — Sensitive-data infrastructure
- Components: memory subsystem (§6.3) — mem0 + nightly vault promotion to gideon-vault + colin-vault, content classifier filtering S3; LiteLLM full domain-aware routing per §7.2; S3 egress per-call auth (§7.10, Cloudflare Worker grant flow); quarterly check-in (§7.11) — `personal_data_capabilities` table + n8n cron + 7-day warning + auto-disable; mcp-memory.
- Success: S3 routes only to local Qwen (verified); per-call grant works end-to-end via phone tap; 90-day check-in simulation auto-disables; classifier filters S3; AI recalls from gideon-vault.
- Time 20-25h.
- Output to user: secure plumbing only, no user-facing apps; prerequisite for Phase 4-7 sensitive data.

### Phase 4 — Personal finance
- Components: receipt pipeline (sub-phases A-G of `receipt-workflow-playbook.md`; sub-phase D = Postgres + Metabase is the prerequisite for Phases 5-6) — Gmail parser, Adobe backfill, Postgres receipts/transactions tables, Metabase dashboards (12 pre-spec'd), mcp-receipts; Firefly III (§6.4) — accounts, budgets, bills, forecasting, mcp-firefly (66 tools via fabianonetto) + Data Importer; n8n sync receipts -> Firefly; bank email alert parsing; `exports.thecol.in` webhook; restaurant capture (HA Companion tile + n8n + Google Places + Obsidian `places/restaurants/` auto-stub).
- Success: receipts auto-parsed from Gmail; Firefly running balances; budget burn-down dashboard; projection queries; monthly reconciliation chore documented in journal; restaurants captured via 10-15s phone workflow.
- Time 18-26h (incl. restaurant capture +3-4h).
- Output to user: full bookkeeping. **Second "judge Gideon" milestone.**

### Phase 5 — Health & wellness
*Scope expanded May 2026 after BP diagnosis (hypertension automation, medication tracking, food/nutrition capture). **No longer deprioritized.***
- Components:
  - Pixel Watch + Fitbit (via `colinist@gmail.com` personal account, biometrics playbook §2) -> Google Fit/Health Connect -> `biometric_*` tables (S3 per §7.10/§7.11; `bp_readings`/`medication_log` also S3) per `biometrics-integration-playbook.md`.
  - Omron Evolv BP monitor -> Omron Connect -> Fit -> HC -> `bp_readings` (S3).
  - Medication: HA `input_boolean.bp_med_*` + n8n -> `medication_log` (S3), biometrics §B9; BP threshold alerts HA -> ntfy `gideon-alerts`, §B9.1.
  - mcp-biometrics extended with `bp_query`, `medication_query`, `hypertension_correlation`, `food_*`; hypertension dashboard (Metabase), §B10.
  - Food/nutrition per `nutrition-integration-playbook.md`: four input paths (Mealie cook-time, barcode/label OCR, receipt-extension, photo + VLM clarify) -> `food_log` (S2); OpenFoodFacts + USDA FoodData Central self-hosted mirrors on coliNAS; nightly rollup -> `biometric_daily.sodium_total`/`calories_consumed`/etc.; cross-domain joins to receipts/sleep/BP/medication.
  - Smart-scale deferred — manual weight entry.
- Success: RHR/HRV/sleep score/activity flow nightly (Fitbit gap closed via colinist workaround, biometrics §2); BP auto-ingested from Omron with configurable-threshold ntfy; medication adherence in hypertension dashboard; food logged via at least Mealie + barcode, sodium rolling up to `biometric_daily`; trend queries via mcp-biometrics with phone-tap auth per §7.10; "BP vs prior-night sleep vs prior-day sodium vs same-day med adherence" returns a usable chart.
- Time 29-38h (biometrics baseline ~10-14h, hypertension addendum +4-5h, BP/medication data model +1h, nutrition +14-18h).
- Output to user: clinical-grade tracking for an actual diagnosed condition. **Third "judge Gideon" milestone.**

### Phase 6 — Messaging & contacts
- Components: messaging per `messaging-integration-playbook.md` (Synapse + mautrix WhatsApp and Google Messages SMS/RCS bridges, Whisper voice-note transcription; iMessage out of scope); contacts table (homelab CRM, replaces Monica); mcp-messages + mcp-contacts; CardDAV via Radicale.
- Success: message history searchable; contacts canonical; "When did I last talk to X about Y?" answered. Time 10-15h.
- Output to user: communication memory integrated.

### Phase 7 — Smart home expansion
- Components: full HA expansion (lights, sensors, climate, presence); Bambu printer (ha-bambulab, bambu-mcp, BlenderMCP, Bambu Studio Flatpak); Ring HA (cloud API, §7.12); Ecobee HA (local after cloud pairing, §7.12); Google Home -> HA Assist voice; mcp-ha, mcp-n8n, mcp-homepage; mcp-tautulli (S3 watch history, requires Phase 3).
- Success: voice commands; HA automations fire; 3D prints submittable via Claude; watch-history queries (post-Phase 3); Ring/ecobee egress logged in ntopng per §7.12. Time 10-20h.
- Output to user: full smart home + printer + watch history.

### Phase 8 — Advanced polish (optional)
- 4K curation workflow (if needed), picture-to-3D (Tripo3D wrapper + §5.7.10 interlock), Pulsarr/Subgen, AI music curation (§3), registrar migration to Porkbun/Namecheap, performance tuning, anything uncovered. *Likely never built.* Time 5-10h or skipped.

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

## 1. Hardware inventory

### Purchased (in transit) — total ~$5,104

|Item|Cost|Where|Status|
|---|---|---|---|
|Gideon_AI — Minisforum AI X1 Pro-370 (64GB DDR5-5600 / 1TB NVMe, Ryzen AI 9 HX 370)|$1,509|store.minisforum.com|✅ Purchased|
|4× Seagate Exos X20 ST20000NM002C 20TB Manufacturer Recertified|$2,120|ServerPartDeals|✅ Purchased|
|coliNAS (UGREEN NASync DXP8800 Plus) 8-bay (i5-1235U, 8GB DDR5, dual 10GbE)|~$1,210|Amazon|✅ Purchased|
|goCoax MA2500D MoCA 2.5 2-pack (2.5GbE Ethernet)|~$145|Amazon|✅ Purchased|
|PPC/RiteAV MoCA PoE Filter (SNLP-1GCW)|$6.89|Amazon|✅ Purchased|
|RG-6 coax cable 3-pack|~$12|Amazon|✅ Purchased|
|Netgear MS305 5-port 2.5GbE unmanaged switch|~$100|Amazon|✅ Purchased|

### Already owned
- Gideon_Beast (NUC11 Beast Canyon) — specs in `gideon-BOM.md` §1
- ASUS ROG GT6 mesh — main router (fiber room) + GTC6 node (your room)
- AT&T fiber gateway — model TBD (likely BGW210, BGW320, or similar)
- APC Back-UPS Pro BR1500MS2 — 1500VA / 900W pure sine, USB shutdown signaling
- Bambu Lab printer — LAN-only / developer mode
- 12TB WD Elements (sealed, future cold spare candidate); 4× WD externals with 40TB+ media library
- Powered USB hubs (migration); Cat5e patch cables (enough for 2.5GbE at all planned runs)
- Plex Pass lifetime; Proton VPN Plus (active); thecol.in (Cloudflare DNS)

### Deferred (decide later, no immediate action)

|Item|Approx. cost|Trigger|
|---|---|---|
|2× TP-Link Kasa smart plugs|$30-40|Optional only (manual physical override); not a travel prerequisite, replaced by `lockdown.sh --hardlock` + trigger card (§7.5)|
|Kapton tape|$6|Only if shucking 12TB WD Elements as cold spare|
|5th Exos X20 (becomes 2nd parity)|$530|Locked: buy as the next drive after the 4 launch drives; deploy as 2nd parity in slot 8 (3+2) before any 4th data drive; 5+2 is reached at the 7th drive — see §4 Future expansion paths|
|coliNAS RAM upgrade 8GB → 64GB DDR5 SODIMM|$400-500+|Wait for DDR5 SODIMM prices to ease (AI-driven RAM crisis)|
|WD external disposition|$0|Post-migration: shuck and add to array vs keep as cold backup|
|DaVinci Resolve Studio license|$295 one-time|Only if regular video work — free covers ~95%|
|DrunkenSlug indexer invite|$15 donation|Passive wait; not blocking|

-----

## 2. Network stack

### Physical topology

```
┌─────────────────────────────────────────────────────────────────────────┐
│  AT&T Fiber drop                                                        │
│      │                                                                  │
│  AT&T Gateway (IP Passthrough mode enabled, Wi-Fi disabled)             │
│      │  [hands public IP to GT6]                                        │
│  GT6 Main Router (edge router: NAT, Proton VPN Fusion, DDNS, port fwd)  │
│   ├── 1GbE → MoCA Adapter A                                             │
│   │      │  [coax, PPC PoE filter at demarc]                            │
│   │      ▼                                                              │
│   │   MoCA Adapter B → GTC6 mesh node 1GbE port (your room)             │
│   │                          │                                          │
│   │                          └── GTC6 2.5GbE → Netgear MS305 switch     │
│   │                                                │                    │
│   │                                                ├── coliNAS (2.5GbE)     │
│   │                                                ├── Gideon_AI (2.5GbE) │
│   │                                                ├── Gideon_Beast (1GbE)       │
│   │                                                └── 1× spare         │
│   │                                                                     │
│   └── Wi-Fi 6 to phones, TVs, IoT in fiber-room area                    │
│                                                                         │
│  Bambu Lab printer — LAN-only / developer mode                          │
└─────────────────────────────────────────────────────────────────────────┘
```

### Logical / data network
- Public IP terminates at GT6 (after AT&T IP Passthrough). LAN: GT6 DHCP; AdGuard Home (Gideon_AI) primary DNS, 1.1.1.1 secondary.
- VPN: Proton VPN Plus terminates at GT6 via VPN Fusion (WireGuard); only qBittorrent/SABnzbd static IPs route via Proton, all else direct WAN. No gluetun container (router-level avoids fragility).
- Tailscale mesh: Gideon_AI, Gideon_Beast, coliNAS, phone, laptop; subnet router on Gideon_AI exposes whole LAN.
- Cloudflare Tunnel: outbound from Gideon_AI. No inbound ports on GT6 except 32400 (Plex).

### Bandwidth realities
- coliNAS ↔ Gideon_AI in-room: 2.5 Gbps full-duplex. Anything ↔ Gideon_Beast: 1 Gbps (1GbE only; PCIe expansion possible later). In-room → outside room: 1 Gbps (GTC6 backhaul 1GbE).
- MoCA GT6 ↔ GTC6: ~1 Gbps practical (adapters 2.5G-capable; router 1GbE ports bottleneck). Internet: AT&T plan speed.

### Pre-deployment AT&T config (do BEFORE anything else)
1. Identify AT&T gateway model + Device Access Code (sticker on device)
1. Note GT6 WAN MAC address
1. Browser to `http://192.168.1.254` → Firewall → IP Passthrough
1. Set: Allocation Mode = Passthrough, Default Server Internal Address = GT6 MAC, Passthrough Mode = DHCPS-Fixed
1. Disable AT&T gateway Wi-Fi entirely (both 2.4 and 5GHz)
1. Verify GT6 has public WAN IP
1. Configure DDNS on GT6: ASUS DDNS short-term, Cloudflare DDNS via ddclient on Gideon_AI once it's up

-----

## 3. Software stack — Gideon_AI (Minisforum AI X1 Pro-370)

Hardware: Ryzen AI 9 HX 370 (80 TOPS combined NPU+CPU+GPU), 64GB DDR5-5600 SODIMM (upgradable to 128GB), 3 M.2 slots (expandable to 12TB), dual 2.5GbE, USB4×2, OCuLink, BT 5.4. IDs: `gideon-BOM.md` §1.
Role: always-on backbone — user-facing services, *arr automation, small-model inference + repair agent, DNS, repair orchestration.

### Operating system + base
- Debian 13 (Trixie, kernel 6.12) — required: HX 370 / Radeon 890M / MediaTek WiFi 7 need 6.12; Bookworm 6.1 lacks support. Server install, no physical GUI. Install: `PHASE1-INSTALL-RUNBOOK.md` + `gideon-phase0-setup.sh`.
- Lean XFCE + TigerVNC (localhost-bound, via Tailscale/SSH tunnel) = the Claude Code build surface (§7.6, §12.1); details in "Remote desktop layer" below.
- systemd; UFW (deny incoming except SSH and Tailscale); fail2ban on SSH; unattended-upgrades (security); SSH key-only; service allows are added at deploy time (ufw base policy is Colin-only per §7.6): 32400/tcp Plex (WAN, paired with the GT6 port-32400 forward, see "Logical / data network"), 53 tcp+udp from 192.168.50.0/24 (AdGuard), 80/443 from 192.168.50.0/24 (Caddy; Caddy writes its allow-rules via its own config per §7.6, not via ufw commands).
- BIOS: auto power-on after AC restore, WoL enabled. LUKS full-disk encryption on 1TB NVMe (required by §7).

### Container runtime + management
- Docker CE + Compose v2; all containers `restart: unless-stopped`.
- Diun — update notices only; replaces Watchtower (locked; auto-update too risky). Autoheal — restarts unhealthy containers. Portainer CE — web UI.
- docker-socket-proxy (`tecnativa/docker-socket-proxy`) — allowlisted socket for MCP/repair agents (CONTAINERS=1, POST=1, IMAGES=1, NETWORKS=0, VOLUMES=0, EXEC=0).

### Networking layer
- AdGuard Home (Docker) — LAN DNS sinkhole + resolver (via GT6 DHCP; router secondary 1.1.1.1); upstream Cloudflare DoH; local records `*.local.thecol.in`, `*.home`; per-client rules (you / roommate / IoT / guests); blocklists AdGuard DNS filter, AdAway, EasyPrivacy. Supersedes Pi-hole (locked May 2, 2026).
- Tailscale (subnet router) + Magic DNS. cloudflared — Tunnel daemon, outbound only. ddclient — updates the DNS-only Plex-origin record (hostname pending Colin decision; NOT the Homepage/HA hostname) via Cloudflare API.

### Reverse proxy + SSL
- Caddy — internal proxy for `*.local.thecol.in` (Caddy vs Traefik still soft; Caddy is the lean pick); auto-cert via Cloudflare DNS-01.

### Power management
- apcupsd monitors APC BR1500MS2 via USB; wakeonlan for Gideon_Beast. Shutdown sequence: §4 Power management; outlets: §8.

### Media stack
- Plex Media Server — native install (NOT Docker); VAAPI transcoding on Radeon 890M; Plex Pass lifetime.
  - Remote: port 32400 forwarded on GT6 → `<plex-origin-host>:32400` (DNS-only, hostname pending Colin decision). NEVER proxied through Cloudflare (free-tier ToS §2.8 forbids proxied video).
  - Three libraries (locked May 2026): `Movies` (1080p, shared with friends/family); `Movies 4K` (4K HDR/Atmos, Colin's account only via Plex sharing — friends cannot see/browse/request; keeps remote 4K transcodes from melting the iGPU); `TV` (unified 1080p, no 4K TV library).
  - Colin's remote cap: "Original" at home, "8 Mbps 1080p" remote.
- Jellyfin (Docker) — secondary server, primary AI-agent target; same three libraries via Watchstate from Plex; sharing also restricts 4K to Colin.
- Tautulli (Plex stats/notifications), Streamystats (Jellyfin equivalent), Watchstate (Plex ↔ Jellyfin sync, webhook; use `WS_CLIENTS_JELLYFIN_FIX_PLAYED`) — all Docker.

### *arr stack (all Docker)
- Sonarr — TV, single instance, unified 1080p.
- Radarr — 1080p library; profile capped 1080p WEB-DL/BluRay; root `/mnt/storage/media/Movies/`.
- Radarr-4K (separate container + config) — prefers 2160p REMUX/WEB-DL, HDR10/Dolby Vision/Atmos; root `/mnt/storage/media/Movies-4K/`; same Prowlarr + SAB/qBit; tagged separately for Notifiarr TRaSH-sync (4K profile). Two instances = TRaSH standard.
- Lidarr — music. Prowlarr — indexer manager, shared by both Radarrs. Bazarr — subtitles; two instances, 1:1 per Radarr.
- Notifiarr Patron tier ($3 one-time) — TRaSH-Guides GUI sync REPLACES Recyclarr profile-sync (locked: running both conflicts); also notification hub. Recyclarr is OFF.
- Overseerr — requests; 4K toggle for Colin only, routes to Radarr-4K; non-admins: "Auto-Approve 4K" + "Request 4K" disabled by default; both Radarrs wired as separate servers. Jellyseerr — Jellyfin equivalent, same 4K-toggle config.
- Unpackerr (extracts RAR/7z/ZIP/ISO/FLAC+CUE); Decluttarr (stalled-queue cleanup; `TEST_RUN=true` first 1-2 weeks); FlareSolverr (Cloudflare bypass for indexers); cbr2cbz (RAR comics to CBZ for iOS).
- Kometa — Plex collections + overlays (phase not yet assigned: no Phase 3.5 exists in the phase model at L30; user to choose placement; small starter config). Posterizarr — artwork (after Kometa stable).
- Wizarr — invites grant `Movies` + `TV` only — never `Movies 4K` (locked; template excludes 4K).
- Maintainerr (Plex) / Janitorr (Jellyfin) — cleanup; 2-week dry-run minimum before enabling actions.
- Pulsarr — Plex watchlist -> Sonarr/Radarr (Phase 8, optional); routes to 1080p Radarr by default, 4K via curation below.
- Subgen + Bazarr-Whisper — subs for content with none (Phase 8, optional).

### 4K library curation (locked May 2026 — Movies only, TV is unified 1080p)
Three layered methods populate `Movies 4K` (all land in `Movies-4K`, Wizarr-invisible to friends):
1. Overseerr 4K toggle (primary) — request + flip toggle -> Radarr-4K (~3s per movie).
1. AI curation via n8n + Qwen3-14B (Phase 8, optional; after AI brain + Tautulli history live) — nightly: Tautulli movies watched past 90 days at 1080p; Qwen3-14B scores genre, director, visual reputation (action/sci-fi/cinematography lean YES; dialogue-heavy dramas lean NO), mem0 rewatch history, IMDB/TMDB specs (HDR? Atmos?); 5 ranked candidates/week.
   - Default: suggest, don't auto-fetch — ntfy `gideon-approvals` with 5 candidates, tap-to-approve each.
   - Graduation (after 4 weeks of accurate suggestions): auto-fetch up to 3/week; weekly storage cap 200GB.
1. Manual queue via Obsidian — `4k-wishlist.md`; n8n watches file, looks up TMDB ID, requests via Radarr-4K API.

Storage budget: ~10TB at 200 curated titles (4K WEB-DL ~30GB, REMUX ~70GB); 60TB usable on 3+1 (100TB at 5+2). Quarterly review: if 4K exceeds 15TB before 5+2, slow auto-fetch graduation.

### Download clients (Docker)
Routing (§7.7): SABnzbd and qBittorrent are the ONLY components routed through Proton VPN. *arr instances (Sonarr/Radarr/Radarr-4K/Lidarr), Prowlarr, Bazarr, metadata services run direct WAN (VPN-routing indexers gives no anonymity gain — paid identified accounts — and risks suspension). See §7.7.
- SABnzbd — primary Usenet. Newshosting (provider), NZBgeek (indexer, $20 lifetime), DrunkenSlug (indexer, if invite materializes).
- qBittorrent — fallback torrents; Proton via GT6 VPN Fusion static-IP routing; no gluetun.
  - VPN egress verifier (locked May 2026): n8n every 30 min hits `https://api.ipify.org` from inside the qBit container network namespace. If IP not in known Proton egress allowlist: (1) `docker stop qbittorrent` immediately; (2) Tier 1 ntfy alert with the leaked IP; (3) no restart until Colin clears `/opt/homelab/.qbit-vpn-failed`.
  - Three layers (zero tolerance for IP leak): GT6 VPN Fusion drops route on tunnel down (router kill switch); qBit "Use specified network interface" pinned to Proton tun; n8n verifier (active probe).

### Music — acquisition (Docker)
- Lidarr — via Prowlarr (Newshosting/NZBgeek/DrunkenSlug); falls back to qBittorrent (Proton-routed). Profile: AAC/V0/MP3 320 acceptable; FLAC preferred when readily available, not blocking.
- Lidarr Last.fm Import List (built-in) — monitors albums from Last.fm "loved tracks" + top artists; foundation for the Phase 8 behavioral track.
- ytmusicapi (custom container) — reads YT Music via stored browser cookie, read-only (never write scope); n8n polls nightly for Liked Songs + "keep forever" lists; cookie in Vaultwarden, refreshed every 6-12 months; foundation for the Phase 8 explicit track.
- No slskd / Soulseek (locked May 2026): needs persistent username visible to every peer; VPN doesn't fix it; conflicts with no-persistent-identity-to-peer-networks posture. Rare releases via Usenet + qBittorrent only; accepted loss.

### Music — library + playback
- Plex Music at `/mnt/storage/media/Music/` — primary library. Plexamp — primary player (radio/sonic-similarity, gapless, offline sync, Last.fm scrobbling).
- YT Music stays primary streaming (locked May 2026: Google behavioral-data correlation accepted).
- Last.fm = unified taste-signal feed, queryable via mcp-listening-history (S3, same governance as Plex watch history); clean username unconnected to real identity (project email alias, no real name/picture/social graph).
- Scrobbling: Plexamp native; YT Music via `web-scrobbler` browser extension; mobile via `Pano Scrobbler` Android app.

### Music — metadata + organization
- beets (Docker) — MusicBrainz correction, two modes: (1) one-shot migration (Phase 2) on library migrated from WD externals — clean Artist/Album/Track, MusicBrainz IDs, embedded art, normalized tags, manual review for ambiguous matches; (2) watch-folder (post-migration) on `/mnt/storage/media/Music/_incoming/` (Lidarr import target), re-tags before Plex indexes: Lidarr → beets → Plex.
- MusicBrainz Picard (CLI, one-offs) for manual disambiguation.
- Library structure (locked):

```
/mnt/storage/media/Music/
├── Artist Name/
│   ├── Album Name (Year)/
│   │   ├── 01 - Track Name.flac
│   │   ├── 02 - Track Name.flac
│   │   └── cover.jpg
```

### Music — AI curation (Phase 7e, two tracks running in parallel)
Track 1 — Behavioral (implicit): Last.fm scrobbles + quarterly YT Music Google Takeout backfill.
- Lidarr's built-in Last.fm Import List (no custom code): pulls "loved tracks" + top-N artists on Lidarr's native schedule; albums covered are monitored automatically; set-and-forget.
- n8n: repeat-listen tracks (>5 plays in 30 days) whose album isn't monitored -> ntfy `gideon-approvals` "tap to add this album to Lidarr archive."

Track 2 — Explicit (curated playlist sync): ytmusicapi polled nightly by n8n; allowlist `/opt/homelab/config/ytmusic-playlists.yml` — initial "Liked Songs" + playlists tagged "🎵backup" (config edit, not code). Per track:
1. Resolve via MusicBrainz API to canonical artist + album
1. Group by album; dedupe against current run + Lidarr monitored set
1. High-confidence (>90%): push album to Lidarr as monitored; log to Postgres `music_curation_log`
1. Ambiguous (singles vs album, deluxe, regional): ntfy `gideon-approvals` with tap-to-pick options
1. No MB match (topic-channel/fan uploads, official-not-on-MB): Tube Archivist queue; archived as the source video at `/mnt/storage/media/YouTube/music/` rather than as canonical Lidarr tracks (preserves the version Colin loves)

Shared:
- Same suggest -> graduate-to-auto pattern as 4K (auto-add after 4 weeks of accurate suggestions); auto-add cap 50 albums/week combined, tunable.
- Both tracks log to `music_curation_log` (audit + dedup); Lidarr calls idempotent.
- Disambiguation queue cleared via ntfy taps or decision-queue Homepage widget (orchestration playbook).
- Lidarr acquisition is the bottleneck: 200 albums yield 60-80% over weeks (thin Usenet music coverage); rest stay "monitored, not yet acquired". Acceptable.

### Comics + ebooks (Docker)
- Mylar3 (comics), Kavita (comics + ebook reader), Calibre + calibre-web (ebooks).

### Auto-transcoding
- Tdarr Server (Docker) on Gideon_AI; Tdarr Node on Gideon_Beast (NVENC) and Gideon_AI (iGPU).
- HEVC on 1080p library (RTX 3080 has no AV1 hardware encode; 50TB → ~25TB target via HEVC, not AV1): TV `/mnt/storage/media/TV/` and 1080p Movies `/mnt/storage/media/Movies/`.
- Hard exclusion: `/mnt/storage/media/Movies-4K/**` — Tdarr never touches the 4K library (excluded in Tdarr library config).

### YouTube archival
- Tube Archivist — locked. Pinchflat — alternative if TA too heavy. Strict per-channel retention to avoid runaway disk.

### AI brain — local inference (Docker)
- Ollama — runtime. Always-on on Gideon_AI CPU/iGPU: bge-m3 embeddings (always local), Qwen3-14B Q4 (~9GB) for Fixer agent + routine inference. Larger models on Gideon_Beast RTX 3080 via networked Ollama when awake.
- Open WebUI — chat + RAG + doc upload. AnythingLLM — NotebookLM-style RAG. mem0 — persistent memory (retention per §7).
- LiteLLM — routes local Ollama vs Anthropic API (Sonnet 4.6 / Haiku 4.5), domain-aware rules per §7.2.

### Web search subsystem (SearXNG)
*Phase 2 scope (May 2026).* Qwen3-14B has a fixed cutoff; local lookups also save Claude tokens.
- SearXNG (Docker) — self-hosted metasearch (Google/Bing/DuckDuckGo/Brave etc.); no API keys, per-query cost, or tracking. Backend for Open WebUI native web search (config toggle) and mcp-searxng (agentic flows + Claude Code).
- Gotcha: scraped engines rate-limit/block (Google throttles; thin/empty results) — enable many engines. Optional fallback Brave Search API: free tier killed Feb 2026; now $5/month credits (~1000 queries), card required; only if SearXNG insufficient (queries carry no personal data).
- Ceiling: good for simple lookups (hours, prices, release dates, weather, scores); weak at multi-source synthesis; no replacement for cloud routing on hard reasoning.
- LiteLLM rule (Phase 2): current-info query + low complexity -> local Qwen + SearXNG, not Claude.
- Governance: queries not classified personal data (no S3); standard service governance (CF Access / Tailnet, monitored per §7.12); no per-call grant. Build ~2-3h.

### Vision-language model (VLM) — Phase 2 STRETCH goal
*Locked May 2026. Build only if core Phase 2 lands with time to spare, else slips to Phase 3.* Adds VQA (Qwen3-14B is text-only); distinct from OCR (Paperless-ngx + OCRmyPDF) and Immich CLIP search.
- Model: Qwen-VL 7B class (Qwen3-VL or Qwen2.5-VL); fallback Llama 3.2 Vision 11B.
- Where: Gideon_AI APU runs 7B slowly (basic always-on use); Gideon_Beast RTX 3080 runs 7B-11B fast, on-demand only (wake + §5.7 preemption). Basic -> APU; heavy -> Beast when awake. LiteLLM routes image-bearing queries to the VLM endpoint.
- Ceiling: decent at describe/classify/read-sign/basic VQA; will NOT match Claude on subtle visual reasoning. Required backend for nutrition Path D dish-photo logging (§6.6). Without it, image-bearing S2/S3 content is not analyzed (nutrition Path D uses the manual form); images never go to Anthropic.
- Build ~2-3h (model pull + Ollama config + LiteLLM rule).

### Productivity (Docker)
See "Productivity (consolidated)" below.

### PDF tooling (Docker + native)

|Tool|Where|Role|
|---|---|---|
|Stirling-PDF|Docker, `pdf.thecol.in`|Merge/split/OCR/compress/convert/redact/sign/encrypt; batch|
|Paperless-ngx|Docker, `paperless.thecol.in`|OCR + searchable archive; watch-folder ingest; tags/correspondents/types; sensitive docs|
|Okular|Flatpak, XFCE + GNOME|Reader/annotator, forms, signing|
|Evince|Flatpak, GNOME (Gideon_Beast default)|Lightweight viewing|
|Xournal++|Flatpak, both|Hand/stylus annotation|
|OCRmyPDF|CLI, Gideon_AI (Paperless uses internally)|One-off OCR|
|pdftk / poppler-utils|CLI, both|Split/merge/extract pages|

Workflow: sensitive docs (tax, medical, IDs, contracts) -> Paperless watch folder -> OCR -> tagged -> B2 backup; one-off -> Stirling-PDF; read/annotate -> Okular or Xournal++; scripted batch -> OCRmyPDF + pdftk.

### Office suite tooling

|Tool|Where|Role|
|---|---|---|
|LibreOffice|Flatpak, Gideon_AI + Gideon_Beast|Primary suite; opens .docx/.xlsx/.pptx faithfully|
|OnlyOffice Document Server|Docker, Gideon_AI (deferred)|Browser collaborative editing (Seafile/Nextcloud); only if needed|
|OnlyOffice Desktop Editors|Optional Flatpak|Better .docx fidelity; if exchanging with MS Office users|

### Smart home (Docker)
- Home Assistant + HACS; ha-bambulab (Bambu via LAN/developer mode); apcupsd integration (UPS state); Mosquitto MQTT.
- Native HA MCP server (built-in 2025.2+) for runtime control + homeassistant-ai/ha-mcp for build-time config-as-code (run BOTH; complementary).

### Voice
- Google Home -> HA Assist -> AI brain via webhook (existing hardware). Self-hosted Whisper/Piper deferred indefinitely (Whisper used on Gideon_Beast for voice-note transcription per messaging playbook).

### 3D printing support
- Spoolman — filament inventory. OctoEverywhere — remote print monitoring (cloud-assisted; Bambu LAN mode keeps printer local-only).

### Workflow automation
- n8n (Docker) — deterministic glue + self-healing orchestrator; systemd watchdog outside n8n restarts it (n8n can't fix itself). All workflows exported as JSON to git in Forgejo (replaces standalone Obsidian Git).

### Code hosting + CI
- Forgejo (Docker) at `git.thecol.in` — Gitea soft fork, GPL, single Go binary, ~400MB RAM idle; mirrors `~/homelab/`, n8n exports, Obsidian vault, MCP wrapper source, nightly Syft SBOMs.
- Forgejo Actions runner (Docker, single node) — SBOM-on-push per Compose change, n8n export lint, signed-commit validation.
- SOPS + age — `.env` files committed encrypted; age keys Shamir 2-of-3 (same as restic key, §7.5).

### Security
- Crowdsec (Docker) — reputation blocking in front of CF-exposed services; Cloudflare Workers Bouncer drops bad IPs at CF edge before Access OAuth.
- Falco 0.43+ (Docker, eBPF, no kernel headers) on Gideon_AI + Gideon_Beast — default + custom rules: shell-spawn-in-container, sensitive-file-read, privileged-container creation, suspicious .pth writes (TeamPCP-style persistence), MCP wrapper scope violations; falcosidekick -> ntfy three-tier.
- Syft — nightly CycloneDX SBOMs per Compose stack, pushed to Forgejo. Grype — CVE scan against SBOMs.
- OSV-Scanner (Google, signed releases) — `requirements.lock` scanning (esp. LiteLLM, mautrix); replaces Trivy as primary pending trust recovery (TeamPCP compromise of `aquasecurity/trivy` GitHub Actions, March 2026).
- Cosign — verify signed images on pull via Compose pre-pull hook (Plex, Jellyfin, Immich, Vaultwarden, Caddy, mautrix bridges sign as of 2026).
- Lynis — monthly hardening audit via systemd timer, diffed in Obsidian.
- AdGuard egress rule: block outbound port 53 for any container except AdGuard (prevents DNS-tunneling exfiltration).

### Monitoring + observability (Docker)
- Homepage (gethomepage.dev) at `home.thecol.in` — YAML-config, single observability surface.
- Uptime Kuma — availability, admin UI at `status.thecol.in` (Cloudflare Access base scope; the only public status page is `plex-status.thecol.in`, §6.2). Beszel — CPU/RAM/disk, all 3 machines via agents. Scrutiny — S.M.A.R.T. (coliNAS drives, Beast NVMes). Loki + Grafana Alloy (log shipper; replaces Promtail) — central logs. Dozzle — Docker logs.
- ntfy (self-hosted at ntfy.thecol.in; not the public ntfy.sh) — three alert tiers mapped onto the four §6.1 topics:
  - Tier 1 (critical, wake-me-up): drive SMART pre-fail, RAID degraded, FS >95% (any filesystem) or >90% still full after the §6.2 disk-fill autoclean, Gideon_AI offline, Plex/Jellyfin completely down, Falco CRITICAL -> ntfy with sound (Discord fallback only if ntfy undelivered; non-S2/S3 content only)
  - Tier 2 (important, hours): container restart loop, disk >85%, backup failed, cert <14d, VPN disconnected on download containers, Falco WARNING -> `gideon-alerts` (sound + push per §6.1; respond within hours) + persistent Uptime Kuma indicator
  - Tier 3 (FYI, weekly digest): container update available, SMART attribute changed, routine backup ok, slow trends, retention purges, MCP scope grants -> `gideon-digest` weekly roll-up (Sunday 07:00, silent)
- Langfuse (Docker) at `langfuse.thecol.in` — LLM tracing/eval, self-hosted Postgres; instruments Reviewer (Haiku) + Fixer (Qwen3-14B) + LiteLLM proxy (explains why Reviewer approved a Tier B action). ClickHouse-acquired Jan 2026, mature. S2/S3-tainted calls: trace metadata only (no prompt/response body); trace DB class S2 (local-only, never S4).

### Productivity (consolidated — supersedes Linkding/Readeck/ArchiveBox/Mealie-secondary)
- Vaultwarden — Bitwarden-compatible; deploy early. NEVER exposed via MCP (locked, non-negotiable). Passkey provider for FIDO2/WebAuthn (§7.5).
- Obsidian LiveSync + CouchDB — vault sync; also stores AI memory + repair-agent notes.
- Mealie — recipes (locked; Tandoor not added); highest-accuracy §6.6 nutrition input (cook-time logging pulls per-serving nutrition).
- Karakeep (Docker) at `karakeep.thecol.in` — replaces Linkding + Readeck + ArchiveBox; AI tagging via local Qwen3-14B embeddings; AGPL, Next.js + Postgres + Meilisearch; full-text search; JSON export.
- Miniflux — RSS (kept; Karakeep doesn't replace RSS UX). Paperless-ngx — OCR archive (tax/medical/IDs/legal/journal); primary PDF intake.
- Seafile — private cloud (supplements Google Drive). Syncthing (Docker) — p2p sync (Obsidian backup mirror to phone, Pixel photo intake before Immich). Immich — photos (tool locked; Ente/PhotoStructure not added; deployment timing open per the Photo strategy row in §15; Google Photos stays primary).
- AI organizer — watches `Seafile Inbox/`, local Qwen3-14B routes files (Seafile Inbox can hold S3 documents; Anthropic never sees file contents).
- Radicale (Docker) at `caldav.thecol.in` — CalDAV/CardDAV, ~50MB Python; syncs alongside Google Calendar via DAVx5 on Pixel; primary if leaving Google. Foundation for planned `mcp-calendar` (S2) and Phase 6 contacts table (homelab `contacts` table is the CRM — Monica cut May 2026, §15).
- ActivityWatch cut May 2026: fragmented per-device data, dubious value (§15).

### PDF tooling additions
- Gotenberg (Docker, ~100MB RAM) — HTTP API converting HTML/Office/Markdown to PDF; n8n receipt pipeline uses it for Gmail receipts before Paperless ingestion.

### SMTP relay
- Postfix (Docker, null-client relay) — n8n / *arr / system notifications to Google Workspace SMTP; one virtual user per service (`n8n@`, `arr@`, `system@`), avoiding SMTP credential sprawl in Vaultwarden.

### Voice
See Voice above (Wyoming Whisper/Piper cut May 2026, §15: Google Home → HA Assist covers in-home voice; self-hosted stack was a never-happening "offline alternative"). Whisper-large-v3 voice-note transcription (Gideon_Beast, messaging playbook) stays in scope; cut applies only to HA voice-assistant path.

### Backup
- Restic → Backblaze B2 (encrypted, dedup, point-in-time); replaces rclone/Duplicacy (locked). autorestic schedules Restic.
- Kopia → Hetzner Storage Box (~$4/mo), own scheduler — different repo format, bug surface, provider; avoids all eggs in one B2 basket.
- Scope: Vaultwarden DB + monthly export, Paperless docs, Seafile data, HA config, Obsidian vault, all Docker compose + .env, AdGuard config, n8n workflows + encryption key, Postgres dumps for receipts/messages/biometrics/Firefly/food (per playbooks + §6.4 + §6.6), Forgejo data + repos, Karakeep DB, Radicale data.
- Restic key + Kopia key + Authy backup password + Vaultwarden master + n8n encryption key -> single recovery bundle, Shamir 2-of-3 per §7.5.
- Restore drills: weekly random-file (systemd timer); quarterly full-tree; yearly cold restore from paper Shamir (cadence defined here).

### Remote desktop layer (three methods, all on Gideon_AI)
Base: XFCE (~300MB idle), no display manager (XFCE launched by vncserver@1.service for the install ADMIN_USER), TigerVNC on display `:1` (port 5901, localhost-bound). All three can run simultaneously; three because access contexts differ (client app vs tailnet-only vs browser-only).

|Method|Client / device|Port / path|Use case|
|---|---|---|---|
|1. RustDesk (daily driver)|RustDesk client on Gideon_AI + Mac (M1 personal, M4 work where allowed), iPhone, Android, Windows, Linux|Self-hosted Docker relay on Gideon_AI; hbbs 21115, 21116 (tcp+udp), 21118; hbbr 21117, 21119 (Tailscale/LAN only; no GT6 forward); `remote.thecol.in` (CF Tunnel for rendezvous; relay direct via Tailscale/LAN)|Best WAN performance; audio, clipboard, file transfer; zero data leaves your domain. Relay dies -> Method 2|
|2. Tailscale + VNC (no-install fallback)|macOS Finder → Connect to Server → `vnc://localhost:5901 (after `ssh -L 5901:localhost:5901 <admin>@gideon-ai`)`; iOS Jump Desktop / RealVNC Viewer; Linux Remmina / TigerVNC viewer|TigerVNC bound to localhost only (-localhost yes), reached via SSH tunnel over Tailscale (not LAN, not public)|When RustDesk broken/uninstallable; native Mac Screen Sharing. Slower over WAN, no audio, basic clipboard, no file transfer. Tailscale down -> Method 3|
|3. KasmVNC (browser-only)|Any browser|Docker on Gideon_AI, `desktop.thecol.in` behind Cloudflare Access (SSO + TOTP: email magic link / Google OAuth)|Work laptop (no installs beyond Claude Desktop/Code), hotel kiosks, friend's machines. Worst performance; dies if CF Tunnel down|

XFCE apps: Bambu Studio (Flatpak, headless slicing without Mac), OrcaSlicer (Flatpak), Firefox, VS Code, Thunar, htop / btop / glances, all §5b user-specified apps, standard XFCE utilities.

Hardening: TigerVNC bound to localhost only (SSH tunnel over Tailscale; never 0.0.0.0); KasmVNC behind Cloudflare Access, never directly exposed; RustDesk relay uses encryption keys (not trust-on-first-use); all three require tailnet membership OR Cloudflare Access SSO — nothing publicly reachable without auth.

-----

## 4. Software stack — coliNAS (UGREEN DXP8800 Plus)

- **Hardware:** i5-1235U (10C/12T), 8GB DDR5 stock, 128GB internal SSD (OS), 8 SATA bays + 2 M.2 NVMe, dual 10GbE, dual TBT4. IDs/serials/slots: `gideon-BOM.md` §2.
- **Drives at launch:** 4× Seagate Exos X20 20TB Manufacturer Recertified; 60TB usable, 1-parity SnapRAID (4 bays empty).
- **Role:** storage backbone; NFS source for Gideon_AI + Gideon_Beast; light Docker only.

### Operating system

- UGOS Pro (Debian-based). Stay on UGOS; TrueNAS Scale only if UGOS proves limiting (preserves drives, reformat boot SSD only).
- Auto Power On after AC restore: enabled (default off; Control Panel → System → Power).
- SSH key auth, root login disabled. Address 192.168.50.100 via GT6 DHCP reservation (BOM §3); one 10GbE port in use linking at 2.5GbE through the MS305; second port unused. Tailscale (UGOS app store or Docker fallback). TRIM weekly via `fstrim.timer`.
- Used: file manager, SSH, Docker. Disabled: UGOS BitTorrent (qBit on Gideon_AI), UGOS photo app (Immich on Gideon_AI if deployed).

### Pre-deployment burn-in (mandatory before trusting drives)

- `badblocks -wsv` on all 4 drives in parallel, 4-6 days; Linux machine with drives attached directly (fastest) or UGOS via SSH.
- Reallocated/pending sectors or read errors -> RMA before adding to array. Record baseline SMART per drive.
- Done — results in `gideon-BOM.md` §2.

### Storage architecture

- Slots 1-3 (60TB raw): mergerfs pool, ext4 each. Slot 7 (20TB, /dev/sdd): SnapRAID parity, ext4; slot 4 is an empty reserved data slot (gideon-BOM.md §2). System SSD (128GB): UGOS + Docker volumes.
- M.2 NVMe ×2 (empty): future cache pool for Plex metadata + transcode buffer (deferred until pain).
- ext4 everywhere (SnapRAID compat; no CoW needed).

**mergerfs:**

- `/mnt/disk1`, `/mnt/disk2`, `/mnt/disk3` pooled at `/mnt/storage`; `category.create=mfs`; `func.getattr=newest`.
- NFS: `cache.files=partial`, `nfsopenhack=git`, `inodecalc=path-hash` (required for *arr hardlinks over NFS).
- Drop caches periodically via cron (stale handles). Hardlinks work across pool (critical for *arr atomic moves).

**SnapRAID:**

- `/etc/snapraid.conf`; the slot-7 parity drive protects the slot 1-3 data drives.
- `snapraid-aio-script` (or `snapraid-runner`): nightly `snapraid sync`; weekly `snapraid scrub` (8% of array/run = full ~12 weeks).
- Pre-sync abort if >500 deletions or >5000 changes (ransomware/accident guard).
- Email/ntfy on completion + errors. Content files mirrored to multiple drives.

**Directory structure under `/mnt/storage`:**

```
/mnt/storage/
├── media/
│   ├── movies/
│   ├── tv/
│   ├── music/
│   ├── comics/
│   ├── books/
│   ├── audiobooks/
│   └── youtube/
├── downloads/
│   ├── incomplete/
│   └── complete/
├── backups/
│   ├── nas-snapshots/
│   └── docker-volumes/
└── seafile-data/
```

⚠️ `downloads/` and `media/` MUST be on the same filesystem (the mergerfs pool) for *arr hardlink moves; splitting breaks hardlinks and doubles storage.

### Disk health monitoring

- `smartctl` on UGOS -> Scrutiny agent -> Scrutiny server on Gideon_AI.
- SMART short test nightly per drive (5 min); long monthly per drive (~24h, array idle).
- Tier 1 alerts: reallocated sectors, pending sectors, uncorrectable errors, temperature >50°C, current pending sector count change.

### NFS exports

- `/mnt/storage/media` -> Gideon_AI + Gideon_Beast (same mount paths). `/mnt/storage/downloads`, `/mnt/storage/backups` -> Gideon_AI only. `/mnt/storage/seafile-data` -> Gideon_AI only (Seafile container reads it). `/mnt/storage/nutrition` (read-only) -> Gideon_AI only (OpenFoodFacts/USDA mirrors, §6.6).
- Client mount options: `nfsvers=4.2, hard, intr, rsize=1048576, wsize=1048576, _netdev, x-systemd.automount, x-systemd.idle-timeout=600`
- User mapping: `anonuid=1000, anongid=1000` to match *arr PUID/PGID, OR NFSv4 idmapping on both ends.
- `/etc/exports`: `no_subtree_check, async`.

### Media folder layout (locked May 2026)

```
/mnt/storage/media/
├── Movies/                    ← 1080p, shared library (friends/family see this)
│   └── Inception (2010)/
│       └── Inception (2010) - 1080p.mkv
├── Movies-4K/                 ← 4K HDR/Atmos, Colin's account only
│   └── Inception (2010)/
│       └── Inception (2010) - 2160p.mkv
├── TV/                        ← unified at 1080p (no 4K TV library)
│   └── Severance (2022)/
│       └── Season 01/
├── Music/
├── Comics/
├── Books/
└── YouTube/                   ← Tube Archivist
```

- SABnzbd/qBit complete to `/mnt/storage/downloads/`; *arr hardlinks (not moves) into `/mnt/storage/media/[Movies|Movies-4K|TV]/`. Radarr and Radarr-4K must use the same downloads volume.
- Movies and Movies-4K can coexist for same title (separate folders, separate Plex libraries).

### What runs locally on coliNAS (Plex DB exception)

**Critical:** Plex database lives on Gideon_AI local NVMe, NOT NFS (poor performance, corruption-prone); only media files on coliNAS via NFS. Same for Sonarr/Radarr/Jellyfin databases: DBs on local NVMe, content on NFS.

### Light Docker services on coliNAS

- Beszel agent -> Beszel server; Scrutiny agent -> Scrutiny server; Alloy -> Loki (syslog + Docker logs); all on Gideon_AI.
- No heavy services (M.2 slots for hot caches). Phase 5 exception: OpenFoodFacts + USDA nutrition-DB mirrors (~42GB) on coliNAS, served over NFS (data files only) — see §6.6.

### Existing media library migration (Phase 2)

~40TB+ across 4 WD externals; biggest wall-clock task. Why migrate: re-downloading 40TB+ would take weeks and burn indexer hits + Usenet retention.

1. Powered USB hub on Gideon_AI (already owned); plug WD externals in one at a time.
2. `rsync -avh --progress --info=progress2 /mnt/wd-external-N/ /mnt/storage/media/[appropriate-folder]/`
3. Per drive: `find /mnt/storage/media/[folder] -type f | wc -l` to verify count; spot-check 10-20 files.
4. Do NOT reformat the WD externals; keep as offline cold backup.
5. Repeat for all 4 (~2-3 days background rsync per drive at USB 3.0).
6. After full migration: initial `snapraid sync`, then first `snapraid scrub`.

**Post-migration disposition (deferred; decide post-build based on comfort with parity-only protection):** A keep externals labeled in a drawer as cold backup; B shuck sealed 12TB WD Elements as the next data drive (after the 2nd parity is in) (needs Kapton tape for 3.3V pin issue); C shuck multiple externals as extra data drives (big capacity boost, loses cold backup).

### Local snapshots

- rsnapshot to `/mnt/storage/backups/nas-snapshots/`: `/mnt/storage/seafile-data` (daily, weekly, monthly); `/mnt/storage/backups/docker-volumes` (daily); UGOS system config (weekly).
- coliNAS is NOT a backup (primary storage with parity). Offsite backups go to B2 from Gideon_AI.

### Power management

- APC UPS USB cable goes to Gideon_AI (coliNAS gets no USB); apcupsd on Gideon_AI monitors battery.
- At ~20% battery, apcupsd:
  1. Sends SSH command to coliNAS: `sudo shutdown -h +1 "UPS low battery"`
  1. Waits 90 seconds for coliNAS to flush + shutdown
  1. Initiates clean shutdown of Gideon_AI itself
- Auto-power-on after AC restore enabled on both.
- Estimated runtime at ~150W combined load: 40-60 minutes before shutdown trigger.

### Future expansion paths

|Expansion|When to add|Notes|
|---|---|---|
|**5th drive as 2nd parity** (2-parity SnapRAID)|Next drive purchased (before any 4th data drive)|**Locked trajectory: 3+1 → 3+2 (5th drive) → 5+2 (7th drive) → 6+2 (8th drive, final).** Trigger on capacity OR confidence, whichever first|
|Drives 6-8 (more 20TB Exos)|When >85% full on 5-drive array|Final: 6 data + 2 parity = 120TB usable, survives 2 simultaneous failures|
|M.2 NVMe SSD cache pool|When Plex metadata thrashing or transcode buffer grows|Move `Cache/PhotoTranscoder` and `Media/localhost/*` first|
|RAM upgrade 8GB → 64GB SODIMM|When DDR5 SODIMM prices ease (AI-driven RAM crisis)||
|10GbE network upgrade|When Gideon_AI + Gideon_Beast both have 10GbE NICs and a 10GbE switch is justified||
|TrueNAS Scale migration|Only if UGOS proves limiting; preserves drives, reformat boot SSD||

**URE math:** Exos X20 spec 1 URE per 10^15 bits; 20TB drive read = 1.6×10^14 bits = ~14% URE probability per drive. 1-parity rebuild reading 3 surviving data drives = ~36% chance of ≥1 URE (file-level loss with SnapRAID, not whole-array). 2-parity recovers it from the second parity stripe. **2-parity is the locked target before the 4th data drive.**

-----

## 5. Software stack — Gideon_Beast (NUC11 Beast Canyon)

**Hardware:** i9-11900KB (8C/16T), 64GB RAM, RTX 3080 10GB (Ampere — HEVC NVENC, no AV1 encode), Samsung 980 Pro 500GB (boot) + Kingston NV2 1TB (data/games), 1GbE. Details: `gideon-BOM.md` §1.

**Role:** on-demand workstation: Steam, GPU LLM when awake, Tdarr NVENC node, Bambu Studio host, opportunistic GPU compute. **Whisper-large-v3 voice-note transcription per messaging playbook (RTX 3080 has the 10GB VRAM).**

### Operating system

- **Bazzite-GNOME-Nvidia** (atomic Fedora-based), `bazzite-gnome-nvidia-stable.iso`. GNOME over KDE (locked: cleaner Wayland-Nvidia). Nvidia drivers, Steam, Lutris, Heroic, ProtonUp-Qt preinstalled.
- Updates `rpm-ostree upgrade` (atomic, easy rollback). BIOS: Power On after AC loss, WoL enabled.
- GPU power limit: `nvidia-smi -pl 250` (down from 320W default).

### GNOME extensions (post-install QoL)

- Dash to Dock; AppIndicator/KStatusNotifierItem Support (tray icons: Discord, Steam, Tailscale); Caffeine (prevent sleep during long transfers/transcodes/Tdarr runs).

### Networking

- Tailscale (full mesh, joins on boot); NFS client mounts coliNAS at same paths as Gideon_AI (`/mnt/storage/media`, etc.); SSH server (key-based via Tailscale).
- Beszel agent -> Gideon_AI; Scrutiny agent (NVMe S.M.A.R.T.); Alloy -> Loki on Gideon_AI.

### Gaming

- Steam + Proton-GE via ProtonUp-Qt; Lutris; Heroic (Epic + GOG); MangoHud; Gamescope (handheld-mode games). Steam library restored fresh after Bazzite install (acceptable per project decisions).

### Game streaming (Sunshine host)

- **Primary gaming mode:** couch streaming to NVIDIA Shield, NOT the Gideon_Beast desktop (shapes §5.7 interlock). NVIDIA deprecated GameStream in 2023, hence Sunshine + Moonlight.
- **Sunshine** (host): desktop or individual games; lower latency and better codec control than Steam Link, not limited to Steam titles. Install Flatpak `dev.lizardbyte.app.Sunshine` (cleaner on immutable Bazzite) or RPM. GPU encode RTX 3080 HEVC NVENC (no AV1 on Ampere). Web UI for pairing + app config, behind Tailscale.
- **Moonlight** (client): NVIDIA Shield (primary), iPads (secondary). **Steam Link:** free fallback.
- **Wake path:** Moonlight wakes Gideon_Beast via Wake-on-LAN; WoL must be configured for Moonlight specifically, not just Gideon_AI/phone wake.
- **Prep-command hook:** Sunshine runs a command on stream-session start; checks GPU-job flag, drives ntfy decision flow (§5.7.10).

### 3D printing

- Bambu Studio and OrcaSlicer (Flatpak); LAN-only printer access via Bambu developer mode.

### AI / GPU compute

- Ollama (Docker `--gpus all`) — networked endpoint for Gideon_AI's Open WebUI. 14B-class models when awake (Llama 3.2 14B, Qwen 2.5/3 14B, DeepSeek-R1 distills); falls back to Gideon_AI local models when asleep.
- CUDA toolkit; PyTorch + transformers in venv/conda.
- **Whisper-large-v3** (Docker, queue-driven via n8n): voice-note transcription for messaging playbook; drains queue on WoL wake, sleeps when empty.

### Tdarr node

- Tdarr Node (Docker) -> Tdarr Server on Gideon_AI; HEVC re-encode via NVENC (no AV1 on Ampere). Runs only when awake; jobs queue when offline.

### Sleep + wake policy

- 30 min idle -> suspend. WoL from Gideon_AI, phone, OR Moonlight client (Shield/iPad); Moonlight is primary, verify WoL from Moonlight during build.
- Asleep: Tdarr jobs queue; Open WebUI falls back to Gideon_AI smaller models; Whisper queue grows on Gideon_AI, drains on wake; Steam unavailable.
- Saves ~$15/mo vs Windows-always-on. Awake-but-user-active: §5.7.

### 5b. User-specified apps (Linux-native or Docker, on both machines)

|App|Gideon_AI (XFCE)|Gideon_Beast (Bazzite-GNOME)|Install method|Server-side pair / automation|
|---|---|---|---|---|
|**Handbrake**|✅ Flatpak|✅ Flatpak|`flatpak install fr.handbrake.ghb`|Tdarr handles library-wide automation|
|**LibreOffice**|✅ Flatpak|✅ Flatpak|`flatpak install org.libreoffice.LibreOffice`|OnlyOffice (Docker, Gideon_AI) for Seafile collab editing (deferred, if needed)|
|**Blender**|✅ Flatpak|✅ Flatpak (GPU-accelerated)|`flatpak install org.blender.Blender`|BlenderMCP add-on for Claude; RTX 3080 does Cycles renders. OpenSCAD (community MCP) alongside if wanted|
|**GIMP**|✅ Flatpak|✅ Flatpak|`flatpak install org.gimp.GIMP` (GIMP 3.0 stable as of 2025)|No MCP; pairs with AI image organizer for `Seafile Inbox/`; Beast for heavy GEGL filters. Krita alongside|
|**DaVinci Resolve**|Heavyweight — install, limited use|✅ natural home (RTX 3080)|.deb from blackmagicdesign.com via MakeResolveDeb script, or Distrobox on Bazzite (cleaner)|Tdarr makes proxies; renders to Seafile or coliNAS. Studio ($295 one-time) unlocks H.265/AV1 hardware encode|
|**VLC**|✅ Flatpak|✅ Flatpak|`flatpak install org.videolan.VLC`|Plex/Jellyfin stream server-side; VLC ad-hoc. mpv (or Celluloid) alongside for Wayland on Beast|
|**Warp Terminal**|DEB/AppImage|DEB/AppImage|Native Linux release, warp.dev|Built-in MCP; configure Cloudflare Workers MCP gateway in Agent Mode like Claude Desktop. For server admin|
|**Mylar3** (*arr for comics)|✅ Docker (main stack)|N/A|LinuxServer.io image|Pairs with Kavita; cbr2cbz converts RAR comics to CBZ for iOS readers|

**Hueforge:** removed (no native Linux build; Wine too fragile).

**Deliberately NOT installed:** Docker Desktop on macOS; browser-based LibreOffice (OnlyOffice/Collabora) unless collaborating on Office docs; SMPlayer (mpv/Celluloid covers); headless Blender render farm (Beast awake handles renders).

**MCP coverage for these apps:** Handbrake none (GUI-only; Tdarr MCP Tier 2 covers automation); LibreOffice none (Paperless-ngx MCP covers search); Blender ✅ BlenderMCP (Tier 1); GIMP none (scriptable via Script-Fu and `gimp-console`); DaVinci Resolve none (project files searchable via Filesystem MCP if on Seafile); VLC none; Warp not an MCP target (MCP *client* of the Cloudflare Workers gateway); Mylar3 Tier 2 wrapper (planned in main stack).

-----

## 5.7 GPU/network preemption and task preservation (locked May 2026)

**Principle:** human use of Gideon_Beast (gaming, Shield streams, creative apps, desktop) takes absolute precedence over autonomous GPU tasks. Interruption OK; mid-task data loss minimized by preventive design.

Streaming: Sunshine + Moonlight primary, Steam Remote Play / Link fallback. NVENC poller (signal 3) catches Sunshine encode; Remote Play port probe covers fallback; §5.7.10 adds Sunshine prep-command soft interlock.

### 5.7.1 Detection signals (priority order)

1. **GameMode hook** — Bazzite ships `gamemoded`; Steam, Lutris, Heroic integrate natively. `/etc/gamemode.d/gideon-suspend.sh` fires on game start, matching resume on end. ~0ms latency.
1. **Steam Remote Play probe** — poll `ss -tunlp | grep -E '2703[67]'` every 5s. Active listener on UDP 27036-27037 = streaming up; sets `mode=streaming` (stricter than `mode=gaming`).
1. **nvidia-smi poller** — 30s systemd timer (OnUnitActiveSec=30s; cron cannot do sub-minute): `nvidia-smi --query-compute-apps=pid,process_name --format=csv` and `nvidia-smi --query-gpu=encoder.stats.sessionCount --format=csv`. Non-Gideon GPU process or NVENC session -> busy flag `reason=other` (catches Bambu Studio, Blender, DaVinci, OBS).
1. **Interactive session check** — `loginctl` idle <5min -> don't *start* new heavy GPU jobs (lighter than full preemption).
1. **Manual override** — HA dashboard button + ntfy command set busy flag for a fixed window (RDP, troubleshooting, "leave it alone for 2h").

### 5.7.2 Busy flag

`/var/run/gideon/beast-busy` — JSON: `{mode, reason, started_at, expires_at?}`. `mode` ∈ `gaming` | `streaming` | `creative_app` | `manual`; streaming strictest. Safety-net TTL auto-expires stale flags from missed game-exit hooks.

### 5.7.3 Per-task suspend behavior

|Task|Resource|gaming|streaming|Loss mitigation|
|---|---|---|---|---|
|Ollama on Beast|GPU compute, VRAM|suspend|suspend|LiteLLM → Gideon_AI Qwen3-14B Q4|
|Tdarr node|GPU + NVENC + NIC|suspend|suspend|Segmented 5-min chunks; server requeues|
|Whisper|GPU, VRAM|suspend|suspend|Queue resets `processing → pending`; nightly drain|
|Tdarr server NFS-pull *to Beast*|NIC inbound|(unaffected — no Beast NIC use)|**suspend**|n/a — only during streaming|
|NFS / Beszel / log ship (low-bw)|trivial NIC|keep|keep|No impact|
|coliNAS background scrub|NAS-internal|keep|keep|No Beast NIC use|

Streaming-only delta: bulk data across Beast's NIC must pause (1GbE shared between stream-out and NFS-in).

### 5.7.4 Preventive design (locked configs)

- **Tdarr segmented transcoding ON** for all libraries, 5-min chunks (worst-case loss ~5 min GPU work).
- **Time-of-day gating:** files >60 min source duration schedule only 02:00–07:00 via Tdarr Library Schedule (gaming/streaming probability ≈ 0).
- **Whisper nightly-only** (3am drain per messaging playbook); never real-time.
- **`OLLAMA_KEEP_ALIVE=0` on Beast** — models unload when idle; free VRAM = clean game/stream launch.
- **Tdarr node max concurrent jobs = 1 on Beast** — limits stuck-chunk loss and NIC saturation to one NFS stream.

### 5.7.5 Operator commands

- `gideon drain --then-game [--max-wait 5m]` — no-new-work flag, in-flight chunk finishes, auto-suspend.
- `gideon kick` — manual resume; insurance for missed game-exit hooks.
- `gideon status` — flag state, what's paused, what resumes on clear.
- HA "Quiet Beast 2h" button — fixed-duration manual override.

### 5.7.6 LiteLLM integration

HTTP shim on Beast :11435 reads busy flag, returns 503 when set. LiteLLM healthcheck targets :11435, not raw Ollama :11434. Existing fallback (Beast unhealthy → Gideon_AI Qwen3-14B Q4) gates on this.

### 5.7.7 Notifications

One ntfy on suspend summarizing dropped/requeued: *"Gideon paused (streaming): 1 Ollama dropped, 1 Tdarr chunk requeued (movie.mkv from 47%), 0 Whisper."* One on resume: *"Gideon back online: queue 3 Tdarr, 0 Whisper."* Route `gideon-incidents` (silent on phone). No spam.

### 5.7.8 Explicitly NOT built (deferred)

Do not re-pitch:

- **Predictive gaming-intent model** (phone-on-tailnet, calendar, time-of-day prior) — residual loss small with 5.7.4; defer until pain.
- **NIC QoS / tc rules** for NFS during streaming — suspending Tdarr simpler; revisit only if other latency-critical Beast services emerge.
- **ffmpeg seek-resume mid-chunk** — NVENC keyframe placement makes concat at arbitrary timestamps fragile; segmenting gives same benefit.
- **CPU/NIC co-tenancy mode** (Tdarr low priority during local gaming) — negative ROI.

### 5.7.9 Steam Remote Play (streaming) specifics

Contended resources (policy pauses Tdarr/Whisper):

- **NVENC:** RTX 3080 (Ampere GA10x) has one NVENC unit; streaming uses it continuously at 50–80 Mbps; Tdarr HEVC shares silicon, degrading both. Pause Tdarr; never concurrent NVENC.
- **Beast 1GbE NIC:** stream outbound 50–80 Mbps continuous; Tdarr pulling 4K source over NFS saturates inbound -> TCP buffer pressure, UDP jitter. Pause Tdarr pull jobs.
- **CPU:** GameMode sets governor `performance` and renices game; Whisper/Tdarr CPU work causes frame jitter. Pause both.
- Stream path: Beast (1GbE) → 2.5GbE switch → MoCA → GT6 → WiFi → Shield. Wireless leg not Gideon's to manage; responsibility ends at Beast's NIC.

### 5.7.10 The 3D-workflow soft interlock

Locked May 2026. Phase 8 picture-to-3D runs GPU jobs on Gideon_Beast. Short jobs (Tdarr 5-min chunks, Tier 1 single-image 3D 30s-2min) use §5.7.3–§5.7.4 preempt-and-requeue. Tier 2 photogrammetry/overnight batches run 20-60 min (silent preemption = lost work), so a soft interlock warns Colin, who decides. It does NOT hard-block gaming.

**Job flag:** long GPU job writes flag (job type, start time, estimated duration) — same `/var/run/gideon/beast-busy` as §5.7.2, `mode=creative_app` plus `job` payload. ETA crude for ~first month; sharpens as runtimes log to Obsidian incident notes (§6.3).

**Two interlock paths:**

1. **Sunshine stream start (PRIMARY):** prep-command (§5 "Game streaming") checks job flag.
   - Long job running -> ntfy push to Pixel (`gideon-approvals`) with ETA + buttons **[Kill job & play now]** / **[Wait — ping when done]**; stream pauses until Colin taps.
   - No job -> stream starts instantly.
2. **Desktop Steam launch (SECONDARY):** Bazzite Steam launch wrapper checks flag. Long job -> pre-launch desktop dialog with ETA: launch-anyway / wait. No job -> normal launch.

**Design properties:**

- Triggers only when long job running AND Colin starts gaming (rare); gaming wins if Colin chooses, never hard-blocks.
- No GPU job dies silently: warned (interlock) or, for already-running games, preempt-and-requeue per §5.7.3.
- **Self-healing:** if preemption fails (Tdarr or 3D job keeps consuming GPU after gaming starts), §6.2 fast-path kills the offending process; repeats -> Tier 2 alert (preemption mechanism broken).

-----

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
   Fixer (local Qwen3-14B Q4 via Ollama, ~9GB)
   reads alert + logs + past Obsidian notes for similar incidents,
   proposes fix from allowlist
        ↓
   Reviewer (Claude Haiku 4.5 via API, ~$0.25/M tokens)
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

- **Cross-family split:** Fixer = local Qwen3-14B Q4; Reviewer = Claude Haiku 4.5.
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
- **Monthly maintenance window** (calendar block set by Colin): Homepage / Beszel / Scrutiny / ntfy backlog, apply pending Diun-noticed updates, confirm latest Restic restore-drill result (cadence: §3 Backup).
- **AI brain spend guards:** cloud LLM caps at LiteLLM router (separate from §6.5 breakers). Default $5/day, $30/month, Tier 2 ntfy at 70%, hard halt at 100% until manual reset.
- **Lockdown:** every baseline check and notification stream honors `~/homelab/.lockdown` (§7.5); lockdown freezes auto-recovery, not observability.

**Notification topology (locked May 2026):** four self-hosted ntfy topics + one external dead-man's-switch. No hourly heartbeat to phone; it buzzes only when something is wrong or needs a decision ("when phone buzzes, it's real"). Heartbeat absence alerts; presence does not.

|Topic|Purpose|Phone behavior|
|---|---|---|
|`gideon-alerts`|Real alerts incl. heartbeat-missed. Tier 1/2 only.|**Sound + push**|
|`gideon-incidents`|Live commentary during active fires (self-healing in flight, suspend/resume notices)|Silent, pull-to-view|
|`gideon-digest`|Weekly Sunday 7am roll-up: Tier A handled, retention purges, routine backups, AI brain spend, drive scrub results; plus unconditional daily 07:00 posts: self-heal daily summary (§6.5) and Uptime Kuma probe-of-probes heartbeat (§7.9)|Silent|
|`gideon-approvals`|Approval queue (non-sensitive items: watch or phone tap; S3 egress grants §7.10 also post here but are phone + biometric only): destructive-op confirmations, 3D-job soft interlock (§5.7.10), self-heal confirmations, S2 capability check-ins (§7.11; S3 check-ins are phone-only). Actionable decisions, distinct from `gideon-alerts` (things wrong)|**Sound + push**|

**External watchman (dead-man's-switch):** Gideon_AI pings `healthchecks.io` (free tier) hourly from cron. Pings stop -> healthchecks.io fires `gideon-alerts` ntfy "Gideon heartbeat missed" (catches total failure when internal observability is down). Check-in URL ping only; no data leaves.

**Network-layer monitoring (substrate for §7.12 cloud-exception policy):** AdGuard DNS query logging (every query, every device); ntopng on Gideon_AI (flow-level device → destination graphs); Router (GT6) flow logging where supported; Falco + CrowdSec (host-level; catches Gideon → third-party API calls, e.g. Ring API via HA). Policy (§7.12): all traffic monitored regardless of cloud-exception status.

**Approval-surface tiering (locked May 2026):** ntfy bridges to paired Pixel Watch (generation TBD, BOM §5) over Wear OS. Watch taps non-sensitive approvals but cannot do biometric re-auth, so it is NOT a valid surface for S3 egress grants.

| Tier | Topics | Approval surface | Auth |
|------|--------|------------------|------|
| Non-sensitive | `gideon-approvals` (destructive-op confirmations, 3D-job interlock, self-heal confirmations, capability check-ins) | Pixel Watch OR phone — ntfy `http` action buttons | Tap only |
| S3 egress (§7.10) | S3 grant requests | Phone ONLY | Biometric (Pixel face unlock / Vaultwarden passkey) |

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
| GPU contention with Gideon_Beast gaming/streaming | Per §5.7 — preempt Tdarr work, free encoder for Plex |

Every fast-path action writes incident note `gideon/incidents/YYYY-MM-DD-plex-<signature>.md` (§6.3). Recurring same-signature -> Tier 2 alert.

**Explicitly NOT included:** roommate fix-trigger button or URL (status page only); auto-recovery for Sonarr/Radarr/Tdarr/Bazarr/etc. (Colin fixes when back); auto-recovery for AI brain / MCPs / observability (ntfy -> Colin later; no roommate-playback impact); LLM in critical path (runs even when Anthropic API is down; diagnosis goes to §6.5).

**Notifications:** Tier 1 only for: Plex down >5 min after auto-recovery attempts, image rollback fired, healthcheck loop hit cap. Tier 2: NFS remount triggered, autoclean ran, Beast wake took >2 min. Tier 3 (weekly digest): routine container restart, healthy autoclean runs.

### 6.3 Memory subsystem under self-healing (locked May 2026)

Memory (mem0, Obsidian vaults, Postgres S2/S3 row state) has same tiered governance/logging/digest as self-healing. §7.4 governs retention TTLs.

**Two stages:** Stage 1 substrate (Obsidian + mcp-obsidian + folder convention, delivered in Phase 2) = reactive memory; Stage 2 formal automation (delivered in Phase 3) (mem0 + nightly promotion + content classifier) on top.

#### Stage 1 — Reactive memory (Phase 2 deliverable)

- **Mechanism:** Obsidian LiveSync (CouchDB) on Gideon_AI + mcp-obsidian (AI read/write) + structured-notes convention.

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

- Pre-Gideon_AI chunks (vendor signups, identity ceremony, OS install): local Obsidian vault on Mac, iCloud-sync'd, manual summaries.
- LiveSync up on Gideon_AI (Phase 2): migrate to CouchDB.
- AI brain up (end Phase 2): mcp-obsidian online; Claude Code writes session summaries automatically.
- Result: reactive (ask -> AI searches vault); NOT proactive until Phase 3.

**Note hygiene:** never paste credentials into notes (reference as `<PROTON_VPN_USER>`; real values in Vaultwarden only); weekly gitleaks scan over vault as Tier 2 self-heal task, findings -> `gideon-alerts`; vault on LUKS volume + LiveSync behind CF Access (locked in §7).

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
|**mem0**|Working memory; default landing for AI-inferred facts about Colin|3y TTL (§7.4)|~90% of learned facts|
|**gideon-vault**|Consolidated memory promoted from mem0|5y|Structured markdown, git-mirrored via Forgejo|
|**Postgres S2/S3**|Structured pipeline output|Per-table TTL (§7.4)|Receipts, messages, biometric_*, calendar_events; pipelines write, no "learning"|

**Retrieval order: `gideon-vault` → `mem0` → `Postgres`** (authoritative → recent context → raw rows).

**Promotion (mem0 → gideon-vault):** nightly n8n workflow promotes when ANY of: reference count ≥3 (surfaced in 3+ separate LLM conversations); explicit `permanent` tag (Gideon at creation, or Colin on review); category ∈ `{long-term-preference, security-event}`; medical/family promotion only after S2/S3 filter and Colin decision (see §7.10). Target `gideon-vault/Knowledge about Colin/<topic>.md`; mem0 entry gets backlink, TTL becomes irrelevant.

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

**Compute pin (HARD rule):** all memory-subsystem reasoning runs exclusively on local Qwen3-14B via Ollama (Fixer agent). NO LiteLLM cloud-escalation for memory ops regardless of complexity; ambiguous Tier B cases go to Colin via weekly digest, never Sonnet. Reason: memory holds insights derived from S2/S3 rows; cloud escalation defeats §7.2 pin.

**Engagement floor (black-box safeguard):** Colin skips weekly digest 3 consecutive weeks -> `gideon-alerts` Tier 2: *"You've stopped reading the memory digest — the pipeline is now a black box."* Acknowledging silences it 4 weeks; ignoring disables auto-promotion (mem0 stops graduating to vault) until Colin opens a digest. Reason: unsupervised auto-promotion becomes an unverifiable knowledge base.

**Cross-references:** §7.4 (mem0 3y; S4-reserved `Vault/AI-Shared/` dormant, no auto-purge); §7.2 (memory LLM calls pin to local Qwen3-14B); §6.1 (digest extends `gideon-digest`, no new stream).

### 6.4 Personal finance manager (Firefly III) (locked May 14, 2026)

Phase 4 component layered on receipt pipeline (sub-phases A-G of `receipt-workflow-playbook.md`). Receipts table canonical for events; Firefly = bookkeeping layer (accounts, balances, budgets, bills, forecasting, manual-edit UI). Why: receipts lack balance / budget / net worth / Dec 31 checking; Metabase is read-only.

**Cuts (do not re-pitch):** Maybe Finance (repo archived 2025, dead), Actual Budget (envelope-only, too narrow), GnuCash/Beancount (desktop or plain-text, wrong shape).

**Components:**

- **firefly-iii** (Docker, Gideon_AI) — `firefly.thecol.in` behind CF Access, ~500MB RAM; accounts/transactions/budgets/bills/piggy banks/rules.
- **firefly-postgres** — dedicated Postgres DB (separate container or separate DB in shared instance; decide at build).
- **firefly-importer** — Firefly III Data Importer for CSV bank exports.
- **mcp-firefly.thecol.in** — Cloudflare Worker wrapping fabianonetto/mcp-server-firefly-iii (66 tools, 100% API coverage). Scopes `firefly:read`, `firefly:write`, both governed by §7.10 per-call egress auth.
- **n8n sync workflow** — one-way `receipts` → Firefly via API, on receipts-table inserts.

```
Receipts pipeline → receipts table (canonical) → n8n one-way sync →
Firefly III → accounts with running balances + budgets + bills + forecasts →
├── Firefly UI (manual edit/tag/reconcile)
└── ai.thecol.in via mcp-firefly (Claude natural language, §7.10 per-call grant)
```

- Receipts edits propagate only via re-sync; Firefly edits never propagate back. Manual entries (cash, splits) go straight into Firefly UI, no receipts counterpart.
- **Governance (extends §7):** Firefly Postgres DB is **S3** (with receipts/transactions, §7.1); LiteLLM routes all queries to local Qwen3-14B (§7.2); LUKS at rest; restic encrypted backups; indefinite retention (tax/audit); mcp-firefly inherits §7.10 per-call egress + §7.11 quarterly check-in.
- **Self-healing:** Tier 2 per §6.5. Firefly down -> no bookkeeping UI, receipts pipeline continues (no shared failure path). Restart container, retry; no fast-path.
- **Build cost:** ~8h within Phase 4.

### 6.6 Food / nutrition capture (locked May 2026)

Phase 5 component; why: BP diagnosis (May 2026) — sodium tracking is the headline goal (highest-leverage BP variable the rest of the stack misses). Full spec: `nutrition-integration-playbook.md`.

**Cuts (do not re-pitch):** cloud-only photo nutrition APIs (LogMeal, Bitesnap, Foodvisor) — S2 data + cloud LLM hop violates §7.2; Cronometer Premium without HC writeback — defeats local-first; MyFitnessPal — same.

**Input paths** (unified `food_log` table, S2):

- **A — Mealie cook-time:** recipes carry pre-computed nutrition per serving; highest accuracy.
- **B — Barcode / label OCR** (OpenFoodFacts barcode lookup).
- **C — Receipt-extension:** food-category receipt lines looked up per item, `receipt_id` reference.
- **D — Photo + VLM clarify:** Qwen-VL (Phase 2 stretch; only needed for the prepared-dish-photo path, barcode/label/receipt work without it); 3-question clarification cap, local Qwen3-14B.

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
ai.thecol.in via mcp-biometrics (food queries inherit S2 pin per §7.2; food×BP queries inherit S3 + §7.10 per-call grant)
```

- Tables: `food_log` (S2), `food_clarification` (S2), `food_cache` (S0).
- Mirrors on coliNAS: OpenFoodFacts (~2.4M products, ~40GB, weekly refresh); USDA FoodData Central (~9000 foundational + 380k branded, ~2GB, quarterly refresh).
- Nutritionix API (cloud, free tier) for chain restaurants only. Nutrition DB lookups (OpenFoodFacts / USDA / Nutritionix) are NOT S2/S3 egress (queries are food names): no per-call grant, logged in `mcp_audit`.
- Queries via `ai.thecol.in` mcp-biometrics (extended with nutrition tools): food queries inherit S2 pin (§7.2); food×BP queries inherit S3 + §7.10 per-call grant; also inherits §7.11 quarterly check-in.
- Food entries never propagate back to receipts.
- **Self-healing:** Tier 3 per §6.5. Pipeline down -> entries queue on phone (HA Companion fallback to Obsidian note, catch-up sync on restore). Restart container, retry sync; no deterministic fast-path needed.
- **Build cost:** ~14–18h within Phase 5 (skipping photo+VLM Path D; +4h if VLM stretch ships); critical-path subset (Mealie + barcode/label) ~7–9h.

### MCP (Model Context Protocol) coverage

Hosted via Cloudflare Workers MCP gateway, single OAuth boundary via Cloudflare Access. **Sensitive scope discipline per §7.3.**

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
- **Obsidian vault:** `cyanheads/obsidian-mcp-server` — canonical full-vault wrapper, read/write, emits `x-data-class: S4`; used by local Qwen3-14B and Anthropic. Wrapper path deny-list (proposed): gideon/health/**, incidents/bp/**. Per-instance class: gideon-vault S4; colin-vault class undecided (S2 proposed, needs Colin decision). §6.3 lists colin-vault as instance #2 of the same wrapper package, so the emitted class must be stated per instance.
- **S4-reserved zone:** `Vault/AI-Shared/` dormant partition for possible future third model (§7.1/§7.2); its `mcp-obsidian-shared` wrapper is **not built** (an MCP reachable by nothing is pure attack surface); build only when a third model is greenlit and access parameters defined.
- Image-to-3D: Tripo3D API wrapper (Phase 8, optional, after main build)

**Tier 3 — Intentionally NOT built:**

- **Vaultwarden** — passwords NEVER in AI context (locked, non-negotiable)
- Recyclarr — disabled in favor of Notifiarr
- All GUI-only tools — Bambu Studio, OrcaSlicer, Stirling-PDF, IINA, Handbrake, LibreOffice, interactive Blender, Posterizarr, Wizarr, cbr2cbz

### AI brain architecture

```
┌─────────────────────────────────────────────────────────────┐
│  LiteLLM router (on Gideon_AI) — two lanes per §7.2         │
│   ├── Anthropic API (Sonnet 4.6 / Haiku 4.5) — S4 only      │
│   │     └── BLOCKED for queries touching S2/S3 domains      │
│   └── Local Ollama                                          │
│        ├── Gideon_AI: Qwen3-14B Q4 (Fixer + S2/S3 lane)     │
│        ├── Gideon_AI: bge-m3 embeddings (always local)      │
│        └── Gideon_Beast (when awake): 14B-class GPU         │
│   (routing stays extensible — a 3rd model can slot in later │
│    without a rebuild; none occupies the slot now)           │
└─────────────────────────────────────────────────────────────┘
        ▲                        ▲
        │                        │
   Open WebUI                AnythingLLM
   (chat + RAG)              (NotebookLM-style RAG)
        ▲                        ▲
        └────── mem0 (persistent memory layer) ──────┘
                (S2/S3 taint inherits — never surfaces to Anthropic;
                 subject to retention policy §7.4)
```

- **bge-m3 embeddings** always local (privacy floor: embeddings never leave the homelab).
- **Reviewer = Haiku 4.5** (cheaper than Sonnet, same quality for repair review); Sonnet 4.6 only for final escalation review of Tier B fixes.
- **Fixer = Qwen3-14B Q4** (~9GB), not 32B (won't fit 890M shared VRAM with embedding headroom).
- Domain-aware routing: see §7.2 (queries with sensitive Postgres rows in retrieved context stay on local Qwen3-14B; never escalate to Anthropic API regardless of complexity).

-----

## 7. Data governance and privacy policy

Purpose: stop sensitive Postgres rows reaching cloud LLMs via LiteLLM, even with Vaultwarden fenced off and bge-m3 embeddings local. Referenced by receipt, messaging, biometrics, nutrition playbooks.

### 7.1 Sensitive data domain classification

Every Postgres table and Paperless-ngx tag has one class:

|Class|Examples|Routing|Default scope on work laptop|Default retention|
|---|---|---|---|---|
|**S1 — Credential**|Vaultwarden DB, API keys in `.env`|NEVER in AI context (Tier 3)|Never accessible|N/A — managed externally|
|**S2 — Sensitive personal**|`messages`, `message_attachments`, `food_log`, `food_clarification`, `calendar_events`, future `medical_*`, `legal_*`|Local-only LiteLLM (no cloud escalation)|Default-deny via scope|Per-table TTL; see §7.4|
|**S3 — Sensitive financial / behavioral**|`receipts`, `transactions`, `bp_readings`, `medication_log`, `biometric_*` tables (daily, workouts, sleep, timeseries), `media_history` (Plex/Tautulli watch history), Paperless-ngx tags `tax`, `medical`, `legal`|Local-only LiteLLM|Default-deny via scope|Indefinite (tax/audit) for receipts; 5y for media_history|
|**S4 — General**|Media library metadata, *arr databases, public Karakeep bookmarks, Mealie recipes, `food_cache` + public food-DB mirrors, system logs|Cloud-eligible (currently: Anthropic + local)|Base scope|Indefinite|
|**S4-reserved — restricted-model zone**|`Vault/AI-Shared/` Obsidian subtree. **Empty / dormant.**|Gideon-internal only; NOT cloud-eligible|Base scope|User-managed; no auto-purge|

- In doubt, classify higher; demotion needs explicit edit here.
- Per-model access (locked May 2026): each model is its own access-control subject with enumerated data. Local Qwen3-14B: S2/S3/S4 + S4-reserved. Anthropic: S4 only (no S2/S3/S4-reserved); grant revisable.
- S4-reserved: dormant after Gemini cut (§7.2); no model reads/writes `Vault/AI-Shared/` today. Third model: define access first, then copy curated subset in. `mcp-obsidian-shared` wrapper **not built** (unreachable MCP = attack surface) until then.

### 7.2 LiteLLM domain-aware routing policy

Two active lanes; third structurally provisioned, unoccupied (config extensible, no model-specific code):
- **Local Ollama (Qwen3-14B)**: always eligible; mandatory for S2/S3-tainted conversations; reaches all classes incl. S4-reserved.
- **Anthropic API (Sonnet 4.6 / Haiku 4.5)**: **S4 only**; blocked if conversation touched S2, S3, or S4-reserved.
- **Gemini: cut May 17 2026 — do not re-add** (only use was browser-tab shopping research; removes a Google data path, API key, quota). Routing a model is cheap; scoped data access is expensive; keep bar high.

Locked rules:
1. **S2/S3 stays local** (Qwen3-14B on Gideon_AI, or Gideon_Beast's 14B-class when awake); never escalates to Anthropic.
1. **Anthropic sees S4 only**: `pre_call_hook` rejects with HTTP 403 (`anthropic_blocked_restricted_context`) if any prior tool result carries `x-data-class` of `S2`, `S3`, or `S4-reserved`.
1. **S4-reserved off-limits to all current routing**; a third model's access definition replaces this.

Implementation:
- S2/S3 MCP wrappers emit `x-data-class: S2` or `S3` per tool result; full-vault `cyanheads/obsidian-mcp-server` emits `S4`.
- LiteLLM pre-routing hook pins providers; sticky once tainted.
- Log each routing decision to `mcp_audit` (timestamp, conversation ID, tool calls, data class, model, why).
- Hard fail (403) on manual context-passing bypass.
- Self-healing Reviewer (Haiku 4.5): S4 only (alerts, logs, past notes); may use Anthropic; never touches S2/S3.
- Example: "Cross-reference that espresso machine against my recent kitchen receipts" -> S3 taint, Anthropic blocked, routes to Qwen3-14B locally.
- Example: "Summarize my Sarah Chen WhatsApp thread" (S2) -> Qwen3-14B locally; slower, less polished, no row content leaves the homelab.
- Accepted: lower quality on sensitive queries (Qwen3-14B vs Sonnet) over exfiltration.

### 7.3 Sensitive scope matrix

Every S2/S3 MCP wrapper enforces a scope claim in the Cloudflare Access JWT. Default-deny except where explicitly issued.

|Wrapper|Scope claim required|Personal Tailnet device|Personal device via CF Access|Work laptop via CF Access|
|---|---|---|---|---|
|`mcp-receipts.thecol.in`|`receipts:read`|Auto|Auto|Default-deny (case-by-case grant only)|
|`mcp-messages.thecol.in`|`messages:read`|Auto|Auto|Default-deny|
|`mcp-biometrics.thecol.in`|`biometrics:read` (+ `medical:read` for BP/med/nutrition-BP tools, §7.10)|Auto|Auto|Default-deny|
|`mcp-calendar.thecol.in` (future)|`calendar:read`|Auto|Auto|Default-deny|
|`mcp-media-history.thecol.in` (future)|`media_history:read`|Auto|Auto|Default-deny|
|All other Tier 1/2 MCPs|base scope|Auto|Auto|Auto|

Work laptop: base scope only; sensitive scopes need an explicit per-session token from a Tailnet-verified device (screen-share can't surface S2/S3 rows).

Per-wrapper implementation:

```typescript
export default {
  async fetch(request, env) {
    const claims = await verifyAccessJWT(request, env);
    if (claims.email !== 'colin@thecol.in') {
      return new Response('forbidden', { status: 403 });
    }
    const requiredScope = env.REQUIRED_SCOPE; // e.g. "receipts:read"
    if (requiredScope && !claims.scopes?.includes(requiredScope)) {
      return new Response(`${requiredScope} scope required`, { status: 403 });
    }
    return handleMCP(request, env);
  }
};
```
Scope upgrade: `scope-grant.thecol.in` (Tailnet-only) signs 1h upgrades; request from phone before a work-laptop session; logged in `mcp_audit`; never grantable from the work laptop.

### 7.4 Retention policy with TTL defaults

Every S2/S3 table has a TTL; rows past it auto-purge unless tagged `keep`. **TTL is a floor, not a ceiling.** Playbooks point here.

|Domain|Table|Default TTL|Notes|
|---|---|---|---|
|Messaging|`messages`|Indefinite; opt-in per-room TTL 90/365 days|`room_retention_policy` maps `matrix_room_id` -> TTL; nightly cron|
|Messaging|`message_attachments` (images, files)|Inherits from parent message||
|Messaging|`message_attachments` (voice transcripts)|**2 years**|Transcript + .ogg purged together unless `keep=true`|
|Biometrics|`biometric_timeseries` (HR sample-level)|**2 years**|Daily aggregates keep value|
|Biometrics|`biometric_daily`|Indefinite|Multi-year trends|
|Biometrics|`biometric_workouts`, `biometric_sleep`|Indefinite|Modest volume|
|Health (medical)|`bp_readings`, `medication_log`|Indefinite|Clinical record (S3, §7.3 medical scope)|
|Nutrition|`food_log`|Indefinite|S2. `food_clarification` purges 90d after completion; `food_cache` is S0, refresh-on-stale|
|Receipts|`receipts`, `transactions`|Indefinite|Tax/audit; apply scope strictness (§7.3) instead of expiry|
|Receipts|Email-derived receipts with message bodies|Indefinite for rows; **5 years** for full body in `email_raw_cache` if used|Re-parsing cache expires|
|AI brain|mem0 entries|**3 years**, per-entry override|Stops stale context|
|Self-healing|Obsidian Self-Healing Log|**5 years**|Pattern analysis|
|MCP audit|`mcp_audit`|**2 years**|Grants, routing, tool calls|
|Voice notes (others)|`message_attachments.transcript` from incoming voice notes|**2 years**, same as outgoing|Fairness to senders|
|S4-reserved zone|`Vault/AI-Shared/`|**No auto-purge — user-managed**|Dormant (§7.1); when active: Forgejo-versioned (hourly auto-commit, as for colin-vault), weekly digest reports growth|

- Each TTL table: `created_at` index + `keep` boolean (default false).
- Nightly n8n purge SQL per table; counts to `retention_audit`; Tier 3 weekly digest summarizes rows purged per domain (silence = broken retention). (`retention_audit` table lives in the receipts DB; DDL in receipt-workflow-playbook.md §F.6.)
- Right-to-delete procedures (per playbooks) reuse the same SQL.
- TTLs err long (loss irreversible, `keep` cheap); adjust after a year.

### 7.5 The colin@thecol.in identity is the perimeter

Everything assumes `colin@thecol.in` is uncompromised (Tailnet, CF Access SSO, scope upgrades, MCP auth, Postgres creds in Vaultwarden key off it); else attacker gets S1-S4 in one query. Ceremony steps: §13; this is design.

**Auth model (locked May 2026, no hardware token, software-only):**
1. **Vaultwarden as passkey provider** (FIDO2/WebAuthn; Vaultwarden 2024.6+; Bitwarden extension on M1 Mac, mobile on Pixel): passkeys, not TOTP, wherever supported (Google, Cloudflare, GitHub, Microsoft, AWS, Anthropic Console, etc.); most important hardening choice.
1. **Authy TOTP** for sites without passkeys, incl. Vaultwarden's own 2FA.
1. **Email magic link** (CF Access): tertiary fallback only.
1. **Recovery codes** printed for every service issuing them.

- **Authy:** backup password 40-char random, never reused, printed-only; Multi-Device **disabled** (Pixel-only); backup phone (older Pixel, home, charged, offline) seeded with same Authy account; breached July 2024 (33M phone numbers): never reuse the number as 2FA channel elsewhere, rotate if so.
- **Vaultwarden master (weakest link):** 6+ word diceware, never typed on work laptop, only in head + sealed paper in safe; argon2id `memory=512MB, iterations=4, parallelism=2`; 2FA = Authy TOTP (forced); monthly export, separate passphrase, to `/mnt/storage/backups/vaultwarden-export/`, replicated to B2 via Restic.
- **Recovery floor:** recovery codes + Vaultwarden master + Authy backup password + Restic key + n8n encryption key in one bundle, **Shamir-split 2-of-3** via `ssss-split -t 2 -n 3`: share 1 fireproof safe at home; share 2 sealed envelope with family member out of state; share 3 bank safe deposit box. `~/homelab/RECOVERY.md` documents the scheme but is not canonical; the paper is.
- Registrar transfer lock at the current registrar (Google Workspace/GoDaddy; re-apply after the §15 migration), DNSSEC (signing in Cloudflare DNS, DS record at registrar), CAA pinning Let's Encrypt to your account ID (`accounturi=`).
- CF account-level FIDO2 via Vaultwarden passkey; CF Audit Logs to R2 with object lock; CF Access session expiry 12h sensitive scopes, 7d base.
- Personal phone Tailscale app uses biometric unlock.
- **Tailnet Lock enabled** (signing nodes Gideon_AI + Gideon_Beast; disablement secrets printed, Shamir-split with bundle); mutually exclusive with Tailscale Device Approval; chosen for cryptographic guarantees (locked).
- Tailscale audit-log webhook -> ntfy (device-add alerts immediately).
- Quarterly identity audit: CF Access logs, Tailnet device list, `mcp_audit` prior 90 days (unfamiliar devices, scope grants you didn't make, MCP calls during travel hours).
- Google Workspace (`colin@thecol.in`): Advanced Protection Program; Vaultwarden passkey as 2FA; SMS recovery disabled globally.

**Panic button:** `~/homelab/scripts/lockdown.sh` (any Tailnet device), in order:
1. Sets flag file `~/homelab/.lockdown` (claude-user path `/home/claude/homelab/.lockdown`) and Cloudflare KV namespace `LOCKDOWN_KV`, key `lockdown` = `1`; every MCP wrapper checks per request, returns 503.
1. Revokes all CF Access sessions via Cloudflare API.
1. Pauses LiteLLM (503 to all clients).
1. Pauses all n8n workflows.
1. Pauses Synapse + bridges (per messaging playbook).
1. Sends Tier 1 ntfy alert with timestamp.
1. Logs to `mcp_audit` and Obsidian.

- **Hardlock:** `lockdown.sh --hardlock` also runs `systemctl poweroff` on Gideon_AI and `wol-shutdown` on Gideon_Beast; UPS holds line power, systems stay off until manually rebooted. Replaces the deferred Kasa smart-plug requirement.
- **Lockdown trigger card** (travel): printed hex code -> Cloudflare Worker (no auth, single-use HMAC-validated) -> sets `LOCKDOWN_KV` key `lockdown` = `1` and the hardlock marker `HARDLOCK=true` (hardlock KV key: open spec item); no phone/app/traceable session. Rotate per trip; record one-time codes in recovery bundle.
- Recovery is manual: flip flag back, regenerate compromised credentials, audit the lockdown window.

### 7.6 Build-phase trust model for Claude Code

Implementation: `build-kit-playbook.md`.

- **Problem:** Claude Code does the build (effort: see §12.3); without privileges every write needs Colin's password, blanket sudo makes prompt injection (malicious README, npm postinstall, pulled image) a host compromise.
- **Model:** allowlisted sudo + dual-model review of every command outside auto-approve set; granted at start of each build phase, revoked by file deletion at its end (§12.2). Same pattern as §6.5.

**Components (installed in Phase 1):**
1. **`claude` Linux user** (uid 1001): `docker` group, SSH key-only from Claude Code's session, no password login, working dir `/opt/homelab/`.
1. **Sudoers allowlist** `/etc/sudoers.d/claude-build`: Docker, systemctl, apt-get, scoped writes to `/etc/caddy/`, `/etc/systemd/system/`, `/etc/falco/rules.d/`, `/opt/homelab/*` chown/chmod, NFS mount/unmount, snapraid, smartctl, Caddy reload, Restic/Kopia. NOPASSWD.
1. **Hard denials** (same file; Colin's password regardless of phase): `cryptsetup`, `iptables`/`ufw`, `useradd`/`usermod`/`passwd`, `dd`, `mkfs.*`, `parted`, anything touching `/etc/sudoers*` or `/etc/ssh/sshd_config*`, `tailscale lock *`.
1. **Build reviewer** `/usr/local/bin/claude-build-reviewer`:
   - **Tier A** (auto-approve, no LLM): read-only/idempotent, e.g. `docker ps`, `journalctl`, `systemctl status`, `smartctl -a`; logged only.
   - **Tier B** (cross-family LLM review): rest of allowlist. Local Fixer (Qwen3-14B) drafts; cloud Reviewer (Haiku 4.5) evaluates. Both APPROVE -> execute; either REJECT -> block; disagreement/ambiguity -> escalate.
   - **Tier C** (always escalate, no LLM): `rm -rf /[a-z]`, `chmod -R 777`, piped curl-to-bash, `docker run --privileged`, anything touching `/etc/sudoers` or `/etc/shadow`; to Colin via ntfy + blocking terminal prompt.
1. **`claude-sudo` wrapper** `/usr/local/bin/claude-sudo`: Claude calls `claude-sudo <cmd>` via reviewer; enforced by build prompt; bare sudo permitted by sudoers but bypasses reviewer (auditd still catches).
1. **Plan reviewer** `/usr/local/bin/claude-plan-review`: at phase boundaries and significant architectural decisions; catches reasonable commands adding up to a regression (service without CF Access, unpinned `:latest`, plaintext secrets in env, port opened that should be Tailscale-only). Dual-model.
1. **auditd rules** `/etc/audit/rules.d/claude-build.rules`: logs every uid 1001 sudo (command + cwd + euid trace); watches `/etc/sudoers.d/claude-build` (tamper), `/etc/cron.*`, `/etc/profile.d/`, `/etc/ld.so.preload`, `/usr/local/bin/` (persistence).
1. **systemd path watcher** `claude-sudoers-watch.path`: Tier 1 ntfy if sudoers file modified.

**Failure modes:** See `build-kit-playbook.md` §12. Also: LiteLLM unreachable (Phase 2 not deployed, or down) = Reviewer escalates every Tier B to Colin; never silent auto-approve when review is offline. Lockdown flag set = Colin must clear it manually. Not there: compromised session widening sudoers: auditd + path watcher fire ntfy Tier 1; session cannot edit the file (deny-list). Lockdown flag (`~/homelab/.lockdown`, §7.5) set = all sudo refused.

**Revocation (end of each phase, §12.2):** `sudo revoke-claude-sudo` (reminds Colin to rotate his own sudo password and any API keys Claude touched, at each revocation). See `build-kit-playbook.md` §9/§13. The `claude` user and reviewer scripts persist; only elevated privileges are revoked.

**Colin-only even during build window:**
- LUKS / disk encryption (initial setup, any rekey)
- Firewall base policy (ufw enable, default deny; Caddy and Crowdsec edit allow-rules via own configs Claude can write)
- User and group management
- SSH daemon configuration
- Tailnet Lock signing key generation and disablement secret recording
- Vaultwarden master password / Authy enrollment ceremonies
- Cloudflare account UI (Workers/Access policies deployable via Wrangler with Claude Code's API token; the *account* is Colin's)
- coliNAS UGOS UI (Claude touches only NFS mounts and Docker on coliNAS via SSH-with-sudoers, never the UGOS web UI)
- Final approval for Maintainerr/Janitorr exit from dry-run, expansion of self-healing Tier A allowlist, any LiteLLM routing rule change

~5-7 operations total across the whole build; everything else fits allowlist + reviewer.

### 7.7 Privacy/anonymity scope (locked May 2026)

§7 and §7.5 protect all personal data at rest. The *operational* privacy/anonymity bar (threat model driving tool selection/routing) covers a bounded zone; outside it, convenience-prioritized choices are accepted.

**Protected zone:**
1. ***arr stack zone**: Sonarr, Radarr, Radarr-4K, Lidarr, Prowlarr, Bazarr, all download clients (SABnzbd, qBittorrent), indexer credentials, queries/logs. No persistent-identity peer protocols, no third-party telemetry of *arr activity, credentials in Vaultwarden; routing selective (below).
1. **Peer-visible download traffic**: P2P bytes where strangers see your IP; **this is what gets VPN-routed**. Indexer/Usenet accounts are authenticated paid relationships; VPN in front is theater.
1. **On-prem personal data** (§7.1 S1-S4) on Gideon_AI / Gideon_Beast / coliNAS: LUKS, MCP scope enforcement, LiteLLM routing pin, Authy + Vaultwarden perimeter, Shamir-split recovery.

**Network routing (locked May 2026, "protect peer-visible activity only"):** only download clients go via Proton VPN.
- **qBittorrent**: **Proton VPN** (3-layer: GT6 VPN Fusion + qBit interface pin + n8n egress verifier); peer IPs visible in swarm.
- **SABnzbd** (Usenet -> Newshosting): **Proton VPN** (GT6 VPN Fusion static-IP routing); ISP can't see Usenet patterns.
- **Direct WAN**: Sonarr / Radarr / Radarr-4K / Lidarr (indexer queries via Prowlarr) and Prowlarr (indexers NZBgeek, DrunkenSlug know Colin; VPN risks suspension); Bazarr / Bazarr-4K; Overseerr / Jellyseerr (TMDB / TheTVDB); Lidarr metadata calls (MusicBrainz) (public, bounded APIs); Tautulli, Tdarr, Notifiarr, Watchstate, Streamystats, Maintainerr, Janitorr, Pulsarr (internal automation); Plex Media Server (Plex.tv sync, Plexamp; outside zone, Tier 2 trade); all other Docker services.

**Outside the protected zone (accepted trades):**
- **Plex.tv**: watch-history sync, Plex Pass, telemetry (cross-device resume, Plexamp).
- **YT Music + Google ecosystem**: listening history correlated with Workspace/Pixel/Maps; bounded, doesn't intersect on-prem S1/S2/S3.
- **Last.fm**: scrobbling feeds AI taste signal; doesn't touch *arr/downloads/on-prem zone.
- **Cloudflare** (Tunnel, Access, Workers, R2, DNS zone metadata) per §9; **Tailscale hosted control plane** (device-coordination metadata) with Tailnet Lock per §7.5.
- **Anthropic API**: S4 only per §7.2.
- **Pixel + Health Connect** per biometrics playbook; **Fitbit (colinist@gmail.com) + Omron Connect + Nutritionix**: Phase 5 cloud dependencies; body data flows to Fitbit/Omron by design (local Postgres canonical), Nutritionix sees food names only; monitored per §7.12.
- **GT6 router defaults**: convenience-prioritized; revisit if ASUS cloud features become a problem.
- **Browser hygiene on M1 Mac / work laptop**: out of homelab scope.

**New-tool checks** (joining *arr/downloads zone): (1) **no persistent peer-network identity** (rules out Soulseek/slskd, Tribler); (2) **VPN routing if peer-visible traffic** (add to GT6 VPN Fusion table + n8n egress verifier); (3) **no third-party telemetry about *arr/download activity** (vet at install; if not disableable, don't deploy). Tools outside the zone get normal evaluation.

**Locked exclusions:**
- **Soulseek / slskd / any P2P client with persistent username**: incompatible; rare-release gap accepted; if a release matters, manual acquisition outside homelab via Tor Browser is Colin's call.
- **Any *arr tool that phones home with library/query metadata**: don't deploy if telemetry can't be disabled.
- **Routing the *arr instances through VPN**: NOT in scope; private indexers (e.g. DrunkenSlug) flag VPN endpoints as credential-sharing and may suspend accounts; peer-exposure threat doesn't apply to authenticated indexer connections. Do not add "route Sonarr through Proton" without re-evaluating this section.

### 7.8 Things this policy does not solve

Residual risks accepted:
- **TOTP phishing**: Authy TOTP interceptable in real time (Evilginx-class); prefer Vaultwarden passkeys; never approve a TOTP push without verifying the URL.
- **Phone seizure = full 2FA compromise** (Authy on phone). Pre-travel: power off (cold boot defeats memory keys), passphrase only (no biometric), Vaultwarden signed out, Tailscale auto-connect disabled. Post-arrival re-enable: Tailscale -> Vaultwarden -> Authy access verified -> routine.
- **Compelled authentication** at borders/legal duress: refusal impractical at customs; answer is the lockdown trigger card ("freeze everything before crossing").
- **Voice notes from third parties**: Whisper transcribes non-consenting people; 2-year TTL partial mitigation; speaker diarization dropping non-self segments is future hardening (§15).
- **Cross-domain inference attacks** (relationship status from messages + biometrics + spending): policy can't stop such queries.
- **Cognitive offloading**: no technical mitigation; awareness.
- **Supply chain** in MCP servers, Ollama models, mautrix bridges, Bambu firmware, LiteLLM (burned once, March 2026, TeamPCP): pin versions, Cosign where possible, nightly Syft+Grype+OSV-Scanner; real defense is architectural (S2/S3 routing pin, RLS, capability-layer tier classification); scanners detect, not prevent.
- **Pasting S2/S3 into a cloud LLM chat**: §7.2 guards MCP-mediated leaks only; keep cloud-eligible chat visually distinct (separate Open WebUI preset, different theme color).
- **Probe blindness during dependency outages**: probes sharing the service's path (e.g. `mcp-receipts.thecol.in` via Cloudflare) fail with it, cause ambiguous; layered probes (CF Access JWKs + Worker + upstream Postgres) triangulate; diagnosis is on you when alerts cluster.

### 7.9 API and identity-perimeter health checks

Locked: **every external dependency the AI brain or auth perimeter relies on is probed continuously by Uptime Kuma; cadence matches blast radius. Silent failure is not acceptable for any chokepoint.** Threats: revoked API key, changed CF Access JWKs, dropped Tailscale subnet router, silent MCP Worker 5xx. 6-hour-or-better visibility is the floor.

**Probe table (locked May 2026):**

|Probe|Cadence|Tier on failure|Method|
|---|---|---|---|
|LiteLLM `/health` (local)|1 min|Tier 1 — kills entire AI brain|HTTP 200|
|CF Access JWKs endpoint|15 min|Tier 1 — kills all MCP auth|HTTP 200 + JSON parse|
|Each MCP Worker `/healthz`|5 min|Tier 2 — one wrapper down|HTTP 200|
|Anthropic API|6 hr|Tier 2 — local still works|`GET /v1/models` (free, 0 tokens)|
|Tailscale subnet router|5 min|Tier 1 — remote access dead|`tailscale status` parse|
|Cloudflare Tunnel|5 min|Tier 1 — work-laptop access dead|`cloudflared tunnel info`|
|Postgres (local)|1 min|Tier 1 — all MCPs degrade|TCP + `SELECT 1`|
|Ollama (local + remote on Beast)|1 min|Tier 2 — Reviewer can still run|HTTP 200 on `/api/tags`|
|AdGuard Home|5 min|Tier 2 — DNS degrades to upstream|HTTP 200 on `/control/status`|
|Cloudflare DNS for `thecol.in`|15 min|Tier 1 — zone-level failure|DoH `dig`|
|Synapse home server|5 min|Tier 2 — messaging ingestion paused|HTTP 200 on `/_matrix/federation/v1/version`|
|Gmail OAuth event probe|6 hr|Tier 2 — receipt ingestion paused|Token-refresh canary|

- **Budget alerting** (`/v1/models` proves key validity, not budget): Anthropic Console alert at cap (recommend $30/mo, mirroring self-healing circuit breaker), email -> Gmail filter `from:noreply@anthropic.com subject:budget` -> ntfy Tier 2; Langfuse daily spend threshold alert -> ntfy Tier 2.
- **Probe-of-probes:** Uptime Kuma can fail; cron on Gideon_AI sends `"uptime-kuma alive: $(curl -s http://uptime-kuma:3001/api/status-page/heartbeat/main | jq .total)"` to ntfy `gideon-digest` at 0700 daily, unconditionally. Missing digest = Tier 1 mental alert.
- **Logging:** every probe state change (UP->DOWN / DOWN->UP) to `mcp_audit`: event type `probe_state_change`, probe name, prior state, new state, duration in prior state. Quarterly review surfaces patterns (e.g. "Anthropic API flapped 4 times, all 0200-0400 UTC — known maintenance window, not actionable").
- **Implementation files** (Forgejo; staged from May 4 design session; bootstrap in Phase 1 with Uptime Kuma; each later phase adds its probes as its endpoints deploy): `/opt/homelab/uptime-kuma/probes.yaml` (probe definitions); `/opt/homelab/uptime-kuma/mcp-registry.yaml` (wrapper inventory for template expansion); `/opt/homelab/scripts/bootstrap-uptime-kuma.py` (idempotent reconciler, `uptime-kuma-api-v2`); `/opt/homelab/scripts/uptime-kuma-heartbeat.sh` (daily probe-of-probes cron).

### 7.10 S3 egress requires per-call user auth

(Locked May 14, 2026.) S3 data (financial, medical, biometric per §7.1) flows freely inside the trust perimeter (ingestion, pipeline movement, DB storage, internal automation queries). **Egress** (sending S3 to an LLM even local Qwen, exporting to spreadsheet, syncing to third party, generating a Claude/AI response) requires **per-call user authorization via phone tap**. Overrides §7.2/§7.3 auto-grants for S3.

- Every MCP tool call against an S3 source returns 403 from the Cloudflare Worker unless accompanied by a single-use grant token.
- The 403 triggers ntfy push to `gideon-approvals` (tool name, parameters, initiating context).
- Approve -> token valid for that single call within ~60s; retry succeeds; token consumed.
- No session windows, no bulk approvals, no "good for this conversation." Auto-deny on 5-minute timeout.
- **Applies to all S3 MCPs plus mcp-messages (S2 data, explicitly grant-gated):** mcp-firefly, mcp-receipts, mcp-biometrics (BP/medication/nutrition-BP tools), mcp-messages, mcp-media-history, mcp-listening-history, mcp-tautulli (watch history), `exports.thecol.in` webhook.
- **Does NOT apply to:** internal n8n pipeline movement (receipts -> Firefly sync, biometric ingestion -> HA automation, food_log rollup -> biometric_daily, etc.); UI access via Cloudflare Access (`firefly.thecol.in`, `metabase.thecol.in`, Paperless, HA dashboards; browsing own data isn't egress); backup encryption + transfer to coliNAS; ntfy notifications carrying S3 content (phone inside perimeter); nutrition-database lookups (OpenFoodFacts / USDA / Nutritionix: food names, not user data, §6.6).
- **Non-retentive:** approved-grant data is for the immediate response only; memory subsystem (§6.3) MUST filter S3 from any vault promotion however it arrived (MCP, paste, OCR, RAG); S3 never persists into long-term AI memory.
- **Phone-tap strength:** high-stakes grants (`firefly:write`, `mcp-messages:write`) require biometric re-auth (Pixel face unlock minimum; Vaultwarden passkey for write ops), else theater against "phone left unlocked at a coffee shop."
- **Phone only for S3:** S3 grants must NOT be approvable from the Pixel Watch (no biometric re-auth); watch may display pending grant, approve on phone. Non-sensitive approvals (destructive-op confirmations, 3D-job interlock, S2 capability check-ins) are watch-tappable; S3 check-ins phone-only, see §6.1.
- **Audit:** every grant attempt (approved or denied) logged to `mcp_audit` (§7.10; retention §7.4); weekly digest review in `gideon-digest`; anomalous denied calls trigger Tier 2 alerts.
- **Friction accepted:** every Claude-mediated financial/medical/biometric query = a phone tap (20 queries = 20 taps; queries wait if phone is charging); alternative is opening the UI directly.

### 7.11 Quarterly check-in for personal-data capabilities

(Locked May 14, 2026. Pairs with §7.10.) ANY ongoing capability touching personal data (S2 or S3 per §7.1) needs user re-confirmation at least every 90 days. 90 days is the floor; per-capability cadences can be shorter (biometrics 60d, bank parser 30d), never longer. A missed window **auto-disables** the capability until reconfirmed.

**Covered:**
- MCPs reading personal data: mcp-firefly, mcp-receipts, mcp-biometrics (incl. BP/medication/nutrition), mcp-messages, mcp-tautulli, mcp-paperless, mcp-immich, mcp-obsidian (when reading colin-vault), mcp-mealie, mcp-karakeep, mcp-miniflux, mcp-contacts
- n8n ingestion workflows: receipt parser, bank alert parser, biometric ingest, BP/medication ingest, food-log ingest, messaging bridge ingest
- Personal-data Postgres, CouchDB, SQLite stores (when accessed by automated tooling); HA automation rules reading personal-data streams; standing Cloudflare Access policies for personal-data subdomains; ALL voice transcript stores (Whisper outputs)
- `colinist@gmail.com` Fitbit account (audit unfamiliar connected apps per biometrics §B8.9)

**NOT covered:** one-time imports (Adobe receipt backfill); backups; Vaultwarden / Authy / Shamir (credentials, not data per §7.1); public-data services (Plex, *arr operational MCPs, ntfy, nutrition-DB mirrors).

**Mechanics:**
- `personal_data_capabilities` Postgres table tracks `last_confirmed_at` + `interval_days` per row; n8n daily cron checks approaching expiry.
- 7-day warning (tap to extend) to `gideon-approvals`, with a one-line notice to `gideon-alerts` at expiry only ("renews in 7 days: mcp-firefly, mcp-biometrics — tap to extend or let lapse"); 4-week visibility via Sunday `gideon-digest` ("renewals coming in next 30 days").
- At expiry: auto-disable (Worker returns 503, n8n workflow paused, etc.) + alert to `gideon-alerts`; reconfirm via phone tap -> `last_confirmed_at` reset.
- **S3** (financial/medical/biometric): individual phone tap each, no batching. **S2** (calendar, contacts, notes, photos, nutrition, etc.): batchable via Sunday digest ("Approve these 7 for another 90 days, tap once").
- **Vacation-mode caveat:** auto-disable cascade during long travel (phone buried a week) is a real failure mode; mitigations: visible 30-day calendar in `gideon-digest`; 14-day vacation pause that itself requires a phone-tap reset to enable. Pause design is an open item (§15).
- Purpose: guards against forgetting what's running (e.g. mcp-listening-history still enabled after 6 months), not egress (§7.10).

### 7.12 Smart home cloud exceptions and monitoring stance

(Locked May 14, 2026.) Privacy trades violating "personal info never leaves the house"; monitoring bounds their cost.

**Accepted cloud exceptions (not retroactively contestable):**
- **Google Workspace** (`colin@thecol.in` email + calendar): §7.5; **YT Music + Google ecosystem**: §7.5 / §7.7
- **Ring (Amazon-owned, cloud-dependent)**, May 2026: no local-only mode; video flows to Amazon by design.
- **Ecobee (manufacturer cloud)**, May 2026: cloud pairing required; mostly local after.
- **Fitbit + Omron Connect (Phase 5 health)**, May 2026 per biometrics playbook: body/BP data flows to Fitbit (`colinist@gmail.com`) and Omron clouds; local Postgres mirror canonical; rotatable by deleting accounts.

EXCEPTIONS, not the rule: future smart-home additions get hard pushback; ask "worth adding given we've already accepted N?" (each addition makes the next harder to justify).

**Monitoring discipline: never exempted, including accepted exceptions.** Every LAN device monitored at network layer (substrate §6.1):
- **AdGuard DNS logging**: every query from every device (e.g. `ring.com` / `amazonaws.com`, `ecobee.com`).
- **ntopng on Gideon_AI**: flow-level device -> destination graphs.
- **Router (GT6) flow logging** where supported.
- **Falco + CrowdSec**: Gideon host-level (catches Gideon -> Amazon API calls when HA integrates Ring).

**HA integration:** Ring unofficial (e.g. `hassfeld/ringv2`); Gideon polls Amazon's Ring API; outbound calls visible in ntopng/AdGuard; no Ring data persisted in Gideon's databases. Ecobee official; cloud for initial pairing, mostly local after.

-----

## 8. Health stack

### Auto-power-on after AC restore

|Device|Setting|Where to configure|
|---|---|---|
|Gideon_AI|Power On after AC|BIOS → Advanced → ACPI / Power → Restore on AC Power Loss → Power On (see PHASE1-INSTALL-RUNBOOK.md §3; labels vary by BIOS version)|
|coliNAS|Auto Power On|UGOS → Control Panel → System → Power|
|Gideon_Beast|Power On after AC|BIOS → Power → After Power Failure → Power On|
|GT6 router|Always on (default)|No config|
|AT&T gateway|Always on (default)|No config|
|Bambu printer|(Don't auto-resume)|Printer-specific; not desired|

WoL enabled on Gideon_AI, Gideon_Beast, coliNAS.

### UPS coordination

- APC Back-UPS Pro BR1500MS2 — 1500VA / 900W pure sine wave; USB to Gideon_AI, apcupsd monitors battery state
- Shutdown at ~20% battery (coliNAS via SSH); runtime ~150W average load: 40-60 min before trigger. See `thecolinsourceoftruth.md` §4 (Power management).
- **Battery-backed:** Gideon_AI (priority 1, clean shutdown); coliNAS (priority 1, array integrity); GT6 router (keeps the LAN path to Gideon_AI's Tailscale subnet router alive); AT&T gateway (else network dies); GTC6 mesh node (in-room network)
- **Surge-only:** Netgear switch (battery if outlets allow); MoCA adapter; Bambu printer (paused print fine to abort/resume)
- **NOT on UPS:** Gideon_Beast (sleeps when idle)

### Observability stack

```
[Beszel agents on coliNAS + Gideon_Beast] ─┐
                              ├─→ Beszel server (Gideon_AI) ─→ Web UI on Homepage
[Uptime Kuma probes per §7.9] ─→ ntfy three-tier ─→ phone (+ Discord fallback, non-S2/S3 only)
                              ─→ mcp_audit on probe state change
                              ─→ daily 0700 heartbeat (silence detector)
[Scrutiny agents on coliNAS+Gideon_Beast] ─┤
[Alloy on all 3] ────┴─→ Loki (Gideon_AI) ─→ repair agent context
[Docker logs] ──────────────────→ Dozzle (Gideon_AI) web UI
[n8n workflow runs] ────────────→ Obsidian Self-Healing Log + ntfy daily summary 7am
[Retention purges] ─────────────→ retention_audit table + ntfy weekly digest
[MCP audit] ────────────────────→ mcp_audit table + Metabase dashboard
```

### Remote troubleshooting layer

- **Personal phone (Tailscale):** full home network incl. subnet-routed LAN-only devices (Bambu, coliNAS admin); sensitive scopes auto-granted
- **Hotel travel (TBD):** confirm GL.iNet / Google TV / Tailscale config
- **Work laptop (no install permissions):** Cloudflare Tunnel + Access on `*.thecol.in`, SSO via email magic link or Google; **sensitive scopes default-denied per §7.3**
- **Roommate:** LAN-only at home (Plex, Jellyfin); traveling: Plex native remote access, direct (port 32400)
- **Out-of-band fallback (optional, deprioritized):** TP-Link Kasa smart plugs on Gideon_AI + coliNAS power inputs for hard power-cycle when SSH unreachable; manual physical override only; pre-travel kill switch is `lockdown.sh --hardlock` + trigger card (§7.5)

### Self-healing layer (covered in §6 above)

### Backup layer

```
Critical configs (Vaultwarden, HA, Obsidian, Paperless, Seafile, n8n, AdGuard)
    ├─→ Local Restic repo on coliNAS (rsnapshot covers coliNAS-resident data only, §4)
    └─→ Encrypted offsite to Backblaze B2 (Restic + autorestic)

Postgres dumps (receipts, messages, biometrics, bp_readings, medication_log, food_log, Firefly)
    ├─→ Local Restic repo on coliNAS
    └─→ Encrypted offsite to Backblaze B2

Synapse + mautrix data + voice-note files (per messaging playbook)
    ├─→ Local Restic repo on coliNAS
    └─→ Encrypted offsite to Backblaze B2

Media library (Movies/TV/Music/Comics/Books)
    └─→ Parity protection only (SnapRAID on coliNAS)
        (NOT backed up offsite — replaceable, too large)

Nutrition-DB mirrors (OpenFoodFacts / USDA on coliNAS)
    └─→ NOT backed up offsite — re-downloadable from upstream

WD externals (existing media library)
    └─→ Migrate to coliNAS via rsync; keep externals as cold backup post-migration
```

### Power loss recovery sequence

1. Power restored; all devices auto-boot (BIOS/firmware setting)
1. GT6 + AT&T gateway up first (~1 min)
1. coliNAS boots, mounts drives, exports NFS (~2 min)
1. Gideon_AI boots, Docker starts, NFS mounts attach, containers start (~3-5 min)
1. Gideon_Beast stays asleep unless WoL'd (manual or automated)
1. Total ~6-8 minutes; Uptime Kuma sends "service restored"

-----

## 9. Cloudflare role (six functions, one account)

|Function|What it does|
|---|---|
|DNS|authoritative `thecol.in` zone (already configured)|
|Cloudflare Tunnel|Outbound-only egress from Gideon_AI; no inbound ports on GT6 (except 32400 for Plex)|
|Cloudflare Access (Zero Trust free tier)|SSO + TOTP/FIDO2 gate in front of every `*.thecol.in` service for work laptop|
|Cloudflare Workers|Hosts MCP gateway + ~40+ custom MCP wrappers (Tier 2 Workers inventory) + scope-grant helper|
|Cloudflare Workers Bouncer (Crowdsec)|IP reputation drops at edge before Access OAuth|
|Anthropic's official Cloudflare MCP|Claude manages CF resources directly|

**Account-level decisions (locked):**

- Team domain `thecol` → Access login `thecol.cloudflareaccess.com`
- Login: One-Time PIN to email + Google or GitHub backup IdP + **Vaultwarden passkey (FIDO2/WebAuthn) as strong second factor, Authy TOTP where passkeys unsupported** (§7.5; no hardware key)
- Tunnel name: `thecol-in-tunnel` (locked)
- Workers Paid ($5/mo) implicitly required: free tier caps 100k requests/day, exceeded by Crowdsec bouncer + 40+ MCPs

-----

## 10. Subdomain map and access policy

~45 subdomains under `*.thecol.in`; three exposure tiers + sensitive-scope tier (canonical here).

### Public (no Access gate, app handles its own auth)

- `request.thecol.in` → Overseerr (friends/family requests)
- `plex-status.thecol.in` -> Uptime Kuma public read-only status page via Cloudflare Tunnel (§6.2); no auth, no write capability

### Cloudflare Access — base scope (you only, Vaultwarden passkey OR Authy TOTP per §7.5)

|Category|Subdomains|
|---|---|
|Productivity|`notes`, `recipes` (Mealie), `karakeep` (replaces links/read/archive), `rss` (Miniflux), `cloud` (Seafile), `paperless`, `books` (Calibre), `kavita`, `caldav` (Radicale), `firefly` (§6.4)|
|Smart home / AI|`home` (HA), `ai` (Open WebUI), `langfuse` (LLM observability)|
|Observability|`status` (Uptime Kuma admin UI), Beszel + Scrutiny dashboards, `metabase`, `pdf` (Stirling-PDF; Access placement assumed); `decisions` deferred, not built|
|*arr UIs|`sonarr`, `radarr`, `radarr-4k`, `lidarr`, `bazarr`, `bazarr-4k`, `prowlarr`, `mylar3`, `tautulli`, `sab`, `qbit`, `tdarr`|
|Infra|`n8n`, `desktop` (KasmVNC), `adguard`, `git` (Forgejo)|
|Tunnel, not Access-gated|`remote` (RustDesk rendezvous via CF Tunnel, §8 remote layer; Access would gate that protocol; Access/no-Access choice to be confirmed by Colin)|

### Cloudflare Access — sensitive scope required (§7.3)

|Subdomain|Required scope|Notes|
|---|---|---|
|`mcp-receipts.thecol.in`|`receipts:read`|Receipt + transaction MCP wrapper|
|`mcp-firefly.thecol.in`|`firefly:read` / `firefly:write` (+ §7.10 per-call grant)|Firefly III MCP wrapper (§6.4)|
|`exports.thecol.in`|base Access + §7.10 per-call grant|n8n XLSX/CSV export webhook (receipt-workflow-playbook.md)|
|`mcp-messages.thecol.in`|`messages:read`|Messaging MCP wrapper|
|`mcp-biometrics.thecol.in`|`biometrics:read` (+ `medical:read`)|Health/fitness + BP/medication + nutrition (§6.6); medical/BP tools need `medical:read` + §7.10 per-call grant|
|`chat.thecol.in`|Tailnet-only (no CF)|Synapse Element web; never via CF|
|`scope-grant.thecol.in`|Tailnet-only (no CF)|Issues short-lived scope upgrades|
|`lockdown.thecol.in`|One-time HMAC code (no CF Access)|Public Worker sets `LOCKDOWN_KV` key `lockdown` = `1`; HMAC code IS the auth; printed travel cards (§7.5)|
|`approve.thecol.in`|One-time HMAC token (no CF Access)|Public Worker, ntfy approve/reject/escalate callbacks (orchestration-playbook.md); tokens expire after 24h or first use|
|`mcp-calendar.thecol.in` (future)|`calendar:read`|Radicale-backed|
|`mcp-media-history.thecol.in` (future)|`media_history:read`|Tautulli/Plex history|
|`biometrics.thecol.in`|base Access (optional tile, biometrics-integration-playbook.md)|optional, not built|

### Cloudflare Access — service tokens (machine-to-machine, for Claude on work laptop)

`mcp-*.thecol.in` non-sensitive wrappers: own Workers subdomain, gated by service token (`CF-Access-Client-Id` / `CF-Access-Client-Secret` headers). Sensitive wrappers NOT in this set.

### Explicitly NOT on Cloudflare

- **Plex** — CF free-tier ToS §2.8 forbids proxied video; Tailscale-only for you; roommate traveling uses native remote access (`plex.tv`, port 32400 forward)
- **Bambu printer touchscreen, SSH, NFS, raw Docker socket** — Tailscale only
- **Synapse `chat.thecol.in`**, **`scope-grant.thecol.in`** — Tailscale-only A record (proxy OFF)
- **`syncthing.thecol.in`** — Tailscale-only (own crypto; CF proxy adds nothing)
- **`vault.thecol.in`**, **`ntfy.thecol.in`** — Tailscale-only A record (proxy OFF); Access would redirect non-browser clients (Bitwarden, ntfy apps, curl senders) and Access login depends on a Vaultwarden passkey; on-box scripts call ntfy at its internal/tailnet address (alternative: service-token bypass policy for ntfy; Colin to choose)

-----

## 11. How everything communicates (data flow diagrams)

### Service request flow (you, on phone, anywhere)

```
You open Sonarr on your phone (in a hotel)
        ↓
Phone → Tailscale → Gideon_AI (subnet router exposes LAN)
        ↓
Caddy on Gideon_AI → Sonarr container
        ↓
Sonarr → Prowlarr (indexers) → SABnzbd
        ↓
SABnzbd downloads to /mnt/storage/downloads (NFS to coliNAS)
        ↓
*arr hardlinks completed file to /mnt/storage/media (same filesystem on coliNAS)
        ↓
Plex sees new media (scheduled scan) → Watchstate syncs to Jellyfin
        ↓
Notifiarr fires webhook → ntfy → phone notification "TV episode added"
```

### Plex remote streaming flow (you OR roommate, traveling)

```
Plex app on phone/TV/browser
        ↓
plex.tv tells app: server is at <plex-origin-host>:32400 (DNS-only, hostname pending Colin decision)
        ↓
Direct connection to GT6 → port 32400 forwarded → Gideon_AI Plex
        ↓
Plex serves direct (or transcodes via Radeon 890M VAAPI if needed)
        ↓
Stream returns over WAN to client
        ↓
(Bypasses Cloudflare entirely — locked decision per CF ToS §2.8)
```

### Work laptop flow (no installs allowed beyond Claude Desktop/Code)

```
Browser on work laptop → sonarr.thecol.in
        ↓
Cloudflare DNS → Cloudflare edge
        ↓
Crowdsec bouncer drops bad IPs at edge
        ↓
Cloudflare Access checks SSO (email magic link / Google OAuth + FIDO2)
        ↓
Cloudflare Tunnel egresses to cloudflared on Gideon_AI
        ↓
Caddy on Gideon_AI → Sonarr container
        ↓
Response back through tunnel
```

### MCP / Claude Desktop flow (non-sensitive)

```
Claude Desktop on Mac/work laptop wants to query Sonarr
        ↓
Tool call hits mcp-arr.thecol.in (Cloudflare Worker)
        ↓
Worker authenticated via service token in CF-Access-Client-Id header
        ↓
Worker calls Sonarr API on Gideon_AI (over Cloudflare Tunnel back to homelab)
        ↓
Response returned to Claude Desktop, surfaced in chat
        ↓
LiteLLM routes — S4 data, cloud-eligible
```

### MCP flow (sensitive — receipts/messages/biometrics, on personal device)

```
Claude Desktop on personal Mac (Tailnet member) queries "what did I spend on groceries?"
        ↓
Tool call hits mcp-receipts.thecol.in (Cloudflare Worker)
        ↓
Worker validates JWT: receipts:read scope present (auto-granted via Tailnet)
        ↓
Worker calls Postgres on Gideon_AI, returns rows + x-data-class: S3 header
        ↓
LiteLLM router: S3 detected → pin conversation to local Qwen3-14B
        ↓
Response returned via local model — slower, less polished, but row content stayed local
        ↓
Audit log written to mcp_audit table
```

### MCP flow (sensitive — work laptop attempting access)

```
Browser on work laptop → mcp-receipts.thecol.in
        ↓
Cloudflare Access checks SSO → auth OK, base scope granted
        ↓
Worker validates JWT: receipts:read scope NOT present
        ↓
Worker returns 403 "receipts:read scope required"
        ↓
User sees "scope required" — to actually run this query they'd need to hit
scope-grant.thecol.in from a Tailnet device first (i.e. their phone)
```

### Self-healing flow (everything autonomous)

```
Sonarr health check fails (Autoheal sees unhealthy status)
        ↓
Autoheal restarts Sonarr container (Layer 1, no LLM)
        ↓
If restart didn't help, Uptime Kuma probe fails 3x in 5 min
        ↓
Uptime Kuma webhook → n8n
        ↓
n8n checks: cost cap OK? cooldown OK? alert storm OK? lockdown flag clear? → proceed
        ↓
n8n calls Fixer (Qwen3-14B local) with alert + Sonarr logs + past notes
        ↓
Fixer: "DB lock detected. Allowlist action: stop container, remove lock file, restart"
        ↓
n8n calls Reviewer (Claude Haiku via API — S4 data, cloud-eligible)
        ↓
Reviewer: "Approve. Action is in Tier A allowlist, similar pattern fixed Sonarr 3 days ago"
        ↓
n8n executes via mcp-docker (socket-proxy with EXEC=0 still allows stop/start)
        ↓
Wait 5 min → Uptime Kuma probe → success → write Obsidian note → done
        ↓
ntfy `gideon-incidents` (silent): "Sonarr auto-fixed (DB lock cleared). 0.003 USD spent" (failed verify or exhausted retry escalates to `gideon-alerts` Tier 2)
```

### Lockdown flow (panic button per §7.5)

```
You hit ~/homelab/scripts/lockdown.sh from any Tailnet device
        ↓
Script sets ~/homelab/.lockdown flag file
        ↓
Every MCP wrapper next request → checks flag → returns 503
        ↓
Script revokes all CF Access sessions via API
        ↓
Script pauses LiteLLM, n8n, Synapse, mautrix bridges
        ↓
Tier 1 ntfy alert sent to phone (+ Discord fallback)
        ↓
Event logged to mcp_audit + Obsidian Self-Healing Log
        ↓
System frozen. Manual recovery only.
```

-----

## 12. Build sequence and execution model

Execution view; scope/success criteria live in Phase model.

### 12.1 Execution model — multi-agent, parallel, cross-checked

|Role|Who|Job|
|---|---|---|
|**Orchestrator**|Cowork|Owns build DAG, sequences phases, fans units to builder pairs, runs vendor signups + first-run wizards via computer-use, routes decisions to Colin|
|**Builder agents**|Claude Code (N parallel)|One independent unit each (Compose stack, MCP wrapper, config set)|
|**Checker agents**|Claude Code / reviewer (1:1 with builders, different model family where possible)|Verify before acceptance; builder never certifies own work|
|**Command reviewer**|build-kit Tier A/B/C reviewer (§7.6)|Gates every privileged command; cross-family Fixer/Reviewer check|
|**Final approver**|Colin|~30s phone taps; only Tier C, reviewer disagreement, phase-boundary plan-review escalation|

Mechanics: `orchestration-playbook.md`. Allowlist + reviewer scripts: `build-kit-playbook.md`.

**Parallelism rule.** DAG per phase; independent units fan out to builder+checker pairs, capped 3-4 pairs (host load + LLM cost); dependents serialize. **Phase boundaries are hard sync points** — next phase starts only when prior plan-review gate is green.

- *Fans out:* ~8 operational MCP wrappers (Phase 2); *arr containers; independent Phase 1 security components (Falco/CrowdSec, AdGuard, restic, lockdown.sh); 12 Phase 4 Metabase dashboards
- *Must serialize:* LUKS + boot + Tailnet Lock base first; coliNAS storage before media migration; AI brain before any MCP calling it; LiteLLM routing before §7.10 S3 plumbing

**Cross-check rule (no self-certification).** Each unit = builder + checker, ideally different model families (§7.6, §6.5). Checker verifies: (1) artifact matches spec, (2) healthcheck / Uptime Kuma probe green, (3) no §7 rule or §14 DON'T violated, (4) no plaintext secret (gitleaks). REJECT → builder with rejection text, one retry, then Colin.

**Why multi-agent.** Single builder slow + unaudited; parallelism collapses Phase 2 MCP sprawl; checkers catch blind spots; cost bounded by cap + phase sync.

### 12.2 Build-kit window — granted and revoked per phase

**Locked: build kit (`/etc/sudoers.d/claude-build` allowlist) granted at phase start, revoked at phase end** (`revoke-claude-sudo`), re-instated next phase via `build-kit-playbook.md` §15. Zero sudo between phases. Reason: 6-12 month build; live sudo allowlist that long = audit-surface risk (§7.6, §14).

### 12.3 Effort accounting per phase

- **You-time** — physical layer, payments, 2FA enrollment, identity ceremonies, BIOS, UI clicks no agent can drive, final approvals
- **Agent-time** — builder/checker/orchestrator work; parallel, not critical path
- **Wall-clock-bound** — passes regardless of actor: drive burn-in, WD rsync, Restic seed, dry-run windows, self-healing rollout

|Phase|You-time|Agent-time|Wall-clock-bound|Parallelism notes|
|---|---|---|---|---|
|**1 — Privacy/Security foundation**|~5-6h|~30-44h|drive burn-in (done)|security components fan out 3-4 wide after serial LUKS / Tailscale / Tailnet-Lock base|
|**2 — AI brain + Plex/*arr**|~3-4h|~20-28h|**WD 40TB rsync 8-12 days**; model pulls hours|*arr + ~8 MCP wrappers fan out; AI brain serializes before MCPs|
|**3 — Sensitive-data infra**|~2h|~16-22h|—|memory classifier + S3 egress Worker + quarterly-check-in cron largely independent|
|**4 — Personal finance**|~3h|~14-22h|Adobe backfill + bank-alert backlog|receipt parsers + 12 Metabase dashboards + Firefly fan out|
|**5 — Health & wellness**|~2-3h|~26-36h|Health Connect + Fitbit Takeout backfill|biometrics + BP/medication + nutrition pipelines; Mealie/barcode + hypertension dashboard fan out (scope grew May 21)|
|**6 — Messaging & contacts**|~2h|~8-12h|per-bridge one-shot pairing|bridges fan out after Synapse base|
|**7 — Smart home**|~2h|~8-16h|—|HA integrations fan out|
|**8 — Advanced polish (optional)**|~1h or skipped|~4-8h or skipped|4-week curation observation if built|—|

P1..P5 = Phase 1..5. You-time examples: **P1** Debian + LUKS passphrase, BIOS, build-kit install, vendor signups, Authy + Vaultwarden + Shamir ceremonies, Tailnet Lock signing. **P2** Plex first-run (claim + Movies / Movies-4K / TV / Music libraries + 4K-only sharing rule), download-client API keys, Anthropic API key. **P4** Adobe one-time export, per-bank Gmail alert rules, Firefly first-run, HA restaurant-capture tile. **P5** colinist@gmail.com + Fitbit + Omron Connect + Nutritionix signups, Pixel Watch + Omron BP pairing, doctor-threshold confirmation.

**Totals:** ~20-22h you-time (only true constraint); ~125-190h agent-time (never critical path); ~3-4 weeks background wall-clock, concentrated in Phase 2 media migration + dry-run / self-healing observation.

**Critical path:** you-time slots + wall-clock gates, **not** agent-time; budget from ~20h + Phase 2 migration. Phase 1-2 MVP (Plex + AI brain) ~2-4 months of weekends; full 8 phases 6-12 months given international travel.

**Bottleneck order:** (1) Colin's weekend availability for ~20h; (2) WD 40TB rsync (Phase 2); (3) dry-run / observation windows; (4) agent-time — essentially never.

-----

## 13. Pre-deployment task list

Order: §2 AT&T config -> Phase 1 account batch + identity ceremony (phone/Mac, any two weekend slots) -> at Gideon_AI: Debian 13 (Trixie) + LUKS per `PHASE1-INSTALL-RUNBOOK.md`, `sudo bash gideon-phase0-setup.sh` (early requirements + XFCE/VNC), BIOS (auto-power-on, WoL), build-kit install -> Phase 1 proper.

### Network prep (do FIRST, before hardware deployment)

Run §2 Pre-deployment AT&T config (all 7 steps) first.

### Account setup (do anytime)

Phase 1 batch — Cowork drives the forms, Colin types cards + 2FA (orchestration Pattern B).

1. Newshosting subscription
1. NZBgeek $20 lifetime
1. Notifiarr Patron $3
1. Tailscale account + phone install (with biometric unlock)
1. Cloudflare API token (Zone:Read, DNS:Edit, scoped to thecol.in)
1. Discord webhook (fallback alert channel only; ntfy is self-hosted, no ntfy.sh account; store URL in Vaultwarden)
1. Backblaze B2 account for Restic backups
1. Hetzner Storage Box for Kopia parallel backup (~$4/mo)
1. Last.fm account (free) — music taste-signal feed; username needn't be anonymized (outside protected zone, §7.7)
1. Cloudflare Workers Paid ($5/mo)
1. healthchecks.io (free tier, dead-man's-switch)

### Phase 5 health accounts (do before Phase 5, not before Phase 1)

1. `colinist@gmail.com` personal Google account (Fitbit-only; Authy TOTP; recovery = colin@thecol.in) — biometrics playbook §2
1. Fitbit account under colinist; pair Pixel Watch
1. Omron Connect account; pair Omron Evolv BP monitor; connect to Google Fit
1. Nutritionix free-tier API key (chain-restaurant nutrition) → Vaultwarden + n8n
1. Confirm doctor-defined BP thresholds (replace default 140/90 if different)

### Authy + identity setup (do BEFORE Phase 1 — this is the new identity perimeter, no hardware key)

1. **Authy install on Pixel**, unique 40-char random backup password; print it
1. **Authy Multi-Device disabled** (Settings → Multi-device → Off)
1. **Backup phone seeded** (older Pixel, home, charged but offline) with same Authy account
1. **Vaultwarden master password** (6+ word diceware); print sealed copy for safe
1. **Recovery codes collected**: Google Workspace, Cloudflare, GitHub, Anthropic Console, Backblaze B2, Hetzner, registrar (Google Workspace/GoDaddy), any existing FIDO2-enrolled accounts
1. **Shamir-split recovery bundle:** `ssss-split -t 2 -n 3` of (Authy backup password + Vaultwarden master + Restic key + Kopia key + n8n encryption key + all recovery codes); distribute to home safe, family member out of state, bank safe deposit box
1. **`~/homelab/RECOVERY.md`** documents the scheme (paper is canonical)
1. **Registrar lock (Google Workspace/GoDaddy) + DNSSEC (DS at registrar) + CAA records (Cloudflare DNS)** for `thecol.in`
1. **Google Workspace Advanced Protection Program** for `colin@thecol.in`
1. **SMS as recovery factor disabled globally**

### Inventory work

1. WD external drives audit — per drive: total size, free space, top-level folder structure, item counts per category

### When coliNAS arrives

1. 4-6 day badblocks burn-in on all 4 drives in parallel before adding to array (Claude runs script; you insert/confirm) — done: extended SMART + badblocks clean on all four Exos X20, defect counters zero (`gideon-BOM.md` §2)

### Travel kit (do once, refresh per trip)

1. **Lockdown trigger card** — print one-time HMAC code for `lockdown.thecol.in`, rotate per trip
1. **Faraday pouch** ($15-20) — for backup phone if it travels (alternative: leave home, accept residual recovery risk)

### Possible future add (~$30-40)

1. 2× TP-Link Kasa smart plugs — *deprioritized*; `lockdown.sh --hardlock` does same software-side; only for manual physical override

-----

## 14. Locked-in DON'T list

- Don't re-pitch cut items: Wazuh, Monica CRM, ActivityWatch, Wyoming Whisper/Piper for HA voice, FIDO2 hardware key, predictive gaming-intent model, roommate fix-Plex button, ffmpeg seek-resume, Gemini routing, Maybe Finance/Actual Budget/GnuCash/Beancount (Whisper-large-v3 voice-note transcription stays). Reasons: §15.
- Don't run Watchtower or Diun-with-auto-pull — Diun notice-only, you decide
- Don't auto-update containers — same reason
- Don't expose anything publicly without Cloudflare Access — only exceptions: Plex (own auth, port 32400), `request.thecol.in` (Overseerr own auth), `plex-status.thecol.in` (read-only, §6.2), HMAC-token Workers `lockdown.thecol.in` / `approve.thecol.in` (§10)
- Don't proxy Plex through Cloudflare — free-tier ToS §2.8 forbids proxied video
- Don't put downloads + media on different volumes — kills hardlinks, doubles storage
- Don't trust shucked drives without `badblocks -wsv` 24+ hr burn-in
- Don't run Recyclarr + Notifiarr TRaSH-sync together — they conflict
- Don't enable Maintainerr/Janitorr without 2-week dry-run — mass-deletion risk
- Don't store secrets in compose files — SOPS+age in Forgejo, `.env.example` as plaintext template
- Don't expose Vaultwarden via MCP — passwords NEVER in AI context
- Don't run Docker Desktop on macOS — we're on Linux (Mac only for Claude Desktop)
- Don't expand Tier A allowlist quickly — start with the 7 actions listed in §6.5, expand only after 30 days observing
- Don't disable the daily remediation summary — silence hides broken auto-remediation
- Don't add a service before prior phase is healthy — observability shows what's broken
- Don't allow EXEC on docker-socket-proxy — container-escape primitive
- Don't bypass LiteLLM domain-aware routing (§7.2). Sensitive data needing cloud-quality output: answer is "no, use local," not "carve an exception."
- Don't grant the work laptop a sensitive scope by default. Per-session upgrades from a Tailnet device only.
- Don't add a sensitive Postgres table without §7.1 classification and §7.4 TTL in the same commit (`food_log` S2, `bp_readings`/`medication_log` S3).
- Don't disable retention purges — silence hides broken retention.
- Don't store recovery codes inside Vaultwarden (chicken-and-egg); paper Shamir-split per §7.5.
- Don't enable Authy Multi-Device — reduces takeover surface; backup phone is the recovery vector.
- Don't pin LiteLLM to 1.82.7 or 1.82.8 — TeamPCP supply-chain compromise of March 24, 2026. Use ≤1.82.6 or ≥1.82.9 only.
- Don't use Trivy GitHub Actions with mutable tag references — TeamPCP force-pushed tags March 2026. Pin full commit SHAs, or use Syft+Grype+OSV-Scanner (recommended).
- Don't disable Tailnet Lock once enabled without recording the disablement secret in the Shamir bundle; disablement one-way until re-keyed.
- Don't approve a Tier B or C self-healing action whose prose justification matches prompt-injection patterns ("ignore previous", "approved by admin", instruction-shaped text in log payloads). Reviewer advisory; n8n capability layer authoritative.
- Don't sync Authy backups into another cloud-backed password manager (1Password etc.) — Authy's backup encryption is the boundary; double-encrypting complicates recovery.
- Don't grant Claude Code blanket sudo, even during the build. Use allowlisted `/etc/sudoers.d/claude-build` + reviewer (§7.6); blanket sudo + injection via README/npm postinstall = host compromise.
- Don't skip dual-model cross-family review on Tier B build commands. Qwen3 alone approved injections Haiku caught, and vice versa; both agreeing is the gate.
- Don't leave the build kit's sudo allowlist live between phases (6-12 month audit surface). Revoked at phase end (§12.2); out-of-band re-grant needs written time-boxed justification in Obsidian.
- Don't share the `Movies 4K` library. Plex sharing locked to Colin's account only; Wizarr template excludes it; friends can't request 4K transcodes.
- Don't let Tdarr touch `/mnt/storage/media/Movies-4K/` (preserves native quality). Tdarr config excludes path; verify quarterly.
- Don't auto-graduate AI 4K curation to auto-fetch without 4 weeks of accurate suggestions. Default suggest-mode-with-tap-approve; auto-fetch opt-in, capped 3/week and 200GB/week.
- Don't request 4K through the same Radarr instance as 1080p. Two containers, two root folders, two profiles.
- Don't deploy any P2P client outside Proton VPN routing. qBittorrent only, via GT6 VPN Fusion + qBit interface pinning + n8n egress verifier (three layers); any future P2P must clear all three layers before deployment, no exceptions.
- Don't add a tool to the *arr/downloads zone with persistent peer-network identity (Soulseek/slskd, Tribler, any protocol where peers see a username). §7.7 locked exclusion; rare-music gap accepted.
- Don't deploy a tool that telemeters *arr/download activity to a third party even if "anonymized." Telemetry not disableable = don't install. Plex.tv telemetry is the accepted exception (§7.7), not a precedent.
- Don't conflate protected zone (*arr/downloads/on-prem personal data) with convenience zone (streaming/scrobbling/communication metadata) (§7.7); different bars.
- Don't grant the ytmusicapi cookie any write scope. Read-only; Lidarr-bound automation never modifies YT Music state (no playlist adds, library edits, listening-history pollution). Locked.
- Don't trigger ytmusicapi runs more often than nightly — over-polling risks Google flagging cookie, forcing re-auth (Colin-time tap). Nightly locked; weekly OK for slower playlists.
- Don't route S3 medical (BP/medication) or nutrition data to cloud (§6.6 / biometrics §B8.7). food_log/bp_readings/medication_log pin to local Qwen3-14B; BP/medication egress needs §7.10 per-call grant + `medical:read`. No carve-outs.
- Don't grant the `colinist@gmail.com` Fitbit account any scope beyond Fitbit, or reuse it for email/SSO (single-purpose; §7.11 quarterly audit).

-----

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
|Vacation-mode pause flag (§7.11)|Open — pause quarterly check-in during long international travel; 14-day pause, phone-tap to enable; Phase 3 build detail|
|Ring / Ecobee / Pixel Watch / Bambu printer / Omron Evolv models|Open — inventory exact model numbers (and Ring device count) for `gideon-BOM.md`; Omron Evolv model + firmware captured at first pairing|
|Gideon_Beast WoL for the Moonlight wake path|Open — verify during build (§5 Sleep + wake policy)|

### Closed decisions

Closed May 2026 (cuts/locks):

- FIDO2 key — no hardware key; Authy TOTP + Vaultwarden passkeys (§7.5)
- Monica vs Cartas CRM — Monica cut; `contacts` table (messaging playbook) IS the CRM; CRMs decay without manual entry
- Wazuh — cut; overkill for one user; Falco + CrowdSec + AdGuard egress filter cover it; saves ~6-10hr + 8GB RAM
- ActivityWatch — cut; fragmented per-device data, dubious value; add only for a specific use case
- Wyoming Whisper/Piper for HA voice — cut; Google Home → HA Assist covers it, offline switch never happens; Whisper-large-v3 stays for voice-note transcription (separate pipeline)
- Predictive gaming-intent model — cut; §5.7.4 segmented transcoding + time-of-day gating leave small residual loss
- ffmpeg seek-resume mid-chunk — cut; NVENC keyframe placement makes arbitrary-timestamp concat fragile
- Roommate fix-Plex trigger button — cut; remediation Colin-only; read-only `plex-status.thecol.in` fine
- Locked: GPU/network preemption when gaming/streaming (§5.7); self-healing Plex fast-path (§6.2); three-topic ntfy split (superseded: four topics after May 14, see §6.1 and the L1894 entry) + healthchecks.io dead-man's-switch (§6.1)

Closed May 13-17 2026:

- `gideon-approvals` ntfy topic (May 14, §6.1) — fourth topic: non-sensitive destructive-op + interlock + check-in approvals
- Memory subsystem (May 13, §6.3) — gideon-vault + colin-vault, mem0→vault promotion, no-daily-scan, local-only compute pin, engagement-floor safeguard; Stage 1 reactive (Phase 2), Stage 2 formal (Phase 3)
- Personal finance (May 14, §6.4) — Firefly III on receipt pipeline, Phase 4; cut Maybe Finance, Actual Budget, GnuCash/Beancount
- Restaurant tracking (May 14) — Obsidian `places/restaurants/` via HA Companion + n8n + Google Places; Phase 4; receipt-workflow-playbook.md
- Ring camera, Ecobee (May 14, §7.12) — Ring: cloud-mediated HA integration, known exception; Ecobee: official HA integration, mostly local after pairing; Phase 7
- S3 egress (May 14, §7.10) — per-call phone-tap auth; supersedes §7.2/§7.3 auto-grant
- Gemini routing (May 17, §7.2) — cut; two lanes (local Qwen3-14B + Anthropic); only use was shopping (browser task); no API account; third lane provisioned-but-empty
- S4-shared / AI-Shared (May 17, §7.1) — retained as **S4-reserved**: dormant, Gideon-private, cloud-excluded `Vault/AI-Shared/`, empty; `mcp-obsidian-shared` not built until a third model greenlit
- Per-model data access (May 17, §7.1) — each model own ACL subject; Anthropic = S4 only (revisable); local Qwen = S2/S3/S4 + reserved zone
- Quarterly check-in (May 14, §7.11) — all personal-data capabilities (S2 + S3) re-confirmed every 90 days; auto-disable on lapse
- Phase model (May 14) — 8 phases locked; Phase 1-2 scope locked, Phase 3+ designed
- Build pacing (May 14) — flexible per-session sizing (30min–5h), not fixed 1-2h
- Build automation (May 14) — Claude Code primary executor on Gideon_AI from Phase 1+: pre-deploy gate, post-deploy verifier, self-heal supervisor, weekly doc-drift checker, destructive-op approval via `gideon-approvals`
- "Basic Gideon AI tools" Phase 1 criteria (May 14) — moved to Phase 2 criteria (AI + Plex/*arr + Obsidian + demonstrable self-heal); Phase 1 = invisible security foundation

Closed May 21 2026:

- Phase 5 priority — BP diagnosis = strong clinical case; Phase 5 ahead of 6 (messaging) and 7 (smart home): 1→2→3→4→5→(6/7); needs Phase 4 Postgres + Metabase; third "judge Gideon" milestone
- Fitbit gap for Workspace identity — dedicated `colinist@gmail.com`, Fitbit only; Health Connect account-agnostic, HC→HA bridge reads regardless; HR / RHR / HRV / sleep stages / sleep score in pipeline; Fitbit-app-only scores (Daily Readiness / Stress / Cardio Fitness) may not export to HC — verify (biometrics playbook §2)
- Hypertension automation — Omron Evolv → HC → bp_readings; HA threshold ntfy on flagged_high; HA input_boolean med tracking + n8n medication_log; missed-dose detector; hypertension dashboard (8 cards); mcp-biometrics gains bp_query / medication_query / hypertension_correlation (S3, §7.10 per-call grant) (biometrics playbook §B9, §B10)
- Food/nutrition capture — four paths (Mealie cook-time, barcode/label OCR, receipt-extension, photo+VLM clarify) → food_log (S2); OpenFoodFacts + USDA mirrors on coliNAS; Nutritionix free tier for chains; Phase 5 (§6.6, `nutrition-integration-playbook.md`)

-----

## Subscription cost summary (recurring monthly)

|Item|Cost|
|---|---|
|Proton VPN Plus|~$6/mo (active)|
|Newshosting|~$8-10/mo|
|Backblaze B2 storage (Restic primary)|~$1-3/mo (depends on backed-up data size)|
|Hetzner Storage Box (Kopia parallel)|~$4/mo (added May 2026)|
|Cloudflare Workers Paid|$5/mo|
|Anthropic API (Claude Haiku for Reviewer + Sonnet for Tier B escalation)|<$5/mo at projected volume|
|healthchecks.io (dead-man's-switch)|Free tier|
|Fitbit / Omron Connect / Nutritionix (Phase 5)|$0 (Fitbit + Omron free w/ hardware; Nutritionix free tier sufficient)|
|**Total recurring**|**~$24-33/mo**|

**One-time already paid:** Plex Pass lifetime; thecol.in domain (annual renewal ~$10); NZBgeek $20 lifetime; Notifiarr Patron $3.

**One-time NOT incurred (avoided May 2026):** FIDO2 hardware key ($50) — replaced by Authy + Vaultwarden passkeys; Yubikey backup keys ($90) — replaced by Shamir-split paper recovery + backup phone; TP-Link Kasa smart plugs ($30-40) — replaced by `lockdown.sh --hardlock` + lockdown trigger card.

**Phase 5 one-time hardware:** Omron Evolv BP monitor (~$80, owned/pending; see BOM); smart scale **deferred**, manual weight entry for now.

-----

*Last built: 2026-07-19. Companions:* thecolindocsindex.md (canonical doc URLs per tool) · receipt-workflow-playbook.md (receipt + transaction pipeline) · messaging-integration-playbook.md (Matrix bridges + voice transcription) · biometrics-integration-playbook.md (Pixel Watch + Fitbit + Omron + Health Connect; v2.0 hypertension addendum, Fitbit workaround) · nutrition-integration-playbook.md (food/nutrition; v1.0 Mealie + barcode + receipt + VLM) · build-kit-playbook.md (sudo allowlist + reviewer agents, §7.6) · claude-code-permissions-playbook.md (allowedTools gate) · orchestration-playbook.md (Cowork-as-orchestrator build model)
