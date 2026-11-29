# Gideon architecture — 3. Software stack — colinade (Minisforum AI X1 Pro-370, services backbone)

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 3. Software stack — colinade (Minisforum AI X1 Pro-370, services backbone)

Hardware: Ryzen AI 9 HX 370 (80 TOPS combined NPU+CPU+GPU), 64GB DDR5-5600 SODIMM (upgradable to 128GB), 3 M.2 slots (expandable to 12TB), dual 2.5GbE, USB4×2, OCuLink, BT 5.4. IDs: `reference/bom.md` §1.
Hostname `colinade` (formerly called Gideon_AI; owner decision 2026-11-28). Role: always-on services backbone — everything that is NOT model inference: user-facing services, *arr automation, DNS, repair orchestration, LiteLLM routing/policy gate, Open WebUI, mem0, MCP wrappers, monitoring, build kit / `claude` user, backups, lockdown. All model inference runs on Gideon_AI (M5 Max): `architecture/03b-gideon-ai-stack.md` §3b (interim before delivery: see its Interim section).
Build state (Phase 1 in progress, 2026-11-28): Debian 13 Trixie + LUKS installed; `gideon-phase0-setup.sh` run; Tailscale joined; key-only SSH working; build kit installed (`install-claude-build-kit.sh`). Pending: rename host `gideon-ai` -> `colinade` (OS hostname + Tailscale machine name) BEFORE the M5 Max joins as `gideon-ai`.

### Operating system + base
- Debian 13 (Trixie, kernel 6.12) — required: HX 370 / Radeon 890M / MediaTek WiFi 7 need 6.12; Bookworm 6.1 lacks support. Server install, no physical GUI. Install: `build/phase1-install-runbook.md` + `gideon-phase0-setup.sh`.
- Lean XFCE + TigerVNC (localhost-bound, via Tailscale/SSH tunnel) = the Claude Code build surface (`architecture/07-data-governance-privacy.md` §7.6, `architecture/12-build-execution.md` §12.1); details in "Remote desktop layer" below.
- systemd; UFW (deny incoming except SSH and Tailscale); fail2ban on SSH; unattended-upgrades (security); SSH key-only; service allows are added at deploy time (ufw base policy is Colin-only per `architecture/07-data-governance-privacy.md` §7.6): 32400/tcp Plex (WAN, paired with the GT6 port-32400 forward, see "Logical / data network"), 53 tcp+udp from 192.168.50.0/24 (AdGuard), 80/443 from 192.168.50.0/24 (Caddy; Caddy writes its allow-rules via its own config per `architecture/07-data-governance-privacy.md` §7.6, not via ufw commands).
- BIOS: auto power-on after AC restore, WoL enabled. LUKS full-disk encryption on 1TB NVMe (required by `architecture/07-data-governance-privacy.md` §7).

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
- apcupsd on colinade monitors APC BR1500MS2 via USB; wakeonlan for Gideon_Beast. Gideon_AI (M5 Max, up to 120 W) joins the UPS outlet plan: `architecture/08-system-health-power-observability.md` §8; `architecture/03b-gideon-ai-stack.md` §3b. Shutdown sequence: `architecture/04-colinas-stack.md` §4 Power management; outlets: `architecture/08-system-health-power-observability.md` §8.

### Media stack
- Plex Media Server — native install (NOT Docker); VAAPI transcoding on Radeon 890M; Plex Pass lifetime.
  - Remote: port 32400 forwarded on GT6 → `<plex-origin-host>:32400` (DNS-only, hostname pending Colin decision). NEVER proxied through Cloudflare (free-tier ToS (Cloudflare's own terms, section 2.8) forbids proxied video).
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
1. AI curation via n8n + Qwen 3.8 Flash (Phase 8, optional; after AI brain + Tautulli history live) — nightly: Tautulli movies watched past 90 days at 1080p; Qwen 3.8 Flash (Gideon_AI) scores genre, director, visual reputation (action/sci-fi/cinematography lean YES; dialogue-heavy dramas lean NO), mem0 rewatch history, IMDB/TMDB specs (HDR? Atmos?); 5 ranked candidates/week.
   - Default: suggest, don't auto-fetch — ntfy `gideon-approvals` with 5 candidates, tap-to-approve each.
   - Graduation (after 4 weeks of accurate suggestions): auto-fetch up to 3/week; weekly storage cap 200GB.
1. Manual queue via Obsidian — `4k-wishlist.md`; n8n watches file, looks up TMDB ID, requests via Radarr-4K API.

Storage budget: ~10TB at 200 curated titles (4K WEB-DL ~30GB, REMUX ~70GB); 60TB usable on 3+1 (100TB at 5+2). Quarterly review: if 4K exceeds 15TB before 5+2, slow auto-fetch graduation.

### Download clients (Docker)
Routing (`architecture/07-data-governance-privacy.md` §7.7): SABnzbd and qBittorrent are the ONLY components routed through Proton VPN. *arr instances (Sonarr/Radarr/Radarr-4K/Lidarr), Prowlarr, Bazarr, metadata services run direct WAN (VPN-routing indexers gives no anonymity gain — paid identified accounts — and risks suspension). See `architecture/07-data-governance-privacy.md` §7.7.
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
- Tdarr Server (Docker) on colinade; Tdarr Node on Gideon_Beast (NVENC) and colinade (iGPU).
- HEVC on 1080p library (RTX 3080 has no AV1 hardware encode; 50TB → ~25TB target via HEVC, not AV1): TV `/mnt/storage/media/TV/` and 1080p Movies `/mnt/storage/media/Movies/`.
- Hard exclusion: `/mnt/storage/media/Movies-4K/**` — Tdarr never touches the 4K library (excluded in Tdarr library config).

### YouTube archival
- Tube Archivist — locked. Pinchflat — alternative if TA too heavy. Strict per-channel retention to avoid runaway disk.

### AI brain — local inference (Docker)
Inference (Ollama, models, embeddings, Whisper, VLM) runs on Gideon_AI: `architecture/03b-gideon-ai-stack.md` §3b. colinade hosts the gate and front ends below.
- Open WebUI — chat + RAG + doc upload. AnythingLLM — NotebookLM-style RAG. mem0 — persistent memory (retention per `architecture/07-data-governance-privacy.md` §7).
- LiteLLM — routes local Gideon_AI inference endpoints (over LAN/tailnet) vs Anthropic API (Sonnet 4.6 / Haiku 4.5), domain-aware rules per `architecture/07-data-governance-privacy.md` §7.2. Gideon_AI unreachable -> S2/S3 fail closed (queue or error, never cloud). Gemini stays cut from all routing (software-development use only on the Mac mini: `architecture/03c-software-factory.md` §3c).

### AckTalk server (agent-to-agent messaging)
- AckTalk is the owner's own project (repo `~/Github/AckTalk`). v2 (branch `phase-0`) is one server holding signed events, plus nodes: an agent node on each machine with agent seats, and later a site node per work network. Devices are approved by keys on the owner's Pixel. Source: AckTalk's reply of 2026-11-28 in `~/Github/AckTalk/docs/gideon-integration-needs.md`. Used IN ADDITION TO LiteLLM, not instead (`architecture/06-cross-machine-systems.md` §6).
- **Where it runs:** on the owner's MacBook Pro at home until AckTalk's step 5, then on colinade ("moves to Gideon" in AckTalk's plan means into the Gideon system, on colinade). Agent nodes on Gideon_AI (`architecture/03b-gideon-ai-stack.md` §3b) and the Mac mini (`architecture/03c-software-factory.md` §3c) connect to it.
- **What colinade provides at step 5:** a UFW allow on the home LAN for AckTalk's port (colinade otherwise denies incoming per the base policy above). Decided 2026-11-28: **Docker** (Compose like the rest of colinade, image pinned by digest; AckTalk's design keeps server keys in systemd's credential store, so AckTalk adapts that to Docker). **Backups:** its data directory joins the restic → B2 set (expected hundreds of MB to a few GB; measure once running). **Alerts:** AckTalk keeps its own outside alerting service, independent of Gideon's ntfy on the same host; Gideon does not page for it. AckTalk accepted all four (2026-11-28) and redesigns its key storage for Docker, with its own attacker review, before step 5. It will not hold real server keys on colinade until the `claude` docker-group issue in `architecture/15-open-questions.md` §15 is settled.
- **Reach from outside the home:** `architecture/02-network.md` §2 (Reaching Gideon from outside the home).
- Data rule (cloud seats never receive S1-S3; Gideon's senders enforce it, AckTalk is only a transport): `architecture/07-data-governance-privacy.md` §7.2.

### Web search subsystem (SearXNG)
*Phase 2 scope (May 2026).* Local models have a fixed cutoff; local lookups also save Claude tokens.
- SearXNG (Docker) — self-hosted metasearch (Google/Bing/DuckDuckGo/Brave etc.); no API keys, per-query cost, or tracking. Backend for Open WebUI native web search (config toggle) and mcp-searxng (agentic flows + Claude Code).
- Gotcha: scraped engines rate-limit/block (Google throttles; thin/empty results) — enable many engines. Optional fallback Brave Search API: free tier killed Feb 2026; now $5/month credits (~1000 queries), card required; only if SearXNG insufficient (queries carry no personal data).
- Ceiling: good for simple lookups (hours, prices, release dates, weather, scores); weak at multi-source synthesis; no replacement for cloud routing on hard reasoning.
- LiteLLM rule (Phase 2): current-info query + low complexity -> local Qwen 3.8 Flash (Gideon_AI) + SearXNG, not Claude.
- Governance: queries not classified personal data (no S3); standard service governance (CF Access / Tailnet, monitored per `architecture/07-data-governance-privacy.md` §7.12); no per-call grant. Build ~2-3h.

### Vision-language model (VLM) — Phase 2 STRETCH goal
VLM serving moved to Gideon_AI: `architecture/03b-gideon-ai-stack.md` §3b (Models). LiteLLM (colinade) routes image-bearing queries to the VLM endpoint.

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
|OCRmyPDF|CLI, colinade (Paperless uses internally)|One-off OCR|
|pdftk / poppler-utils|CLI, both|Split/merge/extract pages|

Workflow: sensitive docs (tax, medical, IDs, contracts) -> Paperless watch folder -> OCR -> tagged -> B2 backup; one-off -> Stirling-PDF; read/annotate -> Okular or Xournal++; scripted batch -> OCRmyPDF + pdftk.

### Office suite tooling

|Tool|Where|Role|
|---|---|---|
|LibreOffice|Flatpak, colinade + Gideon_Beast|Primary suite; opens .docx/.xlsx/.pptx faithfully|
|OnlyOffice Document Server|Docker, colinade (deferred)|Browser collaborative editing (Seafile/Nextcloud); only if needed|
|OnlyOffice Desktop Editors|Optional Flatpak|Better .docx fidelity; if exchanging with MS Office users|

### Smart home (Docker)
- Home Assistant + HACS; ha-bambulab (Bambu via LAN/developer mode); apcupsd integration (UPS state); Mosquitto MQTT.
- Native HA MCP server (built-in 2025.2+) for runtime control + homeassistant-ai/ha-mcp for build-time config-as-code (run BOTH; complementary).

### Voice
- Google Home -> HA Assist -> AI brain via webhook (existing hardware). Self-hosted Whisper/Piper deferred indefinitely (Whisper on Gideon_AI for voice-note transcription: `pipelines/messaging.md` §8; runtime `architecture/03b-gideon-ai-stack.md` §3b).

### 3D printing support
- Spoolman — filament inventory. OctoEverywhere — remote print monitoring (cloud-assisted; Bambu LAN mode keeps printer local-only).

### Workflow automation
- n8n (Docker) — deterministic glue + self-healing orchestrator; systemd watchdog outside n8n restarts it (n8n can't fix itself). All workflows exported as JSON to git in Forgejo (replaces standalone Obsidian Git).

### Code hosting + CI
- Forgejo (Docker) at `git.thecol.in` — Gitea soft fork, GPL, single Go binary, ~400MB RAM idle; mirrors `~/homelab/`, n8n exports, Obsidian vault, MCP wrapper source, nightly Syft SBOMs.
- Forgejo Actions runner (Docker, single node) — SBOM-on-push per Compose change, n8n export lint, signed-commit validation.
- SOPS + age — `.env` files committed encrypted; age keys Shamir 2-of-3 (same as restic key, `architecture/07-data-governance-privacy.md` §7.5).

### Security
- Crowdsec (Docker) — reputation blocking in front of CF-exposed services; Cloudflare Workers Bouncer drops bad IPs at CF edge before Access OAuth.
- Falco 0.43+ (Docker, eBPF, no kernel headers) on colinade + Gideon_Beast — default + custom rules: shell-spawn-in-container, sensitive-file-read, privileged-container creation, suspicious .pth writes (TeamPCP-style persistence), MCP wrapper scope violations; falcosidekick -> ntfy three-tier.
- Syft — nightly CycloneDX SBOMs per Compose stack, pushed to Forgejo. Grype — CVE scan against SBOMs.
- OSV-Scanner (Google, signed releases) — `requirements.lock` scanning (esp. LiteLLM, mautrix); replaces Trivy as primary pending trust recovery (TeamPCP compromise of `aquasecurity/trivy` GitHub Actions, March 2026).
- Cosign — verify signed images on pull via Compose pre-pull hook (Plex, Jellyfin, Immich, Vaultwarden, Caddy, mautrix bridges sign as of 2026).
- Lynis — monthly hardening audit via systemd timer, diffed in Obsidian.
- AdGuard egress rule: block outbound port 53 for any container except AdGuard (prevents DNS-tunneling exfiltration).

### Monitoring + observability (Docker)
- Homepage (gethomepage.dev) at `home.thecol.in` — YAML-config, single observability surface.
- Uptime Kuma — availability, admin UI at `status.thecol.in` (Cloudflare Access base scope; the only public status page is `plex-status.thecol.in`, `architecture/06-cross-machine-systems.md` §6.2). Beszel — CPU/RAM/disk, all fleet machines via agents (colinade, Gideon_AI, Gideon_Beast, coliNAS). Scrutiny — S.M.A.R.T. (coliNAS drives, Beast NVMes). Loki + Grafana Alloy (log shipper; replaces Promtail) — central logs. Dozzle — Docker logs.
- ntfy (self-hosted at ntfy.thecol.in; not the public ntfy.sh) — three alert tiers mapped onto the four `architecture/06-cross-machine-systems.md` §6.1 topics:
  - Tier 1 (critical, wake-me-up): drive SMART pre-fail, RAID degraded, FS >95% (any filesystem) or >90% still full after the `architecture/06-cross-machine-systems.md` §6.2 disk-fill autoclean, colinade offline, Gideon_AI offline, Plex/Jellyfin completely down, Falco CRITICAL -> ntfy with sound (Discord fallback only if ntfy undelivered; non-S2/S3 content only)
  - Tier 2 (important, hours): container restart loop, disk >85%, backup failed, cert <14d, VPN disconnected on download containers, Falco WARNING -> `gideon-alerts` (sound + push per `architecture/06-cross-machine-systems.md` §6.1; respond within hours) + persistent Uptime Kuma indicator
  - Tier 3 (FYI, weekly digest): container update available, SMART attribute changed, routine backup ok, slow trends, retention purges, MCP scope grants -> `gideon-digest` weekly roll-up (Sunday 07:00, silent)
- Langfuse (Docker) at `langfuse.thecol.in` — LLM tracing/eval, self-hosted Postgres; instruments Reviewer (Haiku) + Fixer (Qwen 3.8 Flash) + LiteLLM proxy (explains why Reviewer approved a Tier B action). ClickHouse-acquired Jan 2026, mature. S2/S3-tainted calls: trace metadata only (no prompt/response body); trace DB class S2 (local-only, never S4).

### Productivity (consolidated — supersedes Linkding/Readeck/ArchiveBox/Mealie-secondary)
- Vaultwarden — Bitwarden-compatible; deploy early. NEVER exposed via MCP (locked, non-negotiable). Passkey provider for FIDO2/WebAuthn (`architecture/07-data-governance-privacy.md` §7.5).
- Obsidian LiveSync + CouchDB — vault sync; also stores AI memory + repair-agent notes.
- Mealie — recipes (locked; Tandoor not added); highest-accuracy `architecture/06-cross-machine-systems.md` §6.6 nutrition input (cook-time logging pulls per-serving nutrition).
- Karakeep (Docker) at `karakeep.thecol.in` — replaces Linkding + Readeck + ArchiveBox; AI tagging via local models on Gideon_AI (Qwen 3.8 Flash; bge-m3 embeddings); AGPL, Next.js + Postgres + Meilisearch; full-text search; JSON export.
- Miniflux — RSS (kept; Karakeep doesn't replace RSS UX). Paperless-ngx — OCR archive (tax/medical/IDs/legal/journal); primary PDF intake.
- Seafile — private cloud (supplements Google Drive). Syncthing (Docker) — p2p sync (Obsidian backup mirror to phone, Pixel photo intake before Immich). Immich — photos (tool locked; Ente/PhotoStructure not added; deployment timing open per the Photo strategy row in `architecture/15-open-questions.md` §15; Google Photos stays primary).
- AI organizer — watches `Seafile Inbox/`, local Qwen 3.8 Flash (Gideon_AI) routes files (Seafile Inbox can hold S3 documents; Anthropic never sees file contents).
- Radicale (Docker) at `caldav.thecol.in` — CalDAV/CardDAV, ~50MB Python; syncs alongside Google Calendar via DAVx5 on Pixel; primary if leaving Google. Foundation for planned `mcp-calendar` (S2) and Phase 6 contacts table (homelab `contacts` table is the CRM — Monica cut May 2026, `architecture/15-open-questions.md` §15).
- ActivityWatch cut May 2026: fragmented per-device data, dubious value (`architecture/15-open-questions.md` §15).

### PDF tooling additions
- Gotenberg (Docker, ~100MB RAM) — HTTP API converting HTML/Office/Markdown to PDF; n8n receipt pipeline uses it for Gmail receipts before Paperless ingestion.

### SMTP relay
- Postfix (Docker, null-client relay) — n8n / *arr / system notifications to Google Workspace SMTP; one virtual user per service (`n8n@`, `arr@`, `system@`), avoiding SMTP credential sprawl in Vaultwarden.

### Voice
See Voice above (Wyoming Whisper/Piper cut May 2026, `architecture/15-open-questions.md` §15: Google Home → HA Assist covers in-home voice; self-hosted stack was a never-happening "offline alternative"). Whisper-large-v3 voice-note transcription (Gideon_AI, messaging playbook) stays in scope; cut applies only to HA voice-assistant path.

### Backup
- Restic → Backblaze B2 (encrypted, dedup, point-in-time); replaces rclone/Duplicacy (locked). autorestic schedules Restic.
- Kopia → Hetzner Storage Box (~$4/mo), own scheduler — different repo format, bug surface, provider; avoids all eggs in one B2 basket.
- Scope: Vaultwarden DB + monthly export, Paperless docs, Seafile data, HA config, Obsidian vault, all Docker compose + .env, AdGuard config, n8n workflows + encryption key, Postgres dumps for receipts/messages/biometrics/Firefly/food (per playbooks + `architecture/06-cross-machine-systems.md` §6.4 + `architecture/06-cross-machine-systems.md` §6.6), Forgejo data + repos, Karakeep DB, Radicale data.
- Restic key + Kopia key + Authy backup password + Vaultwarden master + n8n encryption key -> single recovery bundle, Shamir 2-of-3 per `architecture/07-data-governance-privacy.md` §7.5.
- Restore drills: weekly random-file (systemd timer); quarterly full-tree; yearly cold restore from paper Shamir (cadence defined here).

### Remote desktop layer (three methods, all on colinade)
Base: XFCE (~300MB idle), no display manager (XFCE launched by vncserver@1.service for the install ADMIN_USER), TigerVNC on display `:1` (port 5901, localhost-bound). All three can run simultaneously; three because access contexts differ (client app vs tailnet-only vs browser-only).

|Method|Client / device|Port / path|Use case|
|---|---|---|---|
|1. RustDesk (daily driver)|RustDesk client on colinade + Mac (M1 personal, M4 work where allowed), iPhone, Android, Windows, Linux|Self-hosted Docker relay on colinade; hbbs 21115, 21116 (tcp+udp), 21118; hbbr 21117, 21119 (Tailscale/LAN only; no GT6 forward); `remote.thecol.in` (CF Tunnel for rendezvous; relay direct via Tailscale/LAN)|Best WAN performance; audio, clipboard, file transfer; zero data leaves your domain. Relay dies -> Method 2|
|2. Tailscale + VNC (no-install fallback)|macOS Finder → Connect to Server → first `ssh -L 5901:localhost:5901 <admin>@colinade`, then `vnc://localhost:5901`; iOS Jump Desktop / RealVNC Viewer; Linux Remmina / TigerVNC viewer|TigerVNC bound to localhost only (-localhost yes), reached via SSH tunnel over Tailscale (not LAN, not public)|When RustDesk broken/uninstallable; native Mac Screen Sharing. Slower over WAN, no audio, basic clipboard, no file transfer. Tailscale down -> Method 3|
|3. KasmVNC (browser-only)|Any browser|Docker on colinade, `desktop.thecol.in` behind Cloudflare Access (SSO + TOTP: email magic link / Google OAuth)|Work laptop (no installs beyond Claude Desktop/Code and one approved AckTalk agent program, `architecture/02-network.md` §2), hotel kiosks, friend's machines. Worst performance; dies if CF Tunnel down|

XFCE apps: Bambu Studio (Flatpak, headless slicing without Mac), OrcaSlicer (Flatpak), Firefox, VS Code, Thunar, htop / btop / glances, all `architecture/05-gideon-beast-stack.md` §5b user-specified apps, standard XFCE utilities.

Hardening: TigerVNC bound to localhost only (SSH tunnel over Tailscale; never 0.0.0.0); KasmVNC behind Cloudflare Access, never directly exposed; RustDesk relay uses encryption keys (not trust-on-first-use); all three require tailnet membership OR Cloudflare Access SSO — nothing publicly reachable without auth.

