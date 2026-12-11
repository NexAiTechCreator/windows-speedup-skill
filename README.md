# pcspeedup

An AI agent skill that makes a Windows PC faster, step by step and safely, without breaking anything.

It scans the PC read-only, asks a few clickable questions about how you use it, sets measurable goals (e.g. "boot: 43 s → 20 s"), and then applies only the changes you approved, after creating a restore point. It works with Claude Code and with any agent that reads `AGENTS.md`.

## How it works

**Phase 1: Cleanup and settings**
1. **Scan (read-only):** Hardware, disk health, temperatures, boot time and what slows it down, startup apps, built-in Windows apps, and settings.
2. **Questions:** Main use, what to speed up, startup apps, built-in apps (keep / turn off / remove), visual effects, gaming settings, power plan, tips and ads, taskbar, and right-click menu. Only things that exist on your PC are asked about.
3. **Goals and plan:** Each change comes with its expected gain, risk, and undo steps. You approve the whole plan once.
4. **Apply:** A restore point and backups are created first. Changes are applied one at a time, each verified, and the run stops on any error.
5. **Short summary:** Goals compared with the results.

**Phase 2: Drivers (optional)**
- Graphics, sound, and network drivers only.
- A detailed check searches the Windows Update driver catalog. Only versions newer than the installed ones are offered.

## What it never does

- Disable Defender, Windows Update, UAC, or other security features.
- Use registry cleaners or "debloat everything" scripts.
- Disable services in bulk.
- Touch the BIOS/UEFI, firmware, overclocking, or CPU/chipset drivers.
- Install or explain Windows (system) updates.
- Change GPU vendor panel settings.
- Apply anything without your approval.

## Use it

**Claude Code:** Open this folder, or copy `skills/pc-speedup` to `~/.claude/skills/`, and say "speed up my PC".

**Other agents:** Point the agent at `AGENTS.md`.

**Scripts only:** Run them in PowerShell (Windows 10/11, PowerShell 5.1+). Applying changes and installing drivers needs an elevated (Administrator) shell.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File skills/pc-speedup/scripts/scan.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File skills/pc-speedup/scripts/monitor-temps.ps1 -DurationSec 1200
powershell -NoProfile -ExecutionPolicy Bypass -File skills/pc-speedup/scripts/drivers-scan.ps1 -Mode Online
```

| Script | What it does |
|---|---|
| `scan.ps1` | Full read-only system scan |
| `monitor-temps.ps1` | Logs temperatures over time, e.g. while gaming |
| `measure-launch.ps1` | Measures how long an app takes to open |
| `drivers-scan.ps1` | Driver age check (offline) or catalog check (online) |
| `drivers-install.ps1` | Installs only the drivers you chose |

## Privacy

Scan reports and backups are written to `output/`, which is git-ignored. User names in paths are masked. Nothing is sent anywhere, except the optional online driver check, which queries the Windows Update driver catalog.

## Disclaimer

Use at your own risk. The skill is built to be cautious: restore point first, backups, reversible changes. Still, no tool can guarantee every PC's safety. Keep your own backups of important data.

## License

MIT
