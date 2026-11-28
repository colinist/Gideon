# Gideon architecture — 4. Software stack — coliNAS (UGREEN DXP8800 Plus)

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 4. Software stack — coliNAS (UGREEN DXP8800 Plus)

- **Hardware:** i5-1235U (10C/12T), 8GB DDR5 stock, 128GB internal SSD (OS), 8 SATA bays + 2 M.2 NVMe, dual 10GbE, dual TBT4. IDs/serials/slots: `reference/bom.md` §2.
- **Drives at launch:** 4× Seagate Exos X20 20TB Manufacturer Recertified; 60TB usable, 1-parity SnapRAID (4 bays empty).
- **Role:** storage backbone; NFS source for colinade + Gideon_Beast; light Docker only.

### Operating system

- UGOS Pro (Debian-based). Stay on UGOS; TrueNAS Scale only if UGOS proves limiting (preserves drives, reformat boot SSD only).
- Auto Power On after AC restore: enabled (default off; Control Panel → System → Power).
- SSH key auth, root login disabled. Address 192.168.50.100 via GT6 DHCP reservation (BOM `reference/bom.md` §3, IP plan); one 10GbE port in use linking at 2.5GbE through the MS305; second port unused. Tailscale (UGOS app store or Docker fallback). TRIM weekly via `fstrim.timer`.
- Used: file manager, SSH, Docker. Disabled: UGOS BitTorrent (qBit on colinade), UGOS photo app (Immich on colinade if deployed).

### Pre-deployment burn-in (mandatory before trusting drives)

- `badblocks -wsv` on all 4 drives in parallel, 4-6 days; Linux machine with drives attached directly (fastest) or UGOS via SSH.
- Reallocated/pending sectors or read errors -> RMA before adding to array. Record baseline SMART per drive.
- Done — results in `reference/bom.md` §2.

### Storage architecture

- Slots 1-3 (60TB raw): mergerfs pool, ext4 each. Slot 7 (20TB, /dev/sdd): SnapRAID parity, ext4; slot 4 is an empty reserved data slot (`reference/bom.md` §2). System SSD (128GB): UGOS + Docker volumes.
- M.2 NVMe ×2 (empty): future cache pool for Plex metadata + transcode buffer (deferred until pain).
- ext4 everywhere (SnapRAID compat; no CoW needed).

**mergerfs:**

- `/mnt/disk1`, `/mnt/disk2`, `/mnt/disk3` pooled at `/mnt/storage`; `category.create=mfs`; `func.getattr=newest`.
- NFS: `cache.files=partial`, `nfsopenhack=git`, `inodecalc=path-hash` (required for *arr hardlinks over NFS).
- Drop caches periodically via cron (stale handles). Hardlinks work across pool (critical for *arr atomic moves).

**SnapRAID:**

- `/etc/snapraid.conf`; the slot-7 parity drive protects the slot 1-3 data drives.
- `snapraid-aio-script` (or `snapraid-runner`): nightly `snapraid sync`; weekly `snapraid scrub` (8% of array/run = full ~12 weeks).
- Pre-sync abort if >500 deletions or >5000 changes (ransomware/accident guard).
- Email/ntfy on completion + errors. Content files mirrored to multiple drives.

**Directory structure under `/mnt/storage`:**

```
/mnt/storage/
├── media/
│   ├── movies/
│   ├── tv/
│   ├── music/
│   ├── comics/
│   ├── books/
│   ├── audiobooks/
│   └── youtube/
├── downloads/
│   ├── incomplete/
│   └── complete/
├── backups/
│   ├── nas-snapshots/
│   └── docker-volumes/
└── seafile-data/
```

⚠️ `downloads/` and `media/` MUST be on the same filesystem (the mergerfs pool) for *arr hardlink moves; splitting breaks hardlinks and doubles storage.

### Disk health monitoring

- `smartctl` on UGOS -> Scrutiny agent -> Scrutiny server on colinade.
- SMART short test nightly per drive (5 min); long monthly per drive (~24h, array idle).
- Tier 1 alerts: reallocated sectors, pending sectors, uncorrectable errors, temperature >50°C, current pending sector count change.

### NFS exports

- `/mnt/storage/media` -> colinade + Gideon_Beast (same mount paths). `/mnt/storage/downloads`, `/mnt/storage/backups` -> colinade only. `/mnt/storage/seafile-data` -> colinade only (Seafile container reads it). `/mnt/storage/nutrition` (read-only) -> colinade only (OpenFoodFacts/USDA mirrors, `architecture/06-cross-machine-systems.md` §6.6).
- Client mount options: `nfsvers=4.2, hard, intr, rsize=1048576, wsize=1048576, _netdev, x-systemd.automount, x-systemd.idle-timeout=600`
- User mapping: `anonuid=1000, anongid=1000` to match *arr PUID/PGID, OR NFSv4 idmapping on both ends.
- `/etc/exports`: `no_subtree_check, async`.

### Media folder layout (locked May 2026)

```
/mnt/storage/media/
├── Movies/                    ← 1080p, shared library (friends/family see this)
│   └── Inception (2010)/
│       └── Inception (2010) - 1080p.mkv
├── Movies-4K/                 ← 4K HDR/Atmos, Colin's account only
│   └── Inception (2010)/
│       └── Inception (2010) - 2160p.mkv
├── TV/                        ← unified at 1080p (no 4K TV library)
│   └── Severance (2022)/
│       └── Season 01/
├── Music/
├── Comics/
├── Books/
└── YouTube/                   ← Tube Archivist
```

- SABnzbd/qBit complete to `/mnt/storage/downloads/`; *arr hardlinks (not moves) into `/mnt/storage/media/[Movies|Movies-4K|TV]/`. Radarr and Radarr-4K must use the same downloads volume.
- Movies and Movies-4K can coexist for same title (separate folders, separate Plex libraries).

### What runs locally on coliNAS (Plex DB exception)

**Critical:** Plex database lives on colinade local NVMe, NOT NFS (poor performance, corruption-prone); only media files on coliNAS via NFS. Same for Sonarr/Radarr/Jellyfin databases: DBs on local NVMe, content on NFS.

### Light Docker services on coliNAS

- Beszel agent -> Beszel server; Scrutiny agent -> Scrutiny server; Alloy -> Loki (syslog + Docker logs); all on colinade.
- No heavy services (M.2 slots for hot caches). Phase 5 exception: OpenFoodFacts + USDA nutrition-DB mirrors (~42GB) on coliNAS, served over NFS (data files only) — see `architecture/06-cross-machine-systems.md` §6.6.

### Existing media library migration (Phase 2)

~40TB+ across 4 WD externals; biggest wall-clock task. Why migrate: re-downloading 40TB+ would take weeks and burn indexer hits + Usenet retention.

1. Powered USB hub on colinade (already owned); plug WD externals in one at a time.
2. `rsync -avh --progress --info=progress2 /mnt/wd-external-N/ /mnt/storage/media/[appropriate-folder]/`
3. Per drive: `find /mnt/storage/media/[folder] -type f | wc -l` to verify count; spot-check 10-20 files.
4. Do NOT reformat the WD externals; keep as offline cold backup.
5. Repeat for all 4 (~2-3 days background rsync per drive at USB 3.0).
6. After full migration: initial `snapraid sync`, then first `snapraid scrub`.

**Post-migration disposition (deferred; decide post-build based on comfort with parity-only protection):** A keep externals labeled in a drawer as cold backup; B shuck sealed 12TB WD Elements as the next data drive (after the 2nd parity is in) (needs Kapton tape for 3.3V pin issue); C shuck multiple externals as extra data drives (big capacity boost, loses cold backup).

### Local snapshots

- rsnapshot to `/mnt/storage/backups/nas-snapshots/`: `/mnt/storage/seafile-data` (daily, weekly, monthly); `/mnt/storage/backups/docker-volumes` (daily); UGOS system config (weekly).
- coliNAS is NOT a backup (primary storage with parity). Offsite backups go to B2 from colinade.

### Power management

- APC UPS USB cable goes to colinade (coliNAS gets no USB); apcupsd on colinade monitors battery.
- At ~20% battery, apcupsd on colinade:
  1. Sends SSH command to coliNAS: `sudo shutdown -h +1 "UPS low battery"`
  1. Waits 90 seconds for coliNAS to flush + shutdown
  1. Initiates clean shutdown of colinade itself
- UPS plan nodes now also include Gideon_AI (`architecture/03b-gideon-ai-stack.md` §3b, up to 120 W) and the Mac mini (planned, `architecture/03c-software-factory.md` §3c). Their shutdown position is PROPOSED (Gideon_AI and Mac mini first), not yet adopted (`architecture/08-system-health-power-observability.md` §8; `architecture/15-open-questions.md` §15).
- Auto-power-on after AC restore enabled on both.
- Runtime estimate: open question; no figure claimed until recomputed with Gideon_AI (up to 120 W) and the Mac mini (`architecture/08-system-health-power-observability.md` §8; `architecture/15-open-questions.md` §15).

### Future expansion paths

|Expansion|When to add|Notes|
|---|---|---|
|**5th drive as 2nd parity** (2-parity SnapRAID)|Next drive purchased (before any 4th data drive)|**Locked trajectory: 3+1 → 3+2 (5th drive) → 5+2 (7th drive) → 6+2 (8th drive, final).** Trigger on capacity OR confidence, whichever first|
|Drives 6-8 (more 20TB Exos)|When >85% full on 5-drive array|Final: 6 data + 2 parity = 120TB usable, survives 2 simultaneous failures|
|M.2 NVMe SSD cache pool|When Plex metadata thrashing or transcode buffer grows|Move `Cache/PhotoTranscoder` and `Media/localhost/*` first|
|RAM upgrade 8GB → 64GB SODIMM|When DDR5 SODIMM prices ease (AI-driven RAM crisis)||
|10GbE network upgrade|When colinade + Gideon_Beast both have 10GbE NICs and a 10GbE switch is justified|Gideon_AI (M5 Max) already has dual 10GbE but links at LAN speed (2.5GbE) until the switch upgrade|
|TrueNAS Scale migration|Only if UGOS proves limiting; preserves drives, reformat boot SSD||

**URE math:** Exos X20 spec 1 URE per 10^15 bits; 20TB drive read = 1.6×10^14 bits = ~14% URE probability per drive. 1-parity rebuild reading 3 surviving data drives = ~36% chance of ≥1 URE (file-level loss with SnapRAID, not whole-array). 2-parity recovers it from the second parity stripe. **2-parity is the locked target before the 4th data drive.**

