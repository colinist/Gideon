#!/usr/bin/env bash
# install-claude-build-kit.sh
# ============================================================================
# Run as root (or via your existing sudo) once during Phase 1 setup.
# Idempotent — safe to re-run.
#
# Usage:
#   sudo bash install-claude-build-kit.sh
#
# What it does:
#   1. Creates the `claude` user (if missing), adds to docker group
#   2. Sets up SSH key-based access for Claude Code's session
#   3. Installs the sudoers allowlist
#   4. Installs the reviewer scripts to /usr/local/bin
#   5. Installs the auditd rules and reloads
#   6. Creates /opt/homelab/ as Claude's working directory
#   7. Installs the systemd service that watches for tampering
#
# Pre-requisites:
#   - jq, curl installed
#   - Docker installed and `docker` group exists
#   - auditd installed (apt install auditd)
#   - LiteLLM at http://127.0.0.1:4000 is NOT required for install: it deploys in Phase 2. Until then the reviewer escalates every Tier B command to the terminal; do not skip the reviewer.
# ============================================================================

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Must run as root: sudo bash $0" >&2
  exit 1
fi

CLAUDE_HOME="/home/claude"
CLAUDE_PUBKEY="${CLAUDE_PUBKEY:-}"   # set via env var: CLAUDE_PUBKEY="ssh-ed25519 AAAA..."

if [[ -z "$CLAUDE_PUBKEY" ]]; then
  echo "ERROR: CLAUDE_PUBKEY env var must be set to Claude Code's SSH public key." >&2
  echo "Example: CLAUDE_PUBKEY='ssh-ed25519 AAAA... claude@code' sudo bash $0" >&2
  exit 1
fi

# --- 1. Create claude user ---
if id claude &>/dev/null; then
  echo "[1/7] User 'claude' already exists, skipping creation"
else
  echo "[1/7] Creating 'claude' user with UID 1001"
  useradd -m -u 1001 -s /bin/bash claude
fi

# Ensure docker group membership
if getent group docker &>/dev/null; then
  usermod -aG docker claude
  echo "  Added claude to docker group"
else
  echo "  WARNING: docker group does not exist yet. Re-run after Docker install."
fi

# --- 2. SSH key for Claude Code ---
echo "[2/7] Setting up SSH for Claude Code session"
mkdir -p "$CLAUDE_HOME/.ssh"
chmod 700 "$CLAUDE_HOME/.ssh"
echo "$CLAUDE_PUBKEY" > "$CLAUDE_HOME/.ssh/authorized_keys"
chmod 600 "$CLAUDE_HOME/.ssh/authorized_keys"
chown -R claude:claude "$CLAUDE_HOME/.ssh"

# --- 3. Sudoers allowlist ---
echo "[3/7] Installing sudoers allowlist"
install -m 0440 -o root -g root \
  ./claude-build.sudoers /etc/sudoers.d/claude-build
visudo -cf /etc/sudoers.d/claude-build
echo "  Sudoers file installed and validated"

# --- 4. Reviewer scripts ---
echo "[4/7] Installing reviewer scripts"
install -m 0755 -o root -g root ./claude-build-reviewer /usr/local/bin/claude-build-reviewer
install -m 0755 -o root -g root ./claude-sudo /usr/local/bin/claude-sudo
install -m 0755 -o root -g root ./claude-plan-review /usr/local/bin/claude-plan-review
install -m 0755 -o root -g root ./revoke-claude-sudo.sh /usr/local/bin/revoke-claude-sudo

# Required tools
which jq >/dev/null 2>&1 || apt-get install -y jq
which curl >/dev/null 2>&1 || apt-get install -y curl

# Reviewer log
touch /var/log/claude-build-reviewer.log /var/log/claude-plan-review.log
chmod 0640 /var/log/claude-build-reviewer.log /var/log/claude-plan-review.log

# --- 5. auditd rules ---
echo "[5/7] Installing auditd rules"
if which augenrules >/dev/null 2>&1; then
  install -m 0640 -o root -g root \
    ./claude-build.audit.rules /etc/audit/rules.d/claude-build.rules
  augenrules --load
  systemctl restart auditd || true
  echo "  Audit rules loaded"
else
  echo "  WARNING: auditd not installed. Run: apt install auditd, then re-run this script"
fi

# --- 6. Working directory ---
echo "[6/7] Creating /opt/homelab/ working directory"
mkdir -p /opt/homelab
chown -R claude:claude /opt/homelab
chmod 0755 /opt/homelab

# Sudo I/O log directory
mkdir -p /var/log/sudo-io
chmod 0750 /var/log/sudo-io

# --- 7. Tamper watcher (systemd path unit) ---
echo "[7/7] Installing tamper watcher"
cat > /etc/systemd/system/claude-sudoers-watch.path <<'EOF'
[Unit]
Description=Watch claude-build sudoers for tampering
After=auditd.service

[Path]
PathChanged=/etc/sudoers.d/claude-build

[Install]
WantedBy=multi-user.target
EOF

cat > /etc/systemd/system/claude-sudoers-watch.service <<'EOF'
[Unit]
Description=Notify on claude-build sudoers modification

[Service]
Type=oneshot
ExecStart=/usr/bin/curl -sS --max-time 5 \
  -H "Title: ALERT - claude-build sudoers modified" \
  -H "Priority: urgent" \
  -H "Tags: warning,lock" \
  -d "Someone modified /etc/sudoers.d/claude-build at $(date -u). Investigate immediately." \
  https://ntfy.thecol.in/gideon-alerts
EOF

systemctl daemon-reload
systemctl enable --now claude-sudoers-watch.path

echo ""
echo "============================================================"
echo "Build kit installed."
echo ""
echo "Next steps:"
echo "  1. Test Claude SSH access: ssh claude@<host> from Claude Code's machine"
echo "  2. Test sudo allowlist:    sudo -u claude claude-sudo docker ps"
echo "  3. At the END OF EACH PHASE, run: sudo revoke-claude-sudo (re-instate per build-kit-playbook.md §15)"
echo ""
echo "Reviewer scripts assume LiteLLM is at http://127.0.0.1:4000."
echo "If you're installing this BEFORE Phase 2 (LiteLLM deploy), the"
echo "reviewer will escalate every Tier B command to Colin until LiteLLM"
echo "comes up. That's the safe default."
echo "============================================================"
