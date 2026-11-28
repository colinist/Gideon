# Gideon architecture — 8. Health stack

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 8. Health stack

### Auto-power-on after AC restore

|Device|Setting|Where to configure|
|---|---|---|
|Gideon_AI|Power On after AC|BIOS → Advanced → ACPI / Power → Restore on AC Power Loss → Power On (see `build/phase1-install-runbook.md` §3; labels vary by BIOS version)|
|coliNAS|Auto Power On|UGOS → Control Panel → System → Power|
|Gideon_Beast|Power On after AC|BIOS → Power → After Power Failure → Power On|
|GT6 router|Always on (default)|No config|
|AT&T gateway|Always on (default)|No config|
|Bambu printer|(Don't auto-resume)|Printer-specific; not desired|

WoL enabled on Gideon_AI, Gideon_Beast, coliNAS.

### UPS coordination

- APC Back-UPS Pro BR1500MS2 — 1500VA / 900W pure sine wave; USB to Gideon_AI, apcupsd monitors battery state
- Shutdown at ~20% battery (coliNAS via SSH); runtime ~150W average load: 40-60 min before trigger. See `architecture/04-colinas-stack.md` §4 (Power management).
- **Battery-backed:** Gideon_AI (priority 1, clean shutdown); coliNAS (priority 1, array integrity); GT6 router (keeps the LAN path to Gideon_AI's Tailscale subnet router alive); AT&T gateway (else network dies); GTC6 mesh node (in-room network)
- **Surge-only:** Netgear switch (battery if outlets allow); MoCA adapter; Bambu printer (paused print fine to abort/resume)
- **NOT on UPS:** Gideon_Beast (sleeps when idle)

### Observability stack

```
[Beszel agents on coliNAS + Gideon_Beast] ─┐
                              ├─→ Beszel server (Gideon_AI) ─→ Web UI on Homepage
[Uptime Kuma probes per architecture/07-data-governance-privacy.md §7.9] ─→ ntfy three-tier ─→ phone (+ Discord fallback, non-S2/S3 only)
                              ─→ mcp_audit on probe state change
                              ─→ daily 0700 heartbeat (silence detector)
[Scrutiny agents on coliNAS+Gideon_Beast] ─┤
[Alloy on all 3] ────┴─→ Loki (Gideon_AI) ─→ repair agent context
[Docker logs] ──────────────────→ Dozzle (Gideon_AI) web UI
[n8n workflow runs] ────────────→ Obsidian Self-Healing Log + ntfy daily summary 7am
[Retention purges] ─────────────→ retention_audit table + ntfy weekly digest
[MCP audit] ────────────────────→ mcp_audit table + Metabase dashboard
```

### Remote troubleshooting layer

- **Personal phone (Tailscale):** full home network incl. subnet-routed LAN-only devices (Bambu, coliNAS admin); sensitive scopes auto-granted
- **Hotel travel (TBD):** confirm GL.iNet / Google TV / Tailscale config
- **Work laptop (no install permissions):** Cloudflare Tunnel + Access on `*.thecol.in`, SSO via email magic link or Google; **sensitive scopes default-denied per `architecture/07-data-governance-privacy.md` §7.3**
- **Roommate:** LAN-only at home (Plex, Jellyfin); traveling: Plex native remote access, direct (port 32400)
- **Out-of-band fallback (optional, deprioritized):** TP-Link Kasa smart plugs on Gideon_AI + coliNAS power inputs for hard power-cycle when SSH unreachable; manual physical override only; pre-travel kill switch is `lockdown.sh --hardlock` + trigger card (`architecture/07-data-governance-privacy.md` §7.5)

### Self-healing layer (covered in `architecture/06-cross-machine-systems.md` §6 above)

### Backup layer

```
Critical configs (Vaultwarden, HA, Obsidian, Paperless, Seafile, n8n, AdGuard)
    ├─→ Local Restic repo on coliNAS (rsnapshot covers coliNAS-resident data only, architecture/04-colinas-stack.md §4)
    └─→ Encrypted offsite to Backblaze B2 (Restic + autorestic)

Postgres dumps (receipts, messages, biometrics, bp_readings, medication_log, food_log, Firefly)
    ├─→ Local Restic repo on coliNAS
    └─→ Encrypted offsite to Backblaze B2

Synapse + mautrix data + voice-note files (per messaging playbook)
    ├─→ Local Restic repo on coliNAS
    └─→ Encrypted offsite to Backblaze B2

Media library (Movies/TV/Music/Comics/Books)
    └─→ Parity protection only (SnapRAID on coliNAS)
        (NOT backed up offsite — replaceable, too large)

Nutrition-DB mirrors (OpenFoodFacts / USDA on coliNAS)
    └─→ NOT backed up offsite — re-downloadable from upstream

WD externals (existing media library)
    └─→ Migrate to coliNAS via rsync; keep externals as cold backup post-migration
```

### Power loss recovery sequence

1. Power restored; all devices auto-boot (BIOS/firmware setting)
1. GT6 + AT&T gateway up first (~1 min)
1. coliNAS boots, mounts drives, exports NFS (~2 min)
1. Gideon_AI boots, Docker starts, NFS mounts attach, containers start (~3-5 min)
1. Gideon_Beast stays asleep unless WoL'd (manual or automated)
1. Total ~6-8 minutes; Uptime Kuma sends "service restored"

