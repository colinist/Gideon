# Gideon architecture — 9. Cloudflare role (six functions, one account)

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 9. Cloudflare role (six functions, one account)

|Function|What it does|
|---|---|
|DNS|authoritative `thecol.in` zone (already configured)|
|Cloudflare Tunnel|Outbound-only egress from colinade; no inbound ports on GT6 (except 32400 for Plex)|
|Cloudflare Access (Zero Trust free tier)|SSO + TOTP/FIDO2 gate in front of every `*.thecol.in` service for work laptop|
|Cloudflare Workers|Hosts MCP gateway + ~40+ custom MCP wrappers (Tier 2 Workers inventory) + scope-grant helper|
|Cloudflare Workers Bouncer (Crowdsec)|IP reputation drops at edge before Access OAuth|
|Anthropic's official Cloudflare MCP|Claude manages CF resources directly|

**Account-level decisions (locked):**

- Team domain `thecol` → Access login `thecol.cloudflareaccess.com`
- Login: One-Time PIN to email + Google or GitHub backup IdP + **Vaultwarden passkey (FIDO2/WebAuthn) as strong second factor, Authy TOTP where passkeys unsupported** (`architecture/07-data-governance-privacy.md` §7.5; no hardware key)
- Tunnel name: `thecol-in-tunnel` (locked)
- Workers Paid ($5/mo) implicitly required: free tier caps 100k requests/day, exceeded by Crowdsec bouncer + 40+ MCPs

-----

## 10. Subdomain map and access policy

~45 subdomains under `*.thecol.in`; three exposure tiers + sensitive-scope tier (canonical here).

### Public (no Access gate, app handles its own auth)

- `request.thecol.in` → Overseerr (friends/family requests)
- `plex-status.thecol.in` -> Uptime Kuma public read-only status page via Cloudflare Tunnel (`architecture/06-cross-machine-systems.md` §6.2); no auth, no write capability

### Cloudflare Access — base scope (you only, Vaultwarden passkey OR Authy TOTP per `architecture/07-data-governance-privacy.md` §7.5)

|Category|Subdomains|
|---|---|
|Productivity|`notes`, `recipes` (Mealie), `karakeep` (replaces links/read/archive), `rss` (Miniflux), `cloud` (Seafile), `paperless`, `books` (Calibre), `kavita`, `caldav` (Radicale), `firefly` (`architecture/06-cross-machine-systems.md` §6.4)|
|Smart home / AI|`home` (HA), `ai` (Open WebUI), `langfuse` (LLM observability)|
|Observability|`status` (Uptime Kuma admin UI), Beszel + Scrutiny dashboards, `metabase`, `pdf` (Stirling-PDF; Access placement assumed); `decisions` deferred, not built|
|*arr UIs|`sonarr`, `radarr`, `radarr-4k`, `lidarr`, `bazarr`, `bazarr-4k`, `prowlarr`, `mylar3`, `tautulli`, `sab`, `qbit`, `tdarr`|
|Infra|`n8n`, `desktop` (KasmVNC), `adguard`, `git` (Forgejo)|
|Tunnel, app's own auth on client paths|`vault` (Vaultwarden) and `ntfy`, so the phone reaches them at work, where Tailscale is not allowed (owner, 2026-11-28; the original design put both behind Access). Access cannot sit in front of their apps: it redirects non-browser clients (Bitwarden apps, ntfy phone/Wear apps, curl senders), and Access login itself uses a Vaultwarden passkey. So: Access in front of the browser admin paths (Vaultwarden `/admin`, ntfy web UI); an Access bypass on the client API paths, where the app's own auth is the gate (Vaultwarden master password + 2FA, `architecture/07-data-governance-privacy.md` §7.5; ntfy access tokens with a deny-all default ACL). On-box senders (n8n, build kit, Falco) call ntfy at its internal address. Exact path split to confirm (`architecture/15-open-questions.md` §15)|
|Tunnel, AckTalk (planned)|An AckTalk subdomain (name TBD) → the AckTalk server on colinade, for the phone at work (AckTalk's steps 4-5). Access bypass on the app's client paths, with AckTalk's own signed device keys as the gate; Access stays in front of any admin web pages; the Crowdsec edge bouncer still applies (decided 2026-11-28, owner deferred: "stability and responsiveness is imperetive": no Access session to expire under long-lived connections, no token in the app to rotate). AckTalk accepted; its sign-in is then internet-facing, and AckTalk's step-4 security review attacks it as such without counting on Cloudflare|
|Tunnel, not Access-gated|`remote` (RustDesk rendezvous via CF Tunnel, `architecture/08-system-health-power-observability.md` §8 remote layer; Access would gate that protocol; Access/no-Access choice to be confirmed by Colin)|

### Cloudflare Access — sensitive scope required (`architecture/07-data-governance-privacy.md` §7.3)

|Subdomain|Required scope|Notes|
|---|---|---|
|`mcp-receipts.thecol.in`|`receipts:read`|Receipt + transaction MCP wrapper|
|`mcp-firefly.thecol.in`|`firefly:read` / `firefly:write` (+ `architecture/07-data-governance-privacy.md` §7.10 per-call grant)|Firefly III MCP wrapper (`architecture/06-cross-machine-systems.md` §6.4)|
|`exports.thecol.in`|base Access + `architecture/07-data-governance-privacy.md` §7.10 per-call grant|n8n XLSX/CSV export webhook (`pipelines/receipts.md`)|
|`mcp-messages.thecol.in`|`messages:read`|Messaging MCP wrapper|
|`mcp-biometrics.thecol.in`|`biometrics:read` (+ `medical:read`)|Health/fitness + BP/medication + nutrition (`architecture/06-cross-machine-systems.md` §6.6); medical/BP tools need `medical:read` + `architecture/07-data-governance-privacy.md` §7.10 per-call grant|
|`chat.thecol.in`|Tailnet-only (no CF)|Synapse Element web; never via CF|
|`scope-grant.thecol.in`|Tailnet-only (no CF)|Issues short-lived scope upgrades|
|`lockdown.thecol.in`|One-time HMAC code (no CF Access)|Public Worker sets `LOCKDOWN_KV` key `lockdown` = `1`; HMAC code IS the auth; printed travel cards (`architecture/07-data-governance-privacy.md` §7.5)|
|`approve.thecol.in`|One-time HMAC token (no CF Access)|Public Worker, ntfy approve/reject/escalate callbacks (`build/orchestration.md`); tokens expire after 24h or first use|
|`mcp-calendar.thecol.in` (future)|`calendar:read`|Radicale-backed|
|`mcp-media-history.thecol.in` (future)|`media_history:read`|Tautulli/Plex history|
|`biometrics.thecol.in`|base Access (optional tile, `pipelines/biometrics.md`)|optional, not built|

### Cloudflare Access — service tokens (machine-to-machine, for Claude on work laptop)

`mcp-*.thecol.in` non-sensitive wrappers: own Workers subdomain, gated by service token (`CF-Access-Client-Id` / `CF-Access-Client-Secret` headers). Sensitive wrappers NOT in this set.

### Explicitly NOT on Cloudflare

- **Plex** — CF free-tier ToS (Cloudflare's own terms, section 2.8) forbids proxied video; Tailscale-only for you; roommate traveling uses native remote access (`plex.tv`, port 32400 forward)
- **Bambu printer touchscreen, SSH, NFS, raw Docker socket** — Tailscale only
- **Synapse `chat.thecol.in`**, **`scope-grant.thecol.in`** — Tailscale-only A record (proxy OFF)
- **`syncthing.thecol.in`** — Tailscale-only (own crypto; CF proxy adds nothing)

