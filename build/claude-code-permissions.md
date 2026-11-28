# Claude Code Permissions Playbook (BUILD-PHASE ONLY)

Gate 1 (Claude Code tool permissions) build config; tears down to narrow config. Companion to `build/build-kit.md`, `build/orchestration.md`, `architecture/07-data-governance-privacy.md` §7.6, `architecture/12-build-execution.md` §12.

**Status:** Spec ready 2026-05-21. Phase 1 in progress as of 2026-11-28; build kit already installed on colinade, so apply §4 there now. Apply in Phase 1 with the build kit (§12), before any Phase 2 work; tear down per §11 at the end of the last phase built (typically 7; Phase 8 is optional).

**Scope.** BUILD-TIME only (granted at start, revoked at end, like `build/build-kit.md`); post-build uses §10. Leaving it = audit-surface risk (`architecture/07-data-governance-privacy.md` §7.6, `architecture/14-dont-list.md` §14).

**Naming.** Distinct from the colinade sudo allowlist layer (`build/build-kit.md`). **Both needed during build**; confusing them is the top mistake.

## Table of contents

1 Two gates · 2 Can/can't · 3 Build config · 4 Per-host · 5 Auto mode · 6 Deny-list · 7 Friction · 8 Growth rules · 9 Failures · 10 Post-build · 11 Teardown · 12 Apply

## 1. Problem statement and the two-gate model

- **Problem:** users approve ~93% of prompts (Anthropic): fatigue, no safety. Phase 2 alone ~20-28 h agent time (`architecture/12-build-execution.md` §12.3) = hundreds of taps, tripling build time.
- Post-build mostly vanishes (self-healing n8n on colinade + Qwen 3.8 Flash on Gideon_AI + runbooks, `architecture/06-cross-machine-systems.md` §6.5): broad during build, narrow after.
- Does NOT solve it: `CLAUDE.md`/system-prompt instructions to skip checks (runtime enforces); Claude learning tolerance.
- Solves it: `allowedTools` in `.claude/settings.json`; optional Auto mode (§5); `--dangerously-skip-permissions` only in sandboxed envs (never colinade, Gideon_AI or work laptop).

**Two gates during build:**

- **Gate 1 = `allowedTools`**: work laptop `.claude/settings.json`; colinade `~/.claude/settings.json` (`claude` user, uid 1001).
- **Gate 2 = sudo allowlist + Tier A/B/C reviewer** (`claude-sudo` -> `claude-build-reviewer`), colinade, build phases only; `build/build-kit.md`.
- Gate 2 is revoked at the end of EVERY phase (`build/build-kit.md` §13); at end of build Gate 1 is narrowed, not removed (§10-11).

## 2. What an `allowedTools` config can and can't do

### Can

- Pre-approve tools (`Read`, `Write`, `Edit`, `Glob`, `Grep`) and Bash patterns (`Bash(git *)`, `Bash(docker ps)`)
- Persist across sessions (file-based); scope per-project (`.claude/settings.json`) or per-user (`~/.claude/settings.json`)

### Cannot

- Override hard-coded dangerous-pattern blocks
- Bypass Gate 2 (separate kernel-enforced gate)
- Stop hooks (PreToolUse hooks still fire, can block)
- Be changed mid-session by Claude

### Important quirk

`--allowedTools` CLI flag is ignored with `--dangerously-skip-permissions`; `settings.json` is not. **Always prefer the file.** Use `--disallowedTools` for bypass mode in sandboxed CI.

## 3. The Gideon build-time project config — `.claude/settings.json`

At the **project repo root** (with `architecture/`). Version-controlled; replaced by §10 version at build end, not deleted.

```json
{
  "_comment": "Build-phase allowedTools per build/claude-code-permissions.md §3. Replace with §10 post-build config when build completes.",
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

    "Bash(ssh colinade*)",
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

- File ops unrestricted (project tree); WebFetch/WebSearch on (refusing invites invented APIs).
- Read-only `Bash` unrestricted; git broad (recoverable).
- `docker` read-only yes, state-changing NOT; `systemctl status*` yes, `start/stop/restart/reload/enable/disable` NOT.
- `ssh` to homelab hosts yes (privileged work via Gate 2); `rsync --dry-run` yes, full rsync NOT.
- `curl --head` / `curl -s -o /dev/null`: reachability only.
- Installs: lockfile-based or `--user` only; targeted installs need approval.

## 4. Per-host extensions (build-time on colinade)

The `claude` user (uid 1001, `build/build-kit.md` §10) needs **additional** patterns at `/home/claude/.claude/settings.json`. **Not in project repo** (host-specific); keep in host config backup. **Deleted at end of build per §11, not replaced** (the `claude` user persists with zero sudo; only this settings file is removed).

```json
{
  "_comment": "Build-phase only. Delete at end of build per build/claude-code-permissions.md §11.",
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

Critical: **`Bash(claude-sudo*)`** runs `claude-sudo` unprompted, entering `claude-build-reviewer` (Tier A/B/C, `build/build-kit.md` §6). **Gate 1 passes to Gate 2; Gate 2 reviews.**

## 5. Auto mode as a complementary layer (build-time)

- Auto mode (March 2026): classifier middle ground between strict prompts and `--dangerously-skip-permissions`; recovers from blocks. Complements, not replaces, the allowlist.
- **Work laptop (build):** enable via `/permissions`; allowlist ~80%, Auto mode safe long-tail.
- **colinade (claude user):** not recommended (redundant given Gate 2); static `allowedTools` only.
- **Post-build:** disable globally.

## 6. The deny-list — patterns that stay prompted forever

Build-time and post-build. **Never** add to `allowedTools` regardless of friction:

- `Bash(rm*)`.
- `Bash(sudo *)` on laptop; colinade uses `claude-sudo` (build) or prompts (post-build).
- `Bash(curl * | sh)`, `Bash(wget * | sh)`, `Bash(* | bash)`, `Bash(* | sh)`: piped exec = prompt-injection vector.
- `Bash(chmod*)`, `Bash(chown*)`
- `Bash(dd*)`, `Bash(mkfs*)`, `Bash(parted*)`, `Bash(fdisk*)`: block-device ops.
- `Bash(iptables*)`, `Bash(nft*)`, `Bash(ufw*)`: can lock you out.
- `Bash(systemctl start*)`, `Bash(systemctl stop*)`, `Bash(systemctl restart*)`, `Bash(systemctl reload*)`, `Bash(systemctl enable*)`, `Bash(systemctl disable*)`: service-state changes.
- `Bash(docker rm*)`, `Bash(docker volume rm*)`, `Bash(docker system prune*)`.
- `Bash(docker run*)` unqualified: privileged-container attack vector.
- `Bash(npm install <pkgname>*)`, `Bash(pip install <pkgname>*)`, `Bash(cargo install*)`, `Bash(brew install*)`: supply-chain risk.
- `Bash(rsync *)` without `--dry-run` / `-n`: destructive.
- Any wildcard catch-all (`Bash(*)`, `Bash(* *)`).

"Just this once" = one-time approval instead.

## 7. Per-phase friction expectations (build-time)

|Phase|CC activity|Gate 1|Gate 2|Colin-interrupts|
|---|---|---|---|---|
|1 — Privacy/Security|Low|Low|**Higher** — no LiteLLM yet, Tier B falls back to terminal prompts (build-kit §2)|~5-10 min per work-unit batch|
|2 — AI brain (inference on Gideon_AI; LiteLLM/Open WebUI/MCPs on colinade) + Plex/*arr|**High** (MCP wrappers, *arr)|Low|Low — LiteLLM live, full Tier A/B/C|~5% of commands|
|3 Sensitive-data, 6 Messaging, 7 Smart home|Medium|Low|Low|~5%|
|4 Personal finance|Medium-high|Low|Low|~5%|
|5 Health|Medium|Low|Low + per-call S3 grants (§7.10) for medical reads|~5% + medical-grant taps|
|**Post-build**|**Low (manual only)**|**Higher by design** (§10)|**None** (build-kit revoked)|**~30-50% prompt; acceptable at low volume**|

- Phase 1: LiteLLM (Tier B reviewer's brain) deploys in Phase 2; Phase 1 Gate 2 friction is elevated and unavoidable without compromising security during the foundation phase.
- Post-build ~30-50% prompt rate is deliberate, not a misconfiguration; cratering it re-introduces build-time risk surface for no operational benefit (do not loosen the post-build allowlist).

## 8. Maintenance and growth rules during build

**Add a pattern when:**

- Same command approved manually >5 times in a session
- Read-only or idempotent; expressible narrowly (e.g. `Bash(restic -r /mnt/restic/* snapshots*)`, not `Bash(restic *)`); doesn't widen deny-list scope

**Remove a pattern when:**

- Unused in 2+ phases; subsumed by new tool (ripgrep for grep); near-miss showed too broad

**Phase-boundary review** (5-min audit):

```bash
jq -r '.tool_calls[] | select(.tool == "Bash") | .input.command' \
    ~/.claude/projects/gideon/sessions/*.jsonl \
    | sort -u | head -50
```

Add surprises; remove dead entries.

**Never adopt `Bash(*)` or `--dangerously-skip-permissions`**: both nullify both gates; narrow the pattern instead. The ~5% build-time interrupt rate is the safety floor.

## 9. Failure modes

|Failure|Symptom|Fix|
|---|---|---|
|settings.json not found|All prompt|Verify path (project root / `~/.claude/`); `jq . .claude/settings.json`|
|Pattern mismatch|One command prompts|Glob-style: `Bash(git status)` misses `git status -s`; use `Bash(git status*)`|
|Config works then stops|Session predates config|Restart|
|Hook conflict|Allowlisted command blocked|PreToolUse hooks fire even in bypass mode; check `.claude/hooks/`|
|Gate 1 passes, Gate 2 blocks|`claude-sudo` rejects|As designed; adjust/escalate via Tier C|
|Build config live 30 days after Phase 8|Stale allowlist|Run §11 now; audit when build ended|

## 10. Post-build maintenance config (the replacement)

**Replaces** §3 in project-root `.claude/settings.json` at end of build; **deletes** §4 extension. For occasional maintenance (edit doc, tweak compose file, debug service, write n8n workflow). **Not** a substitute for the build-time config; build work under it will be miserable. Major upgrade = re-grant build config, then §11.

```json
{
  "_comment": "Post-build maintenance config per build/claude-code-permissions.md §10. Replace with §3 build-time config only during an explicit re-grant for upgrade work.",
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

- Write/Edit; `Bash(git add/commit/push)`; `Bash(ssh *)`; `Bash(docker compose *)`; all package installs; all rsync; `scp`, `mkdir`, `cp`, `mv`, `touch`, `tee`: all prompt.
- No per-host extension on colinade: `claude-sudo` remains installed but the sudoers allowlist is revoked, so it grants nothing; host sudo needs Colin's password live.

### What this means in practice

Read/diagnose/recommend only. When Colin acts on a recommendation, the action itself prompts: AI proposes, human commits.

## 11. Teardown procedure at end of build

Run **at end of last phase built** (typically 7, possibly 8); Gate 1 counterpart of `build/build-kit.md` §9 (per-phase revoke) and `build/build-kit.md` §13.

### Step 1 — Replace the project config

```bash
cd /path/to/gideon-project-repo
cp .claude/settings.json .claude/settings.build.json.bak
# paste §10 JSON into .claude/settings.json
git add .claude/settings.json .claude/settings.build.json.bak
git commit -m "claude code: tear down build-time allowlist, install post-build maintenance config per build/claude-code-permissions.md §10-11"
git push
```

### Step 2 — Remove the per-host extension on colinade

```bash
ssh claude@colinade 'rm -f ~/.claude/settings.json'
```

NOT automatic: revoke-claude-sudo never removes the `claude` user, so run the rm command above.

### Step 3 — Disable Auto mode on the work laptop

If enabled (§5):

```bash
# In Claude Code on the work laptop
/permissions
# Confirm Auto mode off
```

### Step 4 — Restart any open Claude Code sessions

```bash
# Quit and reopen Claude Code
# Verify: try an Edit operation; should now prompt
```

### Step 5 — Update build status

Record the build-end date and teardown in the `architecture/` header **Status:** line so the next person knows the lifecycle state.

### What's been undone vs what stays

- **Undone:** build-time `allowedTools` (narrowed), per-host extension, Auto mode, Gate 2 (build-kit teardown).
- **Stays:** project `.claude/settings.json` with narrow §10 config; deny-list (§6).

### Re-granting later for an upgrade

New build work (e.g. Phase 8 polish, major n8n rewrite, a new service outside the 8-phase model):

1. Revert `.claude/settings.json` to the §3 config for the duration
1. Re-install build-kit per `build/build-kit.md` for the affected phase
1. Do the work
1. Tear back down per §11

Never leave build-time config live "just in case".

## 12. Apply procedure (build-time)

### On the work laptop

```bash
cd /path/to/gideon-project-repo
mkdir -p .claude
# Paste §3 block into .claude/settings.json
git add .claude/settings.json
git commit -m "claude code: install build-time allowedTools config per build/claude-code-permissions.md §3"
```

Restart sessions.

### On colinade (during/after build-kit install per Phase 1)

```bash
# As the claude user
ssh claude@colinade
mkdir -p ~/.claude
# Paste §4 block into ~/.claude/settings.json
chmod 600 ~/.claude/settings.json
```

Restart builder agents.

### Verification

```bash
# allowlisted: no prompt expected
git status
docker ps
# non-allowlisted: prompt expected
sudo systemctl restart docker
```

Allowlisted prompts: check JSON/path. Non-allowlisted does NOT prompt: wrong file or stray wildcard; audit immediately.

## Cross-references

- `build/build-kit.md`: Gate 2, per-phase lifecycle
- `build/orchestration.md`: multi-agent model
- `architecture/03b-gideon-ai-stack.md` §3b (Gideon_AI, M5 Max AI brain: not covered by the `claude` user/Gate 2 build kit, which live on colinade)
- `architecture/07-data-governance-privacy.md` §7.6 (privileged-command review), `architecture/12-build-execution.md` §12 (execution model), `architecture/14-dont-list.md` §14 (DON'T list, stale-allowlist risk)
- Permissions docs: https://docs.claude.com/en/docs/claude-code/overview
- Auto mode (March 2026): https://www.anthropic.com/engineering/claude-code-auto-mode

*Last built: 2026-05-21; listed in the `architecture/` doc set.*
