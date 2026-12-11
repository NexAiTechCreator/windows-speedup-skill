# Contributing

Thanks for helping! The project lives by three rules, and every change must respect them (see [AGENTS.md](AGENTS.md)):

1. **Safety first:** Nothing may risk an unbootable or broken Windows. Every change must be reversible and approved by the user.
2. **Simplest solution:** Use built-in Windows tools and documented settings over hacks.
3. **Privacy:** No personal or machine-specific data in the repo. Scan output stays in the git-ignored `output/` folder.

## Good first contributions

- Test on another Windows version, language, or agent, and report the results in an issue.
- Add a built-in app to the catalog in `scan.ps1` (with its `Remove` safety level and a note).
- Improve the wording of the questions in `SKILL.md`.

## Before opening a pull request

- Keep scripts **ASCII-only** and compatible with **Windows PowerShell 5.1**.
- Be careful with culture: on Turkish Windows, case-insensitive matching treats `I`/`i` differently. Use `.ToLowerInvariant()` before comparing.
- Make read-only scripts truly read-only.
- Run the scan locally and make sure nothing from `output/` is staged.
- CI runs PSScriptAnalyzer. Errors fail the build.

All repository text is in **English**. The agent itself talks to users in their own language.
