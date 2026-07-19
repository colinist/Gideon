# Claude Code Permissions Playbook (BUILD-PHASE ONLY)

Companion to `build-kit-playbook.md`, `orchestration-playbook.md`, and source-of-truth §7.6 / §12. Configures Claude Code's tool-permission gate during the *active build* so the agentic phases don't drown in approval prompts — then tears down at the end of build to a much narrower maintenance config.

**Status:** Spec ready 2026-05-21. Apply before Phase 2 (the first phase with meaningful Claude Code build volume). Tear down per §11 at end of Phase 8 (or end of last actually-built phase).

**Scope discipline.** This is a **build-time** operational tool. It mirrors `build-kit-playbook.md`'s lifecycle: granted at build start, revoked at build end. Day-to-day Gideon operation after the build does NOT use this config; §10 specifies the much narrower post-build replacement. Leaving the build-time config in place after build = exactly the audit-surface risk source-of-truth §7.6 and §14 DON'T-list warn against.

**Naming note.** This is the *Claude Code IDE / runtime* permission layer. The *sudo allowlist* layer on Gideon_AI is `build-kit-playbook.md`. They are independent gates. **Both are needed during build.** Confusing them is the most common mistake.

-----

## Table of contents

1. Problem statement and the two-gate model
2. What an `allowedTools` config can and can't do
3. The Gideon build-time project config — `.claude/settings.json`
4. Per-host extensions (Gideon_AI builder-agent settings, build-time)
5. Auto mode as a complementary layer
6. The deny-list — patterns that stay prompted forever
7. Per-phase friction expectations (build-time)
8. Maintenance and growth rules during build
9. Failure modes
10. Post-build maintenance config (the replacement)
11. Teardown procedure at end of build
12. Apply procedure

-----

## 1. Problem statement and the two-gate model

**The build-time problem.** Per Anthropic's own measurement, users approve ~93% of Claude Code permission prompts — most prompts are signal-poor, creating approval fatigue without adding safety. Phase 2 of the Gideon build alone runs ~25-35 hours of Claude Code agent time. Without a permissions config, that translates to several hundred individual approval taps, which triples build elapsed time and defeats the multi-agent execution model entirely.

**Why this problem mostly disappears post-build.** Day-to-day Gideon operation uses self-healing primitives (n8n + Qwen3-14B + runbooks per source-of-truth §6.5) for routine ops; Claude Code is invoked only when Colin manually opens it for a specific maintenance task. That's a low-volume, high-attention pattern where each prompt is signal, not noise. Hence the lifecycle: broad allowlist during build, narrow allowlist post-build.

**What does NOT solve the build-time problem:**

- Instructions in `CLAUDE.md` or system prompts telling Claude to "automate everything." The permission gate is enforced by the Claude Code *runtime* around the model, not by the model. The model cannot turn it off; only configuration can.
- Telling Claude to skip checks. Same reason.
- Hoping Claude learns the project's tolerance over time. It doesn't — every session starts fresh on permissions.

**What does solve it:**

- A pre-approved `allowedTools` list in `.claude/settings.json` — the right answer for build daily work.
- Optionally, Auto mode (Anthropic's classifier-based middle ground, shipped March 2026) layered on top.
- `--dangerously-skip-permissions` only in fully sandboxed environments (never on Gideon_AI, never on the work laptop).

**The two-gate model during build:**

```
   Work laptop                        Gideon_AI (host)
   +----------------------+           +----------------------+
   | Claude Code IDE       | SSH ---> | Claude Code (claude   |
   |  ^                    |           |  uid 1001)            |
   |  +- .claude/settings  |           |  ^                    |
   |     .json (gate 1)    |           |  +- ~/.claude/        |
   |                       |           |  |  settings.json    |
   |                       |           |  |  (gate 1, host)   |
   |                       |           |  |                   |
   |                       |           |  +- sudo ->           |
   |                       |           |     claude-build-    |
   |                       |           |     reviewer         |
   |                       |           |     (gate 2)         |
   +----------------------+           +----------------------+
```

- **Gate 1 (Claude Code allowedTools)** — exists wherever Claude Code is running. This document configures it.
- **Gate 2 (build-kit reviewer)** — exists only on Gideon_AI, only during a build-active phase. `build-kit-playbook.md` configures it.

**At end of build, Gate 2 is revoked entirely** (build-kit revoke procedure runs). **At end of build, Gate 1 is narrowed**, not removed (§10-11 below).

-----

## 2. What an `allowedTools` config can and can't do

### Can

- Pre-approve specific tool patterns (`Read`, `Write`, `Edit`, `Glob`, `Grep`) — file ops execute silently
- Pre-approve specific Bash command patterns (`Bash(git *)`, `Bash(docker ps)`) — matching commands execute silently
- Persist across sessions (file-based, version-controllable)
- Be scoped per-project (`.claude/settings.json` at project root) or per-user (`~/.claude/settings.json`)

### Cannot

- Override Claude Code's hard-coded dangerous-pattern blocks
- Bypass Gate 2 (the build-kit sudo allowlist on Gideon_AI) — that's a separate kernel-enforced gate
- Stop hooks (PreToolUse hooks still fire and can still block)
- Be changed mid-session by Claude itself

### Important quirk

There is a known issue where `--allowedTools` CLI flag is ignored when combined with `--dangerously-skip-permissions`. The `settings.json` file approach does not have this issue. **Always prefer the file.** Use `--disallowedTools` for explicit deny lists if you ever invoke bypass mode in a sandboxed CI environment.

-----

## 3. The Gideon build-time project config — `.claude/settings.json`

Place at the **root of the project repo** (the directory containing `thecolinsourceoftruth.md`, the playbooks, etc.). Version-control it. This file controls Claude Code permissions for any build-phase session.

**This file is replaced by the §10 narrow version at end of build, not deleted.**

```json
{
  "_comment": "Build-phase allowedTools per claude-code-permissions-playbook.md §3. Replace with §10 post-build config when build completes.",
  "allowedTools": [
    "Read",
    "Write",
    "Edit",
    "Glob",
    "Grep",
    "NotebookEdit",
    "WebFetch",
    "WebSearch",

    "Bash(git status*)",
    "Bash(git diff*)",
    "Bash(git log*)",
    "Bash(git show*)",
    "Bash(git add*)",
    "Bash(git commit*)",
    "Bash(git push*)",
    "Bash(git pull*)",
    "Bash(git fetch*)",
    "Bash(git checkout*)",
    "Bash(git branch*)",
    "Bash(git stash*)",
    "Bash(git tag*)",
    "Bash(git remote*)",
    "Bash(git config*)",
    "Bash(gh *)",

    "Bash(ls*)",
    "Bash(cat*)",
    "Bash(head*)",
    "Bash(tail*)",
    "Bash(find*)",
    "Bash(grep*)",
    "Bash(rg*)",
    "Bash(wc*)",
    "Bash(jq*)",
    "Bash(yq*)",
    "Bash(diff*)",
    "Bash(tree*)",
    "Bash(file*)",
    "Bash(stat*)",
    "Bash(realpath*)",
    "Bash(readlink*)",

    "Bash(mkdir*)",
    "Bash(touch*)",
    "Bash(cp*)",
    "Bash(mv*)",
    "Bash(echo*)",
    "Bash(printf*)",
    "Bash(tee*)",
    "Bash(envsubst*)",

    "Bash(docker ps*)",
    "Bash(docker logs*)",
    "Bash(docker inspect*)",
    "Bash(docker images*)",
    "Bash(docker volume ls*)",
    "Bash(docker network ls*)",
    "Bash(docker compose config*)",
    "Bash(docker compose ps*)",
    "Bash(docker compose logs*)",

    "Bash(systemctl status*)",
    "Bash(systemctl is-active*)",
    "Bash(systemctl is-enabled*)",
    "Bash(systemctl list-units*)",
    "Bash(systemctl --user status*)",
    "Bash(journalctl --no-pager*)",

    "Bash(ssh gideon-ai*)",
    "Bash(ssh colinas*)",
    "Bash(ssh gideon-beast*)",
    "Bash(scp*)",
    "Bash(rsync --dry-run*)",
    "Bash(rsync -n*)",

    "Bash(curl --head*)",
    "Bash(curl -s -o /dev/null*)",
    "Bash(dig*)",
    "Bash(host*)",
    "Bash(nslookup*)",
    "Bash(ping -c*)",
    "Bash(traceroute*)",
    "Bash(nc -zv*)",

    "Bash(python3 -c*)",
    "Bash(python -c*)",
    "Bash(node -e*)",
    "Bash(node --version*)",
    "Bash(python3 --version*)",

    "Bash(restic snapshots*)",
    "Bash(restic stats*)",
    "Bash(restic check*)",
    "Bash(borg list*)",
    "Bash(borg info*)",

    "Bash(npm install)",
    "Bash(npm ci)",
    "Bash(npm run*)",
    "Bash(npm test*)",
    "Bash(npm pack*)",
    "Bash(pip install --user*)",
    "Bash(pip list*)",
    "Bash(pip show*)",

    "Bash(uptime*)",
    "Bash(whoami)",
    "Bash(hostname*)",
    "Bash(date*)",
    "Bash(df*)",
    "Bash(du*)",
    "Bash(free*)",
    "Bash(ps*)",
    "Bash(top -n 1*)"
  ]
}
```

### Why this list (build-time rationale)

- **File ops (Read/Write/Edit/Glob/Grep/NotebookEdit)** unrestricted. Operate on project tree only.
- **WebFetch/WebSearch** enabled. Heavy doc lookup during build; refusing risks Claude inventing API shapes.
- **Read-only `Bash`** patterns unrestricted. Can't change state.
- **Git** broad. Recoverable.
- **`docker` read-only** allowed; state-changing docker commands NOT.
- **`systemctl status*`** allowed; `start/stop/restart/reload/enable/disable` NOT.
- **`ssh`** to homelab hosts allowed; actual privileged work gated by Gate 2.
- **`rsync --dry-run`** allowed; full rsync deliberately not.
- **`curl --head` / `curl -s -o /dev/null`** allowed — checks endpoint reachability, doesn't follow content into shell.
- **Package installs narrow**: only lockfile-based or `--user`. Targeted installs need approval each time.

-----

## 4. Per-host extensions (build-time on Gideon_AI)

The project `.claude/settings.json` covers the safe baseline. On Gideon_AI itself, the `claude` user (uid 1001, per build-kit §3) needs **additional** allowed patterns because that's where the deployment work happens.

Place at `/home/claude/.claude/settings.json` on Gideon_AI. **Do not version-control this in the project repo** — host-specific, references local paths. Keep in host config backup.

**This file is deleted at end of build per §11, not replaced.** Post-build, the `claude` user on Gideon_AI either doesn't exist (if build-kit teardown removed it) or operates with zero allowlist (every command prompts in person).

```json
{
  "_comment": "Build-phase only. Delete at end of build per claude-code-permissions-playbook.md §11.",
  "allowedTools": [
    "Bash(docker compose -f /opt/stacks/*/docker-compose.yml ps*)",
    "Bash(docker compose -f /opt/stacks/*/docker-compose.yml logs*)",
    "Bash(docker compose -f /opt/stacks/*/docker-compose.yml config*)",
    "Bash(docker exec * sh -c*)",
    "Bash(docker exec * bash -c*)",

    "Bash(claude-sudo*)",

    "Bash(curl -s http://127.0.0.1:*)",
    "Bash(curl -s http://localhost:*)",
    "Bash(curl -s https://*.thecol.in*)",
    "Bash(curl --head https://*)",

    "Bash(ntfy publish*)",

    "Bash(jq -r * /opt/stacks/*/.env)",
    "Bash(envsubst < /opt/stacks/*)",

    "Bash(systemctl --user list-units*)",
    "Bash(systemctl --user status*)",
    "Bash(systemctl --user is-active*)",

    "Bash(restic -r /mnt/restic/* snapshots*)",
    "Bash(restic -r /mnt/restic/* stats*)",

    "Bash(beszel-agent status*)",
    "Bash(beszel-agent version*)"
  ]
}
```

The critical addition: **`Bash(claude-sudo*)`** is allowlisted. Lets Claude Code invoke the `claude-sudo` wrapper without prompting — but `claude-sudo` itself is the entrypoint to `claude-build-reviewer`, which runs the Tier A/B/C logic per build-kit-playbook.md §6. **Gate 1 passes the command to Gate 2; Gate 2 does the actual review.** Two-layer defense preserved.

-----

## 5. Auto mode as a complementary layer (build-time)

Anthropic shipped Auto mode in March 2026 as a classifier-based middle ground between strict permission prompts and `--dangerously-skip-permissions`. The classifier inspects each proposed action and recovers from blocks rather than halting.

**During build:**

- **Work laptop**: enable Auto mode as a second layer underneath `.claude/settings.json`. Allowlist catches the 80% common case silently; Auto mode handles long-tail one-offs that wouldn't be in any reasonable allowlist but are obviously safe.
- **Gideon_AI (claude user)**: Auto mode adds redundant complexity given Gate 2 already exists. Use the static `settings.json` allowedTools list only; let `claude-build-reviewer` be the discretionary layer.

**Post-build:** disable Auto mode globally. With low-volume manual usage, every prompt is signal. Auto mode's value drops to near zero post-build while its drift risk persists.

-----

## 6. The deny-list — patterns that stay prompted forever

Applies in **both build-time and post-build**. These patterns must **never** be added to `allowedTools` regardless of pressure to reduce friction:

- `Bash(rm*)` — even with arguments. One typo kills data.
- `Bash(sudo *)` on the laptop side — laptop has no business running sudo automatically; on Gideon_AI it routes through `claude-sudo` (build-time) or prompts each time (post-build).
- `Bash(curl * | sh)`, `Bash(wget * | sh)`, `Bash(* | bash)`, `Bash(* | sh)` — piped exec is the standard prompt-injection vector for supply-chain attacks.
- `Bash(chmod*)`, `Bash(chown*)` — privilege/ownership changes need explicit approval each time.
- `Bash(dd*)`, `Bash(mkfs*)`, `Bash(parted*)`, `Bash(fdisk*)` — block-device ops; one wrong target destroys a drive.
- `Bash(iptables*)`, `Bash(nft*)`, `Bash(ufw*)` — firewall changes can lock you out.
- `Bash(systemctl start*)`, `Bash(systemctl stop*)`, `Bash(systemctl restart*)`, `Bash(systemctl reload*)`, `Bash(systemctl enable*)`, `Bash(systemctl disable*)` — service-state changes. Status reads (§3) are fine; state changes need approval.
- `Bash(docker rm*)`, `Bash(docker volume rm*)`, `Bash(docker system prune*)` — destructive container ops.
- `Bash(docker run*)` with no further qualifier — running arbitrary containers is the privileged-container attack vector.
- `Bash(npm install <pkgname>*)`, `Bash(pip install <pkgname>*)`, `Bash(cargo install*)`, `Bash(brew install*)` — supply-chain risk. Single-package installs need approval each time.
- `Bash(rsync *)` without `--dry-run` / `-n` — destructive sync.
- Any wildcard catch-all (`Bash(*)`, `Bash(* *)`, etc.) — defeats the purpose entirely.

If you ever feel the urge to allowlist a deny-list pattern "just this once," that's the signal to use a one-time approval prompt instead.

-----

## 7. Per-phase friction expectations (build-time)

|Phase                   |Claude Code activity                       |Gate 1 friction                                |Gate 2 friction                                                                        |Combined Colin-interrupts                               |
|------------------------|-------------------------------------------|-----------------------------------------------|---------------------------------------------------------------------------------------|--------------------------------------------------------|
|1 — Privacy/Security    |Low (mostly hand setup)                    |Low with config                                |**Higher** — LiteLLM not yet up, Tier B falls back to terminal prompts per build-kit §2|~5-10 min per work-unit batch                           |
|2 — AI brain + Plex/*arr|**High** (MCP wrappers, *arr stack fan out)|Low with config                                |Low — LiteLLM live, reviewer runs full Tier A/B/C                                      |~5% of commands                                         |
|3 — Sensitive-data infra|Medium                                     |Low with config                                |Low                                                                                    |~5%                                                     |
|4 — Personal finance    |Medium-high                                |Low with config                                |Low                                                                                    |~5%                                                     |
|5 — Health & wellness   |Medium                                     |Low with config                                |Low + per-call S3 grants per §7.10 for medical reads                                   |~5% + medical-grant taps                                |
|6 — Messaging & contacts|Medium                                     |Low with config                                |Low                                                                                    |~5%                                                     |
|7 — Smart home          |Medium                                     |Low with config                                |Low                                                                                    |~5%                                                     |
|**Post-build**          |**Low (manual maintenance only)**          |**Higher by design** — narrow allowlist per §10|**None — build-kit revoked**                                                           |**~30-50% of commands prompt; acceptable at low volume**|

**Phase 1 caveat.** Per `build-kit-playbook.md` §2, Phase 1 is the only build-time phase where Gate 2 friction is elevated (LiteLLM is the Tier B reviewer's brain and it doesn't deploy until Phase 2). Gate 1 friction in Phase 1 is bounded by this playbook — but the Phase 1 Gate 2 residual friction is unavoidable without compromising security during the foundation phase.

**Post-build philosophy.** The ~30-50% post-build interrupt rate is a deliberate design choice, not a misconfiguration. With Claude Code used only for occasional maintenance, every prompt is high-signal and worth seeing. Cratering it would re-introduce the build-time risk surface for no operational benefit.

-----

## 8. Maintenance and growth rules during build

**Add a pattern when:**

- The same command has been approved manually >5 times in a single session
- The command pattern is clearly read-only or operationally idempotent
- The pattern can be expressed narrowly (e.g. `Bash(borg list /mnt/borg/*)`, not `Bash(borg *)`)
- Adding it doesn't widen the deny-list scope

**Remove a pattern when:**

- It hasn't been used in 2+ phases — narrow scope reduces compromise surface
- A new tool has subsumed it (e.g. when ripgrep replaces grep)
- A near-miss showed the pattern was too broad

**Phase-boundary review.** At each phase boundary, do a 5-minute audit:

```bash
# Show actually-used patterns from logs
jq -r '.tool_calls[] | select(.tool == "Bash") | .input.command' \
    ~/.claude/projects/gideon/sessions/*.jsonl \
    | sort -u | head -50
```

Add the surprises that aren't yet in the allowlist; remove dead entries.

**Never adopt `Bash(*)` or `--dangerously-skip-permissions`.** These nullify both gates. If you're routinely frustrated enough to want one of them, the right fix is a narrower allowlist pattern, not the nuclear option. The 5% remaining interrupt rate during build is the load-bearing safety floor; cratering it ends the security model.

-----

## 9. Failure modes

|Failure                                             |Symptom                                                                 |Fix                                                                                                                                                        |
|----------------------------------------------------|------------------------------------------------------------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------|
|`.claude/settings.json` not found by Claude Code    |All commands prompt as if no config exists                              |Verify file at correct path (project root for project config, `~/.claude/` for user config); check JSON syntax via `jq . .claude/settings.json`            |
|Pattern doesn't match the actual command            |Specific command keeps prompting                                        |Patterns are glob-style; `Bash(git status)` matches `git status` but not `git status -s`. Use `Bash(git status*)` to cover variants.                       |
|Config seems to work then suddenly doesn't          |Claude Code session was started before the config existed               |Restart Claude Code session; config is loaded at startup                                                                                                   |
|Allowlist conflicts with hooks                      |Allowlisted command still blocked                                       |Hooks still fire even in bypass mode. A PreToolUse hook can block a tool call regardless of the permission mode. Check `.claude/hooks/` for blocking hooks.|
|Gate 1 passes, Gate 2 blocks                        |Command goes through Claude Code prompt-free, then `claude-sudo` rejects|Working as designed — Gate 2 is the host-level gate. Adjust your approach or escalate via the reviewer's Tier C path.                                      |
|Build-time config still active 30 days after Phase 8|Stale operational allowlist on live host                                |Run §11 teardown immediately. Audit: when did the build actually end?                                                                                      |

-----

## 10. Post-build maintenance config (the replacement)

**Replaces** the §3 build-time config in `.claude/settings.json` (project root) at end of build. **Deletes** the §4 per-host extension on Gideon_AI.

This config supports occasional manual maintenance: editing a doc, tweaking a compose file, debugging a service, writing a new n8n workflow. It is **not** a substitute for the build-time config; trying to do build work under it will be miserable. If a real rebuild or major upgrade is needed, re-grant the build-time config for the duration, then tear back down per §11.

Replacement `.claude/settings.json` at project root:

```json
{
  "_comment": "Post-build maintenance config per claude-code-permissions-playbook.md §10. Replace with §3 build-time config only during an explicit re-grant for upgrade work.",
  "allowedTools": [
    "Read",
    "Glob",
    "Grep",
    "NotebookEdit",
    "WebFetch",
    "WebSearch",

    "Bash(git status*)",
    "Bash(git diff*)",
    "Bash(git log*)",
    "Bash(git show*)",
    "Bash(git branch*)",
    "Bash(git remote -v)",
    "Bash(gh issue list*)",
    "Bash(gh pr list*)",

    "Bash(ls*)",
    "Bash(cat*)",
    "Bash(head*)",
    "Bash(tail*)",
    "Bash(find*)",
    "Bash(grep*)",
    "Bash(rg*)",
    "Bash(wc*)",
    "Bash(jq*)",
    "Bash(yq*)",
    "Bash(diff*)",
    "Bash(tree*)",
    "Bash(stat*)",
    "Bash(realpath*)",

    "Bash(docker ps*)",
    "Bash(docker logs --tail*)",
    "Bash(docker inspect*)",

    "Bash(systemctl status*)",
    "Bash(systemctl is-active*)",
    "Bash(journalctl --no-pager --since*)",

    "Bash(curl --head*)",
    "Bash(dig*)",
    "Bash(host*)",
    "Bash(nslookup*)",
    "Bash(ping -c*)",

    "Bash(uptime*)",
    "Bash(whoami)",
    "Bash(hostname*)",
    "Bash(date*)",
    "Bash(df*)",
    "Bash(du -sh*)",
    "Bash(free*)",
    "Bash(ps*)"
  ]
}
```

### What's gone vs build-time

- **Write/Edit** removed — file modification prompts each time. Most maintenance is read-and-decide; an editing session is short and the prompts are tolerable.
- **All `Bash(git add/commit/push)`** removed — git writes need approval.
- **All `Bash(ssh *)`** removed — SSH to homelab hosts requires deliberate approval; you're not in a build cadence anymore.
- **`Bash(docker compose *)`, all package installs, all rsync** — removed.
- **`scp`, `mkdir`, `cp`, `mv`, `touch`, `tee`** — removed.
- **No per-host extension on Gideon_AI** — `claude-sudo` doesn't exist anymore (build-kit revoked), so the `Bash(claude-sudo*)` entry is moot. Any sudo on the host requires Colin's password live.

### What this means in practice

Day-to-day, Claude Code is genuinely a read/diagnose/recommend tool. When Colin decides to act on a recommendation, the action itself prompts. That's the right shape post-build: the AI proposes, the human commits.

-----

## 11. Teardown procedure at end of build

Run this **at the end of the last phase you actually build** (typically Phase 7, possibly Phase 8 if you build the optional polish). Mirrors the per-phase build-kit revoke procedure in `build-kit-playbook.md` §9, but for Gate 1.

### Step 1 — Replace the project config

```bash
cd /path/to/gideon-project-repo
# Back up the build-time config for reference
cp .claude/settings.json .claude/settings.build.json.bak
# Replace with the §10 post-build config
# (paste the §10 JSON into .claude/settings.json)
git add .claude/settings.json .claude/settings.build.json.bak
git commit -m "claude code: tear down build-time allowlist, install post-build maintenance config per claude-code-permissions-playbook.md §10-11"
git push
```

### Step 2 — Remove the per-host extension on Gideon_AI

```bash
ssh claude@gideon-ai 'rm -f ~/.claude/settings.json'
```

If the `claude` user is being removed entirely as part of the build-kit final revoke, this happens automatically; verify either way.

### Step 3 — Disable Auto mode on the work laptop

If you enabled Auto mode globally during the build (§5), turn it off:

```bash
# In Claude Code on the work laptop
/permissions
# Confirm Auto mode is off; standard permission prompts re-enabled
```

### Step 4 — Restart any open Claude Code sessions

```bash
# Quit and reopen Claude Code on the work laptop
# Verify: try an Edit operation; should now prompt
```

### Step 5 — Update RESUME doc

Record the build-end date in `RESUME-{date}.md` so the next person (you, in 18 months) knows the lifecycle state.

### What's been undone vs what stays

- **Undone**: build-time `allowedTools` (replaced with narrow), per-host extension on Gideon_AI (deleted), Auto mode (disabled), build-kit Gate 2 (removed by build-kit teardown).
- **Stays**: project `.claude/settings.json` exists with the narrow §10 config. The deny-list (§6) is still operative — it always was.

### Re-granting later for an upgrade

If you need to do significant new build work later (e.g. a Phase 8 polish push, a major n8n rewrite, adding a Phase 9 service):

1. Revert `.claude/settings.json` to the §3 build-time config for the duration
1. Re-install build-kit per `build-kit-playbook.md` for the affected phase
1. Do the work
1. Tear back down per §11 when done

Don't leave the build-time config live "just in case" — that defeats the lifecycle.

-----

## 12. Apply procedure (build-time)

### On the work laptop

```bash
cd /path/to/gideon-project-repo
mkdir -p .claude
# Paste the §3 config block into .claude/settings.json
git add .claude/settings.json
git commit -m "claude code: install build-time allowedTools config per claude-code-permissions-playbook.md §3"
```

Restart any open Claude Code sessions in the project.

### On Gideon_AI (during/after build-kit install per Phase 1)

```bash
# As the claude user
ssh claude@gideon-ai
mkdir -p ~/.claude
# Paste the §4 config block into ~/.claude/settings.json
chmod 600 ~/.claude/settings.json
```

Restart any active builder agents (they pick up the config on next session start).

### Verification

```bash
# In a Claude Code session, run an allowlisted command and confirm no prompt:
git status
docker ps
# Then a non-allowlisted command and confirm prompt does appear:
sudo systemctl restart docker
```

If the allowlisted command prompts: check JSON syntax and file path. If the non-allowlisted command does NOT prompt: the file is wrong or you've accidentally added a wildcard. Audit immediately.

-----

## Cross-references

- `build-kit-playbook.md` — Gate 2 (sudo allowlist + Tier A/B/C reviewer on Gideon_AI), per-phase lifecycle
- `orchestration-playbook.md` — multi-agent build model that depends on low Gate 1 friction
- `thecolinsourceoftruth.md` §7.6 — privileged-command review philosophy
- `thecolinsourceoftruth.md` §12 — execution model and effort accounting
- `thecolinsourceoftruth.md` §14 — DON'T list including stale-allowlist risk

External:

- Claude Code permissions docs: https://docs.claude.com/en/docs/claude-code/overview
- Auto mode announcement (March 2026): https://www.anthropic.com/engineering/claude-code-auto-mode

-----

*Last built: 2026-05-21. New playbook. Build-phase scope explicitly bounded; §10-11 specify the post-build narrow replacement and teardown. Goes into project doc bank alongside `build-kit-playbook.md` and `orchestration-playbook.md`. Not patched into source-of-truth; this is a Claude Code operational doc, not a Gideon design decision.*
