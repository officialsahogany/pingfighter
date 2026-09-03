extends SceneTree

const TOOL_PATH := "res://tools/verify_committed_symbol_integrity.ps1"
const REGRESSION_PATH := "res://tools/verify_committed_symbol_integrity_gate.ps1"
const BASELINE_PATH := "res://tools/committed_symbol_integrity_baseline.txt"
const SCANNER_PATH := "res://tools/gd_warning_scan.gd"
const PRE_PUSH_PATH := "res://tools/run_pre_push_checks.ps1"
const NIGHTLY_PATH := "res://tools/run_nightly_smoke.ps1"


func _initialize() -> void:
	var tool_source := _read_text(TOOL_PATH)
	var regression_source := _read_text(REGRESSION_PATH)
	var baseline_source := _read_text(BASELINE_PATH)
	var scanner_source := _read_text(SCANNER_PATH)
	var pre_push_source := _read_text(PRE_PUSH_PATH)
	var nightly_source := _read_text(NIGHTLY_PATH)

	_require(tool_source.contains('[string]$Treeish = "HEAD"'), "tool must default to the committed HEAD tree")
	_require(tool_source.contains("[switch]$Full"), "tool must retain the full-scan mode")
	_require(tool_source.contains('"archive", "--format=zip"'), "tool must materialize Git objects instead of reading the worktree")
	_require(tool_source.contains("Cannot find member"), "tool must classify missing members")
	_require(tool_source.contains("Nonexistent function"), "tool must classify missing functions")
	_require(tool_source.contains("Invalid call"), "tool must classify argument-count calls")
	_require(tool_source.contains("Static function"), "tool must classify missing static functions")
	_require(tool_source.contains("Identifier"), "tool must classify undeclared identifiers")
	_require(tool_source.contains(".import sidecar"), "tool must scan import sidecars")
	_require(tool_source.contains(".uid sidecar"), "tool must scan UID sidecars")
	_require(tool_source.contains("[bulk-landing]"), "tool must retain the bulk-landing acknowledgement")
	_require(tool_source.contains('-ProjectPath $liveProjectPath'), "interactive guard must inspect the live repository project")
	_require(tool_source.contains("script-count mismatch"), "tool must reject a partial or empty include-list scan")
	_require(tool_source.contains("Get-MissingScriptReferenceDiagnostics"), "tool must reject missing script owners")
	_require(tool_source.contains("Get-AutoloadDefinitions"), "incremental snapshots must materialize project autoload scripts")
	_require(tool_source.contains("MatchKey"), "baseline matching must tolerate line-only movement")
	_require(tool_source.contains('prefix = "DRIFT"'), "line-only baseline drift must be reported without becoming NEW")

	_require(scanner_source.contains("--include-list="), "warning scanner must accept an incremental manifest")
	_require(not scanner_source.contains("script.reload(true)"), "warning scanner must not parse every script twice")
	_require(regression_source.contains('Assert-Leg -Name "normal-tree"'), "regression must contain the normal-tree leg")
	_require(regression_source.contains('Assert-Leg -Name "ownerless-call-red"'), "regression must contain the deliberate RED leg")
	_require(regression_source.contains('Assert-Leg -Name "allowlisted-green"'), "regression must contain the allowlisted GREEN leg")
	_require(regression_source.contains('Assert-Leg -Name "new-violation-red"'), "regression must reject a new violation")
	_require(regression_source.contains('Assert-Leg -Name "empty-include-red"'), "regression must reject an empty scanner include list")
	_require(regression_source.contains('Assert-Leg -Name "missing-owner-file-red"'), "regression must reject a missing owner file")
	_require(regression_source.contains('Assert-Leg -Name "autoload-consumer-red"'), "regression must cover an autoload consumer without a preload")
	_require(regression_source.contains('Assert-Leg -Name "duplicate-symbol-new-red"'), "line drift must not allow an extra call to the same missing symbol")
	_require(pre_push_source.contains("verify_committed_symbol_integrity_gate.ps1"), "pre-push must run the gate regression")
	_require(pre_push_source.contains("verify_committed_symbol_integrity.ps1"), "pre-push must run the production gate")
	_require(pre_push_source.contains('if ($Mode -ne "load")'), "pre-push load mode must skip the symbol gate")
	_require(nightly_source.contains('"verify_committed_symbol_integrity.ps1"'), "nightly must invoke the committed-symbol gate")
	_require(nightly_source.contains("-Full"), "nightly must run the committed-symbol gate in full mode")

	_validate_baseline_entries(baseline_source)
	_validate_baseline_entries("")

	print("committed_symbol_integrity_gate_smoke: ok")
	quit()


func _validate_baseline_entries(source: String) -> void:
	var pending_owner_comment := false
	for raw_line in source.split("\n"):
		var line := raw_line.strip_edges()
		if line.begins_with("# owner=R5-"):
			pending_owner_comment = true
		elif not line.is_empty() and not line.begins_with("#"):
			_require(pending_owner_comment, "every baseline debt entry must name its R5-A..E owner")
			_require(line.split("|").size() == 4, "baseline entry must use path|line|kind|symbol")
			pending_owner_comment = false


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	_require(file != null, "missing contract file: %s" % path)
	return file.get_as_text()


func _require(condition: bool, message: String) -> void:
	if condition:
		return
	push_error("committed_symbol_integrity_gate_smoke: %s" % message)
	quit(1)
