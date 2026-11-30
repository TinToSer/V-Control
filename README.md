# V-Control

> Lightweight Windows remote administration — single binary, UDP broadcast, zero dependencies.

[![CI](https://github.com/TinToSer/V-Control/actions/workflows/ci.yml/badge.svg)](https://github.com/TinToSer/V-Control/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/TinToSer/V-Control?color=6366f1&logo=github)](https://github.com/TinToSer/V-Control/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Built with V](https://img.shields.io/badge/built%20with-V--Lang-5D87BF?logo=v)](https://vlang.io)
[![Windows](https://img.shields.io/badge/platform-Windows-0078d4?logo=windows)](https://github.com/TinToSer/V-Control)

**[📖 Documentation Site](https://TinToSer.github.io/V-Control)** · [Releases](https://github.com/TinToSer/V-Control/releases) · [Issues](https://github.com/TinToSer/V-Control/issues)

---

## ⚠️ Legal Disclaimer

V-Control is provided **for authorized IT administration only**.

- **AUTHORIZED USE ONLY** — deploy only on systems and networks you own or have explicit written permission to manage.  
- **NO WARRANTY** — provided "AS IS" with no liability for damages, data loss, or security incidents.  
- **YOU ARE RESPONSIBLE** for complying with all applicable laws and organizational policies.

By using this software you accept full legal responsibility for all actions taken.

---

## Overview

V-Control is a **remote command execution system** for Windows built entirely in [V-Lang](https://vlang.io). It lets IT administrators broadcast shell commands to multiple machines simultaneously and view their output in a modern web dashboard — with no agents to install beyond a single tiny executable.

### Architecture

```
Browser → Master.exe (HTTP :14710) ⇄ UDP broadcast ⇄ Probe.exe ×N
                    ↕ UDP :40301                        UDP :40302
```

| Component | Description |
|-----------|-------------|
| **Master.exe** | Management server + web UI. Run once on your workstation. |
| **Probe.exe**  | Lightweight agent. Deploy to every managed Windows machine. |

---

## Features

- 📡 **UDP broadcast** — reach every machine in a subnet with one command
- 🌐 **Dark-mode Web UI** — live response table, command history, VNC launcher
- 🛠 **15+ built-in commands** — hostname, tasklist, ipconfig, reboot, etc.
- ✏️  **Custom commands** — run any valid Windows shell command
- 📋 **Command history** — in-memory audit trail with timestamps
- 🪶 **Tiny footprint** — Probe is under 500 KB, near-zero CPU/RAM
- ⚡ **Single binary** — no installer, runtime, or dependencies
- 🔄 **GitHub Actions CI** — binaries built automatically on every push & release

---

## Quick Start

### 1 — Download

Grab the latest release from [Releases](https://github.com/TinToSer/V-Control/releases/latest):
- `Master.exe` — run on your management workstation
- `Probe.exe` — deploy to managed systems

### 2 — Open firewall ports (Master)

```powershell
New-NetFirewallRule -DisplayName "V-Control Master UDP" `
    -Direction Inbound -Protocol UDP -LocalPort 40301 -Action Allow
New-NetFirewallRule -DisplayName "V-Control Master Web" `
    -Direction Inbound -Protocol TCP -LocalPort 14710 -Action Allow
```

### 3 — Start Master

```
Master.exe   # run as Administrator
```

Open your browser → **http://localhost:14710**

### 4 — Deploy Probe to managed systems

```powershell
# On each managed machine (admin PowerShell):
New-NetFirewallRule -DisplayName "V-Control Probe" `
    -Direction Inbound -Protocol UDP -LocalPort 40302 -Action Allow
# Then run Probe.exe
```

> **GPO/SCCM**: place `Probe.exe` in a network share, copy via GPO/SCCM to `C:\Windows\System32\`, create a Scheduled Task or service to run it at startup.

### 5 — Send a command

In the web UI:
1. Enter your subnet broadcast (e.g. `192.168.1.255`) or a specific IP
2. Choose a preset command or type a custom one
3. Click **Execute** — all online Probes respond within seconds

---

## Built-in Command Aliases

| Alias | Runs on Probe | Description |
|-------|---------------|-------------|
| `hostname` | `hostname` | Computer name |
| `macaddress` | `getmac` | MAC addresses |
| `tasklist` | `tasklist` | Running processes |
| `netstat` | `netstat -an` | Network connections |
| `ipconfig` | `ipconfig /all` | Network config |
| `systeminfo` | `systeminfo` | System details |
| `diskspace` | `wmic logicaldisk get …` | Disk free/total |
| `whoami` | `whoami` | Current user |
| `uptime` | `net statistics workstation` | System uptime |
| `users` | `net user` | Local user accounts |
| `services` | `sc query …` | Running services |
| `reboot` | `shutdown /r /f /t 0` | Immediate restart |
| `shutdown` | `shutdown /s /f /t 0` | Immediate shutdown |
| `wpe-reboot` | `wpeutil reboot` | WinPE reboot |
| `wpe-shutdown` | `wpeutil shutdown` | WinPE shutdown |

Any other text is forwarded as a raw Windows command.

---

## Build from Source

Requirements: [V-Lang](https://vlang.io/) ≥ 0.4

```powershell
git clone https://github.com/TinToSer/V-Control.git
cd V-Control

v -prod -o Compiled/Master.exe master.v
v -prod -o Compiled/Probe.exe  probe.v
```

CI runs on every push — see [.github/workflows/ci.yml](.github/workflows/ci.yml).

---

## Network Reference

| Component | Port | Protocol | Direction |
|-----------|------|----------|-----------|
| Master | **40301** | UDP | Inbound + Outbound |
| Master | **14710** | TCP | Inbound (web UI) |
| Probe  | **40302** | UDP | Inbound |

**Broadcast addresses**: sending to `x.x.x.255` reaches all hosts in that `/24` subnet. Broadcasts do not cross routers by default — for multi-subnet environments use specific IPs or configure directed broadcasts.

---

## Security Considerations

> V-Control is designed for **trusted, isolated management networks**.

| Concern | Current state | Recommended mitigation |
|---------|---------------|----------------------|
| Encryption | XOR with 1-byte key (lightweight, not cryptographically strong) | Use a management VLAN |
| Web UI auth | None | Reverse proxy + HTTP Basic / VPN |
| Probe auth | None — executes any command from any sender on the subnet | Network ACLs / host firewall |
| Audit trail | In-memory only (lost on restart) | Capture stdout/stderr to a log aggregator |

---

## Contributing

Pull requests are welcome! Please open an issue first to discuss major changes.

```
# lint
v fmt -verify master.v probe.v

# build
v -prod -o Compiled/Master.exe master.v
v -prod -o Compiled/Probe.exe  probe.v
```

---

## License

[MIT](LICENSE) © TinToSer

**REMEMBER: With great power comes great responsibility. Use V-Control ethically, legally, and only on systems you are authorized to manage.**
