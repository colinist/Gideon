# Gideon architecture — 13. Pre-deployment task list

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 13. Pre-deployment task list

Order: `architecture/02-network.md` §2 AT&T config -> Phase 1 account batch + identity ceremony (phone/Mac, any two weekend slots) -> at Gideon_AI: Debian 13 (Trixie) + LUKS per `build/phase1-install-runbook.md`, `sudo bash gideon-phase0-setup.sh` (early requirements + XFCE/VNC), BIOS (auto-power-on, WoL), build-kit install -> Phase 1 proper.

### Network prep (do FIRST, before hardware deployment)

Run `architecture/02-network.md` §2 Pre-deployment AT&T config (all 7 steps) first.

### Account setup (do anytime)

Phase 1 batch — Cowork drives the forms, Colin types cards + 2FA (orchestration Pattern B).

1. Newshosting subscription
1. NZBgeek $20 lifetime
1. Notifiarr Patron $3
1. Tailscale account + phone install (with biometric unlock)
1. Cloudflare API token (Zone:Read, DNS:Edit, scoped to thecol.in)
1. Discord webhook (fallback alert channel only; ntfy is self-hosted, no ntfy.sh account; store URL in Vaultwarden)
1. Backblaze B2 account for Restic backups
1. Hetzner Storage Box for Kopia parallel backup (~$4/mo)
1. Last.fm account (free) — music taste-signal feed; username needn't be anonymized (outside protected zone, `architecture/07-data-governance-privacy.md` §7.7)
1. Cloudflare Workers Paid ($5/mo)
1. healthchecks.io (free tier, dead-man's-switch)

### Phase 5 health accounts (do before Phase 5, not before Phase 1)

1. `colinist@gmail.com` personal Google account (Fitbit-only; Authy TOTP; recovery = colin@thecol.in) — biometrics playbook `architecture/02-network.md` §2
1. Fitbit account under colinist; pair Pixel Watch
1. Omron Connect account; pair Omron Evolv BP monitor; connect to Google Fit
1. Nutritionix free-tier API key (chain-restaurant nutrition) → Vaultwarden + n8n
1. Confirm doctor-defined BP thresholds (replace default 140/90 if different)

### Authy + identity setup (do BEFORE Phase 1 — this is the new identity perimeter, no hardware key)

1. **Authy install on Pixel**, unique 40-char random backup password; print it
1. **Authy Multi-Device disabled** (Settings → Multi-device → Off)
1. **Backup phone seeded** (older Pixel, home, charged but offline) with same Authy account
1. **Vaultwarden master password** (6+ word diceware); print sealed copy for safe
1. **Recovery codes collected**: Google Workspace, Cloudflare, GitHub, Anthropic Console, Backblaze B2, Hetzner, registrar (Google Workspace/GoDaddy), any existing FIDO2-enrolled accounts
1. **Shamir-split recovery bundle:** `ssss-split -t 2 -n 3` of (Authy backup password + Vaultwarden master + Restic key + Kopia key + n8n encryption key + all recovery codes); distribute to home safe, family member out of state, bank safe deposit box
1. **`~/homelab/RECOVERY.md`** documents the scheme (paper is canonical)
1. **Registrar lock (Google Workspace/GoDaddy) + DNSSEC (DS at registrar) + CAA records (Cloudflare DNS)** for `thecol.in`
1. **Google Workspace Advanced Protection Program** for `colin@thecol.in`
1. **SMS as recovery factor disabled globally**

### Inventory work

1. WD external drives audit — per drive: total size, free space, top-level folder structure, item counts per category

### When coliNAS arrives

1. 4-6 day badblocks burn-in on all 4 drives in parallel before adding to array (Claude runs script; you insert/confirm) — done: extended SMART + badblocks clean on all four Exos X20, defect counters zero (`reference/bom.md` §2)

### Travel kit (do once, refresh per trip)

1. **Lockdown trigger card** — print one-time HMAC code for `lockdown.thecol.in`, rotate per trip
1. **Faraday pouch** ($15-20) — for backup phone if it travels (alternative: leave home, accept residual recovery risk)

### Possible future add (~$30-40)

1. 2× TP-Link Kasa smart plugs — *deprioritized*; `lockdown.sh --hardlock` does same software-side; only for manual physical override

