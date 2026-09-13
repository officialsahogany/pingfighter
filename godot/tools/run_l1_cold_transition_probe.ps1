param(
 [Parameter(Mandatory=$true)][string]$OutputRoot,
 [Parameter(Mandatory=$true)][string]$LoadoutPath,
 [ValidateSet('smasher','viper')][string]$Character='viper',
 [ValidateRange(10,300)][int]$Seconds=120,
 [switch]$DiagnosticDuringPlay,
 [switch]$Reverse,
 [switch]$Baseline,
 [string]$RemoteDebug='',
 [string]$AssetReceiptPath='D:\tmp\l1_rev1_20260913\fixture_v3\private_copy_receipt.json',
 [string]$GodotExe='C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64.exe'
)
$ErrorActionPreference='Stop'
if(-not $OutputRoot.Contains('d1_rev6_')){throw 'OutputRoot must include d1_rev6_ (inherited probe isolation contract)'}
$project=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'stutter_f_external_io_guard.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$flag=Get-MeasurementLaneFlagPath
$token=[guid]::NewGuid().ToString()
$ownedFlag=$false
$ownedOutput=$false
$caller=[Diagnostics.Process]::GetCurrentProcess()
$originalPriority=$caller.PriorityClass
$child=$null
$childStarted=$false
$receipt=[ordered]@{character=$Character;seconds=$Seconds;diagnostic=[bool]$DiagnosticDuringPlay;reverse=[bool]$Reverse;baseline=[bool]$Baseline;started_utc=[DateTime]::UtcNow.ToString('o');samples=@();engine_exit=$null;performance_admitted=$false}
$filter="Name LIKE 'Godot%' OR Name LIKE 'DiskHearts%' OR Name LIKE 'Lingpia%' OR Name LIKE 'PingFighter%'"
try {
 if(Test-Path -LiteralPath $flag){throw 'Foreign measurement lane; launch blocked regardless of age'}
 $null=Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'L1 real loadout Vulkan harness' -AllowDuringPlay
 $caller.PriorityClass='BelowNormal'
 if($caller.PriorityClass -ne 'BelowNormal'){throw 'Caller priority verification failed'}
 if(Test-Path -LiteralPath $OutputRoot){throw 'OutputRoot exists; preserve earlier leg'}
 $null=New-Item -ItemType Directory -Path $OutputRoot
 $ownedOutput=$true
 $OutputRoot=(Resolve-Path -LiteralPath $OutputRoot).Path
 $receipt.initial_companions=@(Get-CimInstance Win32_Process -Filter $filter | Select-Object ProcessId,ParentProcessId,CommandLine)
 if(-not $DiagnosticDuringPlay -and $receipt.initial_companions.Count -gt 0){throw 'Exclusive L1 performance admission requires companion zero'}
 if(-not $DiagnosticDuringPlay){
  $stream=[IO.File]::Open($flag,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
  try{$bytes=[Text.Encoding]::UTF8.GetBytes($token);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
  $ownedFlag=$true
 }
 $receipt.head=(& git -c ('safe.directory='+(Split-Path $project).Replace('\','/')) -C (Split-Path $project) rev-parse HEAD).Trim()
 if(-not (Test-Path -LiteralPath $AssetReceiptPath)){throw 'Full asset fixture receipt required'}
 $receipt.asset_receipt=Get-Content -Raw -Encoding UTF8 -LiteralPath $AssetReceiptPath | ConvertFrom-Json
 $receipt.asset_receipt_sha256=(Get-FileHash -LiteralPath $AssetReceiptPath).Hash
 # Each process starts with the same empty project-local shader cache. Retain
 # the preceding leg's cache in this owned tree instead of warming the ON leg
 # with the OFF leg's products. Driver-global caches are outside this fixture.
 $shaderRoot=[IO.Path]::GetFullPath((Join-Path $project '.godot/shader_cache'))
 $shaderArchive=[IO.Path]::GetFullPath((Join-Path $project ('.godot/l1_shader_cache_archives/'+$token)))
 $ownedCacheRoot=[IO.Path]::GetFullPath((Join-Path $project '.godot')).TrimEnd('\')+'\'
 if(-not $shaderRoot.StartsWith($ownedCacheRoot,[StringComparison]::OrdinalIgnoreCase) -or -not $shaderArchive.StartsWith($ownedCacheRoot,[StringComparison]::OrdinalIgnoreCase)){throw 'Shader cache path escaped owned tree'}
 if(Test-Path -LiteralPath $shaderRoot){
  if(((Get-Item -LiteralPath $shaderRoot).Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw 'Linked shader cache is not owned'}
  $null=New-Item -ItemType Directory -Force -Path (Split-Path $shaderArchive)
  Move-Item -LiteralPath $shaderRoot -Destination $shaderArchive
  $receipt.previous_shader_cache_archive=$shaderArchive
 }
 $receipt.shader_cache_start_empty=(-not (Test-Path -LiteralPath $shaderRoot))
 & py -3.12 (Join-Path $PSScriptRoot 'verify_l1_cold_fixture.py') --receipt $AssetReceiptPath --output (Join-Path $OutputRoot 'fixture_before.json')
 if($LASTEXITCODE -ne 0){throw 'Full asset fixture validation failed'}
 if($Baseline){
  & git -c ('safe.directory='+(Split-Path $project).Replace('\','/')) -C (Split-Path $project) diff --quiet 6da66f10d3d9ca03b72e08a1324ba2c7fbe19769 -- godot/scripts godot/scenes godot/project.godot
  if($LASTEXITCODE -ne 0){throw 'Cold OFF baseline must use unchanged production sources'}
 }
 $receipt.loadout_sha256=(Get-FileHash -LiteralPath $LoadoutPath).Hash
 $receipt.engine_sha256=(Get-FileHash -LiteralPath $GodotExe).Hash
 $receipt.engine_path=[IO.Path]::GetFullPath($GodotExe)
 $receipt.wrapper_sha256=(Get-FileHash -LiteralPath $PSCommandPath).Hash
 $receipt.source_hashes=@{}
 foreach($path in @(& git -c ('safe.directory='+(Split-Path $project).Replace('\','/')) -C (Split-Path $project) ls-files --cached --others --exclude-standard -- godot/scripts godot/scenes godot/project.godot godot/tools/stutter_m7_viper_live_probe.gd godot/tools/stutter_f_ember_rules_fixture.gd godot/tools/stutter_m1_display_profile.gd) + @('godot/tools/d1_pillar_live_probe.gd','godot/tools/l1_cold_transition_probe.gd')){
  $receipt.source_hashes[$path]=(Get-FileHash -LiteralPath (Join-Path (Split-Path $project) $path)).Hash
 }
 $runtimeRecords=Join-Path $OutputRoot 'runtime_resource_paths.json'
 $runtimePathsJson=@($receipt.source_hashes.Keys | Where-Object { $_ -match '\.(gd|tscn|scn|tres|res|gdshader)$' } | ForEach-Object { 'res://'+$_.Substring(6) }) | ConvertTo-Json
 [IO.File]::WriteAllText($runtimeRecords, $runtimePathsJson, [Text.UTF8Encoding]::new($false))
 $userdata=Join-Path $OutputRoot 'appdata/Godot/app_userdata/pingfighter'
 $null=New-Item -ItemType Directory -Path $userdata -Force
 $log=Join-Path $OutputRoot ("godot_{0}_{1}.log" -f $PID,[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
 $arguments=@('--verbose','--path',$project,'--rendering-method','forward_plus','--rendering-driver','vulkan','--resolution','3840x2160','--fullscreen','--log-file',$log,'--script','res://tools/l1_cold_transition_probe.gd')
 if($RemoteDebug){$arguments+=@('--remote-debug',$RemoteDebug)}
 $receipt.remote_debug=$RemoteDebug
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
  L1_IMPORT_RECORDS=(Join-Path (Split-Path $AssetReceiptPath) 'fixture_import_records.json').Replace('\','/')
  L1_RUNTIME_RECORDS=$runtimeRecords.Replace('\','/')
  PILLAR_HUD_RETAINED_ENABLE='1';PILLAR_HUD_RETAINED_REVERSE='0';L1_REV1_REVERSE=$(if($Reverse){'1'}else{'0'})
  L1_DISABLE_PREWARM_SLICING=$(if($Reverse){'1'}else{'0'})
  PINGFIGHTER_BATTLE_PERF_LOG='1';PINGFIGHTER_BATTLE_PERF_DETAIL='1';PINGFIGHTER_BATTLE_PERF_SAMPLES='1'
  PINGFIGHTER_BATTLE_PERF_RING='0';PINGFIGHTER_BATTLE_PERF_INTERVAL_SEC='2'
  STUTTER_M1_DISPLAY_PROFILE='{"renderer":"forward_plus","width":3840,"height":2160,"fullscreen":true,"screen":0,"vsync":"off"}'
 }
 foreach($name in $settings.Keys){$psi.EnvironmentVariables[$name]=$settings[$name]}
 if($ownedFlag){$psi.EnvironmentVariables['PINGFIGHTER_MEASUREMENT_LANE_TOKEN']=$token}
 $receipt.environment=$settings
 Initialize-StutterFNativeIo
 if(-not $DiagnosticDuringPlay){
  $ioDeadline=[DateTime]::UtcNow.AddMinutes(3)
  $clearSamples=0
  $receipt.prelaunch_io=@()
  while($clearSamples -lt 2 -and [DateTime]::UtcNow -lt $ioDeadline){
   $sample=Get-StutterFExternalIoSample
   $receipt.prelaunch_io+=@($sample)
   if(Test-StutterFExternalIoClear $sample){$clearSamples++}else{$clearSamples=0}
   if($clearSamples -lt 2){Start-Sleep -Seconds 2}
  }
  if($clearSamples -lt 2){throw 'External Git/LFS IO never cleared; no timing process launched'}
  $receipt.prelaunch_companions=@(Get-CimInstance Win32_Process -Filter $filter | Select-Object ProcessId,ParentProcessId,CommandLine)
  if($receipt.prelaunch_companions.Count -gt 0){throw 'A companion started during preflight; no timing process launched'}
 }
 $child=[Diagnostics.Process]::new()
 $child.StartInfo=$psi
 if(-not $ownedFlag -and (Test-Path -LiteralPath $flag)){throw 'Foreign measurement lane opened before launch'}
 $null=$child.Start()
 $childStarted=$true
 $stdout=$child.StandardOutput.ReadToEndAsync()
 $stderr=$child.StandardError.ReadToEndAsync()
 $child.PriorityClass='BelowNormal'
 if($child.PriorityClass -ne 'BelowNormal'){throw 'Engine priority verification failed'}
 $receipt.child_pid=$child.Id
 $receipt.child_start_utc=$child.StartTime.ToUniversalTime().ToString('o')
 Write-Output "L1_LIVE_STARTED pid=$($child.Id) character=$Character diagnostic=$DiagnosticDuringPlay output=$OutputRoot"
 $deadline=[DateTime]::UtcNow.AddSeconds(720+$Seconds)
 while(-not $child.WaitForExit(5000)){
  if((Test-Path -LiteralPath $flag) -and (-not $ownedFlag -or [IO.File]::ReadAllText($flag).Trim() -ne $token)){throw 'Foreign measurement lane opened during diagnostic leg; stop only the owned probe'}
  $child.Refresh()
  if($child.PriorityClass -ne 'BelowNormal'){$child.PriorityClass='BelowNormal'}
  if($child.PriorityClass -ne 'BelowNormal'){throw 'Engine priority drift'}
  $companions=@(Get-CimInstance Win32_Process -Filter $filter | Where-Object {$_.ProcessId -ne $child.Id} | Select-Object ProcessId,ParentProcessId,CommandLine)
  $io=if($DiagnosticDuringPlay){@{diagnostic_not_admitted=$true}}else{Get-StutterFExternalIoSample}
  $receipt.samples+=@{utc=[DateTime]::UtcNow.ToString('o');priority=[string]$child.PriorityClass;companions=$companions;io=$io}
  if([DateTime]::UtcNow -gt $deadline){throw 'Owned L1 probe timeout'}
 }
 $receipt.engine_exit=$child.ExitCode
 $text=$stdout.GetAwaiter().GetResult()
 $errors=$stderr.GetAwaiter().GetResult()
 [IO.File]::WriteAllText((Join-Path $OutputRoot 'stdout.log'),$text)
 [IO.File]::WriteAllText((Join-Path $OutputRoot 'stderr.log'),$errors)
 $receipt.errors=@(($text+[Environment]::NewLine+$errors) -split '\r?\n' | Where-Object {Test-GodotSeriousErrorLine -Line $_})
 $receipt.objectdb_leak=($text.Contains('ObjectDB instances leaked') -or $errors.Contains('ObjectDB instances leaked'))
 $receipt.objectdb_classification=$(if($receipt.objectdb_leak){'unclassified_shutdown_warning'}else{'none'})
 $receipt.source_changed=@($receipt.source_hashes.Keys | Where-Object { (Get-FileHash -LiteralPath (Join-Path (Split-Path $project) $_)).Hash -ne $receipt.source_hashes[$_] })
 & py -3.12 (Join-Path $PSScriptRoot 'verify_l1_cold_fixture.py') --receipt $AssetReceiptPath --output (Join-Path $OutputRoot 'fixture_after.json') --compare (Join-Path $OutputRoot 'fixture_before.json')
 $receipt.fixture_unchanged=($LASTEXITCODE -eq 0)
 if(-not $receipt.fixture_unchanged){throw 'Full asset fixture changed during leg'}
 if($receipt.source_changed.Count){throw 'Runtime source changed during this leg; retain but reject the measurement'}
 if($receipt.engine_exit -ne 0 -or -not $text.Contains('M7_LIVE_PROBE_END reason=complete') -or $receipt.errors.Count){throw "L1 collection failed: exit=$($receipt.engine_exit) errors=$($receipt.errors.Count) leak=$($receipt.objectdb_leak)"}
 $receipt.performance_admitted=(-not $DiagnosticDuringPlay -and @($receipt.samples | Where-Object {$_.companions.Count -gt 0 -or -not (Test-StutterFExternalIoClear $_.io)}).Count -eq 0)
 Write-Output "L1_LIVE_COLLECTION_OK engine_exit=0 performance_admitted=$($receipt.performance_admitted) objectdb=$($receipt.objectdb_classification) output=$OutputRoot"
} finally {
 try {
  if($childStarted -and -not $child.HasExited){$child.Kill();$child.WaitForExit()}
  $receipt.finished_utc=[DateTime]::UtcNow.ToString('o')
  if($ownedOutput){$receipt | ConvertTo-Json -Depth 16 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $OutputRoot 'receipt.json')}
 } finally {
  try{if($ownedFlag -and (Test-Path -LiteralPath $flag) -and [IO.File]::ReadAllText($flag).Trim() -eq $token){Remove-Item -LiteralPath $flag}}
  finally{$caller.PriorityClass=$originalPriority}
 }
}
