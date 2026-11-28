# Gideon architecture — 1. Hardware inventory

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 1. Hardware inventory

### Purchased (in transit) — total ~$5,104

|Item|Cost|Where|Status|
|---|---|---|---|
|Gideon_AI — Minisforum AI X1 Pro-370 (64GB DDR5-5600 / 1TB NVMe, Ryzen AI 9 HX 370)|$1,509|store.minisforum.com|✅ Purchased|
|4× Seagate Exos X20 ST20000NM002C 20TB Manufacturer Recertified|$2,120|ServerPartDeals|✅ Purchased|
|coliNAS (UGREEN NASync DXP8800 Plus) 8-bay (i5-1235U, 8GB DDR5, dual 10GbE)|~$1,210|Amazon|✅ Purchased|
|goCoax MA2500D MoCA 2.5 2-pack (2.5GbE Ethernet)|~$145|Amazon|✅ Purchased|
|PPC/RiteAV MoCA PoE Filter (SNLP-1GCW)|$6.89|Amazon|✅ Purchased|
|RG-6 coax cable 3-pack|~$12|Amazon|✅ Purchased|
|Netgear MS305 5-port 2.5GbE unmanaged switch|~$100|Amazon|✅ Purchased|

### Already owned
- Gideon_Beast (NUC11 Beast Canyon) — specs in `reference/bom.md` §1
- ASUS ROG GT6 mesh — main router (fiber room) + GTC6 node (your room)
- AT&T fiber gateway — model TBD (likely BGW210, BGW320, or similar)
- APC Back-UPS Pro BR1500MS2 — 1500VA / 900W pure sine, USB shutdown signaling
- Bambu Lab printer — LAN-only / developer mode
- 12TB WD Elements (sealed, future cold spare candidate); 4× WD externals with 40TB+ media library
- Powered USB hubs (migration); Cat5e patch cables (enough for 2.5GbE at all planned runs)
- Plex Pass lifetime; Proton VPN Plus (active); thecol.in (Cloudflare DNS)

### Deferred (decide later, no immediate action)

|Item|Approx. cost|Trigger|
|---|---|---|
|2× TP-Link Kasa smart plugs|$30-40|Optional only (manual physical override); not a travel prerequisite, replaced by `lockdown.sh --hardlock` + trigger card (`architecture/07-data-governance-privacy.md` §7.5)|
|Kapton tape|$6|Only if shucking 12TB WD Elements as cold spare|
|5th Exos X20 (becomes 2nd parity)|$530|Locked: buy as the next drive after the 4 launch drives; deploy as 2nd parity in slot 8 (3+2) before any 4th data drive; 5+2 is reached at the 7th drive — see `architecture/04-colinas-stack.md` §4 Future expansion paths|
|coliNAS RAM upgrade 8GB → 64GB DDR5 SODIMM|$400-500+|Wait for DDR5 SODIMM prices to ease (AI-driven RAM crisis)|
|WD external disposition|$0|Post-migration: shuck and add to array vs keep as cold backup|
|DaVinci Resolve Studio license|$295 one-time|Only if regular video work — free covers ~95%|
|DrunkenSlug indexer invite|$15 donation|Passive wait; not blocking|

