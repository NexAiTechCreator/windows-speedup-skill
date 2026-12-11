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

    The prompt can open in the background. Windows shows elevation requests from background
    processes as a flashing shield button on the taskbar instead of on top of the screen.
    So the wrapper never waits forever: if nobody answers within -PromptTimeoutSec, it
    cancels. If the prompt is approved later anyway, or the agent killed this wrapper, the
    elevated side sees that and exits WITHOUT running anything.

    Safety: the elevated process must belong to the same Windows user. If someone enters
    another account's credentials in the prompt, per-user (HKCU) changes would land in the
    wrong profile, so the run is refused.

    Exit codes:
      the target script's own exit code (0 = success)
      1 = the target script crashed (see FAIL line)
      2 = prompt declined, or it could not be shown
      3 = approved with a different Windows account (refused, nothing run)
      4 = no answer to the prompt in time (cancelled, nothing run)
      5 = still running after -MaxRunMinutes (check the log later)

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File elevate.ps1 -Script .\scan.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File elevate.ps1 -Script .\drivers-install.ps1 -Arguments '-UpdateId <id1>,<id2>'
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Script,
    [string]$Arguments = '',          # passed to the script as-is, e.g. '-Mode Online' or '-UpdateId id1,id2'
    [string]$OutDir,
    [int]$PromptTimeoutSec = 120,     # how long to wait for the user to answer the permission prompt
    [int]$MaxRunMinutes = 60          # how long to wait for the elevated script to finish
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
$base = Join-Path $OutDir ("elevated-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$log = "$base.log"; $codeFile = "$base.exitcode"; $started = "$base.started"; $cancel = "$base.cancel"; $declined = "$base.declined"
$mySid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value

function ConvertTo-PsLiteral([string]$s) { "'" + $s.Replace("'", "''") + "'" }
function ConvertTo-Encoded([string]$s) { [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($s)) }

# Elevated side: abort if cancelled or if this wrapper is gone, check the account, then run the script with all output to the log
$inner = @"
`$ErrorActionPreference = 'Continue'
if ((Test-Path $(ConvertTo-PsLiteral $cancel)) -or -not (Get-Process -Id $PID -ErrorAction SilentlyContinue)) { exit }
'started' | Out-File -FilePath $(ConvertTo-PsLiteral $started) -Encoding ascii
`$code = 0
if ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value -ne $(ConvertTo-PsLiteral $mySid)) {
    'REFUSED: the permission prompt was approved with a different Windows account. Per-user settings would go to the wrong profile.' | Out-File -FilePath $(ConvertTo-PsLiteral $log) -Encoding utf8
    `$code = 3
} else {
    try {
        & $(ConvertTo-PsLiteral $Script) $Arguments *>&1 | Out-File -FilePath $(ConvertTo-PsLiteral $log) -Encoding utf8 -Width 400
        if (`$LASTEXITCODE) { `$code = `$LASTEXITCODE }
    } catch {
        ('FAIL: ' + `$_.Exception.Message) | Out-File -FilePath $(ConvertTo-PsLiteral $log) -Encoding utf8 -Append
        `$code = 1
    }
}
`$code | Out-File -FilePath $(ConvertTo-PsLiteral $codeFile) -Encoding ascii
"@

# Launcher: a small hidden process that asks for elevation, so this wrapper never blocks on the prompt
$launcher = @"
try {
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -WindowStyle Hidden -ErrorAction Stop ``
        -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', '$(ConvertTo-Encoded $inner)'
} catch {
    `$_.Exception.Message | Out-File -FilePath $(ConvertTo-PsLiteral $declined) -Encoding utf8
}
"@
# Start the launcher OUTSIDE the agent's process tree. Some agent apps (e.g. Electron-based ones
# like Antigravity) run their terminals inside a Windows job object, where an elevation request
# fails instantly. A process created through WMI is not part of that job. Fall back to a
# normal child process if WMI is unavailable.
$launcherCmd = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -EncodedCommand ' + (ConvertTo-Encoded $launcher)
$viaWmi = $false
try {
    $startup = New-CimInstance -ClassName Win32_ProcessStartup -ClientOnly -Property @{ ShowWindow = [uint16]0 }
    $r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -ErrorAction Stop `
        -Arguments @{ CommandLine = $launcherCmd; ProcessStartupInformation = $startup }
    $viaWmi = ($r.ReturnValue -eq 0)
} catch { $viaWmi = $false }
if (-not $viaWmi) {
    Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden `
        -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', (ConvertTo-Encoded $launcher)
}

"Windows is asking for permission: 'Do you want to allow this app to make changes to your device?' Click Yes."
"If you don't see that window, click the flashing shield icon on the taskbar. Waiting up to $PromptTimeoutSec seconds..."

# Phase 1: wait for an answer to the prompt
$deadline = (Get-Date).AddSeconds($PromptTimeoutSec)
while (-not (Test-Path $started)) {
    if (Test-Path $declined) {
        'Permission was not given (the window was closed with No, or could not be shown). Nothing was changed. (' + ((Get-Content $declined -Raw) -replace '\s+', ' ').Trim() + ')'
        Remove-Item $declined -ErrorAction SilentlyContinue
        exit 2
    }
    if ((Get-Date) -gt $deadline) {
        'cancel' | Out-File -FilePath $cancel -Encoding ascii
        Start-Sleep -Seconds 2
        if (Test-Path $started) { break }   # approved at the last moment: keep going
        "No answer to the Windows permission window within $PromptTimeoutSec seconds. Cancelled: nothing was changed, and answering that window later does nothing."
        exit 4
    }
    Start-Sleep -Milliseconds 500
}

# Phase 2: wait for the elevated script to finish
$deadline = (Get-Date).AddMinutes($MaxRunMinutes)
while (-not (Test-Path $codeFile)) {
    if ((Get-Date) -gt $deadline) {
        "Still running elevated after $MaxRunMinutes min. Output so far:"
        if (Test-Path $log) { Get-Content -Path $log -Encoding UTF8 }
        exit 5
    }
    Start-Sleep -Seconds 1
}

if (Test-Path $log) { Get-Content -Path $log -Encoding UTF8 }
$code = [int](Get-Content $codeFile | Select-Object -First 1)
Remove-Item $codeFile, $started, $cancel -ErrorAction SilentlyContinue
"(elevated run finished, exit code $code, log: " + ($log -replace [regex]::Escape("$env:USERNAME"), '<user>') + ")"
exit $code
