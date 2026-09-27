extends SceneTree

# expect-zero-object-leaks

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const Stage3BossSkillState := preload("res://scripts/stages/stage3/stage3_boss_skill_state.gd")
const Stage3MenheraBossActorRenderer := preload("res://scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd")
const Stage3TearShowerState := preload("res://scripts/stages/stage3/stage3_tear_shower_state.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_cast_window_projection()
	_verify_facade_trigger_projection()
	_verify_renderer_selection_priority()
	_verify_asset_contract()
	if _failures.is_empty():
		print("stage3_tearfall_cast_sprite_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_cast_window_projection() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 38101
	var owner: Object = Stage3TearShowerState.new(rng)
	owner.activate({}, {})
	var projection: Dictionary = owner.get_actor_draw_context(false)
	_expect(bool(projection.get("stage3_tear_shower_cast_active", false)), "Tear Shower activation should begin the Yeonmyo cast motion")
	_expect(is_zero_approx(float(projection.get("stage3_tear_shower_cast_progress", -1.0))), "cast motion should begin on frame zero")

	owner.update(Stage3TearShowerState.CAST_DURATION_SEC * 0.5, _runtime_context(), {})
	projection = owner.get_actor_draw_context(false)
	_expect(bool(projection.get("stage3_tear_shower_cast_active", false)), "cast motion should remain active at 0.4 seconds")
	_expect(is_equal_approx(float(projection.get("stage3_tear_shower_cast_progress", 0.0)), 0.5), "cast progress should reach one half at 0.4 seconds")

	owner.update(Stage3TearShowerState.CAST_DURATION_SEC * 0.51, _runtime_context(), {})
	projection = owner.get_actor_draw_context(false)
	_expect(not bool(projection.get("stage3_tear_shower_cast_active", true)), "cast motion should finish immediately after the 0.8-second window")
	_expect(is_zero_approx(float(projection.get("stage3_tear_shower_cast_progress", -1.0))), "finished cast projection should return neutral progress")

	owner.reset_effects()
	projection = owner.get_actor_draw_context(false)
	_expect(not bool(projection.get("stage3_tear_shower_cast_active", true)), "round-effect reset should cancel the cast motion")


func _verify_facade_trigger_projection() -> void:
	var host: Object = Stage3BossSkillState.new()
	host.set("psycho_cooldown", 10.0)
	host.set("curse_cooldown", 10.0)
	host.set("tears_cooldown", 0.0)
	host.update(1.0 / 60.0, _runtime_context(), {})
	var projection: Dictionary = host.get_actor_draw_context(false)
	_expect(bool(projection.get("stage3_tear_shower_cast_active", false)), "live Stage 3 scheduler activation should project the 0.8-second cast")
	var pose: Dictionary = Stage3MenheraBossActorRenderer.new()._select_pose(projection)
	_expect(str(pose.get("key", "")) == "tearfall_cast", "live Tear Shower actor context should immediately select the skill-specific sheet")


func _verify_renderer_selection_priority() -> void:
	var renderer: Object = Stage3MenheraBossActorRenderer.new()
	var cast_context := {
		"stage3_tear_shower_cast_active": true,
		"stage3_tear_shower_cast_progress": 0.0,
	}
	var pose: Dictionary = renderer._select_pose(cast_context)
	_expect(str(pose.get("key", "")) == "tearfall_cast" and int(pose.get("frame", -1)) == 0, "cast should select the first Tearfall frame")

	cast_context["stage3_tear_shower_cast_progress"] = 0.5
	pose = renderer._select_pose(cast_context)
	_expect(int(pose.get("frame", -1)) == 20, "0.4-second cast progress should select the middle of the 41 cast cells")

	cast_context["stage3_tear_shower_cast_progress"] = 0.999
	pose = renderer._select_pose(cast_context)
	_expect(int(pose.get("frame", -1)) == 40, "cast progress should reach the last cast cell before returning to locomotion")

	cast_context["boss_hit_active"] = true
	pose = renderer._select_pose(cast_context)
	_expect(str(pose.get("key", "")) == "tearfall_cast", "Tearfall cast should outrank the ordinary boss-hit attack sheet")

	cast_context["boss_dash_active"] = true
	cast_context["boss_dash_direction"] = 1
	pose = renderer._select_pose(cast_context)
	_expect(str(pose.get("key", "")) == "dash_right", "dash should retain priority over a skill-specific cast sheet")


func _verify_asset_contract() -> void:
	_expect(is_equal_approx(Stage3TearShowerState.CAST_DURATION_SEC, 0.8), "Tearfall cast window should remain exactly 0.8 seconds")
	var texture: Texture2D = ProjectResourceLoader.load_texture(Stage3MenheraBossActorRenderer.TEARFALL_CAST_TEXTURE_PATH)
	_expect(texture != null, "Tearfall AutoSprite sheet should load through the production resource path")
	var grid: Vector3i = Stage3MenheraBossActorRenderer.MOTION_GRIDS["tearfall_cast"]
	if texture != null:
		_expect(texture.get_size() == Vector2(grid.x, grid.y) * 320.0, "Tearfall sheet should be its declared grid of 320px camera cells")

	var renderer: Object = Stage3MenheraBossActorRenderer.new()
	renderer.prewarm_assets()
	var status: Dictionary = renderer.get_asset_status()
	_expect(bool(status.get("tearfall_cast", false)), "boss renderer should prewarm the Tearfall cast sheet")
	_expect(int(status.get("tearfall_cast_frame_count", 0)) == 41, "Tearfall cast sheet should expose its 41 high-frame cells")
	# One camera, one scale, one feet anchor: the cast cells are the same camera
	# cell as the walk and draw at the walk body scale.
	if texture != null:
		var walk_texture: Texture2D = ProjectResourceLoader.load_texture(Stage3MenheraBossActorRenderer.WALK_RIGHT_TEXTURE_PATH)
		_expect(renderer._get_cell_rect(texture, "tearfall_cast", 0).size == renderer._get_cell_rect(walk_texture, "walk_right", 0).size, "Tearfall cast should slice the same camera cell as the walk")
	var geometry: Dictionary = renderer.get_debug_frame_geometry()
	_expect(geometry.get("cell_draw_size", Vector2.ZERO) == Vector2(Stage3MenheraBossActorRenderer.CELL_DRAW_SIZE, Stage3MenheraBossActorRenderer.CELL_DRAW_SIZE), "Tearfall cast should retain Yeonmyo's walk-sheet body scale")


func _runtime_context() -> Dictionary:
	return {
		"current_stage": 3,
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(380.0, 360.0),
		"ball_vel": Vector2(2.0, -8.0),
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"player_pos": Vector2(300.0, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"dash_snapshot": {"active": false},
		"player_score": 0,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
