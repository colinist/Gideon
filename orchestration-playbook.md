# Orchestration Playbook — Cowork as orchestrator, minimum keyboard time

**Companion to** `thecolinsourceoftruth.md` and the other playbooks. Defines the build-execution model that minimizes Colin's time at keyboard while preserving the trust + review architecture from §7.6.

**Locked design constraints (May 2026, updated 2026-05-17 for the multi-agent execution model):**
- **Async approval latency target: ~30 seconds via push notification tap.** Not minutes of focused desk time.
- **Cowork computer-use trust scope: Tier 2 (vendor signups + first-runs YES, payments + 2FA NO).**
- **Total Colin tap count target across full build: ~50-70.** Total focused-keyboard time: ~19-21 hours across the 8-phase plan.
- **Cowork orchestrates, parallel Claude Code builder agents execute, paired checker agents verify, reviewers gate, Colin approves via push.** This is the locked pattern; do not relitigate.

> **Multi-agent update (2026-05-17):** the build no longer runs as a single Claude Code executor in a straight line. The orchestrator fans independent work units out to **multiple parallel builder agents**, each shadowed by a **separate checker agent** that verifies the builder's output before it is accepted (no builder certifies its own work). See source-of-truth §12.1 for the model and §12.2 for the per-phase build-kit window. This playbook's mechanics — dispatch, push lanes, approval Worker — are unchanged; the dispatch protocol (§3 below) now emits one dispatch per work unit rather than one per phase, capped at 3-4 concurrent builder+checker pairs.

---

## Table of contents

1. Design principle and the cast
2. What routes to Colin vs. what gets delegated
3. The dispatch protocol (Cowork -> Claude Code)
4. Why the reverse direction (Code -> Cowork) doesn't exist yet
5. Push-notification design — the four lanes
6. Per-phase orchestration patterns
7. The async approval mechanism (ntfy actions + Worker callback)
8. The decision queue UI (Homepage widget)
9. Cowork's bounded action scope
10. Failure modes and recovery
11. Tradeoffs and mitigations
12. Open questions for the executable-format pass

---

## 1. Design principle and the cast

**Core principle:** every place a human-in-the-loop step exists, design so the loop closes in **<=30 seconds of phone tap time**, not minutes of focused desk time. Cowork is the foreman who only pings Colin for genuine decisions, not status. Status goes to a passive dashboard Colin checks when convenient.

**The cast:**

| Role | Who | What it does | When it talks to Colin |
|---|---|---|---|
| **Orchestrator** | Cowork | Holds build state, builds the per-phase work-unit DAG, sequences phases, runs first-run wizards and vendor signups via computer-use, fans independent units out to parallel builder+checker pairs, surfaces decisions via push | Only on `colin-decision-needed` events |
| **Builder agents** | Claude Code (N parallel, default cap 3-4) | Each takes one independent work unit — a Compose stack, an MCP wrapper, a config set — and deploys it on Gideon_AI/Gideon_Beast under the sudoers allowlist (§7.6). Reports back; never self-certifies | Never directly — escalations route through Cowork |
| **Checker agents** | Claude Code / reviewer, paired 1:1 with builders (different model family where possible) | Verify a builder's output before it is accepted: artifact matches spec, healthcheck/Uptime Kuma probe green, no §7 / §14 DON'T-list violation, no plaintext secrets. REJECT bounces the unit back to its builder | Never directly |
| **Gates** | Reviewer agents (§7.6 Tier A/B/C, plan reviewer) | Catches bad privileged commands without escalating to Colin | Only on Tier C, plan-review ESCALATE, or reviewer disagreement |
| **Final approver** | Colin | Tap-yes on push notifications | Synchronous role; ~30s SLA |

**The handoff direction is one-way and deliberate:**
- Cowork -> Code: programmatic via Dispatch (Anthropic-supported). One dispatch per work unit; multiple in flight concurrently.
- Code -> Cowork: not yet supported (open issue claude-code #25791 as of Feb 2026)
- Code -> Colin: never directly. Escalations always route through Cowork as the message bus.

This is structural, not just convention. If Code needs Cowork's help mid-deploy (e.g., for a UI step Cowork's computer-use can handle), Code surfaces the need in its output, Cowork's monitoring loop sees it, Cowork dispatches the UI work, then dispatches Code again to continue. Colin doesn't message-bus.

---

## 2. What routes to Colin vs. what gets delegated

### Routes to Colin (locked — these never get delegated)

| Category | Why | Estimated total taps across full build |
|---|---|---|
| **Payments** | Card numbers must be typed by human (per safety rules) | ~7 (Newshosting, NZBgeek, Notifiarr, B2, Hetzner, CF Workers Paid, Anthropic API top-up) |
| **2FA enrollment** | Authy QR scan, Vaultwarden master ceremony, biometric unlock for Tailscale, FIDO2-style passkey enrollment ceremonies | ~10 across all services |
| **Physical layer** | Drive insertion, USB-UPS cable, MoCA filter, Bambu LAN-mode button, Pixel watch pairing | One-shot per device |
| **LUKS / boot / firewall base** | Denied to Claude per §7.6 sudoers; cannot delegate to Cowork either | ~3 ceremonies |
| **Tier C escalations** | Pattern-matched dangerous commands the reviewer surfaces during build | ~5-10 across whole build |
| **Tier B reviewer disagreements** | When local Fixer + cloud Reviewer don't agree on a sudo command | ~5-10 across whole build |
| **Plan reviewer escalations at phase boundaries** | When the dual-model plan review can't reach consensus | ~3-5 across whole build |
| **Identity perimeter ceremonies** | Vaultwarden master, Authy backup password, Shamir-split paper handling, Tailnet Lock signing | ~5 ceremonies |
| **Recovery code printing + safe deposit box trip** | Physical world | One-shot |

**Total target: 50-70 taps + ~12-15 hours focused-keyboard time.**

### Delegated to Cowork (computer-use, no Colin tap unless escalation)

- Vendor account creation up to payment (form-fill account name, email, address)
- Plex first-run wizard (claim server, library setup with Colin-approved defaults)
- Jellyfin first-run wizard
- Home Assistant onboarding (account name, location, units)
- Wizarr admin link distribution
- *arr stack initial config (root folders, quality profiles from TRaSH defaults)
- Notifiarr Patron upgrade flow up to payment
- Discord webhook URL retrieval for ntfy three-tier integration
- Cloudflare Workers initial setup (Workers Paid plan handled separately by Colin)
- DAVx5 setup on Pixel for Radicale CalDAV/CardDAV sync
- Karakeep account creation
- Mealie account creation
- Forgejo first-user creation (admin), then handoff to Claude Code for repo migration
- Element first-run for Synapse (per messaging playbook)
- Adobe Document Cloud bulk export click-through (per receipt playbook Phase A)
- Uber/Venmo privacy data request submission (forms only, Colin handles 2FA when prompted)
- Bank alert email rule setup in Gmail (per receipt playbook G.1)
- Health Connect permission grants on Pixel (Cowork drives the Android via ADB if available; otherwise surfaces to Colin)

### Delegated to Claude Code (under sudoers allowlist + reviewer)

- All Compose deployments
- All systemd unit installs and reloads
- All config file writes (Caddy, Falco, AdGuard, snapraid)
- All package installs (apt-get)
- All Postgres schema + RLS work
- All MCP wrapper deployments to Cloudflare Workers (via wrangler with Colin's CF API token in env)
- All n8n workflow imports
- Backup setup (Restic + Kopia)
- Verification scripts after each deploy
- Health check endpoint registrations with Uptime Kuma

---

## 3. The dispatch protocol (Cowork -> Claude Code)

### Each work unit gets a `dispatch:` block

When the executable-format pass happens, every **work unit** (not just every phase) gets a structured dispatch block that Cowork reads, parses, and uses to spin up a builder Claude Code session plus a paired checker session. A phase contains many work units; the orchestrator builds a dependency DAG of them and dispatches independent units concurrently (cap 3-4 builder+checker pairs), serializing only where a real dependency exists. Phase boundaries are hard sync points — see source-of-truth §12.1.

**Schema:**

```yaml
dispatch:
  phase: "2"
  work_unit: "productivity-infra-mcps"
  name: "Productivity & infra MCP wrappers"
  precondition:
    - "AI brain work units complete (mcp_audit table shows successful deployments)"
    - "no active lockdown flag"
  cowork_pre_steps:
    - action: "verify Cloudflare Workers API token is present in /opt/homelab/.env.sops"
    - action: "ping LiteLLM /health to confirm reviewer is reachable"
  code_dispatch:
    prompt: |
      Deploy Tier 2 MCP wrappers for: Paperless-ngx, Mealie, Karakeep,
      Miniflux, Seafile, Immich, Spoolman. Use the wrapper template from
      /opt/homelab/mcp-templates/. Each wrapper:
        - Cloudflare Worker, deployed via wrangler
        - Cloudflare Access policy = base scope only (no sensitive tag)
        - Pre-pull Cosign-verify any Docker images
        - Add Uptime Kuma probe for each new endpoint
        - Update Homepage YAML with new tile
      Run claude-plan-review --phase 2 first.
    files_in_context:
      - /home/claude/homelab/thecolinsourceoftruth.md
      - /home/claude/homelab/playbooks/build-kit-playbook.md
      - /opt/homelab/mcp-templates/*.ts
    expected_completion_signal: "WORK UNIT productivity-infra-mcps COMPLETE"
    timeout: "4h"
  cowork_post_steps:
    - action: "click through Karakeep first-run wizard (admin account: colin@thecol.in)"
    - action: "verify each new MCP endpoint returns 200 from work laptop test"
  colin_decisions:
    - decision: "any plan-review ESCALATE during this phase"
      surface_via: "ntfy colin-decision-needed lane"
    - decision: "approve final phase completion"
      surface_via: "ntfy colin-decision-needed lane with summary"
  failure_recovery:
    - condition: "Code session times out"
      action: "Cowork checks /var/log/claude-build-reviewer.log for last successful deploy, dispatches resume prompt"
    - condition: "reviewer rejects 3+ commands in a row"
      action: "Cowork pauses phase, escalates to Colin with rejection log"
```

Cowork reads these blocks, builds a work-unit dependency DAG per phase, and runs the build by dispatching independent units to parallel builder+checker pairs. Every builder dispatch is paired with a checker dispatch that verifies the output before the unit is marked complete. Colin's role becomes: respond to push notifications when they arrive.

### Cowork's monitoring loop

Cowork polls (or webhooks where possible):
- `/var/log/claude-build-reviewer.log` for completion signals or rejections
- Uptime Kuma for new probe results
- ntfy for delivery confirmations (so Cowork knows Colin received the push)
- Postgres `mcp_audit` table for routing decisions and any anomalies

If a Code session goes silent for >timeout, Cowork attempts auto-resume once. If that fails, escalation to Colin.

### Why this isn't fragile

The dispatch blocks are *declarative* (this is what should happen) not *imperative* (do these specific commands). Claude Code reads the prompt, plans the deployment, runs `claude-plan-review`, executes. If the deployment requires variations (a service has a different upstream API than expected), Code adapts within the bounds set by the prompt + the reviewer. Cowork's job is sequencing and approval-routing, not micromanagement.

---

## 4. Why the reverse direction (Code -> Cowork) doesn't exist yet

As of May 2026, Claude Code cannot programmatically trigger Cowork tasks. This is an open feature request (claude-code GitHub issue #25791, filed February 2026). The current state:

- Cowork -> Code: yes, via Dispatch
- Code -> Cowork: no
- Both -> shared CLAUDE.md / source of truth: yes (this is the alignment layer)

**What this means in practice:**

If Claude Code mid-deploy needs a UI step Cowork can handle (e.g., clicking through a vendor's "verify your email" link), Code can't pause itself and dispatch to Cowork. The current pattern:

1. Code writes a structured "needs UI" file to `/opt/homelab/needs-ui/<phase>-<step>.json`
2. Cowork's monitoring loop watches this directory
3. When a file appears, Cowork dispatches its computer-use task
4. When Cowork completes, it deletes the file and writes `/opt/homelab/ui-complete/<phase>-<step>.json`
5. Code's monitoring loop sees the completion and resumes

This is workable but not elegant. If/when Anthropic ships the Code -> Cowork bridge, this pattern simplifies. **Don't design assuming the reverse direction will exist.** The file-based handoff is the locked pattern for this build.

---

## 5. Push-notification design — the four lanes

The existing ntfy three-tier from source of truth §3 stays. A fourth lane is added specifically for build-time decisions:

| Lane | Topic | Sound | Latency expectation | Examples |
|---|---|---|---|---|
| **Tier 1** (existing) | `home/critical` | Loud | Wake-me-up | Drive failure, ransomware indicator, security incident, identity perimeter alert |
| **Tier 2** (existing) | `home/important` | Silent | Hours | Container restart loop, cert expiring, backup failed |
| **Tier 3** (existing) | `home/digest` | None | Weekly digest | Routine status, retention purges, slow trends |
| **Colin-decision-needed** (new) | `home/decisions` | Soft chime | ~30 seconds | Build approvals, Tier C escalations, plan-review escalations, vendor-signup payment moments |

### Decision-lane message format

Every `home/decisions` notification follows this shape:

```
Title: Phase 2 / work unit: deploy Karakeep MCP

Reviewer: both APPROVE
Plan: deploy Karakeep MCP wrapper at karakeep.thecol.in,
behind CF Access base scope, image pinned to v0.30.1,
SOPS-encrypted secrets, Uptime Kuma probe added.
Estimated impact: +1 service, no schema changes, no MCP scope
changes. Failure mode: revert via docker compose down.

Actions:
  [ Approve ]  [ Reject ]  [ Escalate to chat ]
```

The three actions are inline tap targets (ntfy supports this via the `Actions` header). One tap, no app switch, no terminal session.

### Implementation

Each Cowork dispatch that requires a Colin decision generates a one-time HMAC-signed URL pointing at a Cloudflare Worker:

```
https://approve.thecol.in/<token>?action=approve
https://approve.thecol.in/<token>?action=reject
https://approve.thecol.in/<token>?action=escalate
```

The Worker validates the HMAC, marks the decision in a Postgres `decision_queue` table, and returns 200. Cowork polls the table and acts on the result. Tokens expire after 24h or first use, whichever comes first.

**Why this is structurally safe:** the URL is the auth (HMAC). No login required at the moment of decision. If Colin's phone is in his pocket and a notification fires, he can tap-approve from the lock screen on Pixel. ~3 seconds of attention.

**Edge case:** if Colin doesn't respond within the SLA (default 1 hour for non-blocking decisions, 4 hours for blocking), the build either pauses (default) or auto-rejects (if the dispatch block specifies). Pause is the default for safety.

---

## 6. Per-phase orchestration patterns

Each build **work unit** falls into one of four orchestration patterns. A phase mixes all four.

### Pattern A — Pure delegation (Colin involvement: 0 taps)

The work unit requires no payments, no 2FA, no UI work outside Cowork's Tier 2 scope. Cowork dispatches a builder, the builder deploys, the paired checker verifies, Cowork sends a Tier 3 digest entry. Pattern A units are the ones that fan out widely in parallel.

**Examples:** the operational MCP wrappers and most config deploys in Phase 2; the Code + secrets and observability work in Phase 1; Metabase dashboards in Phase 4.

### Pattern B — Cowork-driven UI with payment escalation (Colin involvement: 1-3 taps)

Vendor signup or first-run wizard. Cowork drives the form-fill, surfaces the payment moment to Colin, Colin types the card, Cowork resumes.

**Examples:** Phase 1 vendor signups (Newshosting, NZBgeek, Notifiarr, B2, Hetzner), Plex first-run, HA onboarding, Wizarr admin distribution.

### Pattern C — Identity ceremony (Colin involvement: full ceremony, no delegation)

Anything involving the identity perimeter — Vaultwarden master, Authy enrollment, Shamir-splitting paper, Tailnet Lock signing, passkey enrollment. Also the per-phase build-kit grant/revoke ceremonies.

**Examples:** Phase 1 identity setup (see source of truth §13), Phase 1 Tailnet Lock initialization and Vaultwarden master ceremony.

### Pattern D — Reviewer-mediated execution (Colin involvement: only on escalation)

The default for every builder-driven work unit. Command reviewer + plan-review fire automatically. Colin only sees a notification if a Tier C pattern matches, reviewers disagree, or plan-review escalates.

**Examples:** Every work unit that deploys a Compose stack or modifies system config.

### Annotated phase mapping (8-phase model)

Each phase contains many work units across all four patterns; the table gives the dominant patterns and the Colin-tap estimate per phase. Within a phase, Pattern A/D work units fan out to parallel builder+checker pairs.

| Phase | Dominant patterns | Estimated Colin taps |
|---|---|---|
| 1 — Privacy/Security foundation | B (vendor signups) + C (LUKS, Authy/Vaultwarden/Shamir, Tailnet Lock signing) + D | 22-28 (most of Colin's total — vendor batch + identity ceremony land here) |
| 2 — AI brain + Plex/*arr | B (Plex first-run, Wizarr) + C (Anthropic key) + Physical (drive insertion) + D | 6-9 |
| 3 — Sensitive-data infra | C (scope-grant test, lockdown card) + A + D | 1-3 |
| 4 — Personal finance | B (Adobe export, bank-alert rules, vendor data requests) + D | 5-8 |
| 5 — Health & wellness | B (Health Connect grants, Fitbit/Omron pairing) + Physical (Pixel Watch, Omron) + D | 2-4 |
| 6 — Messaging & contacts | B (bridge QR pairing) + D | 3-5 |
| 7 — Smart home | B (HA onboarding, Ring/ecobee pairing) + Physical (Bambu LAN code) + D | 3-5 |
| 8 — Advanced polish (optional) | A + D, or skipped | 0-2 |

Plus the per-phase **build-kit grant/revoke ceremony** (Pattern C, ~1 tap each end) — the sudo allowlist is granted at phase start and revoked at phase end (source-of-truth §12.2).

**Total estimated Colin taps: 50-70.** Matches the design constraint.

---

## 7. The async approval mechanism (ntfy actions + Worker callback)

### Component layout

```
Cowork has a decision to surface
        v
Cowork generates HMAC-signed token, writes row to decision_queue table
        v
Cowork POSTs to ntfy with Actions header containing approve/reject URLs
        v
Colin's phone receives notification, taps "Approve"
        v
Tap fires GET to https://approve.thecol.in/<token>?action=approve
        v
Cloudflare Worker validates HMAC, updates decision_queue row
        v
Cowork polls decision_queue, sees update, resumes phase
```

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
// approve.thecol.in worker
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

    // Mark in decision_queue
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

**Locked rule:** never auto-approve security-relevant decisions on expiry. Pause is always the safer default — Colin can always say "yes, finish this when you have a moment" but can't undo a misapproved Tier C action.

---

## 8. The decision queue UI (Homepage widget)

For decisions that aren't urgent enough to warrant a push, or for batch-reviewing pending items at a desk session, a Homepage widget shows the decision queue.

**Widget content:**
- Pending decisions count (e.g., "3 pending")
- Most-recent decision card (phase, category, summary, age)
- Buttons: Approve / Reject / Open in chat
- "Show all pending" link to full queue page at `decisions.thecol.in`

**Where this matters:** when Colin sits down at a desk for a 30-minute session, he can clear the queue in one batch instead of each decision being a separate context-switch. Push notifications handle the urgent stuff; the widget handles the convenience case.

---

## 9. Cowork's bounded action scope

Per the locked Tier 2 trust scope, Cowork is allowed to:

- Click through any vendor signup form up to the payment step
- Fill in account names, email, address fields with Colin's known values
- Run product first-run wizards (Plex, HA, Mealie, Karakeep, Firefly III, etc.)
- Drive Element/Synapse first-run for messaging playbook
- Submit privacy data requests to Uber/Venmo (forms only)
- Configure Gmail bank-alert rules (forms only)
- Click "OK", "Next", "I agree to terms" on screens it's been pre-authorized for the current phase

Cowork is NOT allowed to:
- Type credit card numbers — always escalate
- Scan or enter 2FA codes — always escalate
- Enter Vaultwarden master password — always escalate
- Click anything outside the current dispatched task scope — locked
- Navigate to URLs not in the phase's allow-list — locked
- Modify files outside `/opt/homelab/` or its working directory — denied at OS level by sudoers + Cowork VM isolation

**The way Cowork knows what's in-scope:** each dispatch from the build orchestration includes an explicit `cowork_scope:` block that lists allowed URLs and form-fill values. Cowork's prompt template includes "If you encounter anything outside this scope, surface it as a colin-decision-needed and pause."

**Example scope block:**

```yaml
cowork_scope:
  phase: "0-vendor-signups"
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

---

## 10. Failure modes and recovery

| Failure | Behavior | Recovery |
|---|---|---|
| Cowork dispatches Code, Code session crashes | Cowork's monitoring loop sees no completion signal after timeout | Cowork attempts auto-resume once; if that fails, escalates to Colin with last-known state |
| Push notification not delivered (ntfy down, phone offline) | Decision stays in `decision_queue` table | Cowork's polling loop notices stuck decision after 15 min, retries notification via Discord webhook fallback; after 1h, falls back to email |
| Colin taps approve/reject but Worker is unreachable | Token unused, decision stays pending | Cowork detects stale state, re-sends notification with new token after 5 min |
| Cowork attempts to navigate outside scope | Cowork's prompt template instructs it to surface and pause | Colin sees `colin-decision-needed` with the proposed out-of-scope action |
| Reviewer agreement on a Tier B command but Colin disagrees in retrospect | Action already executed | Colin runs `revoke` action via the relevant playbook (rollback Compose change, etc.); Cowork's audit log shows the chain of approvals |
| Cowork starts a phase but a precondition is unmet | Phase fails immediately | Cowork checks precondition list, escalates with specific failed precondition |
| Lockdown flag (`~/homelab/.lockdown`) is set mid-phase | All Code actions refused; Cowork pauses dispatching | Colin must manually clear the flag; Cowork resumes from last successful dispatch |
| Decision sits past expiry | Phase pauses (default) | Cowork sends a follow-up Tier 2 notification; Colin can extend or reject |

---

## 11. Tradeoffs and mitigations

**Tradeoff:** more decisions get made by Cowork's computer-use without Colin watching the screen. Wider attack surface for "Cowork did something I didn't expect because it misread a UI."

**Mitigations baked into the design:**

| Mitigation | Where it lives |
|---|---|
| Tier 2 Cowork trust scope excludes payments and 2FA | This playbook + the dispatch scope block |
| Falco watches everything that hits the host | §6g |
| Falco watches config-file writes; unexpected writes get flagged | §3 Security |
| Lockdown trigger card stays in Colin's wallet | §7.5 |
| Cowork's actions are bounded per-phase by explicit scope | §9 above |
| Decision queue gives a paper trail of what Colin approved when | §7 above |
| Reviewer agents (Tier A/B/C) gate every sudo before it executes | §7.6 |
| Plan reviewer fires at every phase boundary | §7.6 |
| Source of truth + playbooks are the alignment layer Cowork and Code both read | This file + sources |

**Tradeoff:** Cowork running long unattended sessions during the build means Colin can't witness mistakes in real time.

**Mitigation:** the design explicitly avoids this by chunking work into reviewable units. Each dispatch has a bounded scope and a defined completion signal. If something goes wrong, the next decision-needed notification surfaces it quickly. Worst case: a single Code session fails silently; Cowork's timeout (default 4h) catches it and escalates.

**Tradeoff:** the file-based handoff between Code -> Cowork is brittle compared to a proper IPC bridge.

**Mitigation:** when Anthropic ships the Code -> Cowork bridge (open issue #25791), the file-based handoff drops out. Until then, the pattern is acceptable because Code-needs-Cowork-mid-deploy is rare (most build phases are pure deploy with no UI requirement).

---

## 12. Open questions for the executable-format pass

These are the things I'll resolve when we transition from planning to executable format:

| Question | Resolution path |
|---|---|
| Exact format of `dispatch:` blocks in each playbook | Decide between YAML inline vs. separate `.dispatch.yml` files alongside playbooks. Lean: inline YAML in fenced code blocks within the .md, since Cowork already reads .md natively |
| Cowork's polling interval for `/var/log/claude-build-reviewer.log` | Default 30s; tune based on first-phase observation |
| Whether `decision_queue` lives in the receipts Postgres or its own tiny Postgres | Likely its own — keeps schema separate, no cross-pollination with sensitive S2/S3 data, smaller backup scope |
| Discord webhook fallback for failed ntfy delivery | Confirm webhook URL is in Vaultwarden, not in plaintext anywhere |
| Email fallback (delivery via Postfix relay) | Configure during Phase 4 productivity stack |
| Cowork's runtime location for the build phase | Cowork runs in its VM on Colin's M1 Mac per Anthropic's architecture. Verify the VM can reach approve.thecol.in (Tailscale-only) — likely needs Tailscale-on-Mac during build window |
| Whether to surface decision-queue state to mobile beyond ntfy | Maybe a small PWA at decisions.thecol.in — defer until first 2 phases done and we know how often Colin uses it |
| Whether to add a "delegate to chat" option that opens a Claude chat with full context | Yes, but as a secondary action behind Approve/Reject. Most decisions don't need a chat |
| How the file-based Code -> Cowork handoff is actually monitored by Cowork | Cowork has scheduled tasks; set one to check `/opt/homelab/needs-ui/` every 60s. If Anthropic ships the bridge during the build, simplify |

---

## Companion documents

- `thecolinsourceoftruth.md` — master spec
- `thecolindocsindex.md` — canonical doc URLs
- `build-kit-playbook.md` — Claude Code sudo allowlist + reviewer agents
- `receipt-workflow-playbook.md` — receipt + transaction pipeline
- `messaging-integration-playbook.md` — Matrix bridges + voice transcription
- `biometrics-integration-playbook.md` — Pixel Watch + Health Connect pipeline

---

*Last updated: 2026-05-17 (multi-agent execution model + 8-phase renumbering). Originally built 2026-05-04. The design constraints (Tier 2 Cowork trust scope, ~30s push approval SLA, 50-70 total Colin tap target) are locked. The implementation specifics — dispatch block format, approval Worker code, decision_queue schema — get refined during the executable-format pass before Phase 1 starts.*
