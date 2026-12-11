<p align="center">
  <img src="assets/banner.png" alt="Windows Speedup Skill by NexAiTech" width="100%">
</p>

<p align="center">
  <b>Your AI agent speeds up Windows, safely, with your approval at every step.</b><br>
  Read-only scan → clickable questions → measurable goals → one approval → restore point → done.
</p>

<p align="center">
  <a href="https://github.com/NexAiTechCreator/windows-speedup-skill/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/NexAiTechCreator/windows-speedup-skill?color=6366F1"></a>
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-6366F1"></a>
  <img alt="Windows 10 | 11" src="https://img.shields.io/badge/Windows-10%20%7C%2011-0EA5E9?logo=windows">
  <img alt="PowerShell 5.1+" src="https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white">
  <a href="https://github.com/NexAiTechCreator/windows-speedup-skill/actions/workflows/lint.yml"><img alt="lint" src="https://github.com/NexAiTechCreator/windows-speedup-skill/actions/workflows/lint.yml/badge.svg"></a>
  <img alt="Tested with Claude Code and Antigravity" src="https://img.shields.io/badge/tested-Claude%20Code%20%7C%20Antigravity-22D3EE">
</p>

<p align="center">
  <a href="#-quick-start">Quick start</a> ·
  <a href="#-how-it-works">How it works</a> ·
  <a href="#-what-it-never-does">Safety</a> ·
  <a href="#-real-results">Results</a> ·
  <a href="README.tr.md">Türkçe</a>
</p>

---

## ✨ What's new in 1.1.0

- 🔓 **No need to run your agent as Administrator.** Each phase asks for Windows permission once, and the result comes straight back to your agent.
- 🤝 **Works reliably across agents**, including Claude Code and Antigravity.
- 💬 **Plain-language guidance** with no jargon, and the full safety rules built into the skill itself.

See the [CHANGELOG](CHANGELOG.md) for details.

## Why this one is different

Most "PC speedup" scripts run 200 tweaks at once and hope for the best. This skill works the way a careful technician would:

| Typical debloat script | Windows Speedup Skill |
|---|---|
| Changes everything at once | **Scans first** (read-only) and only asks about things that exist on *your* PC |
| One size fits all | **Asks how you use the PC** (gaming, coding, office, design) and keeps what you need |
| "Trust me, it's faster" | **Sets measurable goals** (e.g. boot 43 s → 20 s) and reports the real results |
| Disables Defender, Update, services | **Never touches security features, services in bulk, BIOS, or firmware** |
| Hard to undo | **Restore point + backups first**, and every change comes with its undo step |

## 🚀 Quick start

**Claude Code (plugin, recommended):**
```text
/plugin install windows-speedup --marketplace NexAiTechCreator/windows-speedup-skill
```
On older versions, run `/plugin marketplace add NexAiTechCreator/windows-speedup-skill`, then `/plugin install windows-speedup@nexaitech`.

Then just say: **"Speed up my PC"**.

**Claude Code, Antigravity, Codex, or any agent (clone):**
```bash
git clone https://github.com/NexAiTechCreator/windows-speedup-skill.git
```
Open the folder in your agent and say:
> Read AGENTS.md and follow skills/pc-speedup/SKILL.md. Speed up my PC.

Talk to it in your own language: the agent answers in the language you use.

> 💡 No need to run your agent as Administrator. When elevation is needed (full scan, applying changes, drivers), Windows asks for permission **once per phase**. Click *Yes*, and the output comes straight back to your agent.

## 🧭 How it works

```mermaid
flowchart LR
    A[🔍 Read-only scan] --> B[💬 Clickable questions]
    B --> C[🎯 Measurable goals]
    C --> D[✅ One approval]
    D --> E[🛡️ Restore point + backups]
    E --> F[⚙️ Apply, verify each step]
    F --> G[📊 Short summary]
    G --> H{Drivers?}
    H -->|Optional| I[🔧 Graphics · Sound · Network]
```

**Phase 1: Cleanup and settings**
- **Scan:**
  - hardware
  - disk health and errors
  - temperatures
  - what slows down your boot
  - startup apps and built-in Windows apps
  - settings
- **Questions:** Clickable in Claude Code, a numbered list elsewhere:
  - main use and what to speed up
  - startup apps
  - each built-in app: keep, turn off, or remove
  - visual effects, gaming settings, power plan, fast startup
  - tips and ads, taskbar, right-click menu
- **Apply:** A restore point and backups first, then one change at a time, each verified. The run stops on any error.
- **Summary:** A 5-line summary and a goals table.

**Phase 2: Drivers (optional)**
- **Quick check (seconds, offline):** How old your drivers are.
- **Detailed check (1–2 min):** Searches the Windows Update driver catalog for *newer* graphics, sound, and network drivers, shows the download size, and installs only the ones you pick.

### Example: what you see after the scan
```text
🔴 Disk: your SSD reported 35 errors in 30 days. Back up, then check the maker's firmware page.
🟡 Boot: takes 43 s, should be ~20 s on this hardware.
🟢 Hardware: strong, no bottleneck.   🟢 Temperatures: normal.
🟢 Background: 1 startup app.         🟢 Storage: 604 GB free.
Ask me if you want the details.
```

## 🛡️ What it never does

- ❌ Disable Defender, Windows Update, UAC, or any security feature
- ❌ Run registry cleaners or "debloat everything" scripts
- ❌ Disable services in bulk
- ❌ Touch the BIOS/UEFI, firmware, overclocking, or CPU/chipset drivers
- ❌ Install, search for, or explain Windows system updates
- ❌ Change GPU vendor panel settings
- ❌ Ask for personal information (name, email, accounts)
- ❌ Apply **anything** without your approval

## 📊 Real results

Real Test PC (Windows 11, Ryzen 9, NVMe SSD), phase 1:

| | Before | After |
|---|---|---|
| Temporary files | 3.8 GB | 0.4 GB (**3.5 GB freed**) |
| Unwanted built-in app packages | 18 installed | 18 removed (Widgets, Xbox, Clipchamp, …) |
| Tips, suggestions, and ads | On | Off (app notifications kept) |
| Hardware problems found | Unknown | **NVMe controller errors detected** and reported before any tuning |
| Drivers | Unknown | Verified up to date. An *older* catalog driver was correctly skipped. |
| Errors during apply | — | **0** |

Results depend on the PC. On older PCs or PCs with ≤ 8 GB RAM, the gains are larger. A strong PC mostly gets cleaner.

## 🧰 Scripts

They also work on their own, without an agent (Windows PowerShell 5.1+):

| Script | What it does | Changes the system? |
|---|---|---|
| `scan.ps1` | Full system scan | No |
| `monitor-temps.ps1` | Logs CPU/GPU/disk temperatures, e.g. while gaming | No |
| `measure-launch.ps1` | Measures how long an app takes to open | No |
| `drivers-scan.ps1` | Driver age check (offline) or catalog check (online) | No |
| `drivers-install.ps1` | Installs only the drivers you chose | Yes, after a restore point |
| `elevate.ps1` | Runs one script as Administrator after a single permission prompt and returns its output | Only what the script does |

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File skills/pc-speedup/scripts/scan.ps1
```

## 🔒 Privacy

Scan reports and backups stay on your PC: in `output/` (git-ignored) for a clone, or in `%LOCALAPPDATA%\pc-speedup` for a plugin install. User names are masked. Nothing is sent anywhere, except the optional detailed driver check, which queries the Windows Update driver catalog.

## ✅ Tested with

| Agent | Status |
|---|---|
| Claude Code | ✅ Tested |
| Antigravity | ✅ Tested |
| Codex / other `AGENTS.md` agents | Should work. [Tell us!](../../issues/new/choose) |

Tested on Windows 11 with a Turkish locale. Yes, we handle the [Turkish-I problem](CONTRIBUTING.md).

## 🤝 Contributing

Ideas, test reports, and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Report security issues privately: [SECURITY.md](SECURITY.md).

If this helped your PC, a ⭐ helps others find it.

## ⚠️ Disclaimer

Use at your own risk. The skill is built to be cautious: restore point first, backups, reversible changes. Still, no tool can guarantee every PC's safety. Keep your own backups of important data.

---

<p align="center">
  <img src="assets/logo.svg" width="40" alt="NexAiTech"><br>
  Made by <b>NexAiTech</b> · <a href="LICENSE">MIT License</a>
</p>
