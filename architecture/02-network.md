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

