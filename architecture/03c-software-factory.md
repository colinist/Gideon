# Gideon architecture — 3c. Software factory — Mac mini (name TBD)

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 3c. Software factory — Mac mini (name TBD)

### Hardware (planned)
- Apple Mac mini, M4. Planned purchase; spec, price and hostname TBD (Tailscale hostname TBD). UPS outlet and cost entries: `architecture/08-system-health-power-observability.md` §8, `architecture/16-subscription-costs.md`.

### Role and agents
- Runs Inkling 2 (or an equivalent local coding model) as Gideon_AI's engineering assistant.
- Inkling and Gideon_AI work with Claude, Codex, Gemini and Copilot on software development.
- Gemini is allowed for software development on the Mac mini only. It is not part of the Gideon build and stays cut from all Gideon data routing (`architecture/03b-gideon-ai-stack.md` §3b).

### AckTalk seats
- The Mac mini runs an AckTalk agent node; its sessions (Inkling, Claude Code, Codex, Gemini, Copilot) coordinate with Gideon_AI over AckTalk as seats (lane 2, subscription-backed). Server: colinade from AckTalk's step 5 (`architecture/03-colinade-stack.md` §3). The owner approves the machine's keys on the owner's Pixel.
- Guarantees per seat type (AckTalk's reply of 2026-11-28): Claude Code has hooks as the floor. Codex, Inkling, Gemini and Copilot have no stated guarantee yet; each needs its own AckTalk adapter and test, and Gideon routes no work to a seat type before that (`build/orchestration.md` §3).
- Gemini and Copilot seats are for software development only here; never Gideon data routing or the Gideon build.

### Data boundary
- Code, configs and S4 data only. Never S1-S3.
- Applies to every cloud AckTalk seat: messages or rooms addressed to a cloud seat must never carry S1-S3 content. Local seats (Gideon_AI Qwen) keep S2/S3 work local. Enforcement is the sender's job (AckTalk is only a transport) and is to be designed before lane 2 carries any Gideon data (`architecture/07-data-governance-privacy.md` §7.2).
