# Orchestration Playbook — Cowork as orchestrator, minimum keyboard time

Build-execution model minimizing Colin's keyboard time, preserving §7.6 trust + review. Companion to `architecture/` and other playbooks.

**Build status (2026-11-28):** Phase 1 in progress on colinade (Debian 13 + LUKS, phase-0 script run, Tailscale + key-only SSH, build kit installed). Phase-1 vendor signups and identity ceremony UNVERIFIED; audit and confirm before Phase 1 closes. Host rename `gideon-ai` -> `colinade` precedes the M5 Max joining as `gideon-ai`.

**Locked design constraints (May 2026):**
- Async approval ~30 s via push-notification tap.
- Cowork computer-use trust scope Tier 2: vendor signups + first-runs YES, payments + 2FA NO.
- Total Colin taps ~55-80. You-time: `architecture/12-build-execution.md` §12.3.
- Cowork orchestrates, parallel Claude Code builders execute, paired checkers verify, reviewers gate, Colin approves via push. Locked pattern; do not relitigate. One dispatch per work unit (not per phase), max 3-4 concurrent builder+checker pairs (`architecture/12-build-execution.md` §12.1; per-phase build-kit window §12.2).

## Table of contents

1 Design principle and the cast · 2 Routes to Colin vs delegated · 3 Dispatch protocol · 4 Code -> Cowork reverse direction · 5 Push-notification lanes · 6 Per-phase patterns · 7 Async approval mechanism · 8 Decision queue UI · 9 Cowork's bounded action scope · 10 Failure modes · 11 Tradeoffs · 12 Open questions

## 1. Design principle and the cast

Every human step closes in <=30 s phone tap; Cowork pings only for genuine decisions, status goes to a passive dashboard.

Cast: see `architecture/12-build-execution.md` §12.1. Talks to Colin:
- **Cowork:** only on `gideon-approvals`.
- **Builders (Claude Code, N parallel, default cap 3-4):** never; escalate via Cowork. Deploy on colinade (services backbone, all non-inference services), Gideon_AI (BOSGAME M5 MAX, AI brain: inference endpoints only) and Gideon_Beast (Tdarr node only) under sudoers allowlist (§7.6); never self-certify.
- **Checkers (paired 1:1):** never. Verify artifact matches spec, Uptime Kuma probe green, no `architecture/07-data-governance-privacy.md` §7 / `architecture/14-dont-list.md` §14 DON'T violation, no plaintext secrets; REJECT bounces to builder.
- **Gates (reviewer agents, §7.6 Tier A/B/C, plan reviewer):** only Tier C, plan-review ESCALATE, reviewer disagreement.
- **Colin:** tap-yes on push, ~30 s SLA.

Handoff one-way: Cowork -> Code programmatic via Dispatch (Anthropic-supported), several in flight. Code -> Cowork unsupported (open claude-code issue #25791, Feb 2026). Code -> Colin never directly; Cowork is message bus. Code needing Cowork mid-deploy (e.g. UI step) surfaces it in output; Cowork dispatches UI work, then re-dispatches Code.

## 2. What routes to Colin vs. what gets delegated

### Routes to Colin (locked — these never get delegated)

| Category | Detail | Est. taps across full build |
|---|---|---|
| **Payments** | | ~7 (Newshosting, NZBgeek, Notifiarr, B2, Hetzner, CF Workers Paid, Anthropic API top-up) |
| **2FA enrollment** | Authy QR scan, Vaultwarden master ceremony, biometric unlock for Tailscale, FIDO2-style passkey enrollment | ~10 across all services |
| **Physical layer** | Drive insertion, USB-UPS cable, MoCA filter, Bambu LAN-mode button, Pixel watch pairing | One-shot per device |
| **LUKS / boot / firewall base** | Denied to Claude per §7.6 sudoers; cannot delegate to Cowork either | ~3 ceremonies |
| **Tier C escalations** | | ~5-10 |
| **Tier B reviewer disagreements** | Local Fixer vs cloud Reviewer on sudo command | ~5-10 |
| **Plan reviewer escalations at phase boundaries** | | ~3-5 |
| **Identity perimeter ceremonies** | Vaultwarden master, Authy backup password, Shamir-split paper handling, Tailnet Lock signing | ~5 ceremonies |
| **Recovery code printing + safe deposit box trip** | | One-shot |

**Total target: ~55-80 taps (per-phase table + build-kit ceremony).** Hours: `architecture/12-build-execution.md` §12.3.

### Delegated to Cowork (computer-use, no Colin tap unless escalation)

- Vendor account creation up to payment (account name, email, address); Notifiarr Patron upgrade up to payment
- Plex first-run wizard (claim server, libraries with Colin-approved defaults); Jellyfin first-run; Home Assistant onboarding (account name, location, units); Wizarr admin link distribution
- *arr initial config (root folders, quality profiles from TRaSH defaults)
- Discord webhook URL retrieval for ntfy three-tier integration
- Cloudflare Workers initial setup (Workers Paid by Colin)
- DAVx5 setup on Pixel for Radicale CalDAV/CardDAV sync
- Karakeep and Mealie account creation
- Forgejo first-user (admin), then Claude Code repo migration
- Element first-run for Synapse (messaging playbook)
- Adobe Document Cloud bulk export click-through (receipt playbook Phase A)
- Uber/Venmo privacy data request submission (forms only; Colin handles 2FA)
- Gmail bank alert email rule setup (receipt playbook G.1)
- Health Connect permission grants on Pixel (via ADB if available; else Colin)

### Delegated to Claude Code (under sudoers allowlist + reviewer)

- All Compose deployments, systemd unit installs/reloads, config writes (Caddy, Falco, AdGuard, snapraid), apt-get installs, Postgres schema + RLS
- All MCP wrapper deployments to Cloudflare Workers (wrangler, Colin's CF API token in env); n8n workflow imports; backup setup (Restic + Kopia)
- Post-deploy verification scripts; Uptime Kuma health check registrations

## 3. The dispatch protocol (Cowork -> Claude Code)

### Each work unit gets a `dispatch:` block

Cowork parses it to spin up builder + paired checker. Per-phase dependency DAG: independent units concurrent (cap 3-4 pairs), serialize only on real dependencies; phase boundaries are hard sync points (`architecture/12-build-execution.md` §12.1).

```yaml
dispatch:
  phase: "2"
  work_unit: "arr-media-mcps"
  name: "Arr & media MCP wrappers"
  precondition:
    - "AI brain work units complete: colinade services (LiteLLM, Open WebUI, MCPs) and Gideon_AI inference endpoints (see `architecture/03b-gideon-ai-stack.md` §3b), and the mcp_audit table shows successful deployments"
    - "no active lockdown flag"
  cowork_pre_steps:
    - action: "verify Cloudflare Workers API token is present in /opt/homelab/.env.sops"
    - action: "ping LiteLLM /health to confirm reviewer is reachable"
  code_dispatch:
    prompt: |
      Deploy Tier 2 MCP wrappers for: Overseerr, Bazarr, qBittorrent, SABnzbd
      (Phase 2 set per architecture/ Phase 2; personal-data wrappers wait for Phase 3 check-in plumbing; Spoolman is Phase 7; Immich deferred). Use the wrapper template from
      /opt/homelab/mcp-templates/. Each wrapper:
        - Cloudflare Worker, deployed via wrangler
        - Cloudflare Access policy = base scope only (no sensitive tag)
        - Pre-pull Cosign-verify any Docker images
        - Add Uptime Kuma probe for each new endpoint
        - Update Homepage YAML with new tile
      Run claude-plan-review --phase 2 first.
    files_in_context:
      - /home/claude/homelab/architecture/
      - /home/claude/homelab/build/build-kit.md
      - /opt/homelab/mcp-templates/*.ts
    expected_completion_signal: "WORK UNIT arr-media-mcps COMPLETE"
    timeout: "4h"
  cowork_post_steps:
    - action: "click through Overseerr first-run wizard (admin account: colin@thecol.in)"
    - action: "verify each new MCP endpoint returns 200 from work laptop test"
  colin_decisions:
    - decision: "any plan-review ESCALATE during this phase"
      surface_via: "ntfy gideon-approvals topic"
    - decision: "approve final phase completion"
      surface_via: "ntfy gideon-approvals topic with summary"
  failure_recovery:
    - condition: "Code session times out"
      action: "Cowork checks /var/log/claude-build-reviewer.log for last successful deploy, dispatches resume prompt"
    - condition: "reviewer rejects 3+ commands in a row"
      action: "Cowork pauses phase, escalates to Colin with rejection log"
```

Each builder dispatch is paired with a checker dispatch verifying output before completion. Colin's role: respond to push notifications when they arrive.

### Cowork's monitoring loop

Polls (or webhooks): `/var/log/claude-build-reviewer.log` (completions/rejections), Uptime Kuma probes, ntfy delivery confirmations, Postgres `mcp_audit` (routing decisions, anomalies). Code session silent past timeout: auto-resume once, then escalate to Colin.

### Why this isn't fragile

Declarative blocks; Code plans, runs `claude-plan-review`, executes within prompt + reviewer bounds; Cowork only sequences and routes approvals.

### AckTalk: agent-to-agent channel (owner decision 2026-11-28)

AckTalk is the owner's own project, built separately (repo `~/Github/AckTalk`; v1 hardening, v2 in design). It is the agent-to-agent channel between agent seats: Claude Code, Codex and local Qwen sessions, plus Inkling/Gemini/Copilot on the Mac mini factory (`architecture/03c-software-factory.md` §3c). It carries the dispatch protocol above; it does not change it (same `dispatch:` blocks, completion signals, checker pairing, reviewer gates, `gideon-approvals` for Colin).
- **How messages travel:** one AckTalk server (on colinade from AckTalk's step 5, `architecture/03-colinade-stack.md` §3) holding signed events; an agent node on each machine with seats (Gideon_AI, the Mac mini). A dead node is made loud, not silent.
- **Which seats get work:** only seat types with a stated AckTalk guarantee. Claude Code: hooks are the floor (waking a fully idle session is not yet proven; until it is, an urgent message waits for the session's next turn). Local Qwen on Gideon_AI: AckTalk's runner, planned in AckTalk's M5 (`architecture/03b-gideon-ai-stack.md` §3b). Codex, Inkling, Gemini, Copilot: none yet, so no work until each has an adapter and a test. Cloud-hosted sessions (claude.ai chat, cloud agents) cannot take part. Source: AckTalk's reply of 2026-11-28 in `~/Github/AckTalk/docs/gideon-integration-needs.md`.
- **Work units over AckTalk:** a work unit maps to an AckTalk Task (proposed → queued → claimed → running → finished, with an id that makes a retry safe; AckTalk M5). "WORK UNIT <id> COMPLETE" maps to Task `finished`. A `failed` end state with a reason is AckTalk's proposal, not yet in its design (`architecture/15-open-questions.md` §15).
- **Fail closed:** AckTalk has no cloud path. A program that cannot reach the next hop keeps the item in its on-disk outbox and retries.
- **Lane 2 only:** AckTalk carries subscription-seat agentic work (build tasks, long sessions). Small programmatic calls stay on LiteLLM + API keys (lane 1). See `architecture/06-cross-machine-systems.md` §6 and `architecture/12-build-execution.md` §12.
- **Data rule:** a cloud seat receives only what `architecture/07-data-governance-privacy.md` §7.2 allows cloud models (S4, plus code in the Mac mini factory). AckTalk messages or rooms addressed to cloud seats never carry S1-S3 content (dispatch prompts, `files_in_context`, builder output relayed to a cloud seat included). The orchestrator enforces this before posting; AckTalk is only a transport and does not filter content. Design the check before lane 2 carries any Gideon data (open question, `architecture/15-open-questions.md`).
- **Status:** not built for Gideon yet; until it is, the Dispatch + file-based handoff below stay the working mechanism.

## 4. Why the reverse direction (Code -> Cowork) doesn't exist yet

Code cannot trigger Cowork tasks (#25791); CLAUDE.md / source of truth is shared alignment. Locked file-based handoff:

1. Code writes "needs UI" file `/opt/homelab/needs-ui/<phase>-<step>.json`
2. Cowork's loop watches the directory, dispatches its computer-use task
3. On completion Cowork deletes the file, writes `/opt/homelab/ui-complete/<phase>-<step>.json`
4. Code's loop sees it, resumes

Don't design assuming a reverse bridge. AckTalk (§3) is expected to cover agent-to-agent messaging once built separately; until then this file handoff is the mechanism.

## 5. Push-notification design — the four lanes

Four ntfy topics per `architecture/06-cross-machine-systems.md` §6.1 (locked); the build-decision lane is `gideon-approvals`. Severity Tier 1/2/3 is defined in `architecture/03-colinade-stack.md` §3 Monitoring.

| Lane | Topic | Sound | Latency expectation | Examples |
|---|---|---|---|---|
| **Tier 1** (existing) | `gideon-alerts` | Loud | Wake-me-up | Drive failure, ransomware, security incident, identity perimeter alert |
| **Tier 2** (existing) | `gideon-alerts` | Silent | Hours | Container restart loop, cert expiring, backup failed |
| **Tier 3** (existing) | `gideon-digest` | None | Weekly digest | Routine status, retention purges, slow trends |
| **Decision/approval** | `gideon-approvals` | Soft chime | ~30 seconds | Build approvals, Tier C escalations, plan-review escalations, vendor-signup payment moments |

### Decision-lane message format

Every `gideon-approvals` notification:

```
Title: Phase 2 / work unit: deploy Overseerr MCP

Reviewer: both APPROVE
Plan: deploy Overseerr MCP wrapper at mcp-overseerr.thecol.in (name per the mcp-<name>.thecol.in convention in `architecture/07-data-governance-privacy.md` §7.3; needs Colin's confirmation, request.thecol.in is the Overseerr UI),
behind CF Access base scope, image pinned to <version>,
SOPS-encrypted secrets, Uptime Kuma probe added.
Estimated impact: +1 service, no schema changes, no MCP scope
changes. Failure mode: revert via docker compose down.

Actions:
  [ Approve ]  [ Reject ]  [ Escalate to chat ]
```

Three inline tap targets (ntfy `Actions`): one tap, no app switch.

### Implementation

- Each decision gets a one-time HMAC-signed Cloudflare Worker URL:

```
https://approve.thecol.in/<token>?action=approve
https://approve.thecol.in/<token>?action=reject
https://approve.thecol.in/<token>?action=escalate
```
- Worker validates HMAC, marks `decision_queue` row in Postgres, returns 200; Cowork polls the table. Tokens expire at the row's `expires_at` (per-category default, §7 table: 1h-24h) or on first use.
- URL is the auth: no login; tap-approve from Pixel lock screen (~3 s).
- **Non-response:** past the category expiry in §7 the phase pauses; no auto-approve ever (auto-acknowledge only for informational phase_complete).

## 6. Per-phase orchestration patterns

Each unit is one of four patterns; a phase mixes all.
### Pattern A — Pure delegation (Colin involvement: 0 taps)
- **A:** no payments, 2FA, or UI beyond Tier 2; builder deploys, checker verifies, Tier 3 digest entry; fans out widely. E.g. Phase 2 MCP wrappers and most config deploys, Phase 1 Code + secrets/observability, Phase 4 Metabase.
### Pattern B — Cowork-driven UI with payment escalation (Colin involvement: 1-3 taps)
- **B:** Cowork fills forms, Colin types card at payment, Cowork resumes. E.g. Phase 1 vendor signups, Plex first-run, HA onboarding, Wizarr.
### Pattern C — Identity ceremony (Colin involvement: full ceremony, no delegation)
- **C:** Vaultwarden master, Authy enrollment, Shamir-splitting paper, Tailnet Lock signing, passkey enrollment; per-phase build-kit grant/revoke. E.g. Phase 1 identity setup (`architecture/13-pre-deployment-tasks.md` §13).
### Pattern D — Reviewer-mediated execution (Colin involvement: only on escalation)
- **D:** default for every builder unit; command reviewer + plan-review automatic; Colin only on Tier C match, reviewer disagreement, plan-review escalation. E.g. any Compose/system-config unit.

### Annotated phase mapping (8-phase model)

A/D units within a phase fan out to parallel builder+checker pairs.

| Phase | Dominant patterns | Estimated Colin taps |
|---|---|---|
| 1 — Privacy/Security foundation | B (vendor signups) + C (LUKS, Authy/Vaultwarden/Shamir, Tailnet Lock signing) + D | 22-28 (most of total — vendor batch + identity ceremony) |
| 2 — AI brain (inference on Gideon_AI; LiteLLM, Open WebUI, MCPs on colinade) + Plex/*arr | B (Plex first-run, Wizarr) + C (Anthropic key) + Physical (drive insertion) + D | 6-9 |
| 3 — Sensitive-data infra | C (scope-grant test, lockdown card) + A + D | 1-3 |
| 4 — Personal finance | B (Adobe export, bank-alert rules, vendor data requests) + D | 5-8 |
| 5 — Health & wellness | B (Health Connect grants, Fitbit/Omron pairing) + Physical (Pixel Watch, Omron) + D | 2-4 |
| 6 — Messaging & contacts | B (bridge QR pairing) + D | 3-5 |
| 7 — Smart home | B (Ring/ecobee pairing; HA base onboarding already happens in Phase 1 for the Companion/UPS tile) + Physical (Bambu LAN code) + D | 3-5 |
| 8 — Advanced polish (optional) | A + D, or skipped | 0-2 |

Per-phase **build-kit grant/revoke ceremony** (Pattern C, ~1 tap each end): sudo allowlist granted at phase start, revoked at end (`architecture/12-build-execution.md` §12.2). **Total estimated Colin taps: ~55-80.**

## 7. The async approval mechanism (ntfy actions + Worker callback)

### Component layout

Cowork writes `decision_queue` row (HMAC token) -> ntfy POST with Actions header -> Colin taps -> GET `https://approve.thecol.in/<token>?action=approve` -> Worker validates, updates row -> Cowork polls, resumes.

### Schema

```sql
CREATE TABLE decision_queue (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  token_hmac TEXT NOT NULL,
  phase TEXT NOT NULL,
  category TEXT NOT NULL,  -- 'tier_b_disagreement' | 'tier_c_escalation' | 'plan_review' | 'phase_complete' | 'payment_moment'
  summary TEXT NOT NULL,
  proposed_action TEXT,
  reviewer_outputs JSONB,  -- both Fixer and Reviewer responses for transparency
  created_at TIMESTAMP DEFAULT NOW(),
  expires_at TIMESTAMP NOT NULL,
  decision TEXT,  -- 'approve' | 'reject' | 'escalate' | NULL until decided
  decided_at TIMESTAMP,
  decided_via TEXT  -- 'ntfy_action' | 'chat_escalation' | 'auto_expire'
);

CREATE INDEX idx_decision_queue_pending
  ON decision_queue (created_at)
  WHERE decision IS NULL;
```

### The approval Worker (sketch)

```typescript
export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const token = url.pathname.slice(1);
    const action = url.searchParams.get('action');

    if (!['approve', 'reject', 'escalate'].includes(action)) {
      return new Response('invalid action', { status: 400 });
    }

    // Constant-time HMAC verification
    const isValid = await verifyHMAC(token, env.HMAC_SECRET);
    if (!isValid) {
      return new Response('invalid token', { status: 403 });
    }

    const row = await env.DB.prepare(
      `UPDATE decision_queue SET decision = ?, decided_at = NOW(), decided_via = 'ntfy_action'
       WHERE token_hmac = ? AND decision IS NULL AND expires_at > NOW()
       RETURNING id, phase, category`
    ).bind(action, token).first();

    if (!row) {
      return new Response('decision already made or expired', { status: 410 });
    }

    return new Response(`Decision recorded: ${action} for phase ${row.phase} (${row.category}). You can close this tab.`);
  }
};
```

### Default expiry policy

| Decision category | Default expiry | Behavior on expiry |
|---|---|---|
| `tier_c_escalation` | 4 hours | Pause phase, do not auto-decide |
| `tier_b_disagreement` | 1 hour | Pause phase, do not auto-decide |
| `plan_review` | 4 hours | Pause phase |
| `phase_complete` (informational, no blocker) | 24 hours | Auto-acknowledge |
| `payment_moment` | 12 hours | Pause phase |

**Locked rule:** never auto-approve security-relevant decisions on expiry; Pause is always the safer default (can defer, can't undo a misapproved Tier C action).

## 8. The decision queue UI (Homepage widget)

Non-urgent/batch-clearing. Shows: pending count (e.g. "3 pending"); latest decision card (phase, category, summary, age); buttons Approve / Reject / Open in chat; "Show all pending" -> `decisions.thecol.in`.

## 9. Cowork's bounded action scope

Tier 2 trust scope. Allowed: signup/first-run/privacy-request/Gmail-rule forms from §2 (up to payment; filled with Colin's known values), Element/Synapse, Firefly III first-run; click "OK", "Next", "I agree to terms" on screens pre-authorized for current phase.

NOT allowed:
- Type credit card numbers — always escalate
- Scan or enter 2FA codes — always escalate
- Enter Vaultwarden master password — always escalate
- Click anything outside current dispatched task scope — locked
- Navigate to URLs not in the phase's allow-list — locked
- Modify files outside `/opt/homelab/` or its working directory — denied at OS level by sudoers + Cowork VM isolation

Each dispatch includes a `cowork_scope:` block. Prompt: "If you encounter anything outside this scope, surface it on `gideon-approvals` and pause."

```yaml
cowork_scope:
  phase: "1-vendor-signups"
  allowed_urls:
    - "https://www.newshosting.com/*"
    - "https://nzbgeek.info/*"
    - "https://notifiarr.com/*"
    - "https://www.backblaze.com/b2/*"
    - "https://www.hetzner.com/storage/storage-box/*"
  form_fill:
    name: "Colin <last name>"
    email: "colin@thecol.in"
    address: "<from Vaultwarden secure note 'home_address'>"
  escalate_on:
    - "any payment screen"
    - "any 2FA prompt"
    - "any TOS change requiring re-acceptance"
    - "any 'are you sure' confirmation outside the standard signup flow"
  budget:
    max_clicks: 50
    max_runtime: "30 minutes"
```

## 10. Failure modes and recovery

| Failure | Behavior | Recovery |
|---|---|---|
| Code session crashes | No completion signal after timeout | Auto-resume once; else escalate with last-known state |
| Push not delivered (ntfy down, phone offline) | Stays in `decision_queue` | After 15 min Discord webhook fallback, carrying only a generic "decision pending" ping with no S2/S3 content (`architecture/14-dont-list.md` §14: no BP/medication/food/message/receipt content to Discord); after 1h email |
| Worker unreachable on tap | Token unused | Cowork re-sends new token after 5 min |
| Cowork navigates outside scope | Surface and pause | `gideon-approvals` with proposed out-of-scope action |
| Tier B reviewers agree, Colin disagrees later | Already executed | `revoke` via relevant playbook (e.g. rollback Compose change); audit log shows approval chain |
| Phase precondition unmet | Phase fails immediately | Escalate with failed precondition |
| Lockdown flag (`~/homelab/.lockdown`) set mid-phase | Code actions refused; Cowork pauses | Colin clears flag; resume from last successful dispatch |
| Gideon_AI unreachable | S2/S3 requests fail closed: queue or error, never cloud fallback | Retry on recovery; escalate if the phase precondition needs inference |
| Decision past expiry | Phase pauses (default) | Follow-up Tier 2 notification; Colin extends or rejects |

## 11. Tradeoffs and mitigations

**Tradeoff:** more computer-use decisions unwatched; wider attack surface if Cowork misreads a UI. Mitigations:
- Tier 2 scope excludes payments and 2FA (dispatch scope block); bounded per-phase by explicit scope (§9)
- Falco watches everything hitting the host and config-file writes (`architecture/03-colinade-stack.md` §3 Security)
- Lockdown trigger card in Colin's wallet (§7.5)
- Decision queue = paper trail (§7 above)
- Reviewer agents (Tier A/B/C) gate every sudo; plan reviewer at every phase boundary (§7.6)
- Source of truth + playbooks = shared alignment layer

**Tradeoff:** long unattended sessions. **Mitigation:** reviewable units, bounded scope, completion signal; silent Code failure hits Cowork timeout (default 4h) and escalates.

**Tradeoff:** file-based Code -> Cowork handoff brittle vs real IPC. **Mitigation:** drops out when bridge ships (#25791); need is rare.

## 12. Open questions for the executable-format pass

| Question | Resolution path |
|---|---|
| Exact format of `dispatch:` blocks in each playbook | YAML inline vs separate `.dispatch.yml`. Lean: inline fenced YAML in .md (Cowork reads .md natively) |
| Cowork's polling interval for `/var/log/claude-build-reviewer.log` | Default 30s; tune after first phase |
| `decision_queue` in receipts Postgres or its own tiny Postgres | Likely its own: no mixing with sensitive S2/S3 data, smaller backup scope |
| Discord webhook fallback for failed ntfy delivery | Confirm webhook URL is in Vaultwarden, not plaintext anywhere |
| Email fallback (delivery via Postfix relay) | Configure when the Postfix null-client relay (`architecture/03-colinade-stack.md` §3 SMTP relay) is deployed; phase assignment pending user decision |
| Cowork's runtime location for build phase | Cowork runs in VM on Colin's M1 Mac. approve.thecol.in is a public HMAC-token Worker (no Tailscale needed); Cowork polls decision_queue directly, so only verify the VM can reach Postgres/decision_queue on colinade (Tailscale-on-Mac during the build window) |
| Surface decision-queue state to mobile beyond ntfy | Maybe small PWA at decisions.thecol.in — defer until first 2 phases done |
| "Delegate to chat" option opening Claude chat with full context | Yes, as secondary action behind Approve/Reject |
| How Cowork monitors file-based Code -> Cowork handoff | Scheduled task checks `/opt/homelab/needs-ui/` every 60s; simplify if bridge or AckTalk ships |
| AckTalk server on colinade (step 5), outside reach, seat guarantees, lane routing rule, lane-2 data-rule enforcement, subscription-terms check, training/retention settings on subscription accounts | Tracked in `architecture/15-open-questions.md` |

## Companion documents

`architecture/` · `reference/external-docs.md` · `build/build-kit.md` · `pipelines/receipts.md` · `pipelines/messaging.md` · `pipelines/biometrics.md`

*Last updated: 2026-11-28 (Gideon_AI = M5 Max inference, colinade = services host; Phase 1 status). Earlier: 2026-05-17 (multi-agent model + 8-phase renumbering). Locked: Tier 2 Cowork scope, ~30s push approval SLA, ~55-80 tap target; specifics refined at executable-format pass before Phase 1.*
