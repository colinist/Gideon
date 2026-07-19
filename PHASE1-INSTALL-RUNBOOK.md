# Gideon_AI — Debian Install Runbook (Phase 1 entry)

**Target:** `Gideon_AI` — Minisforum AI X1 Pro-370 (Ryzen AI 9 HX 370 / Radeon 890M, 64GB DDR5, 1TB NVMe).
**Goal:** bare metal → encrypted Debian base → secured, Docker-ready host that the Claude build kit can take over.
**Companion files (this USB / repo):** `gideon-phase0-setup.sh`, `install-claude-build-kit.sh`, `revoke-claude-sudo.sh`, `thecolinsourceoftruth.md`.

---

## 0. OS decision — read this first

**Use Debian 13 "Trixie", not Debian 12 (Bookworm).** Source-of-truth historically said Bookworm; that predates a hardware reality:

| | Bookworm (12) | **Trixie (13) ← use this** |
|---|---|---|
| Kernel | 6.1 | **6.12 LTS** |
| HX 370 / Zen 5 | pre-dates the silicon | full support |
| Radeon 890M (RDNA 3.5) | no accel | works (needed for Plex VAAPI, Phase 2) |
| MediaTek WiFi 7 (MT7925) | not supported | works with bundled firmware |
| Dual 2.5GbE | partial | works |

Everything downstream is identical — LUKS, the governance posture, Docker, the whole stack. Only the release changes. The BOM/source-of-truth machine rows have been updated to Debian 13.

---

## 1. Get the ISO (on your Mac/PC — this box has the network, the mini PC doesn't yet)

Download the **firmware-included** netinst image (Trixie bundles non-free firmware in the official image now — this is what makes the MediaTek WiFi work during install):

- Page: <https://www.debian.org/download>
- File: `debian-13.x.0-amd64-netinst.iso` (the standard amd64 image; ~700MB)

Verify the checksum against `SHA256SUMS` in the same directory before flashing. (Security hygiene — this is the root of trust for the whole box.)

> **Why I didn't put the ISO on the USB for you:** I can only reach the `E:\Gideon` *folder*, and writing a bootable image needs raw disk-write (Rufus/Ventoy) plus a ~700MB download the device side can't do. Flashing is a 5-minute physical step below.

---

## 2. Flash the USB (your physical step)

Two good options:

**A. Rufus (simplest, one-shot installer stick)**
1. Rufus → select the USB → select the Debian ISO.
2. Partition scheme **GPT**, target **UEFI (non-CSM)**.
3. Start → choose **"Write in DD Image mode"** when prompted → OK.
   - Note: DD mode overwrites the whole stick; the `E:\Gideon` folder and its contents are erased. Copy `gideon-phase0-setup.sh` + the build-kit scripts somewhere else first (or keep them in the D:\ repo), and pull them onto Gideon_AI after install via `scp`/USB.

**B. Ventoy (keeps the stick reusable + files intact)**
1. Install Ventoy to the USB once (creates a boot partition + a big data partition).
2. Copy the `.iso` onto the Ventoy data partition — and the `.sh` scripts alongside it.
3. Boot → Ventoy menu → pick the ISO. The scripts stay readable on the same stick afterward.
   - **Ventoy is the better fit here** since you want the setup scripts to ride along.

---

## 3. Minisforum BIOS settings

Tap **Del** (or **F2**) at power-on. Set:

- **Restore on AC Power Loss → Power On** (Advanced → ACPI / Power). Non-negotiable — Gideon_AI is always-on backbone; it must self-recover after an outage (source-of-truth §Power).
- **Wake-on-LAN / PCIe wake → Enabled** (needed for remote wake; the setup script also enables WoL at the OS layer).
- **Fast Boot → Disabled** (so USB boot is reliable).
- **Boot order** → USB stick first, or use the one-time boot menu (**F7**).
- **Secure Boot** → leave **Enabled** (Debian's signed shim boots fine under Secure Boot). Only disable if you hit a boot wall.
- **Above 4G Decoding / Resizable BAR** → default is fine for a headless server.
- Confirm all three NVMe slots / the 1TB stick are detected.

Save & exit, boot the USB.

---

## 4. Debian install — guided, encrypted

Pick **"Graphical install"** (or plain Install). Walk through:

1. Language / location / keyboard → your locale (timezone can be set here or the script sets `America/Los_Angeles`).
2. Network → **let it auto-configure via DHCP** over the 2.5GbE (wired is easiest for install; you're not fighting WiFi mid-install). Keep DHCP rather than a static IP here — you'll pin the address as a **DHCP reservation on the GT6 router** afterward (BOM §3), so the box always lands on the same IP without hand-managing `/etc/network`. The setup script re-verifies DHCP is live on boot.
3. **Hostname:** `gideon-ai`  ·  **Domain:** `local.thecol.in` (or blank).
4. **Users:**
   - Set a **root password** (or leave blank to force sudo-only — your call; the build model uses a sudo user).
   - Create your admin user (this is the `ADMIN_USER` the setup script keeps SSH for). Pick the username per the BOM §4 "TBD" row and record it there.
5. **Disk / encryption — the important one:**
   - Choose **"Guided – use entire disk and set up encrypted LVM"**.
   - Target the **1TB NVMe** (confirm the right device — don't nuke a data drive).
   - **"All files in one partition"** is fine for a server.
   - Set the **LUKS passphrase** when prompted. **You type this, interactively, here — it is never written to the USB or any script.** Use a strong diceware passphrase; store it in Vaultwarden once Vaultwarden exists, and it belongs in the Shamir recovery set (source-of-truth §7.5). This is why there's no automated/preseed install for this box: putting the disk-encryption secret in a file on a USB stick would defeat the entire governance posture. A one-time 10-minute guided install is the right trade.
   - Write changes to disk.
6. **Software selection (tasksel):** UNCHECK every desktop environment. CHECK only:
   - **SSH server**
   - **standard system utilities**
   No GNOME/KDE — this is a headless server (source-of-truth: "server install, no GUI initially").
7. GRUB → install to the NVMe. Finish, remove USB, reboot.
8. At boot you'll be prompted for the **LUKS passphrase** to unlock the disk, then a normal login.

---

## 5. Run the Phase 0 bootstrap

Get `gideon-phase0-setup.sh` onto the box (Ventoy stick, `scp`, or paste), then:

```bash
sudo bash gideon-phase0-setup.sh
```

It's idempotent (safe to re-run) and installs the "early requirements":
system upgrade + base CLI tools, unattended-upgrades, **DHCP verified/ensured** on
the wired NIC, UFW (deny-in except SSH), fail2ban, guarded SSH hardening, apcupsd
(APC BR1500MS2 over USB), Wake-on-LAN (enabled + persisted), Docker CE + Compose v2,
auditd (build-kit prereq), **XFCE desktop + TigerVNC screen-share**, and the
Tailscale package (installed, not yet connected).

**Screen share (§5/§6 build surface).** The script installs a lean XFCE desktop and
a TigerVNC server bound to **localhost only** — it is *not* opened to the LAN or the
internet. You reach the desktop by tunneling over SSH (which runs over Tailscale):

```bash
ssh -L 5901:localhost:5901 <adminuser>@<gideon-ai>
# then point any VNC viewer at localhost:5901
```

On first run at the console it prompts you to set a VNC password (`vncpasswd`), then
enables the desktop service. That password is the one secret here that stays off the
USB/scripts. This is the XFCE build surface your project §6 expects — physical monitor
optional, RustDesk/KasmVNC remain alternatives (§5) if you later want browser-based or
relay access instead of the SSH-tunnel VNC.

**Guarded step to know about:** the script only switches SSH to **key-only** if it
finds an `authorized_keys` for your admin user. If you haven't added a key yet, it
leaves password auth ON (so you can't lock yourself out), tells you so, and you
re-run it after `ssh-copy-id`.

---

## 6. Your interactive steps after the script (not automatable)

1. **SSH key:** `ssh-copy-id <adminuser>@<gideon-ai-ip>` from your Mac, then re-run the script → key-only SSH.
2. **Tailscale + Tailnet Lock:** `sudo tailscale up --ssh --advertise-tags=tag:gideon`, sign the node into Tailnet Lock.
3. **Record identifiers:** reserve Gideon_AI's IP on the GT6 and put the NIC MAC + IP into `gideon-BOM.md` §1/§3/§8 (currently TBD).
4. **Claude build kit** (creates the `claude` uid-1001 user, sudo allowlist, reviewer, auditd rules):
   ```bash
   CLAUDE_PUBKEY='ssh-ed25519 AAAA... claude@code' sudo bash install-claude-build-kit.sh
   ```
   (Needs auditd + Docker + jq/curl — all installed by the phase-0 script. See `build-kit-playbook.md`.)
5. **BIOS re-confirm:** AC-power-on + WoL, if you didn't set them in step 3.

From here, Claude Code runs **on Gideon_AI** and Phase 1 proper begins: Vaultwarden + Authy + Shamir, AdGuard, Falco + CrowdSec, restic → coliNAS, `lockdown.sh`, coliNAS mergerfs+SnapRAID, observability primitives (source-of-truth §Phase 1). This runbook ends where the build kit takes over.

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
   → Phase 1 proper (Claude Code on Gideon_AI's XFCE desktop)
```

*Written 2026-07-19. Companion to `thecolinsourceoftruth.md` (§Phase 1, §Operating system + base), `gideon-BOM.md`, `build-kit-playbook.md`, `install-claude-build-kit.sh`. Debian 13 Trixie selected over Bookworm for HX 370 / Radeon 890M / MediaTek WiFi 7 support (kernel 6.12).*
