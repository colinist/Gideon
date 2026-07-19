# Project Gideon — Documentation Index

Companion to `thecolinsourceoftruth.md`. One canonical docs URL per tool, grouped to match the source of truth sections. Where a project's primary docs live on a GitHub README/wiki rather than a hosted site, that's noted.

**LinuxServer.io image-specific notes** (PUID/PGID, mount conventions): https://docs.linuxserver.io
**Servarr-stack universal docs** (apply across Sonarr/Radarr/Lidarr/Prowlarr): https://wiki.servarr.com

---

## §3 Gideon_AI — base layer

### Container runtime + management

- Docker Engine — https://docs.docker.com/engine/
- Docker Compose v2 — https://docs.docker.com/compose/
- Diun (notify-only update checker) — https://crazymax.dev/diun/
- Autoheal (restart unhealthy containers) — https://github.com/willfarrell/docker-autoheal
- Portainer CE — https://docs.portainer.io
- docker-socket-proxy (Tecnativa) — https://github.com/Tecnativa/docker-socket-proxy

### OS / system

- Debian 12 admin guide — https://www.debian.org/doc/manuals/debian-handbook/
- systemd — https://www.freedesktop.org/software/systemd/man/
- UFW — https://help.ubuntu.com/community/UFW
- fail2ban — https://github.com/fail2ban/fail2ban/wiki
- unattended-upgrades — https://wiki.debian.org/UnattendedUpgrades
- LUKS / cryptsetup — https://gitlab.com/cryptsetup/cryptsetup/-/wikis/home

### Networking

- AdGuard Home — https://github.com/AdguardTeam/AdGuardHome/wiki
- Tailscale — https://tailscale.com/kb
- cloudflared (Tunnel daemon) — https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/
- ddclient — https://github.com/ddclient/ddclient
- Caddy (reverse proxy + DNS-01) — https://caddyserver.com/docs/
- Caddy Cloudflare DNS plugin — https://github.com/caddy-dns/cloudflare

### Power

- apcupsd manual — http://www.apcupsd.org/manual/

### Media servers

- Plex Media Server support — https://support.plex.tv
- Plex hardware transcoding (VAAPI) — https://support.plex.tv/articles/115002178853-using-hardware-accelerated-streaming/
- **Plexamp** (mobile + web music player, Plex Pass) — https://plexamp.com
- **Plex Library Sharing (per-library access control)** — https://support.plex.tv/articles/200280657-managed-users-shared-server-access/ (the mechanism that hides `Movies 4K` from non-Colin users)
- **Plex remote streaming quality cap** — https://support.plex.tv/articles/limit-streaming-quality-on-remote-networks/
- Jellyfin — https://jellyfin.org/docs/
- Tautulli wiki — https://github.com/Tautulli/Tautulli/wiki
- Streamystats — https://github.com/fredrikburmester/streamystats
- Watchstate wiki — https://github.com/arabcoders/watchstate/wiki

### *arr stack

- Sonarr — https://wiki.servarr.com/sonarr
- Radarr — https://wiki.servarr.com/radarr
- **Radarr dual-instance setup (1080p + 4K)** — https://trash-guides.info/Radarr/Radarr-setup-quality-profiles/ (TRaSH's "Multiple Movie Versions" guide is the canonical pattern for Movies + Movies 4K)
- **TRaSH 4K HDR Remux release profile** — https://trash-guides.info/Radarr/Radarr-setup-quality-profiles-hdr/
- Lidarr — https://wiki.servarr.com/lidarr
- **TRaSH-Guides Lidarr quality profiles** — https://trash-guides.info/Lidarr/Lidarr-setup-quality-profiles/
- **beets (music tagger + library manager)** — https://beets.readthedocs.io
- **MusicBrainz Picard** (manual fallback for ambiguous cases) — https://picard.musicbrainz.org/docs/
- **Last.fm API** (for AI taste-signal feed) — https://www.last.fm/api
- **web-scrobbler** (browser extension scrobbling YT Music + many others) — https://github.com/web-scrobbler/web-scrobbler
- **ytmusicapi** (unofficial YT Music Python client — used for nightly playlist sync to Lidarr) — https://ytmusicapi.readthedocs.io
- **Pano Scrobbler** (Android scrobbler for YT Music + Spotify + others) — https://github.com/kawaiiDango/pano-scrobbler
- Prowlarr — https://wiki.servarr.com/prowlarr
- Bazarr wiki — https://wiki.bazarr.media
- Notifiarr docs — https://notifiarr.wiki (also https://docs.notifiarr.com)
- TRaSH-Guides (the upstream profiles Notifiarr syncs) — https://trash-guides.info
- Overseerr — https://docs.overseerr.dev
- **Overseerr 4K request setup** — https://docs.overseerr.dev/using-overseerr/settings#4k-requests (dual Radarr config, per-user 4K permissions)
- Jellyseerr — https://docs.jellyseerr.dev
- Unpackerr — https://unpackerr.zip
- Decluttarr — https://github.com/ManiMatter/decluttarr
- FlareSolverr — https://github.com/FlareSolverr/FlareSolverr
- cbr2cbz — https://github.com/cbr2cbz/cbr2cbz (verify this matches the LSIO container you choose; there are multiple forks)
- Kometa — https://kometa.wiki
- Posterizarr — https://github.com/fscorrupt/Posterizarr
- Wizarr — https://docs.wizarr.dev
- Maintainerr — https://docs.maintainerr.info
- Janitorr — https://github.com/Schaka/janitorr (README is the manual)
- Pulsarr — https://github.com/jamcalli/Pulsarr
- Subgen — https://github.com/McCloudS/subgen
- Bazarr Whisper provider — https://wiki.bazarr.media/AdditionalConfiguration/Whisper-Provider/

### Downloaders

- SABnzbd wiki — https://sabnzbd.org/wiki/
- qBittorrent wiki — https://github.com/qbittorrent/qBittorrent/wiki
- Newshosting (provider portal/help) — https://www.newshosting.com/help/
- NZBgeek — https://nzbgeek.info (account/help inside login)

### Comics + ebooks

- Mylar3 wiki — https://github.com/mylar3/mylar3/wiki
- Kavita wiki — https://wiki.kavitareader.com
- Calibre manual — https://manual.calibre-ebook.com
- calibre-web — https://github.com/janeczku/calibre-web/wiki

### Auto-transcoding

- Tdarr docs — https://docs.tdarr.io

### YouTube archival

- Tube Archivist — https://docs.tubearchivist.com
- Pinchflat (alternative) — https://github.com/kieraneglin/pinchflat

### AI brain (local)

- Ollama — https://github.com/ollama/ollama/tree/main/docs
- Open WebUI — https://docs.openwebui.com
- AnythingLLM — https://docs.anythingllm.com
- mem0 — https://docs.mem0.ai
- LiteLLM — https://docs.litellm.ai
- LiteLLM routing/policies — https://docs.litellm.ai/docs/routing
- Anthropic API (Sonnet/Haiku via LiteLLM) — https://docs.claude.com
- bge-m3 model card — https://huggingface.co/BAAI/bge-m3
- Qwen3 — https://qwen.readthedocs.io
- Whisper-large-v3 (voice-note transcription on Gideon_Beast) — https://github.com/openai/whisper
- SearXNG (self-hosted metasearch — web search subsystem) — https://docs.searxng.org
- Open WebUI web search — https://docs.openwebui.com/category/-web-search
- mcp-searxng — https://github.com/ihor-sokoliuk/mcp-searxng
- Qwen-VL / Qwen3-VL (vision-language model, Phase 2 stretch) — https://github.com/QwenLM/Qwen2.5-VL

### Productivity

- Vaultwarden wiki — https://github.com/dani-garcia/vaultwarden/wiki
- Obsidian Self-hosted LiveSync — https://github.com/vrtmrz/obsidian-livesync
- CouchDB docs — https://docs.couchdb.org
- Mealie — https://docs.mealie.io
- Linkding — https://linkding.link/
- Miniflux docs — https://miniflux.app/docs/
- Readeck — https://readeck.org/en/docs/
- ArchiveBox — https://docs.archivebox.io
- Paperless-ngx — https://docs.paperless-ngx.com
- Seafile manual — https://manual.seafile.com
- Immich — https://immich.app/docs

### PDF tooling

- Stirling-PDF — https://docs.stirlingpdf.com (also https://github.com/StirlingTools/Stirling-PDF)
- OCRmyPDF — https://ocrmypdf.readthedocs.io
- Okular handbook — https://docs.kde.org/stable5/en/okular/okular/index.html
- Xournal++ — https://xournalpp.github.io/guide/
- pdftk-java — https://gitlab.com/pdftk-java/pdftk
- poppler-utils (`pdftotext`, `pdfinfo`, etc.) — https://poppler.freedesktop.org

### Office

- LibreOffice documentation — https://documentation.libreoffice.org
- OnlyOffice Document Server — https://helpcenter.onlyoffice.com/installation/docs-community-index.aspx
- OnlyOffice Desktop Editors — https://helpcenter.onlyoffice.com/userguides/desktop-editors.aspx

### Smart home

- Home Assistant — https://www.home-assistant.io/docs/
- HACS — https://hacs.xyz/docs/use/
- ha-bambulab — https://github.com/greghesp/ha-bambulab
- HA native MCP server — https://www.home-assistant.io/integrations/mcp_server/
- homeassistant-ai/ha-mcp — https://github.com/homeassistant-ai/ha-mcp
- Mosquitto — https://mosquitto.org/documentation/
- APC UPS HA integration (apcupsd) — https://www.home-assistant.io/integrations/apcupsd/

### 3D printing support

- Spoolman — https://github.com/Donkie/Spoolman/wiki
- OctoEverywhere help — https://octoeverywhere.com/help

### Workflow automation

- n8n — https://docs.n8n.io
- n8n Postgres node — https://docs.n8n.io/integrations/builtin/credentials/postgres/
- Forgejo — https://forgejo.org/docs/latest/
- Forgejo Actions — https://forgejo.org/docs/latest/user/actions/
- SOPS — https://github.com/getsops/sops
- age (file encryption) — https://github.com/FiloSottile/age

### Security

- CrowdSec — https://docs.crowdsec.net
- CrowdSec Cloudflare Workers Bouncer — https://docs.crowdsec.net/u/bouncers/cloudflare-workers/
- Falco — https://falco.org/docs/
- Falcosidekick — https://github.com/falcosecurity/falcosidekick
- Falco rules (community) — https://github.com/falcosecurity/rules
- ntopng (network flow visibility) — https://www.ntop.org/guides/ntopng/
- Syft (SBOM generation) — https://github.com/anchore/syft
- Grype (vulnerability scanner) — https://github.com/anchore/grype
- OSV-Scanner — https://github.com/google/osv-scanner
- Cosign — https://docs.sigstore.dev/cosign/overview/
- Lynis — https://cisofy.com/lynis/
- Authy (TOTP — primary 2FA per §7.5) — https://authy.com/help/
- Bitwarden Passkeys (Vaultwarden as passkey provider per §7.5) — https://bitwarden.com/help/storing-passkeys/
- WebAuthn (reference for passkey-supporting sites) — https://webauthn.guide
- Tailnet Lock — https://tailscale.com/kb/1226/tailnet-lock
- Cloudflare Access JWT validation — https://developers.cloudflare.com/cloudflare-one/identity/authorization-cookie/validating-json/
- Cloudflare Registrar (lock + DNSSEC + CAA) — https://developers.cloudflare.com/registrar/
- Google Workspace Advanced Protection — https://landing.google.com/advancedprotection/
- Shamir Secret Sharing (`ssss-split`) — http://point-at-infinity.org/ssss/

### Observability

- Homepage (gethomepage.dev) — https://gethomepage.dev/
- Uptime Kuma — https://github.com/louislam/uptime-kuma/wiki
- Beszel — https://beszel.dev
- Scrutiny — https://github.com/AnalogJ/scrutiny
- Loki — https://grafana.com/docs/loki/latest/
- Grafana Alloy (replacement for Promtail) — https://grafana.com/docs/alloy/latest/
- Promtail (still supported) — https://grafana.com/docs/loki/latest/send-data/promtail/
- Dozzle — https://dozzle.dev
- ntfy (self-hosted) — https://docs.ntfy.sh
- Metabase (dashboards for Postgres, used by all three playbooks) — https://www.metabase.com/docs/
- Langfuse (LLM observability) — https://langfuse.com/docs

### Backup

- Restic — https://restic.readthedocs.io
- autorestic — https://autorestic.vercel.app
- Kopia (parallel backup) — https://kopia.io/docs/
- Backblaze B2 API/CLI — https://www.backblaze.com/docs/cloud-storage
- Hetzner Storage Box — https://docs.hetzner.com/robot/storage-box/

### Productivity additions (May 2026)

- Karakeep (replaces Linkding/Readeck/ArchiveBox) — https://docs.karakeep.app/
- Syncthing — https://docs.syncthing.net/
- Radicale (CalDAV/CardDAV) — https://radicale.org/v3.html
- DAVx5 (Android DAV sync client) — https://www.davx5.com/manual/
- Gotenberg (HTML/Office → PDF API) — https://gotenberg.dev/docs/getting-started/introduction
- Postfix as null-client relay — http://www.postfix.org/STANDARD_CONFIGURATION_README.html#null_client
- Firefly III (personal finance, Phase 4 / §6.4) — https://docs.firefly-iii.org
- Firefly III Data Importer — https://docs.firefly-iii.org/references/data-importer/
- mcp-server-firefly-iii (fabianonetto) — https://github.com/fabianonetto/mcp-server-firefly-iii

### Voice

- Home Assistant Assist — https://www.home-assistant.io/voice_control/ (Google Home → HA Assist is the in-home voice path)
- *Wyoming Whisper/Piper for HA voice — cut May 2026 (see source-of-truth §15). Whisper-large-v3 for voice-note transcription is a separate pipeline — see the messaging playbook references below.*

### Remote desktop layer

- XFCE docs — https://docs.xfce.org
- LightDM — https://wiki.archlinux.org/title/LightDM (most thorough community ref)
- TigerVNC — https://tigervnc.org/doc/
- RustDesk — https://rustdesk.com/docs/en/
- RustDesk self-hosted server (hbbs/hbbr) — https://rustdesk.com/docs/en/self-host/
- KasmVNC — https://kasmweb.com/kasmvnc/docs/master/index.html

### Desktop apps installed on Gideon_AI

(Most of these are duplicated on Gideon_Beast — see §5b below for canonical links)

---

## §4 coliNAS — storage layer

- UGOS Pro (vendor docs are thin; community knowledge base) — https://nas.ugreen.com (and https://www.reddit.com/r/UgreenNASync/wiki for community)
- mergerfs — https://github.com/trapexit/mergerfs (README is the manual)
- SnapRAID manual — https://www.snapraid.it/manual
- snapraid-aio-script — https://github.com/auanasgheps/snapraid-aio-script
- snapraid-runner (alternative) — https://github.com/Chronial/snapraid-runner
- NFS (kernel server) — https://wiki.archlinux.org/title/NFS and https://linux-nfs.org
- rsnapshot — https://rsnapshot.org/rsnapshot.html
- smartmontools — https://www.smartmontools.org/wiki/Documentation
- badblocks — https://man7.org/linux/man-pages/man8/badblocks.8.html
- rsync — https://download.samba.org/pub/rsync/rsync.1

---

## §5 Gideon_Beast (NUC11 Beast Canyon) — workstation + GPU node

### OS / desktop

- Bazzite — https://docs.bazzite.gg
- rpm-ostree — https://coreos.github.io/rpm-ostree/
- GNOME user docs — https://help.gnome.org
- Dash to Dock — https://micheleg.github.io/dash-to-dock/
- AppIndicator/KStatusNotifierItem Support — https://extensions.gnome.org/extension/615/appindicator-support/
- Caffeine GNOME extension — https://github.com/eonpatapon/gnome-shell-extension-caffeine

### Gaming

- Steam support — https://help.steampowered.com
- Proton-GE — https://github.com/GloriousEggroll/proton-ge-custom
- Lutris docs — https://docs.lutris.net
- Heroic Games Launcher — https://heroicgameslauncher.com (docs in repo wiki: https://github.com/Heroic-Games-Launcher/HeroicGamesLauncher/wiki)
- ProtonUp-Qt — https://github.com/DavidoTek/ProtonUp-Qt
- MangoHud — https://github.com/flightlessmango/MangoHud
- Gamescope — https://github.com/ValveSoftware/gamescope
- Sunshine (game-stream host on Gideon_Beast) — https://docs.lizardbyte.dev/projects/sunshine/
- Moonlight (game-stream client — NVIDIA Shield) — https://moonlight-stream.org

### NVIDIA / CUDA

- NVIDIA driver docs — https://docs.nvidia.com/datacenter/tesla/driver-installation-guide/
- CUDA Toolkit — https://docs.nvidia.com/cuda/
- NVENC (encoding capabilities by GPU) — https://developer.nvidia.com/video-encode-and-decode-gpu-support-matrix-new
- Distrobox (for Resolve container on Bazzite) — https://distrobox.it

### Gideon_Beast-specific tooling

- Tdarr Node setup — https://docs.tdarr.io/docs/installation/docker/node-only
- Ollama Docker (GPU) — https://hub.docker.com/r/ollama/ollama

---

## §5b User-specified apps

- Handbrake docs — https://handbrake.fr/docs/
- LibreOffice — https://documentation.libreoffice.org
- Blender manual — https://docs.blender.org/manual/en/latest/
- BlenderMCP — https://github.com/ahujasid/blender-mcp
- OpenSCAD — https://openscad.org/documentation.html
- GIMP 3.0 docs — https://docs.gimp.org
- Krita docs — https://docs.krita.org
- DaVinci Resolve manuals — https://www.blackmagicdesign.com/products/davinciresolve/training (PDFs at https://www.blackmagicdesign.com/support/family/davinci-resolve-and-fusion)
- MakeResolveDeb — https://www.danieltufvesson.com/makeresolvedeb (community tool)
- VLC docs — https://docs.videolan.me/vlc-user/3.0/en/
- mpv manual — https://mpv.io/manual/stable/
- Celluloid — https://celluloid-player.github.io
- Warp Terminal docs — https://docs.warp.dev
- Warp MCP support — https://docs.warp.dev/agents/mcp
- Bambu Studio wiki — https://github.com/bambulab/BambuStudio/wiki
- OrcaSlicer wiki — https://github.com/SoftFever/OrcaSlicer/wiki

---

## §6 Cross-machine systems

### MCP foundation

- Model Context Protocol spec + intro — https://modelcontextprotocol.io
- Anthropic-maintained MCP servers — https://github.com/modelcontextprotocol/servers
- Cloudflare Workers — https://developers.cloudflare.com/workers/
- Cloudflare MCP server (Anthropic-built, manage CF resources) — https://github.com/cloudflare/mcp-server-cloudflare
- Cloudflare Access for OAuth/SSO — https://developers.cloudflare.com/cloudflare-one/identity/

### Specific MCPs locked in

- niavasha/plex-mcp-server — https://github.com/niavasha/plex-mcp-server (verify exact path; multiple Plex MCPs exist)
- HA native MCP server — https://www.home-assistant.io/integrations/mcp_server/
- homeassistant-ai/ha-mcp — https://github.com/homeassistant-ai/ha-mcp
- schwarztim/bambu-mcp — https://github.com/schwarztim/bambu-mcp (verify exact path)
- cyanheads/obsidian-mcp-server — https://github.com/cyanheads/obsidian-mcp-server
- aplaceforallmystuff/mcp-arr — https://github.com/aplaceforallmystuff/mcp-arr (verify)
- Filesystem MCP (Anthropic) — https://github.com/modelcontextprotocol/servers/tree/main/src/filesystem
- GitHub MCP — https://github.com/github/github-mcp-server

> *Note: Verify each of the username-prefixed MCP repos against the live registry before pinning. The four marked "verify" came from the source of truth — confirm the exact org/repo before committing, since MCP repos churn.*

---

## §7 Data governance and privacy policy

This section's policies are reference-only — implementation details live in the playbooks. These docs help when actually building the enforcement layer.

- LiteLLM custom callbacks (for routing decisions per §7.2) — https://docs.litellm.ai/docs/observability/custom_callback
- LiteLLM proxy server hooks — https://docs.litellm.ai/docs/proxy/call_hooks
- Cloudflare Access JWT validation — https://developers.cloudflare.com/cloudflare-one/identity/authorization-cookie/validating-json/
- Cloudflare Access policies + groups — https://developers.cloudflare.com/cloudflare-one/policies/access/
- Cloudflare service tokens (machine-to-machine) — https://developers.cloudflare.com/cloudflare-one/identity/service-tokens/
- Postgres pg_cron (for nightly retention purges) — https://github.com/citusdata/pg_cron
- Postgres TTL via pg_partman (alternative for time-series) — https://github.com/pgpartman/pg_partman

---

## §8 Cloudflare role

- Cloudflare DNS — https://developers.cloudflare.com/dns/
- Cloudflare Tunnel — https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/
- Cloudflare Access (Zero Trust) — https://developers.cloudflare.com/cloudflare-one/policies/access/
- Cloudflare Workers — https://developers.cloudflare.com/workers/
- Workers pricing — https://developers.cloudflare.com/workers/platform/pricing/
- CrowdSec Cloudflare Workers Bouncer — https://docs.crowdsec.net/u/bouncers/cloudflare-workers/
- Service tokens (machine-to-machine for Claude on work laptop) — https://developers.cloudflare.com/cloudflare-one/identity/service-tokens/

---

## Hardware / firmware references

- Gideon_AI (Minisforum AI X1 Pro-370) product page — https://store.minisforum.com (manuals download under product)
- coliNAS (UGREEN DXP8800 Plus) — https://www.ugreen.com (support → downloads)
- ASUS ROG Rapture GT6 + VPN Fusion — https://www.asus.com/networking-iot-servers/whole-home-mesh-wifi-system/zenwifi-wifi-6/rog-rapture-gt6/helpdesk/ and https://www.asus.com/support/faq/1042478/
- APC Back-UPS Pro BR1500MS2 — https://www.apc.com/us/en/product/BR1500MS2/
- goCoax MA2500D — https://www.gocoax.com/support
- Netgear MS305 — https://www.netgear.com/support/product/MS305
- AT&T BGW210/BGW320 IP Passthrough — https://www.att.com/support/article/u-verse-high-speed-internet/KM1010030/ (model varies)
- Bambu Lab printer + LAN/developer mode — https://wiki.bambulab.com (LAN mode: https://wiki.bambulab.com/en/general/local-network)
- Gideon_Beast (NUC11 Beast Canyon) — https://www.intel.com/content/www/us/en/products/sku/205914/intel-nuc-11-extreme-kit-nuc11btmi9/specifications.html
- Seagate Exos X20 — https://www.seagate.com/products/enterprise-drives/exos/exos-x/
- Omron Evolv BP monitor (Phase 5, biometrics playbook §B1.3) — https://omronhealthcare.com
- ~~Yubikey 5C NFC~~ — *no hardware key in this build; see Authy + Vaultwarden Passkeys under §Security*

---

## Receipt / messaging / biometrics / nutrition pipeline references

### Matrix + bridges (messaging playbook)

- Matrix protocol — https://matrix.org/docs/
- Synapse homeserver — https://element-hq.github.io/synapse/latest/
- mautrix-whatsapp — https://docs.mau.fi/bridges/go/whatsapp/index.html
- mautrix-gmessages — https://docs.mau.fi/bridges/go/gmessages/index.html
- Element web client — https://element.io/help

### Health Connect + bridges (biometrics playbook)

- Android Health Connect — https://developer.android.com/health-and-fitness/guides/health-connect
- Google Fit (consumer app) — https://www.google.com/fit/
- Fitbit (Pixel Watch data via the `colinist@gmail.com` workaround per biometrics playbook §2) — https://www.fitbit.com
- HealthConnect_to_HomeAssistant bridge — ⚠️ **verify repo before pinning — cited three ways across docs.** Biometrics playbook §B2 and the May-21 patch say `AyraHikari/HealthConnect_to_HomeAssistant` (https://github.com/AyraHikari/HealthConnect-to-HomeAssistant); this index previously listed `wesnel/healthconnect_to_homeassistant`. Confirm the live owner + hyphen-vs-underscore at install.
- Omron Connect (Omron Evolv BP pairing + cloud sync to Google Fit) — https://omronhealthcare.com/connected-health/
- Heart Analyzer (Wear OS, Phase B4) — https://heartanalyzer.app
- Sleep as Android (Phase B4) — https://sleep.urbandroid.org

### Nutrition pipeline (nutrition playbook)

- `nutrition-integration-playbook.md` — local-first food/nutrition pipeline. Four input paths (Mealie cook-time / barcode-label OCR / receipt-extension / photo+VLM) → `food_log` → `biometric_daily` rollup. New 2026-05-21.
- OpenFoodFacts (public food DB, daily JSONL dumps, mirrored on coliNAS) — https://world.openfoodfacts.org/data
- USDA FoodData Central (US-gov food DB, quarterly CSV dumps, mirrored on coliNAS) — https://fdc.nal.usda.gov/download-datasets
- Nutritionix API (chain-restaurant menus + natural-language nutrition queries; cloud, free tier 200 req/day) — https://developer.nutritionix.com/docs/v2

### Postgres + analytics (used by all playbooks)

- Postgres docs — https://www.postgresql.org/docs/
- pgvector (embedding columns for semantic search) — https://github.com/pgvector/pgvector
- pg_cron (scheduled retention purges) — https://github.com/citusdata/pg_cron

### Receipt-specific

- Adobe Document Cloud (one-time bulk export) — https://helpx.adobe.com/document-cloud.html
- Uber privacy data request — https://privacy.uber.com
- Venmo privacy data request — https://help.venmo.com/hc/en-us/articles/360046302234-Request-Account-History

---

## Things deliberately not linked (and why)

- Recyclarr — locked OFF in your stack; intentionally omitted to avoid temptation
- Watchtower — locked OFF (auto-update risk); use Diun
- gluetun — locked OFF (router-level VPN replaces it)
- Pi-hole — superseded by AdGuard Home

---

## Suggested workflow for using this index

1. When you start a phase from §12 of the source of truth, open this file alongside it.
2. For each tool in that phase, the canonical doc URL above is your first read — usually a Quickstart/Install page covers the Docker-compose case.
3. For LSIO-image-based containers (most of the *arr stack, Bazarr, Calibre, etc.), supplement with https://docs.linuxserver.io for PUID/PGID and mount conventions before you write the compose file.
4. For *arr-stack-specific best practices (quality profiles, naming, recyclarr/notifiarr config), TRaSH-Guides is the operational manual: https://trash-guides.info
5. For Phase 3 (sensitive-data infrastructure / data-governance enforcement), the LiteLLM and Cloudflare Access JWT links under §7 are the implementation references.

---

*Last updated: 2026-07-19 (nutrition playbook + OpenFoodFacts/USDA/Nutritionix/Fitbit/Omron added; HealthConnect bridge repo flagged for verification. Prior: 2026-05-17 Firefly/SearXNG/Sunshine/ntopng added, Wazuh/Monica/ActivityWatch/Wyoming-voice removed). Originally built 2026-05-03. Verify URLs before pinning the MCP repos and the HealthConnect bridge marked "verify" — those namespaces churn faster than the rest of the stack.*
