extends SceneTree

const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const BattleDrawActorResultContext := preload("res://scripts/core/battle_draw_actor_result_context.gd")
const Stage2ActorDrawContextBuilder := preload("res://scripts/stages/stage2/stage2_actor_draw_context_builder.gd")
const Stage2BossActorRenderer := preload("res://scripts/stages/stage2/stage2_boss_actor_renderer.gd")
const Stage2CheongringwiFrameMetadata := preload("res://scripts/stages/stage2/stage2_cheongringwi_frame_metadata.gd")
const VictoryLootPhaseState := preload("res://scripts/core/victory_loot_phase_state.gd")

const COMBAT_SHEET_SIZE := Vector2(2048.0, 1024.0)
const COMBAT_CELL_SIZE := Vector2(512.0, 512.0)
const SCALE_WARD_SIZE := Vector2(800.0, 520.0)
const PRODUCTION_MANIFEST_PATH := "res://assets/sprites/stage2/cheongringwi/stage2_cheongringwi_production_manifest.json"
const QUAKE_DURATION_SEC := 80.0 / 60.0
const ROLES := ["idle", "walk_right", "walk_left", "attack", "quake_stomp", "victory", "defeat"]
const ROLE_PATHS := {
	"idle": BattleBossSpritePaths.STAGE2_BOSS_IDLE_PATH,
	"walk_right": BattleBossSpritePaths.STAGE2_BOSS_WALK_RIGHT_PATH,
	"walk_left": BattleBossSpritePaths.STAGE2_BOSS_WALK_LEFT_PATH,
	"attack": BattleBossSpritePaths.STAGE2_BOSS_ATTACK_PATH,
	"quake_stomp": BattleBossSpritePaths.STAGE2_BOSS_QUAKE_STOMP_PATH,
	"victory": BattleBossSpritePaths.STAGE2_BOSS_VICTORY_PATH,
	"defeat": BattleBossSpritePaths.STAGE2_BOSS_DEFEAT_PATH,
}


func _init() -> void:
	_verify_runtime_assets()
	_verify_production_manifest()
	_verify_metadata_contract()
	_verify_resource_and_renderer_wiring()
	_verify_quake_timeline()
	_verify_result_timing_contract()

	print("stage2_boss_idle_sprite_smoke: ok")
	quit(0)


func _verify_runtime_assets() -> void:
	for role in ROLES:
		var path: String = str(ROLE_PATHS.get(role, ""))
		var texture: Texture2D = load(path)
		_expect(texture != null, "Stage 2 Cheongringwi %s sheet should load" % role)
		if texture != null:
			_expect(texture.get_size() == COMBAT_SHEET_SIZE, "Stage 2 Cheongringwi %s should be a 4x2 512px sheet" % role)
	var ward_texture: Texture2D = load(BattleBossSpritePaths.STAGE2_BOSS_SCALE_WARD_PATH)
	_expect(ward_texture != null, "Stage 2 Cheongringwi scale-ward still should load")
	if ward_texture != null:
		_expect(ward_texture.get_size() == SCALE_WARD_SIZE, "Stage 2 scale-ward still should keep its accepted fixed-transform canvas")


func _verify_production_manifest() -> void:
	var manifest_value: Variant = JSON.parse_string(FileAccess.get_file_as_string(PRODUCTION_MANIFEST_PATH))
	_expect(manifest_value is Dictionary, "Stage 2 Cheongringwi production manifest should parse")
	if not manifest_value is Dictionary:
		return
	var manifest: Dictionary = manifest_value
	_expect(str(manifest.get("generator", "")) == "AutoSprite", "Stage 2 production manifest should preserve AutoSprite provenance")
	var contract: Dictionary = manifest.get("runtime_contract", {})
	_expect(int(contract.get("frame_count", 0)) == 8 and int(contract.get("columns", 0)) == 4 and int(contract.get("rows", 0)) == 2, "Stage 2 production manifest should lock the 8f 4x2 combat contract")
	var clips: Dictionary = manifest.get("combat_clips", {})
	_expect(clips.size() == ROLES.size(), "Stage 2 production manifest should inventory all seven combat clips")
	_expect(int((clips.get("attack", {}) as Dictionary).get("impact_frame", -1)) == 4, "Stage 2 production manifest should lock attack impact to frame 4")
	var result: Dictionary = manifest.get("result_presentation", {})
	_expect(int(result.get("frame_count", 0)) == 49 and int(result.get("columns", 0)) == 7, "Stage 2 result manifest should lock the distinct 49f 7x7 presentation sheets")
	_expect(str((result.get("idle", {}) as Dictionary).get("runtime_path", "")) != str((result.get("click_reaction", {}) as Dictionary).get("runtime_path", "")), "Stage 2 result idle and click reaction should remain separate textures")


func _verify_metadata_contract() -> void:
	_expect(Stage2CheongringwiFrameMetadata.TEXTURE_SIZE == COMBAT_SHEET_SIZE, "Stage 2 metadata should describe the 2048x1024 runtime sheets")
	_expect(Stage2CheongringwiFrameMetadata.BODY_SCALE_REFERENCE_KEY == "walk_right", "Stage 2 body scale should lock to the accepted walk-right baseline")
	var renderer := Stage2BossActorRenderer.new()
	var baseline_scale: float = renderer.get_debug_pose_scale("walk_right")
	_expect(baseline_scale > 0.0, "Stage 2 walk-right body scale baseline should be valid")
	for role in ROLES:
		var role_data: Dictionary = Stage2CheongringwiFrameMetadata.FRAME_SOURCES.get(role, {})
		var frames: Array = role_data.get("frames", [])
		_expect(frames.size() == 8, "Stage 2 Cheongringwi %s should expose exactly 8 accepted frames" % role)
		_expect(is_equal_approx(renderer.get_debug_pose_scale(role), baseline_scale), "Stage 2 Cheongringwi %s should keep the walk-right body scale" % role)
		for frame_index in range(frames.size()):
			var source: Rect2 = renderer.get_debug_frame_source(role, frame_index)
			_expect(source.size.x > 0.0 and source.size.y > 0.0, "Stage 2 %s frame %d should have a non-empty alpha crop" % [role, frame_index])
			_expect(source.position.x >= float(frame_index % 4) * COMBAT_CELL_SIZE.x, "Stage 2 %s frame %d should stay in its 4x2 cell" % [role, frame_index])
			_expect(source.end.x <= float(frame_index % 4 + 1) * COMBAT_CELL_SIZE.x, "Stage 2 %s frame %d should not cross its cell's right edge" % [role, frame_index])
			@warning_ignore("integer_division")
			var row: int = int(frame_index / 4)
			_expect(source.position.y >= float(row) * COMBAT_CELL_SIZE.y, "Stage 2 %s frame %d should stay in its 4x2 row" % [role, frame_index])
			_expect(source.end.y <= float(row + 1) * COMBAT_CELL_SIZE.y, "Stage 2 %s frame %d should not cross its cell's bottom edge" % [role, frame_index])
	var quake_reference: Vector2 = Stage2CheongringwiFrameMetadata.FRAME_SOURCES.get("quake_stomp", {}).get("reference", Vector2.ZERO)
	var walk_reference: Vector2 = Stage2CheongringwiFrameMetadata.FRAME_SOURCES.get("walk_right", {}).get("reference", Vector2.ONE)
	_expect(quake_reference.y < walk_reference.y * 0.95, "Stage 2 body-scale seal needs a raw pose whose own reference would visibly shrink it")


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
			_expect((texture as Texture2D).resource_path == str(key_and_path[1]), "BattleResources Stage 2 %s should use the accepted V10 path" % str(key_and_path[0]))
	var renderer := Stage2BossActorRenderer.new()
	_expect(renderer._get_idle_texture().resource_path == BattleBossSpritePaths.STAGE2_BOSS_IDLE_PATH, "Stage 2 renderer should use the accepted idle owner path")
	_expect(renderer._get_quake_stomp_texture().resource_path == BattleBossSpritePaths.STAGE2_BOSS_QUAKE_STOMP_PATH, "Stage 2 renderer should use the accepted quake owner path")
	var renderer_source := FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_boss_actor_renderer.gd")
	_expect(renderer_source.find("_smooth_cel_16f.png") < 0, "Stage 2 renderer should not retain the rejected smooth-cel sheet paths")
	_expect(renderer_source.find("Stage2CheongringwiFrameMetadata.FRAME_SOURCES") >= 0, "Stage 2 renderer should crop frames through accepted alpha metadata")
	_expect(renderer_source.find("const WALK_DRAW_SIZE := Vector2(160.0, 104.0)") >= 0, "Stage 2 Cheongringwi should use the accepted boss-scale viewport")
	_expect(renderer_source.find("const IDLE_DRAW_SIZE := Vector2(160.0, 104.0)") >= 0, "Stage 2 idle should share the accepted boss-scale viewport")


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
	_expect(renderer._get_quake_stomp_frame_index({"stage2_quake_timer": QUAKE_DURATION_SEC * 0.5, "stage2_quake_duration": QUAKE_DURATION_SEC}) == 4, "Stage 2 quake should reach its impact pose at midpoint")
	_expect(renderer._get_quake_stomp_frame_index({"stage2_quake_timer": 0.0, "stage2_quake_duration": QUAKE_DURATION_SEC}) == 7, "Stage 2 quake should finish on recovery frame 7")


func _verify_result_timing_contract() -> void:
	_expect(BattleDrawActorResultContext.BOSS_STAGE2_VICTORY_FRAME_COUNT == 8, "Stage 2 scoreboard victory timing should match the accepted 8-frame sheet")
	_expect(is_equal_approx(BattleDrawActorResultContext.BOSS_STAGE2_VICTORY_FRAME_SPEED, 0.160), "Stage 2 scoreboard victory timing should match the renderer interval")
	_expect(BattleDrawActorResultContext.BOSS_STAGE2_DEFEAT_FRAME_COUNT == 8, "Stage 2 scoreboard defeat timing should match the accepted 8-frame sheet")
	_expect(is_equal_approx(BattleDrawActorResultContext.BOSS_STAGE2_DEFEAT_FRAME_SPEED, 0.100), "Stage 2 scoreboard defeat timing should match the renderer interval")
	_expect(VictoryLootPhaseState.BOSS_STAGE2_DEFEAT_FRAME_COUNT == 8, "Stage 2 loot defeat timing should match the accepted 8-frame sheet")
	_expect(is_equal_approx(VictoryLootPhaseState.BOSS_STAGE2_DEFEAT_FRAME_SPEED, 0.100), "Stage 2 loot defeat timing should match the renderer interval")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
