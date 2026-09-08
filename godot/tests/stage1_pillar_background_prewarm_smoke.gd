extends SceneTree

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const Stage1PillarBackground := preload("res://scripts/stages/stage1/stage1_pillar_background.gd")
const Stage1PillarAmbientState := preload("res://scripts/stages/stage1/stage1_pillar_ambient_state.gd")

const VIEW_SIZE := Vector2(1280.0, 800.0)
const GAME_OFFSET := Vector2(260.0, 0.0)
const GAME_SIZE := Vector2(760.0, 750.0)
const MAX_PREWARM_CALLS := 1024
const STAGE1_BACKGROUND_SOURCE_PATH := "res://scripts/stages/stage1/stage1_pillar_background.gd"

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	ProjectResourceLoader.clear_caches()
	await _verify_stage1_background_prewarm_completes()
	_verify_stage1_background_uses_short_threaded_guard()
	ProjectResourceLoader.clear_caches()
	await process_frame

	if _failures.is_empty():
		print("stage1_pillar_background_prewarm_smoke: ok")
		call_deferred("_quit_with_code", 0)
	else:
		for failure in _failures:
			push_error(failure)
		call_deferred("_quit_with_code", 1)


func _verify_stage1_background_prewarm_completes() -> void:
	seed(5_072_026)
	var constructor_rng := _take_rng_tail()
	seed(5_072_026)
	var background := Stage1PillarBackground.new()
	_expect(_take_rng_tail() == constructor_rng,
		"a cold non-selected Stage 1 background must not consume global gameplay RNG")
	_expect(background.ambient_state.get_butterflies().is_empty(),
		"ambient state should be initialized at selected-stage loading, not generic construction")
	var calls := 0
	var completed := false
	var initialization_checked := false
	while calls < MAX_PREWARM_CALLS:
		var is_initialization_step: bool = int(background.get("_prewarm_assets_step_index")) == 4
		var expected_state: Dictionary = {}
		var expected_rng: Array[int] = []
		if is_initialization_step:
			var legacy_ambient := Stage1PillarAmbientState.new()
			seed(7_009)
			legacy_ambient.init_state()
			expected_state = _ambient_snapshot(legacy_ambient)
			expected_rng = _take_rng_tail()
			seed(7_009)
		var step_done: bool = background.prewarm_assets_step(VIEW_SIZE, GAME_OFFSET, GAME_SIZE)
		if is_initialization_step:
			initialization_checked = true
			_expect(_ambient_snapshot(background.ambient_state) == expected_state,
				"selected-stage loading must preserve the existing seeded butterfly state")
			_expect(_take_rng_tail() == expected_rng,
				"selected-stage initialization must retain its existing RNG consumption")
		if step_done:
			completed = true
			break
		calls += 1
		await process_frame

	_expect(completed, "Stage 1 background prewarm should leave the 48% finish-resources step")
	_expect(initialization_checked, "actual texture prewarm must visit ambient initialization before completion")
	_expect(background.ambient_state.get_butterflies().size() == 4,
		"all four ambient butterflies must be ready before the first visible frame")
	_expect(background.hanji_texture != null, "Stage 1 background should prewarm the hanji texture")
	_expect(background.tree_sprite_texture != null, "Stage 1 background should prewarm the side tree texture")
	_expect(background.cloud_sprite_texture != null, "Stage 1 background should prewarm the cloud texture")
	_expect(background.butterfly_sheet_texture != null, "Stage 1 background should prewarm the butterfly sheet")
	_expect(int(background.get("_prewarm_assets_step_index")) == 0, "completed Stage 1 background prewarm should reset its step index")
	_verify_repeated_prewarm_and_reset(background)
	background.hanji_texture = null
	background.tree_sprite_texture = null
	background.cloud_sprite_texture = null
	background.butterfly_sheet_texture = null
	background.set("ambient_state", null)
	background.set("layer_renderer", null)
	background = null


func _verify_repeated_prewarm_and_reset(background: Object) -> void:
	background.ambient_state.time = 3.5
	var expected_state := _ambient_snapshot(background.ambient_state)
	seed(8_017)
	var expected_rng := _take_rng_tail()
	seed(8_017)
	var completed := false
	for _step in range(16):
		if bool(background.prewarm_assets_step(VIEW_SIZE, GAME_OFFSET, GAME_SIZE)):
			completed = true
			break
	_expect(completed, "cached repeated prewarm should complete without another texture wait")
	_expect(_ambient_snapshot(background.ambient_state) == expected_state,
		"repeated loading preparation must not restart the active butterfly event")
	_expect(_take_rng_tail() == expected_rng, "repeated preparation must not reroll ambient state")

	var legacy_ambient := Stage1PillarAmbientState.new()
	seed(9_021)
	legacy_ambient.reset()
	expected_state = _ambient_snapshot(legacy_ambient)
	expected_rng = _take_rng_tail()
	background.ambient_state.gauge_recovered = true
	background.ambient_state.flying_butterfly = {"active_fixture": true}
	seed(9_021)
	background.reset()
	_expect(_ambient_snapshot(background.ambient_state) == expected_state,
		"explicit match reset must preserve the existing butterfly cooldown and cleanup")
	_expect(_take_rng_tail() == expected_rng, "explicit reset must retain its existing RNG consumption")


func _ambient_snapshot(ambient: Object) -> Dictionary:
	return {
		"time": ambient.time,
		"cooldown": ambient.butterfly_cooldown,
		"butterflies": ambient.get_butterflies().duplicate(true),
		"flying": ambient.flying_butterfly.duplicate(true),
		"gauge_recovered": ambient.gauge_recovered,
	}


func _take_rng_tail() -> Array[int]:
	var values: Array[int] = []
	for _index in range(8):
		values.append(randi())
	return values


func _verify_stage1_background_uses_short_threaded_guard() -> void:
	_expect(
		int(Stage1PillarBackground.PREWARM_TEXTURE_FALLBACK_MSEC) == 1800,
		"Stage 1 background should keep a short threaded texture fallback"
	)
	_expect(
		int(Stage1PillarBackground.PREWARM_TEXTURE_FALLBACK_POLLS) == 240,
		"Stage 1 background should keep a bounded threaded texture poll fallback"
	)
	var source := _read_text_file(STAGE1_BACKGROUND_SOURCE_PATH)
	var prewarm_call_index := source.find("ProjectResourceLoader.prewarm_texture_threaded_step(")
	_expect(
		prewarm_call_index >= 0,
		"Stage 1 background should call the shared threaded texture prewarm helper"
	)
	var prewarm_callsite := ""
	if prewarm_call_index >= 0:
		prewarm_callsite = source.substr(prewarm_call_index, 420)
	_expect(
		prewarm_callsite.find("PREWARM_TEXTURE_FALLBACK_MSEC") >= 0
		and prewarm_callsite.find("PREWARM_TEXTURE_FALLBACK_POLLS") >= 0,
		"Stage 1 background prewarm should pass its bounded fallback constants to the threaded helper"
	)
	_expect(
		prewarm_callsite.find("false") >= 0,
		"Stage 1 expected fallback should not emit timeout warnings during loading"
	)


func _read_text_file(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	return text


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _quit_with_code(exit_code: int) -> void:
	for _i in range(3):
		await process_frame
	quit(exit_code)
