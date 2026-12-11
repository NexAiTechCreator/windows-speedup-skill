# Changelog

## 1.0.2 (2026-12-11)

- You no longer need to start the agent as Administrator. The new `elevate.ps1` runs a whole phase (full scan, apply, or drivers) elevated after **one** Windows permission prompt, and prints the output back into the agent's terminal. Previously, some agents opened separate elevated windows that prompted at every step and lost the output.
- Safety: the elevated run is refused if the prompt is approved with a different Windows account, because per-user settings would land in the wrong profile.

## 1.0.1 (2026-12-11)

- Non-Administrator runs: the scan reports `IsAdmin`, shows a clear notice instead of raw "access denied" errors, and the agent explains what is missing and offers to reopen as Administrator. Changes are never applied without Administrator rights.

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
