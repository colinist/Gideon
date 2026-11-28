# Gideon architecture — 5. Software stack — Gideon_Beast (NUC11 Beast Canyon)

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 5. Software stack — Gideon_Beast (NUC11 Beast Canyon)

**Hardware:** i9-11900KB (8C/16T), 64GB RAM, RTX 3080 10GB (Ampere — HEVC NVENC, no AV1 encode), Samsung 980 Pro 500GB (boot) + Kingston NV2 1TB (data/games), 1GbE. Details: `reference/bom.md` §1.

**Role:** on-demand workstation: Steam, Sunshine game-streaming host, Tdarr NVENC node, Bambu Studio host, GPU rendering (Blender, DaVinci Resolve). No AI inference duties (owner decision 2026-11-28): VLM, Whisper, LLMs and burst models run on Gideon_AI (`architecture/03b-gideon-ai-stack.md` §3b).

### Operating system

- **Bazzite-GNOME-Nvidia** (atomic Fedora-based), `bazzite-gnome-nvidia-stable.iso`. GNOME over KDE (locked: cleaner Wayland-Nvidia). Nvidia drivers, Steam, Lutris, Heroic, ProtonUp-Qt preinstalled.
- Updates `rpm-ostree upgrade` (atomic, easy rollback). BIOS: Power On after AC loss, WoL enabled.
- GPU power limit: `nvidia-smi -pl 250` (down from 320W default).

### GNOME extensions (post-install QoL)

- Dash to Dock; AppIndicator/KStatusNotifierItem Support (tray icons: Discord, Steam, Tailscale); Caffeine (prevent sleep during long transfers/transcodes/Tdarr runs).

### Networking

- Tailscale (full mesh, joins on boot; hostname `gideon-beast`); NFS client mounts coliNAS at same paths as colinade (`/mnt/storage/media`, etc.); SSH server (key-based via Tailscale).
- Beszel agent -> colinade; Scrutiny agent (NVMe S.M.A.R.T.); Alloy -> Loki on colinade.

### Gaming

- Steam + Proton-GE via ProtonUp-Qt; Lutris; Heroic (Epic + GOG); MangoHud; Gamescope (handheld-mode games). Steam library restored fresh after Bazzite install (acceptable per project decisions).

### Game streaming (Sunshine host)

- **Primary gaming mode:** couch streaming to NVIDIA Shield, NOT the Gideon_Beast desktop. NVIDIA deprecated GameStream in 2023, hence Sunshine + Moonlight.
- **Sunshine** (host): desktop or individual games; lower latency and better codec control than Steam Link, not limited to Steam titles. Install Flatpak `dev.lizardbyte.app.Sunshine` (cleaner on immutable Bazzite) or RPM. GPU encode RTX 3080 HEVC NVENC (no AV1 on Ampere). Web UI for pairing + app config, behind Tailscale.
- **Moonlight** (client): NVIDIA Shield (primary), iPads (secondary). **Steam Link:** free fallback.
- **Wake path:** Moonlight wakes Gideon_Beast via Wake-on-LAN; WoL must be configured for Moonlight specifically, not just colinade/phone wake.
- **Prep-command hook:** Sunshine runs a command on stream-session start; logs session start so Tdarr yields (human use wins; §5.7).

### 3D printing

- Bambu Studio and OrcaSlicer (Flatpak); LAN-only printer access via Bambu developer mode.

### AI / GPU compute

- No AI inference on Gideon_Beast (owner decision 2026-11-28): LLM, VLM, Whisper and burst models run on Gideon_AI (`architecture/03b-gideon-ai-stack.md` §3b).
- CUDA toolkit for Blender/Resolve GPU rendering.

### Tdarr node

- Tdarr Node (Docker) -> Tdarr Server on colinade; HEVC re-encode via NVENC (no AV1 on Ampere). Runs only when awake; jobs queue when offline.

### Sleep + wake policy

- 30 min idle -> suspend. WoL from colinade, phone, OR Moonlight client (Shield/iPad); Moonlight is primary, verify WoL from Moonlight during build.
- Asleep: Tdarr jobs queue; Steam unavailable.
- Saves ~$15/mo vs Windows-always-on. Human use wins; Tdarr yields (§5.7).

### 5b. User-specified apps (Linux-native or Docker, on both machines)

|App|colinade (XFCE)|Gideon_Beast (Bazzite-GNOME)|Install method|Server-side pair / automation|
|---|---|---|---|---|
|**Handbrake**|✅ Flatpak|✅ Flatpak|`flatpak install fr.handbrake.ghb`|Tdarr handles library-wide automation|
|**LibreOffice**|✅ Flatpak|✅ Flatpak|`flatpak install org.libreoffice.LibreOffice`|OnlyOffice (Docker, colinade) for Seafile collab editing (deferred, if needed)|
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

## 5.7 GPU/network preemption and task preservation (retired)

AI/GPU sharing between model inference and gaming is retired (owner decision 2026-11-28): Beast has no AI duties. Kept: gaming/streaming vs Tdarr and other network-heavy jobs (human use wins; Tdarr yields).

The busy signal Tdarr yields on (session/encoder detection) must be re-specified for a gaming-only Beast; the retired GPU-sharing design, including its detection commands, is in git history at commit `8ec585f` (`architecture/05-gideon-beast-stack.md` §5.7) if any part is reused. Open in `architecture/15-open-questions.md` §15.

The 3D-job soft interlock is undecided (see `architecture/15-open-questions.md` §15).
