extends SceneTree

const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const BattleDrawActorResultContext := preload("res://scripts/core/battle_draw_actor_result_context.gd")
const Stage2ActorDrawContextBuilder := preload("res://scripts/stages/stage2/stage2_actor_draw_context_builder.gd")
const Stage2BossActorRenderer := preload("res://scripts/stages/stage2/stage2_boss_actor_renderer.gd")
const VictoryLootPhaseState := preload("res://scripts/core/victory_loot_phase_state.gd")

# Stage 2 boss body = accepted alligator-general AutoSprite sheets (restored
# 2026-09-12). Every sheet is a uniform grid of 512px cells; the renderer
# declares (cols, rows) per role and must never infer the grid from the size.
const CELL_SIZE := Vector2(512.0, 512.0)
const SCALE_WARD_SIZE := Vector2(929.0, 1141.0)
const QUAKE_DURATION_SEC := 80.0 / 60.0
const ROLE_CONTRACTS := {
	"idle": {"path": BattleBossSpritePaths.STAGE2_BOSS_IDLE_PATH, "cols": 4, "rows": 2, "cols_const": "IDLE_SHEET_COLS", "rows_const": "IDLE_SHEET_ROWS"},
	"walk_right": {"path": BattleBossSpritePaths.STAGE2_BOSS_WALK_RIGHT_PATH, "cols": 4, "rows": 4, "cols_const": "WALK_RIGHT_SHEET_COLS", "rows_const": "WALK_RIGHT_SHEET_ROWS"},
	"walk_left": {"path": BattleBossSpritePaths.STAGE2_BOSS_WALK_LEFT_PATH, "cols": 4, "rows": 4, "cols_const": "WALK_LEFT_SHEET_COLS", "rows_const": "WALK_LEFT_SHEET_ROWS"},
	"attack": {"path": BattleBossSpritePaths.STAGE2_BOSS_ATTACK_PATH, "cols": 4, "rows": 4, "cols_const": "ATTACK_SHEET_COLS", "rows_const": "ATTACK_SHEET_ROWS"},
	"quake_stomp": {"path": BattleBossSpritePaths.STAGE2_BOSS_QUAKE_STOMP_PATH, "cols": 4, "rows": 4, "cols_const": "QUAKE_STOMP_SHEET_COLS", "rows_const": "QUAKE_STOMP_SHEET_ROWS"},
	"victory": {"path": BattleBossSpritePaths.STAGE2_BOSS_VICTORY_PATH, "cols": 8, "rows": 8, "cols_const": "VICTORY_SHEET_COLS", "rows_const": "VICTORY_SHEET_ROWS"},
	"defeat": {"path": BattleBossSpritePaths.STAGE2_BOSS_DEFEAT_PATH, "cols": 8, "rows": 8, "cols_const": "DEFEAT_SHEET_COLS", "rows_const": "DEFEAT_SHEET_ROWS"},
}


func _init() -> void:
	_verify_runtime_assets_and_grid_contract()
	_verify_resource_and_renderer_wiring()
	_verify_quake_timeline()
	_verify_result_timing_contract()

	print("stage2_boss_idle_sprite_smoke: ok")
	quit(0)


func _verify_runtime_assets_and_grid_contract() -> void:
	var renderer := Stage2BossActorRenderer.new()
	for role in ROLE_CONTRACTS:
		var contract: Dictionary = ROLE_CONTRACTS[role]
		var path: String = str(contract.get("path", ""))
		_expect(path.find("/stage2/cheongringwi/") < 0, "Stage 2 %s owner path should be the alligator-general sheet, not the Cheongringwi v10 sheet" % role)
		_expect(path.begins_with("res://assets/sprites/stage2/stage2_boss_"), "Stage 2 %s owner path should live in the accepted stage2_boss_* sheet set" % role)
		var texture: Texture2D = load(path)
		_expect(texture != null, "Stage 2 alligator-general %s sheet should load" % role)
		if texture == null:
			continue
		var cols: int = int(renderer.get(str(contract.get("cols_const", ""))))
		var rows: int = int(renderer.get(str(contract.get("rows_const", ""))))
		_expect(cols == int(contract.get("cols", 0)) and rows == int(contract.get("rows", 0)), "Stage 2 renderer should declare the %s grid as %dx%d" % [role, int(contract.get("cols", 0)), int(contract.get("rows", 0))])
		_expect(
			texture.get_size() == Vector2(float(cols), float(rows)) * CELL_SIZE,
			"Stage 2 %s sheet should be exactly %dx%d cells of 512px (got %s)" % [role, cols, rows, str(texture.get_size())]
		)
	var ward_texture: Texture2D = load(BattleBossSpritePaths.STAGE2_BOSS_SCALE_WARD_PATH)
	_expect(ward_texture != null, "Stage 2 speed-defense still should load")
	if ward_texture != null:
		_expect(ward_texture.get_size() == SCALE_WARD_SIZE, "Stage 2 speed-defense still should be the accepted alligator-general imagegen v4 canvas")


func _verify_resource_and_renderer_wiring() -> void:
	var textures: Dictionary = BattleResources.new().load_all({
		"selected_character_type": "smasher",
		"current_stage": 2,
		"include_all_characters": false,
		"include_all_stages": false,
		"include_result_sheets": false,
	})
	for key_and_path in [
		["boss_idle_sheet", BattleBossSpritePaths.STAGE2_BOSS_IDLE_PATH],
		["boss_walk_left_sheet", BattleBossSpritePaths.STAGE2_BOSS_WALK_LEFT_PATH],
		["boss_walk_right_sheet", BattleBossSpritePaths.STAGE2_BOSS_WALK_RIGHT_PATH],
		["boss_attack_sheet", BattleBossSpritePaths.STAGE2_BOSS_ATTACK_PATH],
		["boss_quake_stomp_sheet", BattleBossSpritePaths.STAGE2_BOSS_QUAKE_STOMP_PATH],
	]:
		var texture: Variant = textures.get(str(key_and_path[0]), null)
		_expect(texture is Texture2D, "BattleResources should expose Stage 2 %s" % str(key_and_path[0]))
		if texture is Texture2D:
			_expect((texture as Texture2D).resource_path == str(key_and_path[1]), "BattleResources Stage 2 %s should use the alligator-general owner path" % str(key_and_path[0]))
	var renderer := Stage2BossActorRenderer.new()
	_expect(renderer._get_idle_texture().resource_path == BattleBossSpritePaths.STAGE2_BOSS_IDLE_PATH, "Stage 2 renderer should use the accepted idle owner path")
	_expect(renderer._get_quake_stomp_texture().resource_path == BattleBossSpritePaths.STAGE2_BOSS_QUAKE_STOMP_PATH, "Stage 2 renderer should use the accepted quake owner path")
	var renderer_source := FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_boss_actor_renderer.gd")
	_expect(renderer_source.find("stage2_cheongringwi_frame_metadata") < 0, "Stage 2 renderer should not crop through the retired Cheongringwi alpha metadata")
	_expect(renderer_source.find("_draw_grid_frame(") >= 0, "Stage 2 renderer should slice the alligator-general sheets as declared uniform grids")
	_expect(renderer_source.find("if not hit_active and _draw_idle_sheet") >= 0, "Stage 2 boss actor should keep using the idle sheet while score expressions are active")
	_expect(renderer_source.find("stage2_quake_active") >= 0 and renderer_source.find("_draw_quake_stomp_sheet") >= 0, "Stage 2 boss actor should select the Jungle Quake stomp sheet while the quake is active")
	_expect(renderer_source.find("HitFlashVisual.begin_body_flash") >= 0, "Stage 2 grid draw should keep the boss hit body flash")


func _verify_quake_timeline() -> void:
	var renderer := Stage2BossActorRenderer.new()
	var builder_context: Dictionary = Stage2ActorDrawContextBuilder.new().build_context(
		{},
		{},
		{"active": true, "timer": 0.5, "duration": QUAKE_DURATION_SEC}
	)
	_expect(bool(builder_context.get("stage2_quake_active", false)), "Stage 2 actor context should expose active quake state")
	_expect(is_equal_approx(float(builder_context.get("stage2_quake_duration", 0.0)), QUAKE_DURATION_SEC), "Stage 2 actor context should expose quake duration")
	_expect(renderer._get_quake_stomp_frame_index({"stage2_quake_timer": QUAKE_DURATION_SEC, "stage2_quake_duration": QUAKE_DURATION_SEC}) == 0, "Stage 2 quake should start from frame 0")
	_expect(renderer._get_quake_stomp_frame_index({"stage2_quake_timer": QUAKE_DURATION_SEC - 5.0 / 60.0, "stage2_quake_duration": QUAKE_DURATION_SEC}) == 1, "Stage 2 quake should advance one 16f cell every 5 physics frames")
	_expect(renderer._get_quake_stomp_frame_index({"stage2_quake_timer": QUAKE_DURATION_SEC * 0.5, "stage2_quake_duration": QUAKE_DURATION_SEC}) == 8, "Stage 2 quake should reach cell 8 at the midpoint of the 80-frame stomp")
	_expect(renderer._get_quake_stomp_frame_index({"stage2_quake_timer": 5.0 / 60.0, "stage2_quake_duration": QUAKE_DURATION_SEC}) == 15, "Stage 2 quake should finish on the last 16f cell")


func _verify_result_timing_contract() -> void:
	_expect(BattleDrawActorResultContext.BOSS_STAGE2_VICTORY_FRAME_COUNT == 64, "Stage 2 scoreboard victory timing should match the 64-frame hop sheet")
	_expect(is_equal_approx(BattleDrawActorResultContext.BOSS_STAGE2_VICTORY_FRAME_SPEED, 0.040), "Stage 2 scoreboard victory timing should match the renderer interval")
	_expect(BattleDrawActorResultContext.BOSS_STAGE2_DEFEAT_FRAME_COUNT == 64, "Stage 2 scoreboard defeat timing should match the 64-frame collapse sheet")
	_expect(is_equal_approx(BattleDrawActorResultContext.BOSS_STAGE2_DEFEAT_FRAME_SPEED, 0.025), "Stage 2 scoreboard defeat timing should match the renderer interval")
	_expect(VictoryLootPhaseState.BOSS_STAGE2_DEFEAT_FRAME_COUNT == 64, "Stage 2 loot defeat timing should match the 64-frame collapse sheet")
	_expect(is_equal_approx(VictoryLootPhaseState.BOSS_STAGE2_DEFEAT_FRAME_SPEED, 0.025), "Stage 2 loot defeat timing should match the renderer interval")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
