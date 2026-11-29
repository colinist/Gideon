# Gideon architecture — 11. How everything communicates (data flow diagrams)

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 11. How everything communicates (data flow diagrams)

### Service request flow (you, on phone, anywhere Tailscale is allowed)

Not at work, where the phone may not use Tailscale on any network: see `architecture/02-network.md` §2 (Reaching Gideon from outside the home).

```
You open Sonarr on your phone (in a hotel)
        ↓
Phone → Tailscale → colinade (subnet router exposes LAN)
        ↓
Caddy on colinade → Sonarr container
        ↓
Sonarr → Prowlarr (indexers) → SABnzbd
        ↓
SABnzbd downloads to /mnt/storage/downloads (NFS to coliNAS)
        ↓
*arr hardlinks completed file to /mnt/storage/media (same filesystem on coliNAS)
        ↓
Plex sees new media (scheduled scan) → Watchstate syncs to Jellyfin
        ↓
Notifiarr fires webhook → ntfy → phone notification "TV episode added"
```

### Plex remote streaming flow (you OR roommate, traveling)

```
Plex app on phone/TV/browser
        ↓
plex.tv tells app: server is at <plex-origin-host>:32400 (DNS-only, hostname pending Colin decision)
        ↓
Direct connection to GT6 → port 32400 forwarded → colinade Plex
        ↓
Plex serves direct (or transcodes via colinade's Radeon 890M VAAPI if needed)
        ↓
Stream returns over WAN to client
        ↓
(Bypasses Cloudflare entirely — locked decision per CF ToS (Cloudflare's own terms, section 2.8))
```

### Work laptop flow (no installs allowed beyond Claude Desktop/Code)

One approved exception: AckTalk's agent program (`architecture/02-network.md` §2).

```
Browser on work laptop → sonarr.thecol.in
        ↓
Cloudflare DNS → Cloudflare edge
        ↓
Crowdsec bouncer drops bad IPs at edge
        ↓
Cloudflare Access checks SSO (email magic link / Google OAuth + FIDO2)
        ↓
Cloudflare Tunnel egresses to cloudflared on colinade
        ↓
Caddy on colinade → Sonarr container
        ↓
Response back through tunnel
```

### MCP / Claude Desktop flow (non-sensitive)

```
Claude Desktop on Mac/work laptop wants to query Sonarr
        ↓
Tool call hits mcp-arr.thecol.in (Cloudflare Worker)
        ↓
Worker authenticated via service token in CF-Access-Client-Id header
        ↓
Worker calls Sonarr API on colinade (over Cloudflare Tunnel back to homelab)
        ↓
Response returned to Claude Desktop, surfaced in chat
        ↓
LiteLLM routes — S4 data, cloud-eligible
```

### MCP flow (sensitive — receipts/messages/biometrics, on personal device)

```
Claude Desktop on personal Mac (Tailnet member) queries "what did I spend on groceries?"
        ↓
Tool call hits mcp-receipts.thecol.in (Cloudflare Worker)
        ↓
Worker validates JWT: receipts:read scope present (auto-granted via Tailnet)
        ↓
Worker calls Postgres on colinade, returns rows + x-data-class: S3 header
        ↓
LiteLLM router (colinade): S3 detected → pin conversation to local Qwen 3.8 Flash on Gideon_AI (if Gideon_AI is unreachable: fail closed, queue or error, never cloud)
        ↓
Response returned via local model — slower, less polished, but row content stayed local
        ↓
Audit log written to mcp_audit table
```

### MCP flow (sensitive — work laptop attempting access)

```
Browser on work laptop → mcp-receipts.thecol.in
        ↓
Cloudflare Access checks SSO → auth OK, base scope granted
        ↓
Worker validates JWT: receipts:read scope NOT present
        ↓
Worker returns 403 "receipts:read scope required"
        ↓
User sees "scope required" — to actually run this query they'd need to hit
scope-grant.thecol.in from a Tailnet device first (i.e. their phone)
```

### Self-healing flow (everything autonomous)

```
Sonarr health check fails (Autoheal sees unhealthy status)
        ↓
Autoheal restarts Sonarr container (Layer 1, no LLM)
        ↓
If restart didn't help, Uptime Kuma probe fails 3x in 5 min
        ↓
Uptime Kuma webhook → n8n
        ↓
n8n checks: cost cap OK? cooldown OK? alert storm OK? lockdown flag clear? → proceed
        ↓
n8n calls Fixer (Qwen 3.8 Flash, local on Gideon_AI) with alert + Sonarr logs + past notes
        ↓
Fixer: "DB lock detected. Allowlist action: stop container, remove lock file, restart"
        ↓
n8n calls Reviewer (Claude Haiku via API — S4 data, cloud-eligible)
        ↓
Reviewer: "Approve. Action is in Tier A allowlist, similar pattern fixed Sonarr 3 days ago"
        ↓
n8n executes via mcp-docker (socket-proxy with EXEC=0 still allows stop/start)
        ↓
Wait 5 min → Uptime Kuma probe → success → write Obsidian note → done
        ↓
ntfy `gideon-incidents` (silent): "Sonarr auto-fixed (DB lock cleared). 0.003 USD spent" (failed verify or exhausted retry escalates to `gideon-alerts` Tier 2)
```

### Lockdown flow (panic button per `architecture/07-data-governance-privacy.md` §7.5)

```
You hit ~/homelab/scripts/lockdown.sh from any Tailnet device
        ↓
Script sets ~/homelab/.lockdown flag file
        ↓
Every MCP wrapper next request → checks flag → returns 503
        ↓
Script revokes all CF Access sessions via API
        ↓
Script pauses LiteLLM, n8n, Synapse, mautrix bridges
        ↓
Tier 1 ntfy alert sent to phone (+ Discord fallback)
        ↓
Event logged to mcp_audit + Obsidian Self-Healing Log
        ↓
System frozen. Manual recovery only.
```

