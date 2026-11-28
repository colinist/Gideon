# Gideon

Homelab/AI build plan (Gideon_AI, coliNAS, Gideon_Beast). Open only the doc you need.

| Need | Read |
|---|---|
| Architecture authority: phases, stacks, privacy policy, build order, DON'T list, open questions, current build status | `thecolinsourceoftruth.md` (start with its header + Table of contents) |
| Hardware identifiers, drives, IPs, accounts, vendors | `gideon-BOM.md` |
| Gideon_AI bare-metal install (Phase 1 entry) | `PHASE1-INSTALL-RUNBOOK.md` + `gideon-phase0-setup.sh` |
| Agent orchestration, approvals, notification lanes | `orchestration-playbook.md` |
| Build-phase sudo allowlist + reviewer agents | `build-kit-playbook.md` + `install-claude-build-kit.sh`, `revoke-claude-sudo.sh` |
| Claude Code tool permissions (build + post-build) | `claude-code-permissions-playbook.md` |
| Receipts / finance pipeline | `receipt-workflow-playbook.md` |
| Messaging (Matrix bridges) pipeline | `messaging-integration-playbook.md` |
| Biometrics + BP/hypertension pipeline | `biometrics-integration-playbook.md` |
| Food / nutrition / sodium pipeline | `nutrition-integration-playbook.md` |
| External docs/URLs for every tool | `thecolindocsindex.md` |

Cross-references use `<file>` §<n>; section numbers are stable.
