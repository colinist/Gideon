# Gideon architecture — Subscription cost summary (recurring monthly)

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## Subscription cost summary (recurring monthly)

|Item|Cost|
|---|---|
|Proton VPN Plus|~$6/mo (active)|
|Newshosting|~$8-10/mo|
|Backblaze B2 storage (Restic primary)|~$1-3/mo (depends on backed-up data size)|
|Hetzner Storage Box (Kopia parallel)|~$4/mo (added May 2026)|
|Cloudflare Workers Paid|$5/mo|
|Anthropic API, lane 1 via LiteLLM (Claude Haiku for Reviewer + Sonnet for Tier B escalation)|<$5/mo at projected volume (budget unchanged)|
|Agent subscription seats, lane 2 via AckTalk (Claude Code / Codex subscriptions; Inkling/Gemini/Copilot on the Mac mini for software dev)|TBD (owner to fill; not priced here)|
|healthchecks.io (dead-man's-switch)|Free tier|
|Fitbit / Omron Connect / Nutritionix (Phase 5)|$0 (Fitbit + Omron free w/ hardware; Nutritionix free tier sufficient)|
|**Total recurring, excluding agent subscription seats (TBD)**|**~$24-33/mo**|

**Two cloud lanes:** lane 1 (LiteLLM + API keys) stays budgeted as above; lane 2 (AckTalk + subscription seats) is an additional line, and is expected to reduce API spend. Seat prices, plan tiers and whether subscription terms allow this automated use are open (`architecture/15-open-questions.md` §15).

**One-time already paid:** Plex Pass lifetime; thecol.in domain (annual renewal ~$10); NZBgeek $20 lifetime; Notifiarr Patron $3.

**One-time NOT incurred (avoided May 2026):** FIDO2 hardware key ($50) — replaced by Authy + Vaultwarden passkeys; Yubikey backup keys ($90) — replaced by Shamir-split paper recovery + backup phone; TP-Link Kasa smart plugs ($30-40) — replaced by `lockdown.sh --hardlock` + lockdown trigger card.

**Phase 5 one-time hardware:** Omron Evolv BP monitor (~$80, owned/pending; see BOM); smart scale **deferred**, manual weight entry for now.

**Not recurring:** local inference on Gideon_AI (BOSGAME M5 MAX) has no subscription; its purchase cost (pre-order list US$6,199, actual paid to be confirmed) and the planned Mac mini are one-time hardware, tracked in `architecture/01-hardware-inventory.md` §1.

-----

*Last updated: 2026-11-28 (owner decisions; Phase 1 in progress). Companions:* `reference/external-docs.md` (canonical doc URLs per tool) · `pipelines/receipts.md` (receipt + transaction pipeline) · `pipelines/messaging.md` (Matrix bridges + voice transcription) · `pipelines/biometrics.md` (Pixel Watch + Fitbit + Omron + Health Connect; v2.0 hypertension addendum, Fitbit workaround) · `pipelines/nutrition.md` (food/nutrition; v1.0 Mealie + barcode + receipt + VLM) · `build/build-kit.md` (sudo allowlist + reviewer agents, `architecture/07-data-governance-privacy.md` §7.6) · `build/claude-code-permissions.md` (allowedTools gate) · `build/orchestration.md` (Cowork-as-orchestrator build model)
