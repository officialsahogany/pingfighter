#requires -Version 5.1
<#
.SYNOPSIS
    Register / unregister the HEAD full check scheduled task.

.DESCRIPTION
    Registers a per-user task that runs run_head_full_check.ps1 -IfNeeded every
    -IntervalMinutes. The runner decides whether a run is needed (HEAD moved
    since the last verdict, measurement lane free, game not being played unless
    the last verdict is older than 24 hours) and holds an exclusive lock, so a
    frequent trigger only costs a git rev-parse and a process scan.

    The task never elevates. It prefers an S4U logon; when a non-elevated
    account cannot register S4U it falls back to an interactive logon. Either
    way the job starts through `conhost --headless`, so no window appears.

    The legacy 03:00 nightly task is disabled by default: both jobs would
    compete for the same disk, and the nightly snapshot pipeline has not
    reached its test stage since 2026-09-07. -KeepLegacyNightly leaves it alone.

    Install:   powershell -ExecutionPolicy Bypass -File godot\tools\install_head_full_check_task.ps1
    Run now:   Start-ScheduledTask -TaskName LingpiaHeadCheck
    Uninstall: powershell -ExecutionPolicy Bypass -File godot\tools\install_head_full_check_task.ps1 -Uninstall
#>
param(
    [string]$TaskName = "LingpiaHeadCheck",
    [ValidateRange(5, 1440)]
    [int]$IntervalMinutes = 30,
    [string]$ExecutionTimeLimit = "PT12H",
    [string]$GodotExe = "",
    [string]$LegacyTaskName = "LingpiaNightlySmoke",
    [switch]$KeepLegacyNightly,
    [switch]$Uninstall
)

$ErrorActionPreference = "Stop"

if ($Uninstall) {
    if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
        Write-Host "Removed scheduled task '$TaskName'."
    }
    else {
        Write-Host "No scheduled task '$TaskName' found; nothing to remove."
    }
    Write-Host "The legacy task '$LegacyTaskName' is left as it is (Enable-ScheduledTask -TaskName $LegacyTaskName restores it)."
    return
}

$runner = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "run_head_full_check.ps1")).Path
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
if ([string]::IsNullOrWhiteSpace($GodotExe)) { $GodotExe = $env:GODOT_CONSOLE_EXE }
if ([string]::IsNullOrWhiteSpace($GodotExe)) { $GodotExe = $env:GODOT_EXE }
# Resolve once here so scheduled runs never fall back to the slow drive search.
$godot = Resolve-GodotConsolePath -GodotExe $GodotExe
$psExe = (Get-Command powershell.exe).Source
try {
    $limit = [System.Xml.XmlConvert]::ToTimeSpan($ExecutionTimeLimit)
}
catch {
    throw "ExecutionTimeLimit must be an ISO-8601 duration such as PT12H"
}
if ($limit -le [TimeSpan]::Zero) {
    throw "ExecutionTimeLimit must be greater than zero"
}

$arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}" -IfNeeded -GodotExe "{1}"' -f $runner, $godot
# `conhost --headless` gives the job a console without any window. A plain
# powershell.exe action flashes a window every trigger, and when Windows hands
# consoles to Windows Terminal the -WindowStyle Hidden request is ignored.
$conhost = Join-Path $env:SystemRoot 'System32\conhost.exe'
if (Test-Path -LiteralPath $conhost -PathType Leaf) {
    $action = New-ScheduledTaskAction -Execute $conhost -Argument ('--headless "{0}" {1}' -f $psExe, $arguments) `
        -WorkingDirectory (Split-Path $runner -Parent)
}
else {
    $action = New-ScheduledTaskAction -Execute $psExe -Argument $arguments -WorkingDirectory (Split-Path $runner -Parent)
}
$trigger = New-ScheduledTaskTrigger -Once -At ((Get-Date).AddMinutes(2)) -RepetitionInterval (New-TimeSpan -Minutes $IntervalMinutes)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -MultipleInstances IgnoreNew -ExecutionTimeLimit $limit
$userId = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$description = "HEAD full check: every *_smoke.gd on a persistent HEAD mirror whenever HEAD moves (run_head_full_check.ps1 -IfNeeded)"

$logonType = 'S4U'
try {
    $principal = New-ScheduledTaskPrincipal -UserId $userId -LogonType S4U -RunLevel Limited
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings `
        -Principal $principal -Description $description -Force | Out-Null
}
catch {
    Write-Warning ("S4U registration failed ({0}); using an interactive logon with a hidden window." -f $_.Exception.Message)
    $logonType = 'Interactive'
    $principal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Limited
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings `
        -Principal $principal -Description $description -Force | Out-Null
}

$registered = Get-ScheduledTask -TaskName $TaskName
$repetition = $registered.Triggers[0].Repetition
Write-Host ("Registered '{0}': every {1} min (repetition duration '{2}', empty = indefinite), logon {3}, limit {4}, non-elevated." -f `
    $TaskName, $IntervalMinutes, $repetition.Duration, $logonType, $ExecutionTimeLimit)
Write-Host "Runs:    $runner -IfNeeded"
Write-Host "Godot:   $godot"
Write-Host "Results: %LOCALAPPDATA%\LingpiaNightlySmoke (LAST_RESULT.txt, HEAD_CHECK_HISTORY.txt, head_check_trigger.log)"

if (-not $KeepLegacyNightly) {
    $legacy = Get-ScheduledTask -TaskName $LegacyTaskName -ErrorAction SilentlyContinue
    if ($null -ne $legacy -and $legacy.State -ne 'Disabled') {
        Disable-ScheduledTask -TaskName $LegacyTaskName | Out-Null
        Write-Host "Disabled the legacy task '$LegacyTaskName' (Enable-ScheduledTask -TaskName $LegacyTaskName restores it)."
    }
}
