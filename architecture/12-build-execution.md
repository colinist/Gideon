# Gideon architecture — 12. Build sequence and execution model

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 12. Build sequence and execution model

Execution view; scope/success criteria live in Phase model.

### 12.1 Execution model — multi-agent, parallel, cross-checked

|Role|Who|Job|
|---|---|---|
|**Orchestrator**|Cowork|Owns build DAG, sequences phases, fans units to builder pairs, runs vendor signups + first-run wizards via computer-use, routes decisions to Colin|
|**Builder agents**|Claude Code (N parallel), run on colinade as the `claude` build user|One independent unit each (Compose stack, MCP wrapper, config set)|
|**Checker agents**|Claude Code / reviewer, run on colinade (1:1 with builders, different model family where possible)|Verify before acceptance; builder never certifies own work|
|**Command reviewer**|build-kit Tier A/B/C reviewer (`architecture/07-data-governance-privacy.md` §7.6)|Gates every privileged command; cross-family Fixer/Reviewer check|
|**Final approver**|Colin|~30s phone taps; only Tier C, reviewer disagreement, phase-boundary plan-review escalation|

**Subscription seats over AckTalk (owner decision 2026-11-28).** Builder agents may run as subscription-backed sessions (Claude Code, Codex) coordinated over AckTalk (lane 2), to maximize subscription use and offload API spend; Claude Code stays the builder. The API-key Haiku Tier-B reviewer stays on LiteLLM (lane 1). Lanes and the lane-2 data rule: `architecture/06-cross-machine-systems.md` §6 and `architecture/07-data-governance-privacy.md` §7.2; lane-2 gate design and routing rule are open (`architecture/15-open-questions.md`); no Gideon data on lane 2 until the gate exists.

Mechanics: `build/orchestration.md`. Allowlist + reviewer scripts: `build/build-kit.md` (installed on colinade).

**Gemini is outside the build (owner decision 2026-11-28).** Gemini is NOT part of the Gideon build and stays cut from all Gideon data routing. The Mac mini software factory (`architecture/03c-software-factory.md` §3c) runs Inkling 2 as Gideon_AI's engineering assistant; Claude Code remains the builder.

**Parallelism rule.** DAG per phase; independent units fan out to builder+checker pairs, capped 3-4 pairs (colinade load + LLM cost); dependents serialize. **Phase boundaries are hard sync points** — next phase starts only when prior plan-review gate is green.

- *Fans out:* ~8 operational MCP wrappers (Phase 2); *arr containers; independent Phase 1 security components (Falco/CrowdSec, AdGuard, restic, lockdown.sh); 12 Phase 4 Metabase dashboards
- *Must serialize:* LUKS + boot + Tailnet Lock base first; coliNAS storage before media migration; AI brain (Gideon_AI inference endpoints + colinade LiteLLM) before any MCP calling it; LiteLLM routing before `architecture/07-data-governance-privacy.md` §7.10 S3 plumbing

**Cross-check rule (no self-certification).** Each unit = builder + checker, ideally different model families (`architecture/07-data-governance-privacy.md` §7.6, `architecture/06-cross-machine-systems.md` §6.5). Checker verifies: (1) artifact matches spec, (2) healthcheck / Uptime Kuma probe green, (3) no `architecture/07-data-governance-privacy.md` §7 rule or `architecture/14-dont-list.md` §14 DON'T violated, (4) no plaintext secret (gitleaks). REJECT → builder with rejection text, one retry, then Colin.

**Why multi-agent.** Single builder slow + unaudited; parallelism collapses Phase 2 MCP sprawl; checkers catch blind spots; cost bounded by cap + phase sync.

### 12.2 Build-kit window — granted and revoked per phase

**Locked: build kit (`/etc/sudoers.d/claude-build` allowlist) granted at phase start, revoked at phase end** (`revoke-claude-sudo`), re-instated next phase via `build/build-kit.md` §15. Zero sudo between phases. Reason: 6-12 month build; live sudo allowlist that long = audit-surface risk (`architecture/07-data-governance-privacy.md` §7.6, `architecture/14-dont-list.md` §14).

### 12.3 Effort accounting per phase

- **You-time** — physical layer, payments, 2FA enrollment, identity ceremonies, BIOS, UI clicks no agent can drive, final approvals
- **Agent-time** — builder/checker/orchestrator work; parallel, not critical path
- **Wall-clock-bound** — passes regardless of actor: drive burn-in, WD rsync, Restic seed, dry-run windows, self-healing rollout

|Phase|You-time|Agent-time|Wall-clock-bound|Parallelism notes|
|---|---|---|---|---|
|**1 — Privacy/Security foundation** (in progress on colinade)|~5-6h|~30-44h|drive burn-in (done)|security components fan out 3-4 wide after serial LUKS / Tailscale / Tailnet-Lock base|
|**2 — AI brain + Plex/*arr**|~3-4h|~20-28h|**WD 40TB rsync 8-12 days**; model pulls hours (on Gideon_AI, once M5 Max ships)|*arr + ~8 MCP wrappers fan out; AI brain (models on Gideon_AI, LiteLLM/Open WebUI/MCPs on colinade) serializes before MCPs|
|**3 — Sensitive-data infra**|~2h|~16-22h|—|memory classifier + S3 egress Worker + quarterly-check-in cron largely independent|
|**4 — Personal finance**|~3h|~14-22h|Adobe backfill + bank-alert backlog|receipt parsers + 12 Metabase dashboards + Firefly fan out|
|**5 — Health & wellness**|~2-3h|~26-36h|Health Connect + Fitbit Takeout backfill|biometrics + BP/medication + nutrition pipelines; Mealie/barcode + hypertension dashboard fan out (scope grew May 21)|
|**6 — Messaging & contacts**|~2h|~8-12h|per-bridge one-shot pairing|bridges fan out after Synapse base|
|**7 — Smart home**|~2h|~8-16h|—|HA integrations fan out|
|**8 — Advanced polish (optional)**|~1h or skipped|~4-8h or skipped|4-week curation observation if built|—|

P1..P5 = Phase 1..5. Phase 1 status (2026-11-28): colinade Debian 13 + LUKS, `gideon-phase0-setup.sh`, Tailscale + key-only SSH and build-kit install are done; vendor signups and identity ceremony are UNVERIFIED and must be audited before Phase 1 closes; colinade rename from `gideon-ai` is pending. You-time examples: **P1** Debian + LUKS passphrase, BIOS, build-kit install, vendor signups, Authy + Vaultwarden + Shamir ceremonies, Tailnet Lock signing. **P2** Plex first-run (claim + Movies / Movies-4K / TV / Music libraries + 4K-only sharing rule), download-client API keys, Anthropic API key. **P4** Adobe one-time export, per-bank Gmail alert rules, Firefly first-run, HA restaurant-capture tile. **P5** colinist@gmail.com + Fitbit + Omron Connect + Nutritionix signups, Pixel Watch + Omron BP pairing, doctor-threshold confirmation.

**Totals:** ~20-22h you-time (only true constraint); ~125-190h agent-time (never critical path); ~3-4 weeks background wall-clock, concentrated in Phase 2 media migration + dry-run / self-healing observation.

**Critical path:** you-time slots + wall-clock gates, **not** agent-time; budget from ~20h + Phase 2 migration. Phase 1-2 MVP (Plex + AI brain) ~2-4 months of weekends, with Phase 2 AI-brain inference gated on M5 Max delivery (ship date TBD; interim Ollama + Qwen3-14B stopgap on colinade is an open question in `architecture/15-open-questions.md`); full 8 phases 6-12 months given international travel.

**Bottleneck order:** (1) Colin's weekend availability for ~20h; (2) WD 40TB rsync (Phase 2); (3) dry-run / observation windows; (4) agent-time — essentially never.

