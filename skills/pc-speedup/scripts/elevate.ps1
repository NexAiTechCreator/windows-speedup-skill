<#
.SYNOPSIS
    Runs one script with Administrator rights after ONE Windows permission (UAC) prompt,
    and prints its output back in the calling (non-elevated) terminal.

.DESCRIPTION
    Agents usually run in a normal, non-elevated terminal. A separately elevated window does
    not send its output back, and running many elevated commands would show many prompts.
    This wrapper solves both: it starts a single elevated, hidden PowerShell that runs the
    target script, writes all output to a log file, and waits. Then it prints the log here
    and returns the script's exit code.

    If the shell is already elevated, the script runs directly and no prompt is shown.

    Safety: the elevated process must belong to the same Windows user. If someone enters
    another account's credentials in the prompt, per-user (HKCU) changes would land in the
    wrong profile, so the run is refused (exit code 3).

    Exit codes: the target script's own exit code, 2 = prompt declined or failed, 3 = different user.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File elevate.ps1 -Script .\scan.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File elevate.ps1 -Script .\drivers-install.ps1 -Arguments '-UpdateId <id1>,<id2>'
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Script,
    [string]$Arguments = '',   # passed to the script as-is, e.g. '-Mode Online' or '-UpdateId id1,id2'
    [string]$OutDir
)

$Script = (Resolve-Path $Script).Path
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) { Invoke-Expression "& '$($Script.Replace("'", "''"))' $Arguments"; exit $LASTEXITCODE }

if (-not $OutDir) {
    $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    $repoRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $scriptDir))
    $OutDir = if (Test-Path (Join-Path $repoRoot 'AGENTS.md')) { Join-Path $repoRoot 'output' } else { Join-Path $env:LOCALAPPDATA 'pc-speedup\output' }
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$log = Join-Path $OutDir "elevated-$stamp.log"
$codeFile = Join-Path $OutDir "elevated-$stamp.exitcode"
$mySid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value

function ConvertTo-PsLiteral([string]$s) { "'" + $s.Replace("'", "''") + "'" }

# The command the elevated process runs: identity check, then the script with all output streams to the log
$inner = @"
`$ErrorActionPreference = 'Continue'
`$code = 0
if ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value -ne $(ConvertTo-PsLiteral $mySid)) {
    'REFUSED: the permission prompt was approved with a different Windows account. Per-user settings would go to the wrong profile.' | Out-File -FilePath $(ConvertTo-PsLiteral $log) -Encoding utf8
    `$code = 3
} else {
    & $(ConvertTo-PsLiteral $Script) $Arguments *>&1 | Out-File -FilePath $(ConvertTo-PsLiteral $log) -Encoding utf8 -Width 400
    if (`$LASTEXITCODE) { `$code = `$LASTEXITCODE }
}
`$code | Out-File -FilePath $(ConvertTo-PsLiteral $codeFile) -Encoding ascii
"@
$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($inner))

"Waiting for the Windows permission prompt (UAC). Click 'Yes' to continue..."
try {
    $p = Start-Process -FilePath 'powershell.exe' -Verb RunAs -WindowStyle Hidden -Wait -PassThru `
        -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $encoded
} catch {
    'The permission prompt was declined or could not be shown. Nothing was run.'
    exit 2
}

if (Test-Path $log) { Get-Content -Path $log -Encoding UTF8 }
$code = if (Test-Path $codeFile) { [int](Get-Content $codeFile | Select-Object -First 1) } else { 2 }
Remove-Item $codeFile -ErrorAction SilentlyContinue
"(elevated run finished, exit code $code, log: " + ($log -replace [regex]::Escape("$env:USERNAME"), '<user>') + ")"
exit $code
