extends SceneTree

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const SkillCutinDriveRenderer := preload("res://scripts/hud/skill_cutin_drive_renderer.gd")
const SkillCutinOverlayHost := preload("res://scripts/hud/skill_cutin_overlay_host.gd")
const SmasherMagnumGripState := preload("res://scripts/characters/smasher_magnum_grip_state.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const SmasherSkillState := preload("res://scripts/characters/smasher_skill_state.gd")

const CUTIN_PORTRAIT_PATH := "res://assets/ui/skill_cutin/smasher_magnum_grip_cutin_miryang_still_v1.png"
const CUTIN_MANIFEST_PATH := "res://assets/ui/skill_cutin/smasher_magnum_grip_cutin_miryang_still_v1.manifest.json"
const CUTIN_PORTRAIT_SIZE := Vector2i(1536, 1024)

var _failures: Array[String] = []
var _draw_ran := false


class CutinDrawProbe:
	extends Node2D

	var host: Object = null
	var state: Object = null
	var smoke: Object = null

	func _draw() -> void:
		if host == null or state == null:
			return
		for progress in [0.0, 0.12, 0.35, 0.62, 0.88, 1.0]:
			state.begin(1.0)
			state.update(float(progress))
			host.draw_magnum_grip_cutin(self, state, Vector2(920.0, 620.0))
		if smoke != null:
			smoke._draw_ran = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_activation_starts_half_cutin()
	_test_cutin_outlives_gameplay_effect()
	_test_reset_clears_cutin()
	_test_half_cutin_renderer_contract()
	_test_manifest_and_import_contract()
	await _test_draw_path()
	ProjectResourceLoader.clear_caches()
	for _frame_index in 12:
		await process_frame
	if _failures.is_empty():
		print("smasher_magnum_grip_cutin_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _test_activation_starts_half_cutin() -> void:
	var state := _activate_grip()
	_expect(state.is_active(), "Magnum Grip gameplay effect should activate")
	_expect(state.is_partial_cutin_active(), "Magnum Grip activation should start its upper-left half cut-in")
	_expect(state.needs_effect_update(), "active half cut-in should keep the state on the effects update path")
	var full_presenter_source := FileAccess.get_file_as_string("res://scripts/core/battle_skill_cutin_presenter.gd")
	var half_presenter_source := FileAccess.get_file_as_string("res://scripts/core/battle_drive_cutin_presenter.gd")
	_expect(not full_presenter_source.contains("smasher_magnum_grip_state"), "흡인장 must not route through the full-screen cut-in presenter")
	_expect(half_presenter_source.contains("smasher_magnum_grip_state"), "흡인장 should route through the upper-left half cut-in presenter")


func _test_cutin_outlives_gameplay_effect() -> void:
	var state := _activate_grip()
	state.deactivate()
	_expect(not state.is_active(), "test setup should deactivate only the gameplay pull")
	_expect(state.is_partial_cutin_active(), "gameplay pull ending must not truncate the half cut-in")
	for _frame_index in 30:
		state.update_effects(1.0, 1000, {})
	_expect(state.cutin_state.get_progress() > 0.35, "half cut-in should advance while the gameplay pull is inactive")
	for _frame_index in 50:
		state.update_effects(1.0, 1000, {})
	_expect(not state.is_partial_cutin_active(), "half cut-in should end after its own presentation duration")


func _test_reset_clears_cutin() -> void:
	var state := _activate_grip()
	state.reset_round()
	_expect(not state.is_partial_cutin_active(), "round reset should clear the detached half cut-in lifecycle")


func _test_half_cutin_renderer_contract() -> void:
	var host := SkillCutinOverlayHost.new()
	_expect(SkillCutinDriveRenderer.SKILL_MAGNUM_GRIP == "magnum_grip", "half renderer should preserve the magnum_grip id")
	_expect(SkillCutinDriveRenderer.MAGNUM_GRIP_TITLE_TEXT == "흡인장", "half renderer should use the requested 흡인장 title")
	_expect(host.has_method("draw_magnum_grip_cutin"), "overlay host should expose the 흡인장 half cut-in draw")
	_expect(host.has_method("compute_magnum_grip_slide_px"), "overlay host should expose half cut-in slide timing")
	_expect(SkillCutinDriveRenderer.compute_magnum_grip_slide_px(0.0, 920.0) < -400.0, "half cut-in should enter from the left")
	_expect(is_zero_approx(SkillCutinDriveRenderer.compute_magnum_grip_slide_px(0.4, 920.0)), "half cut-in should sit in the upper-left during its hold")
	_expect(is_zero_approx(SkillCutinDriveRenderer.compute_magnum_grip_slide_px(0.78, 920.0)), "half cut-in should keep the final magnetic-reel pose seated")
	_expect(SkillCutinDriveRenderer.compute_magnum_grip_slide_px(0.90, 920.0) < -100.0, "half cut-in should exit only after the final pose")
	var renderer_source := FileAccess.get_file_as_string("res://scripts/hud/skill_cutin_drive_renderer.gd")
	_expect(renderer_source.contains("MAGNUM_GRIP_CHARACTER_PATH"), "흡인장 should route through a static portrait texture")
	_expect(renderer_source.contains("_draw_magnum_grip_portrait"), "흡인장 should draw one static portrait")
	_expect(not renderer_source.contains("_draw_magnum_grip_animation"), "흡인장 must not retain AutoSprite frame playback")
	_expect(not renderer_source.contains("MAGNUM_GRIP_FRAME_COUNT"), "흡인장 must not retain an animation frame count")
	_expect(not renderer_source.contains("smasher_magnum_grip_cutin_miryang_v1.png"), "흡인장 must not retain the rejected 4x4 AutoSprite asset")
	host.prewarm_assets_for_character("smasher")
	var texture := ProjectResourceLoader.get_cached_texture(CUTIN_PORTRAIT_PATH)
	_expect(texture != null, "흡인장 static half cut-in portrait should prewarm")
	if texture != null:
		_expect(Vector2i(texture.get_width(), texture.get_height()) == CUTIN_PORTRAIT_SIZE, "흡인장 portrait should stay a single 1536x1024 image")


func _test_manifest_and_import_contract() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CUTIN_MANIFEST_PATH))
	_expect(parsed is Dictionary, "흡인장 cut-in manifest should parse")
	if parsed is Dictionary:
		var manifest: Dictionary = parsed
		_expect(str(manifest.get("skill_id", "")) == "magnum_grip", "manifest should preserve the magnum_grip id")
		_expect(str(manifest.get("presentation", "")) == "upper_left_half_cutin_static_illustration", "manifest should lock the static upper-left half cut-in class")
		_expect(not manifest.has("source_autosprite"), "static 흡인장 art must not declare an AutoSprite source")
		var source: Dictionary = manifest.get("source_generation", {})
		_expect(str(source.get("tool", "")) == "built-in image_gen", "manifest should record the static image-generation tool")
		_expect(str(source.get("mode", "")).contains("static raster illustration"), "manifest should identify the output as one static illustration")
		_expect(str(source.get("identity_reference", "")).contains("smasher_cheolloegyeok_cutin_mika"), "흡인장 should record the current Han Miryang identity reference")
		_expect(str(source.get("composition_reference", "")).contains("drive_cutin_byeokryeok_mika"), "흡인장 should record the 벽력타-style composition reference")
		var postprocess: Dictionary = manifest.get("postprocess", {})
		var edge_fades: Dictionary = postprocess.get("alpha_edge_fades", {})
		_expect(int(edge_fades.get("bottom_start_y", 0)) == 820 and int(edge_fades.get("bottom_end_y", 0)) == 1023, "흡인장 portrait should fade its lower edge instead of exposing a rectangular box")
		var qa: Dictionary = manifest.get("qa", {})
		var outer_edge_alpha: Array = qa.get("outer_edge_nonzero_alpha", [])
		_expect(outer_edge_alpha.size() == 4, "흡인장 portrait QA should record all four outer edges")
		if outer_edge_alpha.size() == 4:
			_expect(outer_edge_alpha.all(func(value: Variant) -> bool: return int(value) == 0), "흡인장 portrait should keep every outer edge transparent")
	var import_config := ConfigFile.new()
	var import_path := "%s.import" % CUTIN_PORTRAIT_PATH
	_expect(import_config.load(import_path) == OK, "흡인장 cut-in should have an import sidecar")
	_expect(int(import_config.get_value("params", "compress/mode", -1)) == 2, "흡인장 cut-in should use VRAM compression")
	_expect(bool(import_config.get_value("params", "compress/high_quality", false)), "흡인장 cut-in should use high-quality VRAM compression")
	var metadata: Variant = import_config.get_value("remap", "metadata", {})
	_expect(metadata is Dictionary and bool((metadata as Dictionary).get("vram_texture", false)), "흡인장 cut-in should be marked as a VRAM texture")


func _test_draw_path() -> void:
	var host := SkillCutinOverlayHost.new()
	host.prewarm_assets_for_character("smasher")
	var probe := CutinDrawProbe.new()
	probe.host = host
	probe.state = _activate_grip().cutin_state
	probe.smoke = self
	get_root().add_child(probe)
	probe.queue_redraw()
	for _frame_index in 3:
		await process_frame
	_expect(_draw_ran, "real upper-left half cut-in draw path should run without errors")
	probe.queue_free()


func _activate_grip() -> Object:
	var state := SmasherMagnumGripState.new()
	var skill_config := SmasherSkillConfig.new()
	_expect(skill_config.unlock_and_equip_skill("magnum_grip"), "test setup should equip magnum_grip")
	state.keys_released = true
	state.both_held_start_msec = 600
	var result: Dictionary = state.update_input(
		{"left_pressed": true, "right_pressed": true},
		1000,
		100.0,
		{"skill_config": skill_config, "skill_state": SmasherSkillState.new()}
	)
	_expect(bool(result.get("activated", false)), "test setup should activate magnum_grip")
	return state


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
