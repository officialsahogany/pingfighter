extends SceneTree

# expect-zero-object-leaks

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const Stage3BossSkillState := preload("res://scripts/stages/stage3/stage3_boss_skill_state.gd")
const Stage3CurseChestState := preload("res://scripts/stages/stage3/stage3_curse_chest_state.gd")
const Stage3MenheraBossActorRenderer := preload("res://scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_throw_window_projection()
	_verify_facade_trigger_projection()
	_verify_renderer_selection_priority()
	_verify_asset_contract()
	if _failures.is_empty():
		print("stage3_curse_chest_throw_sprite_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_throw_window_projection() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 39101
	var owner: Object = Stage3CurseChestState.new(rng)
	owner.activate({})
	var projection: Dictionary = owner.get_actor_draw_context(false)
	_expect(bool(projection.get("stage3_curse_chest_throw_anim_active", false)), "Curse Chest activation should begin Yeonmyo's throw motion")
	_expect(is_zero_approx(float(projection.get("stage3_curse_chest_throw_anim_progress", -1.0))), "throw motion should begin on frame zero")

	owner.update(0.3, _runtime_context(), {})
	projection = owner.get_actor_draw_context(false)
	_expect(str(owner.get("curse_phase")) == "windup", "throw motion midpoint should remain in the authored wind-up")
	_expect(is_equal_approx(float(projection.get("stage3_curse_chest_throw_anim_progress", 0.0)), 0.5), "throw motion should reach half progress at 0.3 seconds")

	owner.update(0.2, _runtime_context(), {})
	projection = owner.get_actor_draw_context(false)
	_expect(str(owner.get("curse_phase")) == "throwing", "0.5-second wind-up expiry should release the chest projectile")
	_expect(bool(projection.get("stage3_curse_chest_throw_anim_active", false)), "boss follow-through should remain active when the projectile starts")
	_expect(is_equal_approx(float(projection.get("stage3_curse_chest_throw_anim_progress", 0.0)), 5.0 / 6.0), "projectile release should align near the seventh sprite frame")

	owner.update(0.05, _runtime_context(), {})
	projection = owner.get_actor_draw_context(false)
	_expect(bool(projection.get("stage3_curse_chest_throw_anim_active", false)), "empty-paw follow-through should remain visible before 0.6 seconds")

	owner.update(0.051, _runtime_context(), {})
	projection = owner.get_actor_draw_context(false)
	_expect(not bool(projection.get("stage3_curse_chest_throw_anim_active", true)), "throw motion should finish immediately after 0.6 seconds")
	_expect(is_zero_approx(float(projection.get("stage3_curse_chest_throw_anim_progress", -1.0))), "finished throw projection should return neutral progress")

	owner.reset_effects()
	projection = owner.get_actor_draw_context(false)
	_expect(not bool(projection.get("stage3_curse_chest_throw_anim_active", true)), "round-effect reset should cancel the throw motion")


func _verify_facade_trigger_projection() -> void:
	var host: Object = Stage3BossSkillState.new()
	host.set("psycho_cooldown", 10.0)
	host.set("tears_cooldown", 10.0)
	host.set("curse_cooldown", 0.0)
	host.update(1.0 / 60.0, _runtime_context(), {})
	var projection: Dictionary = host.get_actor_draw_context(false)
	_expect(bool(projection.get("stage3_curse_chest_throw_anim_active", false)), "live Stage 3 scheduler activation should project the 0.6-second throw")
	var pose: Dictionary = Stage3MenheraBossActorRenderer.new()._select_pose(projection)
	_expect(str(pose.get("key", "")) == "curse_chest_throw", "live Curse Chest actor context should immediately select the skill-specific sheet")


func _verify_renderer_selection_priority() -> void:
	var renderer: Object = Stage3MenheraBossActorRenderer.new()
	var throw_context := {
		"stage3_curse_chest_throw_anim_active": true,
		"stage3_curse_chest_throw_anim_progress": 0.0,
	}
	var pose: Dictionary = renderer._select_pose(throw_context)
	_expect(str(pose.get("key", "")) == "curse_chest_throw" and int(pose.get("frame", -1)) == 0, "throw should select its first frame")

	throw_context["stage3_curse_chest_throw_anim_progress"] = 0.499
	pose = renderer._select_pose(throw_context)
	_expect(int(pose.get("frame", -1)) == Stage3MenheraBossActorRenderer.CURSE_CHEST_THROW_SWING_CELL - 1, "the wind-up should hold the chest until half progress")

	throw_context["stage3_curse_chest_throw_anim_progress"] = 0.5
	pose = renderer._select_pose(throw_context)
	_expect(int(pose.get("frame", -1)) == Stage3MenheraBossActorRenderer.CURSE_CHEST_THROW_SWING_CELL, "0.3-second throw progress should start the swing")

	throw_context["stage3_curse_chest_throw_anim_progress"] = 5.0 / 6.0
	pose = renderer._select_pose(throw_context)
	_expect(int(pose.get("frame", -1)) == Stage3MenheraBossActorRenderer.CURSE_CHEST_THROW_RELEASE_CELL, "projectile release should select the first empty-paw cell")

	throw_context["stage3_curse_chest_throw_anim_progress"] = 0.999
	pose = renderer._select_pose(throw_context)
	var last_cell: int = (Stage3MenheraBossActorRenderer.MOTION_GRIDS["curse_chest_throw"] as Vector3i).z - 1
	_expect(int(pose.get("frame", -1)) == last_cell, "throw progress should reach the last follow-through cell")

	throw_context["stage3_tear_shower_cast_active"] = true
	throw_context["boss_hit_active"] = true
	pose = renderer._select_pose(throw_context)
	_expect(str(pose.get("key", "")) == "curse_chest_throw", "active Curse Chest should outrank Tear Shower and ordinary boss-hit sheets")

	throw_context["boss_dash_active"] = true
	throw_context["boss_dash_direction"] = 1
	pose = renderer._select_pose(throw_context)
	_expect(str(pose.get("key", "")) == "dash_right", "dash should retain priority over the skill-specific throw sheet")

	throw_context["active_item_boss_stun_active"] = true
	pose = renderer._select_pose(throw_context)
	_expect(str(pose.get("key", "")) == "stun", "a stunned boss should show the dizzy stun over the throw")


func _verify_asset_contract() -> void:
	_expect(is_equal_approx(Stage3CurseChestState.THROW_ANIMATION_SEC, 0.6), "Curse Chest throw window should remain exactly 0.6 seconds")
	var texture: Texture2D = ProjectResourceLoader.load_texture(Stage3MenheraBossActorRenderer.CURSE_CHEST_THROW_TEXTURE_PATH)
	_expect(texture != null, "Curse Chest AutoSprite sheet should load through the production resource path")
	var grid: Vector3i = Stage3MenheraBossActorRenderer.MOTION_GRIDS["curse_chest_throw"]
	if texture != null:
		_expect(texture.get_size() == Vector2(grid.x, grid.y) * 320.0, "Curse Chest sheet should be its declared grid of 320px camera cells")

	var renderer: Object = Stage3MenheraBossActorRenderer.new()
	renderer.prewarm_assets()
	var status: Dictionary = renderer.get_asset_status()
	_expect(bool(status.get("curse_chest_throw", false)), "boss renderer should prewarm the Curse Chest throw sheet")
	_expect(int(status.get("curse_chest_throw_frame_count", 0)) == 33, "Curse Chest throw sheet should expose its 33 high-frame cells")
	_expect(Stage3MenheraBossActorRenderer.CURSE_CHEST_THROW_SWING_CELL > 0 and Stage3MenheraBossActorRenderer.CURSE_CHEST_THROW_SWING_CELL < Stage3MenheraBossActorRenderer.CURSE_CHEST_THROW_RELEASE_CELL and Stage3MenheraBossActorRenderer.CURSE_CHEST_THROW_RELEASE_CELL < grid.z, "Curse Chest wind-up, throw and follow-through should each keep cells")
	# One camera, one scale, one feet anchor: the throw cells are the same camera
	# cell as the walk and draw at the walk body scale.
	if texture != null:
		var walk_texture: Texture2D = ProjectResourceLoader.load_texture(Stage3MenheraBossActorRenderer.WALK_RIGHT_TEXTURE_PATH)
		_expect(renderer._get_cell_rect(texture, "curse_chest_throw", 0).size == renderer._get_cell_rect(walk_texture, "walk_right", 0).size, "Curse Chest throw should slice the same camera cell as the walk")
	var geometry: Dictionary = renderer.get_debug_frame_geometry()
	_expect(geometry.get("cell_draw_size", Vector2.ZERO) == Vector2(Stage3MenheraBossActorRenderer.CELL_DRAW_SIZE, Stage3MenheraBossActorRenderer.CELL_DRAW_SIZE), "Curse Chest throw should retain Yeonmyo's walk-sheet body scale")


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
