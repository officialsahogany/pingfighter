param(
 [Parameter(Mandatory=$true)][string]$OutputRoot,
 [Parameter(Mandatory=$true)][string]$LoadoutPath,
 [ValidateSet('smasher','viper')][string]$Character='smasher',
 [ValidateRange(10,300)][int]$Seconds=120,
 [switch]$DiagnosticDuringPlay,
 [switch]$Reverse,
 [string]$GodotExe='C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64.exe'
)
$ErrorActionPreference='Stop'
$project=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'stutter_f_external_io_guard.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$flag=Get-MeasurementLaneFlagPath
$token=[guid]::NewGuid().ToString()
$ownedFlag=$false
$caller=[Diagnostics.Process]::GetCurrentProcess()
$originalPriority=$caller.PriorityClass
$child=$null
$receipt=[ordered]@{character=$Character;seconds=$Seconds;diagnostic=[bool]$DiagnosticDuringPlay;reverse=[bool]$Reverse;started_utc=[DateTime]::UtcNow.ToString('o');samples=@();engine_exit=$null;performance_admitted=$false}
$filter="Name LIKE 'Godot%' OR Name LIKE 'DiskHearts%' OR Name LIKE 'Lingpia%' OR Name LIKE 'PingFighter%'"
try {
 if(Test-Path -LiteralPath $flag){throw 'Foreign measurement lane; launch blocked regardless of age'}
 $null=Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'D1 real loadout Vulkan harness' -AllowDuringPlay
 $caller.PriorityClass='BelowNormal'
 if($caller.PriorityClass -ne 'BelowNormal'){throw 'Caller priority verification failed'}
 if(Test-Path -LiteralPath $OutputRoot){throw 'OutputRoot exists; preserve earlier leg'}
 $null=New-Item -ItemType Directory -Path $OutputRoot
 $OutputRoot=(Resolve-Path -LiteralPath $OutputRoot).Path
 $receipt.initial_companions=@(Get-CimInstance Win32_Process -Filter $filter | Select-Object ProcessId,ParentProcessId,CommandLine)
 if(-not $DiagnosticDuringPlay -and $receipt.initial_companions.Count -gt 0){throw 'Exclusive D1 performance admission requires companion zero'}
 if(-not $DiagnosticDuringPlay){
  $stream=[IO.File]::Open($flag,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
  try{$bytes=[Text.Encoding]::UTF8.GetBytes($token);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
  $ownedFlag=$true
 }
 $receipt.head=(& git -C (Split-Path $project) rev-parse HEAD).Trim()
 $receipt.loadout_sha256=(Get-FileHash -LiteralPath $LoadoutPath).Hash
 $receipt.wrapper_sha256=(Get-FileHash -LiteralPath $PSCommandPath).Hash
 $receipt.source_hashes=@{}
 foreach($path in @(& git -C (Split-Path $project) ls-files -- godot/scripts godot/scenes godot/tools/stutter_m7_viper_live_probe.gd godot/tools/stutter_f_ember_rules_fixture.gd godot/tools/stutter_m1_display_profile.gd) + @('godot/tools/d1_pillar_live_probe.gd')){
  if($path.EndsWith('.gd')){$receipt.source_hashes[$path]=(Get-FileHash -LiteralPath (Join-Path (Split-Path $project) $path)).Hash}
 }
 $userdata=Join-Path $OutputRoot 'appdata/Godot/app_userdata/pingfighter'
 $null=New-Item -ItemType Directory -Path $userdata -Force
 $log=Join-Path $OutputRoot ("godot_{0}_{1}.log" -f $PID,[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
 $arguments=@('--path',$project,'--rendering-method','forward_plus','--rendering-driver','vulkan','--resolution','2020x1246','--windowed','--log-file',$log,'--script','res://tools/d1_pillar_live_probe.gd')
 $psi=[Diagnostics.ProcessStartInfo]::new()
 $psi.FileName=$GodotExe
 $psi.UseShellExecute=$false
 $psi.CreateNoWindow=$true
 $psi.RedirectStandardOutput=$true
 $psi.RedirectStandardError=$true
 $psi.StandardOutputEncoding=[Text.Encoding]::UTF8
 $psi.StandardErrorEncoding=[Text.Encoding]::UTF8
 $psi.Arguments=(@($arguments | ForEach-Object {if($_ -match '["\r\n]'){throw 'Invalid argument'};'"'+$_+'"'}) -join ' ')
 $settings=@{
  APPDATA=(Join-Path $OutputRoot 'appdata');STUTTER_M7_OUTPUT=$OutputRoot.Replace('\','/');STUTTER_M7_SECONDS=[string]$Seconds
  D1_CHARACTER=$Character;D1_LOADOUT=([IO.Path]::GetFullPath($LoadoutPath)).Replace('\','/')
  PILLAR_HUD_RETAINED_ENABLE='1';PILLAR_HUD_RETAINED_REVERSE=$(if($Reverse){'1'}else{'0'})
  PINGFIGHTER_BATTLE_PERF_LOG='1';PINGFIGHTER_BATTLE_PERF_DETAIL='1';PINGFIGHTER_BATTLE_PERF_SAMPLES='1'
  PINGFIGHTER_BATTLE_PERF_RING='0';PINGFIGHTER_BATTLE_PERF_INTERVAL_SEC='2'
  STUTTER_M1_DISPLAY_PROFILE='{"renderer":"forward_plus","width":2020,"height":1246,"fullscreen":false,"screen":0,"vsync":"off"}'
 }
 foreach($name in $settings.Keys){$psi.EnvironmentVariables[$name]=$settings[$name]}
 if($ownedFlag){$psi.EnvironmentVariables['PINGFIGHTER_MEASUREMENT_LANE_TOKEN']=$token}
 $receipt.environment=$settings
 Initialize-StutterFNativeIo
 $child=[Diagnostics.Process]::new()
 $child.StartInfo=$psi
 if(-not $ownedFlag -and (Test-Path -LiteralPath $flag)){throw 'Foreign measurement lane opened before launch'}
 $null=$child.Start()
 $stdout=$child.StandardOutput.ReadToEndAsync()
 $stderr=$child.StandardError.ReadToEndAsync()
 $child.PriorityClass='BelowNormal'
 if($child.PriorityClass -ne 'BelowNormal'){throw 'Engine priority verification failed'}
 $receipt.child_pid=$child.Id
 Write-Output "D1_LIVE_STARTED pid=$($child.Id) character=$Character diagnostic=$DiagnosticDuringPlay output=$OutputRoot"
 $deadline=[DateTime]::UtcNow.AddSeconds(720+$Seconds)
 while(-not $child.WaitForExit(5000)){
  if((Test-Path -LiteralPath $flag) -and (-not $ownedFlag -or [IO.File]::ReadAllText($flag).Trim() -ne $token)){throw 'Foreign measurement lane opened during diagnostic leg; stop only the owned probe'}
  $child.Refresh()
  if($child.PriorityClass -ne 'BelowNormal'){$child.PriorityClass='BelowNormal'}
  if($child.PriorityClass -ne 'BelowNormal'){throw 'Engine priority drift'}
  $companions=@(Get-CimInstance Win32_Process -Filter $filter | Where-Object {$_.ProcessId -ne $child.Id} | Select-Object ProcessId,ParentProcessId,CommandLine)
  $io=if($DiagnosticDuringPlay){@{diagnostic_not_admitted=$true}}else{Get-StutterFExternalIoSample}
  $receipt.samples+=@{utc=[DateTime]::UtcNow.ToString('o');priority=[string]$child.PriorityClass;companions=$companions;io=$io}
  if([DateTime]::UtcNow -gt $deadline){throw 'Owned D1 probe timeout'}
 }
 $receipt.engine_exit=$child.ExitCode
 $text=$stdout.GetAwaiter().GetResult()
 $errors=$stderr.GetAwaiter().GetResult()
 [IO.File]::WriteAllText((Join-Path $OutputRoot 'stdout.log'),$text)
 [IO.File]::WriteAllText((Join-Path $OutputRoot 'stderr.log'),$errors)
 $receipt.errors=@(($text+[Environment]::NewLine+$errors) -split '\r?\n' | Where-Object {Test-GodotSeriousErrorLine -Line $_})
 $receipt.source_changed=@($receipt.source_hashes.Keys | Where-Object { (Get-FileHash -LiteralPath (Join-Path (Split-Path $project) $_)).Hash -ne $receipt.source_hashes[$_] })
 if($receipt.source_changed.Count){throw 'Runtime source changed during this leg; retain but reject the measurement'}
 if($receipt.engine_exit -ne 0 -or -not $text.Contains('M7_LIVE_PROBE_END reason=complete') -or $receipt.errors.Count){throw "D1 collection failed: exit=$($receipt.engine_exit) errors=$($receipt.errors.Count)"}
 $receipt.performance_admitted=(-not $DiagnosticDuringPlay -and @($receipt.samples | Where-Object {$_.companions.Count -gt 0 -or -not (Test-StutterFExternalIoClear $_.io)}).Count -eq 0)
 Write-Output "D1_LIVE_COLLECTION_OK engine_exit=0 performance_admitted=$($receipt.performance_admitted) output=$OutputRoot"
} finally {
 try {
  if($null -ne $child -and -not $child.HasExited){$child.Kill();$child.WaitForExit()}
  $receipt.finished_utc=[DateTime]::UtcNow.ToString('o')
  if(Test-Path -LiteralPath $OutputRoot){$receipt | ConvertTo-Json -Depth 16 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $OutputRoot 'receipt.json')}
 } finally {
  try{if($ownedFlag -and (Test-Path -LiteralPath $flag) -and [IO.File]::ReadAllText($flag).Trim() -eq $token){Remove-Item -LiteralPath $flag}}
  finally{$caller.PriorityClass=$originalPriority}
 }
}
