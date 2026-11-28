#!/usr/bin/env bash
# /usr/local/bin/revoke-claude-sudo
# ============================================================================
# Run at the end of EACH build phase (architecture/12-build-execution.md §12.2), or after any maintenance window (and whenever you decide
# operations have stabilized). This rescinds Claude Code's elevated build
# privileges and verifies the rescission worked.
#
# What this does NOT do:
#   - Delete the `claude` user. Claude continues to operate the homelab
#     for ongoing tasks (running `docker` commands as a docker-group user,
#     reading logs, editing files in /opt/homelab/ it owns). It just
#     loses sudo entirely.
#   - Touch the reviewer scripts. They stay installed; they're useful for
#     audit purposes and for any future build/maintenance windows where
#     you want to temporarily reinstate elevated trust.
#   - Modify any deployed services. Everything keeps running.
#
# What this DOES do:
#   - Removes /etc/sudoers.d/claude-build
#   - Logs the revocation timestamp
#   - Verifies that `sudo -u claude sudo -l` shows no privileges
#   - Sends a confirmation ntfy
#   - Reminds you to rotate YOUR sudo password
# ============================================================================

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Must run as root (your sudo): sudo revoke-claude-sudo" >&2
  exit 1
fi

TIMESTAMP="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
SUDOERS_FILE="/etc/sudoers.d/claude-build"
LOG="/var/log/claude-build-reviewer.log"

echo "============================================================"
echo "Revoking Claude build sudo privileges"
echo "============================================================"

# --- Confirm intent ---
echo ""
echo "This will:"
echo "  1. Delete $SUDOERS_FILE"
echo "  2. Validate sudoers integrity"
echo "  3. Verify Claude has no remaining sudo privileges"
echo "  4. Log the revocation"
echo ""
echo "After this runs, Claude can no longer execute privileged commands."
echo "All running services continue normally."
echo ""
read -p "Proceed? (yes/no): " confirm
if [[ "$confirm" != "yes" ]]; then
  echo "Aborted."
  exit 0
fi

# --- 1. Backup before deletion (in case you need to reinstate) ---
if [[ -f "$SUDOERS_FILE" ]]; then
  BACKUP="/root/claude-build.sudoers.revoked.$(date +%Y%m%d-%H%M%S)"
  cp "$SUDOERS_FILE" "$BACKUP"
  chmod 0600 "$BACKUP"
  echo "[1/5] Backed up to $BACKUP"
else
  echo "[1/5] No sudoers file found — already revoked?"
  exit 0
fi

# --- 2. Remove ---
rm -f "$SUDOERS_FILE"
echo "[2/5] Deleted $SUDOERS_FILE"

# --- 3. Validate sudoers integrity ---
if visudo -c >/dev/null 2>&1; then
  echo "[3/5] Sudoers integrity OK"
else
  echo "[3/5] ERROR: sudoers validation failed after removal!"
  echo "       Restoring from backup."
  cp "$BACKUP" "$SUDOERS_FILE"
  exit 1
fi

# --- 4. Verify Claude has no sudo ---
echo "[4/5] Verifying Claude has no remaining sudo privileges..."
CLAUDE_SUDO_LIST="$(sudo -l -U claude 2>&1 || true)"
if echo "$CLAUDE_SUDO_LIST" | grep -q "is not allowed to run sudo"; then
  echo "       Confirmed: claude has zero sudo privileges"
elif echo "$CLAUDE_SUDO_LIST" | grep -q "(root)"; then
  echo "       WARNING: claude still has some sudo privileges:"
  echo "$CLAUDE_SUDO_LIST"
  echo "       Check for additional sudoers files in /etc/sudoers.d/"
else
  echo "       Sudo list output: $CLAUDE_SUDO_LIST"
fi

# --- 5. Log + notify ---
echo "$TIMESTAMP REVOKED-BY-COLIN sudo privileges removed for claude" >> "$LOG"
echo "[5/5] Logged to $LOG"

curl -sS --max-time 5 \
  -H "Title: Claude build privileges revoked" \
  -H "Priority: default" \
  -H "Tags: lock,white_check_mark" \
  -d "Build phase complete. Claude sudo revoked at $TIMESTAMP. Backup at $BACKUP." \
  https://ntfy.thecol.in/gideon-incidents >/dev/null 2>&1 || true

echo ""
echo "============================================================"
echo "REVOCATION COMPLETE"
echo "============================================================"
echo ""
echo "Recommended follow-up actions (per architecture/07-data-governance-privacy.md §7.5):"
echo ""
echo "  1. Rotate YOUR sudo password — you typed it many times during"
echo "     the build. Run: passwd"
echo ""
echo "  2. Rotate any API keys Claude Code touched. The \`claude\` user"
echo "     no longer needs them, but credential hygiene says rotate"
echo "     after a privileged session ends."
echo ""
echo "  3. Run a final Falco + auditd review of the build window to look"
echo "     for any anomalies you might have missed during deployment."
echo ""
echo "  4. Record this phase as complete in the architecture/00-overview-and-phases.md header Status line and the"
echo "     build window closed."
echo ""
echo "Backup of revoked sudoers: $BACKUP"
echo "(Keep this. If you need to do a future maintenance window with"
echo "elevated Claude trust, you can re-install with:"
echo "  cp $BACKUP /etc/sudoers.d/claude-build && chmod 0440 /etc/sudoers.d/claude-build"
echo "and run revoke-claude-sudo again when done.)"
echo "============================================================"
