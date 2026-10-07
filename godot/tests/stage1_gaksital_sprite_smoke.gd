extends SceneTree

# 1층 각시탈 자원 연결 씰 (2026-10-07 칠한 치비 고프레임, docs/sprites/stage1_gaksital.md).
# 단계 진입이 올리는 시트가 선언 격자의 임포트된 BPTC 이고, 공용 키·각시탈 전용 키·결과 키가 맞는지 본다.
# 렌더러의 자세 선택은 stage1_gaksital_highframe_sprite_smoke 가 본다.

const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")
const Highframe := preload("res://scripts/stages/stage1/stage1_gaksital_highframe_renderer.gd")
const DefeatContinueVisualProjection := preload("res://scripts/core/defeat_continue_visual_projection.gd")

# context key -> renderer pose whose sheet it carries.
const KEYED_POSES := {
	"boss_walk_left_sheet": "walk",
	"boss_walk_right_sheet": "walk",
	"boss_sprite_sheet": "walk",
	"boss_idle_sheet": "idle",
	"boss_attack_sheet": "hit",
	"boss_hit_sprite_sheet": "hit",
	"boss_dash_sheet": "dash_right",
	"boss_gaksital_dash_left_sheet": "dash_left",
	"boss_turn_sheet": "turn",
	"boss_stun_sheet": "stun",
	"boss_fan_throw_sheet": "fan_throw",
	"boss_gaksital_fan_wind_motion_sheet": "fan_wind",
	"boss_gaksital_victory_reaction_sheet": "victory",
	"boss_gaksital_victory_loop_sheet": "victory_loop",
	"boss_gaksital_defeat_reaction_sheet": "defeat",
	"boss_gaksital_defeat_slump_sheet": "defeat_slump",
	"boss_gaksital_defeat_loop_sheet": "defeat_loop",
	"boss_defeat_sheet": "defeat",
}

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_import_settings()
	_verify_texture_loading_and_keys()
	_verify_other_variants_drop_gaksital_keys()

	if _failures.is_empty():
		print("stage1_gaksital_sprite_smoke: ok keys=%d" % KEYED_POSES.size())
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_import_settings() -> void:
	var paths: Array = Highframe.POSE_PATHS.values()
	paths.append(BattleBossSpritePaths.GAKSITAL_BOSS_VICTORY_PATH)
	for path_value in paths:
		var path := str(path_value)
		var settings := FileAccess.get_file_as_string(path + ".import")
		_expect(settings.contains("compress/mode=2") and settings.contains("mipmaps/generate=false"), "%s should import as BPTC VRAM without mipmaps" % path.get_file())


func _verify_texture_loading_and_keys() -> void:
	var resources: Object = BattleResources.new()
	var textures: Dictionary = resources.load_all({
		"selected_character_type": "smasher",
		"current_stage": 1,
		"stage1_boss_variant": "gaksi",
		"include_result_sheets": true,
		"include_all_characters": false,
		"include_all_stages": false,
	})
	for key_value in KEYED_POSES:
		var key := str(key_value)
		var pose := str(KEYED_POSES[key])
		var texture: Variant = textures.get(key, null)
		var grid: Vector3i = Highframe.MOTION_GRIDS[pose]
		_expect(texture is Texture2D and (texture as Texture2D).resource_path == str(Highframe.POSE_PATHS[pose]), "%s should carry the %s high-frame sheet" % [key, pose])
		_expect(texture is Texture2D and (texture as Texture2D).get_size() == Vector2(grid.x, grid.y) * 320.0, "%s should be the declared %dx%d grid of 320px cells" % [key, grid.x, grid.y])
		_expect(not (texture is ImageTexture), "%s should be the imported BPTC texture, not a decoded PNG" % key)
	_expect(textures.get("boss_walk_left_sheet") == textures.get("boss_walk_right_sheet"), "one frontal walk should serve both directions")
	var attack: Texture2D = textures.get("boss_attack_sheet", null)
	_expect(attack != null and attack.get_width() != attack.get_height(), "the ball-contact atlas should stay non-square (the shared contact clock keeps 8 steps)")
	var portal: Texture2D = textures.get("boss_victory_sheet", null)
	_expect(portal != null and portal.resource_path == BattleBossSpritePaths.GAKSITAL_BOSS_VICTORY_PATH and portal.get_size() == Vector2(4.0 * 384.0, 2.0 * 384.0), "the continue portal should be the 4x2 laugh sheet of 384px cells")
	if portal != null:
		var cell := portal.get_size() / Vector2(4.0, 2.0)
		_expect(DefeatContinueVisualProjection.get_boss_victory_source_rect(portal.get_size(), 1, 7) == Rect2(Vector2(3.0, 1.0) * cell, cell), "the continue screen should slice the portal as its 4x2 grid")
	_expect(textures.get("boss_fan_projectile_texture") is Texture2D and textures.get("boss_fan_wind_sheet") is Texture2D, "the fan projectile and the wind vortex should stay loaded")
	_expect(not textures.has("boss_whip_sheet") and not textures.has("boss_dalji_victory_loop_sheet"), "Gaksital resources should not load Dalji sheets")


func _verify_other_variants_drop_gaksital_keys() -> void:
	var resources: Object = BattleResources.new()
	resources.load_all({"selected_character_type": "smasher", "current_stage": 1, "stage1_boss_variant": "gaksi", "include_result_sheets": true, "include_all_characters": false, "include_all_stages": false})
	var podo: Dictionary = resources.load_all({"selected_character_type": "smasher", "current_stage": 1, "stage1_boss_variant": "podo", "include_result_sheets": true, "include_all_characters": false, "include_all_stages": false})
	for key_value in KEYED_POSES:
		var key := str(key_value)
		if key.begins_with("boss_gaksital_") or key == "boss_fan_throw_sheet":
			_expect(not podo.has(key), "a Pododaejang stage entry should clear %s" % key)
	# 포도대장도 2026-10-08 부터 자기 회전 시트를 싣는다: 공용 키에 각시탈 회전이 남으면 안 된다.
	var podo_turn: Variant = podo.get("boss_turn_sheet", null)
	_expect(not (podo_turn is Texture2D) or (podo_turn as Texture2D).resource_path != str(Highframe.POSE_PATHS["turn"]), "a Pododaejang stage entry should replace Gaksital's turn sheet")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
