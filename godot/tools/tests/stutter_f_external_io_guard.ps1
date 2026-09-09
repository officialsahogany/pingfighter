$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '../stutter_f_external_io_guard.ps1')
$checks=0
function Assert-IoGuard([bool]$Condition,[string]$Message){
    if(-not $Condition){throw $Message}
    $script:checks+=1
}
$empty=Get-StutterFExternalIoSample -ProcessRows @()
Assert-IoGuard (Test-StutterFExternalIoClear $empty) 'Empty process sample must admit measurement'
$quiet=Get-StutterFExternalIoSample -ProcessRows @(
    @{Name='git-lfs';IDProcess=12;IODataBytesPersec=33554431L},
    @{Name='Godot';IDProcess=13;IODataBytesPersec=999999999L},
    @{Name='git';IDProcess=0;IODataBytesPersec=999999999L})
Assert-IoGuard (Test-StutterFExternalIoClear $quiet) 'Small Git IO, owned engine IO and counter totals must not block'
$busy=Get-StutterFExternalIoSample -ProcessRows @(
    @{Name='git-lfs#2';IDProcess=14;IODataBytesPersec=33554432L},
    @{Name='git#1';IDProcess=15;IODataBytesPersec=301163036L})
Assert-IoGuard (-not (Test-StutterFExternalIoClear $busy)) 'Bulk filter/index IO must block regardless of frame results'
Assert-IoGuard (@($busy.processes).Count -eq 2) 'Both indexed and non-indexed Git process names must be retained'
$unavailable=Get-StutterFExternalIoSample -ProcessRows @()
$unavailable.error='counter unavailable fixture'
Assert-IoGuard (-not (Test-StutterFExternalIoClear $unavailable)) 'Unavailable telemetry must fail closed'
Write-Output ("stutter_f_external_io_guard: ok checks=$checks")
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'stutter_f_native_io_guard.ps1')
if($LASTEXITCODE -ne 0){throw 'Native IO admission seal failed'}
