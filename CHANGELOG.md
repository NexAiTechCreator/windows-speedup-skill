# Changelog

## 1.1.0 (2026-12-11)

Stability and usability release. Resolves all known issues from the 1.0.x series.

- **No need to start the agent as Administrator:** Each phase asks for Windows permission once, and the result comes straight back to the agent. Works reliably across agents, including Antigravity.
- **Clearer for everyone:** The agent uses plain language with users, with no technical jargon. Messages tell users exactly what they will see on screen and what to click.
- **Safer by design:**
  - The full safety rules travel with the skill itself.
  - Unanswered permission requests are cancelled safely.
  - Nothing runs without a restore point and the user's approval.
- **More accurate scans** across hardware and setups: desktops with a UPS, newer NVIDIA drivers, third-party antivirus, and non-administrator sessions.

## 1.0.3 (2026-12-11)

- **Permission prompt never appeared in Antigravity:** Antigravity runs its agent terminals inside a Windows *job object*, where an elevation request fails instantly.
  - `elevate.ps1` now starts its launcher through WMI, outside the agent's job (verified), and shows the real Windows error if elevation still fails.
  - Windows may still open the prompt in the background, as a flashing shield button on the taskbar.
  - `elevate.ps1` no longer blocks on the prompt. It waits up to 2 minutes, then cancels safely.
  - If the prompt is approved later, or the agent killed the wrapper, the elevated side exits **without running anything**.
  - New exit codes: 4 (no answer, nothing run) and 5 (still running).
- **SKILL.md:**
  - The agent warns the user about the taskbar shield *before* elevating.
  - The agent uses a long enough command timeout.
  - The agent falls back to "run as administrator" after two failures.
- **SKILL.md is now self-contained:** The full safety "never" list is inside the skill. It still applies when only the skill folder is copied, e.g. into Antigravity's skills folder, without `AGENTS.md`.

Robustness fixes found in a review for agent and environment differences:
- **Laptop detection:** Now uses the chassis type. Desktops with a USB UPS were misdetected as laptops because the UPS reports a battery.
- **`elevate.ps1`:** A crash inside the elevated script is now reported as `FAIL` with exit code 1, instead of looking like a declined prompt.
- **NVIDIA temperatures:** Fall back to newer and simpler `nvidia-smi` queries if a driver drops the old field name.
- **No more raw error text** on PCs with third-party antivirus (Defender cmdlets) or without physical network adapters.
- **SKILL.md:**
  - Always run scripts with Windows PowerShell 5.1, not `pwsh`.
  - Never kill or restart Explorer. Taskbar and right-click menu changes apply after sign-out.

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
