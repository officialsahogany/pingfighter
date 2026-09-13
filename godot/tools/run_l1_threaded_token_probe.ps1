param([Parameter(Mandatory=$true)][string]$OutputRoot, [string[]]$Modes=@('none','sync','harvest','abandon'))
$ErrorActionPreference='Stop'
$project=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $project 'tools/assert_no_interactive_godot_game.ps1')
$caller=[Diagnostics.Process]::GetCurrentProcess()
$original=$caller.PriorityClass
$child=$null
$childStarted=$false
try {
 . (Join-Path $PSScriptRoot 'agent_storage_budget.ps1')
 $raceCopies=@($Modes | Where-Object {$_ -in @('race','race_defer','race_settle')}).Count
 $null=Assert-AgentStorageBudget -Destination $OutputRoot -EstimatedBytes ([long]157286400 * [Math]::Max(1,$raceCopies))
 $null=New-Item -ItemType Directory -Force -Path $OutputRoot
 $null=Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'L1 native threaded token classification' -AllowDuringPlay
 $caller.PriorityClass='BelowNormal'
 if($caller.PriorityClass -ne 'BelowNormal'){throw 'Caller priority failed'}
 foreach($mode in $Modes){
  if($mode -notin @('none','sync','harvest','harvest_subthreads','abandon','race','race_defer','race_settle')){throw 'Unsupported mode'}
  $case=Join-Path $OutputRoot ('token_'+$mode+'_'+$PID+'_'+[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
  $null=New-Item -ItemType Directory -Path $case
  $psi=[Diagnostics.ProcessStartInfo]::new()
  $psi.FileName='C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe'
  $psi.Arguments='--headless --verbose --path "'+$project+'" --log-file "'+(Join-Path $case 'godot.log')+'" --script "'+(Join-Path $PSScriptRoot 'l1_threaded_token_probe.gd')+'"'
  $psi.UseShellExecute=$false
  $psi.CreateNoWindow=$true
  $psi.RedirectStandardOutput=$true
  $psi.RedirectStandardError=$true
  $psi.EnvironmentVariables['APPDATA']=Join-Path $case 'appdata'
  $psi.EnvironmentVariables['L1_TOKEN_MODE']=$mode
  $child=[Diagnostics.Process]::new()
  $childStarted=$false
  $child.StartInfo=$psi
  $null=$child.Start()
  $childStarted=$true
  $stdout=$child.StandardOutput.ReadToEndAsync()
  $stderr=$child.StandardError.ReadToEndAsync()
  $child.PriorityClass='BelowNormal'
  if($child.PriorityClass -ne 'BelowNormal'){throw 'Child priority failed'}
  $deadline=[DateTime]::UtcNow.AddSeconds(120)
  while(-not $child.WaitForExit(5000)){if([DateTime]::UtcNow -gt $deadline){throw 'Owned token probe timeout'}}
  $out=$stdout.Result
  $err=$stderr.Result
  [IO.File]::WriteAllText((Join-Path $case 'stdout.log'),$out,[Text.UTF8Encoding]::new($false))
  [IO.File]::WriteAllText((Join-Path $case 'stderr.log'),$err,[Text.UTF8Encoding]::new($false))
  $log=Get-Content -LiteralPath (Join-Path $case 'godot.log') -Raw
  $leaks=@([regex]::Matches($log,'(?m)^Leaked instance:')).Count
  Write-Output "L1_TOKEN_WRAPPER mode=$mode exit=$($child.ExitCode) leaked_instances=$leaks path=$case"
  $log -split "`n" | Where-Object {$_ -match '^L1_TOKEN_PROBE|^SCRIPT ERROR|^ERROR:'} | Write-Output
  if($child.ExitCode -ne 0 -or $log -notmatch 'L1_TOKEN_PROBE_END' -or $log -match '(?m)^(SCRIPT ERROR|ERROR):'){throw 'Native token probe failed'}
  $child.Dispose()
  $child=$null
  $childStarted=$false
 }
 Write-Output 'L1_TOKEN_WRAPPER_OK'
} finally {
 try {
  if($null -ne $child){if($childStarted -and -not $child.HasExited){$child.Kill();$child.WaitForExit()};$child.Dispose()}
 } finally {$caller.PriorityClass=$original}
}
