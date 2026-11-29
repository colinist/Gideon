# Gideon architecture — 2. Network stack

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 2. Network stack

### Physical topology

```
┌─────────────────────────────────────────────────────────────────────────┐
│  AT&T Fiber drop                                                        │
│      │                                                                  │
│  AT&T Gateway (IP Passthrough mode enabled, Wi-Fi disabled)             │
│      │  [hands public IP to GT6]                                        │
│  GT6 Main Router (edge router: NAT, Proton VPN Fusion, DDNS, port fwd)  │
│   ├── 1GbE → MoCA Adapter A                                             │
│   │      │  [coax, PPC PoE filter at demarc]                            │
│   │      ▼                                                              │
│   │   MoCA Adapter B → GTC6 mesh node 1GbE port (your room)             │
│   │                          │                                          │
│   │                          └── GTC6 2.5GbE → Netgear MS305 switch     │
│   │                                       │                             │
│   │                                       ├── coliNAS (2.5GbE)          │
│   │                                       ├── colinade (2.5GbE)         │
│   │                                       ├── Gideon_AI (M5 Max, 2.5GbE)│
│   │                                       └── Gideon_Beast (1GbE)       │
│   │                                                                     │
│   └── Wi-Fi 6 to phones, TVs, IoT in fiber-room area                    │
│                                                                         │
│  Bambu Lab printer — LAN-only / developer mode                          │
└─────────────────────────────────────────────────────────────────────────┘
```

### Logical / data network
- Public IP terminates at GT6 (after AT&T IP Passthrough). LAN: GT6 DHCP; AdGuard Home (colinade) primary DNS, 1.1.1.1 secondary.
- VPN: Proton VPN Plus terminates at GT6 via VPN Fusion (WireGuard); only qBittorrent/SABnzbd static IPs route via Proton, all else direct WAN. No gluetun container (router-level avoids fragility).
- Tailscale mesh (hostnames): `gideon-ai` (M5 Max), `colinade`, `gideon-beast`, `colinas`, Mac mini (name TBD), phone, laptop; subnet router on colinade exposes whole LAN. The `colinade` rename (OS hostname and Tailscale machine name) happens BEFORE the M5 Max joins as `gideon-ai` (owner decision 2026-11-28).
- LiteLLM on colinade reaches Gideon_AI's inference endpoints over the LAN/tailnet; if Gideon_AI is unreachable, S2/S3 requests fail closed (queue or error, never cloud). See `architecture/03b-gideon-ai-stack.md` §3b.
- Cloudflare Tunnel: outbound from colinade. No inbound ports on GT6 except 32400 (Plex).

### Reaching Gideon from outside the home

The one list of every way into Gideon from outside the home. "Gideon" here means the whole system, not the Gideon_AI machine. Details stay where they are referenced.

**Rules (locked):**
- No inbound ports on GT6 except 32400 (Plex). Everything else enters through Tailscale or the outbound Cloudflare Tunnel from colinade.
- Nothing public without Cloudflare Access, except: Plex (own auth), `request` (Overseerr) and `plex-status` (read-only), plus the public Workers `approve` and `lockdown`, which authenticate with one-time HMAC tokens (`architecture/09-cloudflare-and-subdomains.md` §10).
- On the Cloudflare Tunnel with their own auth on client paths (Access on admin paths): Vaultwarden and ntfy, so the phone has them at work (`architecture/09-cloudflare-and-subdomains.md` §10).
- Tailscale-only (never on Cloudflare): Synapse chat, scope-grant, Syncthing, SSH, NFS, the Bambu printer, the Docker socket, TigerVNC (`architecture/09-cloudflare-and-subdomains.md` §10).
- **Owner constraint: no Tailscale on the work laptop, ever, and none on the phone while at work, on any network.** In the owner's words (2026-11-16, said in the AckTalk project): "I can't use tailscale on work machines or work networks, so that does effect my phone when on a work wifi"; and (2026-11-28): "I can't use tailscale on either my work laptop at all and not on my phone when at work". At work, only the Cloudflare paths and Plex direct exist.

**Who reaches what:**

|Client, where|Path|Works|Does not work|
|---|---|---|---|
|Owner's phone away from home, not at work (cellular, hotel or other Wi-Fi)|Tailscale (subnet router on colinade), Cloudflare Access, Plex direct|Everything; sensitive scopes auto-granted on the tailnet (`architecture/07-data-governance-privacy.md` §7.3)|—|
|Owner's phone at work (any network, cellular included)|No Tailscale. Cloudflare Access in the browser, public Workers, Plex direct|Access-gated web UIs; ntfy alerts and Vaultwarden sync over the Tunnel; `approve` and `lockdown` links|The Tailscale-only services: chat, scope-grant (so no sensitive-scope upgrade for the work laptop while at work, by design), SSH, and the phone's biometric sync to Home Assistant (`pipelines/biometrics.md` §2), which waits until the phone leaves work|
|Owner's own Macs away from home|Tailscale; RustDesk; VNC over an SSH tunnel (`architecture/03-colinade-stack.md` §3)|Everything|—|
|Work laptop, any network|No Tailscale. No installs beyond Claude Desktop/Code, with one exception the owner approved on 2026-11-20: AckTalk's small agent program, compiled on the laptop, connecting out only, dialing only the MacBook Pro and only on the owner's home Wi-Fi (not switched on yet; record in `~/Github/AckTalk/docs/v2-status.md`, "Two sessions"). Otherwise: Cloudflare Access in the browser, KasmVNC `desktop`, service-token MCP wrappers (non-sensitive)|Base scope only (`architecture/07-data-governance-privacy.md` §7.3)|Sensitive scopes (default-denied); SSH to colinade except on the home LAN, so SSH builder hand-off (`build/build-kit.md` §2) works from home only. Open in `architecture/15-open-questions.md` §15|
|Hotel TV, Google TV, travel router|TBD|—|Open in `architecture/15-open-questions.md` §15|
|Roommate, traveling|Plex native remote access, port 32400|Plex|Everything else (LAN-only at home)|
|Friends and family|`request` (Overseerr), `plex-status`|Requests, status page|—|
|AckTalk apps (phone, Macs)|At work: the Cloudflare Tunnel from colinade, on an AckTalk subdomain, the way ntfy and Vaultwarden use it; how the app passes Access is the owner's call (`architecture/09-cloudflare-and-subdomains.md` §10). Off work: also Tailscale through colinade, as a second address. Until AckTalk's step 4 the server is at home on the MacBook Pro, home network only|Chat with AckTalk seats once steps 4-5 are done|Open in `architecture/15-open-questions.md` §15: the Access mode; whether the tunnel keeps AckTalk's long-lived connections open and end-to-end encryption inside it (both AckTalk's work)|

Machines inside the home (Gideon_AI, Mac mini, Gideon_Beast, coliNAS) have no outside path of their own; they are administered over Tailscale.

**When a path fails:** Cloudflare Tunnel down → the Access paths die and the Tailscale paths stay. Tailscale down → the Access paths stay (KasmVNC is the last-resort desktop). The `lockdown` trigger card works from any browser (`architecture/07-data-governance-privacy.md` §7.5). Data flows: `architecture/11-data-flows.md` §11. Remote troubleshooting: `architecture/08-system-health-power-observability.md` §8.

### Bandwidth realities
- coliNAS ↔ colinade in-room: 2.5 Gbps full-duplex. Gideon_AI (M5 Max) has dual 10GbE but links at LAN speed (2.5 Gbps via the MS305) until a switch upgrade; the NAS link is also 2.5GbE. Anything ↔ Gideon_Beast: 1 Gbps (1GbE only; PCIe expansion possible later). In-room → outside room: 1 Gbps (GTC6 backhaul 1GbE).
- MoCA GT6 ↔ GTC6: ~1 Gbps practical (adapters 2.5G-capable; router 1GbE ports bottleneck). Internet: AT&T plan speed.

### Pre-deployment AT&T config (do BEFORE anything else)
1. Identify AT&T gateway model + Device Access Code (sticker on device)
1. Note GT6 WAN MAC address
1. Browser to `http://192.168.1.254` → Firewall → IP Passthrough
1. Set: Allocation Mode = Passthrough, Default Server Internal Address = GT6 MAC, Passthrough Mode = DHCPS-Fixed
1. Disable AT&T gateway Wi-Fi entirely (both 2.4 and 5GHz)
1. Verify GT6 has public WAN IP
1. Configure DDNS on GT6: ASUS DDNS short-term, Cloudflare DDNS via ddclient on colinade once it's up

Open network items (switch upgrade to 10GbE for the M5 Max; Mac mini switch port): see `architecture/15-open-questions.md`.

