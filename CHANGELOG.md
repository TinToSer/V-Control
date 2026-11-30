# Changelog

All notable changes to V-Control are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

---

## [0.3.0] — 2026-11-30

### Added
- Dark-mode responsive Web UI with stats row (online agents, commands sent, last response)
- Command history endpoint (`GET /history`) with in-memory ring buffer (500 entries)
- Clear endpoint (`POST /clear`) to reset the response table
- Commands listing endpoint (`GET /commands`)
- Health check endpoint (`GET /health`)
- 6 new built-in aliases: `systeminfo`, `whoami`, `diskspace`, `uptime`, `users`, `services`
- Probe: startup log message, graceful `defer conn.close()`
- Probe: guard against packets shorter than 2 bytes
- Master: `Response` struct stores `command` alongside `timestamp` and `output`
- GitHub Actions CI workflow — builds & lints on every push/PR
- GitHub Actions release workflow — publishes Windows x64 zip on version tags
- GitHub Pages landing site (`docs/index.html`)
- MIT `LICENSE` file
- `.gitignore` — compiled binaries excluded from version control

### Changed
- Master polling interval reduced from 1 000 ms → 200 ms (faster command dispatch)
- Master response reader captures the pending command name at receipt time
- Probe buffer increased to 65 536 bytes (matches Master)
- README completely rewritten with badges, architecture diagram, quick-start, security table

### Fixed
- Compiled binaries removed from git tracking

---

## [0.2.0] — 2026-08-01 *(initial public release)*

### Added
- Master server with vweb HTTP interface on port 14710
- Probe agent listening on UDP 40302
- XOR encryption with per-message random key
- 9 built-in command aliases
- UDP broadcast command delivery
- Basic HTML web interface
