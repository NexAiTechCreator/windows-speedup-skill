<#
.SYNOPSIS
    Installs selected driver updates (by UpdateId from drivers-scan.ps1 -Mode Online), one at a time.

.DESCRIPTION
    Needs an elevated shell. Create a restore point before running.
    Only accepts graphics, sound and network drivers; re-checks each one before installing
    and refuses anything that is not a driver or mentions firmware, BIOS or chipset.
    Stops at the first failure.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File drivers-install.ps1 -UpdateId <id1>,<id2>
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string[]]$UpdateId)

$session = New-Object -ComObject Microsoft.Update.Session
$searcher = $session.CreateUpdateSearcher(); $searcher.Online = $true
$all = $searcher.Search("IsInstalled=0 and Type='Driver' and IsHidden=0").Updates
$rebootNeeded = $false

foreach ($id in $UpdateId) {
    $u = $null
    for ($i = 0; $i -lt $all.Count; $i++) { if ($all.Item($i).Identity.UpdateID -eq $id) { $u = $all.Item($i) } }
    if (-not $u) { "SKIP  $id (no longer offered)"; continue }

    # Safety re-check: driver type, allowed class, no firmware/BIOS/chipset
    $cls = "$($u.DriverClass)".ToLowerInvariant(); $title = "$($u.Title)"
    if ($u.Type -ne 2 -or $cls -notmatch '^(display|video|media|sound|audio|net)' -or $title.ToLowerInvariant() -match 'firmware|bios|chipset') {
        "REFUSED  $title (not an allowed driver)"; continue
    }
    if (-not $u.EulaAccepted) { $u.AcceptEula() }

    $coll = New-Object -ComObject Microsoft.Update.UpdateColl; [void]$coll.Add($u)
    $dl = $session.CreateUpdateDownloader(); $dl.Updates = $coll
    if ($dl.Download().ResultCode -ne 2) { "FAIL  $title (download failed)"; break }
    $inst = $session.CreateUpdateInstaller(); $inst.Updates = $coll
    $r = $inst.Install()
    if ($r.ResultCode -eq 2 -or $r.ResultCode -eq 3) {
        "OK    $title"
        if ($r.RebootRequired) { $rebootNeeded = $true }
    } else { "FAIL  $title (result code $($r.ResultCode))"; break }
}
if ($rebootNeeded) { "A restart is needed to finish the driver installation." }
