# Project Gideon — Source of Truth

**Project:** Gideon (the homelab/AI system at thecol.in)
**Last updated:** July 19, 2026 (folded in the May 21 Phase-5/BP patch set — Phase 5 re-scoped and no longer deprioritized, §6.6 nutrition capture added, §15 hypertension/nutrition/Fitbit/Omron rows; **also 2026-07-19: Gideon_AI OS corrected Debian 12 → Debian 13 Trixie for HX 370 hardware support, XFCE+VNC build surface confirmed, Phase-1 install runbook + phase-0 bootstrap script added**; prior — May 17: Gemini cut from routing, §7.1/§7.2 rewritten, S4-reserved zone, per-model access principle)
**Status:** Hardware procurement complete. Gideon_AI delivered + smoke-tested May 14. coliNAS burn-in complete. Gideon_Beast on hand (running as `colinseum` pre-Bazzite reformat). Phase 1 not yet started.

This document supersedes all prior summaries and artifacts. Where past chats contradicted each other, the most recent locked decision wins. Notable supersessions called out inline.

**Naming convention (locked May 2026):**

- **Gideon** — the umbrella project name
- **Gideon_AI** — Minisforum AI X1 Pro-370, the always-on backbone
- **Gideon_Beast** — NUC11 Beast Canyon, on-demand GPU + Steam
- **coliNAS** — UGREEN DXP8800 Plus, the storage layer

Tailscale-friendly hostnames (lowercase, dashes): `gideon-ai`, `gideon-beast`, `colinas`. Display names in docs and conversation use the cased forms above.

-----

## Table of contents

- **Phase model** *(new — May 14, 2026; 8-phase build structure — supersedes the §12 Phase 0→6i sequence conceptually)*
1. Hardware inventory (purchased + already owned + deferred)
1. Network stack (physical + logical + bandwidth realities)
1. Software stack — Gideon_AI (always-on backbone)
1. Software stack — coliNAS (storage layer)
1. Software stack — Gideon_Beast (workstation + GPU burst node)
- 5b. User-specified apps (Handbrake, LibreOffice, Blender, GIMP, DaVinci Resolve, VLC, Warp, Mylar3)
- 5.7. GPU/network preemption and task preservation *(new — May 2026)*
1. Cross-machine systems (AI brain, self-healing, MCP, monitoring, backup)
- 6.1. Baseline service robustness + notification topology *(new — May 2026)*
- 6.2. Plex Resilience subsystem *(new — May 2026)*
- 6.3. Memory subsystem under self-healing *(new — May 2026)*
- 6.4. Personal finance manager (Firefly III) *(new — May 14, 2026)*
- 6.6. Food / nutrition capture *(new — May 21, 2026)*
1. **Data governance and privacy policy** *(new — May 2026)*
1. Health stack (UPS coordination, auto-power-on, observability, self-healing)
1. Cloudflare role (six functions, one account)
1. Subdomain map and access policy
1. How everything communicates (data flow diagrams)
1. Build sequence and execution model *(multi-agent, parallel, cross-checked — rewritten May 2026)*
1. Pre-deployment task list
1. Locked-in DON'T list
1. Open questions / deferred decisions

-----

## Phase model

*Locked May 14, 2026. The build executes in eight phases, each with discrete scope and validatable success criteria. Phase 1 is required before Phase 2; Phase 2 before Phase 3; Phase 4-7 are independent of each other once Phase 3 ships; Phase 8 is optional polish that may never be built. (May 21 update: Phase 5 priority elevated on clinical grounds — see §15 — but sequence dependencies are unchanged.)*

> **Reconciliation note:** this 8-phase model is the authority for phase **scope and success criteria**. §12 ("Build sequence and execution model") is its companion **execution** view — the multi-agent build model, per-phase effort accounting, and parallelism — rewritten May 17, 2026 to match this model. The two are consistent; §12 does not restate scope.

### Phase 1 — Privacy / Security foundation
**Components:** LUKS encryption (root + data volumes), Tailscale + Tailnet Lock, Cloudflare Tunnel + CF Access, Vaultwarden + Authy + Shamir-split paper recovery, AdGuard DNS egress filtering, Falco + CrowdSec runtime security, restic encrypted backups to coliNAS, `lockdown.sh` travel posture, coliNAS storage finalized (mergerfs + SnapRAID), observability primitives (ntfy + healthchecks.io + Uptime Kuma + Beszel + Scrutiny + ntopng), HA Companion app on Pixel (UPS coordination only), self-heal primitives (Autoheal, n8n container, alert→action templates).

**Success criteria:** SSH via Tailscale works. Falco alerts on tampering. Nightly backups flow to coliNAS. Phone gets ntfy on every security event. `lockdown.sh` tested end-to-end. ntopng shows all device→destination flow visibility.

**Time:** 35-50h focused work.
**Output to user:** invisible foundation. No user-facing apps. Security perimeter exists; nothing runs behind it yet.

### Phase 2 — AI brain + Plex/*arr + dependencies
**Components:** Ollama + Qwen3-14B + Open WebUI at `ai.thecol.in` (CF Access gated), LiteLLM (basic routing, structure for Phase 3 S3 rules), SearXNG web search subsystem (§3) + Open WebUI web search config + mcp-searxng, Obsidian LiveSync (CouchDB) + mcp-obsidian, Plex + Sonarr/Radarr/Prowlarr/Bazarr/Lidarr/Recyclarr + Radarr-4K, download clients via Proton VPN (qBittorrent through gluetun + SABnzbd), indexers (Newshosting/NZBgeek/DrunkenSlug), Overseerr + Tautulli (UI only) + Tdarr + Posterizarr, 40TB media migration from WD Passports (rsync), Plex Resilience subsystem (§6.2) activated, operational MCPs (mcp-plex, mcp-{sonarr,radarr,prowlarr,bazarr,lidarr,overseerr,qbittorrent,sabnzbd}), Obsidian notes convention live (gideon/sessions/, incidents/, decisions/, runbooks/, journal/).

**Success criteria:** Plex serves roommate. *arr stack auto-downloads. Overseerr accepts requests, hands off to *arr. "Hey Gideon, what's downloading?" returns answer via local LLM. AI reads/writes Obsidian. Killed container auto-recovers (manufactured failure → demonstrated self-heal).

**Time:** 25-35h focused work.
**Output to user:** working media server + AI brain. **First "judge Gideon" milestone.**

### Phase 3 — Sensitive-data infrastructure
**Components:** Formal memory subsystem (§6.3) — mem0 + nightly vault promotion to gideon-vault + colin-vault with content classifier filtering S3. LiteLLM full domain-aware routing per §7.2. S3 egress per-call auth (§7.10) — Cloudflare Worker grant flow. Quarterly check-in workflow (§7.11) — `personal_data_capabilities` table + n8n cron + 7-day warning + auto-disable. mcp-memory.

**Success criteria:** S3 routes only to local Qwen (verified). Per-call grant flow works end-to-end via phone tap. 90-day check-in simulation triggers auto-disable correctly. Vault classifier filters S3. AI recalls from gideon-vault.

**Time:** 20-25h focused work.
**Output to user:** secure plumbing only. Prerequisite for everything in Phase 4-7 that touches sensitive data. No user-facing apps.

### Phase 4 — Personal finance
**Components:** Receipt pipeline (Phase D of receipt-workflow-playbook.md) — Gmail parser, Adobe backfill, Postgres receipts/transactions tables, Metabase dashboards (12 pre-spec'd), mcp-receipts. Firefly III (§6.4) — accounts, budgets, bills, forecasting, mcp-firefly (66 tools via fabianonetto). Firefly III Data Importer. n8n sync: receipts → Firefly. Bank email alert parsing. `exports.thecol.in` webhook. Restaurant capture workflow (HA Companion tile + n8n + Google Places + Obsidian `places/restaurants/` auto-stub).

**Success criteria:** Receipts auto-parsed from Gmail. Firefly shows running balances. Budget burn-down dashboard works. Projection queries return correctly. Monthly reconciliation chore documented in journal. Restaurants captured via 10-15s phone workflow.

**Time:** 18-26h focused work (includes restaurant capture +3-4h).
**Output to user:** full bookkeeping. **Second "judge Gideon" milestone.**

### Phase 5 — Health & wellness

*Scope expanded May 2026 following BP diagnosis. Includes hypertension automation, medication tracking, and food/nutrition capture pipeline. **No longer deprioritized** — clinical use case justifies the build.*

**Components:** Pixel Watch + Fitbit (via `colinist@gmail.com` personal account, see biometrics playbook §2) → Google Fit/Health Connect → `biometric_*` tables (S2/S3) per `biometrics-integration-playbook.md`. Omron Evolv BP monitor → Omron Connect → Fit → HC → `bp_readings` table (S3). Medication tracking via HA `input_boolean.bp_med_*` + n8n → `medication_log` table (S3) per biometrics playbook §B9. BP threshold alerting via HA → ntfy `gideon-alerts` topic per biometrics §B9.1. mcp-biometrics extended with `bp_query`, `medication_query`, `hypertension_correlation`, `food_*` tools. Hypertension dashboard (Metabase) per biometrics §B10. **Food/nutrition pipeline per `nutrition-integration-playbook.md`** — four input paths (Mealie cook-time, barcode/label OCR, receipt-extension, photo + VLM clarify) → `food_log` table (S2). OpenFoodFacts + USDA FoodData Central self-hosted mirrors on coliNAS. Nightly rollup → `biometric_daily.sodium_total`/`calories_consumed`/etc. Cross-domain joins to receipts/sleep/BP/medication. Smart-scale decision: **deferred** — manual weight entry for now.

**Success criteria:** RHR/HRV/sleep score/activity flow nightly (Fitbit gap closed via colinist workaround, verified per biometrics §2). BP readings auto-ingested from Omron with threshold ntfy firing on configurable bounds. Medication adherence rate visible in hypertension dashboard. Food logged via at least the Mealie + barcode paths with sodium totals rolling up to `biometric_daily`. Trend queries answer via mcp-biometrics with phone-tap auth per §7.10. Cross-domain query "BP vs prior-night sleep vs prior-day sodium vs same-day med adherence" returns a usable chart.

**Time:** 22–32h focused work (was 10–15h; nutrition pipeline +14–18h, hypertension addendum +4–5h, BP/medication data model +1h).
**Output to user:** clinical-grade tracking for an actual diagnosed condition. **Third "judge Gideon" milestone.**

### Phase 6 — Messaging & contacts
**Components:** Messaging integration per messaging-integration-playbook.md (iMessage, SMS bridges). Contacts table (homelab CRM, replaces Monica). mcp-messages + mcp-contacts. CardDAV sync via Radicale.

**Success criteria:** Message history searchable. Contacts canonical. "When did I last talk to X about Y?" returns answer.

**Time:** 10-15h focused work.
**Output to user:** communication memory integrated.

### Phase 7 — Smart home expansion
**Components:** Full HA expansion (lights, sensors, climate, presence detection). Bambu printer integration (ha-bambulab, bambu-mcp, BlenderMCP, Bambu Studio Flatpak). Ring HA integration (via cloud API per §7.12). Ecobee HA integration (local after cloud pairing per §7.12). Google Home → HA Assist voice. mcp-ha, mcp-n8n, mcp-homepage. mcp-tautulli (S3 watch history, requires Phase 3).

**Success criteria:** Voice commands work. HA automations fire. 3D prints submittable via Claude. Watch-history queries work (post-Phase 3). Ring/ecobee egress logged in ntopng per §7.12.

**Time:** 10-20h focused work.
**Output to user:** full smart home + printer + watch history.

### Phase 8 — Advanced polish (optional)
**Components:** 4K curation workflow (if needed), domain registrar migration to Porkbun/Namecheap, performance tuning, anything not yet covered. *Likely never built.*

**Time:** 5-10h or skipped.

### Cumulative estimate
| Phase | Hours | Cumulative | Judge milestone? |
|-------|-------|------------|------------------|
| 1 | 35-50h | 35-50h | No |
| 2 | 25-35h | 60-85h | **YES — Plex + AI** |
| 3 | 20-25h | 80-110h | No |
| 4 | 18-26h | 98-136h | **YES — finance** |
| 5 | 22-32h | 120-168h | **YES — health/BP** |
| 6 | 10-15h | 130-183h | Messaging |
| 7 | 10-20h | 140-203h | Smart home |
| 8 | 5-10h | 145-213h | Optional |

**Elapsed-time estimate:** 6-12 months for full plan given international work travel cadence. Phase 1 alone is realistically 2-3 months elapsed.

-----

## 1. Hardware inventory

### Purchased (in transit) — total ~$5,104

|Item                                                                               |Cost   |Where               |Status   |
|-----------------------------------------------------------------------------------|-------|--------------------|---------|
|Gideon_AI — Minisforum AI X1 Pro-370 (64GB DDR5-5600 / 1TB NVMe, Ryzen AI 9 HX 370)|$1,509 |store.minisforum.com|✅ Ordered|
|4× Seagate Exos X20 ST20000NM002C 20TB Manufacturer Recertified                    |$2,120 |ServerPartDeals     |✅ Ordered|
|coliNAS (UGREEN NASync DXP8800 Plus) 8-bay (i5-1235U, 8GB DDR5, dual 10GbE)        |~$1,210|Amazon              |✅ Ordered|
|goCoax MA2500D MoCA 2.5 2-pack (2.5GbE Ethernet)                                   |~$145  |Amazon              |✅ Ordered|
|PPC/RiteAV MoCA PoE Filter (SNLP-1GCW)                                             |$6.89  |Amazon              |✅ Ordered|
|RG-6 coax cable 3-pack                                                             |~$12   |Amazon              |✅ Ordered|
|Netgear MS305 5-port 2.5GbE unmanaged switch                                       |~$100  |Amazon              |✅ Ordered|

### Already owned

- **Gideon_Beast (NUC11 Beast Canyon)** — i9-11900KB (8C/16T), 64GB RAM, RTX 3080 10GB, Samsung 980 Pro 500GB (boot) + Kingston NV2 1TB (data/games)
- **ASUS ROG GT6 mesh** — main router (fiber room) + GTC6 mesh node (your room)
- **AT&T fiber gateway** — model TBD (likely BGW210, BGW320, or similar)
- **APC Back-UPS Pro BR1500MS2** — 1500VA / 900W pure sine wave, USB shutdown signaling
- **Bambu Lab printer** — LAN-only / developer mode
- **12TB WD Elements** (sealed, future cold spare candidate)
- **4× WD external drives** with existing 40TB+ media library
- **Powered USB hubs** (for migration)
- **Cat5e patch cables** (sufficient for 2.5GbE at all planned run lengths)
- **Plex Pass lifetime** (grandfathered)
- **Proton VPN Plus** subscription (active)
- **thecol.in domain** (Cloudflare DNS)

### Deferred (decide later, no immediate action)

|Item                                      |Approximate cost|Trigger                                                                          |
|------------------------------------------|----------------|---------------------------------------------------------------------------------|
|2× TP-Link Kasa smart plugs               |$30-40          |Before next international travel; for out-of-band Gideon_AI/coliNAS power cycling|
|Kapton tape                               |$6              |Only if shucking 12TB WD Elements as cold spare                                  |
|5th Exos X20 cold spare                   |$530            |Decide post-build based on comfort with parity-only protection                   |
|coliNAS RAM upgrade 8GB → 64GB DDR5 SODIMM|$400-500+       |Wait for DDR5 SODIMM prices to ease (AI-driven RAM crisis)                       |
|WD external disposition                   |$0              |Post-migration: shuck and add to array vs keep as cold backup                    |
|DaVinci Resolve Studio license            |$295 one-time   |Only if regular video work — free version covers ~95% of needs                   |
|DrunkenSlug indexer invite                |$15 donation    |Passive wait; not blocking                                                       |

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
│   │                                                └── 2× spare         │
│   │                                                                     │
│   └── Wi-Fi 6 to phones, TVs, IoT in fiber-room area                    │
│                                                                         │
│  Bambu Lab printer — LAN-only / developer mode                          │
└─────────────────────────────────────────────────────────────────────────┘
```

### Logical / data network

- **Public IP:** terminates at GT6 (after AT&T IP Passthrough enabled)
- **Internal LAN:** GT6 hands out DHCP. AdGuard Home (on Gideon_AI) is primary DNS, 1.1.1.1 (Cloudflare) is secondary fallback
- **VPN:** Proton VPN Plus terminates at GT6 via VPN Fusion (WireGuard). Only qBittorrent/SABnzbd static IPs route through Proton. Everything else direct WAN. No gluetun container (router-level removes fragility)
- **Tailscale mesh:** Gideon_AI, Gideon_Beast, coliNAS, your phone, your laptop. Subnet router on Gideon_AI exposes the whole LAN
- **Cloudflare Tunnel:** outbound from Gideon_AI to Cloudflare edge. No inbound ports opened on GT6 except port 32400 (Plex)

### Bandwidth realities

|Path                            |Speed               |Notes                                                               |
|--------------------------------|--------------------|--------------------------------------------------------------------|
|In-room: coliNAS ↔ Gideon_AI    |2.5 Gbps full-duplex|The big win from adding the switch                                  |
|In-room: anything ↔ Gideon_Beast|1 Gbps              |Gideon_Beast has 1GbE only (PCIe expansion possible later)          |
|In-room → outside room          |1 Gbps              |GTC6 backhaul port is 1GbE                                          |
|MoCA backhaul GT6 ↔ GTC6        |~1 Gbps practical   |MoCA adapters are 2.5G capable but bottlenecked by router 1GbE ports|
|Internet                        |AT&T fiber speed    |Whatever your plan provides                                         |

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

**Hardware:** AMD Ryzen AI 9 HX 370 (12C/24T, Zen 5, 80 TOPS combined NPU+CPU+GPU), 64GB DDR5-5600 SODIMM (user-upgradable to 128GB), 1TB NVMe (3 M.2 slots, expandable to 12TB), Radeon 890M iGPU, dual 2.5GbE, USB4×2, OCuLink, Wi-Fi 7, BT 5.4

**Role:** Always-on homelab backbone. Hosts user-facing services, *arr automation, AI inference (small models + repair agent), network DNS, repair orchestration.

### Operating system + base

- **Debian 13 (Trixie, kernel 6.12)** — server install, no physical GUI. **Corrected from Debian 12 (Bookworm) on 2026-07-19: the HX 370 / Radeon 890M / MediaTek WiFi 7 in Gideon_AI need kernel 6.12; Bookworm's 6.1 predates them (no WiFi, no GPU accel). Trixie changes nothing downstream — same LUKS, same governance, same stack.** A lean XFCE desktop + TigerVNC (localhost-bound, reached over Tailscale/SSH tunnel) provides the §6 build surface; no desktop runs on the physical console. Install procedure: `PHASE1-INSTALL-RUNBOOK.md` + `gideon-phase0-setup.sh`.
- systemd for service management
- UFW firewall — deny incoming except SSH and Tailscale
- fail2ban on SSH
- unattended-upgrades for security patches
- SSH key-only auth, password auth disabled
- BIOS: auto power-on after AC restore, WoL enabled
- **LUKS full-disk encryption** on the 1TB NVMe — required for the data-governance posture in §7

### Container runtime + management

- Docker CE + Docker Compose v2
- **Diun** — notifies when container updates available (notice-only). Replaces Watchtower (locked decision; Watchtower auto-update considered too risky)
- **Autoheal** — watches Docker health checks, restarts containers marked unhealthy
- **Portainer CE** — web UI for container management
- All containers use `restart: unless-stopped`
- **docker-socket-proxy** (`tecnativa/docker-socket-proxy`) — exposes Docker socket to MCP/repair agents with explicit allowlist (CONTAINERS=1, POST=1, IMAGES=1, NETWORKS=0, VOLUMES=0, EXEC=0)

### Networking layer

- **AdGuard Home** (Docker) — network-wide DNS sinkhole + local DNS resolver
  - Primary DNS for entire LAN (set via GT6 DHCP)
  - Secondary DNS at router level: 1.1.1.1 for failover
  - Upstream: Cloudflare DoH for encrypted resolution
  - Local DNS records for `*.local.thecol.in` and `*.home`
  - Per-client rules (your devices vs roommate vs IoT vs guests)
  - Conservative starting blocklists: AdGuard DNS filter, AdAway, EasyPrivacy
  - Supersedes Pi-hole (locked May 2, 2026)
- **Tailscale** with subnet router enabled
- **Tailscale Magic DNS** for service discovery
- **cloudflared** — Cloudflare Tunnel daemon, outbound only
- **ddclient** — updates `home.thecol.in` via Cloudflare API to current public WAN IP

### Reverse proxy + SSL

- **Caddy** — internal reverse proxy for `*.local.thecol.in` (Caddy vs Traefik decision still soft; Caddy is the lean pick)
- Auto-cert via Cloudflare DNS-01 challenge

### Power management

- **apcupsd** — monitors APC BR1500MS2 via USB
- Triggers clean shutdown of Gideon_AI + coliNAS (via SSH) at low battery
- wakeonlan utilities to WoL Gideon_Beast

### Media stack

- **Plex Media Server** — native install (NOT Docker)
  - Hardware transcoding via VAAPI on Radeon 890M
  - Plex Pass lifetime active
  - Remote access via direct connection: port 32400 forwarded on GT6 → custom URL `home.thecol.in:32400`
  - NEVER proxied through Cloudflare (free-tier ToS §2.8 forbids proxied video)
  - **Three Plex libraries (locked May 2026):**
    - `Movies` — 1080p / standard quality. Shared with friends/family
    - `Movies 4K` — 4K HDR/Atmos. **Restricted to Colin's account only** via Plex sharing UI. Friends literally cannot see, browse, or request these titles. Solves the "remote 4K transcode melts the iGPU on hotel Wi-Fi" risk at the source: a request that never reaches the server can't melt the server
    - `TV` — unified at 1080p (no 4K TV library; TV stays single-tier per Colin's preference, May 2026)
  - **Remote streaming quality cap on Colin's own account:** "Original" on home network, "8 Mbps 1080p" on remote. Belt-and-suspenders for the case where Colin accidentally browses to 4K from the laptop on cellular. The architecture is the real fix; this is the safety net
- **Jellyfin** (Docker) — secondary media server, primary AI agent target. Mirrors the same three-library structure (Movies / Movies 4K / TV) but fed via Watchstate sync from Plex; Jellyfin sharing rules also restrict 4K to Colin's account
- **Tautulli** (Docker) — Plex stats + notifications
- **Streamystats** (Docker) — Jellyfin equivalent of Tautulli
- **Watchstate** (Docker) — Plex ↔ Jellyfin sync (webhook-based; use `WS_CLIENTS_JELLYFIN_FIX_PLAYED` flag)

### *arr stack (all Docker)

- **Sonarr** — TV automation. Single instance (TV stays unified at 1080p per Colin's May 2026 preference)
- **Radarr** — movie automation, **1080p library**. Quality profile capped at 1080p WEB-DL/BluRay. Root folder `/mnt/storage/media/Movies/`
- **Radarr-4K** (second instance, separate container, separate config) — **4K library**. Quality profile preferring 2160p REMUX/WEB-DL with HDR10/Dolby Vision/Atmos preferred. Root folder `/mnt/storage/media/Movies-4K/`. Same Prowlarr, same SAB/qBit clients. Tagged separately for Notifiarr TRaSH-sync (4K profile). The two-instance pattern is the TRaSH Guides standard — eliminates an entire class of "wrong quality routed to wrong folder" errors and lets release-profile preferences differ cleanly (1080p prefers smaller WEB-DL, 4K prefers REMUX)
- **Lidarr** — music automation
- **Prowlarr** — indexer manager. Both Radarr instances share Prowlarr
- **Bazarr** — subtitle automation. **Two instances, one per Radarr**, since Bazarr binds 1:1 to a *arr instance
- **Notifiarr Patron tier** ($3 one-time) — TRaSH-Guides GUI sync REPLACES Recyclarr profile-sync (locked: running both causes conflict). Also serves as notification hub. Recyclarr is OFF
- **Overseerr** — request UI. **4K toggle enabled** for Colin's account only — when Colin requests, the "4K" switch on the request modal routes the request to Radarr-4K. Friends/family see the request flow without the 4K toggle (Overseerr permissions: "Auto-Approve 4K" + "Request 4K" disabled by default for non-admin users). Both Radarr instances are wired to Overseerr as separate servers
- **Jellyseerr** — Jellyfin request equivalent, mirrors the Overseerr 4K-toggle config
- **Unpackerr** — extracts archives *arr can't (RAR/7z/ZIP/ISO/FLAC+CUE)
- **Decluttarr** — stalled queue cleanup. Run `TEST_RUN=true` for first 1-2 weeks, then enable
- **FlareSolverr** — Cloudflare bypass for indexers
- **cbr2cbz** — auto-convert RAR comics to CBZ for iOS readers
- **Kometa** — Plex collections + overlays (Phase 3.5; small starter config first)
- **Posterizarr** — artwork management (after Kometa stable)
- **Wizarr** — invite system for non-technical users. **Wizarr-issued invites grant access to `Movies` + `TV` only — never `Movies 4K`** (locked: Wizarr template config explicitly excludes the 4K library)
- **Maintainerr** — Plex library cleanup. 2-week dry-run minimum before enabling actions
- **Janitorr** — Jellyfin library cleanup. 2-week dry-run minimum
- **Pulsarr** — Plex watchlist → Sonarr/Radarr sync (Phase 5.5, optional). Routes to 1080p Radarr by default; 4K candidates flow through the curation pipeline below, not Pulsarr
- **Subgen + Bazarr-Whisper** — for content with no subs (Phase 5.5)

### 4K library curation (locked May 2026 — Movies only, TV is unified 1080p)

Three layered ways to populate `Movies 4K`. They coexist; use whichever fits the moment:

1. **Overseerr 4K toggle (primary, daily-driver UX)** — Colin browses Overseerr, hits "Request" on a movie, flips the 4K toggle. Routes to Radarr-4K. ~3 seconds of attention per movie. This is the most common path.
1. **AI-driven curation via n8n + Qwen3-14B (Phase 7d, after AI brain + Tautulli history are live)** — nightly workflow:
- Query Tautulli for movies Colin watched in the past 90 days at 1080p
- For each, call local Qwen3-14B with criteria: genre, director, visual reputation (action/sci-fi/cinematography-driven films lean YES; dialogue-heavy dramas lean NO), Colin's rewatch history from mem0, IMDB/TMDB technical specs (HDR mastered? Atmos mix?)
- Output: ranked list of 5 candidates per week to upgrade to 4K
- **Default mode: suggest, don't auto-fetch.** ntfy `colin-decision-needed` notification with the 5 candidates and tap-to-approve per item
- **Graduation mode (after 4 weeks of accurate suggestions):** auto-fetch up to 3/week without prompting; cap weekly storage at 200GB to prevent runaway
1. **Manual queue via Obsidian** — `4k-wishlist.md` file in the vault. Colin adds a movie title on a line ("just saw the trailer for X"). n8n watches the file, parses new entries, looks up TMDB ID, requests via Radarr-4K API. Lowest-friction for "I want this when it releases" without opening Overseerr

All three populate the same `Movies-4K` folder, get added to the same `Movies 4K` Plex library, and are Wizarr-invisible to friends.

**Storage budget for the 4K library:** ~10TB at 200 curated titles (4K WEB-DL ~30GB, REMUX ~70GB, mixed). The 60TB usable on the 3+1 array (going to 100TB at 5+2) absorbs this without strain — the 4K library stops being scary when it's curated, not blanket. Reviewed quarterly: if 4K library exceeds 15TB before the storage trajectory hits 5+2, slow the auto-fetch graduation.

### Download clients (Docker)

**Network routing summary (per §7.7):** SABnzbd and qBittorrent are the ONLY components routed through Proton VPN. The *arr instances (Sonarr/Radarr/Radarr-4K/Lidarr), Prowlarr, Bazarr, and all metadata services run direct WAN — VPN-routing indexer connections offers no anonymity gain (paid identified accounts) and risks indexer-account suspension. See §7.7 for full routing table and rationale.

- **SABnzbd** — primary Usenet downloader
  - Newshosting (provider, primary)
  - NZBgeek (indexer, $20 lifetime)
  - DrunkenSlug (indexer, if invite materializes)
- **qBittorrent** — fallback torrent client
  - Routes through Proton VPN via GT6 VPN Fusion (static IP routing). No gluetun.
  - **VPN egress verifier (locked May 2026):** n8n workflow runs every 30 min. From inside the qBit container network namespace, hits `https://api.ipify.org`. If the returned IP is not in the known Proton egress IP allowlist, the workflow:
  1. Stops the qBit container immediately (`docker stop qbittorrent`)
  1. Fires a Tier 1 ntfy alert with the leaked IP
  1. Refuses to restart qBit until manual confirmation (Colin clears `/opt/homelab/.qbit-vpn-failed` flag)
  - Belt-and-suspenders: GT6 VPN Fusion drops the route on tunnel down (router-level kill switch); qBit's "Use specified network interface" pinned to the Proton tun (qBit-level kill switch); n8n verifier (active probe). Three layers because BitTorrent peer exposure is the largest peer-network surface in the stack and we accept zero tolerance for IP leak

### Music — acquisition (Docker)

- **Lidarr** — mainstream music automation. Pulls from Newshosting/NZBgeek/DrunkenSlug via Prowlarr; falls back to qBittorrent (Proton-routed) for releases not on Usenet. Quality profile: AAC/V0/MP3 320 acceptable per Colin's casual stance; FLAC preferred when readily available, not blocking
- **Lidarr Last.fm Import List (built-in)** — Lidarr's native integration pulls Colin's Last.fm "loved tracks" + top artists periodically; albums covered by these signals get monitored automatically. Foundation for the behavioral track of Phase 7e
- **ytmusicapi** (Docker, custom container running the Python library) — reads Colin's YT Music account via a stored browser cookie. Read-only by design (cookie scope = read; never granted write). Polled by n8n nightly to extract specified playlists (Liked Songs + any flagged "keep forever" lists). Foundation for the explicit track of Phase 7e. Cookie stored in Vaultwarden, refreshed every 6-12 months when YT Music asks for re-auth
- **No slskd / Soulseek client (locked May 2026):** Soulseek's protocol requires a persistent username visible to every peer in the network — VPN does not solve this. Per Colin's locked-in privacy posture (no persistent identity to peer networks), the rare-release acquisition path is via Usenet indexers + qBittorrent only. Some Soulseek-only material is unavoidable to lose access to; that's the accepted trade for the anonymity floor

### Music — library + playback

- **Plex Music library** at `/mnt/storage/media/Music/` — primary self-hosted library, Plex-indexed
- **Plexamp** — Plex Pass lifetime unlocks; primary self-hosted music player (mobile + web). Excellent radio/sonic-similarity stations from your library, gapless playback, offline sync, Last.fm scrobbling integrated
- **YT Music** stays as primary streaming service (locked May 2026: Colin accepts the Google behavioral-data correlation as a known trade against the convenience and the existing Pixel/Workspace ecosystem)
- **Last.fm** as the unified taste-signal feed:
  - **Clean username** unconnected to Colin's real identity — registered with a project-specific email alias, no real name, no profile picture, no social-graph connections. This bounds the data Last.fm has to "anonymous user with these listening patterns"
  - Plexamp scrobbles natively via Plex's built-in Last.fm support
  - YT Music scrobbles via the `web-scrobbler` browser extension (free, open-source)
  - Mobile YT Music scrobbles via `Pano Scrobbler` Android app (free, open-source)
  - Last.fm becomes the single source of truth for "what Colin actually listens to" across both surfaces, queryable by the AI brain via mcp-listening-history (S3 sensitive class — same governance as Plex watch history)

### Music — metadata + organization

- **beets** (Docker) — automated music metadata correction against MusicBrainz. Two modes:
1. **One-shot migration mode** during Phase 2 — runs against existing music library being migrated from WD externals, produces clean Artist/Album/Track structure with high-confidence MusicBrainz IDs, embedded album art, normalized tags. Manual review for ambiguous matches
1. **Watch-folder mode** post-migration — watches `/mnt/storage/media/Music/_incoming/` (Lidarr's import target). Validates and re-tags new additions before they hit Plex's indexer. Lidarr → beets → Plex pipeline keeps the library consistent
- **MusicBrainz Picard** (CLI on Gideon_AI for one-off cases) — manual metadata fixes when beets needs human disambiguation
- **Library structure** (locked, matches Plex/Lidarr expectations):
  
  ```
  /mnt/storage/media/Music/
  ├── Artist Name/
  │   ├── Album Name (Year)/
  │   │   ├── 01 - Track Name.flac
  │   │   ├── 02 - Track Name.flac
  │   │   └── cover.jpg
  ```

### Music — AI curation (Phase 7e, two tracks running in parallel)

The music curation workflow runs two parallel acquisition signals into Lidarr. They cover different things and complement each other.

**Track 1 — Behavioral (implicit signal: what Colin actually listens to)**

- Drives off Last.fm scrobbles + quarterly YT Music Google Takeout backfill
- Two paths:
1. **Lidarr's built-in Last.fm Import List** (no custom code) — pulls "loved tracks" + top-N artists on Lidarr's native schedule. Albums covered by those tracks get monitored automatically. Set-and-forget
1. **n8n behavioral surfacing** — for repeat-listen tracks (>5 plays in 30 days) where the album isn't already monitored in Lidarr, fire ntfy `colin-decision-needed`: "tap to add this album to Lidarr archive." Catches stuff that hits the listening threshold faster than Lidarr's import-list cycle
- Captures the *implicit* signal: stuff that earns its place by repeated listening

**Track 2 — Explicit (you-curated playlist sync)**

- ytmusicapi container polled nightly by n8n
- Reads a configurable allowlist of YT Music playlists from `/opt/homelab/config/ytmusic-playlists.yml` — initial set: "Liked Songs" + any playlists Colin tags with the "🎵backup" prefix in YT Music. Adding a playlist to the backup set is a config-file edit, not code change
- For each track in each watched playlist:
1. Query MusicBrainz API to resolve track → canonical artist + album
1. Group by album, deduplicate against current playlist run + Lidarr's monitored set
1. **High-confidence match (>90%):** push album to Lidarr API as monitored, log to Postgres `music_curation_log` table
1. **Ambiguous match (multiple album candidates — singles vs. album, deluxe edition, regional release):** queue ntfy `colin-decision-needed` with tap-to-pick-album options
1. **No MB match (YT Music topic-channel uploads, fan-uploaded versions, official-not-on-MB releases):** branch to Tube Archivist queue instead — these tracks are archived as the source video at `/mnt/storage/media/YouTube/music/` rather than as canonical Lidarr tracks. Preserves the version Colin actually loves even when Lidarr can't acquire it
- Captures the *explicit* signal: stuff Colin has consciously curated regardless of current play frequency

**Shared properties of both tracks:**

- Same suggest-mode → graduate-to-auto pattern as Phase 7d 4K curation (suggest-only first, auto-add after 4 weeks of accurate suggestions, weekly cap to prevent runaway downloads)
- Both tracks write to `music_curation_log` Postgres table for audit + dedup; Lidarr API calls are idempotent
- Cap on auto-add: 50 albums/week combined across both tracks during graduation phase; tunable after observation
- Disambiguation queue cleared via ntfy taps or via the decision-queue Homepage widget (per orchestration playbook)
- Lidarr's acquisition rate is the bottleneck, not the curation pipeline — feeding 200 albums into the monitored set typically yields 60-80% acquisition over a few weeks, with the rest staying "monitored, not yet acquired" until something matching turns up. Music indexer coverage on Usenet is genuinely thinner than TV/movies. Acceptable.

### Comics + ebooks (Docker)

- **Mylar3** — comic book automation
- **Kavita** — comics + ebook reader/library
- **Calibre + calibre-web** — ebook management

### Auto-transcoding

- **Tdarr Server** (Docker) — coordinator on Gideon_AI
- **Tdarr Node** runs on Gideon_Beast (NVENC) and Gideon_AI (iGPU)
- Strategy: HEVC for storage savings on the 1080p library (RTX 3080 has no AV1 hardware encode; 50TB → ~25TB target via HEVC, not AV1)
- **Hard exclusion: `/mnt/storage/media/Movies-4K/**` — Tdarr never touches the 4K library.** The whole point of `Movies 4K` is untouched native quality at home; transcoding it would defeat the purpose. Library config in Tdarr explicitly excludes this path
- TV library (`/mnt/storage/media/TV/`) and 1080p Movies (`/mnt/storage/media/Movies/`) get HEVC re-encoding per existing strategy

### YouTube archival

- **Tube Archivist** — current locked choice
- **Pinchflat** — alternative if TA proves too heavy
- Strict per-channel retention to avoid runaway disk

### AI brain — local inference (Docker)

- **Ollama** — LLM runtime
  - Local always-on small models on Gideon_AI CPU/iGPU: bge-m3 embeddings, Qwen3-14B Q4 (~9GB) for Fixer agent and routine inference
  - Larger models served by Gideon_Beast's RTX 3080 via networked Ollama instance when Gideon_Beast awake
- **Open WebUI** — chat frontend with RAG, document upload
- **AnythingLLM** — NotebookLM-style RAG
- **mem0** — persistent memory layer (subject to retention policy in §7)
- **LiteLLM** — routing layer between local Ollama and Anthropic API (Sonnet 4.6 / Haiku 4.5), with **domain-aware routing rules** per §7.2
- bge-m3 embeddings always local

### Web search subsystem (SearXNG)

*Added May 2026. Phase 2 scope — part of the AI brain, not a separate phase. Rationale: a local LLM (Qwen3-14B) has a fixed training cutoff and is structurally blind to anything current. Without web search the local brain cannot answer "what's the current X," "did Y release," weather, scores, prices — not "answers poorly," cannot. Web search closes that capability hole. A secondary benefit is token-spend reduction: simple-lookup queries answered locally instead of escalating to Claude.*

**Honest capability ceiling:** web search on a 14B model handles simple lookups well (store hours, prices, release dates, weather, scores). For queries needing real synthesis across many sources, Qwen3-14B + raw search results underperforms purpose-built AI search (Perplexity et al.) and cloud models noticeably — the local model is doing the read/filter/synthesize work that a dedicated service already did on its backend. Web search offloads the easy-lookup bucket; it does not replace cloud routing for hard reasoning.

**Components:**

- **SearXNG** (Docker on Gideon_AI) — self-hosted metasearch engine. Aggregates Google/Bing/DuckDuckGo/Brave/etc. No API keys, no per-query cost, no tracking. Primary search backend. One container, low resource.
- **Open WebUI native web search** — Open WebUI (already in Phase 2 AI brain) has built-in web search supporting SearXNG as a backend. Chat-surface web search is a config toggle on an already-deployed component, not new infrastructure.
- **mcp-searxng** — search MCP tool pointed at the same SearXNG instance. Lets agentic flows and Claude Code call search as a tool, not just the chat UI.

One SearXNG backend, two consumers: Open WebUI chat + mcp-searxng tool.

**The SearXNG reliability gotcha:** SearXNG works by scraping search engines, which rate-limit and block scrapers. Self-hosted instances get throttled by Google regularly — a query can return thin or empty results. Mitigations:
- Enable many engines so one being blocked doesn't kill the result set
- Optional paid fallback: Brave Search API. NOTE — Brave killed its free tier in Feb 2026; it is now $5/month in credits (~1000 queries) with a card as an active billing instrument. Not a free fallback anymore. Wire it only if SearXNG reliability proves insufficient in practice and $5/mo is judged worth it. Search queries carry no personal data, so the privacy cost of the Brave fallback is low.

**LiteLLM routing interaction:** the token-saving mechanism is explicit routing — "current-info query + low complexity → local Qwen + SearXNG" instead of escalating to Claude. This routing rule belongs in the Phase 2 LiteLLM config. Without the routing rule, web search exists but queries may still escalate; with it, the easy-lookup bucket stays local.

**Governance:** SearXNG queries are not classified personal data — search terms are transient and carry no S3 content. Standard service governance (behind CF Access / Tailnet, monitored at network layer per §7.12). No per-call grant needed.

**Build cost:** ~2-3h within Phase 2 (SearXNG container + Open WebUI config + mcp-searxng + LiteLLM routing rule).

### Vision-language model (VLM) — Phase 2 STRETCH goal

*Wanted, but explicitly a stretch goal — not core Phase 2. Locked May 2026. Build only if Phase 2 core lands with time/appetite to spare; otherwise slips to Phase 3. The AI brain's Qwen3-14B is text-only — it cannot see images. This adds visual understanding (VQA): "what is this," "describe this photo," "is this safe-looking," classify/read images. Distinct from two things already covered or separate: OCR (Paperless-ngx + OCRmyPDF — text extraction from documents, already in §3) and Immich CLIP photo-library search (image-similarity search within the photo library, comes with Immich if promoted to primary).*

- **Model:** Qwen-VL 7B class (Qwen3-VL or Qwen2.5-VL) — keeps it in the Qwen family already standardized on. Llama 3.2 Vision 11B is the fallback pick.
- **Where it runs — the real constraint:** Gideon_AI (Ryzen AI APU) runs a 7B VLM but slowly — vision models are heavier than text — acceptable for always-on basic use. Gideon_Beast (RTX 3080) runs a 7B-11B VLM fast, but on-demand only (wake + §5.7 preemption applies). Routing: always-on basic image queries → APU; heavy/fast image work → Gideon_Beast when awake.
- **Integration:** slots into the LiteLLM routing layer — an image-bearing query routes to the VLM endpoint instead of text Qwen3-14B.
- **Capability ceiling (honest):** a local 7B VLM is decent at describe/classify/read-sign/basic-VQA. It will NOT match cloud vision (Claude) on complex or subtle visual reasoning. Good enough for "confirm this is a dog photo" in the 3D workflow; underwhelming for nuanced visual judgment. *(Also the required backend for the nutrition pipeline's Path D dish-photo logging — see §6.6 / nutrition playbook.)*
- **Why it's justified despite being a stretch:** without a local VLM, any image-understanding task routes to cloud — and photos of home, documents, family are arguably S2/S3. A local VLM keeps image understanding in-house, same principle as the rest of the build. Not scope creep — a capability gap in the local brain.
- **Build cost:** ~2-3h (model pull + Ollama config + LiteLLM routing rule). Stretch — build only if Phase 2 core finishes with margin.

### Productivity (Docker)

*See "Productivity (consolidated)" below — Linkding, Readeck, ArchiveBox subsumed by Karakeep; Radicale + Syncthing added; Vaultwarden now also acts as passkey provider per §7.5. (Monica CRM and ActivityWatch were cut May 2026 — see §15.)*

### PDF tooling (Docker + native)

|Tool                              |Where                                                        |Role                                                                                                                                                                                           |
|----------------------------------|-------------------------------------------------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
|**Stirling-PDF**                  |Docker on Gideon_AI, accessed via web UI at `pdf.thecol.in`  |Self-hosted PDF Swiss army knife — merge, split, OCR, compress, convert, redact, sign, organize, encrypt/decrypt. Replaces ilovepdf/smallpdf privacy concerns. Heavy lifting / batch operations|
|**Paperless-ngx**                 |Docker on Gideon_AI, accessed via `paperless.thecol.in`      |OCR + searchable document archive. Watch folder ingest. Tags + correspondents + document types. The "where does this PDF go" answer for sensitive docs                                         |
|**Okular**                        |Native Flatpak on both XFCE + GNOME                          |Full-featured PDF reader/annotator (KDE app, runs fine in GNOME/XFCE). Annotations, form filling, signing                                                                                      |
|**Evince / GNOME Document Viewer**|Native Flatpak on GNOME (Gideon_Beast default)               |Lightweight PDF viewing                                                                                                                                                                        |
|**Xournal++**                     |Native Flatpak on both                                       |Hand-annotate PDFs (especially with stylus); great for marking up documents                                                                                                                    |
|**OCRmyPDF**                      |CLI on Gideon_AI (Paperless-ngx already uses this internally)|Standalone OCR for one-off PDFs without going through Paperless                                                                                                                                |
|**pdftk / poppler-utils**         |CLI on both                                                  |Standard Linux PDF manipulation toolkit (split/merge/extract pages from terminal)                                                                                                              |

**Workflow split:**

- Sensitive docs (tax, medical, IDs, contracts): drop into Paperless-ngx watch folder → OCR → tagged → searchable → backed up to B2
- One-off manipulation (merge these 3 PDFs, redact this one): Stirling-PDF web UI
- Read/annotate: Okular or Xournal++ depending on whether you want to mark it up
- CLI batch jobs: OCRmyPDF and pdftk for scripted workflows

### Office suite tooling

|Tool                          |Where                                          |Role                                                                                                                                                              |
|------------------------------|-----------------------------------------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|
|**LibreOffice**               |Native Flatpak on both Gideon_AI + Gideon_Beast|Primary office suite (Writer/Calc/Impress/Draw). Opens .docx/.xlsx/.pptx faithfully                                                                               |
|**OnlyOffice Document Server**|Docker on Gideon_AI (deferred)                 |Browser-based collaborative office editing, integrates with Seafile/Nextcloud. Add only if you want to edit Office docs from a browser without LibreOffice locally|
|**OnlyOffice Desktop Editors**|Optional Flatpak                               |Better .docx fidelity than LibreOffice for Microsoft-format documents. Worth installing alongside LibreOffice if you exchange docs with Microsoft Office users    |

### Smart home (Docker)

- **Home Assistant** (Docker variant)
- HACS for community add-ons
- ha-bambulab — Bambu printer integration via LAN/developer mode
- Native HA MCP server (built-in 2025.2+) for runtime control
- homeassistant-ai/ha-mcp community MCP for build-time config-as-code (run BOTH; they complement)
- apcupsd integration for UPS state visibility
- Mosquitto MQTT — broker for HA + IoT

### Voice

- Google Home → HA Assist → AI brain via webhook (uses existing hardware)
- Self-hosted Whisper/Piper deferred indefinitely (note: Whisper is used elsewhere on Gideon_Beast for voice-note transcription per messaging playbook)

### 3D printing support

- **Spoolman** — filament inventory
- **OctoEverywhere** — remote print monitoring (cloud-assisted; Bambu LAN mode keeps printer local-only)

### Workflow automation

- **n8n** (Docker) — deterministic glue. Used for cross-stack workflows + self-healing orchestrator
- systemd watchdog outside n8n that restarts n8n if it dies (n8n can't fix itself by design)
- All n8n workflows exported as JSON to git in Forgejo repo (replaces standalone Obsidian Git)

### Code hosting + CI

- **Forgejo** (Docker) at `git.thecol.in` — soft fork of Gitea, GPL, single Go binary, ~400MB RAM idle. Mirrors `~/homelab/`, n8n workflow exports, Obsidian vault, MCP wrapper source code, SBOMs from nightly Syft scans
- **Forgejo Actions runner** (Docker, single node) — runs SBOM-on-push for every Compose change, lint of n8n workflow exports, signed-commit validation
- **SOPS + age** for service secrets in Forgejo — `.env` files committed encrypted at rest. age private keys split via Shamir 2-of-3 (same scheme as restic key, see §7.5)
- Replaces standalone Obsidian Git repo

### Security

- **Crowdsec** (Docker) — reputation-based blocking in front of Cloudflare-exposed services
- **Cloudflare Workers Bouncer** — Crowdsec drops bad IPs at Cloudflare edge before Access OAuth fires
- **Falco 0.43+** (Docker, eBPF mode, no kernel headers needed) on Gideon_AI and Gideon_Beast — runtime syscall detection. Default rules + custom rules for: shell-spawn-in-container, sensitive-file-read, container-creating-privileged-container, suspicious .pth file writes (TeamPCP-style persistence), MCP wrapper scope violations
- **falcosidekick** — Falco event router → ntfy three-tier
- **Syft** (CLI, single binary) — nightly SBOM generation on every Docker compose stack, output as CycloneDX, pushed to Forgejo
- **Grype** (CLI, single binary) — vulnerability scanner against Syft SBOMs, alerts on new CVEs matching installed packages
- **OSV-Scanner** (Google, signed releases) — dependency vulnerability scanner for `requirements.lock` files, especially LiteLLM and mautrix bridges. Replaces Trivy as primary scanner pending Trivy ecosystem trust recovery (TeamPCP compromise of `aquasecurity/trivy` GitHub Actions, March 2026)
- **Cosign** — verify signed container images on pull. Pre-pull hook in Compose for any image with Sigstore attestation (Plex, Jellyfin, Immich, Vaultwarden, Caddy, mautrix bridges all sign as of 2026)
- **Lynis** — monthly system hardening audit via systemd timer, output diffed in Obsidian
- **AdGuard Home egress filtering rule:** block port 53 outbound for any container that isn't AdGuard itself (prevents DNS-tunneling exfiltration from compromised containers)

### Monitoring + observability (Docker)

- **Homepage** (gethomepage.dev) — primary dashboard at `home.thecol.in`. YAML-config. The single observability surface
- **Uptime Kuma** — service availability monitoring with public status page at `status.thecol.in`
- **Beszel** — system metrics server (CPU/RAM/disk for all 3 machines via remote agents)
- **Scrutiny** — drive S.M.A.R.T. monitoring (coliNAS drives, Gideon_Beast NVMes via remote agents)
- **Loki + Promtail/Alloy** — centralized log aggregation from all 3 machines
- **Dozzle** — Docker log viewer
- **ntfy.sh** (self-hosted, Docker) — push notifications with three-tier routing:
  - **Tier 1** (critical, wake-me-up): drive SMART pre-fail, RAID degraded, FS >95%, Gideon_AI offline, Plex/Jellyfin completely down, Falco CRITICAL events → ntfy with sound + Discord #alerts
  - **Tier 2** (important, see in hours): container restart loop, disk >85%, backup failed, cert <14d, VPN disconnected on download containers, Falco WARNING events → ntfy silent + persistent Uptime Kuma indicator
  - **Tier 3** (FYI, weekly digest): container update available, SMART attribute changed, routine backup ok, slow trends, retention purges, MCP scope grants → weekly summary email only
- **Langfuse** (Docker) at `langfuse.thecol.in` — LLM tracing, observability, eval. Self-hosted Postgres backend. Instruments Reviewer (Haiku) + Fixer (Qwen3-14B) + LiteLLM proxy. Closes the "I have no idea why the Reviewer approved this Tier B action" gap. ClickHouse-acquired January 2026, mature

### Productivity (consolidated — supersedes Linkding/Readeck/ArchiveBox/Mealie-secondary)

- **Vaultwarden** — Bitwarden-compatible password manager. Deploy early. NEVER exposed via MCP (locked, non-negotiable). **Acts as passkey provider for FIDO2/WebAuthn-supporting sites — see §7.5**
- **Obsidian LiveSync + CouchDB** — vault sync; also stores AI memory + repair agent learning notes
- **Mealie** — recipes (locked; Tandoor not added). *Also the highest-accuracy input path for the §6.6 nutrition pipeline — cook-time logging pulls pre-computed per-serving nutrition.*
- **Karakeep** (Docker) at `karakeep.thecol.in` — replaces Linkding + Readeck + ArchiveBox in one tool with AI tagging via local Qwen3-14B embeddings. AGPL, Next.js + Postgres + Meilisearch, full-text search across links/notes/images. Exports to JSON for portability. Subsumed services removed from stack
- **Miniflux** — RSS reader (kept; lightweight, Karakeep doesn't fully replace RSS UX)
- **Paperless-ngx** — document OCR + searchable archive (tax/medical/IDs/legal/journal). Primary PDF intake pipeline
- **Seafile** — private cloud (supplements Google Drive, doesn't replace)
- **Syncthing** (Docker) — file sync alongside Seafile for selected directories that benefit from peer-to-peer sync without a central server (e.g., Obsidian backup mirror to phone, photo intake from Pixel before Immich processing)
- **Immich** — photo library (locked; Ente/PhotoStructure not added)
- **AI organizer** — watches `Seafile Inbox/`, uses Claude Haiku to route files
- **Radicale** (Docker) at `caldav.thecol.in` — minimalist CalDAV/CardDAV server, ~50MB Python. Initially syncs alongside Google Calendar (via two-way DAVx5 sync on Pixel); becomes primary if/when leaving Google. Foundation for the planned `mcp-calendar` (S2) wrapper and the Phase 6 contacts table (the homelab `contacts` table is the CRM — Monica was cut May 2026, see §15).

### PDF tooling additions

- **Gotenberg** (Docker) — HTTP API for converting HTML/Office/Markdown to PDF. ~100MB RAM. Used by n8n receipt pipeline to convert Gmail receipts to PDF before Paperless-ngx ingestion. Cleaner than browser-based scraping

### SMTP relay

- **Postfix** (Docker, null-client relay configuration) — relays outbound notifications from n8n / *arr / system services to Google Workspace SMTP. One virtual user per service (`n8n@`, `arr@`, `system@`) for clean delivery and From-header attribution. Avoids per-service SMTP credential sprawl in Vaultwarden

### Voice

- **Existing Google Home → HA Assist webhook** is the in-home voice path — see the §3 "Voice" subsection above. No new voice hardware.
- **Wyoming Whisper/Piper for HA voice — cut May 2026** (see §15). Google Home → HA Assist already covers in-home voice; the self-hosted Wyoming stack was an "offline alternative I'll switch to one day" that was never going to happen.
- Note: **Whisper-large-v3 for voice-note transcription is a different pipeline** — it runs on Gideon_Beast per the messaging playbook and remains in scope. The cut applies only to the HA voice-assistant path.

### Backup

- **Restic → Backblaze B2** (encrypted, deduplicating, point-in-time). Replaces rclone/Duplicacy (locked)
- **Kopia → Hetzner Storage Box** (parallel backup, different repo format, different bug surface, different geographic provider). ~$4/mo additional. Replaces "all eggs in one B2 basket" risk
- **autorestic** for Restic scheduling; Kopia uses its own scheduler
- Scope: Vaultwarden DB + monthly export, Paperless docs, Seafile data, HA config, Obsidian vault, all Docker compose + .env, AdGuard config, n8n workflows + encryption key, **Postgres dumps for receipts/messages/biometrics/Firefly/food** (per playbooks + §6.4 + §6.6), Forgejo data + repos, Karakeep DB, Radicale data
- **Restic key** + **Kopia key** + **Authy backup password** + **Vaultwarden master** + **n8n encryption key** combined into single recovery bundle, Shamir 2-of-3 split per §7.5
- **Weekly random-file restore drill** via systemd timer; **quarterly full-tree drill**; **yearly cold restore from paper Shamir** — see §15 for cadence specifics

### Remote desktop layer (three methods, all on Gideon_AI)

The Gideon_AI runs a graphical desktop primarily for remote access. Three access paths cover every device and every "I can't install anything here" scenario.

**Why three methods:** different access contexts have different constraints. RustDesk is the daily driver but requires the client app. Tailscale VNC works without any third-party install if you're already on tailnet. KasmVNC handles the "browser-only, no installs allowed" case (work laptop, hotel kiosk, friend's machine).

**Base desktop layer:**

- XFCE desktop environment — lightweight (~300MB idle), proven, doesn't fight you
- LightDM display manager with auto-login for the homelab user
- TigerVNC server running on display `:1` for the Tailscale VNC path
- All three remote methods can be active simultaneously without conflict (different ports, different protocols)

**Method 1: RustDesk (primary daily driver)**

- RustDesk client on Gideon_AI
- RustDesk self-hosted relay running as Docker container on Gideon_AI
- hbbs (rendezvous server) on port 21115-21119
- hbbr (relay server) on port 21117
- Subdomain: `remote.thecol.in` (Cloudflare Tunnel for the rendezvous; relay traffic flows direct via Tailscale or LAN when possible)
- Why self-hosted relay: zero data leaves your domain. RustDesk's public infrastructure is fine but for a homelab the self-hosted version is one more "you control everything" win
- Clients: Mac (M1 personal, M4 work where allowed), iPhone, Android, Windows, Linux — all platforms supported by RustDesk
- Performance: noticeably better than VNC over WAN. Audio support, clipboard sharing, file transfer all work
- Failure mode: if the RustDesk relay container dies, fall back to Method 2 (Tailscale VNC)

**Method 2: Tailscale + macOS Screen Sharing / VNC (no-install fallback)**

- TigerVNC server on Gideon_AI, listening on Tailscale interface only (not LAN, not public)
- Access from Mac: Finder → Connect to Server → `vnc://minisforum.tail-net.ts.net`
- Native macOS feature, no client install
- Access from iOS: any VNC client app (Jump Desktop, RealVNC Viewer)
- Access from Linux: Remmina, TigerVNC viewer, etc.
- Why this exists: when RustDesk is broken or you can't install its client, this works as long as Tailscale is up. Native macOS Screen Sharing means the work Mac doesn't need any third-party install.
- Limitations vs RustDesk: slower over WAN, no audio, basic clipboard support, no file transfer
- Failure mode: if Tailscale itself is down, fall back to Method 3 (KasmVNC)

**Method 3: KasmVNC (browser-based, work laptop / hotel kiosk fallback)**

- KasmVNC Docker container on Gideon_AI (modern fork of TigerVNC with browser-native client)
- Subdomain: `desktop.thecol.in`
- Behind Cloudflare Access — SSO + TOTP gate (your email magic link / Google OAuth)
- Why this exists: the work laptop has no install permissions beyond Claude Desktop/Code. Hotel computers, friend's machines, kiosks — anywhere with a browser, this works. No client app needed.
- Performance: worst of the three (browser overhead, no native protocol acceleration), but acceptable for occasional use
- Failure mode: if Cloudflare Tunnel is down, this method dies — but in that case the other Cloudflare-exposed services are also down, so this isn't a unique failure point

**Apps installed on Gideon_AI XFCE desktop:**

- Bambu Studio (Flatpak) — slicer (also on Gideon_Beast; here for headless slicing without Mac involvement)
- OrcaSlicer (Flatpak) — community slicer fork
- Firefox — full browser for testing/admin web UIs
- VS Code — for ad-hoc code editing if SSH+terminal isn't enough
- Thunar — XFCE file manager
- htop / btop / glances — system poking
- All user-specified apps from §5b
- Standard XFCE utilities

**Notes on hardening:**

- VNC server bound to Tailscale interface only (not 0.0.0.0)
- KasmVNC behind Cloudflare Access, never directly exposed
- RustDesk relay uses encryption keys (not trust-on-first-use)
- All three methods require either Tailscale tailnet membership OR Cloudflare Access SSO — no path is publicly reachable without auth

-----

## 4. Software stack — coliNAS (UGREEN DXP8800 Plus)

**Hardware:** Intel i5-1235U (10C/12T), 8GB DDR5 stock, 128GB internal SSD for OS, 8 SATA bays + 2 M.2 NVMe slots, dual 10GbE, dual TBT4

**Drives at launch:** 4× Seagate Exos X20 20TB Manufacturer Recertified
**Capacity:** 60TB usable with 1-parity SnapRAID (4 bays empty for expansion)
**Role:** Storage backbone. NFS source for Gideon_AI + Gideon_Beast. Light Docker workloads only.

### Operating system

- UGOS Pro (coliNAS's Linux-based OS, Debian-based)
- Auto Power On after AC restore: enabled (default off, must explicitly enable in Control Panel → System → Power)
- SSH enabled with key-based auth, root login disabled
- Static IP set on 2.5GbE port (10GbE ports unused for now)
- Tailscale installed (UGOS app store or Docker fallback)
- System SSD: TRIM scheduled weekly via `fstrim.timer`
- UGOS native features used: file manager, SSH, Docker. Disabled: UGOS BitTorrent (using qBit on Gideon_AI), UGOS photo app (using Immich on Gideon_AI if/when deployed)
- Decision: stay on UGOS for now. Migrate to TrueNAS Scale only if UGOS proves limiting (preserves drives, reformat boot SSD only)

### Pre-deployment burn-in (mandatory before trusting drives)

- `badblocks -wsv` on all 4 drives in parallel — 4-6 days runtime
- Run from a Linux machine with drives connected directly (not via coliNAS) for fastest parallel execution, OR run inside UGOS via SSH
- Any drive showing reallocated sectors, pending sectors, or read errors → RMA before adding to array
- Document baseline SMART values for each drive after burn-in

### Storage architecture

**Layout:**

- Drives 1-3 (60TB raw): mergerfs data pool, ext4 each
- Drive 4 (20TB): SnapRAID parity, ext4
- System SSD (128GB): UGOS + Docker volumes
- M.2 NVMe slots (×2, empty): future SSD cache pool for Plex metadata + transcode buffer (deferred until pain emerges)

**Filesystem choice:** ext4 on every drive (better SnapRAID compatibility than btrfs/zfs; SnapRAID provides parity, mergerfs provides pooling, neither needs a CoW filesystem)

**mergerfs configuration:**

- Mount: `/mnt/disk1`, `/mnt/disk2`, `/mnt/disk3` → pooled at `/mnt/storage`
- Policy: `category.create=mfs` (most-free-space — distributes new files to drive with most space)
- Existing path policy: `func.getattr=newest` (handles cross-drive lookups correctly)
- NFS settings: `cache.files=partial`, `nfsopenhack=git`, `inodecalc=path-hash` (required for *arr hardlinks over NFS)
- Drop caches periodically via cron to avoid stale handle issues
- Hardlinks work across the pool — critical for *arr "atomic move" behavior

**SnapRAID configuration:**

- Config: `/etc/snapraid.conf`
- Parity: drive 4 protects drives 1-3 (1-parity = any single drive can fail, restore from parity)
- Automated via `snapraid-aio-script` (or `snapraid-runner`):
  - Nightly `snapraid sync` (updates parity to current state)
  - Weekly `snapraid scrub` (verifies parity, scans 8% of array per run = full scrub every ~12 weeks)
  - Pre-sync diff threshold: abort if >500 deletions or >5000 changes (catches ransomware/accidents)
  - Email/ntfy on completion + on any errors
- Content files mirrored to multiple drives for SnapRAID metadata redundancy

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

⚠️ **Hardlinks-compatible layout:** `downloads/` and `media/` MUST be on the same filesystem (the mergerfs pool) for *arr atomic moves via hardlink. Splitting them across volumes breaks hardlinks and doubles storage.

### Disk health monitoring

- smartmontools (`smartctl`) running on UGOS, reports to Scrutiny agent
- SMART short test: nightly per drive (5 min each)
- SMART long test: monthly per drive (~24 hours each, runs when array idle)
- Scrutiny agent ships data to Scrutiny server on Gideon_AI
- Tier 1 alerts on: reallocated sectors, pending sectors, uncorrectable errors, temperature >50°C, current pending sector count change

### NFS exports

- `/mnt/storage/media` → exported to Gideon_AI + Gideon_Beast (mounted at matching paths on both clients)
- `/mnt/storage/downloads` → exported to Gideon_AI only (Gideon_Beast doesn't need)
- `/mnt/storage/backups` → exported to Gideon_AI only
- `/mnt/storage/seafile-data` → exported to Gideon_AI only (Seafile container reads from here)

**Mount options on clients:** `nfsvers=4.2, hard, intr, rsize=1048576, wsize=1048576, _netdev, x-systemd.automount, x-systemd.idle-timeout=600`

**NFS user mapping:** `anonuid=1000, anongid=1000` to match the *arr containers' PUID/PGID, OR NFSv4 idmapping configured on both ends.

Exports defined in `/etc/exports` with `no_subtree_check, async` for performance.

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

**Hardlink note:** SABnzbd/qBit complete to `/mnt/storage/downloads/`, *arr hardlinks (not moves) into `/mnt/storage/media/[Movies|Movies-4K|TV]/`. Both Radarr and Radarr-4K must use the same downloads volume for hardlinks to work — same mergerfs pool means same physical filesystem, hardlinks succeed. **Movies and Movies-4K can coexist for the same title with no conflict** (different files in different folders, Plex treats as separate library entries, no metadata clash).

### What runs locally on coliNAS (Plex DB exception)

**Critical:** Plex database lives on Gideon_AI's local NVMe, NOT on NFS. Plex DB performance over NFS is poor and prone to corruption. Only the media files themselves are on coliNAS via NFS. Same rule for Sonarr/Radarr/Jellyfin databases — DBs on local NVMe, content on NFS.

### Light Docker services on coliNAS

- Beszel agent — reports system stats to Beszel server on Gideon_AI
- Scrutiny agent — ships SMART data to Scrutiny server on Gideon_AI
- Promtail/Alloy — ships syslog + Docker logs to Loki on Gideon_AI
- (No heavy services here — keeps coliNAS focused on storage. If future need emerges, M.2 NVMe slots are available for hot caches. **Exception noted for Phase 5:** the OpenFoodFacts + USDA nutrition-DB mirrors (~42GB) live on coliNAS storage and are served to Gideon_AI over NFS — data files only, no heavy compute — see §6.6.)

### Existing media library migration (Phase 2)

You have ~40TB+ across 4 WD external drives. This is the biggest wall-clock task in the build.

**Plan:**

1. Connect powered USB hub to Gideon_AI (already owned)
1. Plug WD externals one at a time into hub
1. From Gideon_AI: `rsync -avh --progress --info=progress2 /mnt/wd-external-N/ /mnt/storage/media/[appropriate-folder]/`
1. After each drive completes: `find /mnt/storage/media/[folder] -type f | wc -l` to verify count, spot-check 10-20 files
1. Do NOT reformat the WD externals — keep as offline cold backup of original library
1. Repeat for all 4 externals (estimated 2-3 days of background rsync per drive at USB 3.0 speeds)
1. After full migration: trigger initial `snapraid sync` to compute parity over the populated array
1. Trigger first `snapraid scrub` to verify integrity

**Why this matters:** Re-downloading 40TB+ would take weeks even with Newshosting at maximum speed, plus burns indexer hits and Usenet retention. Migration is the right path even with the time cost.

**Post-migration disposition decision (deferred):**

- Option A: Keep WD externals as-is, label them, store in drawer as cold backup
- Option B: Shuck the 12TB WD Elements (sealed, never opened) into the array as a 5th data drive (would need Kapton tape for 3.3V pin issue)
- Option C: Shuck multiple WD externals, add to array as additional data drives (significant capacity boost, but loses cold backup)

Decide post-build based on comfort level with parity-only protection.

### Local snapshots

- rsnapshot running on coliNAS — rotating snapshots of important paths:
  - `/mnt/storage/seafile-data` — daily, weekly, monthly
  - `/mnt/storage/backups/docker-volumes` — daily
  - UGOS system config — weekly
- Stored on `/mnt/storage/backups/nas-snapshots/`
- coliNAS itself is NOT a backup — it's primary storage with parity. Real offsite backups go to B2 from Gideon_AI.

### Power management

- USB cable from APC UPS connected to Gideon_AI (coliNAS does not get the USB)
- apcupsd on Gideon_AI monitors battery
- At ~20% battery, apcupsd:
1. Sends SSH command to coliNAS: `sudo shutdown -h +1 "UPS low battery"`
1. Waits 90 seconds for coliNAS to flush + shutdown
1. Initiates clean shutdown of Gideon_AI itself
- Auto-power-on after AC restore enabled on both → comes back automatically
- Estimated runtime at ~150W combined load: 40-60 minutes before shutdown trigger

### Future expansion paths

|Expansion                                      |When to add                                                                       |Notes                                                                                                                                                                                                                                                                          |
|-----------------------------------------------|----------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
|**5th drive as 2nd parity** (2-parity SnapRAID)|When adding the 5th drive (the moment you go past 3 data drives)                  |**Locked trajectory: 3+1 → 5+2 → 6+2 final.** Don't wait until 6 data drives — at 4×20TB Exos drives, single-drive rebuild has ~14% URE risk per drive read, ~36% across the array. 2nd parity drive eliminates this. Trigger on capacity OR confidence — whichever comes first|
|Drives 6-8 (more 20TB Exos)                    |When >85% full on existing 5-drive array                                          |Final state is 6 data + 2 parity = 120TB usable, can survive 2 simultaneous drive failures                                                                                                                                                                                     |
|M.2 NVMe SSD cache pool                        |When Plex metadata thrashing or transcode buffer needs grow                       |Move `Cache/PhotoTranscoder` and `Media/localhost/*` here first                                                                                                                                                                                                                |
|RAM upgrade 8GB → 64GB SODIMM                  |When DDR5 SODIMM prices ease (currently inflated by AI-driven RAM crisis)         |                                                                                                                                                                                                                                                                               |
|10GbE network upgrade                          |When Gideon_AI + Gideon_Beast both have 10GbE NICs and a 10GbE switch is justified|                                                                                                                                                                                                                                                                               |
|TrueNAS Scale migration                        |Only if UGOS proves limiting; preserves drives, reformat boot SSD                 |                                                                                                                                                                                                                                                                               |

**URE math reminder:** Seagate Exos X20 enterprise drives are spec'd at 1 URE per 10^15 bits. A 20TB drive read = 1.6×10^14 bits = ~14% URE probability per drive read. With 1-parity + 3 surviving data drives during rebuild, ~36% probability of at least one URE during the rebuild (file-level loss with SnapRAID, not whole-array — but still loss). With 2-parity, a URE during rebuild is recoverable from the second parity stripe. **2-parity is the locked target by the time you're at 5 data drives.**

-----

## 5. Software stack — Gideon_Beast (NUC11 Beast Canyon)

**Hardware:** Intel i9-11900KB (8C/16T), 64GB RAM, RTX 3080 10GB (Ampere — HEVC NVENC, no AV1 encode), Samsung 980 Pro 500GB (boot) + Kingston NV2 1TB (data/games), 1GbE

**Role:** On-demand workstation. Steam, GPU LLM when awake, Tdarr NVENC node, Bambu Studio host, opportunistic GPU compute. **Whisper-large-v3 voice-note transcription per messaging playbook (RTX 3080 has the 10GB VRAM).**

### Operating system

- **Bazzite-GNOME-Nvidia** (atomic/immutable Fedora-based)
- Image: `bazzite-gnome-nvidia-stable.iso`
- GNOME desktop (locked: GNOME over KDE for cleaner Wayland-Nvidia behavior)
- Nvidia drivers preinstalled
- Steam, Lutris, Heroic, ProtonUp-Qt preinstalled
- Updates via `rpm-ostree upgrade` (atomic, easy rollback)
- BIOS: Power On after AC loss, WoL enabled
- GPU power limit: `nvidia-smi -pl 250` (down from 320W default for efficiency)

### GNOME extensions (post-install QoL)

- Dash to Dock — traditional dock instead of activities-only launcher
- AppIndicator/KStatusNotifierItem Support — system tray icons (Discord, Steam, Tailscale)
- Caffeine — prevent sleep during long file transfers/transcodes/Tdarr runs

### Networking

- Tailscale — full mesh, joins tailnet on boot
- NFS client — mounts coliNAS at same paths as Gideon_AI (`/mnt/storage/media`, etc.)
- SSH server — key-based auth via Tailscale
- Beszel agent — reports stats to Gideon_AI
- Scrutiny agent — drive S.M.A.R.T. for Gideon_Beast NVMes
- Promtail/Alloy — logs to Loki on Gideon_AI

### Gaming

- Steam (preinstalled) + Proton-GE via ProtonUp-Qt
- Lutris
- Heroic Games Launcher (Epic + GOG)
- MangoHud — performance overlay
- Gamescope — Valve's compositor for handheld-mode games
- Steam library restored fresh after Bazzite install (acceptable per project decisions)

### Game streaming (Sunshine host)

*Added May 2026. Closes a doc gap: §5.7 GPU preemption already assumed PC-game streaming to the NVIDIA Shield, but the host software was never specified. NVIDIA deprecated GameStream in 2023, so Sunshine + Moonlight is the current path.*

**Primary gaming mode:** Colin games primarily via NVIDIA Shield streaming from the couch — NOT at the Gideon_Beast desktop. Desktop gaming is the minority case. This shapes the §5.7 interlock design (streaming path is primary, gets the real decision surface).

- **Sunshine** (host, on Gideon_Beast) — open-source game-stream host. Streams the full desktop or individual games. Lower latency and better codec control than Steam Link, and not limited to Steam titles.
  - Install: Flatpak (`dev.lizardbyte.app.Sunshine`) or RPM. On Bazzite, Flatpak is cleaner on the immutable filesystem.
  - GPU encode: RTX 3080 HEVC NVENC (no AV1 encode on Ampere — HEVC is the ceiling).
  - Web UI for pairing + app config, behind Tailscale.
- **Moonlight** (client) — runs on NVIDIA Shield (primary), iPads (secondary). Pairs with Sunshine.
- **Steam Link** — kept as a free fallback (built into Steam). Sunshine/Moonlight is the primary path.

**Wake path:** Moonlight wakes Gideon_Beast via Wake-on-LAN before a stream session (see Sleep + wake policy below). WoL must be configured for the Moonlight wake path specifically, not just Gideon_AI/phone-initiated wake — otherwise every couch session requires walking to the machine.

**Sunshine prep-command hook:** Sunshine runs a configurable command on stream-session start. This hook is the integration point for the §5.7 GPU-preemption interlock — the prep-command checks the GPU-job flag and drives the ntfy decision flow.

### 3D printing

- Bambu Studio (Flatpak)
- OrcaSlicer (Flatpak)
- LAN-only printer access via Bambu's developer mode

### AI / GPU compute

- Ollama (Docker with `--gpus all`) — networked endpoint for Gideon_AI's Open WebUI
- 14B-class models when awake (Llama 3.2 14B, Qwen 2.5/3 14B, DeepSeek-R1 distills)
- Falls back to Gideon_AI's local models when Gideon_Beast asleep
- CUDA toolkit — for ad-hoc ML
- PyTorch + transformers in venv/conda
- **Whisper-large-v3** (Docker, queue-driven via n8n) — voice-note transcription for messaging playbook. Drains queue on WoL wake, sleeps when queue empty

### Tdarr node

- Tdarr Node (Docker) — connects to Tdarr Server on Gideon_AI
- HEVC re-encoding via NVENC (no AV1 hardware encode on Ampere)
- Only runs when Gideon_Beast awake; jobs queue when offline

### Sleep + wake policy

- Aggressive sleep when not in use (30 min idle → suspend)
- WoL from Gideon_AI, phone, OR Moonlight client (Shield/iPad) — Moonlight-initiated wake is the primary path since couch streaming is the dominant gaming mode (see Game streaming subsection above). Verify WoL works from Moonlight specifically during build.
- All services degrade gracefully when asleep:
  - Tdarr: jobs queue on server, run when node returns
  - Ollama: Open WebUI falls back to Gideon_AI's smaller models
  - Whisper: transcription queue grows on Gideon_AI, drains on wake
  - Steam: just unavailable until wake
- Sleep + power-limited GPU saves ~$15/mo vs Windows-always-on

**For preemption when awake-but-user-active (gaming, Steam Remote Play streaming to Shield, creative apps), see §5.7.** That section extends the same graceful-degradation philosophy from "Beast asleep" to "Beast awake-but-user-busy" — human use of the GPU/NIC always wins, Gideon tasks pause cleanly with bounded loss.

### 5b. User-specified apps (Linux-native or Docker, on both machines)

These were on your earlier app list. Each is installed on both Gideon_AI (XFCE desktop) and Gideon_Beast (Bazzite-GNOME) where applicable, or runs as Docker on Gideon_AI where headless makes more sense.

|App                         |Gideon_AI (XFCE)                            |Gideon_Beast (Bazzite-GNOME)                 |Install method                                                                                                                                                    |Server-side equivalent / automation pair                                                                                                                                                                                           |
|----------------------------|--------------------------------------------|---------------------------------------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
|**Handbrake**               |✅ Flatpak                                   |✅ Flatpak                                    |`flatpak install fr.handbrake.ghb`                                                                                                                                |Tdarr (Docker on Gideon_AI + node on Gideon_Beast) handles library-wide automation                                                                                                                                                 |
|**LibreOffice**             |✅ Flatpak                                   |✅ Flatpak                                    |`flatpak install org.libreoffice.LibreOffice`                                                                                                                     |OnlyOffice (Docker on Gideon_AI) for browser-based collaborative editing of Seafile docs (deferred — only if needed)                                                                                                               |
|**Blender**                 |✅ Flatpak                                   |✅ Flatpak (GPU-accelerated)                  |`flatpak install org.blender.Blender`                                                                                                                             |BlenderMCP add-on for Claude integration ("design a printable phone holder"); Gideon_Beast's RTX 3080 handles Cycles renders. OpenSCAD (parametric CAD, also has community MCP) installed alongside if you want code-based modeling|
|**GIMP**                    |✅ Flatpak                                   |✅ Flatpak                                    |`flatpak install org.gimp.GIMP` (GIMP 3.0 stable as of 2025)                                                                                                      |No direct MCP, but pairs with AI image organizer for `Seafile Inbox/`. Use Gideon_Beast for heavy filter work (GPU-accelerated GEGL). Worth installing alongside: Krita for digital painting/illustration                          |
|**DaVinci Resolve**         |Heavyweight — install but expect limited use|✅ Gideon_Beast is the natural home (RTX 3080)|Download .deb from blackmagicdesign.com, convert/install via MakeResolveDeb script. Or run inside Distrobox container on Bazzite (cleaner on immutable filesystem)|Pairs with Tdarr for transcoding raw footage to editing-friendly proxies. Output renders go to Seafile or coliNAS. Studio version ($295 one-time) unlocks H.265/AV1 hardware encode + advanced features                            |
|**VLC**                     |✅ Flatpak                                   |✅ Flatpak                                    |`flatpak install org.videolan.VLC`                                                                                                                                |Plex/Jellyfin handle server-side streaming; VLC for ad-hoc local playback. Worth installing alongside: mpv (or Celluloid, mpv's GTK frontend) — better Wayland behavior on Gideon_Beast                                            |
|**Warp Terminal**           |DEB/AppImage                                |DEB/AppImage                                 |Native Linux release available; download from warp.dev                                                                                                            |Warp has built-in MCP support — configure your Cloudflare Workers MCP gateway in Warp's Agent Mode same way as Claude Desktop. Use Warp for Linux/server admin, Claude Desktop for general AI chat                                 |
|**Mylar3** (*arr for comics)|✅ Docker (already in main stack)            |N/A                                          |LinuxServer.io image                                                                                                                                              |Already in the *arr stack. Pairs with Kavita for reading. cbr2cbz auto-converts RAR comics to CBZ for iOS readers                                                                                                                  |

**Hueforge:** Removed from the stack — no native Linux build and Wine workflow is too fragile for production use.

**Apps deliberately NOT installed (with reasoning):**

- Docker Desktop on macOS — this is a Linux build, irrelevant
- Browser-based LibreOffice (OnlyOffice/Collabora) — only if you actively want to collaborate on Office docs in a browser; for storage-only use, skip
- VLC alternatives like SMPlayer — diminishing returns; mpv/Celluloid covers the "better than VLC on Linux" case
- Headless Blender render farm — overkill unless you do heavy render work; Gideon_Beast awake handles renders fine on demand

**MCP coverage for these apps:**

- Handbrake: no MCP (GUI-only). Tdarr MCP in Tier 2 handles automation surface.
- LibreOffice: no MCP (interactive editing). Paperless-ngx MCP covers document search.
- Blender: ✅ BlenderMCP in Tier 1 (off-the-shelf, Anthropic-showcased)
- GIMP: no MCP (interactive editing). Scriptable via Script-Fu and `gimp-console` for batch automation if needed.
- DaVinci Resolve: no MCP (interactive NLE). Project files searchable via Filesystem MCP if stored on Seafile.
- VLC: no MCP (no use case)
- Warp Terminal: not an MCP target — Warp itself is an MCP *client* that consumes your Cloudflare Workers gateway
- Mylar3: Tier 2 wrapper (already planned in main stack)

-----

## 5.7 GPU/network preemption and task preservation (locked May 2026)

**Principle:** Human use of Gideon_Beast (gaming, game-stream sessions to the Shield, creative apps, interactive desktop) takes absolute precedence over autonomous Gideon GPU tasks. Mid-task interruption is acceptable; mid-task data loss is minimized through preventive design, not heroic recovery. Extends the §5 sleep + wake policy from "Beast asleep → graceful degradation" to "Beast awake-but-user-active → same graceful degradation."

> **Streaming-host reconciliation (May 2026):** the primary game-streaming path is **Sunshine + Moonlight** (see the "Game streaming (Sunshine host)" subsection in §5), with Steam Remote Play / Steam Link as a fallback. Couch streaming to the Shield is the *dominant* gaming mode — desktop play is the minority case. The detection signals below were written around Steam Remote Play; they still hold — the nvidia-smi NVENC-session poller (§5.7.1 signal 3) catches a Sunshine encode session regardless of which streamer is running, and the Steam Remote Play port probe (§5.7.2 / §5.7.9) remains valid for the Steam Link fallback path. §5.7.10 adds the Sunshine prep-command soft interlock for long-running GPU jobs.

### 5.7.1 Detection signals (priority order)

1. **GameMode hook** — Bazzite ships `gamemoded`. Steam, Lutris, Heroic integrate natively. `/etc/gamemode.d/gideon-suspend.sh` fires on game start, matching resume on game end. ~0ms latency.
1. **Steam Remote Play probe** — poll `ss -tunlp | grep -E '2703[1-7]'` every 5s. Active listener on UDP 27036-27037 = streaming session up. Sets `mode=streaming` (stricter than `mode=gaming`).
1. **nvidia-smi poller** — 30s cron checks `nvidia-smi --query-compute-apps=pid,process_name --format=csv` and `nvidia-smi --query-gpu=encoder.stats.sessionCount --format=csv`. Non-Gideon GPU process or non-Gideon NVENC session → busy flag with `reason=other`. Catches Bambu Studio, Blender, DaVinci, OBS.
1. **Interactive session check** — `loginctl` idle <5min → don't *start* new heavy GPU jobs (lighter touch than full preemption).
1. **Manual override** — HA dashboard button + ntfy command set busy flag for fixed window. Escape hatch for cases auto-detection misses (RDP, troubleshooting, "leave it alone for 2h").

### 5.7.2 Busy flag

`/var/run/gideon/beast-busy` — JSON: `{mode, reason, started_at, expires_at?}`. `mode` ∈ `gaming` | `streaming` | `creative_app` | `manual`. Streaming is the strictest mode and triggers extra preemption beyond local gaming. Safety net TTL (auto-expire) prevents stale flags from missed game-exit hooks.

### 5.7.3 Per-task suspend behavior

|Task                            |Resource         |gaming                         |streaming  |Loss mitigation                                   |
|--------------------------------|-----------------|-------------------------------|-----------|--------------------------------------------------|
|Ollama on Beast                 |GPU compute, VRAM|suspend                        |suspend    |LiteLLM → Gideon_AI Qwen3-14B Q4                  |
|Tdarr node                      |GPU + NVENC + NIC|suspend                        |suspend    |Segmented 5-min chunks; server requeues           |
|Whisper                         |GPU, VRAM        |suspend                        |suspend    |Queue resets `processing → pending`; nightly drain|
|Tdarr server NFS-pull *to Beast*|NIC inbound      |(unaffected — no Beast NIC use)|**suspend**|n/a — only relevant during streaming              |
|NFS / Beszel / log ship (low-bw)|trivial NIC      |keep                           |keep       |No impact                                         |
|coliNAS background scrub        |NAS-internal     |keep                           |keep       |No Beast NIC use                                  |

Streaming-only delta: any service that pulls bulk data *across Beast's NIC* must pause. The 1GbE port is shared between streaming-out and NFS-in, and Tdarr saturating it ruins the stream.

### 5.7.4 Preventive design (locked configs)

- **Tdarr segmented transcoding ON** for all libraries, 5-min chunks. Bounds worst-case loss to ~5 min of GPU work per interruption.
- **Time-of-day gating** — files >60 min source duration schedule only 02:00–07:00 via Tdarr Library Schedule. Gaming/streaming probability ≈ 0.
- **Whisper stays nightly-only** (3am drain per messaging playbook). Never real-time.
- **`OLLAMA_KEEP_ALIVE=0` on Beast** — models unload immediately when idle. Free VRAM = clean game/stream launch with no eviction stall.
- **Tdarr node "max concurrent jobs" = 1 on Beast** — limits worst-case stuck-chunk loss and limits NIC saturation to one NFS stream.

### 5.7.5 Operator commands

- `gideon drain --then-game [--max-wait 5m]` — no-new-work flag, in-flight chunk finishes, auto-suspend. Use when sitting down to play in a few min.
- `gideon kick` — manual resume; insurance for missed game-exit hooks.
- `gideon status` — flag state, what's paused, what resumes on clear.
- HA "Quiet Beast 2h" button — fixed-duration manual override.

### 5.7.6 LiteLLM integration

HTTP shim on Beast :11435 reads the busy flag, returns 503 when set. LiteLLM healthcheck targets :11435, not raw Ollama :11434. Existing fallback (Beast unhealthy → Gideon_AI Qwen3-14B Q4) gates on this signal.

### 5.7.7 Notifications

Single ntfy on suspend, summarizing dropped/requeued: *"Gideon paused (streaming): 1 Ollama dropped, 1 Tdarr chunk requeued (movie.mkv from 47%), 0 Whisper."* Single ntfy on resume: *"Gideon back online: queue 3 Tdarr, 0 Whisper."* Routes through `gideon-incidents` topic — silent on phone, viewable on demand. No spam.

### 5.7.8 Explicitly NOT built (deferred)

- **Predictive gaming-intent model** (phone-on-tailnet, calendar, time-of-day prior). With 5.7.4 in place, residual loss is small. Defer until pain.
- **NIC QoS / tc rules** to rate-limit NFS during streaming. Just suspending Tdarr is simpler and sufficient. Revisit only if other latency-critical Beast services emerge.
- **ffmpeg seek-resume mid-chunk.** NVENC keyframe placement makes seamless concat at arbitrary timestamps fragile; segmented transcoding gets the same benefit cleanly.
- **CPU/NIC co-tenancy mode** for keeping Tdarr at low priority during local gaming. Negative ROI given low frequency.

### 5.7.9 Steam Remote Play (streaming) specifics

Streaming to the Shield has three resources Tdarr/Whisper would otherwise contend for; the policy above pauses them, but the *reasons* matter for future debugging:

- **NVENC encoder.** RTX 3080 (Ampere GA10x) has one NVENC unit. Steam streaming uses it continuously to encode game frames at 50–60 Mbps. Tdarr using NVENC for HEVC re-encoding shares the same silicon — quality and latency degrade for both. Pause Tdarr; do not attempt concurrent NVENC.
- **Beast 1GbE NIC.** Streaming outbound uses 50–80 Mbps continuously. Tdarr pulling a 4K source from coliNAS over NFS will saturate inbound on the same NIC, causing TCP buffer pressure and UDP jitter on the stream. Pause Tdarr's pull jobs during streaming.
- **CPU scheduling.** GameMode already sets the CPU governor to `performance` and renices the game process. Whisper/Tdarr CPU work would introduce frame jitter even if GPU were free. Pause both.

Network path note: stream flows Beast (1GbE) → 2.5GbE switch → MoCA → GT6 → WiFi → Shield. The wireless leg is the most jitter-prone but not Gideon's to manage. Gideon's responsibility ends at Beast's NIC — keep it clean.

### 5.7.10 The 3D-workflow soft interlock

*Locked May 2026. The picture-to-3D workflow (Phase 8) runs GPU jobs on Gideon_Beast. The §5.7.3–§5.7.4 preempt-and-requeue model handles short jobs cleanly (Tdarr 5-min chunks, Tier 1 single-image 3D generation 30s-2min — just re-run on preemption). But Tier 2 photogrammetry jobs and overnight batches run 20-60 min — long enough that silent preemption means real lost work. The soft interlock warns Colin and lets him make the call. It does NOT hard-block gaming — gaming still wins if Colin chooses.*

**Job flag:** when a long-running GPU job starts, the workflow writes a flag file with job type, start time, estimated duration (this is the same `/var/run/gideon/beast-busy`-style mechanism as §5.7.2, distinguished by `mode=creative_app` plus a `job` payload). ETA is crude for the first ~month (no history) and sharpens as job runtimes log to Obsidian incident notes (§6.3 memory pattern).

**Two interlock paths:**

1. **Sunshine stream start (PRIMARY — couch gaming is the dominant mode):**
   - The Sunshine prep-command (see "Game streaming" subsection in §5) checks the job flag.
   - If a long job is running → ntfy push to Pixel with ETA + action buttons: **[Kill job & play now]** / **[Wait — ping when done]**. Stream pauses until Colin taps.
   - If no job running → stream starts instantly, zero friction.
   - The phone-tap is from the couch where the Pixel is already in hand — natural surface, not a context-switch.

2. **Desktop Steam launch (SECONDARY — minority gaming mode):**
   - The Steam launch wrapper on Bazzite checks the job flag.
   - If a long job is running → pre-launch desktop dialog with ETA: launch-anyway / wait.
   - If no job running → Steam launches normally.

**Design properties:**

- The interlock only triggers at the intersection of "a long job is running" AND "Colin starts gaming." That intersection is rare — most sessions have no long job running and see zero friction.
- Gaming always wins when Colin chooses it — the interlock informs and asks, never hard-blocks.
- No GPU job ever dies silently — Colin is always either warned (interlock) or, for already-running games hitting the standard §5.7.3 preemption case, the job preempts-and-requeues per the standard rule.
- **Self-healing position:** if preemption fails (Tdarr or a 3D job keeps consuming GPU after gaming starts), the §6.2 Plex Resilience fast-path kills the offending process. Repeat occurrences → Tier 2 alert (the preemption mechanism is broken).

-----

## 6. Cross-machine systems

### 6.5 Self-healing repair agents

*Section number 6.5 assigned May 2026. Previously labelled "Phase 6e" — that was a build-phase tag from the old §12 sequence, not a section number; the capability itself is unchanged.*

**Architecture:** 2 agents + n8n orchestrator + tiered allowlist + cost guards + kill switches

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
   If approve → execute via MCP tools (mcp-docker, mcp-ssh, mcp-systemd)
        ↓
   Wait 5 min → verify fix worked
        ↓
   If verify fails: ONE retry max with new diagnosis. Then escalate.
        ↓
   All actions logged to Obsidian (Self-Healing Log/YYYY-MM-DD-HHMM-action.md)
   with pre-state snapshot for replay/audit
```

**Tiered action allowlist:**

- **Tier A** (autonomous after approval window): restart container, clear cache, reload service, ping/curl checks, re-pull image, clear logs, restart cron jobs
- **Tier B** (propose, wait for human): config modifications, multi-container restarts, image updates, credential rotation
- **Tier C** (always escalate, never auto-execute): storage pool changes, network changes, firewall changes, /etc writes, disk format, anything Vaultwarden-related, kernel-level

**Cost circuit breakers:**

- $0.50 per incident
- $5 per day
- $30 per month
- Hard caps; system pauses when hit, requires manual reset

**Loop prevention:**

- 1 retry max per incident
- Per-service cooldown (won't auto-fix Sonarr twice within 30 min)
- Per-fix-type cooldown (won't restart any container twice within 5 min)
- Alert storm detector: >5 alerts in 5 min → system pauses, escalates

**Kill switches (3 levels):**

1. Manual: `~/homelab/scripts/kill-self-healing.sh` (touches a flag file n8n checks)
1. Automatic: excessive escalation count triggers shutdown
1. Cost-driven: hitting daily/monthly cap halts the system

**Learning loop:**

- Every action writes a structured note to Obsidian
- Future incidents include past notes as context
- Daily summary at 7am via ntfy + Obsidian, regardless of activity (silence is how you miss broken auto-remediation)

**Rollout phases:**

- Week 1: Shadow mode — Fixer/Reviewer run against real alerts, n8n logs proposed fixes only, executes nothing
- Week 2: Tier A only, manual approval per incident
- Week 3: Tier A autonomous, Tier B proposal-only
- Week 4+: Final state, kill switches armed
- Inject controlled failures during testing (stop Linkding, corrupt a Plex DB symlink)

### 6.1 Baseline service robustness + notification topology (locked May 2026)

Self-healing (§6 above) is the LLM-driven layer for novel/multi-step recovery. **Underneath it sits a deterministic baseline that handles the routine 95% without any LLM in the path.** Most failures resolve here without firing anything to the LLM stack.

**Baseline mechanisms:**

- **`restart: unless-stopped`** on every Docker container in the stack — non-negotiable
- **Healthchecks** on every service that has a sane endpoint (Plex `/identity`, Sonarr `/api/v3/system/status`, etc.) with 3 consecutive failures → Docker restart
- **NFS as systemd automount** instead of hard mount — `/mnt/storage/media` and similar paths automount on access, unmount after idle, auto-remount on access if the export drops. Survives coliNAS reboots without manual intervention.
- **Monthly maintenance window** — calendar block (Colin sets), goes through Homepage / Beszel / Scrutiny / ntfy backlog, applies pending Diun-noticed updates, runs Restic restore drill, confirms backups
- **AI brain spend guards** — daily/monthly caps on cloud LLM spend at the LiteLLM router level (separate from the self-healing cost circuit breakers in §6). Default: $5/day, $30/month, Tier 2 ntfy at 70%, hard halt at 100% until manual reset
- **Lockdown integration** — every baseline check and notification stream honors the `~/homelab/.lockdown` flag from §7.5; lockdown freezes auto-recovery without freezing observability

**Notification topology (locked May 2026):** Four self-hosted ntfy topics plus one external dead-man's-switch. **No hourly heartbeat to phone — phone only buzzes when something is wrong or needs a decision.**

|Topic             |Purpose                                                                                                                       |Phone behavior      |
|------------------|------------------------------------------------------------------------------------------------------------------------------|--------------------|
|`gideon-alerts`   |Real alerts incl. heartbeat-missed. Tier 1/2 only.                                                                            |**Sound + push**    |
|`gideon-incidents`|Live commentary during active fires (self-healing actions in flight, suspend/resume notifications, etc.)                      |Silent, pull-to-view|
|`gideon-digest`   |Weekly Sunday 7am roll-up of everything Tier A handled, retention purges, routine backups, AI brain spend, drive scrub results|Silent              |
|`gideon-approvals`|Non-sensitive approval queue: destructive-op confirmations, 3D-job soft interlock (§5.7.10), self-heal confirmations, capability check-ins (§7.11). Actionable — distinct from `gideon-alerts` (things wrong) vs. things needing a decision.|**Sound + push**    |

**External watchman (the dead-man's-switch):** Gideon_AI pings `healthchecks.io` (free tier) every hour from a cron. If pings stop, healthchecks.io fires `gideon-alerts` ntfy with "Gideon heartbeat missed" — catches the total-failure case where every internal observability stream is also down. One external dependency, smallest possible payload (just a check-in URL ping, no data leaves).

**Network-layer monitoring (substrate for §7.12 cloud-exception policy):**

- **AdGuard DNS query logging** — every DNS query from every device, all destinations, is visible
- **ntopng on Gideon_AI** — flow-level visibility into device → destination traffic graphs
- **Router (GT6) flow logging** — where supported
- **Falco + CrowdSec** — Gideon host-level monitoring; catches Gideon → third-party API calls (e.g. Gideon talking to Amazon's Ring API via HA)
- See §7.12 for the policy stance — all traffic is monitored regardless of which devices are accepted as cloud exceptions

**Approval-surface tiering (locked May 2026):**

ntfy notifications bridge to the paired Pixel Watch 3 over Wear OS. Action buttons are tappable from the wrist for non-sensitive approvals — but the watch cannot do biometric re-auth, so it is NOT a valid surface for S3 egress grants. Two tiers:

| Tier | Topics | Approval surface | Auth |
|------|--------|------------------|------|
| Non-sensitive | `gideon-approvals` (destructive-op confirmations, 3D-job interlock, self-heal confirmations, capability check-ins) | Pixel Watch 3 OR phone — ntfy `http` action buttons | Tap only |
| S3 egress (§7.10) | S3 grant requests | Phone ONLY | Biometric (Pixel face unlock / Vaultwarden passkey) |

The watch may *display* a pending S3 grant for awareness, but the approve action for S3 lives on the phone with biometric. Verify Wear OS action-button rendering during build — bridged-notification action buttons usually render but can be collapsed depending on OS version; this is a verify-don't-trust item.

**Rationale:** Colin's design philosophy is "when phone buzzes, it's real." Aggressive Tier A autonomy + tight Tier 1/2 ntfy filters + Tier 3 weekly digest + silent live-incidents feed = visibility without fatigue. Heartbeat presence ≠ a notification; heartbeat *absence* fires one.

### 6.2 Plex Resilience subsystem (locked May 2026)

**Why this exists:** Plex has a unique operational property — a non-Colin user (roommate) without SSH or homelab access expects 24/7 availability. Roommate Plex failures during travel windows can't wait until Colin lands. Self-healing in §6 handles Plex like everything else, but Plex specifically gets a *deterministic fast-path* underneath it that recovers in seconds without engaging the LLM stack.

**Principle:** Plex auto-recovery is deterministic and Colin-only on remediation agency. **Roommate is a viewer, not an operator** — there is no roommate-triggered fix button, only a public read-only status page so they can check Plex up/down before texting Colin.

**Seven pieces:**

1. **Container healthcheck + auto-restart.** Plex compose:

```yaml
healthcheck:
  test: ["CMD", "curl", "-f", "http://localhost:32400/identity"]
  interval: 30s
  timeout: 10s
  retries: 3
  start_period: 90s
restart: unless-stopped
```

Docker restarts on 3 consecutive failures. Handles ~90% of Plex incidents on its own.

1. **NFS automount for `/mnt/storage/media`** (already in §6.1 above, restated here for completeness). Survives coliNAS reboot or transient network blip without roommate noticing.
1. **Disk-fill watchdog (n8n hourly).** If `/var/lib/docker` or `/mnt/storage` >85%:
- Clear Plex transcode cache (`Library/Application Support/Plex Media Server/Cache/PhotoTranscoder`)
- Clear container logs older than 7d
- Clear `/tmp/tdarr_*` temp files
- Log to `gideon-digest` topic (Tier 3)
- If still >90% after autoclean → `gideon-alerts` Tier 1
1. **Beast wake-on-demand for transcodes.** When Plex requests transcode and Beast is asleep, n8n fires WoL, polls every 15s for SSH up, signals Plex to retry. Worst case: roommate sees "Loading…" for 60-90s on first 4K-needs-transcode of the night.
1. **Image rollback on failed update.** Diun notifies of new Plex image → Colin approves → n8n pulls new tag, tags current as `:lkg-YYYYMMDD` (last-known-good) before deploying. If new container fails healthcheck for 5 min post-deploy, n8n auto-reverts to `:lkg-*`. Tier 1 ntfy with rollback notice.
1. **Public read-only status page** at `plex-status.thecol.in` (Cloudflare Tunnel → Uptime Kuma's public status page, behind no auth — Uptime Kuma supports this). Shows Plex up/down, last restart timestamp, current version, last successful playback test. Roommate checks this before pinging Colin. Single page, no auth, no write capability — zero risk.
1. **Circuit breakers.** Auto-restart cap: 5 restarts in 1 hour → Tier 1 ntfy, stop auto-restarting, wait for human. Prevents boot loops eating CPU/disk. Per-fix-type cooldown: don't run same recovery action twice within 5 min. Lockdown integration: if `~/homelab/.lockdown` set, Plex resilience pauses (no auto-restart anything). Manual recovery only.

**Deterministic fast-path — failure-signature reference:** known Plex-specific failure signatures route directly to a pre-defined repair recipe *without* going through the §6.5 Fixer/Reviewer agent loop. This is the "recovers in seconds" path; anything not matching a signature falls through to §6.5 self-healing for diagnosis.

| Signature | Fast-path action |
|-----------|-----------------|
| Plex container exited unexpectedly | `docker restart plex` + verify 200 on `/web/index.html` within 30s |
| Plex DB lock detected | Stop Plex, check filesystem, restart, verify |
| Transcoder hung (>5min on single segment) | Kill transcoder PID, restart Plex if user count > 0 |
| NFS mount to coliNAS stale | Remount, verify directory listing, restart Plex if necessary |
| GPU contention with Gideon_Beast gaming/streaming | Per §5.7 — preempt Tdarr work, free encoder for Plex |

Every fast-path action writes a structured incident note to `gideon/incidents/YYYY-MM-DD-plex-<signature>.md` per the §6.3 memory pattern. Recurring same-signature triggers a Tier 2 alert.

**What this subsystem explicitly DOES NOT include:**

- **No roommate fix-trigger button or URL.** Remediation agency stays Colin-only. Self-healing handles auto-recovery; roommate can only observe via the status page.
- **No auto-recovery for Sonarr/Radarr/Tdarr/Bazarr/etc.** They can break and Colin fixes them when back. Roommate doesn't care about them.
- **No auto-recovery for AI brain / MCPs / observability.** Those break → ntfy → Colin fixes later. They don't affect roommate's playback.
- **No "thinking" — no LLM in the critical path.** This is by design. Plex resilience runs even when Anthropic API is down. Anything that needs diagnosis goes to §6 self-healing, not here.

**Notifications:** Tier 1 only fires for: Plex down >5 min after auto-recovery attempts, image rollback fired, healthcheck loop hit cap. Tier 2 for: NFS remount triggered, autoclean ran, Beast wake took >2 min. Tier 3 for: routine container restart, healthy autoclean runs, normal behavior — all in the weekly digest.

### 6.3 Memory subsystem under self-healing (locked May 2026)

Memory (mem0, Obsidian vaults, Postgres S2/S3 row state) is a §6 subsystem — same tiered governance, logging, and digest integration as the rest of self-healing. This section captures the operational model; §7.4 governs retention TTLs.

**Two-stage rollout.** Phase 1 establishes the substrate (Obsidian + mcp-obsidian + folder convention) for reactive memory from day one. Phase 3 adds the formal automation (mem0 + nightly promotion + content classifier) on top of accumulated knowledge. The two stages are described in order below.

#### Phase 1 — Reactive memory (day-one)

**Mechanism:** Obsidian LiveSync (CouchDB) on Gideon_AI + mcp-obsidian for AI read/write + a structured-notes convention enforced from day one.

**Folder convention (enforced from day one):**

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

- Pre-Gideon_AI chunks (vendor signups, identity ceremony, OS install) — local Obsidian vault on Mac, iCloud-sync'd. Manual session summaries.
- Once LiveSync is up on Gideon_AI (Phase 1 foundation) — migrate the bootstrap vault to CouchDB. Vault becomes central.
- Once the AI brain is up (end of Phase 2) — mcp-obsidian online, Claude Code writes session summaries automatically.

**What this gets you:** reactive memory — ask, AI searches the vault, AI answers. NOT proactive — the AI doesn't surface things unprompted. That comes with Phase 3.

**Note hygiene (Phase 1 discipline):**

- Never paste credentials into notes. Reference as `<PROTON_VPN_USER>`. Real values in Vaultwarden only.
- Weekly gitleaks scan over the vault as a Tier 2 self-heal task. Findings → `gideon-alerts`.
- Vault on a LUKS volume + LiveSync behind CF Access (both already locked in §7).

#### Phase 3 — Formal automation

*mem0 + nightly promotion + content classifier, layered on top of the Phase 1 substrate.*

**Vault topology:**

- `gideon-vault/` — Gideon's persistent memory. cyanheads/obsidian-mcp-server #1, r/w. 5y retention.
- `colin-vault/` — Colin's personal notes. cyanheads/obsidian-mcp-server #2, r/w. Indefinite retention.
- **Separate CouchDB databases** (independent LiveSync state, isolation by default)
- **Distinct MCP tool namespaces** — `obsidian-gideon-*` vs `obsidian-colin-*` — so the LLM cannot accidentally write to the wrong vault
- Gideon **defaults all writes** to `gideon-vault`. Writes to `colin-vault` only on explicit Colin request or clearly-personal action (e.g. "add to my reading list," "save this recipe").
- `colin-vault` backup floor: Forgejo hourly auto-commit + Obsidian LiveSync revision history + Restic 6h cadence (matches §6 backup tier).

**Memory hierarchy and retrieval order:**

|Layer             |Role                                                             |Retention           |Notes                                                                                          |
|------------------|-----------------------------------------------------------------|--------------------|-----------------------------------------------------------------------------------------------|
|**mem0**          |Working memory, default landing for AI-inferred facts about Colin|3y TTL (§7.4)       |Cheap to write, designed to expire. ~90% of "Gideon learned a thing" lands here.               |
|**gideon-vault**  |Consolidated memory, promoted from mem0                          |5y                  |Structured markdown notes, human-readable, git-mirrored via Forgejo                            |
|**Postgres S2/S3**|Structured pipeline output                                       |Per-table TTL (§7.4)|Receipts, messages, biometric_*, calendar_events. Pipelines write; Gideon doesn't "learn" here.|

**Retrieval order at query time: `gideon-vault` → `mem0` → `Postgres` (authoritative → recent context → raw rows).**

**Promotion pipeline (mem0 → gideon-vault):**

Nightly n8n workflow. Promotes an mem0 entry when ANY of:

- Reference count ≥3 (entry surfaced in 3+ separate LLM conversations)
- Explicit `permanent` tag (Gideon flagged it during creation, or Colin tagged it on review)
- Category ∈ `{medical, family, long-term-preference, security-event}` — long-lived classes by default

Promoted target: `gideon-vault/Knowledge about Colin/<topic>.md`. Original mem0 entry gets a backlink; its TTL becomes irrelevant (vault is authoritative).

**Graph linking and naming discipline:**

- Every `gideon-vault` write embeds `[[wikilinks]]` to related notes
- Hierarchical paths required: `People/`, `Topics/`, `Events/`, `Decisions/`, `Knowledge about Colin/`
- **Stub notes permitted** (note exists with backlinks but no body content); auto-delete at 90d untouched
- **No renames.** Deprecation pattern: redirect-stub — `OldName.md` containing only `→ [[NewName]]`. Preserves backlinks, no broken graph
- **No cross-vault wikilinks.** `gideon-vault` cannot link to `colin-vault` content (wouldn't resolve in either vault's graph view). Reference colin-vault content as plain text path strings only.

**Hygiene cadence — NO daily scan (locked design choice, not omission):**

|Cadence       |What happens                                                                                                                                                                   |Tier          |
|--------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|--------------|
|**Write-time**|MCP wrapper validates casing, follows redirect-stubs, checks hierarchy. ~10ms per write.                                                                                       |Tier A auto   |
|**Weekly**    |n8n Sunday 7am digest surfaces consolidation candidates, aging stubs, conflicts, orphan stubs >30d, colin-vault writes by Gideon. Posts to existing `gideon-digest` ntfy topic.|Tier B propose|
|**Monthly**   |Structural audit: cluster isolation, hub overload (>50 backlinks), naming drift. File at `gideon-vault/Audits/YYYY-MM-vault-audit.md`. Top-3 findings to `gideon-digest`.      |Tier B propose|

**Two-tier digest output (Sunday 7am):**

1. **ntfy push** to `gideon-digest` — top section only, mobile-readable, <10 lines: review queue (promotions, orphans, colin-vault writes, conflicts)
1. **Full file** at `gideon-vault/Digests/YYYY-Www.md` — permanent, git-mirrored. Tap-through from the push if details wanted.

**Tier mapping (§6 governance):**

- **Tier A (auto-fix, no approval):** write-time validation, redirect-stub following, mem0→vault promotion when criteria met, stub aging cleanup
- **Tier B (propose via weekly digest, Colin approves on review):** duplicate consolidation, hub splits, mem0 entry rewrites, hierarchy reorganization
- **Tier C (always escalate immediately):** bulk note deletion, mem0 wipe, vault import/export, schema-level changes to `Knowledge about Colin/`

**Compute pin (HARD rule):**

All memory-subsystem reasoning runs **exclusively on local Qwen3-14B via Ollama** (Fixer agent). NO LiteLLM cloud-escalation path for memory operations, regardless of complexity. Ambiguous Tier B cases surface to Colin via weekly digest — never to Sonnet. Rationale: memory contains aggregated insights derived from S2/S3 rows; cloud-escalating memory operations would defeat the §7.2 routing pin.

**Engagement floor (the black-box safeguard):**

If Colin doesn't open the weekly digest 3 consecutive weeks → `gideon-alerts` Tier 2 ntfy: *"You've stopped reading the memory digest — the pipeline is now a black box."* Acknowledging the alert silences it for 4 weeks. Ignoring it disables auto-promotion (mem0 stops graduating to vault) until Colin re-engages by opening a digest. Rationale: an unsupervised auto-promotion pipeline becomes an unverifiable knowledge base.

**Cross-references:**

- §7.4 retention table: mem0 (3y) and the S4-reserved zone (`Vault/AI-Shared/`, dormant, no auto-purge) rows
- §7.2 routing: memory-related LLM calls pin to local Qwen3-14B
- §6.1 notification topology: weekly digest extends existing `gideon-digest` topic, no new stream

### 6.4 Personal finance manager (Firefly III) (locked May 14, 2026)

*Phase 4 component. Layered on top of the receipt-workflow pipeline (Phase D of receipt-workflow-playbook.md). The receipts table remains canonical for events; Firefly is the bookkeeping layer with accounts, balances, budgets, bills, forecasting, and a manual-edit UI.*

**Why Firefly III specifically.** The receipt pipeline answers "what happened" — a transaction log with categorization and Metabase dashboards. It cannot answer "what's my balance," "am I over budget," "what's my net worth," or "what will my checking look like Dec 31" because it has no concept of accounts-as-running-balances. Firefly III adds the double-entry bookkeeping layer that makes those questions answerable, plus a click-around UI for manual reconciliation that Metabase (read-only BI) cannot provide.

**Cuts (do not re-pitch):** Maybe Finance (repo archived 2025, dead), Actual Budget (envelope-only, too narrow), GnuCash/Beancount (desktop or plain-text, wrong shape).

**Components:**

- **firefly-iii** (Docker on Gideon_AI) — `firefly.thecol.in` behind CF Access. ~500MB RAM. UI for accounts/transactions/budgets/bills/piggy banks/rules.
- **firefly-postgres** — dedicated Postgres DB (separate container or separate DB in shared instance; decide at build).
- **firefly-importer** — Firefly III Data Importer companion for CSV bank-export ingestion.
- **mcp-firefly.thecol.in** — Cloudflare Worker wrapping fabianonetto/mcp-server-firefly-iii (66 tools, 100% API coverage). Scopes: `firefly:read`, `firefly:write` — both governed by §7.10 per-call egress auth.
- **n8n sync workflow** — one-way `receipts` → Firefly via API. Triggered on receipts-table inserts.

**Data flow:**

```
Receipts pipeline → receipts table (canonical) → n8n one-way sync →
Firefly III → accounts with running balances + budgets + bills + forecasts →
├── Firefly UI (manual edit/tag/reconcile)
└── ai.thecol.in via mcp-firefly (Claude natural language, §7.10 per-call grant)
```

Receipts-table edits don't propagate to Firefly except via re-sync. Firefly edits don't propagate back to receipts (Firefly opinions are bookkeeping opinions, not corrections of source events). Manual entries (cash, splits) go directly into the Firefly UI and have no receipts-table counterpart.

**Governance (extends §7).** Firefly Postgres DB classified **S3** alongside receipts/transactions tables per §7.1. LiteLLM routes all queries to local Qwen3-14B per §7.2. LUKS at rest. restic encrypted backups. Indefinite retention (tax/audit). mcp-firefly inherits §7.10 per-call egress + §7.11 quarterly check-in.

**Self-healing position.** Tier 2 service per §6.5. Firefly down → cannot interact with the bookkeeping UI, but the receipts pipeline continues independently (no shared failure path). Restart container, retry. No deterministic fast-path needed.

**Build cost:** ~8h within Phase 4.

### 6.6 Food / nutrition capture (locked May 2026)

*Phase 5 component. Tightly coupled to Phase 5 biometrics + Phase 4 receipts/Postgres. Four input paths producing a unified `food_log` table; full spec in `nutrition-integration-playbook.md`.*

**Why now.** BP diagnosis (May 2026) elevated nutrition tracking from "nice-to-have" to clinical relevance. Sodium is the highest-leverage variable for BP that the rest of the stack misses; without food logging, the hypertension addendum is half-blind.

**Cuts (do not re-pitch):** Cloud-only photo nutrition APIs (LogMeal, Bitesnap, Foodvisor) — S2 data + cloud LLM hop violates §7.2; Cronometer Premium without HC writeback — defeats the local-first goal; MyFitnessPal — same.

**Components:**

- **OpenFoodFacts self-host mirror** on coliNAS — packaged food database (~2.4M products, ~40GB, free, open). Weekly refresh.
- **USDA FoodData Central mirror** on coliNAS — generic ingredients (~9000 foundational + 380k branded, ~2GB). Quarterly refresh.
- **Nutritionix API** (cloud, free tier sufficient at typical volume) — chain restaurants only. Queries are food names, **not user data** — does not violate §7. Logged in `mcp_audit` for visibility.
- **`food_log` Postgres table** (S2) — one row per eating event with composition, source path, confidence band.
- **`food_cache`** (S0) — lookup cache, not personal data.
- **`food_clarification`** (S2) — multi-turn clarification dialogs for paths B/D.
- **n8n routing workflows** — detect input type (Mealie/barcode/label/receipt/photo) and dispatch.
- **Open WebUI clarification flow** — 3-question cap, runs on local Qwen3-14B (S2 pinned per §7.2).
- **Mealie integration** — recipes carry pre-computed nutrition per serving; cook-time logging path is highest-accuracy.
- **Qwen-VL** (Phase 2 stretch) — only required for the prepared-dish-photo path; barcode/label/receipt paths work without it.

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

Food entries don't propagate back to receipts (receipts are the canonical event log). Receipt-derived food entries reference `receipt_id` for the join, but receipt edits don't auto-mutate food entries.

**Governance (extends §7).** `food_log` and `food_clarification` classified **S2** per §7.1. LiteLLM routes to local Qwen3-14B per §7.2. mcp-biometrics extended with nutrition tools, inherits §7.10 egress auth + §7.11 quarterly check-in. **Nutrition database lookups (OpenFoodFacts / USDA / Nutritionix) are NOT S2/S3 egress** — queries are food names, not user data. Allowed without per-call grant. Logged in `mcp_audit` for visibility.

**Self-healing position.** Tier 3 service per §6.5. Pipeline down → food entries queue locally on phone (HA Companion fallback to Obsidian note → catch-up sync on restore). Restart container, retry sync. No deterministic fast-path needed.

**Build cost:** ~14–18h within Phase 5 (skipping photo+VLM Path D; +4h if VLM stretch ships). Critical-path subset (Mealie + barcode/label only) = ~7–9h.

### MCP (Model Context Protocol) coverage

Hosted via Cloudflare Workers MCP gateway, single OAuth boundary via Cloudflare Access. **Sensitive scope discipline per §7.3.**

**Tier 1 — Off-the-shelf, configure only:**

- niavasha/plex-mcp-server — bundled Plex + Sonarr + Radarr + Trakt
- HA native MCP (built-in 2025.2+) for runtime control
- homeassistant-ai/ha-mcp for config-as-code (run alongside native — they complement)
- schwarztim/bambu-mcp — 25 tools, MQTT+FTPS+X.509
- cyanheads/obsidian-mcp-server — read/write/search vault
- Anthropic official: GitHub, Cloudflare, Filesystem
- BlenderMCP (Mac-side)
- aplaceforallmystuff/mcp-arr — adopted instead of building Sonarr/Radarr/Lidarr/Prowlarr custom wrappers

**Tier 2 — Build as Cloudflare Workers wrappers (~30-60 LOC each):**

- Media: Lidarr (custom features beyond mcp-arr), Bazarr, Mylar3, Overseerr, Jellyseerr, Tautulli, Streamystats, SABnzbd, qBittorrent, Tdarr, Kavita, Calibre, Tube Archivist
- Library curation: Kometa, Maintainerr, Janitorr, Notifiarr, Unpackerr, Decluttarr, Watchstate
- Productivity: Paperless-ngx, Mealie, Linkding, Miniflux, Readeck, ArchiveBox, Seafile, Immich
- Smart home / 3D: Spoolman, OctoEverywhere
- Network/observability/infrastructure: AdGuard Home, Crowdsec, Uptime Kuma, Beszel, Scrutiny, Docker control (via socket-proxy), Restic, n8n, Diun (read-only), Tailscale, ntfy
- **Sensitive-domain wrappers (per playbooks):** mcp-receipts, mcp-messages, mcp-biometrics (extended with the §6.6 nutrition/`food_*` tools), mcp-calendar (when added), mcp-media-history (when added)
- **Obsidian vault:** `cyanheads/obsidian-mcp-server` — the canonical full-vault wrapper, read/write, emits `x-data-class: S4`. Used by local Qwen3-14B and Anthropic.
- **S4-reserved zone:** `Vault/AI-Shared/` is a dormant reserved partition for a possible future third model (§7.1/§7.2). Its `mcp-obsidian-shared` wrapper is **not built** — a deployed MCP reachable by nothing is pure attack surface. It gets built only when a third model is greenlit and its access parameters are defined.
- Image-to-3D: Tripo3D API wrapper (Phase 6+, after main build)

**Tier 3 — Intentionally NOT built:**

- **Vaultwarden** — passwords NEVER in AI context (locked, non-negotiable)
- Recyclarr — disabled in favor of Notifiarr
- All GUI-only tools — Bambu Studio, OrcaSlicer, Stirling-PDF, IINA, Handbrake, LibreOffice, interactive Blender, Posterizarr, Wizarr, cbr2cbz

### AI brain architecture

**Hybrid: cloud quality + local privacy + always-local embeddings + domain-aware routing**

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

- **bge-m3 embeddings** always local (privacy floor — embeddings never leave the homelab)
- **Reviewer agent uses Haiku 4.5** (cheaper than Sonnet at this volume, indistinguishable for repair review). Sonnet 4.6 reserved for final escalation review of Tier B fixes.
- **Fixer agent uses Qwen3-14B Q4** (~9GB), not 32B (won't fit on 890M shared VRAM with headroom for embeddings)
- **Domain-aware routing** (§7.2): Any query whose retrieved context includes rows from sensitive Postgres tables stays on local Qwen3-14B; never escalates to Anthropic API regardless of complexity

-----

## 7. Data governance and privacy policy

*New section, May 2026. Closes the gap exposed by the "risks of unified AI brains" review: even with Vaultwarden fenced off and bge-m3 embeddings local, retrieved row content from sensitive Postgres tables could be exfiltrated to cloud LLMs through normal LiteLLM routing. This section is the central policy that the receipt, messaging, biometrics, and nutrition playbooks reference.*

### 7.1 Sensitive data domain classification

Every Postgres table and Paperless-ngx tag falls into one of four classes:

|Class                                    |Examples                                                                                                               |Routing                                                        |Default scope on work laptop            |Default retention                                        |
|-----------------------------------------|-----------------------------------------------------------------------------------------------------------------------|---------------------------------------------------------------|----------------------------------------|---------------------------------------------------------|
|**S1 — Credential**                      |Vaultwarden DB, API keys in `.env`                                                                                     |NEVER in AI context (Tier 3)                                   |Never accessible                        |N/A — managed externally                                 |
|**S2 — Sensitive personal**              |`messages`, `message_attachments`, `biometric_*`, `food_log`, `food_clarification`, `calendar_events`, future `medical_*`, `legal_*`|Local-only LiteLLM (no cloud escalation)                       |Default-deny via scope                  |Per-table TTL; see §7.4                                  |
|**S3 — Sensitive financial / behavioral**|`receipts`, `transactions`, `bp_readings`, `medication_log`, `media_history` (Plex/Tautulli watch history), Paperless-ngx tags `tax`, `medical`, `legal`|Local-only LiteLLM                                             |Default-deny via scope                  |Indefinite (tax/audit) for receipts; 5y for media_history|
|**S4 — General**                         |Media library metadata, *arr databases, public Linkding bookmarks, Mealie recipes, `food_cache` + public food-DB mirrors, system logs|Cloud-eligible (currently: Anthropic + local)                  |Available to work laptop with base scope|Indefinite                                               |
|**S4-reserved — restricted-model zone**  |`Vault/AI-Shared/` Obsidian subtree. **Empty / dormant.** Reserved partition for a possible future third model.        |Gideon-internal only. NOT cloud-eligible — Anthropic excluded. |Available to work laptop with base scope|User-managed; no auto-purge                              |

**Rule:** when in doubt, classify higher (more sensitive). Demoting a class requires explicit edit to this section.

**Per-model access is explicit, not all-or-nothing (governance principle, locked May 2026).** Every model — local or cloud — is its own access-control subject. A model's reachable data is an explicitly enumerated list, not a tier it inherits by being "an AI." Today there are two consuming models and their lists differ: **local Qwen3-14B** reads S2/S3/S4 and the S4-reserved zone; **Anthropic (Claude API)** reads S4 only — no S2, no S3, and *not* the S4-reserved zone. Anthropic's S4 grant is itself a revisable decision, not a permanent entitlement — a future review may narrow it. The S4-reserved class is the first concrete instance of this principle: a partition whose access list is drawn per-consumer rather than assumed.

> **S4-reserved zone — what it is and why it's empty.** A prior design (May 2026, since revised) had an "S4-shared" class as an active scratchpad the cut Gemini model wrote to. Gemini is gone (see §7.2). Rather than delete the partition, it is **retained as dormant scaffolding**: `Vault/AI-Shared/` exists as a reserved folder convention and a data class, but **no model reads or writes it today** — not Anthropic, not local Qwen as a routine consumer. It is Gideon-private and cloud-excluded. If a third model is ever added, its access parameters get defined first, and *then* a deliberate, curated subset of information is copied into this zone for that model to operate on. The `mcp-obsidian-shared` wrapper is **not built now** — a deployed MCP reachable by nothing is pure attack surface; it gets built only when a third model is greenlit. What's preserved today is the design decision and the folder/class convention, at near-zero carrying cost.

### 7.2 LiteLLM domain-aware routing policy

Two active routing lanes (a third is structurally provisioned but unoccupied):

- **Local Ollama (Qwen3-14B)** — always eligible. Mandatory for any S2/S3-tainted conversation. Reaches all classes including the S4-reserved zone.
- **Anthropic API (Sonnet 4.6 / Haiku 4.5)** — eligible for **S4 only**. Blocked if a conversation has touched S2, S3, or the S4-reserved zone.

> **Gemini cut May 2026.** Routing was previously three-lane (local / Anthropic / Gemini). Gemini was carried since a May 4 decision but its only valued use case was shopping research — which is not a Gideon function (it's a browser-tab task, no integration). Cutting it removes a Google data-path surface, an API key, a quota to watch, and a maintenance burden. The routing architecture stays **extensible** — LiteLLM config is structured so a third model can slot into the provisioned-but-empty lane later without a rebuild — but there is no Gemini-specific code and no model occupying that slot now. The S4-reserved data class + `Vault/AI-Shared/` zone (§7.1) is the data-access half of that same provisioning: a partition kept ready for a future restricted-access model. *Principle: adding a model to routing is cheap; giving it scoped data access is the expensive part — a separate access-control surface with its own scope, classifier dimension, and §7 governance reasoning. Keep the bar high before any future third-model proposal.*

Locked rules:

1. **S2/S3 stays local.** Any LLM call whose retrieved context includes rows from S2 or S3 tables stays on Qwen3-14B (Gideon_AI, or Gideon_Beast's 14B-class when awake). Never escalates to Anthropic regardless of complexity.
1. **Anthropic sees S4 only.** The Anthropic provider's `pre_call_hook` rejects with HTTP 403 (`anthropic_blocked_restricted_context`) if any prior tool result carries `x-data-class` of `S2`, `S3`, or `S4-reserved`.
1. **S4-reserved is off-limits to all current routing.** The `Vault/AI-Shared/` zone is dormant (§7.1). No active lane reads or writes it. When a third model is added, this rule is replaced with that model's explicit access definition.

Implementation:

- Each MCP wrapper for an S2/S3 domain emits `x-data-class: S2` or `S3` on every tool result. The full-vault `cyanheads/obsidian-mcp-server` emits `x-data-class: S4`.
- LiteLLM router pre-routing hook inspects the chat completion request and pins providers per the rules above. Pinning is sticky for the rest of the conversation — once tainted, always pinned.
- Log every routing decision to `mcp_audit` Postgres table: timestamp, conversation ID, tool calls made, data class, model selected, why
- Hard fail (return 403 to client) if a downstream caller tries to bypass the rule by passing context manually

What this means in practice:

- "Summarize my Sarah Chen WhatsApp thread" → Qwen3-14B locally. Slower, less polished, but no row content leaves the homelab
- "What's the capital of France?" → Anthropic-eligible (S4)
- "Cross-reference that espresso machine against my recent kitchen receipts" → Anthropic blocked (S3 taint); routes to Qwen3-14B locally.
- Self-healing Reviewer agent (Haiku 4.5) → only sees alerts + logs + past notes (S4). Allowed to use Anthropic. Never touches S2/S3.

The honest tradeoff: complex queries on sensitive data will be lower quality (Qwen3-14B vs Sonnet). That's the price of the privacy floor. Better to know the brain is dumber on those queries than to silently exfiltrate row content to the cloud.

### 7.3 Sensitive scope matrix

Every MCP wrapper for an S2/S3 domain enforces a scope claim in the Cloudflare Access JWT. Default-deny for all access paths except where the scope is explicitly issued.

|Wrapper                               |Scope claim required|Personal Tailnet device|Personal device via CF Access|Work laptop via CF Access               |
|--------------------------------------|--------------------|-----------------------|-----------------------------|----------------------------------------|
|`mcp-receipts.thecol.in`              |`receipts:read`     |✅ Auto                 |✅ Auto                       |❌ Default-deny (case-by-case grant only)|
|`mcp-messages.thecol.in`              |`messages:read`     |✅ Auto                 |✅ Auto                       |❌ Default-deny                          |
|`mcp-biometrics.thecol.in`            |`biometrics:read` (+ `medical:read` for BP/med/nutrition-BP tools, §7.10)|✅ Auto                 |✅ Auto                       |❌ Default-deny                          |
|`mcp-calendar.thecol.in` (future)     |`calendar:read`     |✅ Auto                 |✅ Auto                       |❌ Default-deny                          |
|`mcp-media-history.thecol.in` (future)|`media_history:read`|✅ Auto                 |✅ Auto                       |❌ Default-deny                          |
|All other Tier 1/2 MCPs               |base scope          |✅ Auto                 |✅ Auto                       |✅ Auto                                  |

**The rule:** Tailnet membership grants all sensitive scopes automatically because Tailnet devices are personal. CF Access from a personal device grants automatically because the auth was performed by you. CF Access from the work laptop grants only the base scope; sensitive scopes require an explicit per-session token issued from a Tailnet-verified device. There is no scenario where a screen-share on a work call surfaces an S2/S3 row from a sensitive MCP — the scope simply isn't there.

Implementation per wrapper:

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

Scope issuance (Tailnet device → upgrade JWT):

- A small helper service at `scope-grant.thecol.in` (Tailnet-only) signs short-lived (1h) scope upgrades
- You hit it from your phone before a work-laptop session if you genuinely need messages/receipts there
- The upgrade is recorded in `mcp_audit` for review
- No way to grant from the work laptop itself — that's the whole point

### 7.4 Retention policy with TTL defaults

Every S2/S3 table has an opinionated TTL with conservative defaults. Records past TTL are auto-purged unless tagged `keep`. The TTL is a floor, not a ceiling — manual `keep` tagging is one column away.

|Domain              |Table                                                      |Default TTL                                                                                     |Notes                                                                                                                                                                                               |
|--------------------|-----------------------------------------------------------|------------------------------------------------------------------------------------------------|----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
|Messaging           |`messages`                                                 |Indefinite by default; opt-in per-room TTL of 90/365 days for marked rooms                      |A `room_retention_policy` table maps `matrix_room_id` → TTL. Nightly cron purges expired                                                                                                            |
|Messaging           |`message_attachments` (images, files)                      |Inherits from parent message                                                                    |                                                                                                                                                                                                    |
|Messaging           |`message_attachments` (voice transcripts)                  |**2 years**                                                                                     |Whisper transcripts of voice notes auto-purge after 24 months unless `keep=true`. The original .ogg files purged at the same time                                                                   |
|Biometrics          |`biometric_timeseries` (HR sample-level)                   |**2 years**                                                                                     |Raw timeseries balloons over time; daily aggregates carry the long-term value                                                                                                                       |
|Biometrics          |`biometric_daily`                                          |Indefinite                                                                                      |Small data, valuable for multi-year trends                                                                                                                                                          |
|Biometrics          |`biometric_workouts`, `biometric_sleep`                    |Indefinite                                                                                      |Session-level, modest volume                                                                                                                                                                        |
|Health (medical)    |`bp_readings`, `medication_log`                            |Indefinite                                                                                      |Clinical record — keep all (S3, §7.3 medical scope)                                                                                                                                                 |
|Nutrition           |`food_log`                                                 |Indefinite                                                                                      |Small data, long-term trend value (S2). `food_clarification` purges 90d after completion; `food_cache` is S0, refresh-on-stale                                                                       |
|Receipts            |`receipts`, `transactions`                                 |Indefinite                                                                                      |Tax/audit need. Apply scope strictness (§7.3) instead of expiry                                                                                                                                     |
|Receipts            |Email-derived receipts containing message bodies           |Indefinite for receipt rows; **5 years** for full email body cached in `email_raw_cache` if used|Most pipelines parse and discard; if you cache raw email for re-parsing, that cache expires                                                                                                         |
|AI brain            |mem0 entries                                               |**3 years**, with per-entry override                                                            |mem0 accumulates conversation context indefinitely by default. Overriding with TTL prevents 2030-you having 2025-conversation context surfaced unintentionally                                      |
|Self-healing        |Obsidian Self-Healing Log                                  |**5 years**                                                                                     |Long enough for pattern analysis, short enough not to hoard                                                                                                                                         |
|MCP audit           |`mcp_audit`                                                |**2 years**                                                                                     |Scope grants, routing decisions, tool calls. Compliance-style trail                                                                                                                                 |
|Voice notes (others)|`message_attachments.transcript` from incoming voice notes |**2 years**, same as outgoing                                                                   |When friends/family send voice notes, you're transcribing them. Apply the same TTL out of fairness even though they don't see this DB                                                               |
|S4-reserved zone    |`Vault/AI-Shared/` — restricted-model reserved partition    |**No auto-purge — user-managed**                                                                |**Currently empty / dormant** (§7.1). Reserved `Vault/AI-Shared/` Obsidian subtree for a possible future third model. No model reads or writes it today. When populated, contents are versioned in Forgejo via Obsidian Git; weekly digest reports growth once active.|

**Implementation:**

- Each table that has a TTL gets a `created_at` index and a `keep` boolean column (default false)
- Nightly n8n workflow runs purge SQL per table; logs deletion counts to `retention_audit` table
- Notification on Tier 3 (weekly digest) summarizing rows purged per domain — silence is how you miss broken retention
- Right-to-delete procedures (per playbooks) use the same SQL primitives

**Default conservatism:** TTLs err on the long side because data loss is irreversible and tagging `keep` is cheap. If something feels too aggressive, lengthen it. If something feels too long after a year of operation, shorten it then.

### 7.5 The colin@thecol.in identity is the perimeter

Honest reckoning: every protection above assumes `colin@thecol.in` itself is not compromised. Tailnet membership, CF Access SSO, scope upgrades, MCP auth, Postgres credentials in Vaultwarden — they all key off this single identity. If an attacker has `colin@thecol.in`, they get S1 through S4 in one query.

**Auth model (locked May 2026 — no hardware token; software-only stack):**

The 2FA strategy is layered to compensate for the absence of FIDO2 hardware:

1. **Vaultwarden as passkey provider (FIDO2/WebAuthn for any site that supports it).** Vaultwarden 2024.6+ stores passkeys; access them via Bitwarden browser extension on the M1 Mac and Bitwarden mobile on Pixel. **Sites that support passkeys (Google, Cloudflare, GitHub, Microsoft, AWS, Anthropic Console, etc.) get phishing-resistant FIDO2 via Vaultwarden — not TOTP.** This is the single most important hardening choice in the no-hardware-key model.
1. **Authy TOTP** for sites that don't support passkeys, including Vaultwarden's own 2FA (chicken-and-egg).
1. **Email magic link** (CF Access) as a tertiary fallback — never as primary.
1. **Recovery codes** printed for every service that issues them.

**The Authy-specific posture:**

- Authy backup password: 40-char random passphrase, never reused, printed-only
- Authy Multi-Device disabled (reduces account-takeover surface)
- Pixel-only; no second installed device
- Backup phone (older Pixel, kept at home, charged but offline) seeded with same Authy account as a recovery vector
- Authy was breached in July 2024 (33M phone numbers exposed) — operate accordingly: if your phone number is reused as a 2FA channel anywhere else (it should not be), rotate it

**Vaultwarden master is now the single weakest link — protect it accordingly:**

- Master password: 6+ word diceware passphrase, never typed on the work laptop, never stored anywhere outside your head + sealed paper copy in physical safe
- Vaultwarden argon2id: `memory=512MB, iterations=4, parallelism=2` (well above default; raises GPU-attack cost on a captured backup)
- 2FA on Vaultwarden = Authy TOTP (forced)
- Vaultwarden vault export taken monthly, encrypted with separate passphrase, written to `/mnt/storage/backups/vaultwarden-export/` and replicated to B2 via Restic

**Recovery floor (this is the real safety net — no hardware key to fall back on):**

- Recovery codes for every service printed and stored physically
- All recovery codes + Vaultwarden master + Authy backup password + Restic key + n8n encryption key combined into a single recovery bundle, **Shamir-split 2-of-3** via `ssss-split -t 2 -n 3`:
  - Share 1: fireproof safe at home
  - Share 2: sealed envelope with trusted family member out of state
  - Share 3: bank safe deposit box
- `~/homelab/RECOVERY.md` documents the scheme but is *not* the canonical source; the paper is

**Other identity-perimeter hardening:**

- **Domain registrar lock** on Cloudflare Registrar (5–7 day delay on transfers)
- **DNSSEC enabled** at the registrar
- **CAA records** pinning Let's Encrypt to your account ID with `accounturi=`
- **Cloudflare account-level FIDO2 via Vaultwarden passkey** (CF supports passkeys natively as of 2025)
- **CF Audit Logs exported to R2** (immutable trail) with object lock
- Cloudflare Access session expiry: 12h for sensitive scopes, 7d for base scope
- Personal phone Tailscale install uses biometric unlock for the Tailscale app
- **Tailnet Lock enabled** (signing nodes: Gideon_AI + Gideon_Beast; disablement secrets printed and Shamir-split with the recovery bundle above)
- **Tailscale Device Approval** mutually exclusive with Tailnet Lock — pick Tailnet Lock for cryptographic guarantees (locked decision)
- **Tailscale audit-log webhook → ntfy** so device-add events alert immediately
- **Quarterly identity audit:** review CF Access logs, Tailnet device list, mcp_audit table for the previous 90 days. Look for unfamiliar devices, scope grants you didn't make, MCP calls during travel hours
- **Email account (`colin@thecol.in` on Google Workspace):** Advanced Protection Program enrolled; passkey via Vaultwarden as 2FA; SMS recovery disabled globally

**The panic button:** `~/homelab/scripts/lockdown.sh` (touchable from any Tailnet device) does, in this order:

1. Sets a flag file `~/homelab/.lockdown` (and a Cloudflare KV `LOCKDOWN_KV=true`) that every MCP wrapper checks on every request and returns 503 when present
1. Revokes all current CF Access sessions via Cloudflare API
1. Pauses LiteLLM (returns 503 to all clients)
1. Pauses all n8n workflows (sets executions paused)
1. Pauses Synapse + bridges to stop new message ingestion (per messaging playbook)
1. Sends Tier 1 ntfy alert with timestamp
1. Logs the event to `mcp_audit` and Obsidian

**Hardlock mode** (separate flag, more aggressive): `lockdown.sh --hardlock` additionally issues `systemctl poweroff` to Gideon_AI and `wol-shutdown` to Gideon_Beast. The UPS holds line power so the system stays off until manually rebooted. This replaces the deferred Kasa smart-plug requirement for the "kill the whole homelab while abroad" use case.

**Lockdown trigger card** for travel: a printed card with a hex code → hits a Cloudflare Worker (no auth required, single-use HMAC-validated code) → sets `LOCKDOWN_KV=true` and `HARDLOCK=true`. No phone, no app, no traceable session. Rotate the code per trip; record one-time codes in the recovery bundle.

Recovery is manual — flip the flag back, regenerate compromised credentials, audit the lockdown window. Optimized for "I think something's wrong, freeze everything *now*."

### 7.6 Build-phase trust model for Claude Code

**Implementation lives in:** `build-kit-playbook.md` (companion playbook in this project — same pattern as receipt/messaging/biometrics playbooks). All file contents, install walkthrough, daily usage, failure modes, and revocation procedure are there. This section is the architectural overview.

**The problem:** Claude Code is the primary executor of the build (per §12 time accounting — ~80 hours of Claude-time vs ~17 hours of you-time). Without elevated privileges, every Compose deployment, systemd unit install, and config write requires Colin to type a password — defeating the point of having Claude Code do the build at all. With *blanket* sudo, prompt injection from a malicious README, npm postinstall, or pulled Docker image becomes a host-level compromise vector during exactly the window when supply-chain risk is highest.

**The model:** allowlisted sudo with dual-model review of every command outside the auto-approve set, granted at the start of a build phase and rescinded by file deletion at that phase's end (per §12.2 — not once for the whole build). Identical pattern to the §6.5 self-healing layer (Tier A/B/C + Fixer/Reviewer cross-family review), applied to build-time execution.

**Components (installed in Phase 1):**

1. **Dedicated `claude` Linux user** (uid 1001), member of `docker` group, SSH key-only auth from Claude Code's session, no password login. Working directory `/opt/homelab/`.
1. **Sudoers allowlist** at `/etc/sudoers.d/claude-build` — covers Docker, systemctl, apt-get, scoped writes to `/etc/caddy/`, `/etc/systemd/system/`, `/etc/falco/rules.d/`, `/opt/homelab/*` chown/chmod, NFS mount/unmount, snapraid commands, smartctl, Caddy reload, Restic/Kopia. NOPASSWD because reviewer + auditd handle the friction-vs-safety tradeoff.
1. **Hard denials within the same sudoers file** — `cryptsetup`, `iptables`/`ufw`, `useradd`/`usermod`/`passwd`, `cryptsetup`, `dd`, `mkfs.*`, `parted`, anything touching `/etc/sudoers*` itself, anything touching `/etc/ssh/sshd_config*`, `tailscale lock *`. These require Colin's password regardless of build phase.
1. **Build reviewer** at `/usr/local/bin/claude-build-reviewer` — three tiers of sudo command handling:
- **Tier A** (auto-approve, no LLM): read-only and idempotent commands — `docker ps`, `journalctl`, `systemctl status`, `smartctl -a`, etc. Logged but not reviewed.
- **Tier B** (LLM cross-family review): everything else inside the allowlist. Local Fixer (Qwen3-14B) drafts a decision; cloud Reviewer (Haiku 4.5) evaluates from a different model family. Both APPROVE → execute. Either REJECT → block. Disagreement or ambiguity → escalate.
- **Tier C** (always escalate, skip LLM): commands matching dangerous patterns even when within the allowlist — `rm -rf /[a-z]`, `chmod -R 777`, piped curl-to-bash, `docker run --privileged`, anything touching `/etc/sudoers` or `/etc/shadow`. Goes straight to Colin via ntfy + blocking terminal prompt.
1. **`claude-sudo` wrapper** at `/usr/local/bin/claude-sudo` — Claude Code calls `claude-sudo <cmd>` instead of bare `sudo <cmd>`. Routes through the reviewer. Convention enforced via the build prompt; bare sudo also works (sudoers permits it) but bypasses the reviewer (still caught by auditd).
1. **Plan reviewer** at `/usr/local/bin/claude-plan-review` — fires at phase boundaries and on significant architectural decisions, not on individual commands. Catches the failure mode where individually-reasonable commands add up to a regression (deploying a service without CF Access, pulling unpinned `:latest` tags, plaintext secrets in env vars, opening a port that should be Tailscale-only). Same dual-model cross-family review.
1. **auditd rules** at `/etc/audit/rules.d/claude-build.rules` — every sudo invocation by uid 1001 logged with full command + cwd + euid trace. Watches `/etc/sudoers.d/claude-build` for tampering (would alert if Claude or anyone else tried to widen its own privileges). Watches `/etc/cron.*`, `/etc/profile.d/`, `/etc/ld.so.preload`, `/usr/local/bin/` for suspicious persistence-vector writes.
1. **systemd path watcher** (`claude-sudoers-watch.path`) — fires Tier 1 ntfy alert if the sudoers file is modified. Defense-in-depth atop auditd.

**Failure modes and their handling:**

|Failure                                                         |Behavior                                                                                                                                                                                          |
|----------------------------------------------------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
|LiteLLM unreachable (Phase 2 AI brain not yet deployed, or LiteLLM down)|Reviewer escalates every Tier B to Colin. Safe default — never silent auto-approve when review is offline.                                                                                        |
|Claude attempts a Tier C command (matches dangerous pattern)    |Blocking terminal prompt + ntfy. Colin types `approve` or anything else (rejection).                                                                                                              |
|Fixer and Reviewer disagree                                     |Escalate to Colin. Cross-family disagreement is the signal that the decision is non-trivial.                                                                                                      |
|Lockdown flag (`~/homelab/.lockdown` from §7.5) is set          |All sudo refused unconditionally. Colin must clear the flag manually.                                                                                                                             |
|Network down (no LiteLLM, no ntfy)                              |Reviewer escalates → terminal prompt → Colin must be at the machine to approve. Build blocks until network or Colin returns.                                                                      |
|Compromised Claude Code session attempts to widen sudoers       |auditd rule + systemd path watcher fire ntfy Tier 1. Colin sees the alert. The compromised session can't actually edit the sudoers file because `/etc/sudoers.d/claude-build` is in the deny-list.|

**Revocation at the end of each build phase (per §12.2 — the kit is granted per phase, not once for the whole build):**

```bash
sudo revoke-claude-sudo
```

The script:

1. Backs up the sudoers file to `/root/claude-build.sudoers.revoked.<timestamp>` (so a future maintenance window can re-instate)
1. Deletes `/etc/sudoers.d/claude-build`
1. Validates sudoers integrity with `visudo -c`
1. Verifies `sudo -l -U claude` returns "is not allowed to run sudo"
1. Logs the revocation
1. Sends confirmation ntfy
1. Reminds Colin to rotate his own sudo password and any API keys Claude touched

The `claude` user persists. Reviewer scripts persist (useful for future build/maintenance windows). Only the elevated privileges are revoked.

**What stays Colin-only even during the build window** (per the deny-list above, but worth restating in prose):

- LUKS / disk encryption (initial setup and any rekey)
- Firewall base policy (ufw enable, default deny rules — once set, Caddy and Crowdsec edit allow-rules through their own configs which Claude can write to)
- User and group management
- SSH daemon configuration
- Tailnet Lock signing key generation and disablement secret recording
- Vaultwarden master password / Authy enrollment ceremonies
- Cloudflare account UI (Workers and Access policies are deployable via Wrangler with Claude Code's API token, but the *account* itself is yours)
- coliNAS UGOS UI (Claude only touches NFS mounts and Docker on coliNAS via SSH-with-sudoers, never UGOS web UI)
- Final approval for Maintainerr/Janitorr exit from dry-run, expansion of self-healing Tier A allowlist, and any LiteLLM routing rule change

This is maybe 5-7 specific operations across the whole build. Everything else fits the allowlist + reviewer pattern.

### 7.7 Privacy/anonymity scope (locked May 2026)

The §7 governance and §7.5 perimeter protect *all* personal data on Gideon at rest, regardless of source. But the *operational* privacy/anonymity bar — the threat model that drives tool selection and network routing — applies to a specific, bounded zone. Outside this zone, convenience-prioritized choices are accepted as the cost of a working stack with a normal life.

**The protected zone (privacy/anonymity paramount):**

1. **The *arr stack as a logical zone** — Sonarr, Radarr, Radarr-4K, Lidarr, Prowlarr, Bazarr, all download clients (SABnzbd, qBittorrent), all indexer credentials, and the queries/logs they generate. The zone's *integrity* is protected (no persistent-identity peer protocols, no third-party telemetry of *arr activity, all credentials in Vaultwarden), but **network routing within the zone is selective** — see routing table below
1. **Peer-visible download traffic specifically** — the bytes that flow during P2P transfer where random strangers could see your IP. **This is what gets VPN-routed.** The fact of having an indexer account or Usenet provider is already an authenticated, paid relationship — VPN in front of those traffic types is theater (the counterparty already knows you). Per-peer exposure is the actual threat model
1. **On-prem personal data** — everything in the §7.1 classification (S1/S2/S3/S4) at rest on Gideon_AI / Gideon_Beast / coliNAS. Protected by LUKS, MCP scope enforcement, LiteLLM routing pin, Authy + Vaultwarden perimeter, Shamir-split recovery

**Network routing table (locked May 2026 — Interpretation C: protect peer-visible activity only):**

|Component                                                                               |Routing                                                                            |Why                                                                                                                                                                                                                                                                            |
|----------------------------------------------------------------------------------------|-----------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
|**qBittorrent** (BitTorrent peers)                                                      |**Proton VPN** (3-layer: GT6 VPN Fusion + qBit interface pin + n8n egress verifier)|Peer IPs visible to random strangers in swarm; this is the actual threat                                                                                                                                                                                                       |
|**SABnzbd** (Usenet → Newshosting)                                                      |**Proton VPN** (via GT6 VPN Fusion static-IP routing)                              |Newshosting already knows Colin via paid account, but VPN keeps ISP from seeing Usenet traffic patterns. Locked-in May 2026                                                                                                                                                    |
|**Sonarr / Radarr / Radarr-4K / Lidarr** (indexer queries via Prowlarr)                 |**Direct WAN**                                                                     |Indexers are authenticated paid accounts (NZBgeek, DrunkenSlug — they already know Colin). Routing through VPN risks indexer-account suspension (some private indexers flag VPN endpoints as credential-sharing signal); no anonymity gain since the relationship is identified|
|**Prowlarr** (indexer manager)                                                          |**Direct WAN**                                                                     |Same reasoning as the *arr instances above                                                                                                                                                                                                                                     |
|**Bazarr / Bazarr-4K** (subtitle services)                                              |**Direct WAN**                                                                     |OpenSubtitles etc. — public services, bounded scope                                                                                                                                                                                                                            |
|**Overseerr / Jellyseerr** (TMDB / TheTVDB metadata)                                    |**Direct WAN**                                                                     |Public metadata APIs used by every media server worldwide; innocuous                                                                                                                                                                                                           |
|**Tautulli, Tdarr, Notifiarr, Watchstate, Streamystats, Maintainerr, Janitorr, Pulsarr**|**Direct WAN**                                                                     |Internal observability/automation; talk to your own services and bounded third parties                                                                                                                                                                                         |
|**Plex Media Server** (Plex.tv sync, Plexamp)                                           |**Direct WAN**                                                                     |Outside protected zone per Tier 2 trade                                                                                                                                                                                                                                        |
|**Lidarr metadata calls** (MusicBrainz API)                                             |**Direct WAN**                                                                     |Public API, innocuous                                                                                                                                                                                                                                                          |
|**All other Docker services** (productivity, observability, AI brain, etc.)             |**Direct WAN**                                                                     |Outside protected zone or local-only                                                                                                                                                                                                                                           |

**The interpretation in plain English:** the *arr stack zone is *integrity-protected* (no peer-identity tools, no third-party telemetry leaks) but only the actual peer-visible download traffic gets VPN-routed. The metadata/indexer side runs direct because the counterparties already know Colin via paid accounts and routing them through Proton would risk indexer-account suspension without buying any anonymity.

**Outside the protected zone (convenience-acceptable trades):**

- **Plex.tv** — watch-history sync, Plex Pass features, telemetry. Accepted as paid-relationship trade for cross-device resume and Plexamp
- **YT Music + Google ecosystem** — listening history, behavioral correlation with Workspace/Pixel/Maps. Accepted as the cost of an integrated phone+streaming experience. The behavioral data Google collects from listening is bounded-scope (doesn't intersect S1/S2/S3 on-prem data)
- **Last.fm** — scrobbling unifies listening history for the AI taste-signal feed. Bounded-scope; doesn't touch *arr/downloads/on-prem zone
- **Cloudflare** — Tunnel, Access, Workers, R2, Registrar metadata. Accepted per §9
- **Tailscale (hosted control plane)** — device coordination metadata. Accepted with Tailnet Lock enabled per §7.5
- **Anthropic API** — only S4 (general) traffic per §7.2 routing pin; protected zone never escapes to cloud LLM
- **Pixel device + Health Connect** — accepted per biometrics playbook
- **Fitbit (colinist@gmail.com) + Omron Connect + Nutritionix** — Phase 5 cloud dependencies accepted per biometrics/nutrition playbooks; body data flows to Fitbit/Omron clouds by design (local Postgres is canonical), Nutritionix sees food names only. Monitored at network layer per §7.12.
- **GT6 router defaults** — convenience-prioritized; if ASUS cloud features become a problem, revisit
- **Browser hygiene on the M1 Mac / work laptop** — out of homelab scope; Colin's choice

**Why this scoping matters for tool selection:**

A new tool joining the *arr/downloads zone must clear three checks:

1. **No persistent peer-network identity** (rules out Soulseek/slskd, Tribler, etc.)
1. **VPN routing if it generates peer-visible traffic** (any new P2P or peer-to-peer-like protocol must be added to the GT6 VPN Fusion routing table + n8n egress verifier)
1. **No telemetry to third parties about *arr/download activity** (vet during install; if telemetry can't be disabled, don't deploy)

A new tool joining outside the protected zone gets normal evaluation — does it work, does it cost what it should, is the data exposure bounded to what the tool obviously needs.

**Locked exclusions:**

- **Soulseek / slskd / any P2P client with persistent username** — incompatible with the protected zone. The "rare music release" gap is the accepted trade for the anonymity floor. If a specific release is *only* on Soulseek and matters enough, manual acquisition outside the homelab via Tor Browser is Colin's call, not the homelab's
- **Any *arr-stack tool that phones home with library/query metadata** — vet during install; if a tool's telemetry can't be disabled, don't deploy it
- **Routing the *arr instances themselves through VPN** — explicitly NOT in scope. Indexers (especially private ones like DrunkenSlug) flag VPN endpoints as credential-sharing signal and may suspend accounts. The threat model that VPN solves (peer exposure) doesn't apply to authenticated indexer connections. Locked: don't add a "route Sonarr through Proton" expansion later without re-evaluating this section

### 7.8 Things this policy does not solve

Honest list of residual risks the project explicitly accepts:

- **Phishing of TOTP-only sites.** Sites that don't support passkeys are protected only by Authy TOTP, which is interceptable in real time by Evilginx-class attackers. Mitigation: prefer Vaultwarden-stored passkeys; never approve a TOTP push without verifying the URL.
- **Phone seizure = full 2FA compromise.** Authy is on the phone; the phone is the perimeter. Pre-travel: power off (cold boot defeats memory keys), passphrase only (no biometric), Vaultwarden signed out, Tailscale auto-connect disabled. Post-arrival: re-enable in this order: Tailscale → Vaultwarden → Authy access verified → routine.
- **Compelled authentication** at borders or under legal duress. The Authy + passphrase posture raises the bar but doesn't make compliance refusal practical at customs. The lockdown trigger card is the operational answer for "freeze everything before crossing."
- **Voice notes from third parties.** Whisper transcribes voice notes from people who did not consent to your homelab indexing them. The 2-year TTL is partial mitigation; speaker diarization to drop non-self segments is a future hardening (see §15).
- **Cross-domain inference attacks** (deriving relationship status from messages + biometrics + spending). The policy locks routing and scopes but cannot prevent *you* from running these queries. The AI is your tool — using it carefully is your job.
- **Cognitive offloading.** No technical mitigation. Awareness is the mitigation.
- **Supply chain in MCP servers, Ollama models, mautrix bridges, Bambu firmware, LiteLLM (already burned once in March 2026 — TeamPCP).** Each is a potential injection vector. Pin versions, sign with Cosign where possible, scan with Syft+Grype+OSV-Scanner nightly. The architectural mitigations (S2/S3 routing pin, RLS, capability-layer authoritative tier classification) are the real defense; scanners are detection, not prevention.
- **You yourself can paste S2/S3 content into a cloud LLM chat.** The §7.2 routing guardrails protect against MCP-mediated leaks but cannot stop you from copying a Postgres query result, a private message, or a receipt into a cloud model's prompt manually (Claude, or any model you open in a browser tab). Architectural mitigation: keep the cloud-eligible chat surface visually distinct (separate Open WebUI preset, different theme color) so escalating to it is a conscious act. Behavioral mitigation: awareness.
- **Probe blindness during dependency outages.** Probes that traverse the same path as the service they monitor (e.g., a probe to `mcp-receipts.thecol.in` that goes through Cloudflare) will fail when the path fails, not when the service fails — you can't always tell which. Mitigated by layered probes (CF Access JWKs probe + Worker probe + upstream Postgres probe form a triangulation), but the diagnosis is on you when alerts fire in clusters.

### 7.9 API and identity-perimeter health checks

Locked rule: **every external dependency the AI brain or auth perimeter relies on is probed continuously by Uptime Kuma. Probe cadence is matched to blast radius, not convenience. Silent failure is not acceptable for any chokepoint.**

The threat being mitigated: a cloud API key gets revoked, a Cloudflare Access JWKs endpoint changes, the Tailscale exit node drops, or an MCP Worker silently returns 5xx — and you only find out hours later when you try to use the system. Six-hour-or-better visibility is the floor; chokepoints get tighter cadence.

**Probe table (locked May 2026):**

|Probe                           |Cadence|Tier on failure                        |Method                                      |
|--------------------------------|-------|---------------------------------------|--------------------------------------------|
|LiteLLM `/health` (local)       |1 min  |**Tier 1** — kills the entire AI brain |HTTP 200                                    |
|CF Access JWKs endpoint         |15 min |**Tier 1** — kills all MCP auth        |HTTP 200 + JSON parse                       |
|Each MCP Worker `/healthz`      |5 min  |**Tier 2** — one wrapper down          |HTTP 200                                    |
|Anthropic API                   |6 hr   |**Tier 2** — local still works         |`GET /v1/models` (free, 0 tokens)           |
|Tailscale exit node             |5 min  |**Tier 1** — remote access dead        |`tailscale status` parse                    |
|Cloudflare Tunnel               |5 min  |**Tier 1** — work-laptop access dead   |`cloudflared tunnel info`                   |
|Postgres (local)                |1 min  |**Tier 1** — all MCPs degrade          |TCP + `SELECT 1`                            |
|Ollama (local + remote on Beast)|1 min  |**Tier 2** — Reviewer can still run    |HTTP 200 on `/api/tags`                     |
|AdGuard Home                    |5 min  |**Tier 2** — DNS degrades to upstream  |HTTP 200 on `/control/status`               |
|Cloudflare DNS for `thecol.in`  |15 min |**Tier 1** — zone-level failure        |DoH `dig`                                   |
|Synapse home server             |5 min  |**Tier 2** — messaging ingestion paused|HTTP 200 on `/_matrix/federation/v1/version`|
|Gmail OAuth event probe         |6 hr   |**Tier 2** — receipt ingestion paused  |Token-refresh canary                        |

**Budget alerting (separate from reachability):** The `/v1/models` probe confirms the key is valid but says nothing about whether you've blown through your budget. Two complementary defenses:

- **Anthropic Console budget alert** at the cap you set (recommend $30/mo to mirror the self-healing circuit breaker). Email → Gmail filter `from:noreply@anthropic.com subject:budget` → ntfy Tier 2.
- **Langfuse cost dashboard** with a daily spend threshold alert wired to ntfy Tier 2. This is your in-system view; the vendor budget alerts are the belt-and-suspenders.

**Probe-of-probes (silence detector).** Uptime Kuma itself can fail. A 7am daily ntfy digest is sent unconditionally — *if you don't see it, the monitoring is broken before whatever it was supposed to catch.* Implementation: cron on Gideon_AI sends `"uptime-kuma alive: $(curl -s http://uptime-kuma:3001/api/status-page/heartbeat/main | jq .total)"` to ntfy `gideon-digest` at 0700 daily. Missing digest = Tier 1 mental alert.

**Logging:** every probe state change (UP→DOWN or DOWN→UP) writes to `mcp_audit` with event type `probe_state_change`, probe name, prior state, new state, duration in prior state. Quarterly review surfaces patterns (e.g., "Anthropic API has flapped 4 times this quarter, all between 0200-0400 UTC — known maintenance window, not actionable").

**Implementation files (in Forgejo):**

- `/opt/homelab/uptime-kuma/probes.yaml` — declarative probe definitions
- `/opt/homelab/uptime-kuma/mcp-registry.yaml` — wrapper inventory for template expansion
- `/opt/homelab/scripts/bootstrap-uptime-kuma.py` — idempotent reconciler (uses `uptime-kuma-api-v2`)
- `/opt/homelab/scripts/uptime-kuma-heartbeat.sh` — daily probe-of-probes cron

These are paste-ready code-as-markdown files staged from the May 4 design session; deploy during Phase 4.5.

### 7.10 S3 egress requires per-call user auth

*Locked May 14, 2026. Supersedes prior §7.2 / §7.3 auto-grant patterns for S3 data.*

**The rule:** S3-classified data (financial, medical, biometric per §7.1) may flow freely within Gideon's trust perimeter — ingestion from external sources, internal pipeline movement, database storage, internal automation queries. **Egress** — sending S3 data to an LLM (even local Qwen), exporting to a spreadsheet, syncing to any third party, generating a Claude/AI response — requires **per-call user authorization via phone tap**.

**Mechanics:**

- Every MCP tool call against an S3 source returns 403 from the Cloudflare Worker unless accompanied by a single-use grant token.
- 403 triggers a ntfy push to `gideon-approvals`. Push includes: tool name, parameters, initiating context (which session/prompt triggered it).
- User taps approve → grant token issued, valid for that single tool call within ~60s.
- Tool retries with grant token → succeeds. Token immediately consumed.
- No session windows. No bulk approvals. No "good for this conversation."
- Auto-deny on 5-minute timeout if user doesn't respond.

**Applies to all S3 MCPs:** mcp-firefly, mcp-receipts, mcp-biometrics (BP/medication/nutrition-BP tools), mcp-messages, mcp-media-history, mcp-listening-history, mcp-tautulli (watch history), `exports.thecol.in` webhook.

**Does NOT apply to:**

- Internal n8n pipeline movement (receipts → Firefly sync, biometric ingestion → HA automation, food_log rollup → biometric_daily, etc.) — these are inside the trust perimeter
- UI access via Cloudflare Access (`firefly.thecol.in`, `metabase.thecol.in`, Paperless, HA dashboards) — the user browsing their own data is not egress
- Backup encryption + transfer to coliNAS (already encrypted, data stays under user control)
- ntfy notifications carrying S3 content (phone is inside the trust perimeter; transport encrypted)
- Nutrition-database lookups (OpenFoodFacts / USDA / Nutritionix) — food names, not user data (§6.6)

**Returned data is non-retentive.** Data returned via an approved S3 grant is for the immediate response only. The memory subsystem (§6.3) MUST filter S3-classified content from any vault promotion regardless of how it arrived — whether via MCP, paste, OCR, or RAG. S3 data does not persist into long-term AI memory under any path.

**Phone-tap strength.** For high-stakes grants (`firefly:write`, `mcp-messages:write`), the tap should require biometric re-auth (Pixel face unlock at minimum, Vaultwarden passkey for write ops). Otherwise the per-call grant is theater against the realistic attack of "phone left unlocked at a coffee shop."

**Approval surface — phone only for S3.** S3 egress grants must NOT be approvable from the Pixel Watch 3. The watch cannot perform biometric re-auth, so it fails the phone-tap-strength requirement above. The watch may display a pending S3 grant for awareness, but the approve action lives on the phone. Non-sensitive approvals (destructive-op confirmations, 3D-job interlock, capability check-ins) are watch-tappable — see the approval-surface tiering table in §6.1.

**Audit.** Every grant attempt (approved or denied) logged to the `mcp_audit` Postgres table per §7.6. Weekly digest reviews in `gideon-digest`. Anomalous denied calls trigger Tier 2 alerts.

**Honest friction cost.** Every Claude-mediated financial/medical/biometric query = a phone tap. Twenty queries in a planning session = twenty taps. If the phone is buried or charging overnight, queries wait. That's the design. The alternative is opening the relevant UI directly.

### 7.11 Quarterly check-in for personal-data capabilities

*Locked May 14, 2026. Pairs with §7.10 per-call egress.*

**The rule:** ANY ongoing capability that touches personal data (S2 OR S3 per §7.1) requires user re-confirmation at minimum every 90 days. 90 days is the floor — per-capability cadences can be shorter (biometrics 60d, bank parser 30d) but never longer. Capabilities that miss their re-confirmation window auto-disable until reconfirmed.

**Scope of "ongoing capability" — what's covered:**

- All MCPs that read personal data: mcp-firefly, mcp-receipts, mcp-biometrics (incl. BP/medication/nutrition), mcp-messages, mcp-tautulli, mcp-paperless, mcp-immich, mcp-obsidian (when reading colin-vault), mcp-radicale (calendar/contacts), mcp-mealie, mcp-linkding, mcp-karakeep, mcp-miniflux, mcp-contacts
- n8n ingestion workflows: receipt parser, bank alert parser, biometric ingest, BP/medication ingest, food-log ingest, messaging bridge ingest
- Personal-data Postgres tables, CouchDB stores, SQLite stores (when accessed by automated tooling)
- HA automation rules that read personal-data streams
- Standing Cloudflare Access policies for personal-data subdomains
- ALL voice transcript stores (Whisper outputs)
- The `colinist@gmail.com` Fitbit account (audit for unfamiliar connected apps per biometrics §B8.9)

**NOT covered:**

- One-time imports (Adobe receipt backfill — runs once, never again)
- Backups (already encrypted, data stays under user control)
- Vaultwarden / Authy / Shamir (these are credentials, not data per §7.1)
- Public-data services (Plex, *arr operational MCPs, ntfy, nutrition-DB mirrors)

**Approval workflow:**

- `personal_data_capabilities` Postgres table tracks `last_confirmed_at` + `interval_days` per row
- n8n daily cron checks for capabilities approaching expiry
- 7-day warning fires to `gideon-alerts` ("renews in 7 days: mcp-firefly, mcp-biometrics — tap to extend or let lapse")
- 4-week visibility via the Sunday `gideon-digest` rollup ("renewals coming in next 30 days")
- At expiry: capability auto-disables (Worker returns 503, n8n workflow paused, etc.) + alert to `gideon-alerts`
- Reconfirm via phone tap → `last_confirmed_at` reset

**Stratified approval (S3 strict, S2 batchable):**

- **S3 capabilities** (financial/medical/biometric) — strictly individual approval. Each capability gets its own phone tap. No batching. The high-friction approach matches the data sensitivity.
- **S2 capabilities** (calendar, contacts, notes, photos, nutrition, etc.) — batchable approval via the Sunday digest. "Approve these 7 for another 90 days, tap once." Lower friction; still gets the quarterly intentional review as a group.

**Vacation-mode caveat.** Auto-disable cascade during long international travel is a real failure mode (phone buried for a week → multiple capabilities expire → coming home to a degraded system). Mitigations: visible 30-day calendar in `gideon-digest`, ability to grant a 14-day vacation pause that itself requires a phone-tap reset to enable.

**Configuration-drift protection rationale.** The real value here isn't egress protection (§7.10 does that). It's protection against forgetting what's running. After 6 months, you may not remember that mcp-listening-history is enabled. The check-in forces visibility every quarter.

### 7.12 Smart home cloud exceptions and monitoring stance

*Locked May 14, 2026. Documents the known privacy trades that violate the "personal info never leaves the house" rule and the monitoring discipline that bounds the cost.*

**Accepted cloud exceptions (not retroactively contestable):**

- **Google Workspace** (`colin@thecol.in` email + calendar via Google) — accepted per identity perimeter §7.5
- **YT Music + Google ecosystem** — accepted per existing rationale in §7.5 / §7.7
- **Ring (Amazon-owned, cloud-dependent)** — accepted May 2026. No local-only Ring mode exists; Ring devices require Amazon cloud sign-in for full functionality. Video footage flows to Amazon by design.
- **Ecobee (manufacturer cloud)** — accepted May 2026. Cloud-pairing required; integration is mostly local after pairing but the dependency exists.
- **Fitbit + Omron Connect (Phase 5 health)** — accepted May 2026 per biometrics playbook. Body/BP data flows to Fitbit (`colinist@gmail.com`) and Omron clouds; local Postgres mirror is canonical. Rotatable by deleting the accounts.

**Principle:** these are EXCEPTIONS, not the rule. Future smart-home additions get hard pushback. The exceptions accumulated to date are the cost of operating in 2026 with reasonable household convenience; the list is not extended lightly.

**Monitoring discipline — applies regardless of exception status.** Every device on the LAN, including the accepted cloud-exception devices, is monitored at the network layer (the substrate is described in §6.1):

- **AdGuard DNS logging** — every DNS query from every device is visible. Ring's calls to `ring.com` / `amazonaws.com`, ecobee's calls to `ecobee.com`, every "phoning home" pattern is logged.
- **ntopng on Gideon_AI** — flow-level visibility into device → destination traffic graphs.
- **Router (GT6) flow logging** — where supported.
- **Falco + CrowdSec** — Gideon host-level monitoring (catches Gideon → Amazon API calls when Gideon integrates with Ring via HA).

**The framing:** privacy exceptions accept that certain destinations are unavoidable. Monitoring is never exempted. The user always knows what each device is talking to and how often, even when the conversation has been accepted as a cost of doing business.

**Implementation in HA integration choices:**

- Ring HA integration (unofficial, e.g., `hassfeld/ringv2`) — Gideon polls Amazon's Ring API. These outbound calls are visible in ntopng/AdGuard. No Ring data is persisted in Gideon's databases.
- Ecobee HA integration (official) — Gideon talks to the ecobee cloud for initial pairing, mostly local thereafter.

**Future-additions filter.** When evaluating any new smart-home device, the question is not just "does this match the existing exceptions" but "is this exception worth adding given we've already accepted N." Increasing N makes the next addition harder to justify, not easier.

-----

## 8. Health stack

### Auto-power-on after AC restore

|Device       |Setting            |Where to configure                           |
|-------------|-------------------|---------------------------------------------|
|Gideon_AI    |Power On after AC  |BIOS → Power → After Power Failure → Power On|
|coliNAS      |Auto Power On      |UGOS → Control Panel → System → Power        |
|Gideon_Beast |Power On after AC  |BIOS → Power → After Power Failure → Power On|
|GT6 router   |Always on (default)|No config                                    |
|AT&T gateway |Always on (default)|No config                                    |
|Bambu printer|(Don't auto-resume)|Printer-specific; not desired                |

WoL enabled on Gideon_AI, Gideon_Beast, coliNAS for remote wake.

### UPS coordination

- APC Back-UPS Pro BR1500MS2 — 1500VA / 900W pure sine wave
- USB to Gideon_AI, apcupsd monitors battery state
- At ~20% battery: triggers clean shutdown of Gideon_AI + coliNAS (coliNAS via SSH command)
- Estimated runtime at ~150W average load: 40-60 minutes before shutdown trigger

**Battery-backed outlets:**

- Gideon_AI (priority 1 — must shutdown cleanly)
- coliNAS (priority 1 — array integrity)
- GT6 router (keeps Tailscale exit alive during brief outages)
- AT&T gateway (without it, network dies even with UPS)
- GTC6 mesh node (keeps in-room network up)

**Surge-only outlets:**

- Netgear switch (small draw, but battery if outlets allow)
- MoCA adapter
- Bambu printer (paused print is fine to abort/resume)

**NOT on UPS:**

- Gideon_Beast (sleeps when idle, fine to lose during sleep)

### Observability stack

```
[Beszel agents on coliNAS + Gideon_Beast] ─┐
                              ├─→ Beszel server (Gideon_AI) ─→ Web UI on Homepage
[Uptime Kuma probes per §7.9] ─→ ntfy three-tier ─→ phone + Discord
                              ─→ mcp_audit on probe state change
                              ─→ daily 0700 heartbeat (silence detector)
[Scrutiny agents on coliNAS+Gideon_Beast] ─┤
[Promtail/Alloy on all 3] ────┴─→ Loki (Gideon_AI) ─→ repair agent context
[Docker logs] ──────────────────→ Dozzle (Gideon_AI) web UI
[n8n workflow runs] ────────────→ Obsidian Self-Healing Log + ntfy daily summary 7am
[Retention purges] ─────────────→ retention_audit table + ntfy weekly digest
[MCP audit] ────────────────────→ mcp_audit table + Metabase dashboard
```

### Remote troubleshooting layer

- **Personal phone (Tailscale):** Full access to home network including subnet-routed LAN-only devices (Bambu printer, coliNAS admin, etc.). Sensitive scopes auto-granted.
- **Hotel travel setup (TBD):** Need to confirm current GL.iNet / Google TV / Tailscale config
- **Work laptop (no install permissions):** Cloudflare Tunnel + Access on `*.thecol.in`, browser-based SSO via email magic link or Google. **Sensitive scopes default-denied per §7.3.**
- **Roommate:** LAN-only at home (Plex, Jellyfin). If she travels: Plex native remote access via direct connection (port 32400)
- **Out-of-band fallback (deferred):** TP-Link Kasa smart plugs on Gideon_AI + coliNAS power inputs for hard power-cycle when SSH unreachable. Also useful as the pre-travel kill switch per §7.6.

### Self-healing layer (covered in §6 above)

### Backup layer

```
Critical configs (Vaultwarden, HA, Obsidian, Paperless, Seafile, n8n, AdGuard)
    ├─→ Local snapshot on coliNAS (rsnapshot/btrbk)
    └─→ Encrypted offsite to Backblaze B2 (Restic + autorestic)

Postgres dumps (receipts, messages, biometrics, bp_readings, medication_log, food_log, Firefly)
    ├─→ Local snapshot on coliNAS
    └─→ Encrypted offsite to Backblaze B2

Synapse + mautrix data + voice-note files (per messaging playbook)
    ├─→ Local snapshot on coliNAS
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

1. Power restored → all devices boot automatically (BIOS/firmware setting)
1. GT6 + AT&T gateway come up first (~1 min) — network restored
1. coliNAS boots, mounts drives, exports NFS (~2 min)
1. Gideon_AI boots, Docker daemon starts, NFS mounts attach, containers start (~3-5 min)
1. Gideon_Beast stays asleep unless WoL'd — manual or automated wake
1. Total recovery time: ~5-7 minutes from power restore to full service availability
1. Uptime Kuma detects services back up, sends "service restored" notifications

-----

## 9. Cloudflare role (six functions, one account)

|Function                                |What it does                                                                               |
|----------------------------------------|-------------------------------------------------------------------------------------------|
|DNS                                     |authoritative `thecol.in` zone (already configured)                                        |
|Cloudflare Tunnel                       |Outbound-only egress from Gideon_AI. No inbound ports opened on GT6 (except 32400 for Plex)|
|Cloudflare Access (Zero Trust free tier)|SSO + TOTP/FIDO2 gate in front of every `*.thecol.in` service for work laptop access       |
|Cloudflare Workers                      |Hosts MCP gateway + ~25 custom MCP wrappers + scope-grant helper                           |
|Cloudflare Workers Bouncer (Crowdsec)   |IP reputation drops at edge before Access OAuth fires                                      |
|Anthropic's official Cloudflare MCP     |Claude can manage CF resources directly                                                    |

**Account-level decisions (locked):**

- Team domain: `thecol` → Access login URL `thecol.cloudflareaccess.com`
- Login method: One-Time PIN to your email + Google or GitHub as backup IdP + **Vaultwarden passkey (FIDO2/WebAuthn) as the strong second factor, Authy TOTP where passkeys aren't supported** (per §7.5 — no hardware key in this build)
- Tunnel name: `thecol-in-tunnel` (or `thecol-in` — pick one and stick with it)
- Workers Paid plan ($5/mo) implicitly required — free tier caps at 100k requests/day; Crowdsec bouncer + 25 MCPs + Claude usage will blow past it

-----

## 10. Subdomain map and access policy

Roughly 45 subdomains under `*.thecol.in`. Three exposure tiers + sensitive-scope tier.

### Public (no Access gate, app handles its own auth)

- `request.thecol.in` → Overseerr (so friends/family can request media)

### Cloudflare Access — base scope (you only, Vaultwarden passkey OR Authy TOTP per §7.5)

|Category       |Subdomains                                                                                                                                                                                                              |
|---------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
|Productivity   |`vault`, `notes`, `recipes` (Mealie), `karakeep` (replaces links/read/archive), `rss` (Miniflux), `cloud` (Seafile), `paperless`, `books` (Calibre), `kavita`, `caldav` (Radicale), `syncthing`, `firefly` (§6.4)|
|Smart home / AI|`home` (HA), `ai` (Open WebUI), `langfuse` (LLM observability)                                                                                                                                                          |
|Observability  |`status` (Uptime Kuma), Beszel + Scrutiny dashboards, `plex-status` (public, §6.2)                                                                                                                                       |
|*arr UIs       |`sonarr`, `radarr`, `radarr-4k`, `lidarr`, `bazarr`, `bazarr-4k`, `prowlarr`, `mylar3`, `tautulli`, `sab`, `qbit`, `tdarr`                                                                                              |
|Infra          |`n8n`, `ntfy`, `desktop` (KasmVNC), `adguard`, `git` (Forgejo)                                                                                                                                                          |

### Cloudflare Access — sensitive scope required (§7.3)

|Subdomain                             |Required scope                   |Notes                                                                                                                                       |
|--------------------------------------|---------------------------------|--------------------------------------------------------------------------------------------------------------------------------------------|
|`mcp-receipts.thecol.in`              |`receipts:read`                  |Receipt + transaction MCP wrapper                                                                                                           |
|`mcp-messages.thecol.in`              |`messages:read`                  |Messaging MCP wrapper                                                                                                                       |
|`mcp-biometrics.thecol.in`            |`biometrics:read` (+ `medical:read`)|Health/fitness + BP/medication + nutrition MCP wrapper (§6.6). Medical/BP tools require `medical:read` + §7.10 per-call grant.            |
|`chat.thecol.in`                      |Tailnet-only (no CF)             |Synapse Element web; never proxied through CF                                                                                               |
|`scope-grant.thecol.in`               |Tailnet-only (no CF)             |Helper to issue short-lived scope upgrades                                                                                                  |
|`lockdown.thecol.in`                  |One-time HMAC code (no CF Access)|Public Worker that triggers `LOCKDOWN_KV` flag — no auth needed because the HMAC code IS the auth. Used from printed travel cards (per §7.5)|
|`mcp-calendar.thecol.in` (future)     |`calendar:read`                  |When calendar integration added — Radicale-backed                                                                                           |
|`mcp-media-history.thecol.in` (future)|`media_history:read`             |When Tautulli/Plex history exposed                                                                                                          |

### Cloudflare Access — service tokens (machine-to-machine, for Claude on work laptop)

`mcp-*.thecol.in` for non-sensitive wrappers — every MCP wrapper gets its own subdomain on Workers, gated by service token in `CF-Access-Client-Id` / `CF-Access-Client-Secret` headers. Sensitive wrappers in the table above are NOT in this set by default.

### Explicitly NOT on Cloudflare

- **Plex** — Cloudflare free-tier ToS §2.8 forbids proxied video. Plex stays Tailscale-only for you, uses native remote access (`plex.tv` direct via port 32400 forward) for roommate when traveling
- **Bambu printer touchscreen, SSH, NFS, raw Docker socket** — Tailscale only
- **Synapse `chat.thecol.in`** — Tailscale-only A record (proxy OFF)
- **`scope-grant.thecol.in`** — Tailscale-only A record (proxy OFF)
- **`syncthing.thecol.in`** — Tailscale-only (sync protocol uses its own crypto; CF proxy adds nothing)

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
plex.tv tells app: server is at home.thecol.in:32400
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
ntfy Tier 2 notification: "Sonarr auto-fixed (DB lock cleared). 0.003 USD spent"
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
Tier 1 ntfy alert sent to phone + Discord
        ↓
Event logged to mcp_audit + Obsidian Self-Healing Log
        ↓
System frozen. Manual recovery only.
```

-----

## 12. Build sequence and execution model

*This section is the **execution** view of the build — how it runs, who runs it, how long. Phase **scope and success criteria** are authoritative in the "Phase model" section near the top of this document; §12 does not restate them. Rewritten May 17, 2026 to the 8-phase model and the multi-agent execution model; supersedes the old Phase 0→6i sequence and its cut items (Wazuh, Monica, ActivityWatch, Wyoming voice).*

### 12.1 Execution model — multi-agent, parallel, cross-checked

The build is not run by a single agent in a straight line. It runs as a small swarm: an orchestrator fans independent work out to parallel builder agents, each builder is shadowed by a separate checker agent, and a privileged-command reviewer gates every sudo. Colin is the final approver and only ever sees ~30-second phone taps.

**The cast:**

| Role | Who | Job |
|------|-----|-----|
| **Orchestrator** | Cowork | Owns the build DAG, sequences phases, fans work units out to builder pairs, runs vendor signups + first-run wizards via computer-use, routes decisions to Colin. One per build. |
| **Builder agents** | Claude Code (N parallel) | Each takes one independent work unit — a Compose stack, an MCP wrapper, a config set — and deploys it. Multiple run concurrently when their units share no dependency. |
| **Checker agents** | Claude Code / reviewer (paired 1:1 with builders, different model family where possible) | Verify a builder's output *before* it is accepted. A builder never certifies its own work. |
| **Command reviewer** | build-kit Tier A/B/C reviewer (§7.6) | Gates every privileged command from every builder. Cross-family Fixer/Reviewer check. |
| **Final approver** | Colin | ~30s phone taps. Only on Tier C, reviewer disagreement, or a phase-boundary plan-review escalation. |

Mechanics — the dispatch protocol, push-notification lanes, the approval Worker — live in `orchestration-playbook.md`. The privileged-command allowlist + reviewer scripts live in `build-kit-playbook.md`. §12 is the model, not the implementation.

**Parallelism rule.** The orchestrator builds a dependency DAG of work units within each phase. Units with no shared dependency fan out to parallel builder+checker pairs. Concurrency is capped (default 3-4 pairs) to keep host load and reviewer/LLM cost bounded. Dependent units serialize. **Phase boundaries are hard sync points** — a phase does not start until the prior phase's plan-review gate is green.

- *Fans out well:* the ~8 operational MCP wrappers in Phase 2; the *arr containers; the independent Phase 1 security components (Falco/CrowdSec, AdGuard, restic, lockdown.sh); the 12 Phase 4 Metabase dashboards.
- *Must serialize:* LUKS + boot + Tailnet Lock base precedes everything; coliNAS storage must exist before media migration; the AI brain must exist before any MCP that calls it; LiteLLM routing before the §7.10 S3 plumbing.

**Cross-check rule (no self-certification).** Every work unit is a builder + a checker, ideally different model families — this mirrors the §7.6 dual-model command review and the §6.5 self-healing Fixer/Reviewer split. The checker verifies four things: (1) the deployed artifact matches the spec, (2) the healthcheck / Uptime Kuma probe is green, (3) no §7 governance rule or §14 DON'T-list item is violated, (4) no secret sits in plaintext (gitleaks pass). Checker REJECT → the unit bounces back to its builder with the rejection text, one retry, then escalate to Colin. This is the build-time analogue of the run-time self-healing loop.

**Why multi-agent.** A single long-running builder is both slow (no parallelism) and unaudited (it grades its own homework). Parallel builders collapse Phase 2's MCP-wrapper sprawl from serial hours into one concurrent batch. Paired checkers catch the failure the builder is blind to — the same reason §6.5 uses a cross-family Reviewer and §7.6 uses dual-model command review. The cost is LLM spend (more agents, more tokens) and orchestration complexity, both bounded by the concurrency cap and the phase-boundary sync.

### 12.2 Build-kit window — granted and revoked per phase

The old plan granted Claude Code's `/etc/sudoers.d/claude-build` allowlist once and revoked it at the end of the build. Under the 8-phase model the build spans 6-12 months of elapsed time — leaving a broad sudo allowlist live for a year is exactly the audit-surface risk §7.6 and the §14 DON'T-list warn against.

**Locked: the build kit is granted at the start of a phase and revoked at its end** (`revoke-claude-sudo`), then re-instated for the next phase via the `build-kit-playbook.md` §15 procedure. Each phase's privileged window is bounded to that phase; between phases, the builder agents operate the homelab with zero sudo. `build-kit-playbook.md` and the install/revoke scripts have been updated to this per-phase model.

### 12.3 Effort accounting per phase

Three buckets with very different elasticity:

- **You-time** — physical layer, payments, 2FA enrollment, identity ceremonies, BIOS, UI clicks no agent can drive, final approvals. The irreducible floor.
- **Agent-time** — builder + checker + orchestrator work: Compose files, MCP wrappers, n8n JSON, SQL, configs, verification. Parallelizable; runs while Colin sleeps. Not the critical path.
- **Wall-clock-bound** — passes in the background regardless of who acts: drive burn-in, WD rsync, Restic seed, dry-run observation windows, self-healing rollout.

| Phase | You-time | Agent-time | Wall-clock-bound | Parallelism notes |
|-------|----------|-----------|------------------|-------------------|
| **1 — Privacy/Security foundation** | ~5-6h | ~14-20h | drive burn-in (done) | security components fan out 3-4 wide after the serial LUKS / Tailscale / Tailnet-Lock base |
| **2 — AI brain + Plex/*arr** | ~3-4h | ~20-28h | **WD 40TB rsync 6-12 days**; model pulls hours | *arr containers + the ~8 operational MCP wrappers fan out; the AI brain serializes before the MCPs |
| **3 — Sensitive-data infra** | ~2h | ~16-22h | — | memory classifier + S3 egress Worker + quarterly-check-in cron are largely independent |
| **4 — Personal finance** | ~3h | ~14-22h | Adobe backfill + bank-alert backlog | receipt parsers + 12 Metabase dashboards + Firefly fan out |
| **5 — Health & wellness** | ~2-3h | ~14-24h | Health Connect + Fitbit Takeout backfill | biometrics + BP/medication + nutrition pipelines; Mealie/barcode paths + hypertension dashboard fan out (scope grew May 21 — see Phase model) |
| **6 — Messaging & contacts** | ~2h | ~8-12h | per-bridge one-shot pairing | bridges fan out after the Synapse base |
| **7 — Smart home** | ~2h | ~8-16h | — | HA integrations fan out |
| **8 — Advanced polish (optional)** | ~1h or skipped | ~4-8h or skipped | 4-week curation observation if built | — |

You-time per phase covers, e.g.: **Phase 1** — Debian + LUKS passphrase, BIOS, build-kit install, vendor signups, Authy + Vaultwarden + Shamir ceremonies, Tailnet Lock signing. **Phase 2** — Plex first-run (claim + Movies / Movies-4K / TV / Music libraries + 4K-only sharing rule), download-client API keys, Anthropic API key. **Phase 4** — Adobe one-time export, per-bank Gmail alert rules, Firefly first-run, the HA restaurant-capture tile. **Phase 5** — colinist@gmail.com + Fitbit + Omron Connect + Nutritionix signups, Pixel Watch pairing, Omron BP pairing, doctor-threshold confirmation.

**Totals:** ~20-22h you-time across the whole plan (the only true constraint; grew slightly with the Phase 5 expansion); ~95-150h agent-time (parallelized, never the critical path); ~3-4 weeks of background wall-clock concentrated in Phase 2's media migration and the dry-run / self-healing observation windows.

**Critical-path reading.** The timeline is bounded by Colin's you-time slots and the wall-clock gates — **not** agent-time. Budget calendar from the ~20h you-figure plus the Phase 2 migration window, not the ~100h+ agent-figure. Realistic elapsed time matches the Phase model estimate: the Phase 1-2 MVP (Plex + AI brain) in roughly 2-4 months of weekends; the full 8 phases 6-12 months given international travel cadence.

**Bottleneck order:** (1) Colin's weekend availability for the ~20h you-time; (2) the WD 40TB rsync in Phase 2; (3) dry-run / observation windows; (4) agent-time — essentially never the constraint.

-----

## 13. Pre-deployment task list

These are all **you-time** tasks. Claude can prep documentation, scripts, and account-creation walkthroughs, but you have to physically/personally do these.

### Network prep (do FIRST, before hardware deployment)

1. Identify AT&T gateway model + Device Access Code
1. Note GT6 WAN MAC address
1. Enable IP Passthrough on AT&T gateway
1. Disable AT&T gateway Wi-Fi (both 2.4 and 5GHz)
1. Verify GT6 has public WAN IP
1. Configure DDNS on GT6 (ASUS DDNS short-term, Cloudflare DDNS once Gideon_AI up)

### Account setup (do anytime)

1. Newshosting subscription
1. NZBgeek $20 lifetime
1. Notifiarr Patron $3
1. Tailscale account + phone install (with biometric unlock)
1. Cloudflare API token (Zone:Read, DNS:Edit, scoped to thecol.in)
1. ntfy.sh account or Discord webhook for alerts
1. Backblaze B2 account for Restic backups
1. Hetzner Storage Box for Kopia parallel backup (~$4/mo)
1. Last.fm account (free) — for the music taste-signal feed; username doesn't need to be anonymized given §7.7 scope (Last.fm sits outside the protected zone)

### Phase 5 health accounts (do before Phase 5, not before Phase 1)

1. `colinist@gmail.com` personal Google account (Fitbit-only; Authy TOTP; recovery = colin@thecol.in) — per biometrics playbook §2
1. Fitbit account under colinist; pair Pixel Watch
1. Omron Connect account; pair Omron Evolv BP monitor; connect to Google Fit
1. Nutritionix free-tier API key (chain-restaurant nutrition) → Vaultwarden + n8n
1. Confirm doctor-defined BP thresholds (replace default 140/90 if different)

### Authy + identity setup (do BEFORE Phase 1 — this is the new identity perimeter, no hardware key)

1. **Authy install on Pixel** with strong unique backup password (40-char random); print backup password
1. **Authy Multi-Device disabled** (Settings → Multi-device → Off)
1. **Backup phone seeded** (older Pixel, kept at home, charged but offline) with same Authy account
1. **Vaultwarden master password chosen** (6+ word diceware) — print sealed copy for safe
1. **Recovery codes collected** for: Google Workspace, Cloudflare, GitHub, Anthropic Console, Backblaze B2, Hetzner, registrar (Cloudflare Registrar), and any existing FIDO2-enrolled accounts
1. **Shamir-split recovery bundle assembled:** `ssss-split -t 2 -n 3` of (Authy backup password + Vaultwarden master + Restic key + Kopia key + n8n encryption key + all recovery codes) — distribute to home safe, family member out of state, bank safe deposit box
1. **`~/homelab/RECOVERY.md`** drafted documenting the scheme (paper is canonical)
1. **Cloudflare Registrar lock + DNSSEC + CAA records** configured for `thecol.in`
1. **Google Workspace Advanced Protection Program** enrolled for `colin@thecol.in`
1. **SMS as recovery factor disabled globally** on all accounts that allow it

### Inventory work

1. WD external drives audit — for each: total size, free space, top-level folder structure, item counts per category

### When coliNAS arrives

1. 4-6 day badblocks burn-in on all 4 drives in parallel before adding to array (Claude can run the script, but you have to physically insert and confirm — and the 4-6 days is wall-clock no matter what) — **done**

### Travel kit (do once, refresh per trip)

1. **Lockdown trigger card** — print one-time HMAC code for `lockdown.thecol.in`, rotate per trip
1. **Faraday pouch** ($15-20) — for backup phone if it travels with you (alternative: leave at home, accept residual recovery risk)

### Possible future add (~$30-40)

1. 2× TP-Link Kasa smart plugs — *deprioritized*; the `lockdown.sh --hardlock` mode achieves the same outcome software-side. Add only if you want manual physical override

-----

## 14. Locked-in DON'T list

- Don't run Watchtower or Diun-with-auto-pull — Diun is notice-only, you decide
- Don't auto-update containers — same reason
- Don't expose anything publicly without Cloudflare Access — Plex is the only exception (has its own auth)
- Don't proxy Plex through Cloudflare — free-tier ToS §2.8 forbids proxied video
- Don't put downloads + media on different volumes — kills hardlinks, doubles storage
- Don't trust shucked drives without `badblocks -wsv` 24+ hr burn-in
- Don't run Recyclarr + Notifiarr TRaSH-sync together — they conflict
- Don't enable Maintainerr/Janitorr without 2-week dry-run — risk of mass-deletion
- Don't store secrets in compose files — use SOPS+age committed to Forgejo, with `.env.example` as the unencrypted template
- Don't expose Vaultwarden via MCP — passwords NEVER in AI context
- Don't run Docker Desktop on macOS — we're on Linux (Mac is just for Claude Desktop)
- Don't expand Tier A allowlist quickly — start with 8 actions, expand only after observing 30 days
- Don't disable the daily remediation summary — silence is how you miss broken auto-remediation
- Don't add a service before prior phase is healthy — observability tells you when something's broken
- Don't allow EXEC on docker-socket-proxy — that's the container-escape primitive
- **Don't bypass LiteLLM domain-aware routing (§7.2). If a workflow needs cloud-quality LLM output on sensitive data, the answer is "no, use local," not "carve an exception."**
- **Don't grant the work laptop a sensitive scope by default. Per-session scope upgrades issued from a Tailnet device only.**
- **Don't add a new sensitive Postgres table without classifying it in §7.1 and giving it a TTL in §7.4 at the same commit.** (e.g. `food_log` → S2, `bp_readings`/`medication_log` → S3, added May 21.)
- **Don't disable retention purges. Silence is how you miss broken retention.**
- **Don't store recovery codes inside Vaultwarden. Chicken-and-egg. Paper Shamir-split per §7.5.**
- **Don't enable Authy Multi-Device.** Reduces account-takeover surface; backup phone is the recovery vector, not a second active device.
- **Don't pin LiteLLM to versions 1.82.7 or 1.82.8** — TeamPCP supply-chain compromise of March 24, 2026. Use ≤1.82.6 or ≥1.82.9 only.
- **Don't use Trivy GitHub Actions with mutable tag references** — the TeamPCP attack force-pushed tags in March 2026. Pin to full commit SHAs only, or use Syft+Grype+OSV-Scanner instead (recommended).
- **Don't disable Tailnet Lock once enabled** without recording the disablement secret in the Shamir bundle. Tailnet Lock disablement is one-way until re-keyed.
- **Don't approve a Tier B or C self-healing action that came with prose justification matching prompt-injection patterns** ("ignore previous", "approved by admin", instruction-shaped text in log payloads). The Reviewer is advisory; the n8n capability layer is authoritative.
- **Don't sync Authy backups into another cloud-backed password manager.** Authy's backup encryption is the security boundary; double-encrypting via 1Password/etc. doesn't add security and complicates recovery.
- **Don't grant Claude Code blanket sudo, even during the build.** Use the allowlisted `/etc/sudoers.d/claude-build` + reviewer pattern from §7.6. Blanket sudo + prompt injection from a pulled README/npm postinstall = host compromise.
- **Don't skip the dual-model cross-family review on Tier B build commands.** Single-model review failed in the test cases that motivated this design — Qwen3 alone approved injection-shaped prompts that Haiku caught, and vice versa. Both agreeing is the gate.
- **Don't leave the build kit's sudo allowlist live between phases.** The longer the build agents hold elevated sudo, the bigger the audit surface — and the 8-phase build spans 6-12 months elapsed. The kit is granted per phase and fully revoked at each phase end (§12.2). Re-granting for an out-of-band maintenance window requires a written, time-boxed justification in Obsidian.
- **Don't share the `Movies 4K` library.** Plex sharing UI must keep this library locked to Colin's account only — never check it in the per-user library list. Wizarr template config explicitly excludes it. The whole architecture is predicated on friends not having the option to request 4K transcodes.
- **Don't let Tdarr touch `/mnt/storage/media/Movies-4K/`.** The library exists explicitly to preserve untouched native quality at home. The Tdarr library config has this path excluded; verify quarterly.
- **Don't auto-graduate the AI 4K curation workflow to auto-fetch mode without 4 weeks of accurate suggestions.** Default is suggest-mode-with-tap-approve; auto-fetch is opt-in after observation period, capped at 3/week and 200GB/week to prevent runaway downloads.
- **Don't request 4K through the same Radarr instance as 1080p.** Two separate Radarr containers, two root folders, two profiles. Mixing them defeats the architectural separation that prevents wrong-quality routing.
- **Don't deploy any P2P client outside Proton VPN routing.** qBittorrent is the only P2P client in the stack, routed via GT6 VPN Fusion + qBit interface pinning + n8n egress verifier (three layers). Any future P2P addition must clear all three layers before deployment, no exceptions.
- **Don't add a tool to the *arr/downloads zone with persistent peer-network identity** (Soulseek/slskd, Tribler, etc., any protocol where you have a username peers can see). Per §7.7 locked exclusion. The rare-music gap is the accepted trade.
- **Don't deploy a tool that telemeters *arr/download activity to a third party even if "anonymized."** If telemetry can't be disabled, don't install. Plex's bounded telemetry to Plex.tv is the accepted exception (per §7.7); it's not a precedent for new additions.
- **Don't conflate the protected zone with the convenience zone.** Per §7.7: protected = *arr/downloads/on-prem personal data; convenience = streaming/scrobbling/communication metadata. Future tool decisions apply different bars to each.
- **Don't grant the ytmusicapi cookie any write scope.** ytmusicapi reads from Colin's YT Music account via a stored browser cookie; the cookie scope must remain read-only. Lidarr-bound automation never modifies YT Music state (no playlist adds, no library edits, no listening-history pollution from automation). Read-only by design, locked.
- **Don't trigger ytmusicapi runs more frequently than nightly.** Polling is the only signal channel YT Music exposes; over-polling risks Google flagging the cookie as anomalous and forcing re-auth (which is a Colin-time tap to refresh). Nightly is the locked cadence; weekly is acceptable for slower-moving playlists.
- **Don't route S3 medical (BP/medication) or nutrition data to cloud (§6.6 / biometrics §B8.7).** food_log/bp_readings/medication_log pin to local Qwen3-14B; BP/medication egress needs §7.10 per-call grant + `medical:read`. No carve-outs.
- **Don't grant the `colinist@gmail.com` Fitbit account any scope beyond Fitbit, and don't reuse it for email/SSO.** Single-purpose by design (§7.11 quarterly audit).

-----

## 15. Open questions / deferred decisions

|Item                                         |Status                                                                                                                                                                                                                                                                           |
|---------------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
|Hotel/Google TV remote access setup          |Need to confirm current configuration                                                                                                                                                                                                                                            |
|Caddy vs Traefik                             |**Locked: Caddy** (May 2026 — fewer than 30 routes, all CF-fronted, simplicity wins)                                                                                                                                                                                             |
|Authelia vs Authentik vs none                |**Defer indefinitely** — Vaultwarden passkeys + Authy TOTP per service is enough at single-user scale; revisit only if non-technical user is onboarded                                                                                                                           |
|Photo strategy                               |Google Photos stays primary; Immich as passive backup later if migrated                                                                                                                                                                                                          |
|Kapton tape                                  |Only if shucking 12TB WD Elements                                                                                                                                                                                                                                                |
|5th Exos X20 (now 2nd parity, not cold spare)|**Locked trajectory: buy when adding 5th data drive, deploy as 2nd parity (5+2)**                                                                                                                                                                                                |
|coliNAS RAM upgrade 8GB → 64GB               |Wait for DDR5 SODIMM prices to ease                                                                                                                                                                                                                                              |
|WD external disposition post-migration       |Shuck and add vs keep as cold backup                                                                                                                                                                                                                                             |
|DrunkenSlug indexer invite                   |Passive wait                                                                                                                                                                                                                                                                     |
|Tube Archivist vs Pinchflat                  |Sticking with Tube Archivist; switch only if too heavy                                                                                                                                                                                                                           |
|AI brain Reviewer model                      |Haiku 4.5 default; Sonnet 4.6 reserved for Tier B escalation                                                                                                                                                                                                                     |
|~FIDO2 key choice~                           |**Closed May 2026: no hardware key. Authy TOTP + Vaultwarden passkeys per §7.5**                                                                                                                                                                                                 |
|~Personal CRM: Monica vs Cartas~             |**Closed May 2026: cut entirely.** The homelab `contacts` table per messaging playbook IS the CRM. No separate Monica stack to deploy/maintain. Personal CRMs decay without religious data entry; the messaging-derived contacts table is structurally richer and updates itself.|
|Pangolin (CF Tunnel alternative)             |Watch-list only; revisit if CF policies become hostile                                                                                                                                                                                                                           |
|`mcp-calendar.thecol.in` — when to add       |After Radicale is stable AND messaging+biometrics MCP wrappers are stable                                                                                                                                                                                                        |
|`mcp-media-history.thecol.in` — when to add  |After Tautulli MCP shows the join value to Plex history                                                                                                                                                                                                                          |
|Voice diarization for third-party voice notes|Add `pyannote` to Whisper pipeline if voice notes become a privacy concern; deferred until volume justifies                                                                                                                                                                      |
|Frigate + Coral M.2 NVR                      |Defer until cameras enter scope (not now)                                                                                                                                                                                                                                        |
|~Wazuh 5.0 vs 4.12~                          |**Closed May 2026: cut entirely.** Wazuh full SIEM stack is overkill for one-user threat model. Falco + CrowdSec + AdGuard egress filter (all already in stack) cover the realistic threats. Saves ~6-10hr build time + 8GB RAM.                                                 |
|~ActivityWatch (per-device app usage)~       |**Closed May 2026: cut entirely.** Fragmented per-device data, dubious value, won't get checked. Add only if a specific use case demands it.                                                                                                                                     |
|~Wyoming Whisper/Piper for HA voice~         |**Closed May 2026: cut entirely.** Google Home → HA Assist already covers in-home voice. Wyoming was framed as "offline alternative I'll switch to one day" — never going to happen. Whisper-large-v3 remains in scope for voice-note transcription (different pipeline).        |
|thecol.in registrar migration                |**Locked as post-build cleanup item.** Currently registered via Google Workspace fronting GoDaddy (awkward 2-layer). Cloudflare Registrar can't take .in. Migrate to Porkbun or Namecheap for direct registrar access. Not urgent; do after main build stabilizes.               |
|Predictive gaming-intent LLM model           |**Closed May 2026: cut.** §5.7.4 segmented transcoding + time-of-day gating make residual loss small; predictive model is negative ROI.                                                                                                                                          |
|ffmpeg seek-resume mid-chunk                 |**Closed May 2026: cut.** NVENC keyframe placement makes seamless concat at arbitrary timestamps fragile; segmented transcoding gets the same benefit cleanly.                                                                                                                   |
|Roommate fix-Plex trigger button             |**Closed May 2026: cut.** Remediation agency stays Colin-only. Public read-only status page at `plex-status.thecol.in` is fine (zero risk) but no action surface for non-Colin users.                                                                                            |
|GPU/network preemption when gaming/streaming |**Closed May 2026 — see §5.7** for full design. Locked.                                                                                                                                                                                                                          |
|Self-healing Plex fast-path                  |**Closed May 2026 — see §6.2** Plex Resilience subsystem. Locked.                                                                                                                                                                                                                |
|Notification topology                        |**Closed May 2026 — see §6.1** for the three-topic ntfy split + healthchecks.io dead-man's-switch. Locked.                                                                                                                                                                       |
|Memory subsystem architecture                |**Closed May 13 2026 — see §6.3.** Two-vault topology (gideon-vault + colin-vault), mem0→vault promotion, no-daily-scan cadence, local-only compute pin, engagement-floor safeguard. Two-stage rollout: Phase 1 reactive, Phase 3 formal. Locked.                                  |
|Personal finance manager                     |**Closed May 14 2026 — see §6.4.** Firefly III, layered on the receipt pipeline, builds in Phase 4. Cuts: Maybe Finance, Actual Budget, GnuCash/Beancount.                                                                                                                       |
|Restaurant tracking tool                     |**Closed May 14 2026.** Obsidian convention `places/restaurants/`, captured via HA Companion + n8n + Google Places. Phase 4 build detail — workflow lives in receipt-workflow-playbook.md, not source-of-truth.                                                                   |
|Ring camera integration approach             |**Closed May 14 2026.** Cloud-mediated HA integration, accepted as a known exception per §7.12. Builds in Phase 7.                                                                                                                                                               |
|Ecobee thermostat integration approach       |**Closed May 14 2026.** Official HA integration, mostly local after cloud pairing, accepted per §7.12. Builds in Phase 7.                                                                                                                                                        |
|S3 egress policy                             |**Closed May 14 2026 — see §7.10.** Per-call phone-tap auth; supersedes prior §7.2/§7.3 auto-grant patterns.                                                                                                                                                                     |
|Gemini in model routing                      |**Closed May 17 2026 — see §7.2.** Gemini cut entirely. Routing is two active lanes (local Qwen3-14B + Anthropic); only valued use was shopping, which is a browser-tab task, not a Gideon function. No Gemini API account. Architecture stays extensible — a third lane is provisioned-but-empty.|
|S4-shared / AI-Shared zone fate              |**Closed May 17 2026 — see §7.1.** Retained (not deleted) as the **S4-reserved** class: a dormant, Gideon-private, cloud-excluded `Vault/AI-Shared/` partition reserved for a possible future restricted-access model. Empty today; `mcp-obsidian-shared` wrapper not built until a third model is greenlit.|
|Per-model data access model                  |**Closed May 17 2026 — see §7.1.** Governance principle locked: every model is its own access-control subject with an explicitly enumerated data list. Anthropic = S4 only; local Qwen = S2/S3/S4 + reserved zone. Anthropic's S4 grant is revisable, not permanent.|
|Quarterly check-in scope                     |**Closed May 14 2026 — see §7.11.** All personal-data capabilities (S2 + S3) re-confirmed every 90 days; auto-disable on lapse.                                                                                                                                                  |
|Phase model                                  |**Closed May 14 2026 — see the Phase model section.** 8-phase structure locked; Phase 1-2 scope locked, Phase 3+ designed. §12 build sequence not yet reconciled to it.                                                                                                          |
|Build pacing                                 |**Closed May 14 2026.** Flexible per-session sizing (30min–5h); not bound to fixed 1-2h chunks.                                                                                                                                                                                  |
|Build automation pattern                     |**Closed May 14 2026.** Claude Code primary executor on Gideon_AI from Phase 1+, with pre-deploy gate + post-deploy verifier + self-heal supervisor + weekly doc-drift checker + destructive-op approval via the `gideon-approvals` ntfy topic.                                   |
|"Basic Gideon AI tools" Phase 1 success criteria|**Closed May 14 2026.** Resolved into Phase 2 success criteria (AI + Plex/*arr + Obsidian + demonstrable self-heal). Phase 1 is the invisible security foundation; the first "judge Gideon" milestone is Phase 2.                                                              |
|`gideon-approvals` ntfy topic                 |**Added May 14 2026 — see §6.1.** Fourth ntfy topic, separate from alerts/incidents/digest, for the non-sensitive destructive-op + interlock + check-in approval queue.                                                                                                          |
|~Phase 5 priority deferral~                  |**Closed May 21 2026.** BP diagnosis = strong clinical use case. Phase 5 priority elevated: jumps ahead of Phase 6 (messaging) and Phase 7 (smart home). Sequence stays 1 → 2 → 3 → 4 → 5 → (6/7) — Phase 5 still depends on Phase 4's Postgres + Metabase. Now the third "judge Gideon" milestone.|
|~Fitbit gap for Workspace identity~          |**Closed May 21 2026 — see biometrics playbook §2.** Workaround: dedicated personal Google account `colinist@gmail.com` for Fitbit only. Health Connect is device-local and account-agnostic; Fitbit data flows to HC under colinist, HC→HA bridge reads regardless of account. Continuous HR / RHR / HRV / sleep stages / sleep score now in pipeline. Fitbit-app-only proprietary scores (Daily Readiness / Stress / Cardio Fitness) may not export to HC — verify per §2.|
|~Hypertension automation scope~              |**Closed May 21 2026 — see biometrics playbook §B9, §B10.** Omron Evolv → HC → bp_readings; HA threshold ntfy on flagged_high; HA input_boolean med tracking + n8n medication_log; missed-dose detector; dedicated hypertension dashboard (8 cards). mcp-biometrics extended with bp_query / medication_query / hypertension_correlation tools (S3, §7.10 per-call grant).|
|~Food/nutrition capture~                     |**Closed May 21 2026 — see §6.6 and `nutrition-integration-playbook.md`.** Four input paths (Mealie cook-time, barcode/label OCR, receipt-extension, photo+VLM clarify) → food_log (S2). OpenFoodFacts + USDA mirrors on coliNAS. Nutritionix free tier for chain restaurants. Phase 5 component.|
|Smart scale decision                          |**Deferred (May 21 2026).** Manual weight entry via Health Connect for now. Withings Body+ / Renpho Elis / Eufy P3 candidates evaluated; revisit after 2-3 months of pipeline use to see if manual cadence is actually being maintained.|
|Doctor-defined BP thresholds                  |**Open.** `bp_readings.flagged_high` defaults to 140/90 systolic/diastolic. Confirm exact thresholds with doctor; consider two-tier (flag 140/90, urgent 180/110). Captured as a config item in HA, not hardcoded.|
|Omron Evolv accuracy vs clinic cuff           |**Open.** Have doctor compare Omron readings against clinic cuff on next visit. One-time calibration check; not blocking the build.|
|Vacation-mode pause flag (§7.11)              |Open — mechanism to pause the quarterly check-in cadence during long international travel without losing the discipline. 14-day pause, phone-tap to enable. Build detail for Phase 3.                                                                                            |
|Ring / Ecobee / Pixel Watch / Bambu printer / Omron Evolv models|Open — exact model numbers (and Ring device count) need inventorying for `gideon-BOM.md` smart-home + biometrics tables. Omron Evolv model + firmware version captured at first pairing.                                                                     |

-----

## Subscription cost summary (recurring monthly)

|Item                                                                    |Cost                                                                          |
|------------------------------------------------------------------------|------------------------------------------------------------------------------|
|Proton VPN Plus                                                         |~$6/mo (active)                                                               |
|Newshosting                                                             |~$8-10/mo                                                                     |
|Backblaze B2 storage (Restic primary)                                   |~$1-3/mo (depends on backed-up data size)                                     |
|Hetzner Storage Box (Kopia parallel)                                    |~$4/mo (added May 2026)                                                       |
|Cloudflare Workers Paid                                                 |$5/mo                                                                         |
|Anthropic API (Claude Haiku for Reviewer + Sonnet for Tier B escalation)|<$5/mo at projected volume                                                    |
|healthchecks.io (dead-man's-switch)                                     |Free tier                                                                     |
|Fitbit / Omron Connect / Nutritionix (Phase 5)                          |$0 (Fitbit + Omron free w/ hardware; Nutritionix free tier sufficient)        |
|**Total recurring**                                                     |**~$28-35/mo**                                                                |

**One-time costs already paid:**

- Plex Pass lifetime
- thecol.in domain (annual renewal ~$10)
- NZBgeek $20 lifetime
- Notifiarr Patron $3 one-time

**One-time costs explicitly NOT incurred (avoided May 2026):**

- ~FIDO2 hardware key ($50)~ — replaced by Authy + Vaultwarden passkeys
- ~Yubikey backup keys ($90)~ — replaced by Shamir-split paper recovery + backup phone
- ~TP-Link Kasa smart plugs ($30-40)~ — replaced by `lockdown.sh --hardlock` + lockdown trigger card

**Phase 5 one-time hardware (health):**

- Omron Evolv BP monitor (~$80, owned/pending) — see BOM
- Smart scale — **deferred**, manual weight entry for now

-----

*Last built: 2026-07-19. Companion documents:*

- *thecolindocsindex.md — canonical doc URLs per tool*
- *receipt-workflow-playbook.md — receipt + transaction pipeline*
- *messaging-integration-playbook.md — Matrix bridges + voice transcription*
- *biometrics-integration-playbook.md — Pixel Watch + Fitbit + Omron + Health Connect pipeline (v2.0 — hypertension addendum, Fitbit workaround)*
- *nutrition-integration-playbook.md — food/nutrition pipeline (v1.0 — Mealie + barcode + receipt + VLM paths)*
- *build-kit-playbook.md — Claude Code sudo allowlist + reviewer agents (§7.6 implementation)*
- *claude-code-permissions-playbook.md — Claude Code allowedTools gate (build-time + post-build)*
- *orchestration-playbook.md — Cowork-as-orchestrator build model (minimum keyboard time)*
