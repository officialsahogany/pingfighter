extends SceneTree

const GameplayStageModuleCatalog := preload("res://scripts/resources/gameplay_stage_module_catalog.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const StageRuntimeRouter := preload("res://scripts/stages/stage_runtime_router.gd")
const Stage5HongryunState := preload("res://scripts/stages/stage5/stage5_hongryun_state.gd")
const Stage5HongryunPillarBackground := preload("res://scripts/stages/stage5/stage5_hongryun_pillar_background.gd")
const Stage5HongryunPillarBackgroundPayloadFactory := preload("res://scripts/stages/stage5/stage5_hongryun_pillar_background_payload_factory.gd")
const Stage5HongryunPillarSceneDrawer := preload("res://scripts/stages/stage5/stage5_hongryun_pillar_scene_drawer.gd")
const Stage5HongryunPlayfieldRenderer := preload("res://scripts/stages/stage5/stage5_hongryun_playfield_renderer.gd")
const Stage5HongryunBossActorRenderer := preload("res://scripts/stages/stage5/stage5_hongryun_boss_actor_renderer.gd")
const Stage5HongryunActorRenderer := preload("res://scripts/stages/stage5/stage5_hongryun_actor_renderer.gd")
const Stage5HongryunBossSkillHudRenderer := preload("res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd")
const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")

var _failures: Array[String] = []


class FakeSkillHud:
	var prewarm_count := 0

	func prewarm_assets() -> void:
		prewarm_count += 1


class FakeRegistry:
	var skill_hud := FakeSkillHud.new()
	var fallback := RefCounted.new()

	func get_instance(key: String) -> Object:
		match key:
			"stage5_hongryun_boss_skill_hud_renderer":
				return skill_hud
			"stage1_fallback_pillar_renderer":
				return fallback
		return null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_router_and_catalog()
	_verify_background_contract()
	_verify_renderer_asset_status()
	_verify_stage5_high_refresh_lod_contract()
	_verify_state_actor_draw_contract()
	await _verify_stage5_boss_texture_prewarm()
	await _cleanup_after_checks()

	if _failures.is_empty():
		print("stage5_hongryun_visual_shell_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_router_and_catalog() -> void:
	var router := StageRuntimeRouter.new()
	_expect(str(router.get_module_key(5, "actor_renderer")) == "stage5_hongryun_actor_renderer", "Stage 5 should route to Hongryun actor renderer")
	_expect(str(router.get_module_key(5, "boss_actor_renderer")) == "stage5_hongryun_boss_actor_renderer", "Stage 5 should expose Hongryun boss actor role")
	_expect(str(router.get_module_key(5, "pillar_scene_drawer")) == "stage5_hongryun_pillar_scene_drawer", "Stage 5 should route to Hongryun pillar scene drawer")
	_expect(str(router.get_module_key(5, "stage_background")) == "stage5_hongryun_pillar_background", "Stage 5 should route to Hongryun background")
	_expect(str(router.get_module_key(5, "playfield_renderer")) == "stage5_hongryun_playfield_renderer", "Stage 5 should expose Hongryun playfield role")
	_expect(str(router.get_module_key(5, "boss_skill_hud_renderer")) == "stage5_hongryun_boss_skill_hud_renderer", "Stage 5 should keep Hongryun skill HUD route")

	var catalog := GameplayStageModuleCatalog.new()
	for key in [
		"stage5_hongryun_actor_renderer",
		"stage5_hongryun_playfield_renderer",
		"stage5_hongryun_boss_actor_renderer",
		"stage5_hongryun_pillar_background",
		"stage5_hongryun_pillar_background_payload_factory",
		"stage5_hongryun_pillar_scene_drawer",
		"stage5_hongryun_boss_skill_hud_renderer",
	]:
		var spec: Dictionary = catalog.get_spec(str(key))
		_expect(str(spec.get("path", "")) != "", "Stage 5 visual shell catalog should register %s" % str(key))


func _verify_background_contract() -> void:
	var background := Stage5HongryunPillarBackground.new()
	background.prewarm_assets()
	var initial_status: Dictionary = background.get_debug_snapshot()
	_expect(bool(initial_status.get("base_texture_loaded", false)), "Hongryun background base texture should load")
	_expect(bool(initial_status.get("inferno_texture_loaded", false)), "Hongryun inferno background texture should load")
	_expect(background.has_method("trigger_spiral_burst"), "Hongryun background should expose spiral burst hook")
	_expect(background.has_method("set_inferno_mode"), "Hongryun background should expose inferno mode hook")
	_expect(background.has_method("add_fire_impact"), "Hongryun background should expose fire impact hook")
	_expect(Stage5HongryunPillarBackground.SPIRAL_BURST_ARM_COUNT_SEVERE_LOD <= 2, "Hongryun background severe LOD should reduce spiral burst arms")
	_expect(Stage5HongryunPillarBackground.SPIRAL_BURST_PRIMARY_SEGMENTS_SEVERE_LOD <= 14, "Hongryun background severe LOD should reduce spiral arc segments")
	_expect(Stage5HongryunPillarBackground.FIRE_IMPACT_OUTER_SEGMENTS_SEVERE_LOD <= 20, "Hongryun background severe LOD should reduce fire impact arc segments")
	_expect(Stage5HongryunPillarBackground.VIGNETTE_STEPS_SEVERE_LOD <= 3, "Hongryun background severe LOD should reduce vignette passes")
	var payload_burst: Dictionary = Stage5HongryunPillarBackgroundPayloadFactory.build_spiral_burst(2, 1.5, Stage5HongryunPillarBackground.SPIRAL_BURST_LIFETIME_SEC, true)
	_expect(float(payload_burst.get("age", -1.0)) == 0.0, "spiral burst payload should start at zero age")
	_expect(float(payload_burst.get("life", 0.0)) == Stage5HongryunPillarBackground.SPIRAL_BURST_LIFETIME_SEC, "spiral burst payload should preserve configured lifetime")
	_expect(float(payload_burst.get("intensity", 0.0)) == 1.6, "inferno spiral burst payload should keep boosted intensity")
	_expect(is_equal_approx(float(payload_burst.get("phase", 0.0)), 2.0 * 0.73 + 1.5), "spiral burst payload should derive phase from queue position and time")
	var payload_impact: Dictionary = Stage5HongryunPillarBackgroundPayloadFactory.build_fire_impact(Vector2(300.0, 420.0), Stage5HongryunPillarBackground.FIRE_IMPACT_LIFETIME_SEC)
	_expect(payload_impact.get("pos", null) == Vector2(300.0, 420.0), "fire impact payload should preserve position")
	_expect(float(payload_impact.get("age", -1.0)) == 0.0, "fire impact payload should start at zero age")
	_expect(float(payload_impact.get("life", 0.0)) == Stage5HongryunPillarBackground.FIRE_IMPACT_LIFETIME_SEC, "fire impact payload should preserve configured lifetime")
	_expect(float(payload_impact.get("scale", 0.0)) == 1.0, "fire impact payload should default to scale one")

	background.trigger_spiral_burst(true)
	background.add_fire_impact(300.0, 420.0)
	background.set_inferno_mode(true)
	background.update(0.2)
	var active_status: Dictionary = background.get_debug_snapshot()
	_expect(bool(active_status.get("inferno_mode_active", false)), "inferno mode should persist until explicitly disabled")
	_expect(float(active_status.get("inferno_blend", 0.0)) > 0.0, "inferno blend should advance while active")
	_expect(int(active_status.get("spiral_burst_count", 0)) == 1, "spiral burst should be queued")
	_expect(int(active_status.get("fire_impact_count", 0)) == 1, "fire impact should be queued")
	background.reset()
	var reset_status: Dictionary = background.get_debug_snapshot()
	_expect(not bool(reset_status.get("inferno_mode_active", true)), "background reset should clear inferno mode")
	_expect(int(reset_status.get("spiral_burst_count", -1)) == 0, "background reset should clear bursts")
	_expect(int(reset_status.get("fire_impact_count", -1)) == 0, "background reset should clear impacts")
	var background_source := FileAccess.get_file_as_string("res://scripts/stages/stage5/stage5_hongryun_pillar_background.gd")
	_expect(background_source.find("Stage5HongryunPillarBackgroundPayloadFactory.build_spiral_burst") >= 0, "Hongryun background should delegate spiral burst payloads")
	_expect(background_source.find("Stage5HongryunPillarBackgroundPayloadFactory.build_fire_impact") >= 0, "Hongryun background should delegate fire impact payloads")


func _verify_renderer_asset_status() -> void:
	var registry := FakeRegistry.new()
	var pillar := Stage5HongryunPillarSceneDrawer.new()
	pillar.prewarm_assets(Callable(registry, "get_instance"), "smasher")
	var pillar_status: Dictionary = pillar.get_asset_status()
	_expect(bool(pillar_status.get("vase_lantern", false)), "pillar scene should load vase/lantern art")
	_expect(bool(pillar_status.get("snake_pot", false)), "pillar scene should load snake pot art")
	_expect(bool(pillar_status.get("cyber_snake", false)), "pillar scene should load cyber snake sheet")
	_expect(registry.skill_hud.prewarm_count == 1, "pillar scene prewarm should warm Hongryun skill HUD")

	var playfield := Stage5HongryunPlayfieldRenderer.new()
	playfield.prewarm_assets()
	var playfield_status: Dictionary = playfield.get_imagegen_asset_status()
	_expect(bool(playfield_status.get("stage5_fireball_atlas", false)), "playfield should load fireball atlas")
	_expect(str(playfield_status.get("stage5_fireball_atlas_path", "")).ends_with("stage5_hongryun_fireball_sheet_autosprite_v1.png"), "playfield should prefer AutoSprite fireball sheet")
	_expect(bool(playfield_status.get("stage5_center_border_texture", false)), "playfield should load the imagegen Hongryun center border")
	_expect(bool(playfield_status.get("stage5_center_border_draw_enabled", false)), "playfield should draw the imagegen Hongryun center border")
	_expect(str(playfield_status.get("stage5_center_border_path", "")).ends_with("stage5_hongryun_center_border_imagegen_v1.png"), "playfield should use the accepted Hongryun center border PNG")
	_expect(float(playfield_status.get("stage5_center_border_fallback_stroke", 99.0)) <= 2.0, "playfield fallback border should stay thin if the PNG is missing")
	_expect(float(playfield_status.get("stage5_center_border_collision_edge_band_px", 99.0)) <= 13.0, "playfield border should stay in the ball collision edge band")
	_expect(bool(playfield_status.get("stage5_center_border_inner_guides_removed", false)), "playfield border should not draw misleading inner guide lines")
	_verify_stage5_center_border_collision_edge_asset()
	_expect(int(playfield_status.get("trail_render_limit", 0)) <= 30, "playfield trail renderer should cap rendered trail nodes")

	var boss := Stage5HongryunBossActorRenderer.new()
	boss.prewarm_assets()
	var boss_status: Dictionary = boss.get_asset_status()
	_expect(bool(boss_status.get("stage5_hongryun_walk", false)), "boss actor should load walk sheet")
	_expect(bool(boss_status.get("stage5_hongryun_hit", false)), "boss actor should load grounded ball-contact sheet")
	_expect(bool(boss_status.get("stage5_hongryun_attack", false)), "boss actor should load attack sheet")
	_expect(bool(boss_status.get("stage5_hongryun_dash", false)), "boss actor should load dash sheet")
	_expect(bool(boss_status.get("stage5_hongryun_turn", false)), "boss actor should load turn sheet")
	_expect(bool(boss_status.get("stage5_hongryun_dragon_head", false)), "boss actor should load dragon head sheet")
	_expect(bool(boss_status.get("stage5_hongryun_idle", false)), "boss actor should load the frontal idle sheet")
	_expect(bool(boss_status.get("stage5_hongryun_dash_left", false)), "boss actor should load the native left dash sheet")
	_expect(bool(boss_status.get("stage5_hongryun_stun", false)), "boss actor should load the dizzy stun loop")
	_expect(bool(boss_status.get("stage5_hongryun_victory", false)), "boss actor should load the flame-burst victory and its laugh loop")
	_expect(bool(boss_status.get("stage5_hongryun_defeat", false)), "boss actor should load the point-loss fizzle, the match-end slump and the sulk loop")
	_expect(int(boss_status.get("turn_frame_count", 0)) == 16, "boss actor should play the 16-cell high-frame turn twirl")
	_expect(bool(boss_status.get("turn_pose_visible", false)), "boss actor should show the regenerated turn twirl")
	var boss_geometry: Dictionary = boss.get_debug_frame_geometry()
	var walk_source_rect: Rect2 = boss_geometry.get("walk_source_rect", Rect2())
	var hit_source_rect: Rect2 = boss_geometry.get("hit_source_rect", Rect2())
	var walk_draw_size: Vector2 = boss_geometry.get("walk_draw_size", Vector2.ZERO)
	var hit_draw_size: Vector2 = boss_geometry.get("hit_draw_size", Vector2.ZERO)
	_expect(walk_source_rect.size == Vector2(320.0, 320.0), "boss actor should slice one complete 320px frontal walk cell")
	_expect(hit_source_rect.size == Vector2(320.0, 320.0), "boss actor should slice one complete 320px ball-contact cell")
	_expect(walk_draw_size == Vector2(140.0, 140.0), "boss actor should keep the square frontal walk cell undistorted")
	_expect(walk_draw_size.y <= 140.0, "boss actor should keep Hongryun walk draw size below oversized preview height")
	for pose_key in ["idle", "hit", "attack", "dash_right", "dash_left", "turn", "stun", "victory", "victory_loop", "defeat", "defeat_slump", "defeat_loop"]:
		var pose_draw_size: Vector2 = boss_geometry.get("%s_draw_size" % pose_key, Vector2.ZERO)
		var pose_source_rect: Rect2 = boss_geometry.get("%s_source_rect" % pose_key, Rect2())
		_expect(pose_draw_size == walk_draw_size, "%s should share the walk body scale without a sprite size jump" % pose_key)
		_expect(pose_source_rect.size == walk_source_rect.size, "%s should slice the same 512px AutoSprite camera cell" % pose_key)
	_expect(str(boss._select_pose({"boss_hit_active": true, "boss_hit_frame": 4}).get("key", "")) == "hit", "ball contact should use grounded hit pose at the contact apex")
	_expect(str(boss._select_pose({"stage5_hongryun_boss_throwing": true, "stage5_hongryun_boss_throw_progress": 0.5}).get("key", "")) == "attack", "fireball cast should keep the separate airborne attack pose")
	_expect(str(boss._select_pose({"boss_hit_active": true, "stage5_hongryun_boss_throwing": true}).get("key", "")) == "attack", "fireball cast should take priority over a simultaneous contact flag")
	_expect(str(boss._select_pose({}).get("key", "")) == "idle", "a stationary boss should breathe in the idle loop instead of freezing on a walk frame")
	var left_dash: Dictionary = boss._select_pose({"boss_dash_active": true, "boss_dash_direction": -1, "boss_dash_progress": 0.999, "boss_dash_frame": 3})
	_expect(str(left_dash.get("key", "")) == "dash_left" and int(left_dash.get("frame", -1)) == 15, "left dash should use its native sheet and reach the settle cell from dash progress")
	var mid_dash: Dictionary = boss._select_pose({"boss_dash_active": true, "boss_dash_direction": 1, "boss_dash_progress": 0.5, "boss_dash_frame": 2})
	_expect(str(mid_dash.get("key", "")) == "dash_right" and int(mid_dash.get("frame", -1)) == 8, "dash progress should walk through all 16 cells, not the 4-step dash frame")
	_verify_stage5_boss_high_frame_grids(boss)
	_verify_stage5_boss_high_frame_clocks()
	_verify_stage5_boss_turn_twirl()
	_verify_stage5_boss_stun_and_result_poses()

	var actor := Stage5HongryunActorRenderer.new()
	actor.prewarm_assets()
	var actor_status: Dictionary = actor.get_imagegen_asset_status()
	_expect(bool(actor_status.get("stage5_fireball_atlas", false)), "actor wrapper should report playfield assets")
	_expect(bool(actor_status.get("stage5_center_border_texture", false)), "actor wrapper should report the Hongryun center border asset")
	_expect(bool(actor_status.get("stage5_hongryun_walk", false)), "actor wrapper should report boss assets")


func _verify_stage5_boss_turn_twirl() -> void:
	var step := 1.0 / 60.0
	var turner := Stage5HongryunBossActorRenderer.new()
	turner.prewarm_assets()
	turner._update_motion_state(step, 300.0, {})
	for index in range(4):
		turner._update_motion_state(step, 304.0 + float(index) * 4.0, {})
	_expect(str(turner._select_pose({}).get("key", "")) == "walk", "rightward travel should walk without a turn")
	for index in range(8):
		turner._update_motion_state(step, 316.0 - float(index + 1) * 4.0, {})
	_expect(str(turner._select_pose({}).get("key", "")) == "turn", "a held leftward reversal should play the twirl")

	var flicker := Stage5HongryunBossActorRenderer.new()
	flicker.prewarm_assets()
	flicker._update_motion_state(step, 300.0, {})
	flicker._update_motion_state(step, 304.0, {})
	for index in range(3):
		flicker._update_motion_state(step, 300.0 - float(index) * 4.0, {})
	_expect(str(flicker._select_pose({}).get("key", "")) == "walk", "a reversal shorter than the hold should not twirl")

	# The hold would complete on the last dash frame; the reversal must re-face
	# silently instead of starting a twirl that shows once the dash ends.
	var dasher := Stage5HongryunBossActorRenderer.new()
	dasher.prewarm_assets()
	dasher._update_motion_state(step, 300.0, {})
	dasher._update_motion_state(step, 304.0, {})
	for index in range(5):
		dasher._update_motion_state(step, 296.0 - float(index) * 8.0, {"boss_dash_active": true})
	dasher._update_motion_state(step, 256.0, {})
	_expect(str(dasher._select_pose({}).get("key", "")) == "walk", "a reversal hidden by a dash should not leave a late twirl")

	var interrupted := Stage5HongryunBossActorRenderer.new()
	interrupted.prewarm_assets()
	interrupted._update_motion_state(step, 300.0, {})
	interrupted._update_motion_state(step, 304.0, {})
	for index in range(5):
		interrupted._update_motion_state(step, 300.0 - float(index) * 4.0, {})
	_expect(str(interrupted._select_pose({}).get("key", "")) == "turn", "the interrupted leg should start from a real twirl")
	for index in range(2):
		interrupted._update_motion_state(step, 276.0 - float(index) * 8.0, {"boss_dash_active": true})
	interrupted._update_motion_state(step, 256.0, {})
	_expect(str(interrupted._select_pose({}).get("key", "")) == "walk", "a dash should cancel a twirl instead of resuming it afterwards")


func _verify_stage5_boss_stun_and_result_poses() -> void:
	var step := 1.0 / 60.0
	var boss := Stage5HongryunBossActorRenderer.new()
	boss.prewarm_assets()
	var stun := {"active_item_boss_stun_active": true}
	_expect(str(boss._select_pose(stun).get("key", "")) == "stun", "a stunned boss should play the dizzy stun loop")
	_expect(str(boss._select_pose({"boss_electric_stun_active": true}).get("key", "")) == "stun", "an electric stun should play the dizzy loop under its tremble")
	var busy_stun := {"active_item_boss_stun_active": true, "boss_dash_active": true, "stage5_hongryun_boss_throwing": true, "boss_hit_active": true}
	_expect(str(boss._select_pose(busy_stun).get("key", "")) == "stun", "stun should win over dash, fireball cast and ball contact")
	for _tick in range(20):
		boss._update_motion_state(step * 2.0, 300.0, stun)
	var sway := int(boss._select_pose(stun).get("frame", -1))
	_expect(sway == 15, "the stun loop should sway on its own 1.05 s cycle over 25 cells, got cell %d" % sway)
	boss._update_motion_state(step, 300.0, {})
	boss._update_motion_state(step, 300.0, stun)
	_expect(int(boss._select_pose(stun).get("frame", -1)) == 0, "a new stun should restart the sway from its first cell")

	var burst: Dictionary = boss._select_pose({"boss_victory_active": true, "boss_result_elapsed": 0.95})
	_expect(str(burst.get("key", "")) == "victory" and int(burst.get("frame", -1)) == 19, "a won point should play the 30-cell flame burst over the 1.44 s result")
	var gloat: Dictionary = boss._select_pose({"boss_victory_active": true, "boss_result_elapsed": 1.74})
	_expect(str(gloat.get("key", "")) == "victory_loop" and int(gloat.get("frame", -1)) == 7, "after the burst she should keep gloating on the laugh loop")
	_expect(
		Stage5HongryunBossActorRenderer.MATCH_DEFEAT_SLUMP_DELAY_SEC > ScoreboardState.SCOREBOARD_TOTAL_DURATION,
		"a lost point's scoreboard must end before the sit-down slump can start"
	)
	var point_loss: Dictionary = boss._select_pose({"boss_defeat_active": true, "boss_result_elapsed": ScoreboardState.SCOREBOARD_TOTAL_DURATION})
	_expect(str(point_loss.get("key", "")) == "defeat" and int(point_loss.get("frame", -1)) == 21, "a lost point should end on the standing fizzle, never the sit-down")
	var slump_start := Stage5HongryunBossActorRenderer.MATCH_DEFEAT_SLUMP_DELAY_SEC
	var slump: Dictionary = boss._select_pose({"boss_defeat_active": true, "boss_result_elapsed": slump_start + 0.40})
	_expect(str(slump.get("key", "")) == "defeat_slump" and int(slump.get("frame", -1)) == 7, "the match-end loot phase should reach the sit-down slump")
	var sulk: Dictionary = boss._select_pose({"boss_defeat_active": true, "boss_result_elapsed": slump_start + 1.44 + 0.8})
	_expect(str(sulk.get("key", "")) == "defeat_loop" and int(sulk.get("frame", -1)) == 9, "after the slump she should sulk on the loop")
	var all_flags := {"boss_defeat_active": true, "boss_victory_active": true, "active_item_boss_stun_active": true, "boss_result_elapsed": 0.2}
	_expect(str(boss._select_pose(all_flags).get("key", "")) == "defeat", "defeat should win over victory and stun")
	_expect(str(boss._select_pose({"boss_victory_active": true, "active_item_boss_stun_active": true, "boss_result_elapsed": 0.2}).get("key", "")) == "victory", "victory should win over stun")

	# Without a published result clock the renderer's own clock drives the
	# reaction and restarts when the result changes.
	var clocked := Stage5HongryunBossActorRenderer.new()
	clocked.prewarm_assets()
	var point_won := {"boss_victory_active": true}
	for _tick in range(30):
		clocked._update_motion_state(step * 2.0, 300.0, point_won)
	var clocked_pose: Dictionary = clocked._select_pose(point_won)
	_expect(str(clocked_pose.get("key", "")) == "victory" and int(clocked_pose.get("frame", -1)) == 20, "the renderer clock should drive the burst when no result clock is published")
	clocked._update_motion_state(step, 300.0, {"boss_defeat_active": true})
	var restarted: Dictionary = clocked._select_pose({"boss_defeat_active": true})
	_expect(str(restarted.get("key", "")) == "defeat" and int(restarted.get("frame", -1)) == 0, "a new result should restart the renderer clock")

	var dazed := Stage5HongryunBossActorRenderer.new()
	dazed.prewarm_assets()
	dazed._update_motion_state(step, 300.0, {})
	dazed._update_motion_state(step, 304.0, {})
	for index in range(8):
		dazed._update_motion_state(step, 300.0 - float(index) * 4.0, stun)
	dazed._update_motion_state(step, 268.0, {})
	_expect(str(dazed._select_pose({}).get("key", "")) == "walk", "a reversal while stunned should re-face silently instead of leaving a late twirl")


func _verify_stage5_boss_high_frame_grids(boss: Object) -> void:
	# Declared grids must match the imported atlases, and every motion must keep
	# more cells than the old 8-cell sheets.
	var grids: Dictionary = Stage5HongryunBossActorRenderer.MOTION_GRIDS
	for pose_key in Stage5HongryunBossActorRenderer.POSE_KEYS:
		var grid: Vector3i = grids.get(pose_key, Vector3i.ZERO)
		var texture: Texture2D = boss._get_pose_texture(str(pose_key))
		_expect(texture != null, "%s high-frame sheet should load" % pose_key)
		if texture == null:
			continue
		_expect(not (texture is ImageTexture), "%s should hold the imported VRAM-compressed sheet, not a raw PNG ImageTexture (%s)" % [pose_key, texture.get_class()])
		_expect(texture.get_size() == Vector2(grid.x, grid.y) * 320.0, "%s atlas should be its declared %dx%d grid of 320px cells, got %s" % [pose_key, grid.x, grid.y, texture.get_size()])
		_expect(grid.z > 8 and grid.z <= grid.x * grid.y, "%s should declare more than 8 cells inside its grid, got %s" % [pose_key, grid])
		var last_rect: Rect2 = boss._get_cell_rect(texture, str(pose_key), grid.z - 1)
		_expect(last_rect.end.x <= texture.get_size().x and last_rect.end.y <= texture.get_size().y, "%s last cell should stay inside the atlas" % pose_key)


func _verify_stage5_boss_high_frame_clocks() -> void:
	var step := 1.0 / 60.0
	# Walk: its own clock while moving, 24 cells per 0.8 s stride cycle.
	var walker := Stage5HongryunBossActorRenderer.new()
	walker.prewarm_assets()
	walker._update_motion_state(step, 300.0, {})
	for index in range(25):
		walker._update_motion_state(step, 304.0 + float(index) * 4.0, {})
	var stride: Dictionary = walker._select_pose({})
	_expect(str(stride.get("key", "")) == "walk" and int(stride.get("frame", -1)) == 12, "walk should advance 24 cells per 0.8 s stride, got %s" % stride)
	for index in range(12):
		walker._update_motion_state(step, 404.0, {})
	for index in range(2):
		walker._update_motion_state(step, 408.0 + float(index) * 4.0, {})
	var restarted_walk: Dictionary = walker._select_pose({})
	_expect(str(restarted_walk.get("key", "")) == "walk" and int(restarted_walk.get("frame", -1)) <= 1, "a new walk should restart the stride from its first cells, got %s" % restarted_walk)
	# Idle: 23 cells per 1.12 s breath.
	var breather := Stage5HongryunBossActorRenderer.new()
	breather.prewarm_assets()
	for index in range(30):
		breather._update_motion_state(step, 300.0, {})
	var breath: Dictionary = breather._select_pose({})
	_expect(str(breath.get("key", "")) == "idle" and int(breath.get("frame", -1)) == 10, "idle should breathe through 23 cells per 1.12 s, got %s" % breath)
	# Ball contact: a published progress wins; otherwise the shared 8 steps
	# (which may start mid-way) plus this renderer's clock inside each step.
	var striker := Stage5HongryunBossActorRenderer.new()
	striker.prewarm_assets()
	_expect(int(striker._select_pose({"boss_hit_active": true, "boss_hit_progress": 0.5, "boss_hit_frame": 1}).get("frame", -1)) == 8, "a published hit progress should pick the contact cell directly")
	var anticipated := {"boss_hit_active": true, "boss_hit_frame": 4}
	striker._update_motion_state(step, 300.0, anticipated)
	_expect(int(striker._select_pose(anticipated).get("frame", -1)) == 8, "an anticipated strike starting at step 4 should open on its matching cell")
	for index in range(3):
		striker._update_motion_state(step, 300.0, anticipated)
	_expect(int(striker._select_pose(anticipated).get("frame", -1)) == 9, "cells should keep moving inside a 0.075 s contact step")
	var next_step := {"boss_hit_active": true, "boss_hit_frame": 5}
	striker._update_motion_state(step, 300.0, next_step)
	_expect(int(striker._select_pose(next_step).get("frame", -1)) == 10, "a new contact step should restart the in-step clock")


func _grid_suffix(pose_key: String) -> String:
	var grid: Vector3i = Stage5HongryunBossActorRenderer.MOTION_GRIDS.get(pose_key, Vector3i.ZERO)
	return "%dx%d" % [grid.x, grid.y]


func _verify_stage5_center_border_collision_edge_asset() -> void:
	var path := "res://assets/sprites/hud/stage5_hongryun_center_border_imagegen_v1.png"
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	_expect(image != null, "Stage 5 center border PNG should load for collision-edge alpha audit")
	if image == null:
		return
	_expect(image.get_size() == Vector2i(760, 750), "Stage 5 center border PNG should match the 760x750 playfield")
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var inner_clear_margin_px := 28
	var inner_alpha_pixels := 0
	for y in range(inner_clear_margin_px, image.get_height() - inner_clear_margin_px):
		for x in range(inner_clear_margin_px, image.get_width() - inner_clear_margin_px):
			if image.get_pixel(x, y).a > 0.01:
				inner_alpha_pixels += 1
	_expect(inner_alpha_pixels == 0, "Stage 5 center border PNG should leave the inner playfield clear of false wall lines")


func _verify_stage5_high_refresh_lod_contract() -> void:
	var previous_max_fps: int = int(Engine.get("max_fps"))
	Engine.set("max_fps", 144)
	BattleRenderQuality.reset_cache_for_test()
	var context := {"current_stage": 5, "selected_character_type": "smasher"}
	var playfield := Stage5HongryunPlayfieldRenderer.new()
	var pillar := Stage5HongryunPillarSceneDrawer.new()
	var playfield_quality_scale: float = playfield._get_playfield_quality_scale(context)
	var pillar_quality_scale: float = pillar._get_pillar_quality_scale(context)
	var pillar_hud_context: Dictionary = pillar._with_stage5_hud_lod_context(context, pillar_quality_scale)
	var boss_source := FileAccess.get_file_as_string("res://scripts/stages/stage5/stage5_hongryun_boss_actor_renderer.gd")
	var pillar_source := FileAccess.get_file_as_string("res://scripts/stages/stage5/stage5_hongryun_pillar_scene_drawer.gd")
	var boss_hud_source := FileAccess.get_file_as_string("res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd")
	BattleRenderQuality.reset_cache_for_test()
	Engine.set("max_fps", previous_max_fps)

	_expect(playfield_quality_scale < 0.85, "Stage 5 playfield should honor high-refresh render LOD for smasher")
	_expect(pillar_quality_scale < 0.85, "Stage 5 pillar chrome should honor high-refresh render LOD for smasher")
	_expect(
		bool(pillar_hud_context.get("pillar_hud_static_lod", false)),
		"Stage 5 pillar HUD should trim ornamental shared HUD layers during high-refresh render LOD"
	)
	_expect(Stage5HongryunPillarSceneDrawer.INFERNO_PILLAR_TRAIL_RENDER_LIMIT_SEVERE_LOD <= 6, "Stage 5 pillar flourish should cap inferno letterbox wisps under severe LOD")
	_expect(Stage5HongryunBossSkillHudRenderer.EMPTY_ORB_ARC_SEGMENTS_SEVERE_LOD <= 14, "Stage 5 boss skill HUD should reduce dragon orb arc segments under severe LOD")
	_expect(boss_source.find("BattleRenderQuality.effect_scale(context)") >= 0, "Stage 5 boss actor should honor shared render quality LOD")
	_expect(boss_source.find("ViperAirborneLod.effect_scale(context)") < 0, "Stage 5 boss actor should not bypass shared high-refresh LOD")
	_expect(pillar_source.find("_with_stage5_hud_lod_context(context, quality_scale)") >= 0, "Stage 5 pillar draw should route shared HUD through the LOD helper")
	_expect(pillar_source.find("stage5_pillar_hud_static_lod") >= 0, "Stage 5 pillar HUD should expose its static LOD marker")
	_expect(boss_hud_source.find("stage5_hud_quality_scale") >= 0, "Stage 5 boss skill HUD should receive the pillar quality scale")


func _verify_state_actor_draw_contract() -> void:
	var state := Stage5HongryunState.new()
	state.fireball_projectiles = [{
		"pos": Vector2(300.0, 120.0),
		"vel": Vector2(0.0, 15.0),
		"radius": 8.0,
		"age": 3.0,
	}]
	state.fireball_impact_events = [{
		"pos": Vector2(320.0, 420.0),
		"reason": "player",
		"scale": 1.0,
	}]
	state.inferno_active = true
	state.inferno_phase = 2
	state.inferno_trail_elapsed_sec = 1.25
	state.inferno_trail_positions = [Vector2(300.0, 300.0), Vector2(320.0, 340.0)]
	state.boss_throwing_windup_active = true
	state.boss_throwing_windup_timer = 12.0
	var context: Dictionary = state.get_actor_draw_context()
	_expect(context.has("stage5_hongryun_fireballs"), "state actor context should include fireballs")
	_expect(context.has("stage5_hongryun_fireball_impacts"), "state actor context should include impact hints")
	_expect(context.has("stage5_hongryun_inferno_trail"), "state actor context should include inferno trail")
	_expect(context.has("stage5_hongryun_inferno_trail_elapsed_sec"), "state actor context should include inferno trail elapsed time")
	_expect(bool(context.get("stage5_hongryun_boss_throwing", false)), "state actor context should expose boss throwing windup")
	_expect(float(context.get("stage5_hongryun_boss_throw_progress", 0.0)) > 0.0, "state actor context should expose boss throwing progress")


func _verify_stage5_boss_texture_prewarm() -> void:
	var resources := BattleResources.new()
	resources.prewarm_boss_textures({"current_stage": 1})
	var stale_cache: Dictionary = resources.get_resource_cache()
	var stale_walk: Variant = stale_cache.get("boss_sprite_sheet", null)
	var stale_hit: Variant = stale_cache.get("boss_hit_sprite_sheet", null)
	var stale_attack: Variant = stale_cache.get("boss_attack_sheet", null)
	var stale_dash: Variant = stale_cache.get("boss_dash_sheet", null)

	var boss := Stage5HongryunBossActorRenderer.new()
	boss.prewarm_assets()
	var selected_paths: Dictionary = boss.get_debug_selected_texture_paths({
		"boss_sprite_sheet": stale_walk,
		"boss_hit_sprite_sheet": stale_hit,
		"boss_attack_sheet": stale_attack,
		"boss_dash_sheet": stale_dash,
	})
	_expect(str(selected_paths.get("walk", "")) == "res://assets/sprites/stage5/stage5_hongryun_boss_walk_lively_v3_4x6.png", "boss actor should ignore stale shared walk texture context")
	_expect(str(selected_paths.get("hit", "")) == "res://assets/sprites/stage5/stage5_hongryun_boss_hit_lively_v3_3x6.png", "boss actor should ignore stale shared hit texture context")
	_expect(str(selected_paths.get("attack", "")) == "res://assets/sprites/stage5/stage5_hongryun_boss_attack_lively_v3_4x6.png", "boss actor should ignore stale shared attack texture context")
	_expect(str(selected_paths.get("dash", "")) == "res://assets/sprites/stage5/stage5_hongryun_boss_dash_right_lively_v3_4x4.png", "boss actor should ignore stale shared dash texture context")
	_expect(str(selected_paths.get("dash_left", "")) == "res://assets/sprites/stage5/stage5_hongryun_boss_dash_left_lively_v3_4x4.png", "boss actor should keep its own left dash sheet")
	_expect(str(selected_paths.get("idle", "")) == "res://assets/sprites/stage5/stage5_hongryun_boss_idle_lively_v3_4x6.png", "boss actor should keep its own idle sheet")
	for pose_key in ["stun", "victory", "victory_loop", "defeat", "defeat_slump", "defeat_loop"]:
		var expected_path := "res://assets/sprites/stage5/stage5_hongryun_boss_%s_lively_v3_%s.png" % [pose_key, _grid_suffix(pose_key)]
		_expect(str(selected_paths.get(pose_key, "")) == expected_path, "boss actor should keep its own %s sheet" % pose_key)
	_expect(
		BattleBossSpritePaths.STAGE5_HONGRYUN_BOSS_VICTORY_PATH == "res://assets/sprites/stage5/stage5_hongryun_boss_victory_portal_lively_v3_4x2.png",
		"the defeat-continue silhouette should loop the lively victory laugh at the portal size"
	)

	var transition_resources := BattleResources.new()
	transition_resources.prewarm_boss_textures({"current_stage": 1})
	var done := false
	# Threaded readiness depends on elapsed time, not a fixed number of
	# render frames. The selected resource set can also grow independently.
	var deadline_msec := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline_msec:
		done = transition_resources.prewarm_transition_textures_step({
			"current_stage": 5,
			"selected_character_type": "smasher",
		})
		if done:
			break
		await process_frame
	_expect(done, "Stage 5 transition prewarm should complete; pending=%s" % transition_resources.get_transition_texture_prewarm_debug_label())
	var stage5_cache: Dictionary = transition_resources.get_resource_cache()
	_expect(_texture_path(stage5_cache.get("boss_sprite_sheet", null)) == "res://assets/sprites/stage5/stage5_hongryun_boss_walk_lively_v3_4x6.png", "Stage 5 transition prewarm should replace stale walk sheet")
	_expect(_texture_path(stage5_cache.get("boss_hit_sprite_sheet", null)) == "res://assets/sprites/stage5/stage5_hongryun_boss_hit_lively_v3_3x6.png", "Stage 5 transition prewarm should replace stale hit sheet")
	_expect(_texture_path(stage5_cache.get("boss_attack_sheet", null)) == "res://assets/sprites/stage5/stage5_hongryun_boss_attack_lively_v3_4x6.png", "Stage 5 transition prewarm should replace stale attack sheet")
	_expect(_texture_path(stage5_cache.get("boss_dash_sheet", null)) == "res://assets/sprites/stage5/stage5_hongryun_boss_dash_right_lively_v3_4x4.png", "Stage 5 transition prewarm should replace stale dash sheet")
	_expect(_texture_path(stage5_cache.get("boss_turn_sheet", null)) == "res://assets/sprites/stage5/stage5_hongryun_boss_turn_lively_v3_4x4.png", "Stage 5 transition prewarm should load turn sheet")
	# The loader cache is shared with the boss renderer and the first reader wins, so
	# every Hongryun battle and continue-portal spec must ask for the imported sheet.
	for spec_value in transition_resources._get_stage5_hongryun_boss_texture_specs():
		var spec: Dictionary = spec_value
		_expect(bool(spec.get("prefer_imported", false)), "Stage 5 Hongryun spec %s should read the imported VRAM-compressed sheet" % str(spec.get("keys", [])))
	var result_specs: Variant = transition_resources._get_result_texture_specs("smasher", 5, {"player_defeat_active": true, "boss_victory_active": true})
	var portal_specs := 0
	for spec_value in result_specs if result_specs is Array else []:
		if spec_value is Dictionary and ((spec_value as Dictionary).get("keys", []) as Array).has("boss_victory_sheet"):
			portal_specs += 1
			_expect(bool((spec_value as Dictionary).get("prefer_imported", false)), "Stage 5 continue portal spec should read the imported VRAM-compressed sheet")
	_expect(portal_specs == 1, "Stage 5 result prewarm should expose one continue portal spec, got %d" % portal_specs)
	transition_resources.reset_transition_texture_prewarm()


func _cleanup_after_checks() -> void:
	BattleRenderQuality.reset_cache_for_test()
	ProjectResourceLoader.clear_caches()
	for _idx in range(4):
		await process_frame


func _texture_path(value: Variant) -> String:
	if value is Texture2D:
		return str((value as Texture2D).resource_path)
	return ""


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
