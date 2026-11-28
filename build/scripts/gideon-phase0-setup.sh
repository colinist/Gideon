#!/usr/bin/env bash
# gideon-phase0-setup.sh
# ============================================================================
# Gideon_AI — Phase 1 entry bootstrap (script name says phase0; there is no Phase 0 in the 8-phase model).
#
# Run ONCE, as root, immediately after a fresh Debian 13 (Trixie) install on
# Gideon_AI (Minisforum AI X1 Pro-370). Gets the box from "bare Debian + LUKS"
# to a secured, Docker-ready host with remote screen-share, so the real Phase 1
# build (and the Claude build kit) can take over headless.
#
#   Usage:   sudo bash gideon-phase0-setup.sh
#   Idempotent — safe to re-run.
#
# What it DOES:
#   1. Full apt update/upgrade + base CLI utilities
#   2. unattended-upgrades (security auto-patch)
#   3. DHCP verified/ensured on the primary wired NIC
#   4. UFW firewall — deny incoming except SSH
#   5. fail2ban on SSH
#   6. SSH hardening (GUARDED — only goes key-only if a key is already present)
#   7. apcupsd (APC BR1500MS2 over USB)
#   8. Wake-on-LAN enabled + persisted on the primary NIC
#   9. Docker CE + Compose v2 plugin
#  10. auditd (+ audispd-plugins) — prerequisite for the Claude build kit
#  11. XFCE + TigerVNC screen-share (localhost-bound; reach over Tailscale/SSH)
#  12. Tailscale package installed (does NOT run `tailscale up` — that's you)
#  13. Time sync + timezone
#
# What it deliberately does NOT do (your interactive / secret steps):
#   - Set the LUKS passphrase (done during the install)
#   - `tailscale up` / Tailnet Lock signing (interactive auth)
#   - Create the `claude` build user (install-claude-build-kit.sh, needs
#     CLAUDE_PUBKEY — run it AFTER this script)
#   - Expose VNC to the LAN/internet (localhost only, by design)
#
# Tunables (env vars):
#   ADMIN_USER      Account for SSH access + the VNC desktop. Default: $SUDO_USER
#   SSH_PORT        SSH port to allow in UFW. Default: 22
#   VNC_DISPLAY     VNC display number. Default: 1  (port 5901)
#   SKIP_DOCKER=1 / SKIP_TAILSCALE=1 / SKIP_VNC=1   to skip those sections
# ============================================================================

set -euo pipefail

# ---- helpers ---------------------------------------------------------------
log()  { printf '\033[1;32m[phase0]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[phase0][WARN]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[phase0][FATAL]\033[0m %s\n' "$*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "Must run as root: sudo bash $0"

export DEBIAN_FRONTEND=noninteractive
ADMIN_USER="${ADMIN_USER:-${SUDO_USER:-}}"
SSH_PORT="${SSH_PORT:-22}"
VNC_DISPLAY="${VNC_DISPLAY:-1}"

# ---- 0. preflight ----------------------------------------------------------
log "Preflight checks"
if [[ -r /etc/os-release ]]; then
  . /etc/os-release
  log "  OS: ${PRETTY_NAME:-unknown}"
  case "${VERSION_CODENAME:-}" in
    trixie) : ;;
    bookworm) warn "Running on Bookworm (kernel 6.1). This box (HX 370 / Radeon 890M / MediaTek WiFi 7) really wants Trixie (6.12). Continuing, but expect WiFi/GPU gaps." ;;
    *) warn "Unrecognized Debian codename '${VERSION_CODENAME:-}'. Continuing anyway." ;;
  esac
else
  warn "/etc/os-release not found — cannot confirm Debian."
fi
log "  Kernel: $(uname -r)"
if ! ping -c1 -W3 deb.debian.org >/dev/null 2>&1; then
  warn "No network to deb.debian.org — apt steps will fail. Fix networking first."
fi

# ---- detect primary wired NIC (used by DHCP + WoL) -------------------------
detect_primary_if() {
  local dev n
  dev="$(ip -o route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')"
  if [[ -z "$dev" ]]; then
    for n in /sys/class/net/en* /sys/class/net/eth*; do
      [[ -e "$n" ]] || continue
      dev="$(basename "$n")"; break
    done
  fi
  printf '%s' "$dev"
}
PRIMARY_IF="$(detect_primary_if)"
log "  Primary NIC: ${PRIMARY_IF:-<none found>}"

# ---- 1. apt update + base packages ----------------------------------------
log "[1/13] apt update + full-upgrade + base utilities"
apt-get update -y
apt-get -y full-upgrade
apt-get install -y \
  ca-certificates curl wget gnupg lsb-release apt-transport-https \
  sudo git jq vim htop tmux rsync tree unzip \
  ethtool net-tools dnsutils lm-sensors nvme-cli smartmontools \
  software-properties-common pciutils usbutils

# ---- 2. unattended-upgrades ------------------------------------------------
log "[2/13] unattended-upgrades (security auto-patch)"
apt-get install -y unattended-upgrades apt-listchanges
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF

# ---- 3. DHCP verify / ensure (primary wired NIC) --------------------------
log "[3/13] Ensuring DHCP is active on ${PRIMARY_IF:-<nic>}"
cur_ip="$(ip -4 -o addr show "${PRIMARY_IF:-none}" 2>/dev/null | awk '{print $4}' | head -1 || true)"
if [[ -n "$cur_ip" ]]; then
  log "  ${PRIMARY_IF} already has address ${cur_ip} — DHCP/networking is live."
fi
# Determine who manages the interface and make sure it's set to DHCP, without
# clobbering a working config. Only writes config if nothing is managing it.
if systemctl is-active --quiet NetworkManager 2>/dev/null; then
  log "  NetworkManager active (defaults to DHCP for wired) — leaving as-is."
elif grep -rqs "iface ${PRIMARY_IF} inet dhcp" /etc/network/interfaces /etc/network/interfaces.d/ 2>/dev/null; then
  log "  ifupdown already configured for DHCP on ${PRIMARY_IF}."
  systemctl enable networking >/dev/null 2>&1 || true
elif [[ -n "${PRIMARY_IF:-}" ]]; then
  if [[ -z "$cur_ip" ]]; then
    log "  No manager owns ${PRIMARY_IF}; installing a systemd-networkd DHCP profile."
    cat > "/etc/systemd/network/20-${PRIMARY_IF}-dhcp.network" <<EOF
[Match]
Name=${PRIMARY_IF}

[Network]
DHCP=yes
EOF
    systemctl enable --now systemd-networkd
  else
    log "  ${PRIMARY_IF} is up via an existing mechanism — not touching it."
  fi
fi

# ---- 4. UFW firewall -------------------------------------------------------
log "[4/13] UFW firewall (default deny incoming; allow SSH on ${SSH_PORT})"
apt-get install -y ufw
ufw --force default deny incoming
ufw --force default allow outgoing
ufw allow "${SSH_PORT}/tcp" comment 'SSH' || true
# Trust the tailnet interface (no-op until tailscale0 exists). VNC is reachable
# ONLY over this interface or an SSH tunnel — never opened to the LAN.
ufw allow in on tailscale0 comment 'Tailscale' || true
ufw --force enable
log "  UFW: $(ufw status | head -1)"

# ---- 5. fail2ban -----------------------------------------------------------
log "[5/13] fail2ban (sshd jail)"
apt-get install -y fail2ban
cat > /etc/fail2ban/jail.d/sshd.local <<EOF
[sshd]
enabled = true
port    = ${SSH_PORT}
backend = systemd
maxretry = 5
bantime  = 1h
findtime = 10m
EOF
systemctl enable --now fail2ban
systemctl restart fail2ban || true

# ---- 6. SSH hardening (GUARDED) -------------------------------------------
log "[6/13] SSH hardening"
SSHD_DROPIN=/etc/ssh/sshd_config.d/10-gideon-hardening.conf
have_key=0
if [[ -n "$ADMIN_USER" ]]; then
  akeys="/home/${ADMIN_USER}/.ssh/authorized_keys"
  [[ "$ADMIN_USER" == "root" ]] && akeys="/root/.ssh/authorized_keys"
  [[ -s "$akeys" ]] && have_key=1
fi
if [[ "$have_key" -eq 1 ]]; then
  log "  Found authorized_keys for '${ADMIN_USER}' — enabling key-only auth."
  cat > "$SSHD_DROPIN" <<EOF
# Gideon Phase 0 hardening
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin prohibit-password
PubkeyAuthentication yes
X11Forwarding no
MaxAuthTries 3
EOF
else
  warn "  No SSH key for '${ADMIN_USER:-<unset>}'. Leaving PASSWORD auth ENABLED so you don't lock yourself out."
  warn "  Add your key (ssh-copy-id ${ADMIN_USER:-you}@<host>), then re-run this script for key-only."
  cat > "$SSHD_DROPIN" <<EOF
# Gideon Phase 0 hardening (password auth still on — no key present yet)
PermitRootLogin prohibit-password
PubkeyAuthentication yes
X11Forwarding no
MaxAuthTries 4
EOF
fi
if sshd -t; then
  systemctl restart ssh || systemctl restart sshd || true
  log "  sshd config valid, reloaded."
else
  warn "  sshd -t FAILED. Removing drop-in to avoid breaking SSH."
  rm -f "$SSHD_DROPIN"
fi

# ---- 7. apcupsd (APC BR1500MS2 over USB) ----------------------------------
log "[7/13] apcupsd (UPS monitoring over USB)"
apt-get install -y apcupsd
if [[ -f /etc/apcupsd/apcupsd.conf ]]; then
  sed -i 's/^UPSCABLE .*/UPSCABLE usb/'  /etc/apcupsd/apcupsd.conf
  sed -i 's/^UPSTYPE .*/UPSTYPE usb/'    /etc/apcupsd/apcupsd.conf
  sed -i 's/^DEVICE .*/DEVICE/'          /etc/apcupsd/apcupsd.conf
fi
sed -i 's/^ISCONFIGURED=no/ISCONFIGURED=yes/' /etc/default/apcupsd 2>/dev/null || true
systemctl enable --now apcupsd || warn "apcupsd failed to start — is the UPS USB cable in Gideon_AI?"
log "  Check 'apcaccess status' once the UPS USB is connected."

# ---- 8. Wake-on-LAN --------------------------------------------------------
log "[8/13] Enabling Wake-on-LAN on ${PRIMARY_IF:-<nic>}"
if [[ -n "${PRIMARY_IF:-}" ]] && ethtool "$PRIMARY_IF" 2>/dev/null | grep -q 'Supports Wake-on'; then
  ethtool -s "$PRIMARY_IF" wol g || warn "  Could not set WoL now (will still persist for boot)."
  cat > /etc/systemd/system/wol@.service <<'EOF'
[Unit]
Description=Enable Wake-on-LAN (magic packet) on %i
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/sbin/ethtool -s %i wol g
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
  systemctl daemon-reload
  systemctl enable --now "wol@${PRIMARY_IF}.service" || true
  log "  WoL 'g' enabled + persisted on ${PRIMARY_IF}. Also enable WoL in BIOS."
else
  warn "  Could not confirm WoL support on '${PRIMARY_IF:-<none>}'. Enable it in BIOS and re-check: ethtool ${PRIMARY_IF:-<iface>}"
fi

# ---- 9. Docker CE + Compose v2 --------------------------------------------
if [[ "${SKIP_DOCKER:-0}" != "1" ]]; then
  log "[9/13] Docker CE + Compose v2"
  if ! command -v docker >/dev/null 2>&1; then
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
    chmod a+r /etc/apt/keyrings/docker.asc
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
      > /etc/apt/sources.list.d/docker.list
    apt-get update -y
    apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  else
    log "  Docker already present: $(docker --version)"
  fi
  systemctl enable --now docker
  if [[ -n "$ADMIN_USER" && "$ADMIN_USER" != "root" ]]; then
    usermod -aG docker "$ADMIN_USER" && log "  Added ${ADMIN_USER} to docker group (re-login to take effect)."
  fi
else
  log "[9/13] Docker install skipped (SKIP_DOCKER=1)"
fi

# ---- 10. auditd (build-kit prerequisite) ----------------------------------
log "[10/13] auditd (required before install-claude-build-kit.sh)"
apt-get install -y auditd audispd-plugins
systemctl enable --now auditd || true

# ---- 11. XFCE + TigerVNC screen-share -------------------------------------
if [[ "${SKIP_VNC:-0}" != "1" ]]; then
  log "[11/13] XFCE desktop + TigerVNC (localhost-bound)"
  if [[ -z "$ADMIN_USER" || "$ADMIN_USER" == "root" ]]; then
    warn "  ADMIN_USER unset or root — skipping VNC. Re-run with ADMIN_USER=<you>."
  else
    # Lean XFCE (no display manager, no NetworkManager pull-in) + TigerVNC.
    apt-get install -y --no-install-recommends \
      xfce4-session xfwm4 xfce4-panel xfdesktop4 xfce4-settings xfce4-terminal \
      thunar dbus-x11 x11-xserver-utils \
      tigervnc-standalone-server tigervnc-common
    USER_HOME="$(getent passwd "$ADMIN_USER" | cut -d: -f6)"
    install -d -o "$ADMIN_USER" -g "$ADMIN_USER" -m 700 "$USER_HOME/.vnc"
    # xstartup → XFCE
    cat > "$USER_HOME/.vnc/xstartup" <<'EOF'
#!/bin/sh
unset SESSION_MANAGER
unset DBUS_SESSION_BUS_ADDRESS
export XDG_SESSION_TYPE=x11
exec dbus-launch --exit-with-session startxfce4
EOF
    chmod +x "$USER_HOME/.vnc/xstartup"
    chown -R "$ADMIN_USER:$ADMIN_USER" "$USER_HOME/.vnc"

    # systemd unit — Xvnc bound to localhost only. Reach it via:
    #   ssh -L 5901:localhost:5901 <admin>@<gideon-ai>   (works over Tailscale)
    cat > /etc/systemd/system/vncserver@.service <<EOF
[Unit]
Description=TigerVNC (XFCE) for ${ADMIN_USER} on display %i
After=network-online.target
Wants=network-online.target

[Service]
Type=forking
User=${ADMIN_USER}
WorkingDirectory=${USER_HOME}
ExecStartPre=-/usr/bin/vncserver -kill :%i
ExecStart=/usr/bin/vncserver :%i -localhost yes -geometry 1920x1080 -depth 24 -fg
ExecStop=/usr/bin/vncserver -kill :%i
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload

    if [[ -s "$USER_HOME/.vnc/passwd" ]]; then
      systemctl enable --now "vncserver@${VNC_DISPLAY}.service" \
        && log "  VNC active on :${VNC_DISPLAY} (localhost:$((5900+VNC_DISPLAY)))."
    elif [[ -t 0 ]]; then
      log "  Set a VNC password for ${ADMIN_USER} now (view-only optional):"
      sudo -u "$ADMIN_USER" vncpasswd "$USER_HOME/.vnc/passwd" || true
      if [[ -s "$USER_HOME/.vnc/passwd" ]]; then
        systemctl enable --now "vncserver@${VNC_DISPLAY}.service" \
          && log "  VNC active on :${VNC_DISPLAY} (localhost:$((5900+VNC_DISPLAY)))."
      fi
    else
      warn "  No VNC password set and no TTY to prompt. To finish:"
      warn "      sudo -u ${ADMIN_USER} vncpasswd"
      warn "      sudo systemctl enable --now vncserver@${VNC_DISPLAY}.service"
    fi
    log "  Connect (never expose the port): ssh -L $((5900+VNC_DISPLAY)):localhost:$((5900+VNC_DISPLAY)) ${ADMIN_USER}@<gideon-ai>"
    log "  then point a VNC viewer at localhost:$((5900+VNC_DISPLAY)). Works over SSH via the tailnet."
  fi
else
  log "[11/13] VNC/XFCE skipped (SKIP_VNC=1)"
fi

# ---- 12. Tailscale (package only) -----------------------------------------
if [[ "${SKIP_TAILSCALE:-0}" != "1" ]]; then
  log "[12/13] Tailscale (installing package; NOT authenticating)"
  if ! command -v tailscale >/dev/null 2>&1; then
    curl -fsSL "https://pkgs.tailscale.com/stable/debian/$(. /etc/os-release && echo "$VERSION_CODENAME").noarmor.gpg" \
      -o /usr/share/keyrings/tailscale-archive-keyring.gpg
    curl -fsSL "https://pkgs.tailscale.com/stable/debian/$(. /etc/os-release && echo "$VERSION_CODENAME").tailscale-keyring.list" \
      -o /etc/apt/sources.list.d/tailscale.list
    apt-get update -y
    apt-get install -y tailscale
  else
    log "  Tailscale already present: $(tailscale version | head -1)"
  fi
  systemctl enable --now tailscaled
  warn "  Tailscale installed but NOT connected. YOU run (with Tailnet Lock ready):"
  warn "      sudo tailscale up --advertise-tags=tag:gideon --advertise-routes=192.168.50.0/24"
else
  log "[12/13] Tailscale install skipped (SKIP_TAILSCALE=1)"
fi

# ---- 13. time sync + timezone ---------------------------------------------
log "[13/13] Time sync + timezone"
timedatectl set-ntp true || true
timedatectl set-timezone America/Los_Angeles || true
log "  $(timedatectl | grep 'Time zone' | sed 's/^ *//')"

# ---- summary ---------------------------------------------------------------
cat <<EOF

============================================================
 Phase 0 bootstrap complete on $(hostname).
============================================================
 Verify:
   ip -4 addr show ${PRIMARY_IF:-<nic>}          # DHCP address present
   ufw status verbose
   systemctl is-active docker fail2ban auditd apcupsd tailscaled
   systemctl is-active vncserver@${VNC_DISPLAY}.service
   ethtool ${PRIMARY_IF:-<iface>} | grep Wake-on
   apcaccess status                              # once UPS USB is connected

 Screen share (secure): VNC listens on localhost only. Reach it with
   ssh -L $((5900+VNC_DISPLAY)):localhost:$((5900+VNC_DISPLAY)) ${ADMIN_USER:-<user>}@<gideon-ai>
 (works over Tailscale), then connect a VNC viewer to localhost:$((5900+VNC_DISPLAY)).

 YOUR next interactive steps (not automated):
   1. Add your SSH key:  ssh-copy-id ${ADMIN_USER:-<user>}@<host>
      then RE-RUN this script to switch SSH to key-only.
   2. Tailscale + Tailnet Lock:
        sudo tailscale up --advertise-tags=tag:gideon --advertise-routes=192.168.50.0/24
   3. Reserve Gideon_AI's IP + record NIC MAC in reference/bom.md (§1/§3/§8).
   4. Claude build kit (creates the 'claude' user):
        CLAUDE_PUBKEY='ssh-ed25519 AAAA... claude@code' \\
          sudo bash install-claude-build-kit.sh
   5. BIOS: confirm "Restore on AC Power Loss = Power On" + WoL enabled.

 Then Phase 1 proper (Vaultwarden, AdGuard, Falco/CrowdSec, restic,
 lockdown.sh, coliNAS mergerfs+SnapRAID) per architecture/00-overview-and-phases.md "Phase model" > Phase 1.
============================================================
EOF
