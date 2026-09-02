extends SceneTree

const ChaosSpearFxHost := preload("res://scripts/characters/viper_chaos_spear_fx_host.gd")

const BASELINE_COMMIT := "8513715166cef1197747e7a529cb79d0c71af1f7"
const BASELINE_BLACKHOLE_FUNCTION_SHA256 := "ee899b4828d668fa86b1716a690ea1c478c404038b910e0f4af45a788480b7a6"
const FX_HOST_SOURCE_PATH := "res://scripts/characters/viper_chaos_spear_fx_host.gd"
const EFFECT_RENDERER_SOURCE_PATH := "res://scripts/characters/viper_skill_chaos_spear_effect_renderer.gd"
const REMOVED_SHEET_PATH := "res://assets/sprites/characters/viper/chaos_spear/viper_chaos_blackhole_sheet_imagegen_v2.png"
const REMOVED_SHEET_IMPORT_PATH := REMOVED_SHEET_PATH + ".import"

var _failures: Array[String] = []


func _initialize() -> void:
	var fx_host_source := _normalized_source(FX_HOST_SOURCE_PATH)
	_verify_absent_sheet_identifiers(fx_host_source)
	_verify_absent_sheet_resources()
	_verify_legacy_renderer_function()
	_verify_legacy_runtime_path()
	_verify_identifier_reverse_red(fx_host_source)
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	print(
		"feedback21_blackhole_invariance_smoke: baseline=%s facts=identifiers_absent,resources_absent,function_body_pinned,legacy_runtime_ok reverse_red=ok function_sha256=%s"
		% [BASELINE_COMMIT, BASELINE_BLACKHOLE_FUNCTION_SHA256]
	)
	print("feedback21_blackhole_invariance_smoke: ok")
	quit(0)


func _verify_absent_sheet_identifiers(fx_host_source: String) -> void:
	_expect(not fx_host_source.is_empty(), "Chaos Spear FX host source must be readable")
	_expect(
		_has_no_blackhole_sheet_identifiers(fx_host_source),
		"FX host must not contain BLACKHOLE_SHEET_ constants or _blackhole_sheet_ identifiers"
	)


func _verify_absent_sheet_resources() -> void:
	for path in [REMOVED_SHEET_PATH, REMOVED_SHEET_IMPORT_PATH]:
		_expect(not FileAccess.file_exists(path), "removed Feedback20 blackhole sheet resource must stay absent: %s" % path)
		_expect(not ResourceLoader.exists(path), "ResourceLoader must not resolve removed Feedback20 blackhole sheet resource: %s" % path)


func _verify_legacy_renderer_function() -> void:
	var renderer_source := _normalized_source(EFFECT_RENDERER_SOURCE_PATH)
	var normalized_body := _normalized_function_body(renderer_source, "func draw_chaos_blackhole(")
	_expect(not normalized_body.is_empty(), "draw_chaos_blackhole function body must remain discoverable")
	_expect(
		normalized_body.sha256_text() == BASELINE_BLACKHOLE_FUNCTION_SHA256,
		"draw_chaos_blackhole normalized body must match the %s baseline" % BASELINE_COMMIT
	)


func _verify_legacy_runtime_path() -> void:
	var pipeline: Dictionary = ChaosSpearFxHost.build_pipeline_status()
	_expect(int(pipeline.get("chaos_spear_shader_layers", 0)) == 5, "legacy Chaos Spear must keep five shader layers")
	_expect(bool(pipeline.get("chaos_spear_texture_pieces_ready", false)), "Chaos Spear must keep its five texture pieces ready")
	_expect(not pipeline.has("chaos_spear_blackhole_sheet_png_slot"), "legacy pipeline must not expose a blackhole sheet slot")
	for key_value in pipeline.keys():
		_expect(str(key_value).find("blackhole_sheet") < 0, "pipeline status must not expose a blackhole sheet key")

	var host := ChaosSpearFxHost.new()
	root.add_child(host)
	host.sync_state({
		"phase": "blackhole",
		"screen_center": Vector2(380.0, 360.0),
		"screen_current": Vector2(380.0, 360.0),
		"screen_origin": Vector2(200.0, 500.0),
		"screen_player_center": Vector2(200.0, 500.0),
		"screen_size": 220.0,
		"alpha": 1.0,
		"progress": 0.5,
		"phase_progress": 0.5,
		"render_scale": 1.0,
		"spawn_msec": 1,
	}, true)
	var status: Dictionary = host.get_debug_status()
	_expect(bool(status.get("blackhole_visible", false)), "legacy procedural blackhole disk must remain the production path")
	_expect(bool(status.get("cracks_visible", false)), "legacy blackhole cracks layer must remain visible")
	_expect(not status.has("blackhole_sheet_visible"), "production host must not expose the removed v2 sheet")
	host.set_active(false)
	_expect(not bool(host.get_debug_status().get("active", true)), "legacy host cleanup must still deactivate the effect")
	host.free()


func _verify_identifier_reverse_red(fx_host_source: String) -> void:
	var mutated_copy := fx_host_source + "\nconst BLACKHOLE_SHEET_COLS := 4\n"
	_expect(
		not _has_no_blackhole_sheet_identifiers(mutated_copy),
		"deliberate BLACKHOLE_SHEET_COLS copy mutation must turn the identifier fact RED"
	)


func _has_no_blackhole_sheet_identifiers(source: String) -> bool:
	return source.count("BLACKHOLE_SHEET_") == 0 and source.count("_blackhole_sheet_") == 0


func _normalized_source(path: String) -> String:
	return FileAccess.get_file_as_string(path).replace("\r", "")


func _normalized_function_body(source: String, signature: String) -> String:
	var start := source.find(signature)
	if start < 0:
		return ""
	var next_function := source.find("\nfunc ", start + signature.length())
	if next_function < 0:
		next_function = source.length()
	var body := source.substr(start, next_function - start)
	var whitespace := RegEx.new()
	if whitespace.compile("\\s+") != OK:
		return ""
	return whitespace.sub(body, " ", true).strip_edges()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
