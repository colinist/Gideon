# Gideon architecture — 5. Software stack — Gideon_Beast (NUC11 Beast Canyon)

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 5. Software stack — Gideon_Beast (NUC11 Beast Canyon)

**Hardware:** i9-11900KB (8C/16T), 64GB RAM, RTX 3080 10GB (Ampere — HEVC NVENC, no AV1 encode), Samsung 980 Pro 500GB (boot) + Kingston NV2 1TB (data/games), 1GbE. Details: `reference/bom.md` §1.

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

**Job flag:** long GPU job writes flag (job type, start time, estimated duration) — same `/var/run/gideon/beast-busy` as §5.7.2, `mode=creative_app` plus `job` payload. ETA crude for ~first month; sharpens as runtimes log to Obsidian incident notes (`architecture/06-cross-machine-systems.md` §6.3).

**Two interlock paths:**

1. **Sunshine stream start (PRIMARY):** prep-command (§5 "Game streaming") checks job flag.
   - Long job running -> ntfy push to Pixel (`gideon-approvals`) with ETA + buttons **[Kill job & play now]** / **[Wait — ping when done]**; stream pauses until Colin taps.
   - No job -> stream starts instantly.
2. **Desktop Steam launch (SECONDARY):** Bazzite Steam launch wrapper checks flag. Long job -> pre-launch desktop dialog with ETA: launch-anyway / wait. No job -> normal launch.

**Design properties:**

- Triggers only when long job running AND Colin starts gaming (rare); gaming wins if Colin chooses, never hard-blocks.
- No GPU job dies silently: warned (interlock) or, for already-running games, preempt-and-requeue per §5.7.3.
- **Self-healing:** if preemption fails (Tdarr or 3D job keeps consuming GPU after gaming starts), `architecture/06-cross-machine-systems.md` §6.2 fast-path kills the offending process; repeats -> Tier 2 alert (preemption mechanism broken).

