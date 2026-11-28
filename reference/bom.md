# Gideon — Bill of Materials & Identifiers

**Purpose:** single canonical reference for hardware identifiers, network addressing, user accounts, and physical mappings. Companion to `architecture/` (architecture; build state in its header Status line).

**Last updated:** 2026-11-28 (owner decisions: Gideon_AI = BOSGAME M5 MAX; Minisforum renamed colinade; Phase 1 in progress)
**Update protocol:** when a value changes (IP reservation, MAC, hostname rename, drive swap, etc.), update the relevant row and bump the date.

---

## 1. Machines

| Role | Hostname | Model | CPU | RAM | Storage (system) | OS | Notes |
|---|---|---|---|---|---|---|---|
| Services backbone (always-on) | `colinade` (display: `colinade`) | Minisforum AI X1 Pro-370 | Ryzen AI 9 HX 370 (12C/24T, Zen 5) | 64GB DDR5-5600 | 1TB NVMe (3× M.2 slots) | Debian 13 (Trixie) + LUKS *(installed; Phase 1 in progress)* | **Delivered + smoke-tested 2026-05-14.** Order MS69014. Formerly called Gideon_AI (owner decision 2026-11-28); hardware and identifiers unchanged. Hosts everything that is not model inference (Docker, Caddy, n8n, Postgres, HA, Plex + *arr, Vaultwarden, ntfy, LiteLLM, Open WebUI, mem0, MCPs, monitoring, backups). Primary build surface from Phase 1. **Done 2026-11-28:** `gideon-phase0-setup.sh` run, Tailscale joined, key-only SSH working, build kit installed (`install-claude-build-kit.sh`). **Pending: rename host `gideon-ai` -> `colinade` (OS hostname + Tailscale machine name) BEFORE the M5 Max joins as `gideon-ai`.** **Trixie (kernel 6.12) not Bookworm: HX 370 / 890M / MediaTek WiFi 7 need it (2026-07-19).** Install: `build/phase1-install-runbook.md` + `gideon-phase0-setup.sh` (both describe colinade). |
| AI brain (all model inference) | `gideon-ai` (display: `Gideon_AI`) | BOSGAME M5 MAX | AMD Ryzen AI Max+ PRO 495 (16C/32T, up to 5.2 GHz), Radeon 8065S iGPU, 131 TOPS CPU+NPU+GPU | 192GB LPDDR5 soldered unified (up to 160GB allocatable to GPU) | 2TB PCIe 4.0 SSD + 1 free M.2 2280 PCIe 4.0 slot | TBD (open question; Debian 13 Trixie would match the fleet, verify kernel/ROCm support for Strix-Halo-class unified-memory GPU allocation first). Ships with Windows 11 or Ubuntu | **Pre-ordered, not shipped.** Pre-order list price US$6,199 (confirm amount actually paid). Ship date TBD (sources range Nov 2026 to early 2027). Serial/MAC/IP TBD. Dual RTL8127 10GbE RJ45, Wi-Fi 7, BT 5.4, 2× USB4 40Gbps, DP 2.1, HDMI 2.1, OCuLink PCIe 4.0 x4. Switchable 120 / 85 / 55 W profiles; 1-year warranty. Runs Qwen 3.8 Flash, VLM, Whisper-large-v3, bge-m3, any heavy local model (`architecture/03b-gideon-ai-stack.md` §3b). Install runbook not written. **Verify against the order confirmation: power ceiling (120 vs 125 W), memory type (LPDDR5 vs LPDDR5X), ship date.** |
| Gaming / streaming + Tdarr node | `gideon-beast` (display: `Gideon_Beast`) | NUC11 Beast Canyon | i9-11900KB (8C/16T) | 64GB | Samsung 980 Pro 500GB (boot) + Kingston NV2 1TB (data/games) | Bazzite-GNOME-Nvidia *(reformat pending; currently running as `colinseum`)* | RTX 3080 10GB. At 192.168.50.70, MAC `1C:69:7A:D3:87:75`. Sunshine game-stream host (Moonlight). Gaming/streaming + Tdarr transcoding node only; no AI inference duties (owner decision 2026-11-28). |
| Software factory (planned) | TBD (Mac mini; name TBD) | Apple Mac mini (M4) | M4 | TBD | TBD | macOS | **Planned purchase, spec TBD.** Runs Inkling 2 (or equivalent local coding model) as Gideon_AI's engineering assistant. Code, configs and S4 data only, never S1-S3. Gemini allowed for software development on this machine only; not part of the Gideon build and stays cut from all Gideon data routing. See `architecture/03c-software-factory.md` §3c. |
| Storage | `colinas` (display: `coliNAS`) | UGREEN DXP8800 Plus | i5-1235U | 8GB DDR5 (factory) | 128GB nominal (≈119.2GiB) internal NVMe | UGOS Pro | 8-bay, 2× 10GbE. Hostname lowercase `colinas` (2026-05). UGOS doesn't provision `/home`; chdir error on login is a known quirk, ignore. |

**Hostname convention:** Tailscale-friendly lowercase (`gideon-ai` = M5 Max, `colinade`, `gideon-beast`, `colinas`, Mac mini TBD); cased display names (`Gideon_AI` etc.) used in docs and conversation.

---

## 2. Drives (coliNAS)

**Slot convention (locked):** slots 1–6 reserved for data drives, slots 7–8 reserved for parity. Bottom = parity (visual mnemonic). Growth path (matches `architecture/04-colinas-stack.md` §4): 5th drive → slot 8 (2nd parity, 3+2); 6th → slot 4 (data, 4+2); 7th → slot 5 (data, 5+2); 8th → slot 6 (data, 6+2 final).

| Slot | Linux dev | Serial | Model | Capacity | Role | Status |
|---|---|---|---|---|---|---|
| 1 | `/dev/sda` | **ZXA0STS8** | Seagate Exos X20 ST20000NM002C-3X6103 (recert) | 20TB (18.2 TiB usable) | Data | **Burn-in complete** (extended SMART + badblocks clean, all defect counters zero) |
| 2 | `/dev/sdb` | **ZXA0LSEM** | Seagate Exos X20 ST20000NM002C-3X6103 (recert) | 20TB | Data | **Burn-in complete** |
| 3 | `/dev/sdc` | **ZXA0PVAZ** | Seagate Exos X20 ST20000NM002C-3X6103 (recert) | 20TB | Data | **Burn-in complete** |
| 4 | — | — | — | — | (empty — reserved data slot) | — |
| 5 | — | — | — | — | (empty — reserved data slot) | — |
| 6 | — | — | — | — | (empty — reserved data slot) | — |
| 7 | `/dev/sdd` | **ZXA0DJEL** | Seagate Exos X20 ST20000NM002C-3X6103 (recert) | 20TB | Parity (1st) | **Burn-in complete** |
| 8 | — | — | — | — | (empty — reserved for 2nd parity; added with the 5th physical drive, 3+2) | — |

**Current array state:** 3 data + 1 parity (3+1). **Filesystem plan (locked):** mergerfs + SnapRAID 1-parity. UGOS native storage-pool wizard explicitly NOT used. Cleared for mergerfs + SnapRAID build.

**Pre-Gideon library on WD external drives:** 40TB+ across 4× WD Passports. Migration: rsync after pool deployment (Phase 2). WD disposition post-migration TBD (shuck vs cold backup). 12TB WD Elements (sealed) is a separate future cold-spare candidate.

---

## 3. Network

### IP plan (192.168.50.0/24, GT6 default subnet)

| Device | IP | Type | MAC | Notes |
|---|---|---|---|---|
| `colinas` | **192.168.50.100** | Reserved (DHCP) | `6C:1F:F7:A8:F2:29` | Reserved 2026-05-10. SSH: `ssh colinist@colinas.local` or `ssh colinist@192.168.50.100` |
| `gideon-beast` (currently `colinseum`) | **192.168.50.70** | MAC-IP binding | `1C:69:7A:D3:87:75` | Existing binding, reused after rename. GT6 shows "EliteGroup Computer Systems"; verify. |
| Nvidia Shield | 192.168.50.10 | DHCP | `00:04:4B:B6:EB:07` | Moonlight client for Sunshine streaming |
| `colinade` (currently `gideon-ai` until renamed) | TBD | Reserved (TBD) | TBD | Reserve once NIC MAC recorded (Phase 1) |
| `gideon-ai` (M5 Max) | TBD | Reserved (TBD) | TBD | Reserve on arrival. Dual 10GbE NICs but LAN switch/NAS links are 2.5GbE, so it links at 2.5GbE until a switch upgrade. |
| Mac mini (name TBD) | TBD | Reserved (TBD) | TBD | Planned |

### Pre-existing devices on home network (snapshot 2026-05-10)

Main subnet 192.168.50.0/24:

| Hostname / Label | IP | MAC | Notes |
|---|---|---|---|
| (unidentified, wired) | 192.168.50.5 | `3C:6D:66:B3:37:F8` | "Others" per GT6; verify which device |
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

**Locally administered MACs (Pixel, Mac, MacBookPro, iPad):** randomized per network; unstable if "Private Address" toggles or device rejoins, breaking MAC-IP binding. DHCP reservation by hostname/device fingerprint is more durable if GT6 supports it.

**Cleanup candidate:** verify what's at 192.168.50.5 (labeled "Others", no friendly name; possibly a forgotten device).

### Network gear

| Component | Model | Role |
|---|---|---|
| ISP | AT&T fiber | IP Passthrough to GT6 WAN |
| Router (primary) | ASUS ROG GT6 | Mesh main + Proton VPN at router via VPN Fusion |
| Router (mesh) | ASUS GTC6 | Mesh node |
| Switch | Netgear MS305 5-port 2.5GbE | Aggregates Beast / NAS / desk. Port budget for colinade + M5 Max + Mac mini unchecked (open question). |
| Backhaul | goCoax MA2500D MoCA 2.5 (2-pack) + PPC PoE filter | GT6 ↔ room switch |

### Domain

| Item | Value | Notes |
|---|---|---|
| Domain | `thecol.in` | Registered via Google Workspace fronting GoDaddy (2-layer). Cloudflare Registrar can't take `.in`. Migration to Porkbun/Namecheap is Phase 8 cleanup. |
| DNS | Cloudflare | Primary |
| Email identity | `colin@thecol.in` | Identity perimeter: Vaultwarden passkeys + Authy TOTP, **no hardware key** (see §5, `architecture/07-data-governance-privacy.md` §7.5). |

---

## 4. User accounts

| Machine | Username | Role | Auth | Notes |
|---|---|---|---|---|
| `colinas` (UGOS Pro) | `colinist` | Admin | Password + SSH (key TBD) | Default `/home` not provisioned (UGOS quirk), ignore. colinade -> colinas SSH is key auth only (`architecture/04-colinas-stack.md` §4: SSH key auth, root login disabled). Account and key for the apcupsd shutdown call (`architecture/04-colinas-stack.md` §4 Power management, line 556) and for any Claude NFS/Docker access (line 1243) are not specified in any doc; needs Colin decision before generating keys or sudoers rules. |
| `colinade` (Debian) | TBD | Build-time + ongoing | Key-only SSH | Set during Phase 1 install (done). Separate `claude` user (uid 1001) for build kit per build-kit-playbook. |
| `gideon-ai` (M5 Max) | TBD | Inference host | TBD | OS TBD; set at install. |
| Mac mini (TBD) | TBD | Software factory | TBD | Planned. |
| `gideon-beast` (Bazzite) | TBD | Steam + workloads | TBD | Set during Bazzite install |
| — (cloud account) | `colinist@gmail.com` | Personal Google, **Fitbit pairing only** (Workspace identity can't use Fitbit) | Authy TOTP | Single-purpose: no email use, no SSO. Recovery email = `colin@thecol.in`. `pipelines/biometrics.md` §2 / §B8.9. Audit quarterly per `architecture/07-data-governance-privacy.md` §7.11. |

Naming: colin-prefixed namespace (`colin@thecol.in`, `coliNAS`/`colinas`, `colinist` UGOS user, `colinseum` = Beast's pre-reformat name); `Gideon_*` for homelab compute machines. Two distinct `colinist` identities: UGOS admin user and the single-purpose `colinist@gmail.com` Google account for Fitbit; same string, unrelated.

---

## 5. Peripherals / accessories / smart home

| Item | Model | Role | Notes |
|---|---|---|---|
| UPS | APC Back-UPS Pro BR1500MS2 | Coordinated shutdown via apcupsd | 1500VA / 900W pure sine. USB to colinade. M5 Max (up to 120 W) and later the Mac mini to be added to the outlet plan; runtime estimate not recomputed (open question, `architecture/08-system-health-power-observability.md` §8). |
| **BP monitor** | **Omron Evolv** *(exact model + firmware TBD at first pairing)* | **Blood pressure capture → Omron Connect → Google Fit → Health Connect → colinade** | **Bluetooth pair to Pixel Fold. Phase 5. Flow per `pipelines/biometrics.md` §B1.3 / §B9. S3 medical data, `architecture/07-data-governance-privacy.md` §7.3 governance.** |
| **Smart scale** | **Deferred — manual entry for now** | **Body composition (weight + body fat)** | **Phase 5. Manual weight entry via Health Connect until revisited. Candidates: Withings Body+, Renpho Elis, Eufy P3.** |
| 3D printer | Bambu Lab *(model TBD — X1C / P1S / A1?)* | LAN-only / developer mode | ha-bambulab + bambu-mcp + Bambu Studio (Flatpak). Phase 7. |

### Smart home devices (existing)

| Device | Model | Cloud dependency | Gideon integration | Phase | Notes |
|---|---|---|---|---|---|
| Ring | *TBD model + count* | Required (Amazon, no local API) | HA via cloud API; data NOT persisted in Gideon | 7 | §7.12 accepted cloud exception; ntopng monitors egress |
| Ecobee | *TBD model* | Cloud-pairing required; mostly local after | Official HA integration | 7 | §7.12 accepted cloud exception; cleaner local control than Ring |
| Pixel Watch | *TBD model (1 / 2 / 3?)* | **Fitbit (under colinist@gmail.com) + Google Fit (under colin@thecol.in)** | Phase 5 biometrics pipeline | 5 | **S2/S3 data per §7.1. Fitbit workaround: `pipelines/biometrics.md` §2.** Also bridges ntfy approvals over Wear OS (tap-only, no S3 grants, §6.1). |
| Bambu printer | *TBD (see above row)* | LAN mode keeps local | ha-bambulab + bambu-mcp + Bambu Studio | 7 | Local mode locked |

**Still needed from Colin to complete this table:** Ring model(s) + count (doorbell only? indoor? outdoor? how many?), Ecobee model (Premium / Smart / regular?), Pixel Watch generation, Bambu printer model, **Omron Evolv model + firmware (captured at first pairing)**.

**FIDO2 hardware key: NONE — locked May 2026.** Identity perimeter: Vaultwarden passkeys + Authy TOTP + email magic link + Shamir 2-of-3 paper recovery. See `architecture/07-data-governance-privacy.md` §7.5 (identity perimeter) and `architecture/15-open-questions.md` §15.

---

## 6. Vendor accounts (status)

Phase 1 is in progress. **UNVERIFIED (owner unsure):** the Phase-1 vendor signups and the identity ceremony (Authy, Vaultwarden master diceware, recovery codes, Shamir 2-of-3 split, registrar lock/DNSSEC, Advanced Protection). Statuses below are not confirmed; audit before Phase 1 closes.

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
| Anthropic API | ⛔ Pending | Phase 2 | Cloud reviewer + Tier B escalation (not Gideon_AI) |
| Notifiarr Patron | ⛔ Pending | Phase 1 | $3 one-time |
| Tailscale | ✅ Joined (as `gideon-ai`) | Phase 1 | Machine name still `gideon-ai`; rename to `colinade` pending, before M5 Max joins as `gideon-ai` |
| Last.fm | ⛔ Pending | Phase 1 | Music taste-signal feed |
| ntfy (self-hosted) | ⛔ Pending deploy | Phase 1 | Four topics: alerts / incidents / digest / approvals |
| Discord webhook | ⛔ Pending | Phase 1 | Fallback channel for non-S2/S3 alerts only (`architecture/06-cross-machine-systems.md` §6.1, §3) |
| healthchecks.io | ⛔ Pending | Phase 1 | Free tier, dead-man's-switch |
| **Fitbit (colinist@gmail.com)** | ⛔ Pending | Phase 5 | Personal Google account workaround; `pipelines/biometrics.md` §2 |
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

- `colinade` IP reservation: pick once NIC MAC is visible (Phase 1)
- `colinade` hostname rename (`gideon-ai` -> `colinade`, OS + Tailscale) before the M5 Max joins
- `Gideon_AI` (M5 Max): serial, MAC, IP, OS choice, actual price paid, ship date; verify power ceiling (120 vs 125 W), memory type (LPDDR5 vs LPDDR5X), ship date against the order confirmation
- Mac mini: name, spec, IP
- UPS runtime with M5 Max (+ Mac mini) added; switch port/speed budget (M5 Max has 10GbE, LAN is 2.5GbE)
- `Gideon_Beast` IP reservation: confirm `1C:69:7A:D3:87:75` binding survives the Bazzite reformat + rename
- Ring model(s) + count, Ecobee model, Pixel Watch generation, Bambu printer model — needed to complete the §5 smart-home table
- **Omron Evolv exact model + firmware version** — capture at first pairing (Phase 5)
- **Doctor-confirmed BP thresholds** — replace default 140/90 in `bp_readings.flagged_high` generation if different (Phase 5)
- 5th drive serial: pending purchase decision (5th physical drive = 2nd parity → slot 8; buy it before adding any 4th data drive)
- Verify identity of the device at 192.168.50.5

---

*Living document. Update inline as identifiers solidify. Companion to `architecture/` (architecture + build state).*
