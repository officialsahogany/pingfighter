#requires -Version 5.1
# Real engine/template integration fixture. This is not the game's full export
# acceptance and is intentionally separate from the template-free CI regression.
param([string]$GodotExe = '', [Parameter(Mandatory = $true)][string]$EvidenceRoot,
    [ValidateSet('allowed', 'bare_free')][string]$Case = 'allowed')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'release_export_gate.ps1')
$fixture = Join-Path $EvidenceRoot ('runtime_fixture_' + $Case + '_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fixture -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $fixture 'project.godot'), @'
config_version=5
[application]
config/name="J1 Release gate integration fixture"
run/main_scene="res://boot.tscn"
[rendering]
renderer/rendering_method="gl_compatibility"
'@)
[IO.File]::WriteAllText((Join-Path $fixture 'export_presets.cfg'), @'
[preset.0]
name="Windows Desktop"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter=""
script_export_mode=0
[preset.0.options]
custom_template/release=""
binary_format/architecture="x86_64"
binary_format/embed_pck=true
application/modify_resources=false
'@)
[IO.File]::WriteAllText((Join-Path $fixture 'boot.tscn'), @'
[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://boot.gd" id="1"]
[node name="ReleaseFixture" type="Node"]
script = ExtResource("1")
'@)
[IO.File]::WriteAllText((Join-Path $fixture 'boot.gd'), @'
extends Node
var assertion_side_effect := false
func _ready() -> void:
	if OS.is_debug_build():
		push_error("J1 fixture must run in an actual Release template")
		get_tree().quit(1)
		return
	assert(_mutate())
	if assertion_side_effect:
		push_error("J1 fixture expected Release to omit assert evaluation")
		get_tree().quit(1)
		return
	var host_script = load("res://host.gd")
	if host_script == null or not host_script.can_instantiate():
		get_tree().quit(1)
		return
	var host = host_script.new()
	host.tear_down()
	print("J1_REAL_RELEASE_FIXTURE: debug=false assert_side_effect=false host_ok=true")
	# Match the production gate's mandatory terminal protocol after fixture checks.
	print("[ApplicationQuitCoordinator] graceful headless shutdown complete")
	get_tree().quit(0)
func _mutate() -> bool:
	assertion_side_effect = true
	return true
'@.Replace('\t', "`t"))
$hostSource = @'
@tool
extends Node
func tear_down() -> void:
	var obj := Node.new()
	obj.free()
	notification(NOTIFICATION_POSTINITIALIZE)
	call("free")
func deferred_cleanup() -> void:
	queue_free()
'@.Replace('\t', "`t")
if ($Case -eq 'bare_free') { $hostSource = $hostSource.Replace('call("free")', 'free()') }
[IO.File]::WriteAllText((Join-Path $fixture 'host.gd'), $hostSource)
$result = Invoke-ReleaseExportGate -ProjectPath $fixture -GodotExe (Resolve-GodotConsolePath -GodotExe $GodotExe) `
    -OutputRoot $EvidenceRoot -KeepArtifacts
$result | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $fixture 'gate_receipt.json') -Encoding UTF8
if ($result.Status -eq 'BLOCKED') { throw (Format-ReleaseExportResult $result) }
$expected = if ($Case -eq 'allowed') { 'PASS' } else { 'FAIL' }
if ($result.Status -ne $expected) { throw "Real Release $Case expected $expected, got $($result.Status)" }
if ($Case -eq 'bare_free' -and ($result.Diagnostics -join ' ') -notmatch 'res://host.gd:\d+') {
    throw 'Bare-free fixture did not produce a script/line diagnostic'
}
Write-Host "verify_release_export_runtime: ok case=$Case expected=$expected fixture=$fixture"
