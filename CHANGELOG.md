# Changelog

## 1.0.0 (2026-12-11)

First public release.

- **Phase 1, cleanup and settings:**
  - Read-only scan covering hardware, disk health, temperatures, boot analysis, startup apps, built-in apps, and settings.
  - Clickable usage questions, measurable goals, and a single approval.
  - Restore point and backups before applying anything.
- **Phase 2, drivers (optional):** Graphics, sound, and network drivers only. The quick check runs offline; the detailed check uses the Windows Update driver catalog and offers only drivers newer than the installed ones.
- **Pause points:** The agent waits for the user after every summary.
- **Scripts:** `scan.ps1`, `monitor-temps.ps1`, `measure-launch.ps1`, `drivers-scan.ps1`, `drivers-install.ps1`.
- **Tested with:** Claude Code and Antigravity, on Windows 11 (Turkish locale).
