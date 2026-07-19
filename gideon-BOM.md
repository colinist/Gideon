# Gideon — Bill of Materials & Identifiers

**Purpose:** single canonical reference for hardware identifiers, network addressing, user accounts, and physical mappings. Update as state changes. Companion to `thecolinsourceoftruth.md` (architecture) and `RESUME-2026-05-17.md` (build state).

**Last updated:** 2026-07-19 (folded in the May 21 Phase-5/BP patch set — Omron Evolv, smart-scale deferral, colinist@gmail.com Fitbit account, Fitbit/Omron/Nutritionix vendors; **Gideon_AI OS corrected Debian 12 → Debian 13 Trixie for HX 370 hardware support**)
**Update protocol:** when a value changes (IP reservation, MAC, hostname rename, drive swap, etc.), update the relevant row and bump the date.

---

## 1. Machines

| Role | Hostname | Model | CPU | RAM | Storage (system) | OS | Notes |
|---|---|---|---|---|---|---|---|
| Always-on backbone | `gideon-ai` (display: `Gideon_AI`) | Minisforum AI X1 Pro-370 | Ryzen AI 9 HX 370 (12C/24T, Zen 5) | 64GB DDR5-5600 | 1TB NVMe (3× M.2 slots) | Debian 13 (Trixie) + LUKS *(install pending Phase 1)* | **Delivered + smoke-tested 2026-05-14.** Order MS69014. Primary build surface from Phase 1 on. **OS = Trixie (kernel 6.12) not Bookworm — HX 370 / 890M / MediaTek WiFi 7 need it (2026-07-19). Install: `PHASE1-INSTALL-RUNBOOK.md` + `gideon-phase0-setup.sh`.** |
| On-demand GPU | `gideon-beast` (display: `Gideon_Beast`) | NUC11 Beast Canyon | i9-11900KB (8C/16T) | 64GB | Samsung 980 Pro 500GB (boot) + Kingston NV2 1TB (data/games) | Bazzite-GNOME-Nvidia *(reformat pending — currently running as `colinseum`)* | RTX 3080 10GB. At 192.168.50.70, MAC `1C:69:7A:D3:87:75`. Sunshine game-stream host. |
| Storage | `colinas` (display: `coliNAS`) | UGREEN DXP8800 Plus | i5-1235U | 8GB DDR5 (factory) | 119.2GB internal NVMe | UGOS Pro | 8-bay, 2× 10GbE. Hostname set to lowercase `colinas` (2026-05). UGOS doesn't provision `/home` — chdir error on login is a known quirk, ignore. |

**Hostname convention:** Tailscale-friendly lowercase (`gideon-ai`, `gideon-beast`, `colinas`); cased display names (`Gideon_AI` etc.) used in docs and conversation.

---

## 2. Drives (coliNAS)

**Slot convention (locked):** slots 1–6 reserved for data drives, slots 7–8 reserved for parity. Bottom = parity (visual mnemonic). Growth path: 5th drive → slot 4 (data); 6th → slot 8 (2nd parity → 5+2); 7th → slot 5 (data); 8th → slot 6 (data).

| Slot | Linux dev | Serial | Model | Capacity | Role | Status |
|---|---|---|---|---|---|---|
| 1 | `/dev/sda` | **ZXA0STS8** | Seagate Exos X20 ST20000NM002C-3X6103 (recert) | 20TB (18.2 TiB usable) | Data | **Burn-in complete** (extended SMART + badblocks clean, all defect counters zero) |
| 2 | `/dev/sdb` | **ZXA0LSEM** | Seagate Exos X20 ST20000NM002C-3X6103 (recert) | 20TB | Data | **Burn-in complete** |
| 3 | `/dev/sdc` | **ZXA0PVAZ** | Seagate Exos X20 ST20000NM002C-3X6103 (recert) | 20TB | Data | **Burn-in complete** |
| 4 | — | — | — | — | (empty — reserved data slot) | — |
| 5 | — | — | — | — | (empty — reserved data slot) | — |
| 6 | — | — | — | — | (empty — reserved data slot) | — |
| 7 | `/dev/sdd` | **ZXA0DJEL** | Seagate Exos X20 ST20000NM002C-3X6103 (recert) | 20TB | Parity (1st) | **Burn-in complete** |
| 8 | — | — | — | — | (empty — reserved for 2nd parity at 5+2) | — |

**Current array state:** 3 data + 1 parity (3+1). **Filesystem plan (locked):** mergerfs + SnapRAID 1-parity. UGOS native storage-pool wizard explicitly NOT used. Cleared for mergerfs + SnapRAID build.

**Pre-Gideon library on WD external drives:** 40TB+ across 4× WD Passports. Migration plan: rsync after pool deployment (Phase 2). WD disposition post-migration TBD (shuck vs cold backup). 12TB WD Elements (sealed) is a separate future cold-spare candidate.

---

## 3. Network

### IP plan (192.168.50.0/24, GT6 default subnet)

| Device | IP | Type | MAC | Notes |
|---|---|---|---|---|
| `colinas` | **192.168.50.100** | Reserved (DHCP) | `6C:1F:F7:A8:F2:29` | Reserved 2026-05-10. SSH: `ssh colinist@colinas.local` or `ssh colinist@192.168.50.100` |
| `gideon-beast` (currently `colinseum`) | **192.168.50.70** | MAC-IP binding | `1C:69:7A:D3:87:75` | Existing binding, reused after rename. GT6 currently shows as "EliteGroup Computer Systems" — verify on next look |
| Nvidia Shield | 192.168.50.10 | DHCP | `00:04:4B:B6:EB:07` | Moonlight client for Sunshine streaming |
| `gideon-ai` | TBD | Reserved (TBD) | TBD | Reserve when foundation install runs (Phase 1) |

### Pre-existing devices on home network (snapshot 2026-05-10)

Main subnet 192.168.50.0/24:

| Hostname / Label | IP | MAC | Notes |
|---|---|---|---|
| (unidentified, wired) | 192.168.50.5 | `3C:6D:66:B3:37:F8` | "Others" per GT6 — verify which device this is |
| Nvidia Shield | 192.168.50.10 | `00:04:4B:B6:EB:07` | Wired |
| Pixel-10-Pro-Fold | 192.168.50.12 | `12:2F:EA:7E:06:80` | Phone, 5GHz-1, MAC randomized (locally administered) |
| Mac | 192.168.50.23 | `96:62:43:20:10:3A` | MAC randomized (locally administered) |
| MacBookPro | 192.168.50.24 | `4E:15:D2:A8:60:40` | MAC randomized (locally administered) |
| android-dhcp-11 | 192.168.50.43 | `48:B0:2D:05:15:0D` | Wired Android device |
| Nest-Audio | 192.168.50.98 | `14:C1:4E:90:23:B6` | Google Chromecast/Nest, 5GHz-1 |
| Amazon (Echo?) | 192.168.50.159 | `40:B4:CD:12:94:AC` | 2.4GHz |
| Amazon (Echo?) | 192.168.50.205 | `F0:27:2D:62:E8:EC` | 2.4GHz |
| iPad | 192.168.50.238 | `A2:29:D3:95:40:F1` | MAC randomized (locally administered) |

Guest/IoT subnet 192.168.101.0/24 (isolation pattern — keep IoT off the main net):

| Hostname / Label | IP | MAC | Notes |
|---|---|---|---|
| Anker | 192.168.101.107 | `7C:E9:13:55:9A:39` | Allow Internet |
| Anker | 192.168.101.151 | `7C:E9:13:55:B0:23` | **Internet blocked** in GT6 |
| roborock-vacuum-a144 | 192.168.101.163 | `24:9E:7D:47:1D:93` | Roborock |

**Notes on locally administered MACs (Pixel, Mac, MacBookPro, iPad):** randomized per network. They won't be stable if the device toggles "Private Address" off/on or rejoins. MAC-IP binding may break on next rejoin — DHCP reservation by hostname or device fingerprint is more durable if GT6 supports it.

**Cleanup candidate:** verify what's at 192.168.50.5 — labeled "Others" with no friendly name. Could be a forgotten device.

### Network gear

| Component | Model | Role |
|---|---|---|
| ISP | AT&T fiber | IP Passthrough to GT6 WAN |
| Router (primary) | ASUS ROG GT6 | Mesh main + Proton VPN at router via VPN Fusion |
| Router (mesh) | ASUS GTC6 | Mesh node |
| Switch | Netgear MS305 5-port 2.5GbE | Aggregates Beast / NAS / desk |
| Backhaul | goCoax MA2500D MoCA 2.5 (2-pack) + PPC PoE filter | GT6 ↔ room switch |

### Domain

| Item | Value | Notes |
|---|---|---|
| Domain | `thecol.in` | Registered through Google Workspace fronting GoDaddy (awkward 2-layer). Cloudflare Registrar can't take `.in`. Migration to Porkbun/Namecheap is a post-build cleanup item (Phase 8). |
| DNS | Cloudflare | Primary |
| Email identity | `colin@thecol.in` | Identity perimeter — Vaultwarden passkeys + Authy TOTP, **no hardware key** (see §5 below and source-of-truth §7.5). |

---

## 4. User accounts

| Machine | Username | Role | Auth | Notes |
|---|---|---|---|---|
| `colinas` (UGOS Pro) | `colinist` | Admin | Password + SSH (key TBD) | Default `/home` not provisioned — UGOS quirk, ignore |
| `gideon-ai` (Debian) | TBD | Build-time + ongoing | TBD | Set during Phase 1 foundation install. Separate `claude` user (uid 1001) for the build kit per build-kit-playbook. |
| `gideon-beast` (Bazzite) | TBD | Steam + workloads | TBD | Set during Bazzite install |
| — (cloud account) | `colinist@gmail.com` | Personal Google — **Fitbit pairing only** (Workspace identity can't use Fitbit) | Authy TOTP | Single-purpose. No email use, no SSO. Recovery email = `colin@thecol.in`. Per biometrics playbook §2 / §B8.9. Audit quarterly per §7.11. |

Naming pattern: colin-prefixed namespace (`colin@thecol.in` email, `coliNAS`/`colinas` storage, `colinist` UGOS user, `colinseum` = Beast's pre-reformat name). `Gideon_*` for the homelab compute machines specifically. Note the two distinct `colinist` identities: the UGOS admin user and the single-purpose `colinist@gmail.com` Google account for Fitbit — same string, unrelated accounts.

---

## 5. Peripherals / accessories / smart home

| Item | Model | Role | Notes |
|---|---|---|---|
| UPS | APC Back-UPS Pro BR1500MS2 | Coordinated shutdown via apcupsd | 1500VA / 900W pure sine. USB to Gideon_AI. |
| **BP monitor** | **Omron Evolv** *(exact model + firmware TBD at first pairing)* | **Blood pressure capture → Omron Connect → Google Fit → Health Connect → Gideon_AI** | **Bluetooth pair to Pixel Fold. Phase 5. Data flows per biometrics playbook §B1.3 / §B9. S3 medical data — §7.3 governance.** |
| **Smart scale** | **Deferred — manual entry for now** | **Body composition (weight + body fat)** | **Phase 5. Manual weight entry via Health Connect until decision revisited. Candidates: Withings Body+, Renpho Elis, Eufy P3.** |
| 3D printer | Bambu Lab *(model TBD — X1C / P1S / A1?)* | LAN-only / developer mode | ha-bambulab + bambu-mcp + Bambu Studio (Flatpak). Phase 7. |

### Smart home devices (existing)

| Device | Model | Cloud dependency | Gideon integration | Phase | Notes |
|---|---|---|---|---|---|
| Ring | *TBD model + count* | Required (Amazon, no local API) | HA via cloud API; data NOT persisted in Gideon | 7 | §7.12 accepted cloud exception; ntopng monitors egress |
| Ecobee | *TBD model* | Cloud-pairing required; mostly local after | Official HA integration | 7 | §7.12 accepted cloud exception; cleaner local control than Ring |
| Pixel Watch | *TBD model (1 / 2 / 3?)* | **Fitbit (under colinist@gmail.com) + Google Fit (under colin@thecol.in)** | Phase 5 biometrics pipeline | 5 | **S2/S3 data per §7.1. Fitbit workaround per biometrics playbook §2.** Also bridges ntfy approvals over Wear OS (watch = tap-only, no S3 grants — §6.1). |
| Bambu printer | *TBD (see above row)* | LAN mode keeps local | ha-bambulab + bambu-mcp + Bambu Studio | 7 | Local mode locked |

**Still needed from Colin to complete this table:** Ring model(s) + count (doorbell only? indoor? outdoor? how many?), Ecobee model (Premium / Smart / regular?), Pixel Watch generation, Bambu printer model, **Omron Evolv model + firmware (captured at first pairing)**.

**FIDO2 hardware key: NONE — locked May 2026 per source-of-truth §15.** Identity perimeter uses Vaultwarden passkeys (for sites that support them) + Authy TOTP (for sites that don't) + email magic link as tertiary + Shamir 2-of-3 paper recovery bundle. Vaultwarden master is the single weakest link and is hardened accordingly (diceware passphrase, argon2id memory=512MB, never typed on the work laptop).

---

## 6. Vendor accounts (status)

| Service | Status | Signup phase | Notes |
|---|---|---|---|
| Domain (`thecol.in`) | ✅ Active | — | Pre-existing |
| Plex Pass lifetime | ✅ Active | — | Pre-existing |
| Steam library | ✅ Active | — | Pre-existing |
| Proton VPN Plus | ✅ Active | — | Pre-existing; router-level VPN Fusion |
| Newshosting | ⛔ Pending | Phase 1 | |
| NZBgeek | ⛔ Pending | Phase 1 | $20 lifetime |
| DrunkenSlug | ⛔ Pending invite | passive | Not blocking |
| Backblaze B2 | ⛔ Pending | Phase 1 | Restic primary |
| Hetzner Storage Box | ⛔ Pending | Phase 1 | Kopia parallel backup |
| Cloudflare Workers Paid | ⛔ Pending | Phase 1 | $5/mo |
| Anthropic API | ⛔ Pending | Phase 2 | AI brain — Reviewer + Tier B escalation |
| Notifiarr Patron | ⛔ Pending | Phase 1 | $3 one-time |
| Tailscale | ⛔ Pending | Phase 1 | |
| Last.fm | ⛔ Pending | Phase 2 | Music taste-signal feed |
| ntfy (self-hosted) | ⛔ Pending deploy | Phase 1 | Four topics: alerts / incidents / digest / approvals |
| Discord webhook | ⛔ Pending | Phase 1 | Fallback notification channel |
| healthchecks.io | ⛔ Pending | Phase 1 | Free tier, dead-man's-switch |
| **Fitbit (colinist@gmail.com)** | ⛔ Pending | Phase 5 | Personal Google account workaround; biometrics playbook §2 |
| **Omron Connect** | ⛔ Pending | Phase 5 | Required for Omron Evolv pairing; cloud sync to Google Fit |
| **Nutritionix (free tier)** | ⛔ Pending | Phase 5 | Chain-restaurant nutrition; API key in Vaultwarden + n8n. Free tier 200 req/day sufficient; upgrade only if exceeded. |

---

## 7. Software versions deployed (post-build, populate as services come up)

Currently empty — services not yet deployed. Populate per service after deployment:

| Service | Version | Image SHA | Deployed | Notes |
|---|---|---|---|---|
| *(empty until Phase 1+)* | | | | |

---

## 8. Open identifier questions

- `Gideon_AI` IP reservation: pick once NIC MAC is visible (Phase 1)
- `Gideon_Beast` IP reservation: confirm `1C:69:7A:D3:87:75` binding survives the Bazzite reformat + rename
- Ring model(s) + count, Ecobee model, Pixel Watch generation, Bambu printer model — needed to complete the §5 smart-home table
- **Omron Evolv exact model + firmware version** — capture at first pairing (Phase 5)
- **Doctor-confirmed BP thresholds** — replace default 140/90 in `bp_readings.flagged_high` generation if different (Phase 5)
- 5th drive serial: pending purchase decision (when adding 5th data drive → slot 4; the moment past 3 data drives, also buy the 2nd parity drive)
- Verify identity of the device at 192.168.50.5

---

*Living document. Update inline as identifiers solidify. Companion to `thecolinsourceoftruth.md` (architecture) and `RESUME-2026-05-17.md` (build state).*
