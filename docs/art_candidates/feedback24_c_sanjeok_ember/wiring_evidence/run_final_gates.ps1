param([ValidateSet('smoke','warning','load','red')][string]$Gate)
$ErrorActionPreference='Stop'
Set-Location 'E:/codex_tmp/bosspong_fb24_c_sanjeok_art_20260911'
$projectPath=(Resolve-Path './godot').Path
$exe='C:/Users/woduq/Downloads/Godot_v4.6.2-stable_win64.exe/Godot_v4.6.2-stable_win64_console.exe'
$log="./godot/.godot/fb24_c_final_$Gate.txt"
. ./godot/tools/short_hitstop_validation_priority.ps1
$caller=[Diagnostics.Process]::GetCurrentProcess()
$original=$caller.PriorityClass
$monitor=$null
$gateExit=1
try {
 $caller.PriorityClass='BelowNormal'
 if($caller.PriorityClass -ne 'BelowNormal'){throw 'parent priority'}
 $monitor=Start-ShortHitstopPriorityMonitor -ProjectPath $projectPath
 $global:LASTEXITCODE=0
 switch($Gate){
 'smoke' {
  $tests=@('feedback24_c_art_wiring_smoke.gd','tower_sanjeok_event_smoke.gd','tower_scripted_event_shadow_portrait_smoke.gd','tower_scripted_event_dialogue_line_smoke.gd','feedback16_u1_npc_dialogue_chrome_smoke.gd') | ForEach-Object { 'res://tests/'+$_ }
  & ./godot/tools/run_smoke_tests.ps1 -GodotExe $exe -Tests $tests *> $log
 }
 'warning' {
  $paths=@(git diff --name-only -- '*.gd')+@('godot/scripts/tower_ascent/tower_sanjeok_portrait_art.gd','godot/tests/feedback24_c_art_wiring_smoke.gd')
  $paths=@($paths | ForEach-Object { $_ -replace '^godot/','res://' })
  & ./godot/tools/run_warning_scan.ps1 -GodotExe $exe -Paths $paths *> $log
 }
 'load' { & ./godot/tools/run_headless_load_check.ps1 -GodotExe $exe *> $log }
 'red' {
  $oldBadPath=$env:FB24_C_BAD_PATH
  try { $env:FB24_C_BAD_PATH='1'; & ./godot/tools/run_smoke_tests.ps1 -GodotExe $exe -Tests @('res://tests/feedback24_c_art_wiring_smoke.gd') *> $log }
  finally { $env:FB24_C_BAD_PATH=$oldBadPath }
 }
 }
 $gateExit=[int]$LASTEXITCODE
} catch { $_ | Out-String | Add-Content $log; $gateExit=1 }
finally {
 try { Stop-ShortHitstopPriorityMonitor -Context $monitor -EvidencePath "./godot/.godot/fb24_c_final_$Gate.priority.json" } finally { $caller.PriorityClass=$original }
}
Get-Content $log -Tail 24
Write-Output "FB24_C_GATE=$Gate EXIT=$gateExit"
exit $gateExit
