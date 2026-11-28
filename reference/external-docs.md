# Project Gideon — Documentation Index

Companion to `architecture/`. One canonical docs URL per tool, grouped by source-of-truth section; where primary docs are a GitHub README/wiki, the link is that.

LinuxServer.io image-specific notes (PUID/PGID, mount conventions): https://docs.linuxserver.io
Servarr-stack universal docs (apply across Sonarr/Radarr/Lidarr/Prowlarr): https://wiki.servarr.com
## §3 colinade — base layer (services backbone)
### Container runtime + management
Docker Engine https://docs.docker.com/engine/; Docker Compose v2 https://docs.docker.com/compose/; Diun (notify-only) https://crazymax.dev/diun/; Autoheal https://github.com/willfarrell/docker-autoheal; Portainer CE https://docs.portainer.io; docker-socket-proxy https://github.com/Tecnativa/docker-socket-proxy
### OS / system
Debian admin handbook (Debian 13 Trixie) https://www.debian.org/doc/manuals/debian-handbook/; systemd https://www.freedesktop.org/software/systemd/man/; UFW https://help.ubuntu.com/community/UFW; fail2ban https://github.com/fail2ban/fail2ban/wiki; unattended-upgrades https://wiki.debian.org/UnattendedUpgrades; LUKS / cryptsetup https://gitlab.com/cryptsetup/cryptsetup/-/wikis/home
### Networking
AdGuard Home https://github.com/AdguardTeam/AdGuardHome/wiki; Tailscale https://tailscale.com/kb; cloudflared (Tunnel daemon) https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/; ddclient https://github.com/ddclient/ddclient; Caddy (reverse proxy + DNS-01) https://caddyserver.com/docs/; Caddy Cloudflare DNS plugin https://github.com/caddy-dns/cloudflare
### Power
apcupsd manual http://www.apcupsd.org/manual/
### Media servers
Plex Media Server support https://support.plex.tv; Plex hardware transcoding (VAAPI) https://support.plex.tv/articles/115002178853-using-hardware-accelerated-streaming/; Plexamp (mobile + web music player, Plex Pass) https://plexamp.com; Plex Library Sharing (per-library access control; hides `Movies 4K` from non-Colin users) https://support.plex.tv/articles/200280657-managed-users-shared-server-access/; Plex remote streaming quality cap https://support.plex.tv/articles/limit-streaming-quality-on-remote-networks/; Jellyfin https://jellyfin.org/docs/; Tautulli wiki https://github.com/Tautulli/Tautulli/wiki; Streamystats https://github.com/fredrikburmester/streamystats; Watchstate wiki https://github.com/arabcoders/watchstate/wiki
### *arr stack
Sonarr https://wiki.servarr.com/sonarr; Radarr https://wiki.servarr.com/radarr; Radarr dual-instance setup (1080p + 4K; TRaSH "Multiple Movie Versions" is the canonical Movies + Movies 4K pattern) https://trash-guides.info/Radarr/Radarr-setup-quality-profiles/; TRaSH 4K HDR Remux release profile https://trash-guides.info/Radarr/Radarr-setup-quality-profiles-hdr/; Lidarr https://wiki.servarr.com/lidarr; TRaSH-Guides Lidarr quality profiles https://trash-guides.info/Lidarr/Lidarr-setup-quality-profiles/; beets https://beets.readthedocs.io; MusicBrainz Picard (fallback) https://picard.musicbrainz.org/docs/; Last.fm API https://www.last.fm/api; web-scrobbler https://github.com/web-scrobbler/web-scrobbler; ytmusicapi (nightly playlist sync to Lidarr) https://ytmusicapi.readthedocs.io; Pano Scrobbler https://github.com/kawaiiDango/pano-scrobbler; Prowlarr https://wiki.servarr.com/prowlarr; Bazarr wiki https://wiki.bazarr.media; Notifiarr docs https://notifiarr.wiki (also https://docs.notifiarr.com); TRaSH-Guides https://trash-guides.info; Overseerr https://docs.overseerr.dev; Overseerr 4K request setup (dual Radarr config, per-user 4K permissions) https://docs.overseerr.dev/using-overseerr/settings#4k-requests; Jellyseerr https://docs.jellyseerr.dev; Unpackerr https://unpackerr.zip; Decluttarr https://github.com/ManiMatter/decluttarr; FlareSolverr https://github.com/FlareSolverr/FlareSolverr; cbr2cbz https://github.com/cbr2cbz/cbr2cbz (verify; multiple forks); Kometa https://kometa.wiki; Posterizarr https://github.com/fscorrupt/Posterizarr; Wizarr https://docs.wizarr.dev; Maintainerr https://docs.maintainerr.info; Janitorr https://github.com/Schaka/janitorr; Pulsarr https://github.com/jamcalli/Pulsarr; Subgen (must call Gideon_AI's Whisper endpoint over the tailnet; no Whisper inference on colinade) https://github.com/McCloudS/subgen; Bazarr Whisper provider https://wiki.bazarr.media/AdditionalConfiguration/Whisper-Provider/
### Downloaders
SABnzbd wiki https://sabnzbd.org/wiki/; qBittorrent wiki https://github.com/qbittorrent/qBittorrent/wiki; Newshosting https://www.newshosting.com/help/; NZBgeek https://nzbgeek.info
### Comics + ebooks
Mylar3 wiki https://github.com/mylar3/mylar3/wiki; Kavita wiki https://wiki.kavitareader.com; Calibre manual https://manual.calibre-ebook.com; calibre-web https://github.com/janeczku/calibre-web/wiki
### Auto-transcoding
Tdarr docs https://docs.tdarr.io
### YouTube archival
Tube Archivist https://docs.tubearchivist.com; Pinchflat (alternative) https://github.com/kieraneglin/pinchflat
### AI brain (local)
Inference (Ollama, models, Whisper, VLM, bge-m3) runs on Gideon_AI (`architecture/03b-gideon-ai-stack.md` §3b); LiteLLM, Open WebUI, mem0, SearXNG run on colinade. Interim stopgap before the M5 Max arrives: Ollama + Qwen3-14B on colinade (`architecture/15-open-questions.md` §15).
Open WebUI https://docs.openwebui.com; AnythingLLM https://docs.anythingllm.com; mem0 https://docs.mem0.ai; LiteLLM https://docs.litellm.ai; LiteLLM routing/policies https://docs.litellm.ai/docs/routing; Anthropic API (Sonnet/Haiku via LiteLLM) https://docs.claude.com; SearXNG https://docs.searxng.org; Open WebUI web search https://docs.openwebui.com/category/-web-search; mcp-searxng https://github.com/ihor-sokoliuk/mcp-searxng
### Productivity
Vaultwarden wiki https://github.com/dani-garcia/vaultwarden/wiki; Obsidian Self-hosted LiveSync https://github.com/vrtmrz/obsidian-livesync; CouchDB docs https://docs.couchdb.org; Mealie https://docs.mealie.io; Miniflux docs https://miniflux.app/docs/; Paperless-ngx https://docs.paperless-ngx.com; Seafile manual https://manual.seafile.com; Immich https://immich.app/docs
### PDF tooling
Stirling-PDF https://docs.stirlingpdf.com (also https://github.com/StirlingTools/Stirling-PDF); OCRmyPDF https://ocrmypdf.readthedocs.io; Okular handbook https://docs.kde.org/stable5/en/okular/okular/index.html; Xournal++ https://xournalpp.github.io/guide/; pdftk-java https://gitlab.com/pdftk-java/pdftk; poppler-utils (`pdftotext`, `pdfinfo`) https://poppler.freedesktop.org
### Office
LibreOffice documentation https://documentation.libreoffice.org; OnlyOffice Document Server https://helpcenter.onlyoffice.com/installation/docs-community-index.aspx; OnlyOffice Desktop Editors https://helpcenter.onlyoffice.com/userguides/desktop-editors.aspx
### Smart home
Home Assistant https://www.home-assistant.io/docs/; HACS https://hacs.xyz/docs/use/; ha-bambulab https://github.com/greghesp/ha-bambulab; HA native MCP server https://www.home-assistant.io/integrations/mcp_server/; homeassistant-ai/ha-mcp https://github.com/homeassistant-ai/ha-mcp; Mosquitto https://mosquitto.org/documentation/; APC UPS HA integration (apcupsd) https://www.home-assistant.io/integrations/apcupsd/
### 3D printing support
Spoolman https://github.com/Donkie/Spoolman/wiki; OctoEverywhere help https://octoeverywhere.com/help
### Workflow automation
n8n https://docs.n8n.io; n8n Postgres node https://docs.n8n.io/integrations/builtin/credentials/postgres/; Forgejo https://forgejo.org/docs/latest/; Forgejo Actions https://forgejo.org/docs/latest/user/actions/; SOPS https://github.com/getsops/sops; age https://github.com/FiloSottile/age
### Security
CrowdSec https://docs.crowdsec.net; CrowdSec Cloudflare Workers Bouncer https://docs.crowdsec.net/u/bouncers/cloudflare-workers/; Falco https://falco.org/docs/; Falcosidekick https://github.com/falcosecurity/falcosidekick; Falco rules (community) https://github.com/falcosecurity/rules; ntopng https://www.ntop.org/guides/ntopng/; Syft https://github.com/anchore/syft; Grype https://github.com/anchore/grype; OSV-Scanner https://github.com/google/osv-scanner; Cosign https://docs.sigstore.dev/cosign/overview/; Lynis https://cisofy.com/lynis/; Authy (TOTP, primary 2FA per §7.5) https://authy.com/help/; Bitwarden Passkeys (Vaultwarden as passkey provider per §7.5) https://bitwarden.com/help/storing-passkeys/; WebAuthn https://webauthn.guide; Tailnet Lock https://tailscale.com/kb/1226/tailnet-lock; Cloudflare Access JWT validation https://developers.cloudflare.com/cloudflare-one/identity/authorization-cookie/validating-json/; Registrar lock + DNSSEC: see the current registrar (GoDaddy via Google Workspace); Cloudflare Registrar cannot hold .in (`architecture/15-open-questions.md` §15); Google Workspace Advanced Protection https://landing.google.com/advancedprotection/; Shamir Secret Sharing (`ssss-split`) http://point-at-infinity.org/ssss/
### Observability
Homepage (gethomepage.dev) https://gethomepage.dev/; Uptime Kuma https://github.com/louislam/uptime-kuma/wiki; Beszel https://beszel.dev; Scrutiny https://github.com/AnalogJ/scrutiny; Loki https://grafana.com/docs/loki/latest/; Grafana Alloy (replaces Promtail) https://grafana.com/docs/alloy/latest/; Dozzle https://dozzle.dev; ntfy https://docs.ntfy.sh; Metabase https://www.metabase.com/docs/; Langfuse https://langfuse.com/docs
### Backup
Restic https://restic.readthedocs.io; autorestic https://autorestic.vercel.app; Kopia https://kopia.io/docs/; Backblaze B2 API/CLI https://www.backblaze.com/docs/cloud-storage; Hetzner Storage Box https://docs.hetzner.com/robot/storage-box/
### Productivity additions (May 2026)
Karakeep (replaces Linkding/Readeck/ArchiveBox) https://docs.karakeep.app/; Syncthing https://docs.syncthing.net/; Radicale https://radicale.org/v3.html; DAVx5 https://www.davx5.com/manual/; Gotenberg https://gotenberg.dev/docs/getting-started/introduction; Postfix as null-client relay http://www.postfix.org/STANDARD_CONFIGURATION_README.html#null_client; Firefly III (personal finance, Phase 4 / §6.4) https://docs.firefly-iii.org; Firefly III Data Importer https://docs.firefly-iii.org/references/data-importer/; mcp-server-firefly-iii (fabianonetto) https://github.com/fabianonetto/mcp-server-firefly-iii
### Voice
Home Assistant Assist https://www.home-assistant.io/voice_control/ (Google Home → HA Assist is the in-home voice path); *Wyoming Whisper/Piper for HA voice — cut May 2026 (see `architecture/15-open-questions.md` §15). Whisper-large-v3 voice-note transcription is a separate pipeline (messaging playbook).*
### Remote desktop layer
XFCE docs https://docs.xfce.org; TigerVNC https://tigervnc.org/doc/; RustDesk https://rustdesk.com/docs/en/; RustDesk self-hosted server (hbbs/hbbr) https://rustdesk.com/docs/en/self-host/; KasmVNC https://kasmweb.com/kasmvnc/docs/master/index.html
### Desktop apps installed on colinade
See `architecture/05-gideon-beast-stack.md` §5b (user apps run on both machines; colinade runs them in its XFCE desktop).
## §3b Gideon_AI — AI brain (BOSGAME M5 MAX)
Ollama (on Gideon_AI) https://github.com/ollama/ollama/tree/main/docs; AMD ROCm (GPU compute stack for Gideon_AI's Radeon iGPU) https://rocm.docs.amd.com; bge-m3 model card https://huggingface.co/BAAI/bge-m3; Qwen (primary local LLM Qwen 3.8 Flash on Gideon_AI; Qwen3-14B only as the interim stopgap) https://qwen.readthedocs.io; Qwen3-VL (vision-language model on Gideon_AI) https://github.com/QwenLM/Qwen3-VL; Whisper-large-v3 (voice-note transcription on Gideon_AI) https://github.com/openai/whisper
## §4 coliNAS — storage layer
UGOS Pro https://nas.ugreen.com (and https://www.reddit.com/r/UgreenNASync/wiki); mergerfs https://github.com/trapexit/mergerfs; SnapRAID manual https://www.snapraid.it/manual; snapraid-aio-script https://github.com/auanasgheps/snapraid-aio-script; snapraid-runner (alternative) https://github.com/Chronial/snapraid-runner; NFS (kernel server) https://wiki.archlinux.org/title/NFS and https://linux-nfs.org; rsnapshot https://rsnapshot.org/rsnapshot.html; smartmontools https://www.smartmontools.org/wiki/Documentation; badblocks https://man7.org/linux/man-pages/man8/badblocks.8.html; rsync https://download.samba.org/pub/rsync/rsync.1
## §5 Gideon_Beast (NUC11 Beast Canyon) — gaming/streaming + Tdarr node
### OS / desktop
Bazzite https://docs.bazzite.gg; rpm-ostree https://coreos.github.io/rpm-ostree/; GNOME user docs https://help.gnome.org; Dash to Dock https://micheleg.github.io/dash-to-dock/; AppIndicator/KStatusNotifierItem Support https://extensions.gnome.org/extension/615/appindicator-support/; Caffeine GNOME extension https://github.com/eonpatapon/gnome-shell-extension-caffeine
### Gaming
Steam support https://help.steampowered.com; Proton-GE https://github.com/GloriousEggroll/proton-ge-custom; Lutris docs https://docs.lutris.net; Heroic Games Launcher https://heroicgameslauncher.com (wiki: https://github.com/Heroic-Games-Launcher/HeroicGamesLauncher/wiki); ProtonUp-Qt https://github.com/DavidoTek/ProtonUp-Qt; MangoHud https://github.com/flightlessmango/MangoHud; Gamescope https://github.com/ValveSoftware/gamescope; Sunshine (game-stream host on Gideon_Beast) https://docs.lizardbyte.dev/projects/sunshine/; Moonlight https://moonlight-stream.org
### NVIDIA / CUDA
NVIDIA driver docs https://docs.nvidia.com/datacenter/tesla/driver-installation-guide/; NVENC https://developer.nvidia.com/video-encode-and-decode-gpu-support-matrix-new; Distrobox (for Resolve container on Bazzite) https://distrobox.it
### Gideon_Beast-specific tooling
Tdarr Node setup https://docs.tdarr.io/docs/installation/docker/node-only
## §5b User-specified apps
Handbrake docs https://handbrake.fr/docs/; LibreOffice (above); Blender manual https://docs.blender.org/manual/en/latest/; BlenderMCP https://github.com/ahujasid/blender-mcp; OpenSCAD https://openscad.org/documentation.html; GIMP 3.0 docs https://docs.gimp.org; Krita docs https://docs.krita.org; DaVinci Resolve manuals https://www.blackmagicdesign.com/products/davinciresolve/training (PDFs at https://www.blackmagicdesign.com/support/family/davinci-resolve-and-fusion); MakeResolveDeb https://www.danieltufvesson.com/makeresolvedeb; VLC docs https://docs.videolan.me/vlc-user/3.0/en/; mpv manual https://mpv.io/manual/stable/; Celluloid https://celluloid-player.github.io; Warp Terminal docs https://docs.warp.dev; Warp MCP support https://docs.warp.dev/agents/mcp; Bambu Studio wiki https://github.com/bambulab/BambuStudio/wiki; OrcaSlicer wiki https://github.com/SoftFever/OrcaSlicer/wiki
## §6 Cross-machine systems
### MCP foundation
Model Context Protocol spec + intro https://modelcontextprotocol.io; Anthropic-maintained MCP servers https://github.com/modelcontextprotocol/servers; Cloudflare Workers https://developers.cloudflare.com/workers/; Cloudflare MCP server (Anthropic-built) https://github.com/cloudflare/mcp-server-cloudflare; Cloudflare Access for OAuth/SSO https://developers.cloudflare.com/cloudflare-one/identity/
### Specific MCPs locked in
niavasha/plex-mcp-server https://github.com/niavasha/plex-mcp-server (verify exact path; multiple Plex MCPs); HA native MCP server (above); homeassistant-ai/ha-mcp (above); schwarztim/bambu-mcp https://github.com/schwarztim/bambu-mcp (verify exact path); cyanheads/obsidian-mcp-server https://github.com/cyanheads/obsidian-mcp-server; aplaceforallmystuff/mcp-arr https://github.com/aplaceforallmystuff/mcp-arr (verify); Filesystem MCP (Anthropic) https://github.com/modelcontextprotocol/servers/tree/main/src/filesystem; GitHub MCP https://github.com/github/github-mcp-server

> Verify the "verify" MCP repos against the live registry before pinning.
## §7 Data governance and privacy policy
Reference-only; implementation lives in the playbooks.
LiteLLM custom callbacks https://docs.litellm.ai/docs/observability/custom_callback; LiteLLM proxy server hooks https://docs.litellm.ai/docs/proxy/call_hooks; Cloudflare Access JWT validation (above); Cloudflare Access policies + groups https://developers.cloudflare.com/cloudflare-one/policies/access/; Cloudflare service tokens https://developers.cloudflare.com/cloudflare-one/identity/service-tokens/; Postgres pg_cron https://github.com/citusdata/pg_cron; Postgres TTL via pg_partman (alternative) https://github.com/pgpartman/pg_partman
## §8 Cloudflare role
Cloudflare DNS https://developers.cloudflare.com/dns/; Cloudflare Tunnel (above); Cloudflare Access (Zero Trust) (above); Cloudflare Workers (above); Workers pricing https://developers.cloudflare.com/workers/platform/pricing/; CrowdSec Cloudflare Workers Bouncer (above); Service tokens (above; machine-to-machine for Claude on work laptop)
## Hardware / firmware references
colinade (Minisforum AI X1 Pro-370, services backbone) https://store.minisforum.com; Gideon_AI (BOSGAME M5 MAX, AI brain) https://www.bosgame.com/products/bosgame-m5-max-mini-pc-ryzen-ai-max-pro-495-192gb-2tb-linux-friendly-ai-workstation-for-llm-ci-and-virtualization; AMD ROCm https://rocm.docs.amd.com; coliNAS (UGREEN DXP8800 Plus) https://www.ugreen.com; ASUS ROG Rapture GT6 + VPN Fusion https://www.asus.com/networking-iot-servers/whole-home-mesh-wifi-system/zenwifi-wifi-6/rog-rapture-gt6/helpdesk/ and https://www.asus.com/support/faq/1042478/; APC Back-UPS Pro BR1500MS2 https://www.apc.com/us/en/product/BR1500MS2/; goCoax MA2500D https://www.gocoax.com/support; Netgear MS305 https://www.netgear.com/support/product/MS305; AT&T BGW210/BGW320 IP Passthrough https://www.att.com/support/article/u-verse-high-speed-internet/KM1010030/ (model varies); Bambu Lab printer + LAN/developer mode https://wiki.bambulab.com (LAN mode: https://wiki.bambulab.com/en/general/local-network); Gideon_Beast (NUC11 Beast Canyon) https://www.intel.com/content/www/us/en/products/sku/205914/intel-nuc-11-extreme-kit-nuc11btmi9/specifications.html; Seagate Exos X20 https://www.seagate.com/products/enterprise-drives/exos/exos-x/; Omron Evolv BP monitor (Phase 5, `pipelines/biometrics.md` §B1.3) https://omronhealthcare.com; ~~Yubikey 5C NFC~~ — no hardware key in this build; see Authy + Vaultwarden Passkeys under §Security
## Receipt / messaging / biometrics / nutrition pipeline references
### Matrix + bridges (messaging playbook)
Matrix protocol https://matrix.org/docs/; Synapse homeserver https://element-hq.github.io/synapse/latest/; mautrix-whatsapp https://docs.mau.fi/bridges/go/whatsapp/index.html; mautrix-gmessages https://docs.mau.fi/bridges/go/gmessages/index.html; Element web client https://element.io/help
### Health Connect + bridges (biometrics playbook)
Android Health Connect https://developer.android.com/health-and-fitness/guides/health-connect; Google Fit (consumer app) https://www.google.com/fit/; Fitbit (Pixel Watch via `colinist@gmail.com`, `pipelines/biometrics.md` §2) https://www.fitbit.com; HealthConnect_to_HomeAssistant bridge: ⚠️ verify repo before pinning; cited three ways. `pipelines/biometrics.md` §B2 and May-21 patch say `AyraHikari/HealthConnect_to_HomeAssistant` (https://github.com/AyraHikari/HealthConnect-to-HomeAssistant); index previously listed `wesnel/healthconnect_to_homeassistant`. Confirm owner + hyphen/underscore at install.; Omron Connect (Omron Evolv BP pairing + cloud sync to Google Fit) https://omronhealthcare.com/connected-health/; Heart Analyzer (Wear OS, Phase B4) https://heartanalyzer.app; Sleep as Android https://sleep.urbandroid.org
### Nutrition pipeline (nutrition playbook)
`pipelines/nutrition.md` — Mealie / barcode OCR / receipt / photo+VLM → `food_log` → `biometric_daily`; OpenFoodFacts (JSONL dumps, coliNAS mirror) https://world.openfoodfacts.org/data; USDA FoodData Central (CSV dumps, coliNAS mirror) https://fdc.nal.usda.gov/download-datasets; Nutritionix API (cloud, free 200 req/day) https://developer.nutritionix.com/docs/v2
### Postgres + analytics (used by all playbooks)
Postgres docs https://www.postgresql.org/docs/; pgvector https://github.com/pgvector/pgvector; pg_cron (above)
### Receipt-specific
Adobe Document Cloud (one-time bulk export) https://helpx.adobe.com/document-cloud.html; Uber privacy data request https://privacy.uber.com; Venmo privacy data request https://help.venmo.com/hc/en-us/articles/360046302234-Request-Account-History
## Things deliberately not linked (and why)
- Recyclarr: locked OFF (intentionally omitted to avoid temptation)
- Watchtower: locked OFF (auto-update risk); use Diun
- gluetun: locked OFF (router-level VPN replaces it)
- Pi-hole: superseded by AdGuard Home
- Wazuh, Monica CRM, ActivityWatch, Wyoming Whisper/Piper: cut May 2026 (`architecture/15-open-questions.md` §15)
## Suggested workflow for using this index
- Starting a `architecture/12-build-execution.md` §12 phase: tool URL above is first read (Quickstart/Install covers Docker-compose).
- LSIO containers (most *arr, Bazarr, Calibre): read https://docs.linuxserver.io for PUID/PGID/mounts first. *arr quality profiles/naming/notifiarr: https://trash-guides.info
- Phase 3 governance enforcement: LiteLLM + Cloudflare Access JWT links under §7.

*Last updated: 2026-11-28. Verify URLs before use, especially the MCP repos marked "verify" and the HealthConnect bridge (namespaces churn).*
