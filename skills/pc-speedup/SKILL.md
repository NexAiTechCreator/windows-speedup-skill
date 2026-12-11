---
name: pc-speedup
description: Safely speed up a Windows PC. Runs a read-only system scan, asks the user personalized questions based on the scan, then proposes and applies small, reversible, approved changes one at a time. Use when the user wants a faster, more responsive Windows computer (boot time, gaming, development, creative work, general lag).
---

# PC Speedup (Windows)

If the repository's `AGENTS.md` is available, follow it too. The rules below always apply, even when this skill folder was copied somewhere on its own, e.g. into an agent's skills folder:
- Never risk an unbootable or broken system. Every change must be documented, reversible, and approved by the user.
- Prefer the simplest built-in solution. Don't change anything just to change it.
- Never store or publish personal data. Ask only about how the PC is used, never about the person.
- **Never:**
  - disable Defender, Windows Update, UAC, or other security features
  - use registry cleaners or "debloat everything" scripts
  - disable services in bulk
  - delete system files, WinSxS, or drivers by hand
  - touch the BIOS/UEFI, firmware, overclocking, or voltages
  - install CPU or chipset drivers
  - search for, install, or explain Windows system updates
  - change GPU vendor panel settings
  - kill or restart Explorer
  - apply anything without the user's approval and a restore point

## Step 1: Scan (read-only)

Run the scan before anything else. It changes nothing.

**How to run scripts (every agent):**
- Always use Windows PowerShell 5.1: `powershell -NoProfile -ExecutionPolicy Bypass -File <script>`. Don't use `pwsh` (PowerShell 7), because some Windows modules, such as Appx, behave differently there.
- Run each script once and read its output. Don't wrap scripts in new windows.

**Administrator check:** The scan reports `IsAdmin`. If it is false, it also prints a line starting with "Not running as Administrator". Without Administrator rights:
- these parts of the scan are missing:
  - boot times and boot slowdowns
  - disk wear and temperature
  - the Windows temp folder size
- nothing can be applied directly, because creating a restore point needs elevation.

In that case, don't ask the user to reopen the agent. Use `scripts/elevate.ps1` instead. It runs one script elevated after **one** Windows permission (UAC) prompt and prints the output back into your terminal. Right after the limited scan summary, ask:
- **Approve one Windows permission prompt for a full scan (recommended):** Then run `elevate.ps1 -Script "<skill-folder>/scripts/scan.ps1"`, following "Using `elevate.ps1` correctly" below.
- **Continue with the limited scan.**

Never start a separate elevated window yourself (`Start-Process -Verb RunAs`), and never run elevated commands one by one. That causes a prompt for every step, and the output doesn't come back. Always go through `elevate.ps1`, **at most one prompt per phase**.

**Using `elevate.ps1` correctly:**
- **Before running it, tell the user in your message**, in their language and quoting the question their Windows shows: "Windows will ask: *'Do you want to allow this app to make changes to your device?'* Click **Yes**. If you don't see that window, click the flashing shield icon on the taskbar. You have 2 minutes." Windows often opens this window **in the background** when an agent requests it. Users miss it unless you tell them.
- Give the command a long enough timeout in your terminal tool: at least the prompt time plus the script time, e.g. 10 minutes. If the tool kills the wrapper early, the elevated side notices and runs nothing. That is safe, but nothing gets done.
- Handle the exit codes:

  | Code | Meaning | What to do |
  |---|---|---|
  | 0 or the script's code | Done | Read the output |
  | 1 | The script crashed | Show the FAIL line |
  | 2 | Prompt declined | Nothing changed. Say so and stop |
  | 3 | A different account approved | Nothing changed. Explain and stop |
  | 4 | No answer in time | Nothing changed. Offer one retry, reminding them of the taskbar shield |
  | 5 | Still running | Show the output so far |

- If elevation fails twice, e.g. the prompt never appears, stop trying. Suggest the fallback: close the agent and reopen it with right-click → **Run as administrator**. Then no prompt is needed.

Never present missing data as good news. For example, don't say "boot looks fine" when boot data is unavailable.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill-folder>/scripts/scan.ps1"
```

`<skill-folder>` is the folder that contains this SKILL.md. When the skill is installed as a Claude Code plugin, that is `${CLAUDE_PLUGIN_ROOT}/skills/pc-speedup`.

It prints a summary and saves a JSON report to the output folder. In a cloned repo that is the git-ignored `output/` folder. In a plugin install it is `%LOCALAPPDATA%\pc-speedup\output`. Read the summary, and read the JSON for details.

Interpret the results:
- **Hardware:** Is something actually a bottleneck? Check for an HDD, low RAM (< 16 GB), disk < 15% free, RAM below its rated speed, or an old GPU driver.
- **Boot time:** On an SSD system, over ~30 s is worth investigating.
  - Use `LastBootPhasesSec` to find the slow phase. On a healthy SSD system, DriverInit, SmssInit, and ExplorerInit are each under ~3 s.
  - Use `BootSlowdowns` to name the culprits: apps, drivers, services, and devices. Rank them by frequency × delay.
  - One-off entries such as installers or updates right after a driver install are usually not worth acting on.
- **Hardware health:** Check `DiskHealth`, `StabilityEvents`, and `ProblemDevices`. Report any problem to the user before any tuning, because no software tweak fixes failing hardware. Look for:
  - disk errors or timeouts (e.g. stornvme/storahci id 11/129/153)
  - WHEA hardware errors
  - repeated unexpected shutdowns or blue screens
  - high disk wear or temperature
  - devices with problem codes

  Explain the likely cause in plain words and point to the safe next step: back up data, then check the manufacturer's firmware/driver page, cables or power. Don't flash firmware or change BIOS settings. Drivers are handled only in phase 2, within its limits (see AGENTS.md).
- **Temperatures:** `Temperatures` in the scan is a 10-second snapshot, usually taken while the PC is idle.
  - Windows keeps no temperature history. To catch spikes, offer to run `scripts/monitor-temps.ps1 -DurationSec 1200` while the user games or renders.
  - On many desktops, Windows does not expose CPU temperature. Say so honestly. CPU (and RAM) temperatures appear only if a hardware monitor such as LibreHardwareMonitor is already running.
  - Installing such a tool is the user's decision. Never install one silently.
  - Treat `CRITICAL` as a serious problem and report it first, before any tuning.

  How to explain each verdict (thresholds are in the script):

  | Verdict | Meaning | What to tell the user |
  |---|---|---|
  | `WARM_IDLE` | Warm while mostly idle: CPU ≥ 60 °C, GPU ≥ 55 °C, disk ≥ 55 °C | Cooling is weaker than it should be. Clean the dust from fans and filters, and check that the fans spin and that the fan curve isn't silent-only. If the PC is several years old, the thermal paste may need replacing. |
  | `HOT` | Peak reached CPU ≥ 80, GPU ≥ 83, disk ≥ 70, RAM ≥ 70 °C | Under heavy load this can be normal for some CPUs: Ryzen 7000+ and Intel 13th/14th gen are designed to run at ~90–95 °C. At light load it isn't. Check airflow, dust, and fans. An NVMe drive above 70 °C slows itself down, so a heatsink or better airflow helps. |
  | `CRITICAL` | Peak reached CPU ≥ 90, GPU ≥ 88, disk ≥ 80, RAM ≥ 85 °C, or thermal throttling was detected | Dangerous. The fan, pump, or cooler mount may be failing. Check it as soon as possible, and avoid heavy load until then. Throttling costs performance directly. |
  | CPU firmware speed-limit events > 0 | The CPU was slowed down by firmware, often for thermal or power reasons | Check cooling and the power plan. If temperatures look fine, it may be a power limit. |

  RAM rarely overheats. If no RAM sensor is available, mention it only when the case airflow looks poor.
- **Startup apps:** Count only those with `State = Enabled`. `Disabled` ones are already off.
- **Background load:** Heavy processes, third-party auto-start services, and updater tasks.
- **Settings:** Power plan, Game Mode, HAGS, fast startup, TRIM, pagefile.
- **Protected items:** Identify software that must not be touched: anti-cheat (Vanguard, FACEIT, EasyAntiCheat, BattlEye), security software, VPN/DNS/network tools, drivers, and anything the user clearly installed on purpose.

## Presenting the scan to the user

Most users are not technical and won't read long reports. Keep it short:
- Show **one line per area**, with a status icon: 🟢 fine, 🟡 worth improving, 🔴 problem. Cover at most 6 areas:
  - hardware
  - disk/hardware health
  - temperatures
  - boot time
  - background load
  - storage
- Put 🔴 items first. Explain them in one plain sentence: what it means and what to do.
- Only show numbers people understand, like "boot takes 43 s, should be ~20 s". No event IDs, phase names, or driver names unless the user asks.
- End with one line: "Ask me if you want the details." Keep the full findings for the plan.

## Words to use with users

Most users don't know technical terms. Never show them these words; use the plain version, translated into the user's language:

| Don't say | Say instead |
|---|---|
| UAC, elevation, elevated, RunAs | the Windows permission window ("Do you want to allow this app to make changes to your device?") |
| Administrator rights / admin shell | administrator permission |
| registry, HKCU / HKLM | Windows settings |
| Appx package, provisioned app | app that came with Windows |
| restore point | restore point: a saved state of Windows to go back to (explain once) |
| driver catalog, Windows Update API | Windows' driver list |
| exit code, stack trace, script names | what happened, in one plain sentence |

## Pause points: always wait for the user

Never move to the next step on your own. Stop your turn and wait for the user's reply at each of these points:
1. **After the scan summary and questions:** Put the summary and the questions in the **same message**, summary first, then stop. With the structured question tool, the summary is the text right before the question dialog.
2. **After showing the goals and plan:** Wait for the approval.
3. **After applying the changes:** Put the phase 1 summary and the driver question in the **same message**, summary first, then end your turn. Don't run any driver check, and don't start phase 2, until the user has answered.
4. **After the driver list:** Wait for the user's choice.

Don't continue into the next phase in the same turn. The user must have time to read each summary.

## Step 2: Ask usage questions

Make answering effortless.
- **Multiple choice:** If the agent has a structured question tool, use it. In Claude Code that is `AskUserQuestion`, which shows clickable options.
- **Otherwise:** Write numbered questions with lettered options, and tell the user they can reply briefly, e.g. "1a 2b,c 3a".
- Always allow "other" and "skip".
- Use **multi-select** for every question where more than one answer can be true: main use, startup apps, and pain points. Users often have several pain points, e.g. slow boot *and* FPS drops *and* slow Excel/Photoshop launches. Use single-select only for true either/or choices, such as keep vs. disable.
- Build the options from the scan:
  - Use cases from what is installed.
  - Startup apps from the apps actually found.
  - The pain point that matches the findings, listed first.
- Show the summary first, then ask.

Ask only about **how the computer is used**, never about the person. Do not ask for a name, email, age, location, job, accounts, or any other personal information. None of it is needed.

- Keep the questions short. Skip anything the scan already answers.
- Every question is optional. If the user skips a question, continue with the safest assumption: they might need it, so leave it untouched.

Speak in the user's language, the language they use with you. The questions below are a template written in English. Translate them naturally into the user's language and personalize them using the scan results. Name the apps, hardware, and numbers you actually found, and skip questions the scan already answers. Ask them together in one message, briefly.

1. **Main use:** "What do you use this computer for most?" Offer examples that fit what you saw installed:
   - Gaming: competitive (Valorant, CS2, League of Legends, Fortnite) or AAA/single-player (Cyberpunk 2077, Elden Ring)
   - Streaming / recording: OBS, Streamlabs, NVIDIA ShadowPlay
   - Software development: VS Code, Visual Studio, JetBrains IDEs, UltraEdit, Docker/WSL
   - Graphic design: Photoshop, Illustrator, Figma, Affinity, GIMP
   - Video editing: Premiere Pro, DaVinci Resolve, After Effects, CapCut
   - 3D / CAD / game dev: Blender, AutoCAD, SolidWorks, Unity, Unreal Engine
   - Music production: FL Studio, Ableton Live, Cubase
   - AI / data: local LLMs, Stable Diffusion, Python/Jupyter
   - Office and browsing: Office, browsers, video calls (Teams, Zoom)
2. **Must-keep startup apps:** "Which programs do you want to start automatically at boot?" Use the enabled startup apps found in the scan as the examples, e.g. Steam, Discord, Photoshop.
3. **What to speed up:** "What would you like to be faster or improved?" Phrase it positively, for everyone, not only for people with a problem. Make it multi-select, and add the measured value to an option when it is relevant, e.g. "Boot (now 43 s)". Typical options:
   - boot and login
   - game FPS and smoothness
   - opening apps and files (Excel, Photoshop, VS Code, ...)
   - everyday responsiveness: browser, switching windows
   - builds, renders, exports
4. Only if relevant: ask about anything unusual the scan found, e.g. "X is set to start at boot. Do you use it?"
5. **Built-in Windows apps:** Ask **one question per app**, so each app gets its own decision. Each question is single-select:
   - **Keep:** leave it as it is. List this option first; it is the default.
   - **Turn off:** no auto-start, no background activity. The app stays installed. Offer this only for apps that start or run in the background, e.g. Widgets, Teams, Phone Link, Game Bar, OneDrive.
   - **Remove:** uninstall it. It can be reinstalled from the Microsoft Store.

   Turning off and removing exclude each other, which is why each app is one single-select question rather than two lists of checkboxes.

   Rules:
   - List only apps from `BuiltInApps` in the scan. Never ask about apps that aren't installed.
   - Never ask about `Remove = Keep` apps, e.g. Xbox sign-in components.
   - Put the `Note` of `Caution` apps in the option description. For example: "Xbox app: needed for PC Game Pass".
   - Match the user's main use. For a gamer, warn before removing Xbox apps.
   - Ask apps that are running or run in the background first.
   - Apps that don't run in the background only need a remove-or-keep decision, e.g. Sound Recorder, Dev Home, Solitaire. Put them in a **single multi-select "Remove which?" checklist**, 4 per question. Unchecked means keep. Ask per-app three-way questions only for apps that can run in the background.
   - The question tool takes 4 questions per call, so use as many consecutive calls as needed.
   - In the text fallback, list every app on one line with its choices, e.g. `Phone Link: [keep] [turn off] [remove]`. The user can reply in one line, e.g. "Phone Link remove, Widgets turn off".

6. **Temporary files:** Use `TempSizesMB` from the scan. Explain in one plain sentence: "Programs leave temporary files behind. Deleting them is safe; files in use are skipped." Give the total size, and be honest about the gain: it frees disk space, but it rarely makes the PC faster. Options: **Keep** / **Delete**. Ask only if the total is over ~500 MB.
   - Delete only files older than 24 hours. Skip files that are in use, and never follow links or junctions.
   - Never touch the Windows Update download cache (`SoftwareDistribution`). Deleting it can break an update in progress, so don't offer it.

7. **Visual effects:** Use `Animations` and `Transparency`. Options: **Keep** / **Turn off animations and transparency**. Be honest: on a strong PC the gain is barely noticeable, while on older or low-end PCs it feels snappier. Never use "Adjust for best performance" in System Properties. It also turns off font smoothing and thumbnails, which makes Windows look broken.
8. **Gaming settings** (only if the user games):
   - **Game Mode:** Options: **On (recommended)** / **Off**. It prioritizes the game and pauses Windows Update installs while playing.
   - **HAGS** (hardware-accelerated GPU scheduling): Options: **Keep** / **On** / **Off**. It can slightly lower latency, and it is required for DLSS Frame Generation. On some games and older drivers it causes stutter. It needs a reboot.
9. **Power plan:** Show the active plan. Options:
   - **Keep**
   - **High performance**
   - **Ultimate performance:** If `UltimatePlanInstalled` is false, it is enabled with the documented command `powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61`.

   Be honest. Ultimate gives at most a few % in some workloads, and it uses more power and heat at idle, because it disables the CPU's power-saving states. On a laptop (`IsLaptop`), recommend Balanced and warn that battery life drops sharply.
10. **Fast startup:** Explain it simply. Windows partly hibernates on shutdown, so turning the PC on is faster. A restart is a full boot either way. Options: **Keep on (recommended for boot speed)** / **Turn off**. Turning it off can help with driver glitches, dual-boot setups, or updates that don't finish, but powering on gets a bit slower.
11. **Notifications and tips:** Use `TipsAndSuggestionsOn`. Options:
    - **Keep**
    - **Turn off tips and ads:** Windows tips, suggestions, Start menu recommendations, lock screen "fun facts", and the setup nag screens. Notifications from apps stay on.
    - **Turn off tips and app notifications too:** Warn that messages from Discord, mail, etc. won't show.

12. **Taskbar cleanup:** Use `TaskbarSearch` and `TaskViewButton`. Make it multi-select, and list only items that are currently shown:
    - **Search box:** Search still opens with the Windows key, just type.
    - **Task View button:** Win+Tab still works.

    Be realistic. Hiding buttons barely changes speed on its own; it mainly gives a cleaner taskbar. Say this once, near the end of the questions: "Each of these small steps has a small effect on its own. Together they reduce background load. On older PCs or PCs with ≤ 8 GB RAM, that can be noticeable. On a strong PC it mostly means less clutter." Never promise a big speedup from small tweaks.

13. **Right-click menu** (Windows 11 only): Use `ContextMenu`. Options: **Keep the Windows 11 menu** / **Classic menu**.
    - The classic menu shows every option immediately, with no "Show more options" step, and it opens a bit faster.
    - It is a per-user setting: one registry key under HKCU, `{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32` with an empty default value. To undo, delete that key.
    - It takes effect after the user signs out and back in, or restarts. Never kill or restart Explorer yourself, because that closes the user's open folder windows. Just tell the user. The same applies to the taskbar changes.
    - Be honest that this is undocumented. A future Windows update could ignore it. If that happens, the menu simply returns to the Windows 11 style; nothing breaks.

**Ask everything in one round.** Ask all questions, including follow-ups (which apps to measure, built-in apps), in consecutive question dialogs without stopping in between. The question tool takes at most 4 questions per call, so use two calls if needed. Then go straight to goals and the plan.

## Step 3: Set goals

Turn the answers into **measurable goals**. Each goal has:
- a metric
- the current value (baseline)
- a realistic target for this hardware
- how it will be measured

Show the goals as a short table, so both you and the user know what success looks like. Example:

| Goal | Now | Target | Measured by |
|---|---|---|---|
| Boot time | 43 s | ≤ 20 s | Windows boot log (scan) |
| Game smoothness | 2.1 GB RAM and 4% CPU used in the background | Lower background load, no stutter | Scan + the user's in-game FPS counter |
| App launch | Excel opens in ~6 s | ≤ 3 s | Timed launch, before and after |

Rules:
- If the user chose "opening apps and files", ask one follow-up question, multi-select: "Which apps should we measure?"
  - Build the options from `MeasurableApps` in the scan. These are apps actually installed. Pick the ones that fit the user's main use first.
  - Allow "other", so the user can name any app.
  - Measure each chosen app once.
- To measure app launch time, use `scripts/measure-launch.ps1 -Path "<app.exe>"`. It times until the main window appears, then closes only what it started. The app must be closed beforehand; ask the user to close it if it is running, and never close it yourself. The time to the window appearing is a proxy: heavy apps may need a few more seconds before they are fully usable.
- Base targets on the hardware. An SSD system can boot in ~15–20 s, an HDD system can't.
- **If a value is already good, say so and set the goal to "keep as is".** Don't change things just to change them.
- Targets are goals, not promises. If one can't be reached safely, say so honestly.
- Plan only steps that serve these goals.

## Step 4: Plan

Build a short plan ordered by expected impact. For each item, give:
- **What** will change, and why it helps this user's main use
- **Expected gain:** high, medium, or low
- **Risk:** none, low, or medium. Never propose high-risk items.
- **Undo:** the exact steps to revert

Show the goals and the whole plan **once**, and ask for **one approval** for all of it. Don't ask again for each step. The user's answers to the questions are already their decisions; the plan only adds the safety details. If the user wants to drop an item, remove it and continue.

## Step 5: Apply

- **Not elevated? One script, one prompt:** Write all approved changes into **one** script, `<output>/apply-<time>.ps1`, then run it with `elevate.ps1 -Script <that file>`. The user sees one permission prompt for the whole phase. The script must:
  - start with `$ErrorActionPreference = 'Stop'`
  - create the restore point first (see below), and stop if that fails
  - back up each setting before changing it
  - print `OK <step>` or `FAIL <step>` for every step, and stop at the first failure
  - use explicit paths for per-user folders (e.g. the user's `%TEMP%` passed in), never rely on the elevated environment.

  If the user declines the prompt (exit code 2), nothing was changed. Say so and stop. Exit code 3 means a different account approved the prompt: explain that and stop. Never apply changes without a restore point.
- If the shell is already elevated, `elevate.ps1` runs the script directly, with no prompt.
- Before the first change, create a restore point: `Checkpoint-Computer -Description "pc-speedup" -RestorePointType MODIFY_SETTINGS`. This needs an elevated shell.
  - Windows allows only one restore point per 24 hours. To get a fresh one anyway, use the documented override:
    1. Set the DWORD `SystemRestorePointCreationFrequency` = 0 under `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore`.
    2. Create the restore point.
    3. Delete the value again if it didn't exist before.
  - Verify the new point exists. If System Protection is off, tell the user and ask before turning it on.
- Before changing a registry value or setting, back up its current value to `output/backups/`.
- Apply all approved changes in one run, but internally one at a time. Verify each change before the next one. If something fails or behaves unexpectedly, stop, report it, and don't continue blindly.
- Keep the details (what was done, what was skipped, undo steps) in `output/backups/<time>/UNDO.md`. Don't put them in the chat.

## Step 6: Phase 1 summary and measurement

Keep the summary **very short**: at most 5–6 lines plus one table. Users don't read long reports.
- The table shows the goals: now, result, and status (✅ reached, 🟡 improved, ❌ unchanged, ⏳ after restart).
- In one line each, mention only:
  - anything skipped for safety
  - anything that needs a restart
  - where the undo notes are
- If the user chose game FPS, say clearly: "Windows game settings are done. The real FPS gain comes from the in-game graphics settings." Don't give GPU-vendor (NVIDIA/AMD) panel instructions. The agent can't apply those, and written guides go out of date.

Then ask one question, with the structured question tool like all the others, never as plain text when the tool exists: **"Should I check your drivers?"** Explain that this question only chooses how to check: nothing is installed now, and the user will choose what to update afterwards. Options:
- **Detailed check (about 1–2 minutes, uses the internet):** Searches the Windows Update driver catalog for newer graphics, sound and network drivers, shows the download size, and lets the user install the ones they choose.
- **Quick check (a few seconds, no internet):** Looks at how old the drivers are and gives advice only.
- **No, not needed**

# Phase 2: Drivers

Only graphics, sound, and network (Ethernet and Wi-Fi) drivers. Never CPU, chipset, BIOS, or firmware. Windows Update itself (system updates) is never searched, installed, or explained.

**Quick check:** Run `scripts/drivers-scan.ps1` (offline). Report each driver's age in one line. Suggest updating from the device maker's site, or with the detailed check, when a graphics driver is older than ~6 months or another driver is older than ~2 years. Install nothing.

**Detailed check:** Run `scripts/drivers-scan.ps1 -Mode Online`. It lists only catalog drivers that are **newer** than the installed ones. Older catalog drivers are skipped and reported.
- If there are none, say the drivers are up to date and finish.
- Otherwise ask one multi-select question that lists each driver (device, installed date → new date, size). Add the **total download size** and the note: "Depending on your internet speed, the download may take a while."
- Install the chosen ones in one elevated run, with one prompt. Put the restore point and `drivers-install.ps1 -UpdateId <ids>` into one script and run it with `elevate.ps1`. If the shell is already elevated, call them directly. The install goes one driver at a time and stops on the first failure.
- Say if a restart is needed.

**End of phase 2:** Give a short summary. Close with exactly one sentence recommending Windows Update, e.g. "It's also a good idea to run Windows Update." Don't search for, install, or explain updates.
