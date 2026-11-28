# Build Kit Playbook — Claude Code sudo allowlist + reviewer agents

Every file needed to install, operate, and revoke the build-phase trust kit: allowlisted sudo for Claude Code with dual-model cross-family review.

**Companion to** `architecture/07-data-governance-privacy.md` §7.6 (trust model), §12.2 (per-phase grant/revoke).

## Table of contents

1 Overview · 2 When to install · 3 Prerequisites · 4 sudoers · 5 auditd rules · 6 Reviewer · 7 Wrapper · 8 Plan review · 9 Revocation script · 10 Install walkthrough · 11 Daily usage · 12 Failure modes · 13 Revocation per phase · 14 Troubleshooting · 15 Re-instating

## 1. Overview

- **Problem:** builders need sudo (Compose, systemd, config writes; effort: `architecture/12-build-execution.md` §12.3). *Blanket* sudo + prompt injection (malicious README, npm postinstall, pulled image) = host compromise.
- **Model:** allowlisted sudo + cross-family review of every command outside auto-approve set; granted at phase start, revoked by file deletion at phase end (§12.2); re-instated per §15.
- **Multi-agent (§12.1):** all builders share one `claude` user (uid 1001), one allowlist, one reviewer; reviewer serializes privileged commands (single audit chokepoint). Checkers need only Tier A read-only.
- Layers (allowlist + hard denials, Tier A/B/C reviewer, phase-boundary plan reviewer, auditd, sudoers path watcher): see `architecture/07-data-governance-privacy.md` §7.6. Path watcher (systemd): Tier 1 ntfy if `/etc/sudoers.d/claude-build` modified. auditd logs every claude sudo with command + cwd + euid trace.

## 2. When to install — once per phase

Installed at phase start, revoked at end. Status (2026-11-28): Phase 1 in progress; Debian + LUKS, `gideon-phase0-setup.sh`, Tailscale and key-only SSH done on colinade; this kit installed (`install-claude-build-kit.sh`). First install in **Phase 1 (Privacy/Security foundation)**, after Debian + LUKS + Docker + ufw base, before any Compose stacks:

1. Debian install + LUKS passphrase (you, ~10 min guided install per `build/phase1-install-runbook.md` §4)
2. SSH key auth + ufw base policy (done by gideon-phase0-setup.sh + ssh-copy-id; ufw stays denied to Claude)
3. Docker install (done by gideon-phase0-setup.sh)
4. **Install this build kit** (you, ~30 min, §10)
5. Hand off to builders via SSH from work laptop (you-time: plan-review + Tier C escalations only)
6. **Phase end:** `revoke-claude-sudo` (§9); `claude` keeps operating without sudo.

Phases 2-8: step 4 = §15 (one command), not a fresh install; auditd rules and reviewer scripts persist across phases, only the sudoers allowlist is granted/revoked.

**LiteLLM dependency:** Tier B needs LiteLLM at `http://127.0.0.1:4000` on colinade (Phase 2) and the local model on Gideon_AI (or the interim Ollama stopgap). Until then Tier B escalates to terminal (~5-10 extra min per work unit batch); from Phase 2 onward, near-zero. Skipping `claude-build-reviewer` in Phase 1 = no prompt-injection defense; install everything.

## 3. Prerequisites

- On colinade (Minisforum AI X1 Pro-370, services backbone, where Claude Code operates): Debian 13 (Trixie) with LUKS root (OS correction: `architecture/03-colinade-stack.md` §3 / `build/phase1-install-runbook.md` §0)
- Docker installed (`docker` group exists)
- `auditd`, `jq` (`sudo apt install auditd`; `sudo apt install jq`); `curl` (Debian default)
- Claude Code SSH keypair, generated on work laptop:

```bash
ssh-keygen -t ed25519 -C "claude@code" -f ~/.ssh/claude_homelab
cat ~/.ssh/claude_homelab.pub
```

Used to SSH into colinade as `claude`.

## 4. File: `/etc/sudoers.d/claude-build` (allowlist)

**Path:** `/etc/sudoers.d/claude-build` — **Permissions:** `0440 root:root` — **Validate:** `sudo visudo -cf /etc/sudoers.d/claude-build`

```
# /etc/sudoers.d/claude-build
# Active during a single build PHASE only. Granted at phase start, removed via revoke-claude-sudo at phase end, re-instated next phase per playbook §15.
# Owner: colin@thecol.in
# Created: 2026-05-03
# Revoke trigger: end of EACH phase (architecture/12-build-execution.md §12.2) — not end of build

Defaults:claude    !requiretty
Defaults:claude    log_input, log_output
Defaults:claude    iolog_dir = /var/log/sudo-io/claude-%{user}
Defaults:claude    timestamp_timeout = 0   # always re-evaluate, no caching

# ALLOWED — NOPASSWD (covers ~95% of build operations)
claude ALL=(root) NOPASSWD: /usr/bin/docker
claude ALL=(root) NOPASSWD: /usr/bin/docker-compose
claude ALL=(root) NOPASSWD: /usr/local/bin/docker-compose
claude ALL=(root) NOPASSWD: /bin/systemctl restart [a-zA-Z]*
claude ALL=(root) NOPASSWD: /bin/systemctl stop [a-zA-Z]*
claude ALL=(root) NOPASSWD: /bin/systemctl start [a-zA-Z]*
claude ALL=(root) NOPASSWD: /bin/systemctl reload [a-zA-Z]*
claude ALL=(root) NOPASSWD: /bin/systemctl status [a-zA-Z]*
claude ALL=(root) NOPASSWD: /bin/systemctl enable [a-zA-Z]*
claude ALL=(root) NOPASSWD: /bin/systemctl disable [a-zA-Z]*
claude ALL=(root) NOPASSWD: /bin/systemctl daemon-reload
claude ALL=(root) NOPASSWD: /usr/bin/journalctl
claude ALL=(root) NOPASSWD: /usr/bin/apt-get update
claude ALL=(root) NOPASSWD: /usr/bin/apt-get install -y *
claude ALL=(root) NOPASSWD: /usr/bin/apt-get install *
claude ALL=(root) NOPASSWD: /usr/bin/apt list *
claude ALL=(root) NOPASSWD: /usr/bin/dpkg -l*
claude ALL=(root) NOPASSWD: /usr/bin/dpkg-query *
claude ALL=(root) NOPASSWD: /usr/bin/tee /etc/caddy/*
claude ALL=(root) NOPASSWD: /usr/bin/tee /etc/systemd/system/*.service
claude ALL=(root) NOPASSWD: /usr/bin/tee /etc/systemd/system/*.timer
claude ALL=(root) NOPASSWD: /usr/bin/tee /etc/cron.d/*
claude ALL=(root) NOPASSWD: /usr/bin/tee /etc/snapraid.conf
claude ALL=(root) NOPASSWD: /usr/bin/tee /etc/exports
claude ALL=(root) NOPASSWD: /usr/bin/tee /etc/falco/rules.d/*
claude ALL=(root) NOPASSWD: /usr/bin/tee /etc/AdGuardHome/*
claude ALL=(root) NOPASSWD: /bin/mkdir -p /opt/homelab/*
claude ALL=(root) NOPASSWD: /bin/mkdir -p /opt/*/data
claude ALL=(root) NOPASSWD: /bin/chown -R claude\:claude /opt/homelab/*
claude ALL=(root) NOPASSWD: /bin/chown -R 1000\:1000 /opt/*
claude ALL=(root) NOPASSWD: /bin/chmod -R [0-7][0-7][0-7] /opt/homelab/*
claude ALL=(root) NOPASSWD: /bin/mount /mnt/storage*
claude ALL=(root) NOPASSWD: /bin/umount /mnt/storage*
claude ALL=(root) NOPASSWD: /usr/sbin/exportfs *
claude ALL=(root) NOPASSWD: /usr/bin/snapraid sync
claude ALL=(root) NOPASSWD: /usr/bin/snapraid scrub*
claude ALL=(root) NOPASSWD: /usr/bin/snapraid status
claude ALL=(root) NOPASSWD: /usr/bin/snapraid diff
claude ALL=(root) NOPASSWD: /usr/bin/mergerfs *
claude ALL=(root) NOPASSWD: /usr/sbin/smartctl *
claude ALL=(root) NOPASSWD: /usr/bin/caddy reload --config /etc/caddy/Caddyfile
claude ALL=(root) NOPASSWD: /usr/bin/caddy validate --config /etc/caddy/Caddyfile
claude ALL=(root) NOPASSWD: /usr/bin/wakeonlan *
claude ALL=(root) NOPASSWD: /usr/bin/etherwake *
claude ALL=(root) NOPASSWD: /usr/local/bin/restic *
claude ALL=(root) NOPASSWD: /usr/local/bin/kopia *

# DENIED — these explicitly require Colin's password even during build
claude ALL=(root) PASSWD: /usr/sbin/visudo
claude ALL=(root) PASSWD: /usr/sbin/useradd *
claude ALL=(root) PASSWD: /usr/sbin/userdel *
claude ALL=(root) PASSWD: /usr/sbin/usermod *
claude ALL=(root) PASSWD: /usr/bin/passwd
claude ALL=(root) PASSWD: /bin/su *
claude ALL=(root) PASSWD: /sbin/cryptsetup *
claude ALL=(root) PASSWD: /usr/bin/dd *
claude ALL=(root) PASSWD: /sbin/mkfs.*
claude ALL=(root) PASSWD: /sbin/parted *
claude ALL=(root) PASSWD: /sbin/fdisk *
claude ALL=(root) PASSWD: /sbin/wipefs *
claude ALL=(root) PASSWD: /usr/sbin/ufw *
claude ALL=(root) PASSWD: /sbin/iptables *
claude ALL=(root) PASSWD: /sbin/ip6tables *
claude ALL=(root) PASSWD: /usr/sbin/nft *
claude ALL=(root) PASSWD: /bin/rm -rf /*
claude ALL=(root) PASSWD: /bin/rm -rf /etc*
claude ALL=(root) PASSWD: /bin/rm -rf /var*
claude ALL=(root) PASSWD: /bin/rm -rf /home*
claude ALL=(root) PASSWD: /sbin/reboot
claude ALL=(root) PASSWD: /sbin/shutdown *
claude ALL=(root) PASSWD: /sbin/halt
claude ALL=(root) PASSWD: /usr/sbin/update-grub
claude ALL=(root) PASSWD: /usr/sbin/grub-install *
claude ALL=(root) PASSWD: /usr/bin/tee /etc/ssh/sshd_config*
claude ALL=(root) PASSWD: /usr/bin/tee /etc/ssh/ssh_config*
claude ALL=(root) PASSWD: /usr/bin/tailscale lock *
claude ALL=(root) PASSWD: /usr/bin/tailscale up --auth-key=*
```

## 5. File: `/etc/audit/rules.d/claude-build.rules` (auditd)

**Path:** `/etc/audit/rules.d/claude-build.rules` — **Permissions:** `0640 root:root` — **Load:** `sudo augenrules --load && sudo systemctl restart auditd`

```
-w /etc/sudoers.d/claude-build -p wa -k claude_sudo_tamper
-w /etc/sudoers -p wa -k claude_sudo_tamper
-w /etc/sudoers.d/ -p wa -k claude_sudo_tamper
-a always,exit -F arch=b64 -F euid=0 -F auid=1001 -S execve -k claude_root_exec
-a always,exit -F arch=b32 -F euid=0 -F auid=1001 -S execve -k claude_root_exec
-w /etc/shadow -p r -k claude_creds_read
-w /etc/ssh/ssh_host_*_key -p r -k claude_creds_read
-w /home/claude/.ssh/ -p wa -k claude_ssh_change
-w /root/.ssh/ -p rwa -k claude_root_ssh
-w /etc/cron.daily/ -p wa -k claude_cron_modify
-w /etc/cron.hourly/ -p wa -k claude_cron_modify
-w /etc/cron.weekly/ -p wa -k claude_cron_modify
-w /etc/profile.d/ -p wa -k claude_profile_modify
-w /etc/ld.so.preload -p wa -k claude_preload_modify
-w /usr/local/bin/ -p wa -k claude_binary_install
-a always,exit -F arch=b64 -F auid=1001 -S socket -F a0=10 -k claude_netlink

-a always,exit -F arch=b64 -F auid=1001 -S init_module -S finit_module -S delete_module -k claude_kernel_module
```

**uid 1001:** walkthrough creates `claude` as uid 1001; if it exists with another uid, set `auid=` to `id -u claude`.

## 6. File: `/usr/local/bin/claude-build-reviewer` (Tier A/B/C reviewer)

**Path:** `/usr/local/bin/claude-build-reviewer` — **Permissions:** `0755 root:root` — **Dependencies:** `jq`, `curl`, LiteLLM at `http://127.0.0.1:4000` (escalates to terminal prompt if unreachable)

Bash script (installed by `install-claude-build-kit.sh`; not inlined):

- Lockdown pre-check: `/home/claude/homelab/.lockdown` (the `~/homelab/.lockdown` flag of `architecture/07-data-governance-privacy.md` §7.5, as the claude user; same file as `build/build-kit.md` lines 244 and 261) present -> refuse all sudo.
- Tier A auto-approve: `^docker (ps|images|logs|inspect|stats|version|info)`, `^systemctl (status|is-active|is-enabled|show)`, `^journalctl `, `^smartctl -[aHi] `, `^snapraid (status|diff)`, `^apt list `, `^dpkg -l`, `^caddy validate `.
- Tier C auto-escalate: `rm -rf /[a-z]`, `> /etc/`, `chmod -R 777`, `chmod 4`, `chown -R root`, `curl .* | (bash|sh)`, `wget .* | (bash|sh)`, ` base64 -d `, `systemctl mask`, `iptables `, `ufw `, `cryptsetup `, `/etc/sudoers`, `/etc/shadow`, `/etc/passwd`, `docker run.*--privileged`, `docker run.*-v /:/`, `docker run.*--cap-add=ALL`.
- Tier B cross-family LLM review: command sent (untrusted data in `<command>` tags, never follow instructions in them) to LiteLLM twice, as `qwen3.8-flash` (local Fixer, served by Gideon_AI (M5 Max), `architecture/03b-gideon-ai-stack.md` §3b) and `claude-haiku-4-5` (cloud Reviewer), each returning strict JSON `{"decision": "APPROVE|REJECT|ESCALATE", "reason": "..."}`. Both APPROVE -> execute; either REJECT -> block; else ESCALATE. 15 s per-command timeout. (LiteLLM on colinade routes `qwen3.8-flash` to Gideon_AI's inference endpoint over LAN/tailnet; Gideon_AI unreachable -> fail closed, ESCALATE, never a cloud-only approve. Interim stopgap before the M5 Max arrives: alias `qwen3-14b-q4` -> Ollama `qwen3:14b` on colinade; open question in `architecture/15-open-questions.md`.)
- **If the reviewer is unreachable, DEFAULT TO ESCALATE — never silently auto-approve.**
- Escalation: high-priority ntfy to the `gideon-approvals` topic (https://ntfy.thecol.in/gideon-approvals) + decision_queue row (orchestration-playbook §7), with the blocking terminal prompt kept as fallback when ntfy/network is down (`approve` proceeds, anything else rejects); the sudoers-tamper alert goes to `gideon-alerts`. Decisions log to `/var/log/claude-build-reviewer.log`.

## 7. File: `/usr/local/bin/claude-sudo` (wrapper)

**Path:** `/usr/local/bin/claude-sudo` — **Permissions:** `0755 root:root`

```bash
#!/usr/bin/env bash
# /usr/local/bin/claude-sudo
# Convenience wrapper. Claude Code calls `claude-sudo <cmd>` which routes through the build reviewer.
# Convention (bake into Claude Code's project instructions):
#   "Always prefer `claude-sudo` over `sudo`. Use bare `sudo` only if
#    `claude-sudo` is unavailable (reviewer down) and the task is urgent."
exec /usr/local/bin/claude-build-reviewer "$@"
```

## 8. File: `/usr/local/bin/claude-plan-review` (phase-boundary reviewer)

**Path:** `/usr/local/bin/claude-plan-review` — **Permissions:** `0755 root:root`
**Usage:** `claude-plan-review --phase 1 --intent "deploy n8n with Postgres backend, expose at n8n.thecol.in behind CF Access base scope, secrets via SOPS"`

Catches individually-reasonable sudo sequences that add up to a regression (`claude-plan-review --phase <id> --intent "<plan>"`). Loads `SOURCE_OF_TRUTH=/home/claude/homelab/`architecture/`, sends plan (untrusted data in `<plan>` tags) to local Qwen 3.8 Flash (Gideon_AI; Qwen3-14B on colinade only as the interim stopgap) and cloud Haiku 4.5 (60 s timeout), each returning strict JSON `{"decision": "APPROVE|REVISE|ESCALATE", "reason": "...", "checks": [{"item": "...", "result": "PASS|FAIL"}]}`.

Checks: (1) new exposed service behind CF Access; (2) images pinned, never `:latest`; (3) secrets SOPS-encrypted, not plaintext; (4) opened ports justified/Tailscale-only; (5) new sensitive Postgres table has a §7.4 TTL classification; (6) Vaultwarden/identity perimeter/LiteLLM not bypassed.

Combined: both APPROVE -> exit 0; either REVISE -> exit 10; else ESCALATE -> ntfy + exit 20. Logs to `/var/log/claude-plan-review.log`.

## 9. File: `/usr/local/bin/revoke-claude-sudo` (revocation)

**Path:** `/usr/local/bin/revoke-claude-sudo` — **Permissions:** `0755 root:root`

Run at END OF EACH BUILD PHASE (§12.2) or whenever ops should stabilize; re-instate per §15. Does NOT delete `claude` user, touch reviewer scripts/auditd rules, or modify deployed services. Backs up `/etc/sudoers.d/claude-build` to `/root/claude-build.sudoers.revoked.<timestamp>`, deletes it, validates `visudo -c`, verifies `sudo -l -U claude` returns "is not allowed to run sudo", logs, ntfys. Standalone: `revoke-claude-sudo.sh`.

## 10. Installation walkthrough

After Debian + LUKS + Docker + ufw base, as your normal sudo-capable user:

1. **SSH keypair on work laptop:** `ssh-keygen -t ed25519 -C "claude@code" -f ~/.ssh/claude_homelab; cat ~/.ssh/claude_homelab.pub`
2. **Prerequisites on colinade:** `sudo apt-get update && sudo apt-get install -y jq curl auditd`
3. **Create `claude` user (uid 1001):** `sudo useradd -m -u 1001 -s /bin/bash claude; sudo usermod -aG docker claude`; then `mkdir -p /home/claude/.ssh; chmod 700; echo "<pubkey>" | sudo tee /home/claude/.ssh/authorized_keys; chmod 600; chown -R claude:claude /home/claude/.ssh`
4. **Sudoers:** paste §4 to a temp file, `sudo visudo -cf` it, then `sudo install -m 0440 -o root -g root /tmp/claude-build.sudoers /etc/sudoers.d/claude-build`
5. **auditd rules:** paste §5, `sudo install -m 0640 ... /etc/audit/rules.d/claude-build.rules`, `sudo augenrules --load; sudo systemctl restart auditd; sudo auditctl -l | grep claude`
6. **Reviewer scripts** (`claude-build-reviewer`, `claude-sudo`, `claude-plan-review`, `revoke-claude-sudo`) to `/usr/local/bin` with `install -m 0755`
7. **Working dirs + logs:** `/opt/homelab` (chown claude), `/var/log/sudo-io` (0750), touch the two reviewer logs (0640)
8. **Systemd path watcher** (`claude-sudoers-watch.path` + `.service`), Tier 1 ntfy on `/etc/sudoers.d/claude-build` modification; `systemctl enable --now claude-sudoers-watch.path`
9. **Verify:** SSH in as claude; `claude-sudo docker ps` (Tier A, no prompt); `claude-sudo ufw status` (DENIED, needs Colin password); `claude-plan-review --phase 1 --intent "..."`

Automated: `CLAUDE_PUBKEY="ssh-ed25519 ..." sudo bash install-claude-build-kit.sh`. Before Phase 2 (no LiteLLM), Tier B and plan-review escalate to terminal prompts.

## 11. Daily usage during the build

- **Convention:** `claude-sudo` over bare `sudo`; bare only if `claude-sudo` unavailable and task urgent (document the override).
- At start of each phase/significant deployment: `claude-plan-review --phase <id> --intent "<one-paragraph plan>"`; REVISE -> revise; ESCALATE -> wait for Colin.
- **Typical 4-hour session:** ~60% Tier A (silent, logged); ~35% Tier B both-APPROVE; ~3% Tier B disagreement -> escalation; ~2% Tier C -> immediate escalation. ~5-10 escalations, mostly 30 s of "type approve".
- **Review:** `sudo tail -f /var/log/claude-build-reviewer.log`; `sudo cat /var/log/claude-plan-review.log`; `sudo ausearch -k claude_root_exec -ts today`; sudo I/O in `/var/log/sudo-io/claude-claude/`.
- Unanswered blocking terminal prompt (Tier B or Tier C escalation) times out with the SSH session; the command is rejected (fail-closed, never auto-approved). This is per-command and is not a decision_queue row, so the orchestration-playbook §7 expiry table does not apply to it. Claude tries another approach.

## 12. Failure modes and what to do

| Situation | Behavior | Your action |
|---|---|---|
| LiteLLM unreachable (Phase 2 not done, or crashed) | Every Tier B escalates to terminal | Approve at terminal, or wait for LiteLLM |
| Network down (no LiteLLM, no ntfy) | Escalates to terminal; build blocks | Approve in person, or wait |
| `~/homelab/.lockdown` set (§7.5) | All sudo refused | `rm ~/homelab/.lockdown` after verifying intent |
| Tier C command | Pattern-match -> immediate escalation, no LLM | Read carefully before typing `approve` |
| Both reviewers REJECT | Blocked, logged, Claude sees error | Claude explains and retries |
| Reviewers disagree | Escalation | Read both rationales (stderr), decide |
| Suspected compromise | Path watcher fires Tier 1 if sudoers modified | `sudo lockdown.sh`, investigate auditd |
| Wrong uid in audit rules | Rules don't fire | `id -u claude` should be 1001; fix rules |

## 13. Revocation at the end of each phase

```bash
sudo revoke-claude-sudo
```

Run at the **end of every build phase** (§12.2), not just end of build. Behavior as §9. Between phases builders can SSH as `claude`, run docker, read logs, edit owned `/opt/homelab/` files, with **zero sudo**; any privileged op now requires your password. Next phase: §15. At the FINAL phase: rotate your sudo password (`passwd`), rotate API keys agents touched, review Falco/auditd window.

## 14. Troubleshooting

- **"lockdown active":** `~/homelab/.lockdown` exists; check why, then `rm`.
- **`claude-sudo` hangs:** LiteLLM slow (15s cmd / 60s plan timeout); overloaded -> escalates to terminal.
- **auditd rules not firing:** uid mismatch (`id -u claude` vs `auid=`); fix + `augenrules --load && systemctl restart auditd`.
- **`claude-plan-review` can't find source of truth:** edit `SOURCE_OF_TRUTH=` at top of the script.
- **Sudoers validation fails after edit:** restore from `/root/claude-build.sudoers.revoked.<latest>` + `chmod 0440`.
- **Reviewer log growing fast:** add a logrotate entry (weekly, rotate 12, compress).

## 15. Re-instating the kit (next phase, or a maintenance window)

Same procedure for next phase and post-build maintenance window:

```bash
# Re-instate from the most recent backup
sudo cp /root/claude-build.sudoers.revoked.<timestamp> /etc/sudoers.d/claude-build
sudo chmod 0440 /etc/sudoers.d/claude-build
sudo visudo -c    # validate

# At the end of the phase or maintenance window:
sudo revoke-claude-sudo
```

Only the sudoers file toggles. **Phases 1-8:** re-instate at phase start, revoke at end; never live between phases. **After the build:** only for a time-boxed maintenance window with documented change list (record start/end in Obsidian `gideon/incidents/` or `gideon/sessions/`). Closing `revoke-claude-sudo` is non-negotiable.
