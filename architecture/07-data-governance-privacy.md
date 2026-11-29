# Gideon architecture — 7. Data governance and privacy policy

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 7. Data governance and privacy policy

Purpose: stop sensitive Postgres rows reaching cloud LLMs via LiteLLM (lane 1) or AckTalk (lane 2), even with Vaultwarden fenced off and bge-m3 embeddings local. Referenced by receipt, messaging, biometrics, nutrition playbooks.

### 7.1 Sensitive data domain classification

Every Postgres table and Paperless-ngx tag has one class:

|Class|Examples|Routing|Default scope on work laptop|Default retention|
|---|---|---|---|---|
|**S1 — Credential**|Vaultwarden DB, API keys in `.env`|NEVER in AI context (Tier 3)|Never accessible|N/A — managed externally|
|**S2 — Sensitive personal**|`messages`, `message_attachments`, `food_log`, `food_clarification`, `calendar_events`, future `medical_*`, `legal_*`|Local-only LiteLLM (no cloud escalation)|Default-deny via scope|Per-table TTL; see §7.4|
|**S3 — Sensitive financial / behavioral**|`receipts`, `transactions`, `bp_readings`, `medication_log`, `biometric_*` tables (daily, workouts, sleep, timeseries), `media_history` (Plex/Tautulli watch history), Paperless-ngx tags `tax`, `medical`, `legal`|Local-only LiteLLM|Default-deny via scope|Indefinite (tax/audit) for receipts; 5y for media_history|
|**S4 — General**|Media library metadata, *arr databases, public Karakeep bookmarks, Mealie recipes, `food_cache` + public food-DB mirrors, system logs|Cloud-eligible (currently: Anthropic + local)|Base scope|Indefinite|
|**S4-reserved — restricted-model zone**|`Vault/AI-Shared/` Obsidian subtree. **Empty / dormant.**|Gideon-internal only; NOT cloud-eligible|Base scope|User-managed; no auto-purge|

- In doubt, classify higher; demotion needs explicit edit here.
- Per-model access (locked May 2026): each model is its own access-control subject with enumerated data. Local Qwen 3.8 Flash (Gideon_AI): S2/S3/S4 + S4-reserved. Anthropic: S4 only (no S2/S3/S4-reserved); grant revisable. Mac mini software factory (`architecture/03c-software-factory.md` §3c; Inkling + dev-side Claude/Codex/Gemini/Copilot): code, configs and S4 only, never S1-S3 (owner decision 2026-11-28).
- S4-reserved: dormant after Gemini cut (§7.2); no model reads/writes `Vault/AI-Shared/` today. Third model: define access first, then copy curated subset in. `mcp-obsidian-shared` wrapper **not built** (unreachable MCP = attack surface) until then.

### 7.2 LiteLLM domain-aware routing policy

Two active routing targets; third structurally provisioned, unoccupied (config extensible, no model-specific code):
- **Local inference (Qwen 3.8 Flash on Gideon_AI, `architecture/03b-gideon-ai-stack.md` §3b; LiteLLM on colinade routes to it over LAN/tailnet)**: always eligible; mandatory for S2/S3-tainted conversations; reaches all classes incl. S4-reserved.
- **Anthropic API (Sonnet 4.6 / Haiku 4.5)**: **S4 only**; blocked if conversation touched S2, S3, or S4-reserved.
- **Gemini: cut May 17 2026 — do not re-add to Gideon routing** (only use was browser-tab shopping research; removes a Google data path, API key, quota). Routing a model is cheap; scoped data access is expensive; keep bar high. Gemini is allowed for software development on the Mac mini only (`architecture/03c-software-factory.md` §3c): not part of the Gideon build, no Gideon data routing (owner decision 2026-11-28).

AckTalk lane 2 (owner decision 2026-11-28; used in addition to LiteLLM, not a replacement): lane 1 = LiteLLM + API keys (programmatic, high-frequency calls); lane 2 = AckTalk + subscription-backed agent seats (Claude Code, Codex; build/engineering sessions; Inkling/Gemini/Copilot on the Mac mini for software dev only). Local Qwen serves both lanes; S2/S3 work stays local in either.
- **Same class rules**: cloud seats on lane 2 get S4 only (plus code in the Mac mini factory, `architecture/03c-software-factory.md` §3c). Never S1-S3, never S4-reserved.
- **REQUIREMENT**: AckTalk messages and rooms addressed to cloud seats must never carry S1-S3 content. AckTalk is a transport (a comms channel, owner 2026-11-28) and does not police content, so the check is the sender's job: Gideon's dispatchers (orchestrator, n8n, seat wrappers) classify content and refuse to post S1-S3 to a cloud seat. That sender-side check must be designed before lane 2 carries any Gideon data; routing rule and enforcement are open in `architecture/15-open-questions.md` §15.
- **Subscription-account training/retention settings must be verified** (consumer-plan terms differ from API terms); open in `architecture/15-open-questions.md` §15.

Locked rules:
1. **S2/S3 stays local** (Qwen 3.8 Flash on Gideon_AI); never escalates to Anthropic. If Gideon_AI is unreachable, S2/S3 requests fail closed (queue or error), never fall back to cloud (owner decision 2026-11-28). Interim before the M5 Max arrives: colinade may run Ollama + Qwen3-14B as a stopgap (open question, `architecture/15-open-questions.md` §15).
1. **Anthropic sees S4 only**: `pre_call_hook` rejects with HTTP 403 (`anthropic_blocked_restricted_context`) if any prior tool result carries `x-data-class` of `S2`, `S3`, or `S4-reserved`.
1. **S4-reserved off-limits to all current routing**; a third model's access definition replaces this.

Implementation:
- S2/S3 MCP wrappers emit `x-data-class: S2` or `S3` per tool result; full-vault `cyanheads/obsidian-mcp-server` emits `S4`.
- LiteLLM pre-routing hook pins providers; sticky once tainted.
- Log each routing decision to `mcp_audit` (timestamp, conversation ID, tool calls, data class, model, why).
- Hard fail (403) on manual context-passing bypass.
- Self-healing Reviewer (Haiku 4.5): S4 only (alerts, logs, past notes); may use Anthropic; never touches S2/S3.
- Example: "Cross-reference that espresso machine against my recent kitchen receipts" -> S3 taint, Anthropic blocked, routes to Qwen 3.8 Flash locally.
- Example: "Summarize my Sarah Chen WhatsApp thread" (S2) -> Qwen 3.8 Flash locally; slower, less polished, no row content leaves the homelab.
- Accepted: lower quality on sensitive queries (Qwen 3.8 Flash vs Sonnet) over exfiltration.

### 7.3 Sensitive scope matrix

Every S2/S3 MCP wrapper enforces a scope claim in the Cloudflare Access JWT. Default-deny except where explicitly issued.

|Wrapper|Scope claim required|Personal Tailnet device|Personal device via CF Access|Work laptop via CF Access|
|---|---|---|---|---|
|`mcp-receipts.thecol.in`|`receipts:read`|Auto|Auto|Default-deny (case-by-case grant only)|
|`mcp-messages.thecol.in`|`messages:read`|Auto|Auto|Default-deny|
|`mcp-biometrics.thecol.in`|`biometrics:read` (+ `medical:read` for BP/med/nutrition-BP tools, §7.10)|Auto|Auto|Default-deny|
|`mcp-calendar.thecol.in` (future)|`calendar:read`|Auto|Auto|Default-deny|
|`mcp-media-history.thecol.in` (future)|`media_history:read`|Auto|Auto|Default-deny|
|All other Tier 1/2 MCPs|base scope|Auto|Auto|Auto|

Work laptop: base scope only; sensitive scopes need an explicit per-session token from a Tailnet-verified device (screen-share can't surface S2/S3 rows).

Per-wrapper implementation:

```typescript
export default {
  async fetch(request, env) {
    const claims = await verifyAccessJWT(request, env);
    if (claims.email !== 'colin@thecol.in') {
      return new Response('forbidden', { status: 403 });
    }
    const requiredScope = env.REQUIRED_SCOPE; // e.g. "receipts:read"
    if (requiredScope && !claims.scopes?.includes(requiredScope)) {
      return new Response(`${requiredScope} scope required`, { status: 403 });
    }
    return handleMCP(request, env);
  }
};
```
Scope upgrade: `scope-grant.thecol.in` (Tailnet-only) signs 1h upgrades; request from phone before a work-laptop session; logged in `mcp_audit`; never grantable from the work laptop.

### 7.4 Retention policy with TTL defaults

Every S2/S3 table has a TTL; rows past it auto-purge unless tagged `keep`. **TTL is a floor, not a ceiling.** Playbooks point here.

|Domain|Table|Default TTL|Notes|
|---|---|---|---|
|Messaging|`messages`|Indefinite; opt-in per-room TTL 90/365 days|`room_retention_policy` maps `matrix_room_id` -> TTL; nightly cron|
|Messaging|`message_attachments` (images, files)|Inherits from parent message||
|Messaging|`message_attachments` (voice transcripts)|**2 years**|Transcript + .ogg purged together unless `keep=true`|
|Biometrics|`biometric_timeseries` (HR sample-level)|**2 years**|Daily aggregates keep value|
|Biometrics|`biometric_daily`|Indefinite|Multi-year trends|
|Biometrics|`biometric_workouts`, `biometric_sleep`|Indefinite|Modest volume|
|Health (medical)|`bp_readings`, `medication_log`|Indefinite|Clinical record (S3, §7.3 medical scope)|
|Nutrition|`food_log`|Indefinite|S2. `food_clarification` purges 90d after completion; `food_cache` is S0, refresh-on-stale|
|Receipts|`receipts`, `transactions`|Indefinite|Tax/audit; apply scope strictness (§7.3) instead of expiry|
|Receipts|Email-derived receipts with message bodies|Indefinite for rows; **5 years** for full body in `email_raw_cache` if used|Re-parsing cache expires|
|AI brain|mem0 entries|**3 years**, per-entry override|Stops stale context|
|Self-healing|Obsidian Self-Healing Log|**5 years**|Pattern analysis|
|MCP audit|`mcp_audit`|**2 years**|Grants, routing, tool calls|
|Voice notes (others)|`message_attachments.transcript` from incoming voice notes|**2 years**, same as outgoing|Fairness to senders|
|S4-reserved zone|`Vault/AI-Shared/`|**No auto-purge — user-managed**|Dormant (§7.1); when active: Forgejo-versioned (hourly auto-commit, as for colin-vault), weekly digest reports growth|

- Each TTL table: `created_at` index + `keep` boolean (default false).
- Nightly n8n purge SQL per table; counts to `retention_audit`; Tier 3 weekly digest summarizes rows purged per domain (silence = broken retention). (`retention_audit` table lives in the receipts DB; DDL in `pipelines/receipts.md` §F.6.)
- Right-to-delete procedures (per playbooks) reuse the same SQL.
- TTLs err long (loss irreversible, `keep` cheap); adjust after a year.

### 7.5 The colin@thecol.in identity is the perimeter

Everything assumes `colin@thecol.in` is uncompromised (Tailnet, CF Access SSO, scope upgrades, MCP auth, Postgres creds in Vaultwarden key off it); else attacker gets S1-S4 in one query. Ceremony steps: `architecture/13-pre-deployment-tasks.md` §13; this is design. Phase-1 vendor signups and the identity ceremony (Authy, Vaultwarden master, recovery codes, Shamir split, registrar lock/DNSSEC, Advanced Protection) are UNVERIFIED as of 2026-11-28: audit and confirm before Phase 1 closes.

**Auth model (locked May 2026, no hardware token, software-only):**
1. **Vaultwarden as passkey provider** (FIDO2/WebAuthn; Vaultwarden 2024.6+; Bitwarden extension on M1 Mac, mobile on Pixel): passkeys, not TOTP, wherever supported (Google, Cloudflare, GitHub, Microsoft, AWS, Anthropic Console, etc.); most important hardening choice.
1. **Authy TOTP** for sites without passkeys, incl. Vaultwarden's own 2FA.
1. **Email magic link** (CF Access): tertiary fallback only.
1. **Recovery codes** printed for every service issuing them.

- **Authy:** backup password 40-char random, never reused, printed-only; Multi-Device **disabled** (Pixel-only); backup phone (older Pixel, home, charged, offline) seeded with same Authy account; breached July 2024 (33M phone numbers): never reuse the number as 2FA channel elsewhere, rotate if so.
- **Vaultwarden master (weakest link):** 6+ word diceware, never typed on work laptop, only in head + sealed paper in safe; argon2id `memory=512MB, iterations=4, parallelism=2`; 2FA = Authy TOTP (forced); monthly export, separate passphrase, to `/mnt/storage/backups/vaultwarden-export/`, replicated to B2 via Restic.
- **Recovery floor:** recovery codes + Vaultwarden master + Authy backup password + Restic key + n8n encryption key in one bundle, **Shamir-split 2-of-3** via `ssss-split -t 2 -n 3`: share 1 fireproof safe at home; share 2 sealed envelope with family member out of state; share 3 bank safe deposit box. `~/homelab/RECOVERY.md` documents the scheme but is not canonical; the paper is.
- Registrar transfer lock at the current registrar (Google Workspace/GoDaddy; re-apply after the `architecture/15-open-questions.md` §15 migration), DNSSEC (signing in Cloudflare DNS, DS record at registrar), CAA pinning Let's Encrypt to your account ID (`accounturi=`).
- CF account-level FIDO2 via Vaultwarden passkey; CF Audit Logs to R2 with object lock; CF Access session expiry 12h sensitive scopes, 7d base.
- Personal phone Tailscale app uses biometric unlock.
- **Tailnet Lock enabled** (signing nodes colinade + Gideon_Beast; `gideon-ai` (M5 Max) is not yet a signing node; its status is an open question (`architecture/15-open-questions.md` §15); disablement secrets printed, Shamir-split with bundle); mutually exclusive with Tailscale Device Approval; chosen for cryptographic guarantees (locked).
- Tailscale audit-log webhook -> ntfy (device-add alerts immediately).
- Quarterly identity audit: CF Access logs, Tailnet device list, `mcp_audit` prior 90 days (unfamiliar devices, scope grants you didn't make, MCP calls during travel hours).
- Google Workspace (`colin@thecol.in`): Advanced Protection Program; Vaultwarden passkey as 2FA; SMS recovery disabled globally.

**Panic button:** `~/homelab/scripts/lockdown.sh` (any Tailnet device), in order:
1. Sets flag file `~/homelab/.lockdown` (claude-user path `/home/claude/homelab/.lockdown`) and Cloudflare KV namespace `LOCKDOWN_KV`, key `lockdown` = `1`; every MCP wrapper checks per request, returns 503.
1. Revokes all CF Access sessions via Cloudflare API.
1. Pauses LiteLLM (503 to all clients).
1. Pauses all n8n workflows.
1. Pauses Synapse + bridges (per messaging playbook).
1. Sends Tier 1 ntfy alert with timestamp.
1. Logs to `mcp_audit` and Obsidian.

- **Hardlock:** `lockdown.sh --hardlock` also runs `systemctl poweroff` on colinade and Gideon_AI (M5 Max) and `wol-shutdown` on Gideon_Beast; UPS holds line power, systems stay off until manually rebooted. Replaces the deferred Kasa smart-plug requirement.
- **Lockdown trigger card** (travel): printed hex code -> Cloudflare Worker (no auth, single-use HMAC-validated) -> sets `LOCKDOWN_KV` key `lockdown` = `1` and the hardlock marker `HARDLOCK=true` (hardlock KV key: open spec item); no phone/app/traceable session. Rotate per trip; record one-time codes in recovery bundle.
- Recovery is manual: flip flag back, regenerate compromised credentials, audit the lockdown window.

### 7.6 Build-phase trust model for Claude Code

Implementation: `build/build-kit.md`.

- **Problem:** Claude Code does the build (effort: see `architecture/12-build-execution.md` §12.3); without privileges every write needs Colin's password, blanket sudo makes prompt injection (malicious README, npm postinstall, pulled image) a host compromise.
- **Model:** allowlisted sudo + dual-model review of every command outside auto-approve set; granted at start of each build phase, revoked by file deletion at its end (`architecture/12-build-execution.md` §12.2). Same pattern as `architecture/06-cross-machine-systems.md` §6.5.

**Components (installed in Phase 1; build kit installed on colinade as of 2026-11-28):**
1. **`claude` Linux user** (uid 1001): `docker` group, SSH key-only from Claude Code's session, no password login, working dir `/opt/homelab/`.
1. **Sudoers allowlist** `/etc/sudoers.d/claude-build`: Docker, systemctl, apt-get, scoped writes to `/etc/caddy/`, `/etc/systemd/system/`, `/etc/falco/rules.d/`, `/opt/homelab/*` chown/chmod, NFS mount/unmount, snapraid, smartctl, Caddy reload, Restic/Kopia. NOPASSWD.
1. **Hard denials** (same file; Colin's password regardless of phase): `cryptsetup`, `iptables`/`ufw`, `useradd`/`usermod`/`passwd`, `dd`, `mkfs.*`, `parted`, anything touching `/etc/sudoers*` or `/etc/ssh/sshd_config*`, `tailscale lock *`.
1. **Build reviewer** `/usr/local/bin/claude-build-reviewer`:
   - **Tier A** (auto-approve, no LLM): read-only/idempotent, e.g. `docker ps`, `journalctl`, `systemctl status`, `smartctl -a`; logged only.
   - **Tier B** (cross-family LLM review): rest of allowlist. Local Fixer (Qwen 3.8 Flash on Gideon_AI) drafts; cloud Reviewer (Haiku 4.5) evaluates. Both APPROVE -> execute; either REJECT -> block; disagreement/ambiguity -> escalate.
   - **Tier C** (always escalate, no LLM): `rm -rf /[a-z]`, `chmod -R 777`, piped curl-to-bash, `docker run --privileged`, anything touching `/etc/sudoers` or `/etc/shadow`; to Colin via ntfy + blocking terminal prompt.
1. **`claude-sudo` wrapper** `/usr/local/bin/claude-sudo`: Claude calls `claude-sudo <cmd>` via reviewer; enforced by build prompt; bare sudo permitted by sudoers but bypasses reviewer (auditd still catches).
1. **Plan reviewer** `/usr/local/bin/claude-plan-review`: at phase boundaries and significant architectural decisions; catches reasonable commands adding up to a regression (service without CF Access, unpinned `:latest`, plaintext secrets in env, port opened that should be Tailscale-only). Dual-model.
1. **auditd rules** `/etc/audit/rules.d/claude-build.rules`: logs every uid 1001 sudo (command + cwd + euid trace); watches `/etc/sudoers.d/claude-build` (tamper), `/etc/cron.*`, `/etc/profile.d/`, `/etc/ld.so.preload`, `/usr/local/bin/` (persistence).
1. **systemd path watcher** `claude-sudoers-watch.path`: Tier 1 ntfy if sudoers file modified.

**Failure modes:** See `build/build-kit.md` §12. Also: LiteLLM unreachable (Phase 2 not deployed, or down) or Gideon_AI unreachable (local Fixer down) = Reviewer escalates every Tier B to Colin; never silent auto-approve when review is offline. Lockdown flag set = Colin must clear it manually. Not there: compromised session widening sudoers: auditd + path watcher fire ntfy Tier 1; session cannot edit the file (deny-list). Lockdown flag (`~/homelab/.lockdown`, §7.5) set = all sudo refused.

**Revocation (end of each phase, `architecture/12-build-execution.md` §12.2):** `sudo revoke-claude-sudo` (reminds Colin to rotate his own sudo password and any API keys Claude touched, at each revocation). See `build/build-kit.md` §9/`architecture/13-pre-deployment-tasks.md` §13. The `claude` user and reviewer scripts persist; only elevated privileges are revoked.

**Colin-only even during build window:**
- LUKS / disk encryption (initial setup, any rekey)
- Firewall base policy (ufw enable, default deny; Caddy and Crowdsec edit allow-rules via own configs Claude can write)
- User and group management
- SSH daemon configuration
- Tailnet Lock signing key generation and disablement secret recording
- Vaultwarden master password / Authy enrollment ceremonies
- Cloudflare account UI (Workers/Access policies deployable via Wrangler with Claude Code's API token; the *account* is Colin's)
- coliNAS UGOS UI (Claude touches only NFS mounts and Docker on coliNAS via SSH-with-sudoers, never the UGOS web UI)
- Final approval for Maintainerr/Janitorr exit from dry-run, expansion of self-healing Tier A allowlist, any LiteLLM routing rule change

~5-7 operations total across the whole build; everything else fits allowlist + reviewer.

### 7.7 Privacy/anonymity scope (locked May 2026)

§7 and §7.5 protect all personal data at rest. The *operational* privacy/anonymity bar (threat model driving tool selection/routing) covers a bounded zone; outside it, convenience-prioritized choices are accepted.

**Protected zone:**
1. ***arr stack zone**: Sonarr, Radarr, Radarr-4K, Lidarr, Prowlarr, Bazarr, all download clients (SABnzbd, qBittorrent), indexer credentials, queries/logs. No persistent-identity peer protocols, no third-party telemetry of *arr activity, credentials in Vaultwarden; routing selective (below).
1. **Peer-visible download traffic**: P2P bytes where strangers see your IP; **this is what gets VPN-routed**. Indexer/Usenet accounts are authenticated paid relationships; VPN in front is theater.
1. **On-prem personal data** (§7.1 S1-S4) on colinade / Gideon_AI / Gideon_Beast / coliNAS: LUKS, MCP scope enforcement, LiteLLM routing pin, Authy + Vaultwarden perimeter, Shamir-split recovery.

**Network routing (locked May 2026, "protect peer-visible activity only"):** only download clients go via Proton VPN.
- **qBittorrent**: **Proton VPN** (3-layer: GT6 VPN Fusion + qBit interface pin + n8n egress verifier); peer IPs visible in swarm.
- **SABnzbd** (Usenet -> Newshosting): **Proton VPN** (GT6 VPN Fusion static-IP routing); ISP can't see Usenet patterns.
- **Direct WAN**: Sonarr / Radarr / Radarr-4K / Lidarr (indexer queries via Prowlarr) and Prowlarr (indexers NZBgeek, DrunkenSlug know Colin; VPN risks suspension); Bazarr / Bazarr-4K; Overseerr / Jellyseerr (TMDB / TheTVDB); Lidarr metadata calls (MusicBrainz) (public, bounded APIs); Tautulli, Tdarr, Notifiarr, Watchstate, Streamystats, Maintainerr, Janitorr, Pulsarr (internal automation); Plex Media Server (Plex.tv sync, Plexamp; outside zone, Tier 2 trade); all other Docker services.

**Outside the protected zone (accepted trades):**
- **Plex.tv**: watch-history sync, Plex Pass, telemetry (cross-device resume, Plexamp).
- **YT Music + Google ecosystem**: listening history correlated with Workspace/Pixel/Maps; bounded, doesn't intersect on-prem S1/S2/S3.
- **Last.fm**: scrobbling feeds AI taste signal; doesn't touch *arr/downloads/on-prem zone.
- **Cloudflare** (Tunnel, Access, Workers, R2, DNS zone metadata) per `architecture/09-cloudflare-and-subdomains.md` §9; **Tailscale hosted control plane** (device-coordination metadata) with Tailnet Lock per §7.5.
- **Anthropic API**: S4 only per §7.2.
- **Pixel + Health Connect** per biometrics playbook; **Fitbit (colinist@gmail.com) + Omron Connect + Nutritionix**: Phase 5 cloud dependencies; body data flows to Fitbit/Omron by design (local Postgres canonical), Nutritionix sees food names only; monitored per §7.12.
- **GT6 router defaults**: convenience-prioritized; revisit if ASUS cloud features become a problem.
- **Browser hygiene on M1 Mac / work laptop**: out of homelab scope.

**New-tool checks** (joining *arr/downloads zone): (1) **no persistent peer-network identity** (rules out Soulseek/slskd, Tribler); (2) **VPN routing if peer-visible traffic** (add to GT6 VPN Fusion table + n8n egress verifier); (3) **no third-party telemetry about *arr/download activity** (vet at install; if not disableable, don't deploy). Tools outside the zone get normal evaluation.

**Locked exclusions:**
- **Soulseek / slskd / any P2P client with persistent username**: incompatible; rare-release gap accepted; if a release matters, manual acquisition outside homelab via Tor Browser is Colin's call.
- **Any *arr tool that phones home with library/query metadata**: don't deploy if telemetry can't be disabled.
- **Routing the *arr instances through VPN**: NOT in scope; private indexers (e.g. DrunkenSlug) flag VPN endpoints as credential-sharing and may suspend accounts; peer-exposure threat doesn't apply to authenticated indexer connections. Do not add "route Sonarr through Proton" without re-evaluating this section.

### 7.8 Things this policy does not solve

Residual risks accepted:
- **TOTP phishing**: Authy TOTP interceptable in real time (Evilginx-class); prefer Vaultwarden passkeys; never approve a TOTP push without verifying the URL.
- **Phone seizure = full 2FA compromise** (Authy on phone). Pre-travel: power off (cold boot defeats memory keys), passphrase only (no biometric), Vaultwarden signed out, Tailscale auto-connect disabled. Post-arrival re-enable: Tailscale -> Vaultwarden -> Authy access verified -> routine.
- **Compelled authentication** at borders/legal duress: refusal impractical at customs; answer is the lockdown trigger card ("freeze everything before crossing").
- **Voice notes from third parties**: Whisper transcribes non-consenting people; 2-year TTL partial mitigation; speaker diarization dropping non-self segments is future hardening (`architecture/15-open-questions.md` §15).
- **Cross-domain inference attacks** (relationship status from messages + biometrics + spending): policy can't stop such queries.
- **Cognitive offloading**: no technical mitigation; awareness.
- **Supply chain** in MCP servers, Ollama models, mautrix bridges, Bambu firmware, LiteLLM (burned once, March 2026, TeamPCP): pin versions, Cosign where possible, nightly Syft+Grype+OSV-Scanner; real defense is architectural (S2/S3 routing pin, RLS, capability-layer tier classification); scanners detect, not prevent.
- **Pasting S2/S3 into a cloud LLM chat**: §7.2 guards MCP-mediated leaks only; keep cloud-eligible chat visually distinct (separate Open WebUI preset, different theme color).
- **Probe blindness during dependency outages**: probes sharing the service's path (e.g. `mcp-receipts.thecol.in` via Cloudflare) fail with it, cause ambiguous; layered probes (CF Access JWKs + Worker + upstream Postgres) triangulate; diagnosis is on you when alerts cluster.

### 7.9 API and identity-perimeter health checks

Locked: **every external dependency the AI brain or auth perimeter relies on is probed continuously by Uptime Kuma; cadence matches blast radius. Silent failure is not acceptable for any chokepoint.** Threats: revoked API key, changed CF Access JWKs, dropped Tailscale subnet router, silent MCP Worker 5xx. 6-hour-or-better visibility is the floor.

**Probe table (locked May 2026):**

|Probe|Cadence|Tier on failure|Method|
|---|---|---|---|
|LiteLLM `/health` (local)|1 min|Tier 1 — kills entire AI brain|HTTP 200|
|CF Access JWKs endpoint|15 min|Tier 1 — kills all MCP auth|HTTP 200 + JSON parse|
|Each MCP Worker `/healthz`|5 min|Tier 2 — one wrapper down|HTTP 200|
|Anthropic API|6 hr|Tier 2 — local still works|`GET /v1/models` (free, 0 tokens)|
|Tailscale subnet router|5 min|Tier 1 — remote access dead|`tailscale status` parse|
|Cloudflare Tunnel|5 min|Tier 1 — work-laptop access dead|`cloudflared tunnel info`|
|Postgres (local)|1 min|Tier 1 — all MCPs degrade|TCP + `SELECT 1`|
|Inference endpoints (Gideon_AI; colinade Ollama while interim)|1 min|Tier 2 — S2/S3 fail closed, Reviewer escalates|HTTP 200 on endpoint health|
|AdGuard Home|5 min|Tier 2 — DNS degrades to upstream|HTTP 200 on `/control/status`|
|Cloudflare DNS for `thecol.in`|15 min|Tier 1 — zone-level failure|DoH `dig`|
|Synapse home server|5 min|Tier 2 — messaging ingestion paused|HTTP 200 on `/_matrix/federation/v1/version`|
|Gmail OAuth event probe|6 hr|Tier 2 — receipt ingestion paused|Token-refresh canary|

- **Budget alerting** (`/v1/models` proves key validity, not budget): Anthropic Console alert at cap (recommend $30/mo, mirroring self-healing circuit breaker), email -> Gmail filter `from:noreply@anthropic.com subject:budget` -> ntfy Tier 2; Langfuse daily spend threshold alert -> ntfy Tier 2.
- **Probe-of-probes:** Uptime Kuma can fail; cron on colinade sends `"uptime-kuma alive: $(curl -s http://uptime-kuma:3001/api/status-page/heartbeat/main | jq .total)"` to ntfy `gideon-digest` at 0700 daily, unconditionally. Missing digest = Tier 1 mental alert.
- **Logging:** every probe state change (UP->DOWN / DOWN->UP) to `mcp_audit`: event type `probe_state_change`, probe name, prior state, new state, duration in prior state. Quarterly review surfaces patterns (e.g. "Anthropic API flapped 4 times, all 0200-0400 UTC — known maintenance window, not actionable").
- **Implementation files** (Forgejo; staged from May 4 design session; bootstrap in Phase 1 with Uptime Kuma; each later phase adds its probes as its endpoints deploy): `/opt/homelab/uptime-kuma/probes.yaml` (probe definitions); `/opt/homelab/uptime-kuma/mcp-registry.yaml` (wrapper inventory for template expansion); `/opt/homelab/scripts/bootstrap-uptime-kuma.py` (idempotent reconciler, `uptime-kuma-api-v2`); `/opt/homelab/scripts/uptime-kuma-heartbeat.sh` (daily probe-of-probes cron).

### 7.10 S3 egress requires per-call user auth

(Locked May 14, 2026.) S3 data (financial, medical, biometric per §7.1) flows freely inside the trust perimeter (ingestion, pipeline movement, DB storage, internal automation queries). **Egress** (sending S3 to an LLM even local Qwen, exporting to spreadsheet, syncing to third party, generating a Claude/AI response) requires **per-call user authorization via phone tap**. Overrides §7.2/§7.3 auto-grants for S3.

- Every MCP tool call against an S3 source returns 403 from the Cloudflare Worker unless accompanied by a single-use grant token.
- The 403 triggers ntfy push to `gideon-approvals` (tool name, parameters, initiating context).
- Approve -> token valid for that single call within ~60s; retry succeeds; token consumed.
- No session windows, no bulk approvals, no "good for this conversation." Auto-deny on 5-minute timeout.
- **Applies to all S3 MCPs plus mcp-messages (S2 data, explicitly grant-gated):** mcp-firefly, mcp-receipts, mcp-biometrics (BP/medication/nutrition-BP tools), mcp-messages, mcp-media-history, mcp-listening-history, mcp-tautulli (watch history), `exports.thecol.in` webhook.
- **Does NOT apply to:** internal n8n pipeline movement (receipts -> Firefly sync, biometric ingestion -> HA automation, food_log rollup -> biometric_daily, etc.); UI access via Cloudflare Access (`firefly.thecol.in`, `metabase.thecol.in`, Paperless, HA dashboards; browsing own data isn't egress); backup encryption + transfer to coliNAS; ntfy notifications carrying S3 content (phone inside perimeter); nutrition-database lookups (OpenFoodFacts / USDA / Nutritionix: food names, not user data, `architecture/06-cross-machine-systems.md` §6.6).
- **Non-retentive:** approved-grant data is for the immediate response only; memory subsystem (`architecture/06-cross-machine-systems.md` §6.3) MUST filter S3 from any vault promotion however it arrived (MCP, paste, OCR, RAG); S3 never persists into long-term AI memory.
- **Phone-tap strength:** high-stakes grants (`firefly:write`, `mcp-messages:write`) require biometric re-auth (Pixel face unlock minimum; Vaultwarden passkey for write ops), else theater against "phone left unlocked at a coffee shop."
- **Phone only for S3:** S3 grants must NOT be approvable from the Pixel Watch (no biometric re-auth); watch may display pending grant, approve on phone. Non-sensitive approvals (destructive-op confirmations, 3D-job interlock, S2 capability check-ins) are watch-tappable; S3 check-ins phone-only, see `architecture/06-cross-machine-systems.md` §6.1.
- **Audit:** every grant attempt (approved or denied) logged to `mcp_audit` (§7.10; retention §7.4); weekly digest review in `gideon-digest`; anomalous denied calls trigger Tier 2 alerts.
- **Friction accepted:** every Claude-mediated financial/medical/biometric query = a phone tap (20 queries = 20 taps; queries wait if phone is charging); alternative is opening the UI directly.

### 7.11 Quarterly check-in for personal-data capabilities

(Locked May 14, 2026. Pairs with §7.10.) ANY ongoing capability touching personal data (S2 or S3 per §7.1) needs user re-confirmation at least every 90 days. 90 days is the floor; per-capability cadences can be shorter (biometrics 60d, bank parser 30d), never longer. A missed window **auto-disables** the capability until reconfirmed.

**Covered:**
- MCPs reading personal data: mcp-firefly, mcp-receipts, mcp-biometrics (incl. BP/medication/nutrition), mcp-messages, mcp-tautulli, mcp-paperless, mcp-immich, mcp-obsidian (when reading colin-vault), mcp-mealie, mcp-karakeep, mcp-miniflux, mcp-contacts
- n8n ingestion workflows: receipt parser, bank alert parser, biometric ingest, BP/medication ingest, food-log ingest, messaging bridge ingest
- Personal-data Postgres, CouchDB, SQLite stores (when accessed by automated tooling); HA automation rules reading personal-data streams; standing Cloudflare Access policies for personal-data subdomains; ALL voice transcript stores (Whisper outputs)
- `colinist@gmail.com` Fitbit account (audit unfamiliar connected apps per `pipelines/biometrics.md` §B8.9)

**NOT covered:** one-time imports (Adobe receipt backfill); backups; Vaultwarden / Authy / Shamir (credentials, not data per §7.1); public-data services (Plex, *arr operational MCPs, ntfy, nutrition-DB mirrors).

**Mechanics:**
- `personal_data_capabilities` Postgres table tracks `last_confirmed_at` + `interval_days` per row; n8n daily cron checks approaching expiry.
- 7-day warning (tap to extend) to `gideon-approvals`, with a one-line notice to `gideon-alerts` at expiry only ("renews in 7 days: mcp-firefly, mcp-biometrics — tap to extend or let lapse"); 4-week visibility via Sunday `gideon-digest` ("renewals coming in next 30 days").
- At expiry: auto-disable (Worker returns 503, n8n workflow paused, etc.) + alert to `gideon-alerts`; reconfirm via phone tap -> `last_confirmed_at` reset.
- **S3** (financial/medical/biometric): individual phone tap each, no batching. **S2** (calendar, contacts, notes, photos, nutrition, etc.): batchable via Sunday digest ("Approve these 7 for another 90 days, tap once").
- **Vacation-mode caveat:** auto-disable cascade during long travel (phone buried a week) is a real failure mode; mitigations: visible 30-day calendar in `gideon-digest`; 14-day vacation pause that itself requires a phone-tap reset to enable. Pause design is an open item (`architecture/15-open-questions.md` §15).
- Purpose: guards against forgetting what's running (e.g. mcp-listening-history still enabled after 6 months), not egress (§7.10).

### 7.12 Smart home cloud exceptions and monitoring stance

(Locked May 14, 2026.) Privacy trades violating "personal info never leaves the house"; monitoring bounds their cost.

**Accepted cloud exceptions (not retroactively contestable):**
- **Google Workspace** (`colin@thecol.in` email + calendar): §7.5; **YT Music + Google ecosystem**: §7.5 / §7.7
- **Ring (Amazon-owned, cloud-dependent)**, May 2026: no local-only mode; video flows to Amazon by design.
- **Ecobee (manufacturer cloud)**, May 2026: cloud pairing required; mostly local after.
- **Fitbit + Omron Connect (Phase 5 health)**, May 2026 per biometrics playbook: body/BP data flows to Fitbit (`colinist@gmail.com`) and Omron clouds; local Postgres mirror canonical; rotatable by deleting accounts.

EXCEPTIONS, not the rule: future smart-home additions get hard pushback; ask "worth adding given we've already accepted N?" (each addition makes the next harder to justify).

**Monitoring discipline: never exempted, including accepted exceptions.** Every LAN device monitored at network layer (substrate `architecture/06-cross-machine-systems.md` §6.1):
- **AdGuard DNS logging**: every query from every device (e.g. `ring.com` / `amazonaws.com`, `ecobee.com`).
- **ntopng on colinade**: flow-level device -> destination graphs.
- **Router (GT6) flow logging** where supported.
- **Falco + CrowdSec**: colinade host-level (catches colinade -> Amazon API calls when HA integrates Ring).

**HA integration:** Ring unofficial (e.g. `hassfeld/ringv2`); Gideon polls Amazon's Ring API; outbound calls visible in ntopng/AdGuard; no Ring data persisted in Gideon's databases. Ecobee official; cloud for initial pairing, mostly local after.

