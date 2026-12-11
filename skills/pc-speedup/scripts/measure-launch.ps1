<#
.SYNOPSIS
    Measures how long an app takes to open (until its main window appears). Changes nothing.

.DESCRIPTION
    Starts the app, times until a visible main window with a title appears, then
    closes only the processes this script started. Launches once by default (-Runs for more).
    If the app is already running, the script stops. A warm instance would give a
    misleading result, and the script never closes windows the user opened.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File measure-launch.ps1 -Path "$env:LOCALAPPDATA\Programs\Microsoft VS Code\Code.exe"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Path,
    [string]$Arguments,
    [int]$Runs = 1,   # one launch is the real-life experience; raise for a more stable average
    [int]$TimeoutSec = 90,
    [int]$PauseSec = 5
)

if (-not (Test-Path $Path)) { Write-Error "Not found: $Path"; exit 1 }
$name = [IO.Path]::GetFileNameWithoutExtension($Path)
if (Get-Process -Name $name -ErrorAction SilentlyContinue) {
    Write-Error "$name is already running. Close it first for a fair measurement."; exit 1
}

$times = @()
for ($i = 1; $i -le $Runs; $i++) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    if ($Arguments) { Start-Process -FilePath $Path -ArgumentList $Arguments } else { Start-Process -FilePath $Path }
    $win = $null
    while (-not $win -and $sw.Elapsed.TotalSeconds -lt $TimeoutSec) {
        Start-Sleep -Milliseconds 100
        $win = Get-Process -Name $name -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 -and $_.MainWindowTitle } | Select-Object -First 1
    }
    $sw.Stop()
    if ($win) { $times += [math]::Round($sw.Elapsed.TotalSeconds, 2); "  Run {0}: {1} s" -f $i, $times[-1] } else { "  Run {0}: timed out after {1} s" -f $i, $TimeoutSec }

    # Close what this script started: ask politely first, then force after 10 s
    Get-Process -Name $name -ErrorAction SilentlyContinue | ForEach-Object { [void]$_.CloseMainWindow() }
    $deadline = (Get-Date).AddSeconds(10)
    while ((Get-Process -Name $name -ErrorAction SilentlyContinue) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
    $left = Get-Process -Name $name -ErrorAction SilentlyContinue
    if ($left) { $left | Stop-Process -Force; $left | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue }
    if ($i -lt $Runs) { Start-Sleep -Seconds $PauseSec }
}

if ($times.Count -eq 1) {
    "== {0}: opened in {1} s" -f $name, $times[0]
} elseif ($times.Count) {
    "== {0}: first launch {1} s, average {2} s over {3} runs" -f $name, $times[0], [math]::Round(($times | Measure-Object -Average).Average, 2), $times.Count
}
