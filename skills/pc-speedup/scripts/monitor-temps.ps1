<#
.SYNOPSIS
    Read-only temperature monitor. Samples CPU / GPU / disk / RAM temperatures,
    then reports average, peak and a verdict per sensor. Changes nothing.

.DESCRIPTION
    Windows keeps no temperature history, so to catch spikes run this while
    the PC is under real load (gaming, rendering, compiling), e.g. 10-30 minutes.

    Sources (only built-in or already-installed ones are used, nothing is installed):
      - GPU: nvidia-smi (ships with the NVIDIA driver)
      - Disks: Windows storage reliability counters (elevated shell gives more data)
      - CPU / RAM / others: LibreHardwareMonitor or OpenHardwareMonitor WMI,
        only if one of them is already running
      - ACPI thermal zone: motherboard zone, informational only (often not the CPU)

    Verdicts: OK, WARM_IDLE (warm while mostly idle), HOT, CRITICAL, INFO.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File monitor-temps.ps1 -DurationSec 1200
#>
[CmdletBinding()]
param(
    [int]$DurationSec = 60,
    [int]$IntervalSec = 2,
    [string]$OutDir,
    [switch]$AsObject   # return result objects instead of printing (used by scan.ps1)
)

$ErrorActionPreference = 'SilentlyContinue'
if (-not $OutDir) {
    $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    $repoRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $scriptDir))
    # Cloned repo: <repo>/output (git-ignored). Installed as a plugin (no AGENTS.md next to it): a stable per-user folder
    $OutDir = if (Test-Path (Join-Path $repoRoot 'AGENTS.md')) { Join-Path $repoRoot 'output' } else { Join-Path $env:LOCALAPPDATA 'pc-speedup\output' }
}

# Generic thresholds in Celsius. Idle = average while utilization < 20%.
# Some modern CPUs (e.g. Ryzen 7000+, Intel 13th/14th gen) are designed to reach ~90-95 C under full load;
# the verdict text in SKILL.md explains this nuance.
$Thresholds = @{
    CPU  = @{ IdleWarm = 60; Hot = 80; Critical = 90 }
    GPU  = @{ IdleWarm = 55; Hot = 83; Critical = 88 }
    Disk = @{ IdleWarm = 55; Hot = 70; Critical = 80 }
    RAM  = @{ IdleWarm = 60; Hot = 70; Critical = 85 }
}

$nvidiaSmi = (Get-Command nvidia-smi).Source
$hwmNamespace = $null
foreach ($ns in 'root/LibreHardwareMonitor', 'root/OpenHardwareMonitor') {
    if (Get-CimInstance -Namespace $ns -ClassName Sensor -ErrorAction SilentlyContinue | Select-Object -First 1) { $hwmNamespace = $ns; break }
}

function Get-TempSample {
    $now = Get-Date
    $cpuLoad = (Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average
    $rows = @()

    if ($nvidiaSmi) {
        $lines = & $nvidiaSmi --query-gpu=index,name,temperature.gpu,utilization.gpu,fan.speed,clocks_throttle_reasons.hw_thermal_slowdown --format=csv,noheader,nounits 2>$null
        if (-not ($lines -match '^\d')) { $lines = & $nvidiaSmi --query-gpu=index,name,temperature.gpu,utilization.gpu,fan.speed,clocks_event_reasons.hw_thermal_slowdown --format=csv,noheader,nounits 2>$null }
        if (-not ($lines -match '^\d')) { $lines = & $nvidiaSmi --query-gpu=index,name,temperature.gpu,utilization.gpu --format=csv,noheader,nounits 2>$null }
        foreach ($l in $lines) {
            $c = $l -split ',\s*'
            if ($c.Count -ge 4 -and $c[2] -match '^\d') {
                $rows += [pscustomobject]@{ Time = $now; Category = 'GPU'; Sensor = "GPU$($c[0]) $($c[1])"; TempC = [double]::Parse($c[2], [Globalization.CultureInfo]::InvariantCulture)
                    LoadPct = [double]$c[3]; Throttle = ($c[5] -match 'Active' -and $c[5] -notmatch 'Not') }
            }
        }
    }

    Get-PhysicalDisk | ForEach-Object {
        $t = ($_ | Get-StorageReliabilityCounter 2>$null).Temperature
        if ($t -gt 0) { $rows += [pscustomobject]@{ Time = $now; Category = 'Disk'; Sensor = $_.FriendlyName; TempC = [double]$t; LoadPct = $null; Throttle = $false } }
    }

    if ($hwmNamespace) {
        Get-CimInstance -Namespace $hwmNamespace -ClassName Sensor | Where-Object { $_.SensorType -eq 'Temperature' } | ForEach-Object {
            $cat = switch -Regex ($_.Identifier) { '/(amdcpu|intelcpu)/' { 'CPU' } '/(nvidiagpu|atigpu|amdgpu|gpu-)' { 'GPU' } '/(ram|memory|dimm)' { 'RAM' } '/(nvme|hdd|ssd)' { 'Disk' } default { 'Other' } }
            if ($cat -eq 'GPU' -and $nvidiaSmi -and $_.Identifier -match 'nvidiagpu') { return }   # already read via nvidia-smi
            $rows += [pscustomobject]@{ Time = $now; Category = $cat; Sensor = "$($_.Parent) $($_.Name)"; TempC = [double]$_.Value; LoadPct = $(if ($cat -eq 'CPU') { $cpuLoad }); Throttle = $false }
        }
    }

    # ACPI thermal zone (no admin needed). Ignore invalid readings (<= 0 or >= 120 C).
    (Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature) | ForEach-Object {
        $c = [math]::Round($_.CurrentTemperature / 10 - 273.15, 1)
        if ($c -gt 0 -and $c -lt 120) { $rows += [pscustomobject]@{ Time = $now; Category = 'Board'; Sensor = "ACPI zone $($_.InstanceName -replace '.*\\', '')"; TempC = $c; LoadPct = $cpuLoad; Throttle = $false } }
    }
    $rows
}

$samples = @()
$end = (Get-Date).AddSeconds($DurationSec)
do {
    $samples += Get-TempSample
    if ((Get-Date) -lt $end) { Start-Sleep -Seconds $IntervalSec }
} while ((Get-Date) -lt $end)

$results = @($samples | Group-Object Category, Sensor | ForEach-Object {
    $g = $_.Group; $cat = $g[0].Category
    $avg = [math]::Round(($g | Measure-Object TempC -Average).Average, 1)
    $max = [math]::Round(($g | Measure-Object TempC -Maximum).Maximum, 1)
    $idle = @($g | Where-Object { $null -ne $_.LoadPct -and $_.LoadPct -lt 20 })
    $idleAvg = if ($idle.Count) { [math]::Round(($idle | Measure-Object TempC -Average).Average, 1) } else { $null }
    if ($cat -eq 'Disk' -and $null -eq $idleAvg) { $idleAvg = $avg }   # disks have no load metric: use the average
    $throttled = [bool]($g | Where-Object Throttle)
    $t = $Thresholds[$cat]
    $verdict = 'INFO'
    if ($t) {
        $verdict = 'OK'
        if ($null -ne $idleAvg -and $idleAvg -ge $t.IdleWarm) { $verdict = 'WARM_IDLE' }
        if ($max -ge $t.Hot) { $verdict = 'HOT' }
        if ($max -ge $t.Critical -or $throttled) { $verdict = 'CRITICAL' }
    }
    [pscustomobject]@{ Category = $cat; Sensor = $g[0].Sensor; Samples = $g.Count; AvgC = $avg; MaxC = $max; IdleAvgC = $idleAvg
        ThermalThrottle = $throttled; Verdict = $verdict }
})

# CPU firmware speed limiting in the last 30 days (often thermal or power related)
$throttleEvents = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Processor-Power'; Id = 37; StartTime = (Get-Date).AddDays(-30) }).Count
$cpuSensor = [bool]($results | Where-Object Category -eq 'CPU')

$summary = [pscustomobject]@{
    DurationSec = $DurationSec; Sensors = $results; CpuThrottleEvents30d = $throttleEvents
    CpuTempAvailable = $cpuSensor; HardwareMonitor = $hwmNamespace
}
if ($AsObject) { return $summary }

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$csv = Join-Path $OutDir ("temps-{0}.csv" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$samples | Select-Object @{ n = 'Time'; e = { $_.Time.ToString('s') } }, Category, Sensor, TempC, LoadPct, Throttle | Export-Csv -Path $csv -NoTypeInformation -Encoding UTF8

"== Temperatures over {0} s" -f $DurationSec
foreach ($r in $results) { "  [{0}] {1} {2}: avg {3} C, max {4} C, idle avg {5} C{6}" -f $r.Verdict, $r.Category, $r.Sensor, $r.AvgC, $r.MaxC, $r.IdleAvgC, $(if ($r.ThermalThrottle) { ', THERMAL THROTTLING' }) }
if (-not $cpuSensor) { "  CPU temperature: not exposed by Windows on this PC. Run LibreHardwareMonitor (or a similar tool) to include it." }
"  CPU firmware speed-limit events (30 days): $throttleEvents"
"Samples saved: " + ($csv -replace [regex]::Escape("$env:USERNAME"), '<user>')
