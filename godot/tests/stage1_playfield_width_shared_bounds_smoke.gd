extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Pillar := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")

const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
var _failures: Array[String] = []

func _init() -> void:
	var owner := Fixture.SelectionOwner.new()
	var trampoline := preload("res://scripts/items/active_item_trampoline_runtime.gd").new()
	var egg := preload("res://scripts/lingpet/lingpet_egg_field_state.gd").new()
	var warp := preload("res://scripts/characters/smasher_warp_gate_state.gd").new()
	var portals := preload("res://scripts/items/active_item_field_spawn_portals.gd").new()
	var status_strip := preload("res://scripts/status/player_status_indicator_strip_renderer.gd").new()
	var clone := preload("res://scripts/lingpet/lingpet_soul_clone_skill.gd").new()
	var audio_bus := preload("res://scripts/audio/game_audio_bus_controller.gd").new()
	var bone := preload("res://scripts/lingpet/lingpet_bone_barrier_skill.gd").new()
	var ghost := preload("res://scripts/lingpet/lingpet_ghost_summon_skill.gd").new()
	var angel := preload("res://scripts/hud/angel_blessing_roll_overlay_host.gd").new()
	var timer_layout := preload("res://scripts/hud/horizontal_timer_gauge_stack.gd")
	var holy := preload("res://scripts/items/active_item_holy_barrier_particles.gd").new()
	for width in [Policy.STAGE1_PLAYFIELD_WIDTH, 760.0]:
		owner.set("playfield_width", width)
		owner.set("player_pos", Vector2(width - 100.0, 700.0))
		owner.set("player_paddle_width", 100.0)
		var pad: Dictionary = trampoline.build_spawn_trampoline(owner)
		var pad_rect: Rect2 = pad.rect
		_expect(is_equal_approx(pad_rect.end.x, width), "trampoline reaches current right wall")
		var pos := egg.resolve_spawn_pos(owner)
		_expect(is_equal_approx(pos.x, width - 100.0 - egg.EGG_RADIUS - 18.0), "egg spawn follows right-side player")
		warp.active = false
		warp.get_movement_bounds(0.0, width, 100.0)
		var wrapped: Dictionary = warp.wrap_player_position(Vector2(width + 100.0, 700), Vector2(100, 50), 100.0)
		_expect(is_equal_approx(wrapped.player_pos.x, width - 100.0), "inactive warp clamps to current wall")
		warp.active = true
		var bounds: Dictionary = warp.get_movement_bounds(0.0, width, 100.0)
		_expect(is_equal_approx(bounds.play_right, width + 100.0), "active warp exit beyond current wall")
		_expect(is_equal_approx(status_strip.get_strip_rect(1, {}, width).get_center().x, width * 0.5), "status strip follows current center")
		clone.launch(Vector2(2000.0, 500.0), owner)
		_expect(is_equal_approx(clone._resolve_launch_pos(Vector2(2000.0, 500.0)).x, width - 58.0), "soul clone patrol reaches current field edge")
		_expect(is_zero_approx(audio_bus.get_hit_pan_from_source_x(width * 0.5, width)), "hit audio has a centered image at current field center")
		bone.reset()
		bone.launch(Vector2.ZERO, owner, {"barrier_x": 2000.0})
		var barrier: Dictionary = bone.get_ball_collision_context().lingpet_bone_barrier_barriers[0]
		_expect(is_equal_approx(Rect2(barrier.rect).end.x, width - 10.0), "bone barrier uses current wall")
		ghost.launch(Vector2(2000.0, 375.0), owner)
		_expect(is_equal_approx(Vector2(ghost.get("_launch_origin")).x, width - 20.0), "ghost emergence uses current wall")
		angel.sync_state({"modal_active": true, "modal_elapsed": 1.0}, Vector2(width - 30.0, 700.0), {"render_scale": 2.0, "game_size": Vector2(width, 750.0) * 2.0})
		_expect(Vector2(angel.get("_game_size")) == Vector2(width, 750.0), "omen clip converts screen size to game units")
		_expect(angel.get_debug_status().playfield_clip_active and angel.get_debug_status().draw_bridge_inside_clip, "omen host and bridge resize together")
		_expect(is_equal_approx(Vector2(angel.get("_player_pos")).x, width - 30.0), "omen absorption reaches right-side player")
		var bar_x: float = timer_layout.get_timer_bar_position(0, width).x
		if Policy.is_full_bleed(width):
			# PW-8: 풀블리드에서는 지속 게이지 바가 활주구슬 프레임 왼쪽(≥ 12px 간격)에 앵커된다.
			var dash_x: float = Pillar.get_field_anchors(width, 750.0, "smasher").player_dash_center.x
			_expect(bar_x + timer_layout.TIMER_BAR_SIZE.x <= dash_x - Pillar.PILLAR_ORB_RADIUS_BASE - timer_layout.WIDE_FRAME_GAP and bar_x < width - 166.0, "duration bar sits left of the dash orb frame in full bleed")
		else:
			_expect(is_equal_approx(bar_x, width - 166.0), "duration bar follows current right edge")
		portals.field_width = width
		_expect(is_equal_approx(portals.get_dimension_gate_center().x, width * 0.5), "dimension gate center")
		holy.field_width = width
		var particles: Array[Dictionary] = []
		seed(901)
		for index in range(100):
			holy.spawn_idle_particles(particles)
		var max_x := 0.0
		for particle in particles:
			max_x = maxf(max_x, Vector2(particle.get("position", Vector2.ZERO)).x)
		_expect(max_x > width - 60.0 and max_x <= width, "holy particles cover full barrier")
	angel.free()
	if _failures.is_empty():
		print("stage1_playfield_width_shared_bounds_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
