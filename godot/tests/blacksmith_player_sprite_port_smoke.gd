extends SceneTree

const BattleDrawActorContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const BattleDrawContext := preload("res://scripts/core/battle_draw_context.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const BattleUpdateEffectsSpriteContextBuilder := preload("res://scripts/core/battle_update_effects_sprite_context_builder.gd")
const BallUpdateOwnerSnapshot := preload("res://scripts/ball/ball_update_owner_snapshot.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const Stage1PlayerSpriteRenderer := preload("res://scripts/stages/stage1/stage1_player_sprite_renderer.gd")
const BlacksmithThorShieldState := preload("res://scripts/characters/blacksmith_thor_shield_state.gd")

const IDLE_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_idle_v2_4x2_160_clean.png"
const WALK_LEFT_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_walk_left_dense_4x2_160_clean.png"
const WALK_RIGHT_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_walk_right_dense_4x2_160_clean.png"
const DASH_LEFT_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_dash_left_v1_4x2_160_clean.png"
const DASH_RIGHT_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_dash_right_v1_4x2_160_clean.png"
const ATTACK_LEFT_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_attack_left_v3_4x4_160_clean.png"
const ATTACK_RIGHT_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_attack_right_v3_4x4_160_clean.png"
const THOR_SHIELD_DEPLOY_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_deploy_v9_4x4_160_clean.png"
const THOR_SHIELD_STRETCH_TEXTURE_PATH := "res://assets/sprites/characters/blacksmith/byeori_thor_plate_autosprite_v1_512x192_clean.png"
const VICTORY_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_victory_v1_49f_7x7_160_clean.png"
const DEFEAT_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_defeat_v1_49f_7x7_160_clean.png"
const STUN_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_stun_v2_8f_4x2_160_clean.png"
const GUARD_WALK_LEFT_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_guard_walk_left_v3_4x2_160_clean.png"
const GUARD_WALK_RIGHT_SHEET_PATH := "res://assets/sprites/characters/blacksmith/byeori_guard_walk_right_v3_4x2_160_clean.png"
const RUNTIME_SHEET_SIZE := Vector2(640.0, 320.0)
const RUNTIME_ATTACK_SHEET_SIZE := Vector2(640.0, 640.0)
const RUNTIME_THOR_SHIELD_STRETCH_SIZE := Vector2(512.0, 192.0)
const RUNTIME_RESULT_49_SHEET_SIZE := Vector2(1120.0, 1120.0)
const BLACKSMITH_DRAW_SIZE := Vector2(128.0, 128.0)

var _failures: Array[String] = []


func _init() -> void:
	var idle_direct: Texture2D = load(IDLE_SHEET_PATH)
	var walk_left_direct: Texture2D = load(WALK_LEFT_SHEET_PATH)
	var walk_right_direct: Texture2D = load(WALK_RIGHT_SHEET_PATH)
	var dash_left_direct: Texture2D = load(DASH_LEFT_SHEET_PATH)
	var dash_right_direct: Texture2D = load(DASH_RIGHT_SHEET_PATH)
	var attack_left_direct: Texture2D = load(ATTACK_LEFT_SHEET_PATH)
	var attack_right_direct: Texture2D = load(ATTACK_RIGHT_SHEET_PATH)
	var thor_shield_deploy_direct: Texture2D = load(THOR_SHIELD_DEPLOY_SHEET_PATH)
	var thor_shield_stretch_direct: Texture2D = load(THOR_SHIELD_STRETCH_TEXTURE_PATH)
	var victory_direct: Texture2D = load(VICTORY_SHEET_PATH)
	var defeat_direct: Texture2D = load(DEFEAT_SHEET_PATH)
	_expect(_is_runtime_sheet(idle_direct), "Blacksmith idle sheet should load as 4x2 160px runtime cells")
	_expect(_is_runtime_sheet(walk_left_direct), "Blacksmith left-run sheet should load as 4x2 160px runtime cells")
	_expect(_is_runtime_sheet(walk_right_direct), "Blacksmith right-run sheet should load as 4x2 160px runtime cells")
	_expect(_is_runtime_sheet(dash_left_direct), "Blacksmith left-dash sheet should load as 4x2 160px runtime cells")
	_expect(_is_runtime_sheet(dash_right_direct), "Blacksmith right-dash sheet should load as 4x2 160px runtime cells")
	_expect(_is_attack_runtime_sheet(attack_left_direct), "Blacksmith left shield-bash attack sheet should load as 4x4 160px runtime cells")
	_expect(_is_attack_runtime_sheet(attack_right_direct), "Blacksmith right hammer-smash attack sheet should load as 4x4 160px runtime cells")
	_expect(_is_attack_runtime_sheet(thor_shield_deploy_direct), "Blacksmith Thor Shield deploy sheet should load as 4x4 160px runtime cells")
	_expect(_is_thor_shield_stretch_texture(thor_shield_stretch_direct), "Blacksmith Thor Shield plate texture should load as the 512x192 prop")
	_expect(_is_result_49_runtime_sheet(victory_direct), "Blacksmith victory sheet should load as a 7x7 49-frame runtime sheet")
	_expect(_is_result_49_runtime_sheet(defeat_direct), "Blacksmith defeat sheet should load as a 7x7 49-frame runtime sheet")

	var runtime := PlayerCharacterRuntime.new()
	var render_context: Dictionary = runtime.get_player_render_context("blacksmith")
	_expect(not bool(render_context.get("use_smasher_sprite_textures", true)), "Blacksmith should use dedicated sprite textures")

	var resources := BattleResources.new()
	var textures: Dictionary = resources.load_all({
		"selected_character_type": "blacksmith",
		"current_stage": 1,
		"include_all_characters": false,
		"include_all_stages": false,
		"include_result_sheets": false,
	})
	var idle_texture: Variant = textures.get("blacksmith_player_idle_sheet", null)
	var walk_left_texture: Variant = textures.get("blacksmith_player_walk_left_sheet", null)
	var walk_right_texture: Variant = textures.get("blacksmith_player_walk_right_sheet", null)
	var dash_left_texture: Variant = textures.get("blacksmith_player_dash_left_sheet", null)
	var dash_right_texture: Variant = textures.get("blacksmith_player_dash_right_sheet", null)
	var attack_left_texture: Variant = textures.get("blacksmith_player_attack_left_sheet", null)
	var attack_right_texture: Variant = textures.get("blacksmith_player_attack_right_sheet", null)
	var thor_shield_deploy_texture: Variant = textures.get("blacksmith_player_thor_shield_deploy_sheet", null)
	var thor_shield_stretch_texture: Variant = textures.get("blacksmith_thor_shield_stretch_texture", null)
	_expect(_is_runtime_sheet(idle_texture), "BattleResources should load the Blacksmith idle sheet")
	_expect(_is_runtime_sheet(walk_left_texture), "BattleResources should load the Blacksmith left-run sheet")
	_expect(_is_runtime_sheet(walk_right_texture), "BattleResources should load the Blacksmith right-run sheet")
	_expect(_is_runtime_sheet(dash_left_texture), "BattleResources should load the Blacksmith left-dash sheet")
	_expect(_is_runtime_sheet(dash_right_texture), "BattleResources should load the Blacksmith right-dash sheet")
	_expect(_is_attack_runtime_sheet(attack_left_texture), "BattleResources should load the 16-frame Blacksmith shield-bash attack sheet")
	_expect(_is_attack_runtime_sheet(attack_right_texture), "BattleResources should load the 16-frame Blacksmith hammer-smash attack sheet")
	_expect(_is_attack_runtime_sheet(thor_shield_deploy_texture), "BattleResources should load the 16-frame Blacksmith Thor Shield deploy sheet")
	# v8 and v9 share the 4x4 shape, so only the loaded file proves the small-shield-free sheet is drawn.
	_expect(_resource_path_of(thor_shield_deploy_texture) == THOR_SHIELD_DEPLOY_SHEET_PATH, "BattleResources Thor Shield deploy sheet should be %s, got %s" % [THOR_SHIELD_DEPLOY_SHEET_PATH, _resource_path_of(thor_shield_deploy_texture)])
	_expect(_is_thor_shield_stretch_texture(thor_shield_stretch_texture), "BattleResources should load the imagegen Blacksmith Thor Shield stretch prop")
	_expect(textures.get("player_idle_back_sheet", null) == null, "Blacksmith selected load should not expose Smasher idle fallback")

	var result_resources := BattleResources.new()
	var result_textures: Dictionary = result_resources.load_all({
		"selected_character_type": "kohaku",
		"current_stage": 1,
		"include_all_characters": false,
		"include_all_stages": false,
		"include_result_sheets": true,
	})
	var victory_texture: Variant = result_textures.get("player_victory_sheet", null)
	var defeat_texture: Variant = result_textures.get("player_defeat_sheet", null)
	_expect(_is_result_49_runtime_sheet(victory_texture), "BattleResources should load the Blacksmith victory result sheet")
	_expect(_is_result_49_runtime_sheet(defeat_texture), "BattleResources should load the Blacksmith defeat result sheet")
	# Old and new result sheets share the 7x7/49f shape, so only the loaded file
	# proves the promoted Byeori sheets are the ones the battle actually draws.
	_expect(_resource_path_of(victory_texture) == VICTORY_SHEET_PATH, "BattleResources victory sheet should be %s, got %s" % [VICTORY_SHEET_PATH, _resource_path_of(victory_texture)])
	_expect(_resource_path_of(defeat_texture) == DEFEAT_SHEET_PATH, "BattleResources defeat sheet should be %s, got %s" % [DEFEAT_SHEET_PATH, _resource_path_of(defeat_texture)])

	var update_builder := BattleUpdateEffectsSpriteContextBuilder.new()
	var update_context: Dictionary = update_builder.build_context(textures, "kohaku")
	_expect(str(update_context.get("selected_character_type", "")) == "blacksmith", "sprite context should normalize Kohaku alias to Blacksmith")
	_expect(bool(update_context.get("player_has_sprite", false)), "Blacksmith walk sheets should enable player sprite")
	_expect(bool(update_context.get("player_has_idle_sprite", false)), "Blacksmith idle sheet should enable idle sprite")
	_expect(int(update_context.get("player_sprite_frame_count", 0)) == 8, "Blacksmith run sheets should use 8 runtime frames")
	_expect_close(float(update_context.get("player_sprite_animation_speed", 0.0)), 0.050, "Blacksmith run sheets should keep 0.050 cadence")
	_expect(bool(update_context.get("player_has_dash_sheet", false)), "Blacksmith should expose dedicated dash sheets")
	_expect(int(update_context.get("player_dash_frame_count", 0)) == 8, "Blacksmith dash sheets should use 8 runtime frames")
	_expect(int(update_context.get("player_idle_frame_count", 0)) == 8, "Blacksmith idle sheet should use 8 frames")
	_expect_close(float(update_context.get("player_idle_animation_speed", 0.0)), 0.15, "Blacksmith idle sheet should keep 0.15 cadence")
	_expect(bool(update_context.get("player_has_attack_sheet", false)), "Blacksmith should expose dedicated ball-contact attack sheets")
	_expect(int(update_context.get("player_hit_frame_count", 0)) == 16, "Blacksmith attack sheets should use 16 hit frames")
	_expect(bool(update_context.get("player_hit_linear_frames", false)), "Blacksmith attack sheets should use linear authored frames")

	var draw_builder := BattleDrawActorContext.new()
	var actor_context: Dictionary = draw_builder.build({
		"selected_character_type": "blacksmith",
		"textures": textures,
	}, {})
	_expect(str(actor_context.get("selected_character_type", "")) == "blacksmith", "draw context should keep Blacksmith selected")
	_expect(actor_context.get("player_sprite_texture", null) == idle_texture, "draw context should use Blacksmith idle as base sprite texture")
	_expect(actor_context.get("player_idle_sprite_texture", null) == idle_texture, "draw context should use Blacksmith idle sheet for idle")
	_expect(actor_context.get("player_walk_left_texture", null) == walk_left_texture, "draw context should use Blacksmith left-walk sheet")
	_expect(actor_context.get("player_walk_right_texture", null) == walk_right_texture, "draw context should use Blacksmith right-walk sheet")
	_expect(actor_context.get("player_dash_left_texture", null) == dash_left_texture, "draw context should expose Blacksmith left-dash sheet")
	_expect(actor_context.get("player_dash_right_texture", null) == dash_right_texture, "draw context should expose Blacksmith right-dash sheet")
	_expect(actor_context.get("player_attack_left_sheet", null) == attack_left_texture, "draw context should expose Blacksmith left shield-bash attack sheet")
	_expect(actor_context.get("player_attack_right_sheet", null) == attack_right_texture, "draw context should expose Blacksmith right hammer-smash attack sheet")
	_expect(actor_context.get("blacksmith_thor_shield_deploy_sheet", null) == thor_shield_deploy_texture, "draw context should expose Blacksmith Thor Shield deploy sheet")
	_expect(bool(actor_context.get("has_blacksmith_thor_shield_deploy_sheet", false)), "draw context should mark the Thor Shield deploy sheet available")
	_expect(actor_context.get("blacksmith_thor_shield_stretch_texture", null) == thor_shield_stretch_texture, "draw context should expose the imagegen Thor Shield stretch prop")
	_expect(bool(actor_context.get("has_blacksmith_thor_shield_stretch_texture", false)), "draw context should mark the imagegen Thor Shield stretch prop available")
	_expect(int(actor_context.get("player_idle_frame_count", 0)) == 8, "draw context should expose 8 Blacksmith idle frames")
	_expect(int(actor_context.get("player_idle_grid_cols", 0)) == 4, "draw context should expose 4 Blacksmith idle columns")
	_expect(int(actor_context.get("player_idle_grid_rows", 0)) == 2, "draw context should expose 2 Blacksmith idle rows")
	_expect(float(actor_context.get("player_idle_cell_width", 0.0)) == 160.0, "Blacksmith idle cell width should be 160")
	_expect(float(actor_context.get("player_idle_cell_height", 0.0)) == 160.0, "Blacksmith idle cell height should be 160")
	_expect(int(actor_context.get("player_directional_walk_frame_count", 0)) == 8, "draw context should expose 8 Blacksmith run frames")
	_expect(int(actor_context.get("player_directional_walk_grid_cols", 0)) == 4, "draw context should expose 4 Blacksmith walk columns")
	_expect(bool(actor_context.get("has_player_directional_dash_sheet", false)), "draw context should expose dedicated Blacksmith dash sheets")
	_expect(int(actor_context.get("player_directional_dash_frame_count", 0)) == 8, "draw context should expose 8 Blacksmith dash frames")
	_expect(int(actor_context.get("player_directional_dash_grid_cols", 0)) == 4, "draw context should expose 4 Blacksmith dash columns")
	_expect(actor_context.get("player_idle_draw_size", Vector2.ZERO) == BLACKSMITH_DRAW_SIZE, "Blacksmith idle draw size should be reduced by 20%")
	_expect(actor_context.get("player_directional_walk_draw_size", Vector2.ZERO) == BLACKSMITH_DRAW_SIZE, "Blacksmith walk draw size should be reduced by 20%")
	_expect(actor_context.get("player_directional_dash_draw_size", Vector2.ZERO) == BLACKSMITH_DRAW_SIZE, "Blacksmith dash draw size should match the reduced SD scale")
	_expect(actor_context.get("player_directional_attack_draw_size", Vector2.ZERO) == BLACKSMITH_DRAW_SIZE, "Blacksmith attack draw size should match the reduced SD scale")
	_expect(actor_context.get("blacksmith_thor_shield_deploy_draw_size", Vector2.ZERO) == BLACKSMITH_DRAW_SIZE, "Blacksmith Thor Shield deploy draw size should match the reduced SD scale")

	var shield_open_context: Dictionary = draw_builder.build({
		"selected_character_type": "blacksmith",
		"textures": textures,
		"blacksmith_umbrella_open": true,
		"blacksmith_umbrella_open_ratio": 1.0,
	}, {})
	var shield_mid_context: Dictionary = draw_builder.build({
		"selected_character_type": "blacksmith",
		"textures": textures,
		"blacksmith_umbrella_open": true,
		"blacksmith_umbrella_open_ratio": 0.50,
	}, {})
	var shield_close_context: Dictionary = draw_builder.build({
		"selected_character_type": "blacksmith",
		"textures": textures,
		"blacksmith_umbrella_open": true,
		"blacksmith_umbrella_retracting": true,
		"blacksmith_umbrella_anim_timer": 0.0,
	}, {})
	_expect(bool(shield_open_context.get("blacksmith_thor_shield_deploy_active", false)), "open Thor Shield should activate the integrated deploy sprite")
	_expect(int(shield_open_context.get("blacksmith_thor_shield_deploy_frame", -1)) == 15, "open Thor Shield should hold the final integrated deploy frame")
	_expect(int(shield_mid_context.get("blacksmith_thor_shield_deploy_frame", -1)) == 8, "mid Thor Shield open ratio should select the middle integrated deploy frame")
	_expect(int(shield_close_context.get("blacksmith_thor_shield_deploy_frame", -1)) == 0, "fully retracted Thor Shield should select the folded integrated deploy frame")

	var live_draw_builder := BattleDrawContext.new()
	var live_owner := FakeOwner.new(textures)
	var live_registry := FakeRegistry.new({
		"blacksmith_thor_shield_state": FakeThorShieldState.new({
			"blacksmith_umbrella_open": true,
			"blacksmith_umbrella_open_ratio": 1.0,
			"blacksmith_thor_shield_open_ratio": 1.0,
			"blacksmith_umbrella_visual_state": "open",
		}),
	})
	var live_scene_context: Dictionary = live_draw_builder.build_scene_context(live_owner, Vector2.ZERO, live_registry)
	var live_actor_context: Dictionary = live_draw_builder.build_actor_context(live_scene_context, {})
	_expect(bool(live_scene_context.get("blacksmith_umbrella_open", false)), "live scene draw context should carry Blacksmith Thor Shield state snapshot")
	_expect(float(live_scene_context.get("blacksmith_umbrella_open_ratio", 0.0)) == 1.0, "live scene draw context should carry Blacksmith Thor Shield state ratio")
	_expect(bool(live_actor_context.get("blacksmith_thor_shield_deploy_active", false)), "live actor draw context should activate the AutoSprite Thor Shield deploy sheet from the state module")
	_expect(int(live_actor_context.get("blacksmith_thor_shield_deploy_frame", -1)) == 15, "live actor draw context should map state-open Thor Shield to the final deploy frame")

	var result_actor_context: Dictionary = draw_builder.build({
		"selected_character_type": "kohaku",
		"textures": result_textures,
		"current_stage": 1,
	}, {"scoreboard_state": FakeScoreboardState.new("player", 0.40)})
	_expect(bool(result_actor_context.get("player_victory_active", false)), "Blacksmith player victory should activate during player-win result state")
	_expect(result_actor_context.get("player_victory_sheet", null) == victory_texture, "draw context should expose the Blacksmith victory sheet")
	_expect(int(result_actor_context.get("player_victory_frame_count", 0)) == 49, "Blacksmith victory sheet should use 49 authored result frames")
	_expect(int(result_actor_context.get("player_victory_grid_cols", 0)) == 7, "Blacksmith victory sheet should use a 7-column result grid")
	_expect(result_actor_context.get("player_victory_draw_size", Vector2.ZERO) == BLACKSMITH_DRAW_SIZE, "Blacksmith victory draw size should match the reduced SD scale")

	var defeat_actor_context: Dictionary = draw_builder.build({
		"selected_character_type": "kohaku",
		"textures": result_textures,
		"current_stage": 1,
	}, {"scoreboard_state": FakeScoreboardState.new("boss", 0.40)})
	_expect(bool(defeat_actor_context.get("player_defeat_active", false)), "Blacksmith player defeat should activate during boss-win result state")
	_expect(defeat_actor_context.get("player_defeat_sheet", null) == defeat_texture, "draw context should expose the Blacksmith defeat sheet")
	_expect(int(defeat_actor_context.get("player_defeat_frame_count", 0)) == 49, "Blacksmith defeat sheet should use 49 authored result frames")
	_expect(int(defeat_actor_context.get("player_defeat_grid_cols", 0)) == 7, "Blacksmith defeat sheet should use a 7-column result grid")
	_expect(defeat_actor_context.get("player_defeat_draw_size", Vector2.ZERO) == BLACKSMITH_DRAW_SIZE, "Blacksmith defeat draw size should match the reduced SD scale")

	var owner_snapshot := BallUpdateOwnerSnapshot.new()
	var owner_context: Dictionary = owner_snapshot.build(FakeOwner.new(textures))
	_expect(bool(owner_context.get("player_has_hit_sprite", false)), "Blacksmith attack sheets should allow ball-contact hit animation to trigger")

	var renderer := Stage1PlayerSpriteRenderer.new()
	var left_hit_context: Dictionary = draw_builder.build({
		"selected_character_type": "blacksmith",
		"textures": textures,
	}, {"animation_state": FakeAnimationState.new(true, -1)})
	var right_hit_context: Dictionary = draw_builder.build({
		"selected_character_type": "blacksmith",
		"textures": textures,
	}, {"animation_state": FakeAnimationState.new(true, 1)})
	var left_dash_context: Dictionary = draw_builder.build({
		"selected_character_type": "blacksmith",
		"textures": textures,
		"dash_snapshot": {"active": true, "direction": -1.0},
	}, {})
	var right_dash_context: Dictionary = draw_builder.build({
		"selected_character_type": "blacksmith",
		"textures": textures,
		"dash_snapshot": {"active": true, "direction": 1.0},
	}, {})
	_expect(int(left_hit_context.get("player_hit_frame_count", 0)) == 16, "left-hit draw context should expose 16 Blacksmith hit frames")
	_expect(int(left_hit_context.get("player_directional_attack_grid_rows", 0)) == 4, "left-hit draw context should use a 4x4 attack grid")
	_expect(renderer.call("_get_player_directional_attack_texture", left_hit_context) == attack_left_texture, "left-of-center ball contact should select the shield-bash attack sheet")
	_expect(renderer.call("_get_player_directional_attack_texture", right_hit_context) == attack_right_texture, "right-of-center ball contact should select the hammer-smash attack sheet")
	_expect(renderer.call("_get_player_directional_dash_texture", left_dash_context) == dash_left_texture, "left dash should select the Blacksmith shield-side dash sheet")
	_expect(renderer.call("_get_player_directional_dash_texture", right_dash_context) == dash_right_texture, "right dash should select the Blacksmith hammer-side dash sheet")
	_verify_blacksmith_stun_sheet(textures, renderer)
	_verify_blacksmith_guard_walk(textures, renderer)
	_verify_dash_hold_sequence(renderer, left_dash_context, right_dash_context)
	_expect(renderer.call("_get_blacksmith_thor_shield_deploy_sprite_region", shield_open_context) == Rect2(480.0, 480.0, 160.0, 160.0), "open Thor Shield should sample the final 4x4 deploy cell")
	_expect(renderer.call("_get_blacksmith_thor_shield_deploy_sprite_region", shield_mid_context) == Rect2(0.0, 320.0, 160.0, 160.0), "mid Thor Shield should sample the row-major middle deploy cell")
	_expect(renderer.call("_get_player_defeat_sprite_region", defeat_actor_context.merged({"player_defeat_frame": 48}, true)) == Rect2(960.0, 960.0, 160.0, 160.0), "Blacksmith final defeat frame should sample the last 7x7 result cell")

	if _failures.is_empty():
		print("blacksmith_player_sprite_port_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _is_runtime_sheet(value: Variant) -> bool:
	if not (value is Texture2D):
		return false
	var texture: Texture2D = value
	return texture.get_size() == RUNTIME_SHEET_SIZE


func _is_attack_runtime_sheet(value: Variant) -> bool:
	if not (value is Texture2D):
		return false
	var texture: Texture2D = value
	return texture.get_size() == RUNTIME_ATTACK_SHEET_SIZE


func _is_thor_shield_stretch_texture(value: Variant) -> bool:
	if not (value is Texture2D):
		return false
	var texture: Texture2D = value
	return texture.get_size() == RUNTIME_THOR_SHIELD_STRETCH_SIZE


func _is_result_49_runtime_sheet(value: Variant) -> bool:
	if not (value is Texture2D):
		return false
	var texture: Texture2D = value
	return texture.get_size() == RUNTIME_RESULT_49_SHEET_SIZE


func _expect_close(actual: float, expected: float, message: String) -> void:
	_expect(abs(actual - expected) <= 0.001, message)



# New Byeori dash sheets (2026-09-28) start from the idle stance (frame 0) and hold
# the low lunge on frame 7, so the dash must run the start -> hold contract over the
# first 40% of the dash instead of looping the shared walk clock (player_sprite_frame),
# which would flash the standing frames mid-dash.
func _verify_dash_hold_sequence(renderer: Object, left_dash_context: Dictionary, right_dash_context: Dictionary) -> void:
	var checkpoints := [[0.0, 0], [0.2, 4], [0.36, 7], [0.5, 7], [0.95, 7]]
	for base_context in [left_dash_context, right_dash_context]:
		for checkpoint in checkpoints:
			var progress: float = float(checkpoint[0])
			var context: Dictionary = (base_context as Dictionary).merged({
				"dash_active": true,
				"dash_elapsed_frames": progress * 20.0,
				"dash_timer": (1.0 - progress) * 20.0,
				"player_sprite_frame": 3,
			}, true)
			var frame: int = int(renderer.call("_get_player_directional_dash_frame", context))
			_expect(frame == int(checkpoint[1]), "Blacksmith dash at %.2f progress should show frame %d, got %d (walk clock was 3)" % [progress, int(checkpoint[1]), frame])


func _resource_path_of(texture: Variant) -> String:
	return (texture as Texture2D).resource_path if texture is Texture2D else ""


# Byeori stun (2026-10-04): the sheet is loaded by BattleResources from the promoted file,
# picked by the renderer only while stunned with the Thor Shield down. Its painted stars shrink
# to dots at game size, so the shared star overlay stays on as for every other character.
func _verify_blacksmith_stun_sheet(textures: Dictionary, renderer: Object) -> void:
	var stun_direct: Texture2D = load(STUN_SHEET_PATH)
	_expect(_is_runtime_sheet(stun_direct), "Blacksmith stun sheet should load as 4x2 160px runtime cells")
	var stun_texture: Variant = textures.get("blacksmith_player_stun_sheet", null)
	_expect(_resource_path_of(stun_texture) == STUN_SHEET_PATH, "BattleResources stun sheet should be %s, got %s" % [STUN_SHEET_PATH, _resource_path_of(stun_texture)])
	var builder := BattleDrawActorContext.new()
	var stunned: Dictionary = builder.build({"selected_character_type": "blacksmith", "textures": textures}, {"status_effect_state": FakeStatusEffectState.new(true)})
	_expect(bool(stunned.get("blacksmith_stun_sheet_active", false)), "Stunned Byeori with the shield down should pick her stun sheet")
	_expect(not bool(stunned.get("status_player_stun_stars_suppressed", false)), "The shared stun stars must stay on over Byeori's stun sheet (its painted stars are dots at game size)")
	for step in range(8):
		var sampled: Dictionary = stunned.merged({"player_sprite_sample_msec": 80 * step + 10}, true)
		var resolved: Dictionary = renderer.resolve_current_sprite(sampled, Rect2(Vector2(500.0, 600.0), BLACKSMITH_DRAW_SIZE), false, Vector2(500.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
		_expect(resolved.get("texture", null) == stun_texture, "Stun frame %d should draw the Byeori stun sheet" % step)
		var expected := Rect2(float(step % 4) * 160.0, floorf(float(step) / 4.0) * 160.0, 160.0, 160.0)
		_expect(resolved.get("region", Rect2()) == expected, "Stun loop at %dms should sample cell %d (%s), got %s" % [80 * step + 10, step, str(expected), str(resolved.get("region", null))])
	var guarding: Dictionary = builder.build({
		"selected_character_type": "blacksmith",
		"textures": textures,
		"blacksmith_umbrella_open": true,
		"blacksmith_umbrella_open_ratio": 1.0,
	}, {"status_effect_state": FakeStatusEffectState.new(true)})
	_expect(not bool(guarding.get("blacksmith_stun_sheet_active", true)), "Stunned under a raised Thor Shield should keep the guard pose, not the stun sheet")
	_expect(not bool(guarding.get("status_player_stun_stars_suppressed", false)), "With the guard pose drawn, the shared stun stars must stay on")
	var guard_resolved: Dictionary = renderer.resolve_current_sprite(guarding, Rect2(Vector2(500.0, 600.0), BLACKSMITH_DRAW_SIZE), false, Vector2(500.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
	_expect(guard_resolved.get("texture", null) == textures.get("blacksmith_player_thor_shield_deploy_sheet", null), "Stunned under a raised Thor Shield should draw the deploy sheet")
	var calm: Dictionary = builder.build({"selected_character_type": "blacksmith", "textures": textures}, {"status_effect_state": FakeStatusEffectState.new(false)})
	_expect(not bool(calm.get("blacksmith_stun_sheet_active", true)), "Without stun Byeori must not pick the stun sheet")
	var calm_resolved: Dictionary = renderer.resolve_current_sprite(calm, Rect2(Vector2(500.0, 600.0), BLACKSMITH_DRAW_SIZE), false, Vector2(500.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
	_expect(calm_resolved.get("texture", null) != stun_texture, "Without stun the renderer must not draw the stun sheet")


# Byeori guard walk (2026-10-04): under a fully raised Thor Shield the moving body draws the
# overhead-shield sidestep sheets (4x2, 8 cells) on the walk odometer clock. Standing still keeps
# deploy cell 15, and the raise / fold animation and the swing keep the deploy sheet.
func _verify_blacksmith_guard_walk(textures: Dictionary, renderer: Object) -> void:
	var left_direct: Texture2D = load(GUARD_WALK_LEFT_SHEET_PATH)
	var right_direct: Texture2D = load(GUARD_WALK_RIGHT_SHEET_PATH)
	_expect(_is_runtime_sheet(left_direct), "Blacksmith left guard-walk sheet should load as 4x2 160px runtime cells")
	_expect(_is_runtime_sheet(right_direct), "Blacksmith right guard-walk sheet should load as 4x2 160px runtime cells")
	var left_texture: Variant = textures.get("blacksmith_player_guard_walk_left_sheet", null)
	var right_texture: Variant = textures.get("blacksmith_player_guard_walk_right_sheet", null)
	_expect(_resource_path_of(left_texture) == GUARD_WALK_LEFT_SHEET_PATH, "BattleResources left guard-walk sheet should be %s, got %s" % [GUARD_WALK_LEFT_SHEET_PATH, _resource_path_of(left_texture)])
	_expect(_resource_path_of(right_texture) == GUARD_WALK_RIGHT_SHEET_PATH, "BattleResources right guard-walk sheet should be %s, got %s" % [GUARD_WALK_RIGHT_SHEET_PATH, _resource_path_of(right_texture)])
	var deploy_texture: Variant = textures.get("blacksmith_player_thor_shield_deploy_sheet", null)
	var rect := Rect2(Vector2(500.0, 600.0), BLACKSMITH_DRAW_SIZE)
	var builder := BattleDrawActorContext.new()
	var guard_input := {
		"selected_character_type": "blacksmith",
		"textures": textures,
		"blacksmith_umbrella_open": true,
		"blacksmith_umbrella_open_ratio": 1.0,
		"blacksmith_umbrella_deployed": true,
	}
	var guard: Dictionary = builder.build(guard_input, {})
	_expect(bool(guard.get("blacksmith_guard_walk_ready", false)), "A fully raised Thor Shield should ready the guard-walk sheets")
	for direction in [-1, 1]:
		var side: String = "left" if direction < 0 else "right"
		var expected_texture: Variant = left_texture if direction < 0 else right_texture
		for clock in range(10):
			var moving: Dictionary = guard.merged({"player_walk_direction": direction, "player_sprite_frame": clock}, true)
			var resolved: Dictionary = renderer.resolve_current_sprite(moving, rect, true, Vector2(500.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
			var cell: int = clock % 8
			var expected_region := Rect2(float(cell % 4) * 160.0, floorf(float(cell) / 4.0) * 160.0, 160.0, 160.0)
			_expect(resolved.get("texture", null) == expected_texture, "Guard walk to the %s at walk clock %d should draw the %s guard-walk sheet" % [side, clock, side])
			_expect(resolved.get("region", Rect2()) == expected_region, "Guard walk clock %d should sample cell %d (%s), got %s" % [clock, cell, str(expected_region), str(resolved.get("region", null))])
	var standing: Dictionary = renderer.resolve_current_sprite(guard.merged({"player_walk_direction": 1, "player_sprite_frame": 3}, true), rect, false, Vector2(500.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
	_expect(standing.get("texture", null) == deploy_texture and standing.get("region", Rect2()) == Rect2(480.0, 480.0, 160.0, 160.0), "Standing under the guard should keep deploy cell 15, got %s" % str(standing.get("region", null)))
	var keep_deploy := {
		"raising": {"blacksmith_umbrella_open_ratio": 0.60, "blacksmith_umbrella_deployed": false},
		"folding": {"blacksmith_umbrella_retracting": true, "blacksmith_umbrella_open_ratio": 0.60, "blacksmith_umbrella_deployed": false},
		"swinging": {"blacksmith_umbrella_swing_active": true},
	}
	for label in keep_deploy:
		var phase_context: Dictionary = builder.build(guard_input.merged(keep_deploy[label], true), {})
		_expect(not bool(phase_context.get("blacksmith_guard_walk_ready", true)), "Guard walk must not be ready while %s" % label)
		var phase_resolved: Dictionary = renderer.resolve_current_sprite(phase_context.merged({"player_walk_direction": 1, "player_sprite_frame": 3}, true), rect, true, Vector2(500.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
		_expect(phase_resolved.get("texture", null) == deploy_texture, "Moving while %s should keep the deploy sheet" % label)
	var lowered: Dictionary = builder.build({"selected_character_type": "blacksmith", "textures": textures}, {})
	_expect(not bool(lowered.get("blacksmith_guard_walk_ready", true)), "With the Thor Shield down the guard walk must not be ready")
	var lowered_walk: Dictionary = renderer.resolve_current_sprite(lowered.merged({"player_walk_direction": -1, "player_sprite_frame": 3}, true), rect, true, Vector2(500.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
	_expect(lowered_walk.get("texture", null) == textures.get("blacksmith_player_walk_left_sheet", null), "With the Thor Shield down moving left should draw the normal left-walk sheet")
	# Live route: the real Thor Shield state, raised through update_input, reaches the actor
	# context through the scene-context merge of its blacksmith_umbrella_* snapshot.
	var shield: Object = BlacksmithThorShieldState.new()
	var shield_config := {"paddle_width": 155.0, "paddle_height": 50.0}
	shield.update_input(0.0, {"up_just_pressed": true}, 1000, 0.0, Vector2(500.0, 700.0), shield_config, {})
	var live_builder := BattleDrawContext.new()
	var raising_live: Dictionary = live_builder.build_actor_context(live_builder.build_scene_context(FakeOwner.new(textures), Vector2.ZERO, FakeRegistry.new({"blacksmith_thor_shield_state": shield})), {})
	_expect(bool(raising_live.get("blacksmith_thor_shield_deploy_active", false)), "Fixture: the live raise should activate the deploy sheet")
	_expect(not bool(raising_live.get("blacksmith_guard_walk_ready", true)), "The live raise animation must keep the deploy sheet, not the guard walk")
	shield.update_input(0.80, {}, 1800, 0.0, Vector2(500.0, 700.0), shield_config, {})
	var guard_live: Dictionary = live_builder.build_actor_context(live_builder.build_scene_context(FakeOwner.new(textures), Vector2.ZERO, FakeRegistry.new({"blacksmith_thor_shield_state": shield})), {})
	_expect(bool(guard_live.get("blacksmith_guard_walk_ready", false)), "The live fully raised Thor Shield should ready the guard-walk sheets")


class FakeStatusEffectState extends RefCounted:
	var _stunned: bool

	func _init(stunned: bool) -> void:
		_stunned = stunned

	func get_actor_draw_context() -> Dictionary:
		return {"status_player_stun_active": true} if _stunned else {}

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)


class FakeOwner extends RefCounted:
	var battle_textures: Dictionary
	var selected_character_type := "blacksmith"
	var blacksmith_umbrella_open := false
	var blacksmith_umbrella_anim_timer := 0.0
	var blacksmith_umbrella_retracting := false
	var blacksmith_umbrella_anim_direction := 1
	var blacksmith_umbrella_open_ratio := 0.0
	var blacksmith_thor_shield_open_ratio := 0.0
	var blacksmith_umbrella_raise_amount := 0.0
	var blacksmith_umbrella_shield_open_amount := 0.0
	var blacksmith_umbrella_visual_state := "closed"
	var blacksmith_umbrella_folded := true
	var blacksmith_umbrella_deployed := false
	var blacksmith_umbrella_swing_active := false
	var blacksmith_umbrella_swing_direction := 0
	var blacksmith_umbrella_swing_timer := 0.0
	var blacksmith_umbrella_gauge := 5
	var blacksmith_umbrella_gauge_max := 5
	var blacksmith_umbrella_gauge_gain := 60.0
	var blacksmith_umbrella_damage_flash_timer := 0.0
	var blacksmith_umbrella_hit_pulse_timer := 0.0

	func _init(textures: Dictionary) -> void:
		battle_textures = textures


class FakeRegistry extends RefCounted:
	var instances: Dictionary

	func _init(instance_map: Dictionary = {}) -> void:
		instances = instance_map

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		return value if value is Object else null


class FakeThorShieldState extends RefCounted:
	var snapshot: Dictionary

	func _init(snapshot_value: Dictionary) -> void:
		snapshot = snapshot_value

	func get_snapshot() -> Dictionary:
		return snapshot.duplicate(true)


class FakeAnimationState extends RefCounted:
	var _hit_active: bool
	var _hit_side: int

	func _init(hit_active: bool, hit_side: int) -> void:
		_hit_active = hit_active
		_hit_side = hit_side

	func get_draw_context() -> Dictionary:
		return {
			"player_hit_active": _hit_active,
			"player_hit_timer": 0.18 if _hit_active else 0.0,
			"player_hit_side": _hit_side,
			"player_hit_center": false,
			"player_hit_frame": 4,
		}


class FakeScoreboardState extends RefCounted:
	var _scoring_side: String
	var _timer: float

	func _init(scoring_side: String, timer: float) -> void:
		_scoring_side = scoring_side
		_timer = timer

	func is_active() -> bool:
		return true

	func get_last_scoring_side() -> String:
		return _scoring_side

	func get_player_points() -> int:
		return 1 if _scoring_side == "player" else 0

	func get_boss_points() -> int:
		return 1 if _scoring_side == "boss" else 0

	func get_timer() -> float:
		return _timer
