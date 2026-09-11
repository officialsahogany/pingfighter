param(
 [Parameter(Mandatory=$true)][string]$GodotExe,
 [Parameter(Mandatory=$true)][string]$OutputRoot,
 [ValidateSet('A','B')][string]$Variant='B',
 [ValidateRange(10,300)][int]$Seconds=90,
 [switch]$Instrument
)
$ErrorActionPreference='Stop'
$project=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'stutter_f_external_io_guard.ps1')
$flag=Get-MeasurementLaneFlagPath
$token=[guid]::NewGuid().ToString()
$ownedFlag=$false
$caller=[Diagnostics.Process]::GetCurrentProcess()
$originalPriority=$caller.PriorityClass
$names=@('APPDATA','STUTTER_M7_OUTPUT','STUTTER_M7_SECONDS','STUTTER_M7_BASELINE','STUTTER_M7_PROFILE','STUTTER_M1_DISPLAY_PROFILE','PINGFIGHTER_BATTLE_PERF_LOG','PINGFIGHTER_BATTLE_PERF_DETAIL','PINGFIGHTER_BATTLE_PERF_SAMPLES','PINGFIGHTER_BATTLE_PERF_RING','PINGFIGHTER_BATTLE_PERF_INTERVAL_SEC','PINGFIGHTER_MEASUREMENT_LANE_TOKEN')
$previous=@{}
foreach($name in $names){$previous[$name]=[Environment]::GetEnvironmentVariable($name,'Process')}
$child=$null
$processFilter="Name LIKE 'Godot%' OR Name LIKE 'DiskHearts%' OR Name LIKE 'Lingpia%' OR Name LIKE 'PingFighter%'"
$receipt=[ordered]@{variant=$Variant;seconds=$Seconds;started_utc=[DateTime]::UtcNow.ToString('o');samples=@();engine_exit=$null}
try {
 if(Test-Path -LiteralPath $flag){throw 'Foreign measurement lane; launch blocked regardless of age'}
 $null=Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'M7 real S1 paired probe' -AllowDuringPlay
 $caller.PriorityClass='BelowNormal'
 if($caller.PriorityClass -ne 'BelowNormal'){throw 'Caller priority not BelowNormal'}
 if(Test-Path -LiteralPath $OutputRoot){throw 'OutputRoot already exists; preserve prior leg'}
 $null=New-Item -ItemType Directory -Path $OutputRoot
 $OutputRoot=(Resolve-Path -LiteralPath $OutputRoot).Path
 $receipt.output=$OutputRoot
 $receipt.head=(& git -C (Split-Path $project) rev-parse HEAD).Trim()
 $receipt.probe_sha256=(Get-FileHash -LiteralPath (Join-Path $PSScriptRoot 'stutter_m7_viper_live_probe.gd')).Hash
 $receipt.instrument=[bool]$Instrument
 $receipt.source_hashes=@{}
 foreach($path in @('scripts/characters/viper_frame_cost_policy.gd','scripts/characters/viper_player_controller.gd','scripts/characters/viper_jetpack_state.gd','scripts/characters/viper_skill_runtime.gd','scripts/characters/viper_skill_activation_runtime.gd','scripts/characters/smasher_player_controller.gd','scripts/ball/ball_update_controller.gd','scripts/core/battle_scene_update_callbacks.gd','tools/stutter_m7_viper_live_probe.gd','tools/run_stutter_m7_viper_live.ps1')){
  $receipt.source_hashes[$path]=(Get-FileHash -LiteralPath (Join-Path $project $path)).Hash
 }
 $userdata=Join-Path $OutputRoot 'appdata/Godot/app_userdata/pingfighter'
 $null=New-Item -ItemType Directory -Path $userdata -Force
 Copy-Item -LiteralPath (Join-Path $env:APPDATA 'Godot/app_userdata/pingfighter/display_settings.cfg') -Destination $userdata
 $receipt.display_config_sha256=(Get-FileHash -LiteralPath (Join-Path $userdata 'display_settings.cfg')).Hash
 $stream=[IO.File]::Open($flag,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
 try {$bytes=[Text.Encoding]::UTF8.GetBytes($token);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
 $ownedFlag=$true
 $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN=$token
 $env:APPDATA=Join-Path $OutputRoot 'appdata'
 $env:STUTTER_M7_OUTPUT=$OutputRoot.Replace('\','/')
 $env:STUTTER_M7_SECONDS=[string]$Seconds
 $env:STUTTER_M7_BASELINE=$(if($Variant -eq 'A'){'1'}else{'0'})
 $env:STUTTER_M7_PROFILE=$(if($Instrument){'1'}else{'0'})
 $env:STUTTER_M1_DISPLAY_PROFILE='{"renderer":"forward_plus","width":3840,"height":2160,"fullscreen":true,"screen":0,"vsync":"off"}'
 $env:PINGFIGHTER_BATTLE_PERF_LOG='1'
 $env:PINGFIGHTER_BATTLE_PERF_DETAIL='1'
 $env:PINGFIGHTER_BATTLE_PERF_SAMPLES='1'
 $env:PINGFIGHTER_BATTLE_PERF_RING='0'
 $env:PINGFIGHTER_BATTLE_PERF_INTERVAL_SEC='2'
 Initialize-StutterFNativeIo
 $receipt.initial_companions=@(Get-CimInstance Win32_Process -Filter $processFilter | Select-Object ProcessId,ParentProcessId,CommandLine)
 if(@($receipt.initial_companions | Where-Object {([string]$_.CommandLine) -notmatch '(?:^|\s)--editor(?:\s|$)'}).Count -gt 0){throw 'Non-editor companion blocks M7 performance admission'}
 $receipt.samples+=@{utc=[DateTime]::UtcNow.ToString('o');phase='before';io=(Get-StutterFExternalIoSample)}
 $log=Join-Path $OutputRoot ("godot_{0}_{1}.log" -f $PID,[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
 $args=@('--path',$project,'--rendering-method','forward_plus','--rendering-driver','vulkan','--resolution','3840x2160','--fullscreen','--log-file',$log,'--script','res://tools/stutter_m7_viper_live_probe.gd')
 $psi=New-Object Diagnostics.ProcessStartInfo
 $psi.FileName=$GodotExe
 $psi.UseShellExecute=$false
 $psi.CreateNoWindow=$true
 $psi.RedirectStandardOutput=$true
 $psi.RedirectStandardError=$true
 foreach($arg in $args){if($arg.Contains('"')){throw 'Embedded native quote unsupported'}}
 $psi.Arguments=($args | ForEach-Object {'"'+$_+'"'}) -join ' '
 $child=New-Object Diagnostics.Process
 $child.StartInfo=$psi
 $null=$child.Start()
 $stdout=$child.StandardOutput.ReadToEndAsync()
 $stderr=$child.StandardError.ReadToEndAsync()
 $child.PriorityClass='BelowNormal'
 $receipt.child_pid=$child.Id
 $receipt.child_priority=[string]$child.PriorityClass
 if($child.PriorityClass -ne 'BelowNormal'){throw 'Child priority verification failed'}
 $deadline=[DateTime]::UtcNow.AddSeconds(720+$Seconds)
 while(-not $child.WaitForExit(5000)){
  $godotRows=@(Get-CimInstance Win32_Process -Filter $processFilter | ForEach-Object { $p=Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue; @{pid=$_.ProcessId;parent=$_.ParentProcessId;cpu_sec=$p.CPU;priority=[string]$p.PriorityClass;command=$_.CommandLine} })
  $receipt.samples+=@{utc=[DateTime]::UtcNow.ToString('o');phase='during';io=(Get-StutterFExternalIoSample);godot=$godotRows}
  if([DateTime]::UtcNow -gt $deadline){throw 'Owned M7 probe timeout'}
 }
 $receipt.engine_exit=$child.ExitCode
 $receipt.samples+=@{utc=[DateTime]::UtcNow.ToString('o');phase='after';io=(Get-StutterFExternalIoSample)}
 $text=$stdout.Result
 $errors=$stderr.Result
 [IO.File]::WriteAllText((Join-Path $OutputRoot 'stdout.log'),$text)
 [IO.File]::WriteAllText((Join-Path $OutputRoot 'stderr.log'),$errors)
 $receipt.error_lines=@($errors -split "`r?`n" | Where-Object {$_ -match '^(SCRIPT ERROR:|ERROR:)'})
 if($receipt.engine_exit -ne 0 -or -not $text.Contains('M7_LIVE_PROBE_END reason=complete')){throw "M7 collection failed: engine exit $($receipt.engine_exit)"}
 Write-Output "M7_COLLECTION_OK engine_exit=$($receipt.engine_exit) errors=$($receipt.error_lines.Count) acceptance=pending output=$OutputRoot"
} finally {
 try {
  try {
   if($null -ne $child -and -not $child.HasExited){
    $identity=Get-CimInstance Win32_Process -Filter ("ProcessId="+$child.Id)
    if($identity.ParentProcessId -eq $PID -and ([string]$identity.CommandLine).Contains($OutputRoot)){Stop-Process -Id $child.Id; $child.WaitForExit()}
   }
  } finally {
   $receipt.finished_utc=[DateTime]::UtcNow.ToString('o')
   if(Test-Path -LiteralPath $OutputRoot){$receipt | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $OutputRoot 'receipt.json') -Encoding UTF8}
  }
 } finally {
  try {
   if($ownedFlag -and (Test-Path -LiteralPath $flag) -and ([IO.File]::ReadAllText($flag)).Trim() -eq $token){Remove-Item -LiteralPath $flag}
  } finally {
   try {foreach($name in $names){[Environment]::SetEnvironmentVariable($name,$previous[$name],'Process')}}
   finally {$caller.PriorityClass=$originalPriority}
  }
 }
}
