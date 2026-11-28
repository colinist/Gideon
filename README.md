# Gideon

Homelab/AI build plan. Open only the file you need; `INDEX.md` lists every section with a one-line summary.

## Layout

| Folder | What lives there |
|---|---|
| `architecture/` | The source of truth, one file per section. `00-overview-and-phases.md` holds current status, priorities, naming and the 8-phase model; it is the entry point and the authority. |
| `pipelines/` | Implementation playbooks for the data pipelines: `receipts.md`, `messaging.md`, `biometrics.md`, `nutrition.md`. |
| `build/` | How the build is run: `orchestration.md` (agents, approvals), `build-kit.md` (sudo allowlist + reviewers), `claude-code-permissions.md`, `phase1-install-runbook.md`, and `scripts/`. |
| `reference/` | `bom.md` (hardware identifiers, IPs, accounts, vendors) and `external-docs.md` (upstream docs for every tool). |

## Conventions

- **References:** `` `path/file.md` §N `` points at section N of that file. A bare `§N` means the current file. A slash chain (`§1/§3`) keeps the file of the ref before it.
- **Section numbers are stable.** Architecture numbers are global: `§7.4` is always in `architecture/07-data-governance-privacy.md`.
- **Precedence:** `architecture/` wins over everything else. Inside it, the most recent locked decision wins. The DON'T list (`architecture/14-dont-list.md`) beats any leftover mention of a cut tool. On implementation detail the canonical playbook wins, and on identifiers `reference/bom.md` wins.
- **Data classes:** S1-S4 are defined in `architecture/07-data-governance-privacy.md` §7.1. Never move data across a class boundary without checking `architecture/07-data-governance-privacy.md` §7.2 (routing) and `architecture/07-data-governance-privacy.md` §7.10 (S3 egress).
