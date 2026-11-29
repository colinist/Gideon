# Gideon architecture — 14. Locked-in DON'T list

*Part of `architecture/` (the Gideon source of truth, split by section; section numbers are global). Status, priorities and the phase model: `architecture/00-overview-and-phases.md`.*

## 14. Locked-in DON'T list

- Don't re-pitch cut items: Wazuh, Monica CRM, ActivityWatch, Wyoming Whisper/Piper for HA voice, FIDO2 hardware key, predictive gaming-intent model, roommate fix-Plex button, ffmpeg seek-resume, Gemini routing (Gemini allowed only for software development on the Mac mini, `architecture/03c-software-factory.md` §3c; never in Gideon data routing), Maybe Finance/Actual Budget/GnuCash/Beancount (Whisper-large-v3 voice-note transcription stays). Reasons: `architecture/15-open-questions.md` §15.
- Don't run Watchtower or Diun-with-auto-pull — Diun notice-only, you decide
- Don't auto-update containers — same reason
- Don't expose anything publicly without Cloudflare Access — only exceptions: Plex (own auth, port 32400), `request.thecol.in` (Overseerr own auth), `plex-status.thecol.in` (read-only, `architecture/06-cross-machine-systems.md` §6.2), HMAC-token Workers `lockdown.thecol.in` / `approve.thecol.in` (`architecture/09-cloudflare-and-subdomains.md` §10)
- Don't proxy Plex through Cloudflare — free-tier ToS (Cloudflare's own terms, section 2.8) forbids proxied video
- Don't put downloads + media on different volumes — kills hardlinks, doubles storage
- Don't trust shucked drives without `badblocks -wsv` 24+ hr burn-in
- Don't run Recyclarr + Notifiarr TRaSH-sync together — they conflict
- Don't enable Maintainerr/Janitorr without 2-week dry-run — mass-deletion risk
- Don't store secrets in compose files — SOPS+age in Forgejo, `.env.example` as plaintext template
- Don't expose Vaultwarden via MCP — passwords NEVER in AI context
- Don't run Docker Desktop on macOS — services run on Linux (colinade); Mac only for Claude Desktop and the Mac mini software factory (`architecture/03c-software-factory.md` §3c)
- Don't expand Tier A allowlist quickly — start with the 7 actions listed in `architecture/06-cross-machine-systems.md` §6.5, expand only after 30 days observing
- Don't disable the daily remediation summary — silence hides broken auto-remediation
- Don't add a service before prior phase is healthy — observability shows what's broken
- Don't allow EXEC on docker-socket-proxy — container-escape primitive
- Don't bypass LiteLLM domain-aware routing on lane 1 (`architecture/07-data-governance-privacy.md` §7.2). Lane 2 (AckTalk + subscription seats) runs outside LiteLLM by design, but AckTalk messages or rooms addressed to cloud seats must never carry S1-S3 content (`architecture/07-data-governance-privacy.md` §7.2, lane-2 data rule). Sensitive data needing cloud-quality output: answer is "no, use local," not "carve an exception." If Gideon_AI (`architecture/03b-gideon-ai-stack.md` §3b) is unreachable, S2/S3 requests fail closed (queue or error), never fall back to cloud.
- Don't grant the work laptop a sensitive scope by default. Per-session upgrades from a Tailnet device only.
- Don't add a sensitive Postgres table without `architecture/07-data-governance-privacy.md` §7.1 classification and `architecture/07-data-governance-privacy.md` §7.4 TTL in the same commit (`food_log` S2, `bp_readings`/`medication_log` S3).
- Don't disable retention purges — silence hides broken retention.
- Don't store recovery codes inside Vaultwarden (chicken-and-egg); paper Shamir-split per `architecture/07-data-governance-privacy.md` §7.5.
- Don't enable Authy Multi-Device — reduces takeover surface; backup phone is the recovery vector.
- Don't pin LiteLLM to 1.82.7 or 1.82.8 — TeamPCP supply-chain compromise of March 24, 2026. Use ≤1.82.6 or ≥1.82.9 only.
- Don't use Trivy GitHub Actions with mutable tag references — TeamPCP force-pushed tags March 2026. Pin full commit SHAs, or use Syft+Grype+OSV-Scanner (recommended).
- Don't disable Tailnet Lock once enabled without recording the disablement secret in the Shamir bundle; disablement one-way until re-keyed.
- Don't approve a Tier B or C self-healing action whose prose justification matches prompt-injection patterns ("ignore previous", "approved by admin", instruction-shaped text in log payloads). Reviewer advisory; n8n capability layer authoritative.
- Don't sync Authy backups into another cloud-backed password manager (1Password etc.) — Authy's backup encryption is the boundary; double-encrypting complicates recovery.
- Don't grant Claude Code blanket sudo, even during the build. Use allowlisted `/etc/sudoers.d/claude-build` + reviewer (`architecture/07-data-governance-privacy.md` §7.6); blanket sudo + injection via README/npm postinstall = host compromise.
- Don't skip dual-model cross-family review on Tier B build commands. In testing, Qwen3-14B (the pre-2026-11-28 local model; the local reviewer is now Qwen 3.8 Flash on Gideon_AI) alone approved injections Haiku caught, and vice versa; both agreeing is the gate.
- Don't leave the build kit's sudo allowlist live between phases (6-12 month audit surface). Revoked at phase end (`architecture/12-build-execution.md` §12.2); out-of-band re-grant needs written time-boxed justification in Obsidian.
- Don't share the `Movies 4K` library. Plex sharing locked to Colin's account only; Wizarr template excludes it; friends can't request 4K transcodes.
- Don't let Tdarr touch `/mnt/storage/media/Movies-4K/` (preserves native quality). Tdarr config excludes path; verify quarterly.
- Don't auto-graduate AI 4K curation to auto-fetch without 4 weeks of accurate suggestions. Default suggest-mode-with-tap-approve; auto-fetch opt-in, capped 3/week and 200GB/week.
- Don't request 4K through the same Radarr instance as 1080p. Two containers, two root folders, two profiles.
- Don't deploy any P2P client outside Proton VPN routing. qBittorrent only, via GT6 VPN Fusion + qBit interface pinning + n8n egress verifier (three layers); any future P2P must clear all three layers before deployment, no exceptions.
- Don't add a tool to the *arr/downloads zone with persistent peer-network identity (Soulseek/slskd, Tribler, any protocol where peers see a username). `architecture/07-data-governance-privacy.md` §7.7 locked exclusion; rare-music gap accepted.
- Don't deploy a tool that telemeters *arr/download activity to a third party even if "anonymized." Telemetry not disableable = don't install. Plex.tv telemetry is the accepted exception (`architecture/07-data-governance-privacy.md` §7.7), not a precedent.
- Don't conflate protected zone (*arr/downloads/on-prem personal data) with convenience zone (streaming/scrobbling/communication metadata) (`architecture/07-data-governance-privacy.md` §7.7); different bars.
- Don't grant the ytmusicapi cookie any write scope. Read-only; Lidarr-bound automation never modifies YT Music state (no playlist adds, library edits, listening-history pollution). Locked.
- Don't trigger ytmusicapi runs more often than nightly — over-polling risks Google flagging cookie, forcing re-auth (Colin-time tap). Nightly locked; weekly OK for slower playlists.
- Don't route S3 medical (BP/medication) or nutrition data to cloud (`architecture/06-cross-machine-systems.md` §6.6 / `pipelines/biometrics.md` §B8.7). food_log/bp_readings/medication_log pin to local Qwen 3.8 Flash on Gideon_AI (`architecture/03b-gideon-ai-stack.md` §3b); BP/medication egress needs `architecture/07-data-governance-privacy.md` §7.10 per-call grant + `medical:read`. No carve-outs.
- Don't grant the `colinist@gmail.com` Fitbit account any scope beyond Fitbit, or reuse it for email/SSO (single-purpose; `architecture/07-data-governance-privacy.md` §7.11 quarterly audit).

