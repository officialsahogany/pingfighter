extends SceneTree

const BallRoundActorCleanup := preload("res://scripts/ball/ball_round_actor_cleanup.gd")
const BallMotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const BallUpdateController := preload("res://scripts/ball/ball_update_controller.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")
const ViperSkillRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const ViperSkillState := preload("res://scripts/characters/viper_skill_state.gd")

const CUTIN_MANIFEST_PATH := "res://assets/ui/skill_cutin/viper_phantom_kick_cutin_sheet_manifest.json"
const CUTIN_SHEET_PATH := "res://assets/ui/skill_cutin/viper_phantom_kick_cutin_sheet.png"
const EXPECTED_SKILL_NAMES := {
	"ko": "연환무영각",
	"en": "Chain Shadowless Kick",
	"zh": "连环无影脚",
	"ja": "連環無影脚",
	"es": "Patada encadenada sin sombra",
	"pt-BR": "Chute encadeado sem sombra",
	"ru": "Цепной удар без тени",
}
const EXPECTED_MANUAL_NAMES := {
	"ko": "연환무영각 비급",
	"en": "Chain Shadowless Kick Manual",
	"zh": "连环无影脚秘笈",
	"ja": "連環無影脚秘伝書",
	"es": "Manual de Patada encadenada sin sombra",
	"pt-BR": "Manual de Chute encadeado sem sombra",
	"ru": "Тайный свиток Цепного удара без тени",
}
const EXPECTED_USAGE_TERMS := {
	"ko": "연환무영각",
	"en": "Chain Shadowless Kick",
	"zh": "连环无影脚",
	"ja": "連環無影脚",
	"es": "Patada encadenada sin sombra",
	"pt-BR": "Chute encadeado sem sombra",
	"ru": "без тени",
}
const EXPECTED_DC2_SKILL_NAMES := {
	"ko": {"shadow_step": "선풍각", "marshal_kick": "무영발", "blade_rush": "월영참"},
	"en": {"shadow_step": "Whirlwind Kick", "marshal_kick": "Shadowless Kick", "blade_rush": "Moon Shadow Slash"},
	"zh": {"shadow_step": "旋风脚", "marshal_kick": "无影脚", "blade_rush": "月影斩"},
	"ja": {"shadow_step": "旋風脚", "marshal_kick": "無影脚", "blade_rush": "月影斬"},
	"es": {"shadow_step": "Patada torbellino", "marshal_kick": "Patada sin sombra", "blade_rush": "Tajo de sombra lunar"},
	"pt-BR": {"shadow_step": "Chute Redemoinho", "marshal_kick": "Chute sem Sombra", "blade_rush": "Corte da sombra lunar"},
	"ru": {"shadow_step": "Вихревой удар", "marshal_kick": "Удар без тени", "blade_rush": "Лунно-теневой разрез"},
}
const EXPECTED_DC2_REFERENCE_TERMS := {
	"ko": {"shadow_step": "선풍각", "marshal_kick": "무영발", "blade_rush": "월영참"},
	"en": {"shadow_step": "Whirlwind Kick", "marshal_kick": "Shadowless Kick", "blade_rush": "Moon Shadow Slash"},
	"zh": {"shadow_step": "旋风脚", "marshal_kick": "无影脚", "blade_rush": "月影斩"},
	"ja": {"shadow_step": "旋風脚", "marshal_kick": "無影脚", "blade_rush": "月影斬"},
	"es": {"shadow_step": "Patada torbellino", "marshal_kick": "Patada sin sombra", "blade_rush": "Tajo de sombra lunar"},
	"pt-BR": {"shadow_step": "Chute Redemoinho", "marshal_kick": "Chute sem Sombra", "blade_rush": "Corte da sombra lunar"},
	# Russian composite sentences inflect the leading noun, so seal the unchanged
	# approved-name stem while the standalone display label remains exact above.
	"ru": {"shadow_step": "Вихрев", "marshal_kick": "без тени", "blade_rush": "Лунно-тенев"},
}
const RETIRED_DC2_DISPLAY_TERMS := [
	"잔영" + "회신보",
	"등벽" + "비룡각",
	"Afterimage Reversal " + "Step",
	"Wall-Climbing Flying Dragon " + "Kick",
	"残影回身" + "步",
	"登壁飞龙" + "脚",
	"残影回身" + "歩",
	"登壁飛龍" + "脚",
	"Paso de retorno de la " + "posimagen",
	"Patada del dragón volador en el " + "muro",
	"Passo de retorno da pós-" + "imagem",
	"Chute do dragão voador na " + "parede",
	"Шаг возвратной " + "тени",
	"Летящего Дракона от " + "стены",
	"자하" + "공인",
	"Violet-Haze Sky " + "Blade",
	"Air " + "Blade",
	"紫霞" + "空刃",
	"Filo celeste de la bruma " + "violeta",
	"Lâmina celeste da névoa " + "violeta",
	"Клинок пурпурной " + "дымки",
]

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_dc1_seven_locale_rebrand()
	_test_dc2_three_skill_rebrand()
	_test_dc4_cutin_release_anchor()
	_test_dc5_blackhole_overlap_merge()
	_test_dc6_unfinished_kick_cooldown_refunds()
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("feedback20_dc_serin_chosik_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _test_dc1_seven_locale_rebrand() -> void:
	var catalog := RuntimePerkCatalog.new()
	for locale: String in EXPECTED_SKILL_NAMES.keys():
		LanguageSettings.set_test_locale_override(locale)
		var config := ViperSkillConfig.new()
		var phantom_data: Dictionary = config.get_skill_data("phantom_kick")
		var dark_blade_data: Dictionary = config.get_skill_data("dark_blade")
		var expected_skill_name: String = str(EXPECTED_SKILL_NAMES[locale])
		_expect(str(phantom_data.get("name", "")) == "phantom_kick", "%s rebrand must preserve the phantom_kick compatibility id" % locale)
		_expect(str(phantom_data.get("korean", "")) == expected_skill_name, "%s should localize 연환무영각" % locale)
		_expect(str(dark_blade_data.get("how_to_use", "")).contains(str(EXPECTED_USAGE_TERMS[locale])), "%s Blood-Shadow Slash usage copy should name the rebranded kick" % locale)
		_expect(str(catalog.get_perk_data("double_marshal_kick").get("name", "")) == str(EXPECTED_MANUAL_NAMES[locale]), "%s secret-manual title should match the rebrand" % locale)
		_expect(LanguageSettings.translate_text("연환무영각") == expected_skill_name, "%s runtime kick label should be localized" % locale)
	var production_paths: Array[String] = [
		"res://scripts/characters/viper_skill_config.gd",
		"res://scripts/characters/runtime_perk_catalog.gd",
		"res://scripts/characters/viper_skill_kick_effect_renderer.gd",
		"res://scripts/hud/skill_cutin_overlay_host.gd",
		"res://scripts/ui/character_select_data.gd",
		"res://assets/sprites/perks/viper_manual_collection_manifest.json",
	]
	for path: String in production_paths:
		_expect(not FileAccess.get_file_as_string(path).contains("환영연각"), "%s should not retain the retired Korean display name" % path)


func _test_dc2_three_skill_rebrand() -> void:
	var catalog := RuntimePerkCatalog.new()
	for locale: String in EXPECTED_DC2_SKILL_NAMES.keys():
		LanguageSettings.set_test_locale_override(locale)
		var expected: Dictionary = EXPECTED_DC2_SKILL_NAMES[locale]
		var config := ViperSkillConfig.new()
		var shadow_data: Dictionary = config.get_skill_data("shadow_step")
		var marshal_data: Dictionary = config.get_skill_data("marshal_kick")
		var blade_data: Dictionary = config.get_skill_data("blade_rush")
		var phantom_data: Dictionary = config.get_skill_data("phantom_kick")
		var dark_blade_data: Dictionary = config.get_skill_data("dark_blade")
		_expect(str(shadow_data.get("name", "")) == "shadow_step", "%s rebrand must preserve shadow_step" % locale)
		_expect(str(marshal_data.get("name", "")) == "marshal_kick", "%s rebrand must preserve marshal_kick" % locale)
		_expect(str(blade_data.get("name", "")) == "blade_rush", "%s rebrand must preserve blade_rush" % locale)
		for skill_id: String in ["shadow_step", "marshal_kick", "blade_rush"]:
			var skill_data: Dictionary = config.get_skill_data(skill_id)
			if OS.get_environment("FEEDBACK20_DC2_RETIRED_BLADE_RUSH_NAME_RED") == "1" and locale == "ko" and skill_id == "blade_rush":
				skill_data["korean"] = "자하" + "공인"
			var expected_name: String = str(expected[skill_id])
			_expect(str(skill_data.get("korean", "")) == expected_name, "%s should localize %s to %s" % [locale, skill_id, expected_name])
			_expect(LanguageSettings.translate_text(EXPECTED_DC2_SKILL_NAMES["ko"][skill_id]) == expected_name, "%s runtime term map should localize %s" % [locale, skill_id])
			for field: String in ["korean", "description", "how_to_use", "motion_hint"]:
				_expect(not str(skill_data.get(field, "")).contains("—"), "%s %s.%s must not use an em dash" % [locale, skill_id, field])
		var reference_terms: Dictionary = EXPECTED_DC2_REFERENCE_TERMS[locale]
		var reference_shadow: String = str(reference_terms["shadow_step"])
		var reference_marshal: String = str(reference_terms["marshal_kick"])
		var reference_blade: String = str(reference_terms["blade_rush"])
		_expect(str(marshal_data.get("how_to_use", "")).contains(reference_shadow), "%s marshal usage should name the rebranded predecessor" % locale)
		_expect(str(phantom_data.get("how_to_use", "")).contains(reference_marshal), "%s phantom usage should name the rebranded wall kick" % locale)
		_expect(str(dark_blade_data.get("how_to_use", "")).contains(reference_shadow), "%s Blood-Shadow Slash usage should name the rebranded step" % locale)
		_expect(str(dark_blade_data.get("how_to_use", "")).contains(reference_marshal), "%s Blood-Shadow Slash usage should name the rebranded wall kick" % locale)
		_expect(str(dark_blade_data.get("how_to_use", "")).contains(reference_blade), "%s Blood-Shadow Slash usage should name Moon Shadow Slash" % locale)
		_expect(str(catalog.get_perk_data("double_marshal_kick").get("detail", "")).contains(reference_marshal), "%s Chain Shadowless Kick manual should name the rebranded wall kick" % locale)
		_expect(str(catalog.get_perk_data("blade_amp").get("detail", "")).contains(reference_blade), "%s blade manual should name Moon Shadow Slash" % locale)
	var player_copy_paths: Array[String] = [
		"res://scripts/characters/viper_skill_config.gd",
		"res://scripts/characters/runtime_perk_catalog.gd",
		"res://scripts/core/battle_loading_tips.gd",
		"res://scripts/core/language_settings_data.gd",
		"res://scripts/hud/viper_practice_mode.gd",
		"res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd",
	]
	var retired_korean_terms: Array[String] = ["쉐도우 백스텝", "마샬 킥", "마샬킥", "에어 블레이드"]
	for path: String in player_copy_paths:
		var source: String = FileAccess.get_file_as_string(path)
		for retired_term: String in retired_korean_terms:
			_expect(not source.contains(retired_term), "%s should not retain retired player-facing term %s" % [path, retired_term])
	var godot_text_paths: Array[String] = []
	_collect_godot_text_paths("res://", godot_text_paths)
	_expect(not godot_text_paths.is_empty(), "retired-name seal should discover Godot code, data, and test files")
	var retired_display_hits := 0
	for path: String in godot_text_paths:
		var source: String = FileAccess.get_file_as_string(path)
		for retired_term: String in RETIRED_DC2_DISPLAY_TERMS:
			if source.contains(retired_term):
				retired_display_hits += 1
				_expect(false, "%s should not retain retired DC-2 display term %s" % [path, retired_term])
	print("feedback20_dc2_retired_display_name_seal: hits=%d files=%d" % [retired_display_hits, godot_text_paths.size()])
	_expect(retired_display_hits == 0, "retired DC-2 display-name count must remain zero")


func _test_dc4_cutin_release_anchor() -> void:
	var manifest_value: Variant = JSON.parse_string(FileAccess.get_file_as_string(CUTIN_MANIFEST_PATH))
	_expect(manifest_value is Dictionary, "phantom cut-in manifest should parse")
	if not manifest_value is Dictionary:
		return
	var runtime_sheet: Dictionary = (manifest_value as Dictionary).get("runtime_sheet", {})
	var columns: int = int(runtime_sheet.get("cols", 0))
	var rows: int = int(runtime_sheet.get("rows", 0))
	var asset_frame_count: int = int(runtime_sheet.get("frame_count", 0))
	_expect(columns == 4 and rows == 4 and asset_frame_count == columns * rows, "actual phantom cut-in asset should declare a complete 4x4, 16-frame sheet")
	_expect(FileAccess.file_exists(CUTIN_SHEET_PATH), "phantom cut-in source asset should exist")
	_expect(FileAccess.get_sha256(CUTIN_SHEET_PATH) == str(runtime_sheet.get("runtime_downscaled_sha256", "")), "phantom cut-in manifest hash should match the actual sheet")

	var runtime: Object = ViperSkillRuntime.new()
	var constants: Dictionary = runtime._get_marshal_kick_runtime_constants()
	var playback_frames: int = int(round(float(constants.get("dmk_freeze_frames", 0.0))))
	runtime.dmk_freeze_active = true
	runtime.dmk_freeze_frames = float(playback_frames)
	runtime.marshal_from_shadow_step_chain = true
	runtime.begin_phantom_kick_cutin(float(playback_frames) / 60.0)
	_expect(playback_frames == int(round(float(runtime.cutin_state.get_duration()) * 60.0)), "freeze frame count should come from the live cut-in playback duration")
	var ball_pos := Vector2(220.0, 360.0)
	var ball_vel := Vector2(5.0, -7.0)
	for frame in range(1, playback_frames + 1):
		var frozen_pos: Vector2 = _step_ball(runtime, ball_pos, ball_vel)
		_expect(frozen_pos == ball_pos, "phantom cut-in frame %d/%d should hold the ball" % [frame, playback_frames])
		runtime.update_effects(1.0, frame, {"special_gauge": 200.0}, {})
		_expect(runtime.dmk_freeze_active, "phantom freeze should remain closed through playback frame %d/%d" % [frame, playback_frames])
	_expect(not runtime.is_cutin_active(), "cut-in playback should complete at its authored duration")
	runtime.update_effects(1.0, playback_frames + 1, {"special_gauge": 200.0}, {})
	_expect(not runtime.dmk_freeze_active, "phantom freeze should open on playback frame N+1")
	_expect(_step_ball(runtime, ball_pos, ball_vel) != ball_pos, "ball motion should resume immediately after the cut-in freeze opens")


func _test_dc5_blackhole_overlap_merge() -> void:
	var older: Object = ViperSkillRuntime.new()
	var newer: Object = ViperSkillRuntime.new()
	var older_radius := 84.0
	older.chaos_state = "impact"
	older.chaos_phase_frames = 21.6
	older.chaos_target = Vector2(380.0, 435.0)
	older.chaos_base_radius = older_radius
	older.update_effects(0.0, 1, {"ball_pos": Vector2(360.0, 420.0)}, {})
	_expect(older.chaos_state == "blackhole", "older Chaos Spear should register when impact becomes a blackhole")
	older.chaos_phase_frames = 150.0

	newer.chaos_state = "impact"
	newer.chaos_phase_frames = 21.6
	newer.chaos_target = Vector2(430.0, 435.0)
	newer.chaos_base_radius = 220.0
	newer.update_effects(0.0, 2, {"ball_pos": Vector2(440.0, 420.0)}, {})
	_expect(older.chaos_state == "blackhole", "the first overlapping Chaos Spear blackhole should survive")
	_expect(newer.chaos_state == "fade", "the later overlapping Chaos Spear blackhole should be absorbed")
	_expect(is_equal_approx(float(older.chaos_phase_frames), 0.0), "survivor should keep the longer remaining blackhole duration")
	_expect(is_equal_approx(float(older.chaos_base_radius), older_radius), "blackhole merge should not change the survivor radius")
	var active_count: int = int(older.chaos_state == "blackhole") + int(newer.chaos_state == "blackhole")
	_expect(active_count == 1, "two overlapping Chaos Spear blackholes should leave exactly one active")
	older.reset_round({"preserve_ignition_aura": false, "preserve_dual_glitch": false})
	newer.reset_round({"preserve_ignition_aura": false, "preserve_dual_glitch": false})


func _test_dc6_unfinished_kick_cooldown_refunds() -> void:
	for skill_name: String in ["shadow_step", "marshal_kick", "core_flip", "phantom_kick"]:
		var unfinished_state := ViperSkillState.new()
		unfinished_state.trigger_cooldown(skill_name, 1000, 40.0)
		var unfinished_runtime: Object = ViperSkillRuntime.new()
		_configure_kick_round_end_case(unfinished_runtime, skill_name, false)
		BallRoundActorCleanup.new().reset_actor_round_state({
			"viper_skill_runtime": unfinished_runtime,
			"viper_skill_state": unfinished_state,
		})
		_expect(not unfinished_state.get_cooldowns().has(skill_name), "%s should be ready next round when the round ended before its direct hit" % skill_name)

		var hit_state := ViperSkillState.new()
		hit_state.trigger_cooldown(skill_name, 1000, 40.0)
		var hit_runtime: Object = ViperSkillRuntime.new()
		_configure_kick_round_end_case(hit_runtime, skill_name, true)
		BallRoundActorCleanup.new().reset_actor_round_state({
			"viper_skill_runtime": hit_runtime,
			"viper_skill_state": hit_state,
		})
		_expect(hit_state.get_cooldowns().has(skill_name), "%s should keep its cooldown when the direct hit happened before round end" % skill_name)


func _configure_kick_round_end_case(runtime: Object, skill_name: String, hit_confirmed: bool) -> void:
	match skill_name:
		"shadow_step":
			runtime.shadow_hologram_active = true
			runtime.shadow_hit_consumed = hit_confirmed
		"marshal_kick":
			runtime.marshal_active = true
			runtime.marshal_is_double = false
			runtime.marshal_ball_hit = hit_confirmed
		"phantom_kick":
			runtime.marshal_active = true
			runtime.marshal_is_double = true
			runtime.marshal_ball_hit = hit_confirmed
		"core_flip":
			runtime.core_flip_attack_active = true
			runtime.core_flip_ball_hit = hit_confirmed


func _step_ball(runtime: Object, ball_pos: Vector2, ball_vel: Vector2) -> Vector2:
	var result: Dictionary = BallUpdateController.new().update(
		1.0 / 60.0,
		{
			"selected_character_type": "viper",
			"ball_active": true,
			"width": 760.0,
			"height": 750.0,
			"play_left": 0.0,
			"play_right": 760.0,
			"ball_size": 28.6,
			"ball_pos": ball_pos,
			"ball_vel": ball_vel,
			"ball_impact_boost": 1.0,
			"player_pos": Vector2(302.5, 680.0),
			"player_paddle_size": Vector2(155.0, 50.0),
			"player_floor_y": 680.0,
			"boss_pos": Vector2(330.0, 25.0),
			"boss_paddle_width": 100.0,
			"boss_vel": 0.0,
			"current_stage": 1,
		},
		{
			"viper_skill_runtime": runtime,
			"motion_stepper": BallMotionStepper.new(),
		}
	)
	var snapshot: Dictionary = result.get("snapshot", {})
	return _get_vector2(snapshot.get("ball_pos", ball_pos), ball_pos)


func _get_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _collect_godot_text_paths(root_path: String, result: Array[String]) -> void:
	var directory := DirAccess.open(root_path)
	if directory == null:
		return
	directory.list_dir_begin()
	var entry_name := directory.get_next()
	while entry_name != "":
		if not entry_name.begins_with(".") and entry_name != "docs":
			var entry_path := root_path.path_join(entry_name)
			if directory.current_is_dir():
				_collect_godot_text_paths(entry_path, result)
			elif entry_path.ends_with(".gd") or entry_path.ends_with(".json") or entry_path.ends_with(".csv"):
				result.append(entry_path)
		entry_name = directory.get_next()
	directory.list_dir_end()
