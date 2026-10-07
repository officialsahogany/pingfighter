extends SceneTree

# 1층 포도대장 자원 연결 씰 (2026-10-08 칠한 치비 고프레임, docs/sprites/stage1_pododaejang.md).
# 단계 진입이 올리는 시트가 선언 격자의 임포트된 BPTC 이고, 공용 키·포도대장 전용 키·결과 키·포졸 시트가
# 맞는지, 그리기 문맥의 크기·시각 중심이 렌더러와 같은지 본다. 렌더러의 자세 선택은
# stage1_pododaejang_highframe_sprite_smoke 가 본다.

const BattleDrawActorContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")
const Highframe := preload("res://scripts/stages/stage1/stage1_pododaejang_highframe_renderer.gd")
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
	"boss_pododaejang_dash_left_sheet": "dash_left",
	"boss_turn_sheet": "turn",
	"boss_stun_sheet": "stun",
	"boss_pododaejang_rope_throw_sheet": "rope_throw",
	"boss_pododaejang_rope_haul_sheet": "rope_haul",
	"boss_pododaejang_summon_sheet": "summon",
	"boss_pododaejang_victory_reaction_sheet": "victory",
	"boss_pododaejang_victory_loop_sheet": "victory_loop",
	"boss_pododaejang_defeat_reaction_sheet": "defeat",
	"boss_pododaejang_defeat_slump_sheet": "defeat_slump",
	"boss_pododaejang_defeat_loop_sheet": "defeat_loop",
	"boss_defeat_sheet": "defeat",
}

var _failures: Array[String] = []


class FakeScoreboardState:
	extends RefCounted

	var _timer := 0.0
	var _scoring_side := "player"

	func _init(timer: float, scoring_side: String) -> void:
		_timer = timer
		_scoring_side = scoring_side

	func is_active() -> bool:
		return true

	func get_last_scoring_side() -> String:
		return _scoring_side

	func get_timer() -> float:
		return _timer

	func get_player_points() -> int:
		return 1 if _scoring_side == "player" else 0

	func get_boss_points() -> int:
		return 1 if _scoring_side == "boss" else 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_import_settings()
	_verify_texture_loading_and_keys()
	_verify_other_variants_drop_pododaejang_keys()
	_verify_draw_context_size_and_pojol_sheet()

	if _failures.is_empty():
		print("stage1_pododaejang_sprite_smoke: ok keys=%d" % KEYED_POSES.size())
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_import_settings() -> void:
	var paths: Array = Highframe.POSE_PATHS.values()
	paths.append(BattleBossSpritePaths.PODODAEJANG_BOSS_VICTORY_PATH)
	for path_value in paths:
		var path := str(path_value)
		var settings := FileAccess.get_file_as_string(path + ".import")
		_expect(settings.contains("compress/mode=2") and settings.contains("mipmaps/generate=false"), "%s should import as BPTC VRAM without mipmaps" % path.get_file())
	_expect(FileAccess.file_exists(BattleBossSpritePaths.PODODAEJANG_POJOL_PATROL_WALK_PATH + ".import"), "the patrol guards' sheet should keep its import metadata")


func _verify_texture_loading_and_keys() -> void:
	var resources: Object = BattleResources.new()
	var textures: Dictionary = resources.load_all({
		"selected_character_type": "smasher",
		"current_stage": 1,
		"stage1_boss_variant": "pododaejang",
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
	_expect(portal != null and portal.resource_path == BattleBossSpritePaths.PODODAEJANG_BOSS_VICTORY_PATH and portal.get_size() == Vector2(4.0 * 384.0, 2.0 * 384.0), "the continue portal should be the 4x2 laugh sheet of 384px cells")
	if portal != null:
		var cell := portal.get_size() / Vector2(4.0, 2.0)
		_expect(DefeatContinueVisualProjection.get_boss_victory_source_rect(portal.get_size(), 1, 7) == Rect2(Vector2(3.0, 1.0) * cell, cell), "the continue screen should slice the portal as its 4x2 grid")
	var pojol: Texture2D = textures.get("stage1_pojol_patrol_walk_sheet", null)
	_expect(pojol != null and pojol.get_size() == Vector2(768.0, 768.0), "the patrol guards' walk sheet should load with Pododaejang resources")
	_expect(not textures.has("boss_whip_sheet") and not textures.has("boss_fan_throw_sheet"), "Pododaejang resources should not load Dalji or Gaksital sheets")


func _verify_other_variants_drop_pododaejang_keys() -> void:
	var resources: Object = BattleResources.new()
	resources.load_all({"selected_character_type": "smasher", "current_stage": 1, "stage1_boss_variant": "podo", "include_result_sheets": true, "include_all_characters": false, "include_all_stages": false})
	var gaksi: Dictionary = resources.load_all({"selected_character_type": "smasher", "current_stage": 1, "stage1_boss_variant": "gaksi", "include_result_sheets": true, "include_all_characters": false, "include_all_stages": false})
	for key_value in KEYED_POSES:
		var key := str(key_value)
		if key.begins_with("boss_pododaejang_"):
			_expect(not gaksi.has(key), "a Gaksital stage entry should clear %s" % key)


func _verify_draw_context_size_and_pojol_sheet() -> void:
	var context_builder: Object = BattleDrawActorContext.new()
	var pojol_texture: Texture2D = ImageTexture.create_from_image(Image.create(768, 768, false, Image.FORMAT_RGBA8))
	var actor_context: Dictionary = context_builder.build(
		{
			"current_stage": 1,
			"stage1_boss_variant": "pododaejang",
			"textures": {"stage1_pojol_patrol_walk_sheet": pojol_texture},
		},
		{"scoreboard_state": FakeScoreboardState.new(0.4, "player")}
	)
	_expect(actor_context.get("stage1_boss_variant", "") == "podo", "Pododaejang draw context should normalize the variant")
	# 렌더러는 이 문맥 크기를 배율 1 로, 이 시각 중심을 발선 기준으로 읽는다.
	_expect(actor_context.get("boss_sprite_draw_size", Vector2.ZERO) == Highframe.DRAW_SIZE, "the draw context size should be the renderer's scale-1 size")
	_expect(is_equal_approx(float(actor_context.get("boss_visual_center_y_offset", 0.0)), Highframe.VISUAL_CENTER_Y_OFFSET), "the draw context's visual centre should be the one the renderer stands the feet under")
	_expect(actor_context.get("stage1_pojol_patrol_walk_sheet", null) == pojol_texture, "Pododaejang draw context should expose the pojol patrol sheet")
	_expect(bool(actor_context.get("boss_defeat_active", false)), "player scoring should activate Pododaejang defeat result context")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
