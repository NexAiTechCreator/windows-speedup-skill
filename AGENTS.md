# AGENTS.md

## Goal

Make a Windows PC as fast and responsive as it can safely be. The work will later be packaged as reusable scripts plus an agent skill and may be published as a **public GitHub repository**.

## How to use (for any agent)

When a user asks to speed up their PC, follow `skills/pc-speedup/SKILL.md`:
1. Run the read-only scan.
2. Ask usage questions in the user's language.
3. Set measurable goals.
4. Plan.
5. Apply approved changes.
6. Measure the results against the goals.

Repository layout:
- `AGENTS.md`: goal and rules (this file). `CLAUDE.md` imports it.
- `skills/pc-speedup/SKILL.md`: the step-by-step workflow.
- `skills/pc-speedup/scripts/`: generic PowerShell scripts. `scan.ps1`, `monitor-temps.ps1`, `measure-launch.ps1`, and `drivers-scan.ps1` are read-only. `drivers-install.ps1` installs the drivers the user chose. `elevate.ps1` runs one script elevated after a single UAC prompt and returns its output; never elevate step by step.
- Phases: phase 1 covers cleanup and settings. Phase 2 covers drivers and is optional (see SKILL.md).
- `output/`: local scan reports and backups. Git-ignored, never committed. Plugin installs use `%LOCALAPPDATA%\pc-speedup\output` instead.
- `.claude-plugin/`: Claude Code plugin and marketplace manifests.
- `assets/`: logo and banner.
- `.github/`: CI (PSScriptAnalyzer), issue and PR templates.

## Rules

### 1. Language
- Talk to the user in **Turkish**.
- Write everything in the repository in **English**: this file, scripts, comments, skill files, docs, commit messages. The only exceptions are translated READMEs, e.g. `README.tr.md`.

### 2. Simplest solution first
- For every change, pick the simplest approach that works: built-in Windows tools and settings (PowerShell, `powercfg`, Settings, Task Manager) before third-party tools.
- One change, one purpose. No bundled "mega tweak" scripts.
- If a change gives no measurable or noticeable gain, don't make it.

### 3. Safety first: never push Windows past its limits
Before **every** change, explicitly check and state:
- **Could this stop the PC from booting, crash it, or break Windows Update, networking, drivers, or sign-in?** If yes or unsure, don't do it, or ask the user with the risk spelled out.
- **How is it undone?** Every change must have a documented, tested way to undo it.
- **Is it supported?** Prefer documented settings over undocumented registry hacks.

Required practices:
- Create a **System Restore point** before the first change of a session.
- Back up any registry key or setting before modifying it (export to a backup file).
- Measure before and after (boot time, idle RAM/CPU, disk usage, etc.).
- Ask all questions first, then show the whole plan and get one approval for it. Apply the changes in one run, internally one at a time: verify each one and stop on any error.

Never do the following:
- Disable or remove Windows Defender, Windows Update, UAC, or security features.
- Delete system files, WinSxS contents, or drivers by hand.
- Use "registry cleaners" or third-party "debloat everything" scripts.
- Disable services in bulk, or disable any service whose dependencies aren't understood.
- Touch BIOS/UEFI, overclocking, voltages, or firmware.
- Install drivers from anywhere except the Windows Update driver catalog. Install only graphics, sound, and network drivers, only versions newer than the installed ones, and only after a restore point. Never install CPU, chipset, BIOS, or firmware updates.
- Search for, install, or explain Windows (system) updates. At most, recommend running Windows Update in one sentence.
- Change or explain GPU vendor panel settings (NVIDIA, AMD, Intel).
- Edit boot configuration (`bcdedit`) except for documented, reversible options with user approval.

### 4. Public-ready and privacy-safe
- Never save personal or machine-specific data in the repository: usernames, emails, hostnames, serial numbers, product keys, IP/MAC addresses, Wi-Fi names, paths containing a user name, installed-software lists, logs, or scan output.
- Scripts must be generic: use environment variables (`$env:USERPROFILE`, `$env:SystemDrive`) instead of hard-coded paths.
- Machine scan results and backups go to a local folder that is ignored by git (e.g. `output/`, listed in `.gitignore`), never committed.
- Review every file for private data before any commit or push.
- Ask users only about how they use the computer: main use, must-keep apps, what feels slow. Never ask for personal information such as name, email, age, location, job, or accounts. Usage questions are optional. If a question is skipped, assume the safest option and leave the item untouched.

## Workflow

1. **Analyze** (read-only): hardware, disk, startup apps, services, power plan, resource usage.
2. **Goals**: turn the user's answers into measurable targets (baseline, then target). If a value is already good, keep it as is.
3. **Plan**: list the proposed changes that serve the goals, with expected gain, risk level, and undo steps.
4. **Approve**: the user approves the whole plan once.
5. **Apply**: restore point, then backup, then change, then verify.
6. **Measure**: compare the results with the goals; revert anything that didn't help.
7. **Package**: turn proven steps into generic, documented scripts and a skill.
