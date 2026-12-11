<#
.SYNOPSIS
    Read-only driver check for graphics, sound and network (Ethernet/Wi-Fi) devices. Changes nothing.

.DESCRIPTION
    -Mode Offline (default, a few seconds, no internet):
        Lists installed drivers and their age.
    -Mode Online (about 1-2 minutes):
        Also searches the Windows Update driver catalog for newer drivers for these devices
        and reports their download size. Only drivers are searched; Windows (system) updates
        are neither searched nor installed.

    Never reported: CPU, chipset/system devices, BIOS, firmware, virtual/software devices.
    Writes drivers-<time>.json to the git-ignored output folder.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File drivers-scan.ps1 -Mode Online
#>
[CmdletBinding()]
param(
    [ValidateSet('Offline', 'Online')][string]$Mode = 'Offline',
    [string]$OutDir
)

$ErrorActionPreference = 'SilentlyContinue'
if (-not $OutDir) {
    $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    $repoRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $scriptDir))
    # Cloned repo: <repo>/output (git-ignored). Installed as a plugin (no AGENTS.md next to it): a stable per-user folder
    $OutDir = if (Test-Path (Join-Path $repoRoot 'AGENTS.md')) { Join-Path $repoRoot 'output' } else { Join-Path $env:LOCALAPPDATA 'pc-speedup\output' }
}

# Physical devices only: skip software/virtual devices (ROOT\, SWD\) and, for network, non-physical adapters
$physicalNet = @(Get-NetAdapter -Physical 2>$null | ForEach-Object { $_.PnPDeviceID })
$classMap = @{ 'DISPLAY' = 'Graphics'; 'MEDIA' = 'Sound'; 'NET' = 'Network' }
$installed = @(Get-CimInstance Win32_PnPSignedDriver | Where-Object {
    $classMap.ContainsKey("$($_.DeviceClass)".ToUpperInvariant()) -and $_.DeviceID -and $_.DeviceID -notmatch '^(ROOT|SWD)\\' -and
    ("$($_.DeviceClass)".ToUpperInvariant() -ne 'NET' -or $physicalNet -contains $_.DeviceID)
} | ForEach-Object {
    $date = $_.DriverDate
    [pscustomobject]@{
        Category = $classMap["$($_.DeviceClass)".ToUpperInvariant()]
        Device = $_.DeviceName; Provider = $_.DriverProviderName; Version = $_.DriverVersion
        Date = $(if ($date) { $date.ToString('yyyy-MM-dd') })
        AgeMonths = $(if ($date) { [math]::Floor(((Get-Date) - $date).TotalDays / 30.4) })
        HardwareIds = @($_.HardWareID | ForEach-Object { "$_".ToLowerInvariant() })   # invariant: Turkish dotless-i safe
    }
})

$result = [ordered]@{ Mode = $Mode; ScanTime = (Get-Date).ToString('s'); Installed = $installed; Updates = @(); TotalDownloadMB = 0 }

if ($Mode -eq 'Online') {
    $searcher = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher()
    $searcher.Online = $true
    $search = $searcher.Search("IsInstalled=0 and Type='Driver' and IsHidden=0")
    $updates = @(); $skippedOlder = @()
    for ($i = 0; $i -lt $search.Updates.Count; $i++) {
        $u = $search.Updates.Item($i)
        # Catalog class names differ from device classes (e.g. "Networking", "Display", "Media")
        $cat = switch -Regex ("$($u.DriverClass)".ToLowerInvariant()) { '^(display|video)' { 'Graphics' } '^(media|sound|audio)' { 'Sound' } '^(net)' { 'Network' } default { $null } }
        if (-not $cat) { continue }                                               # graphics, sound, network only
        if ("$($u.Title)".ToLowerInvariant() -match 'firmware|bios|chipset') { continue }   # never firmware / chipset
        # Match the installed device by hardware ID and offer only if the catalog driver is newer
        $hwid = "$($u.DriverHardwareID)".ToLowerInvariant()
        $dev = $installed | Where-Object { $_.HardwareIds -contains $hwid } | Select-Object -First 1
        if (-not $dev) { continue }
        if ($dev.Date -and $u.DriverVerDate -and ([datetime]$u.DriverVerDate).Date -le [datetime]$dev.Date) { $skippedOlder += $dev.Device; continue }
        $updates += [pscustomobject]@{
            Category = $cat; Device = $dev.Device; Title = $u.Title; UpdateId = $u.Identity.UpdateID
            InstalledDate = $dev.Date; NewDate = ([datetime]$u.DriverVerDate).ToString('yyyy-MM-dd')
            SizeMB = [math]::Round($u.MaxDownloadSize / 1MB, 1); RebootLikely = ($u.InstallationBehavior.RebootBehavior -ne 0)
        }
    }
    $result.Updates = $updates
    $result.SkippedOlderOrSame = @($skippedOlder | Select-Object -Unique)
    $result.TotalDownloadMB = [math]::Round(($updates | Measure-Object SizeMB -Sum).Sum, 1)
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$file = Join-Path $OutDir ("drivers-{0}.json" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$result | ConvertTo-Json -Depth 5 | Out-File -FilePath $file -Encoding utf8

"== Installed drivers (graphics, sound, network)"
foreach ($d in $installed | Sort-Object Category, Device) { "  [{0}] {1}: {2} ({3}, {4} months old)" -f $d.Category, $d.Device, $d.Version, $d.Date, $d.AgeMonths }
if ($Mode -eq 'Online') {
    "== Newer drivers in the Windows Update catalog: {0}, total download {1} MB" -f $result.Updates.Count, $result.TotalDownloadMB
    foreach ($u in $result.Updates) { "  [{0}] {1}: {2} -> {3}, {4} MB" -f $u.Category, $u.Device, $u.InstalledDate, $u.NewDate, $u.SizeMB }
    foreach ($s in $result.SkippedOlderOrSame) { "  Skipped (catalog driver is not newer than installed): $s" }
}
"Report saved: " + ($file -replace [regex]::Escape("$env:USERNAME"), '<user>')
