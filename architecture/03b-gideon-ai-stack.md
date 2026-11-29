# Gideon architecture — 3b. Software stack — Gideon_AI (BOSGAME M5 MAX, AI brain)

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 3b. Software stack — Gideon_AI (BOSGAME M5 MAX, AI brain)

Hostname `gideon-ai`. Role: ALL model inference. Services, routing and policy run on colinade: `architecture/03-colinade-stack.md` §3. Status: pre-ordered, not shipped (owner decision 2026-11-28).

### Hardware and OS
- AMD Ryzen AI Max+ PRO 495 (16C/32T, up to 5.2 GHz), Radeon 8065S iGPU. 192 GB LPDDR5 soldered unified memory, up to 160 GB allocatable to the GPU. 131 TOPS combined CPU+NPU+GPU.
- Storage: 2 TB PCIe 4.0 SSD plus one free M.2 2280 PCIe 4.0 slot.
- I/O: dual RTL8127 10GbE RJ45, Wi-Fi 7, BT 5.4, 2× USB4 40 Gbps (DP alt mode), DP 2.1, HDMI 2.1, OCuLink PCIe 4.0 x4.
- Power: switchable 120 W / 85 W / 55 W profiles. Ships with Windows 11 or Ubuntu. 1-year warranty.
- Purchase: pre-order list price US$6,199 (actual price paid: owner to confirm). Ship date TBD (sources range Nov 2026 to early 2027).
- OS: TBD (open). Debian 13 Trixie would match the fleet, but first verify kernel/ROCm support for Strix-Halo-class unified-memory GPU allocation.
- Install runbook: not written yet (open item).

### Inference runtime and endpoints
- Runtime: TBD (open). Ollama is used only as the colinade interim stopgap (see Interim before delivery). GPU compute stack: ROCm, support on this APU to be verified (see OS).
- LiteLLM (colinade) health-checks Gideon_AI's inference endpoint directly. No HTTP shim and no GPU-sharing/preemption logic (retired).
- Keep-alive / model-residency settings: TBD (dedicated AI box; long keep-alive is the candidate).
- Endpoint host/port exposure and firewall rules over LAN/tailnet: TBD.

### Models
- Primary local LLM: Qwen 3.8 Flash. Serves S2/S3 local routing, the Fixer agent, routine inference, SearXNG-assisted lookups (`architecture/03-colinade-stack.md` §3), Karakeep tagging, the Seafile Inbox organizer and 4K curation scoring. Size/quantization: TBD.
- VLM (Phase 2 STRETCH; build only if core Phase 2 lands with time to spare, else Phase 3): adds VQA (the LLM path is text-only); distinct from OCR (Paperless-ngx + OCRmyPDF) and Immich CLIP search. Prior candidates: Qwen-VL 7B class (Qwen3-VL or Qwen2.5-VL), fallback Llama 3.2 Vision 11B; final model on the M5 Max TBD. LiteLLM routes image-bearing queries to the VLM endpoint. Ceiling: decent at describe/classify/read-sign/basic VQA; will NOT match Claude on subtle visual reasoning. Required backend for nutrition Path D dish-photo logging (`architecture/06-cross-machine-systems.md` §6.6); without it image-bearing S2/S3 content is not analyzed (Path D uses the manual form). Images never go to Anthropic. Build ~2-3h (model pull + runtime config + LiteLLM rule).
- Whisper-large-v3: voice-note transcription for the messaging playbook; queue-driven via n8n (items `pending -> processing`; failures/interrupts reset to `pending`; idles when empty). Schedule: undecided (nightly drain vs near-real-time); no GPU-contention constraint.
- bge-m3: embeddings, always local.
- Larger/heavy local models: any, as memory allows (up to 160 GB GPU-allocatable); none selected yet.
- Phase 8 picture-to-3D (single-image 3D, 30s-2min GPU jobs): model inference on Gideon_AI; build placement open (`architecture/15-open-questions.md` §15).

### Routing integration
- LiteLLM stays on colinade and routes to Gideon_AI's inference endpoints over LAN/tailnet. Data-class rules unchanged: S3 local only; S2 per `architecture/07-data-governance-privacy.md` §7.2.
- LiteLLM model alias for the primary local LLM: `qwen-3.8-flash` (placeholder; final alias TBD). Other docs should use this one alias.
- AckTalk lane-2 seats on Gideon_AI (local Qwen sessions) use the same inference endpoints. Gideon_AI runs an AckTalk agent node; because no self-hosted runtime starts a turn when a message arrives, AckTalk's runner does it and enforces the protocol (one validated answer per message; repeated bad answers mark the item "agent failed" for the owner). Its first adapter speaks to any OpenAI-compatible endpoint with schema-checked output (Ollama, vLLM); planned in AckTalk's M5 (AckTalk's reply of 2026-11-28); S2/S3 work stays local in either lane.
- Gideon_AI unreachable: S2/S3 requests fail closed (queue or error), never fall back to cloud. No fallback model tier.
- Gemini is not part of Gideon routing (cut); it is allowed only for software development on the Mac mini: `architecture/03c-software-factory.md` §3c.

### Interim before delivery
- If Phase 2 starts before the M5 Max arrives, colinade may temporarily run Ollama + Qwen3-14B Q4 (~9GB) as a stopgap (bge-m3 embeddings alongside). Open question (`architecture/15-open-questions.md` §15). Same fail-closed rule applies; remove once Gideon_AI serves.

### Power, network, monitoring
- Power: up to 120 W; add to the UPS outlet plan and recompute runtime (`architecture/08-system-health-power-observability.md` §8): TBD.
- Network: dual 10GbE, but the LAN switch/NAS links are 2.5GbE (`architecture/02-network.md` §2), so it links at LAN speed until a switch upgrade. Tailscale hostname `gideon-ai` (joins only after colinade is renamed).
- Monitoring: Beszel agent, Uptime Kuma check on the inference endpoint, Tier 1 ntfy alert "Gideon_AI offline" (`architecture/03-colinade-stack.md` §3). Falco (default + custom rules, falcosidekick -> ntfy) runs on colinade and Gideon_Beast (`architecture/03-colinade-stack.md` §3); coverage on Gideon_AI TBD.
