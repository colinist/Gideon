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
|Anthropic API (Claude Haiku for Reviewer + Sonnet for Tier B escalation)|<$5/mo at projected volume|
|healthchecks.io (dead-man's-switch)|Free tier|
|Fitbit / Omron Connect / Nutritionix (Phase 5)|$0 (Fitbit + Omron free w/ hardware; Nutritionix free tier sufficient)|
|**Total recurring**|**~$24-33/mo**|

**One-time already paid:** Plex Pass lifetime; thecol.in domain (annual renewal ~$10); NZBgeek $20 lifetime; Notifiarr Patron $3.

**One-time NOT incurred (avoided May 2026):** FIDO2 hardware key ($50) — replaced by Authy + Vaultwarden passkeys; Yubikey backup keys ($90) — replaced by Shamir-split paper recovery + backup phone; TP-Link Kasa smart plugs ($30-40) — replaced by `lockdown.sh --hardlock` + lockdown trigger card.

**Phase 5 one-time hardware:** Omron Evolv BP monitor (~$80, owned/pending; see BOM); smart scale **deferred**, manual weight entry for now.

-----

*Last built: 2026-07-19. Companions:* `reference/external-docs.md` (canonical doc URLs per tool) · `pipelines/receipts.md` (receipt + transaction pipeline) · `pipelines/messaging.md` (Matrix bridges + voice transcription) · `pipelines/biometrics.md` (Pixel Watch + Fitbit + Omron + Health Connect; v2.0 hypertension addendum, Fitbit workaround) · `pipelines/nutrition.md` (food/nutrition; v1.0 Mealie + barcode + receipt + VLM) · `build/build-kit.md` (sudo allowlist + reviewer agents, `architecture/07-data-governance-privacy.md` §7.6) · `build/claude-code-permissions.md` (allowedTools gate) · `build/orchestration.md` (Cowork-as-orchestrator build model)
