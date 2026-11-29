# colinade — Debian Install Runbook (Phase 1 entry)

**Target:** `colinade` — Minisforum AI X1 Pro-370 (Ryzen AI 9 HX 370 / Radeon 890M, 64GB DDR5, 1TB NVMe). Services backbone: the always-on host for everything that is not model inference. Formerly called Gideon_AI (owner decision 2026-11-28); the AI brain is now the BOSGAME M5 Max, which has no runbook yet (open item).
**Goal:** bare metal → encrypted Debian base → secured, Docker-ready host that the Claude build kit can take over.
**Companion files (this USB / repo):** `gideon-phase0-setup.sh`, `install-claude-build-kit.sh`, `revoke-claude-sudo.sh`, `architecture/`.

**Status (2026-11-28):** done: Debian 13 Trixie + LUKS installed, `gideon-phase0-setup.sh` run, Tailscale joined, key-only SSH working, `install-claude-build-kit.sh` run. Steps 6.2, 6.3 and 6.5 (Tailnet Lock, BOM/GT6 identifiers, BIOS re-confirm) are not confirmed. The host is still named `gideon-ai`; the rename to `colinade` is PENDING and must happen BEFORE the M5 Max joins as `gideon-ai`:

```bash
sudo hostnamectl set-hostname colinade
sudo tailscale set --hostname=colinade
```

Then update the BOM (`reference/bom.md`) and the GT6 DHCP reservation to `colinade`. Steps below stay verbatim as the record of how colinade was built.

---

## 0. OS decision — read this first

Use Debian 13 "Trixie", not Debian 12 (Bookworm):

| | Bookworm (12) | **Trixie (13) ← use this** |
|---|---|---|
| Kernel | 6.1 | **6.12 LTS** |
| HX 370 / Zen 5 | pre-dates the silicon | full support |
| Radeon 890M (RDNA 3.5) | no accel | works (needed for Plex VAAPI, Phase 2) |
| MediaTek WiFi 7 (MT7925) | not supported | works with bundled firmware |
| Dual 2.5GbE | partial | works |

Everything downstream (LUKS, governance posture, Docker, stack) is identical; only the release changes.

---

## 1. Get the ISO (on your Mac/PC — this box has the network, colinade doesn't yet)

Download the **firmware-included** netinst image (Trixie bundles non-free firmware, so MediaTek WiFi works during install):

- Page: <https://www.debian.org/download>
- File: `debian-13.x.0-amd64-netinst.iso` (standard amd64 image; ~700MB)

Verify the checksum against `SHA256SUMS` in the same directory before flashing (root of trust for the whole box).

> The ISO is not on the USB: writing a bootable image needs raw disk-write (Rufus/Ventoy) plus a ~700MB download the device side can't do (it only reaches the `E:\Gideon` folder).

---

## 2. Flash the USB (your physical step)

**A. Rufus (one-shot installer stick)**
1. Rufus → select the USB → select the Debian ISO.
2. Partition scheme **GPT**, target **UEFI (non-CSM)**.
3. Start → choose **"Write in DD Image mode"** when prompted → OK.
   - DD mode erases the whole stick, including the `E:\Gideon` folder. Copy `gideon-phase0-setup.sh` + the build-kit scripts elsewhere first (or keep them in the D:\ repo); pull them onto colinade after install via `scp`/USB.

**B. Ventoy (reusable stick, files intact) — better fit, scripts ride along**
1. Install Ventoy to the USB once (boot partition + big data partition).
2. Copy the `.iso` onto the Ventoy data partition, with the `.sh` scripts alongside.
3. Boot → Ventoy menu → pick the ISO. Scripts stay readable on the stick.

---

## 3. colinade BIOS settings

Tap **Del** (or **F2**) at power-on. Set:

- **Restore on AC Power Loss → Power On** (Advanced → ACPI / Power). Non-negotiable — colinade is the always-on backbone; it must self-recover after an outage (`architecture/03-colinade-stack.md` §3 Power management).
- **Wake-on-LAN / PCIe wake → Enabled** (remote wake; the setup script also enables WoL at the OS layer).
- **Fast Boot → Disabled** (reliable USB boot).
- **Boot order** → USB stick first, or one-time boot menu (**F7**).
- **Secure Boot** → leave **Enabled** (Debian's signed shim works). Disable only if you hit a boot wall.
- **Above 4G Decoding / Resizable BAR** → default is fine for a headless server.
- Confirm all three NVMe slots / the 1TB stick are detected.

Save & exit, boot the USB.

---

## 4. Debian install — guided, encrypted

Pick **"Graphical install"** (or plain Install). Walk through:

1. Language / location / keyboard → your locale (timezone here or the script sets `America/Los_Angeles`).
2. Network → **auto-configure via DHCP** over the 2.5GbE (wired, not WiFi). Keep DHCP, not a static IP; pin the address afterward as a **DHCP reservation on the GT6 router** (`reference/bom.md` §3). The setup script re-verifies DHCP on boot.
3. **Hostname:** `gideon-ai` (as built; rename to `colinade` pending, see Status)  ·  **Domain:** `local.thecol.in` (or blank).
4. **Users:**
   - **Root password** set, or blank to force sudo-only (your call; the build model uses a sudo user).
   - Create your admin user (the `ADMIN_USER` the setup script keeps SSH for). Pick the username per the `reference/bom.md` §4 "TBD" row and record it there.
5. **Disk / encryption — the important one:**
   - Choose **"Guided – use entire disk and set up encrypted LVM"**.
   - Target the **1TB NVMe** (confirm the device — don't nuke a data drive).
   - **"All files in one partition"** is fine for a server.
   - Set the **LUKS passphrase** when prompted. **You type it interactively here — never written to the USB or any script.** Use a strong diceware passphrase; store in Vaultwarden once it exists and in the Shamir recovery set (`architecture/07-data-governance-privacy.md` §7.5). No preseed install for this box: a disk-encryption secret in a file on a USB stick would defeat the governance posture. One-time ~10-minute guided install.
   - Write changes to disk.
6. **Software selection (tasksel):** UNCHECK every desktop environment. CHECK only:
   - **SSH server**
   - **standard system utilities**
   Headless server (source-of-truth: "server install, no GUI initially").
7. GRUB → install to the NVMe. Finish, remove USB, reboot.
8. At boot, enter the **LUKS passphrase** to unlock the disk, then a normal login.

---

## 5. Run the Phase 1 entry bootstrap (gideon-phase0-setup.sh; "Phase 0" is only the script name)

Get `gideon-phase0-setup.sh` onto the box (Ventoy stick, `scp`, or paste), then:

```bash
sudo bash gideon-phase0-setup.sh
```

Idempotent (safe to re-run). Installs: system upgrade + base CLI tools, unattended-upgrades, **DHCP verified/ensured** on the wired NIC, UFW (deny-in except SSH), fail2ban, guarded SSH hardening, apcupsd (APC BR1500MS2 over USB), Wake-on-LAN (enabled + persisted), Docker CE + Compose v2, auditd (build-kit prereq), **XFCE desktop + TigerVNC screen-share**, and the Tailscale package (installed, not yet connected).

**Screen share (`architecture/03-colinade-stack.md` §3 "Remote desktop layer" = build surface).** TigerVNC is bound to **localhost only** — not opened to the LAN or internet. Tunnel over SSH (which runs over Tailscale):

```bash
ssh -L 5901:localhost:5901 <adminuser>@<colinade>
# then point any VNC viewer at localhost:5901
```

On first run at the console it prompts for a VNC password (`vncpasswd`), then enables the desktop service. That password is the one secret that stays off the USB/scripts. Physical monitor optional; RustDesk/KasmVNC remain alternatives (`architecture/03-colinade-stack.md` §3 "Remote desktop layer") for browser-based or relay access.

**Guarded step:** the script switches SSH to **key-only** only if it finds an `authorized_keys` for your admin user. Otherwise it leaves password auth ON (no lockout), says so, and you re-run it after `ssh-copy-id`.

---

## 6. Your interactive steps after the script (not automatable)

1. **SSH key:** `ssh-copy-id <adminuser>@<colinade-ip>` from your Mac, then re-run the script → key-only SSH.
2. **Tailscale + Tailnet Lock:** `sudo tailscale up --ssh --advertise-tags=tag:gideon`, sign the node into Tailnet Lock.
3. **Record identifiers:** reserve colinade's IP on the GT6 and put the NIC MAC + IP into `reference/bom.md` §1/§3/§8 (currently TBD).
4. **Claude build kit** (creates the `claude` uid-1001 user, sudo allowlist, reviewer, auditd rules):
   ```bash
   CLAUDE_PUBKEY='ssh-ed25519 AAAA... claude@code' sudo bash install-claude-build-kit.sh
   ```
   (Needs auditd + Docker + jq/curl — all installed by the phase-0 script. See `build/build-kit.md`.)
5. **BIOS re-confirm:** AC-power-on + WoL, if not set in step 3.

From here, Claude Code runs **on colinade** and Phase 1 proper begins: Vaultwarden service deploy (Authy + Shamir ceremony status UNVERIFIED; audit and confirm per `architecture/13-pre-deployment-tasks.md` §13 before Phase 1 closes), AdGuard, Falco + CrowdSec, restic → coliNAS, `lockdown.sh`, coliNAS mergerfs+SnapRAID, observability primitives (`architecture/` "Phase model" > "Phase 1"). This runbook ends where the build kit takes over.

---

## Quick reference — order of operations

```
ISO (firmware-included Trixie) → Ventoy USB → BIOS (AC-on, WoL, USB boot)
   → Guided encrypted LVM install (YOU set LUKS passphrase, DHCP network)
   → SSH server + std utils only (no desktop task)
   → sudo bash gideon-phase0-setup.sh   (DHCP verify, firewall, Docker,
                                          XFCE+VNC screen-share, WoL, apcupsd…)
   → set VNC password when prompted → desktop reachable via ssh -L tunnel
   → ssh-copy-id → re-run script (key-only SSH)
   → tailscale up  → GT6 DHCP reservation, record IP/MAC in BOM
   → install-claude-build-kit.sh (CLAUDE_PUBKEY=...)
   → rename gideon-ai → colinade (hostnamectl + tailscale set; BOM + GT6 reservation) BEFORE the M5 Max joins
   → Phase 1 proper (Claude Code on colinade's XFCE desktop)
```

*Written 2026-07-19. Companion to `architecture/` (Phase model §Phase 1, §3 Operating system + base), `reference/bom.md`, `build/build-kit.md`, `install-claude-build-kit.sh`, `gideon-phase0-setup.sh`.*
