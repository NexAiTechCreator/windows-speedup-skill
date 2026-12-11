<#
.SYNOPSIS
    Read-only Windows performance scan. Changes nothing on the system.

.DESCRIPTION
    Collects hardware, disk, power, startup, process, service, scheduled task
    and boot-time information. Prints a summary and writes a JSON report to
    the local "output" folder (git-ignored). Personal data is masked:
    user names in paths are replaced with <user>, SIDs are dropped.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File scan.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File scan.ps1 -OutDir C:\temp\scan
#>
[CmdletBinding()]
param(
    [string]$OutDir
)

$ErrorActionPreference = 'SilentlyContinue'

# Default: <repo>/output (scripts -> pc-speedup -> skills -> repo)
if (-not $OutDir) {
    $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    $repoRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $scriptDir))
    # Cloned repo: <repo>/output (git-ignored). Installed as a plugin (no AGENTS.md next to it): a stable per-user folder
    $OutDir = if (Test-Path (Join-Path $repoRoot 'AGENTS.md')) { Join-Path $repoRoot 'output' } else { Join-Path $env:LOCALAPPDATA 'pc-speedup\output' }
}

function Hide-Private([string]$Text) {
    if (-not $Text) { return $Text }
    $t = $Text
    if ($env:USERNAME) { $t = $t -replace [regex]::Escape($env:USERNAME), '<user>' }
    $t = $t -replace 'S-1-5-21-[\d-]+', '<sid>'
    return $t
}

function Get-StartupState([string]$ApprovedKey, [string]$Name) {
    # StartupApproved: first byte even (2, 6) = enabled, odd (3, 7) = disabled
    $v = (Get-ItemProperty -Path $ApprovedKey -Name $Name).$Name
    if ($null -eq $v) { return 'Enabled' }
    if ($v[0] % 2 -eq 1) { return 'Disabled' }
    return 'Enabled'
}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$report = [ordered]@{ ScanTime = (Get-Date).ToString('s'); IsAdmin = $isAdmin }

# --- Hardware
$cs  = Get-CimInstance Win32_ComputerSystem
$os  = Get-CimInstance Win32_OperatingSystem
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$report.OS = [ordered]@{
    Caption = $os.Caption; Version = $os.Version; Build = $os.BuildNumber
    LastBoot = $os.LastBootUpTime.ToString('s')
}
$report.CPU = [ordered]@{
    Name = $cpu.Name.Trim(); Cores = $cpu.NumberOfCores; Threads = $cpu.NumberOfLogicalProcessors
    MaxMHz = $cpu.MaxClockSpeed; LoadPercent = $cpu.LoadPercentage
}
$report.RAM = [ordered]@{
    TotalGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    FreeGB  = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
    Modules = @(Get-CimInstance Win32_PhysicalMemory | ForEach-Object {
        [ordered]@{ SizeGB = $_.Capacity / 1GB; RatedMHz = $_.Speed; ConfiguredMHz = $_.ConfiguredClockSpeed }
    })
}
$report.GPU = @(Get-CimInstance Win32_VideoController | ForEach-Object {
    [ordered]@{ Name = $_.Name; DriverVersion = $_.DriverVersion; DriverDate = if ($_.DriverDate) { $_.DriverDate.ToString('yyyy-MM-dd') } }
})

# --- Storage
$report.PhysicalDisks = @(Get-PhysicalDisk | ForEach-Object {
    [ordered]@{ Model = $_.FriendlyName; MediaType = "$($_.MediaType)"; BusType = "$($_.BusType)"; SizeGB = [math]::Round($_.Size / 1GB); Health = "$($_.HealthStatus)" }
})
$report.Volumes = @(Get-Volume | Where-Object DriveLetter | ForEach-Object {
    [ordered]@{ Drive = "$($_.DriveLetter):"; FileSystem = $_.FileSystem; SizeGB = [math]::Round($_.Size / 1GB); FreeGB = [math]::Round($_.SizeRemaining / 1GB)
        FreePercent = if ($_.Size) { [math]::Round(100 * $_.SizeRemaining / $_.Size) } }
})
$report.TrimEnabled = ((fsutil behavior query DisableDeleteNotify) -join ' ') -match 'NTFS DisableDeleteNotify = 0'

# --- Power and memory settings
$report.PowerPlan = ((powercfg /getactivescheme) -replace '^.*\(', '' -replace '\)\s*$', '').Trim()
$pf = Get-CimInstance Win32_PageFileUsage
$report.PageFile = [ordered]@{ AutoManaged = $cs.AutomaticManagedPagefile; AllocatedMB = ($pf | Measure-Object AllocatedBaseSize -Sum).Sum }
$mm = Get-MMAgent 2>$null
$report.MemoryCompression = $mm.MemoryCompression
$report.FastStartup = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power').HiberbootEnabled -eq 1
$report.HAGS = switch ((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers').HwSchMode) { 2 { 'On' } 1 { 'Off' } default { 'Default' } }
$gm = (Get-ItemProperty 'HKCU:\Software\Microsoft\GameBar').AutoGameModeEnabled
$report.GameMode = if ($gm -eq 0) { 'Off' } else { 'On' }
$report.DefenderRealtime = (Get-MpComputerStatus 2>$null).RealTimeProtectionEnabled
$report.Transparency = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize').EnableTransparency -ne 0
$report.Animations = (Get-ItemProperty 'HKCU:\Control Panel\Desktop\WindowMetrics').MinAnimate -ne '0'
# Plan names are localized, so identify Ultimate by its resource id (powrprof.dll,-19) among the listed schemes
$listed = [regex]::Matches(((powercfg /list) -join ' '), '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}') | ForEach-Object { $_.Value }
$schemes = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
$report.UltimatePlanInstalled = [bool]($listed | Where-Object { (Get-ItemProperty "$schemes\$_").FriendlyName -match 'powrprof\.dll,-19,' })
# Portable chassis types (laptop, notebook, tablet, convertible, ...). A desktop UPS can report a battery, so Win32_Battery alone is not reliable
$report.IsLaptop = [bool]((Get-CimInstance Win32_SystemEnclosure).ChassisTypes | Where-Object { $_ -in 8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32 })
# Taskbar: missing values mean Windows' default (search box shown, Task View shown)
$sbMode = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search').SearchboxTaskbarMode
$report.TaskbarSearch = switch ($sbMode) { 0 { 'Hidden' } 1 { 'Icon' } 3 { 'Button' } default { 'Box' } }
$adv = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$report.TaskViewButton = $adv.ShowTaskViewButton -ne 0
# Right-click menu: this per-user key present = classic (Windows 10 style) menu
$report.ContextMenu = if (Test-Path 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32') { 'Classic' } else { 'Windows11' }
$cdm = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
# Tips/suggestions: a missing value means Windows' default, which is on
$tipKeys = 'SubscribedContent-338389Enabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-310093Enabled', 'SubscribedContent-338393Enabled', 'SubscribedContent-353694Enabled', 'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled', 'RotatingLockScreenOverlayEnabled'
$report.TipsAndSuggestionsOn = [bool]($tipKeys | Where-Object { $cdm.$_ -ne 0 })

# --- Startup apps (registry Run keys + startup folders, with enabled/disabled state)
$startup = @()
$sources = @(
    @{ Key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Approved = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Scope = 'User' },
    @{ Key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Approved = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Scope = 'Machine' },
    @{ Key = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Approved = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'; Scope = 'Machine32' }
)
foreach ($s in $sources) {
    $props = Get-ItemProperty -Path $s.Key
    if (-not $props) { continue }
    foreach ($p in $props.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' }) {
        $startup += [ordered]@{ Name = $p.Name; Scope = $s.Scope; State = Get-StartupState $s.Approved $p.Name; Command = Hide-Private "$($p.Value)" }
    }
}
$folders = @(
    @{ Path = [Environment]::GetFolderPath('Startup'); Approved = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; Scope = 'UserFolder' },
    @{ Path = [Environment]::GetFolderPath('CommonStartup'); Approved = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; Scope = 'MachineFolder' }
)
foreach ($f in $folders) {
    Get-ChildItem -Path $f.Path -File | Where-Object Name -ne 'desktop.ini' | ForEach-Object {
        $startup += [ordered]@{ Name = $_.Name; Scope = $f.Scope; State = Get-StartupState $f.Approved $_.Name; Command = Hide-Private $_.FullName }
    }
}
$report.StartupApps = $startup

# --- Processes (grouped by name, top 15 by RAM)
$report.TopProcesses = @(Get-Process | Group-Object Name | ForEach-Object {
    [ordered]@{ Name = $_.Name; Count = $_.Count; RamMB = [math]::Round(($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB) }
} | Sort-Object { $_.RamMB } -Descending | Select-Object -First 15)
$report.ProcessCount = (Get-Process).Count

# --- Third-party services set to start automatically
$report.ThirdPartyAutoServices = @(Get-CimInstance Win32_Service | Where-Object {
    # Lower-case with the invariant culture: on Turkish systems "WINDOWS" does not match "windows" case-insensitively (dotless i)
    $_.StartMode -eq 'Auto' -and $_.PathName -and $_.PathName.ToLowerInvariant() -notmatch '\\windows\\(system32|syswow64|servicing)\\|windows defender'
} | ForEach-Object { [ordered]@{ Name = $_.Name; DisplayName = $_.DisplayName; State = $_.State; Path = Hide-Private $_.PathName } })

# --- Non-Microsoft enabled scheduled tasks
$report.ThirdPartyTasks = @(Get-ScheduledTask | Where-Object { $_.State -ne 'Disabled' -and $_.TaskPath -notlike '\Microsoft\*' } | ForEach-Object {
    [ordered]@{ Name = $_.TaskName; Path = $_.TaskPath; Author = Hide-Private "$($_.Author)" }
})

# --- Boot diagnostics (Diagnostics-Performance log)
$perfLog = 'Microsoft-Windows-Diagnostics-Performance/Operational'
function Get-EventFields($e) {
    $h = @{}; ([xml]$e.ToXml()).Event.EventData.Data | ForEach-Object { $h[$_.Name] = $_.'#text' }; $h
}
function ConvertTo-Sec($ms) { [math]::Round([double]$ms / 1000, 1) }

# Event 100: total boot time for the last 5 boots
$bootEvents = @(Get-WinEvent -FilterHashtable @{ LogName = $perfLog; Id = 100 } -MaxEvents 5)
$report.BootTimesSec = @($bootEvents | ForEach-Object {
    $f = Get-EventFields $_
    [ordered]@{ Date = $_.TimeCreated.ToString('s'); BootSec = ConvertTo-Sec $f.BootTime; MainPathSec = ConvertTo-Sec $f.MainPathBootTime; PostBootSec = ConvertTo-Sec $f.BootPostBootTime }
})

# Phase breakdown of the latest boot. Typical healthy SSD values: DriverInit < 3 s, SmssInit < 3 s, ExplorerInit < 3 s
if ($bootEvents.Count -gt 0) {
    $f = Get-EventFields $bootEvents[0]
    $report.LastBootPhasesSec = [ordered]@{
        MainPath = ConvertTo-Sec $f.MainPathBootTime; KernelInit = ConvertTo-Sec $f.BootKernelInitTime
        DriverInit = ConvertTo-Sec $f.BootDriverInitTime; DevicesInit = ConvertTo-Sec $f.BootDevicesInitTime
        SmssInit = ConvertTo-Sec $f.BootSmssInitTime; CriticalServices = ConvertTo-Sec $f.BootCriticalServicesInitTime
        UserProfile = ConvertTo-Sec $f.BootUserProfileProcessingTime; ExplorerInit = ConvertTo-Sec $f.BootExplorerInitTime
        PostBoot = ConvertTo-Sec $f.BootPostBootTime
    }
}

# Events 101-110: apps, drivers, services and devices that slowed boot (last 30 days), grouped by name
$kind = @{ 101 = 'App'; 102 = 'Driver'; 103 = 'Service'; 104 = 'Cache'; 105 = 'Cache'; 106 = 'BackgroundOpt'; 107 = 'App'; 108 = 'App'; 109 = 'Device'; 110 = 'Session' }
$report.BootSlowdowns = @(Get-WinEvent -FilterHashtable @{ LogName = $perfLog; Id = 101..110; StartTime = (Get-Date).AddDays(-30) } | ForEach-Object {
    $f = Get-EventFields $_
    [pscustomobject]@{ Kind = $kind[$_.Id]; Name = Hide-Private "$($f.Name)"; FriendlyName = "$($f.FriendlyName)"; DegradationMs = [int]$f.DegradationTime }
} | Group-Object Kind, Name | ForEach-Object {
    $m = $_.Group | Measure-Object DegradationMs -Average -Maximum
    [ordered]@{ Kind = $_.Group[0].Kind; Name = $_.Group[0].Name; FriendlyName = $_.Group[0].FriendlyName; Count = $_.Count
        AvgDelaySec = ConvertTo-Sec $m.Average; MaxDelaySec = ConvertTo-Sec $m.Maximum }
} | Sort-Object { $_.Count * $_.AvgDelaySec } -Descending | Select-Object -First 15)

# --- Hardware health (read-only; some counters need an elevated shell and are null otherwise)
$report.DiskHealth = @(Get-PhysicalDisk | ForEach-Object {
    $r = $_ | Get-StorageReliabilityCounter 2>$null
    [ordered]@{ Model = $_.FriendlyName; Firmware = $_.FirmwareVersion; Health = "$($_.HealthStatus)"; OperationalStatus = "$($_.OperationalStatus)"
        TemperatureC = $r.Temperature; WearPercent = $r.Wear; ReadErrors = $r.ReadErrorsTotal; WriteErrors = $r.WriteErrorsTotal; PowerOnHours = $r.PowerOnHours }
})

# System log errors from the last 30 days that point to hardware or stability problems
$since = (Get-Date).AddDays(-30)
$checks = @(
    @{ Label = 'Disk errors / timeouts'; Providers = 'disk', 'stornvme', 'storahci', 'iaStorA', 'iaStorAC', 'Ntfs'; Ids = 7, 11, 51, 55, 98, 129, 153, 157 },
    @{ Label = 'WHEA hardware errors'; Providers = 'Microsoft-Windows-WHEA-Logger'; Ids = $null },
    @{ Label = 'Unexpected shutdowns'; Providers = 'Microsoft-Windows-Kernel-Power'; Ids = 41 },
    @{ Label = 'Blue screens (BugCheck)'; Providers = 'Microsoft-Windows-WER-SystemErrorReporting', 'BugCheck'; Ids = 1001 }
)
$report.StabilityEvents = @(foreach ($c in $checks) {
    $filter = @{ LogName = 'System'; ProviderName = $c.Providers; StartTime = $since }
    if ($c.Ids) { $filter.Id = $c.Ids }
    $ev = @(Get-WinEvent -FilterHashtable $filter)
    if ($c.Label -like 'WHEA*') { $ev = @($ev | Where-Object { $_.Level -le 3 }) }
    $last = $null; $sample = $null
    if ($ev.Count) {
        $last = $ev[0].TimeCreated.ToString('s')
        $sample = ("$($ev[0].ProviderName) id $($ev[0].Id): " + ((Hide-Private "$($ev[0].Message)") -split "`n")[0]).Trim()
    }
    [ordered]@{ Check = $c.Label; Count = $ev.Count; Last = $last; Sample = $sample }
})

# Devices with a Device Manager problem code (missing driver, disabled, error)
$report.ProblemDevices = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 } | ForEach-Object {
    [ordered]@{ Name = $_.Name; Class = $_.PNPClass; ErrorCode = $_.ConfigManagerErrorCode }
})

# --- Common apps whose launch time can be measured (found via Start Menu shortcuts)
$knownApps = [ordered]@{
    'excel.exe' = 'Excel'; 'winword.exe' = 'Word'; 'powerpnt.exe' = 'PowerPoint'; 'outlook.exe' = 'Outlook'
    'photoshop.exe' = 'Photoshop'; 'illustrator.exe' = 'Illustrator'; 'adobe premiere pro.exe' = 'Premiere Pro'; 'afterfx.exe' = 'After Effects'
    'resolve.exe' = 'DaVinci Resolve'; 'blender.exe' = 'Blender'; 'acad.exe' = 'AutoCAD'; 'figma.exe' = 'Figma'
    'code.exe' = 'VS Code'; 'devenv.exe' = 'Visual Studio'; 'idea64.exe' = 'IntelliJ IDEA'; 'pycharm64.exe' = 'PyCharm'; 'uedit64.exe' = 'UltraEdit'
    'chrome.exe' = 'Chrome'; 'msedge.exe' = 'Edge'; 'firefox.exe' = 'Firefox'; 'opera.exe' = 'Opera'; 'brave.exe' = 'Brave'
    'steam.exe' = 'Steam'; 'discord.exe' = 'Discord'; 'obs64.exe' = 'OBS Studio'; 'spotify.exe' = 'Spotify'; 'teams.exe' = 'Teams'
}
$shell = New-Object -ComObject WScript.Shell
$found = @{}
$menus = @([Environment]::GetFolderPath('StartMenu'), [Environment]::GetFolderPath('CommonStartMenu'))
foreach ($lnk in (Get-ChildItem -Path $menus -Filter *.lnk -Recurse)) {
    $target = $shell.CreateShortcut($lnk.FullName).TargetPath
    if (-not $target) { continue }
    $exe = [IO.Path]::GetFileName($target).ToLowerInvariant()
    if ($knownApps.Contains($exe) -and -not $found.ContainsKey($exe) -and (Test-Path $target)) {
        $found[$exe] = [ordered]@{ Name = $knownApps[$exe]; Path = $target }
    }
}
# Paths are kept as-is in the local report because measure-launch.ps1 needs them; output/ is never committed
$report.MeasurableApps = @($knownApps.Keys | Where-Object { $found.ContainsKey($_) } | ForEach-Object { $found[$_] })

# --- Built-in Windows apps the user may want to disable or remove (only installed ones are reported)
# Remove: Safe = no side effects; Caution = see Note; Keep = never offer removal
$builtIn = @(
    @{ Name = 'OneDrive'; Win32 = 'OneDrive.exe'; Remove = 'Caution'; Note = 'Make sure all files are synced/downloaded first' }
    @{ Name = 'Xbox app'; Packages = 'Microsoft.GamingApp', 'Microsoft.XboxApp'; Remove = 'Caution'; Note = 'Needed for PC Game Pass games' }
    @{ Name = 'Xbox Game Bar'; Packages = 'Microsoft.XboxGamingOverlay'; Remove = 'Caution'; Note = 'Win+G overlay and game clip recording stop working' }
    @{ Name = 'Xbox sign-in components'; Packages = 'Microsoft.XboxIdentityProvider', 'Microsoft.Xbox.TCUI'; Remove = 'Keep'; Note = 'Many games (Game Pass, Minecraft, etc.) need them to sign in' }
    @{ Name = 'Widgets'; Packages = 'MicrosoftWindows.Client.WebExperience'; Remove = 'Safe'; Note = '' }
    @{ Name = 'News and Weather'; Packages = 'Microsoft.BingNews', 'Microsoft.BingWeather', 'Microsoft.News'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Old Bing apps (Finance, Sports, Travel, Food, Health, Translator)'; Packages = 'Microsoft.BingFinance', 'Microsoft.BingSports', 'Microsoft.BingTravel', 'Microsoft.BingFoodAndDrink', 'Microsoft.BingHealthAndFitness', 'Microsoft.BingTranslator'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Cortana'; Packages = 'Microsoft.549981C3F5F10'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Tips (Get Started)'; Packages = 'Microsoft.Getstarted'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Microsoft 365 (Office) hub'; Packages = 'Microsoft.MicrosoftOfficeHub'; Remove = 'Safe'; Note = 'Only the launcher; installed Office apps stay' }
    @{ Name = 'OneNote (Store version)'; Packages = 'Microsoft.Office.OneNote'; Remove = 'Caution'; Note = 'Only if notes are not kept in it' }
    @{ Name = 'Mail and Calendar (old)'; Packages = 'Microsoft.windowscommunicationsapps'; Remove = 'Caution'; Note = 'Only if another mail/calendar app is used' }
    @{ Name = 'People'; Packages = 'Microsoft.People'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Skype'; Packages = 'Microsoft.SkypeApp'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Teams (classic)'; Packages = 'MicrosoftTeams'; Remove = 'Caution'; Note = 'Only if not used for work or school' }
    @{ Name = 'Sticky Notes'; Packages = 'Microsoft.MicrosoftStickyNotes'; Remove = 'Caution'; Note = 'Notes sync to the Microsoft account if signed in' }
    @{ Name = 'Journal'; Packages = 'Microsoft.MicrosoftJournal'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Sway'; Packages = 'Microsoft.Office.Sway'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Power BI'; Packages = 'Microsoft.MicrosoftPowerBIForWindows'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Dev Home'; Packages = 'Microsoft.Windows.DevHome'; Remove = 'Safe'; Note = 'Retired by Microsoft' }
    @{ Name = 'AI Hub'; Packages = 'Microsoft.Windows.AIHub'; Remove = 'Safe'; Note = '' }
    @{ Name = 'PC Manager'; Packages = 'Microsoft.PCManager'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Alarms and Clock'; Packages = 'Microsoft.WindowsAlarms'; Remove = 'Caution'; Note = 'Alarms, timers and stopwatch stop working' }
    @{ Name = 'Sound Recorder'; Packages = 'Microsoft.WindowsSoundRecorder'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Maps'; Packages = 'Microsoft.WindowsMaps'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Movies and TV'; Packages = 'Microsoft.ZuneVideo'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Quick Assist'; Packages = 'MicrosoftCorporationII.QuickAssist'; Remove = 'Caution'; Note = 'Used when someone helps you remotely' }
    @{ Name = 'Microsoft Family'; Packages = 'MicrosoftCorporationII.MicrosoftFamily'; Remove = 'Caution'; Note = 'Only if parental controls are not used' }
    @{ Name = '3D / Mixed Reality apps'; Packages = 'Microsoft.3DBuilder', 'Microsoft.Microsoft3DViewer', 'Microsoft.Print3D', 'Microsoft.MixedReality.Portal'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Messaging and Mobile Plans'; Packages = 'Microsoft.Messaging', 'Microsoft.OneConnect'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Bing Search'; Packages = 'Microsoft.BingSearch'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Copilot'; Packages = 'Microsoft.Copilot'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Teams'; Packages = 'MSTeams'; Remove = 'Caution'; Note = 'Only if not used for work or school' }
    @{ Name = 'Outlook (new)'; Packages = 'Microsoft.OutlookForWindows'; Remove = 'Caution'; Note = 'Only if another mail app is used' }
    @{ Name = 'Microsoft To Do'; Packages = 'Microsoft.Todos'; Remove = 'Safe'; Note = 'Lists stay in the Microsoft account' }
    @{ Name = 'Phone Link'; Packages = 'Microsoft.YourPhone', 'MicrosoftWindows.CrossDevice'; Remove = 'Caution'; Note = 'Only if the phone is not linked to the PC' }
    @{ Name = 'Clipchamp'; Packages = 'Clipchamp.Clipchamp'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Solitaire'; Packages = 'Microsoft.MicrosoftSolitaireCollection'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Feedback Hub and Get Help'; Packages = 'Microsoft.WindowsFeedbackHub', 'Microsoft.GetHelp'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Power Automate'; Packages = 'Microsoft.PowerAutomateDesktop'; Remove = 'Safe'; Note = '' }
    @{ Name = 'Media Player'; Packages = 'Microsoft.ZuneMusic'; Remove = 'Caution'; Note = 'Default music/video player; install another first' }
    @{ Name = 'Spotify / Disney+ placeholders'; Packages = 'SpotifyAB.SpotifyMusic', 'Disney.37853FC22B2CE'; Remove = 'Safe'; Note = '' }
)
$appx = @(Get-AppxPackage)
$procs = @(Get-Process | Where-Object Path)
$report.BuiltInApps = @(foreach ($b in $builtIn) {
    $paths = @()
    if ($b.Win32) {
        $paths = @("$env:LOCALAPPDATA\Microsoft\OneDrive", "$env:ProgramFiles\Microsoft OneDrive", "${env:ProgramFiles(x86)}\Microsoft OneDrive") |
            Where-Object { Test-Path (Join-Path $_ $b.Win32) }
    } else {
        $paths = @($appx | Where-Object { $b.Packages -contains $_.Name } | ForEach-Object { $_.InstallLocation })
    }
    if (-not $paths) { continue }
    $running = [bool]($procs | Where-Object { $p = $_.Path; $paths | Where-Object { $p -like "$_*" } })
    [ordered]@{ Name = $b.Name; Packages = $b.Packages; Running = $running; Remove = $b.Remove; Note = $b.Note }
})

# --- Temperatures: short 10 s snapshot (for spikes under load, run monitor-temps.ps1 for longer)
$monitor = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'monitor-temps.ps1'
$report.Temperatures = & $monitor -DurationSec 10 -IntervalSec 2 -AsObject

# --- Temp / cache sizes
$report.TempSizesMB = @(# Windows Update download cache is intentionally excluded: deleting it can break an update in progress
foreach ($p in @($env:TEMP, "$env:SystemRoot\Temp")) {
    [ordered]@{ Path = Hide-Private $p; SizeMB = [math]::Round((Get-ChildItem $p -Recurse -Force | Measure-Object Length -Sum).Sum / 1MB) }
})

# --- Write report
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$file = Join-Path $OutDir ("scan-{0}.json" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$report | ConvertTo-Json -Depth 6 | Out-File -FilePath $file -Encoding utf8

# --- Console summary
if (-not $isAdmin) { "!! Not running as Administrator: boot analysis, disk health details and some temperatures are unavailable. Run it through elevate.ps1 (one permission prompt) for a full scan." }
"== System"
"  {0} (build {1})" -f $report.OS.Caption, $report.OS.Build
"  CPU: {0} - {1}C/{2}T, load {3}%" -f $report.CPU.Name, $report.CPU.Cores, $report.CPU.Threads, $report.CPU.LoadPercent
"  RAM: {0} GB total, {1} GB free, modules: {2}" -f $report.RAM.TotalGB, $report.RAM.FreeGB, (($report.RAM.Modules | ForEach-Object { "$($_.SizeGB)GB@$($_.ConfiguredMHz)" }) -join ', ')
foreach ($g in $report.GPU) { "  GPU: {0} (driver {1}, {2})" -f $g.Name, $g.DriverVersion, $g.DriverDate }
foreach ($d in $report.PhysicalDisks) { "  Disk: {0} {1}/{2} {3} GB, {4}" -f $d.Model, $d.MediaType, $d.BusType, $d.SizeGB, $d.Health }
foreach ($v in $report.Volumes) { "  Volume {0} {1}/{2} GB free ({3}%)" -f $v.Drive, $v.FreeGB, $v.SizeGB, $v.FreePercent }
"== Settings"
"  Power plan: {0} | Fast startup: {1} | HAGS: {2} | Game Mode: {3} | TRIM: {4} | Defender RT: {5}" -f $report.PowerPlan, $report.FastStartup, $report.HAGS, $report.GameMode, $report.TrimEnabled, $report.DefenderRealtime
"  Transparency: {0} | Animations: {1} | Ultimate plan installed: {2} | Laptop: {3} | Tips/suggestions on: {4}" -f $report.Transparency, $report.Animations, $report.UltimatePlanInstalled, $report.IsLaptop, $report.TipsAndSuggestionsOn
"  Taskbar search: {0} | Task View button: {1} | Right-click menu: {2}" -f $report.TaskbarSearch, $report.TaskViewButton, $report.ContextMenu
"== Boot times (s, newest first): " + (($report.BootTimesSec | ForEach-Object { $_.BootSec }) -join ', ')
if ($report.LastBootPhasesSec) {
    "  Last boot phases (s): " + (($report.LastBootPhasesSec.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ' | ')
}
"== Boot slowdowns, last 30 days (count x avg delay)"
foreach ($b in $report.BootSlowdowns) { "  [{0}] {1} {2}: {3}x, avg {4} s, max {5} s" -f $b.Kind, $b.Name, $(if ($b.FriendlyName) { "($($b.FriendlyName))" }), $b.Count, $b.AvgDelaySec, $b.MaxDelaySec }
"== Startup apps"
foreach ($s in $report.StartupApps) { "  [{0}] {1} ({2})" -f $s.State, $s.Name, $s.Scope }
"== Top processes by RAM"
foreach ($p in $report.TopProcesses) { "  {0} x{1}: {2} MB" -f $p.Name, $p.Count, $p.RamMB }
"== Third-party auto services"
foreach ($s in $report.ThirdPartyAutoServices) { "  {0} [{1}] {2}" -f $s.Name, $s.State, $s.DisplayName }
"== Third-party scheduled tasks"
foreach ($t in $report.ThirdPartyTasks) { "  {0}" -f $t.Name }
"== Hardware health"
foreach ($d in $report.DiskHealth) { "  Disk {0} (fw {1}): {2}/{3}, temp {4} C, wear {5}%, read/write errors {6}/{7}" -f $d.Model, $d.Firmware, $d.Health, $d.OperationalStatus, $d.TemperatureC, $d.WearPercent, $d.ReadErrors, $d.WriteErrors }
foreach ($s in $report.StabilityEvents) { "  {0} (30 days): {1}{2}" -f $s.Check, $s.Count, $(if ($s.Count) { " - last $($s.Last): $($s.Sample)" }) }
if ($report.ProblemDevices.Count) { foreach ($p in $report.ProblemDevices) { "  Problem device: {0} [{1}] code {2}" -f $p.Name, $p.Class, $p.ErrorCode } } else { "  Problem devices: none" }
"== Temperatures (10 s snapshot)"
foreach ($r in $report.Temperatures.Sensors) { "  [{0}] {1} {2}: avg {3} C, max {4} C" -f $r.Verdict, $r.Category, $r.Sensor, $r.AvgC, $r.MaxC }
if (-not $report.Temperatures.CpuTempAvailable) { "  CPU temperature: not exposed by Windows on this PC (needs a hardware monitor such as LibreHardwareMonitor running)" }
"  CPU firmware speed-limit events (30 days): " + $report.Temperatures.CpuThrottleEvents30d
"== Built-in Windows apps (disable / remove candidates)"
foreach ($b in $report.BuiltInApps) { "  {0}{1} - remove: {2}{3}" -f $b.Name, $(if ($b.Running) { ' [running]' }), $b.Remove, $(if ($b.Note) { " ($($b.Note))" }) }
"== Apps available for launch-time measurement: " + (($report.MeasurableApps | ForEach-Object { $_.Name }) -join ', ')
"== Temp sizes"
foreach ($t in $report.TempSizesMB) { "  {0}: {1} MB" -f $t.Path, $t.SizeMB }
""
"Report saved: " + (Hide-Private $file)
