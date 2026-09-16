extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

func _capture(label: String) -> Image:
	var image := await super._capture(label)
	if label != "rally" or _stage != 1:
		return image
	var registry: Object = _main.get("gameplay_modules")
	var builder: Object = _module("ball_update_context")
	var state: Object = _module("hud_obstacle_hit_state")
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), Policy.get_width(_main), 750.0)
	var context: Dictionary = builder.build_update_context(_main)
	var obstacles: Array = context.hud_obstacles
	var draw_context: Dictionary = _module("battle_draw_context").build_pillar_scene_context(_main, Vector2(_view), layout, 0.35)
	var drawer: Object = _module("stage1_pillar_scene_drawer").hud_scene_drawer
	var card_surface: Dictionary = drawer.build_hud_obstacle_cards(draw_context, registry)
	var card: Rect2 = card_surface.get("tray", Rect2())
	var card_found := false
	for obstacle in obstacles:
		if str(obstacle.id).begins_with("boss_card_"):
			var screen_rect := Rect2(layout.game_offset + obstacle.rect.position * float(layout.render_scale), obstacle.rect.size * float(layout.render_scale))
			var index := int(str(obstacle.id).trim_prefix("boss_card_"))
			_expect(screen_rect.is_equal_approx(card_surface.cards[index].rect), "actual per-card render rect equals bumper")
			card_found = true
	_expect(card_found, "production card bumper exists")
	var rebuilds: int = builder.hud_obstacle_layout.build_count
	for repeat in range(10):
		builder.build_update_context(_main)
	_expect(builder.hud_obstacle_layout.build_count == rebuilds, "production steady layout retains obstacle array")
	var gauge := Vector2(147, 650)
	var resting := gauge + Vector2(55.0 + float(context.ball_size) * 0.5, 0)
	_main.set("ball_pos", resting)
	_main.set("ball_prev", resting)
	_main.set("ball_vel", Vector2.ZERO)
	state.reset()
	var dark := await super._capture("bumper_before")
	_main.set("ball_pos", gauge + Vector2(80, 0))
	_main.set("ball_prev", gauge + Vector2(80, 0))
	_main.set("ball_vel", Vector2(-20, 0))
	_main.set("ball_impact_boost", 1.0)
	_module("battle_scene_ball_update_driver").update_ball(_main, registry, 1.0 / 60.0)
	# 큰 구슬 접촉은 즉시 반사가 아니라 눌림(dwell)이 공을 소유한다(PW-5 이후): 접촉 프레임엔 공이 멈추고
	# 확정 반사 속도는 dwell 이 보관했다가 방출 프레임에 싣는다.
	var bumper_dwell: Object = _module("hud_bumper_dwell_state")
	var parked: bool = bumper_dwell != null and bool(bumper_dwell.is_active()) and _main.get("ball_vel") == Vector2.ZERO
	var reflected_x: float = float(bumper_dwell.get_exit_velocity().x) if bumper_dwell != null and bumper_dwell.has_method("get_exit_velocity") else float(_main.get("ball_vel").x)
	_expect(parked and reflected_x > 0.0 and state.last_hit_msec.has("player_gauge"), "production driver parks the ball in the dwell with a rightward exit and registers the bumper hit")
	_main.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var lit: Image = root.get_texture().get_image()
	var path := _output.path_join("%s_%s_stage1_%dx%d_bumper_hit.png" % [_tag, _variant, _view.x, _view.y])
	_expect(lit.save_png(ProjectSettings.globalize_path(path)) == OK, "save bumper framebuffer")
	var center: Vector2 = layout.game_offset + gauge * float(layout.render_scale)
	var radius := 56.5 * float(layout.render_scale)
	var brighter := 0
	var samples := 0
	for y in range(int(center.y - radius - 4), int(center.y + radius + 5)):
		for x in range(int(center.x - radius - 4), int(center.x + radius + 5)):
			if absf(Vector2(x, y).distance_to(center) - radius) > 2.0 * float(layout.render_scale):
				continue
			samples += 1
			var before := dark.get_pixel(x, y)
			var after := lit.get_pixel(x, y)
			if (after.r + after.g + after.b) - (before.r + before.g + before.b) > 0.12:
				brighter += 1
	_expect(brighter > 80, "real bumper pulse pixels brighter than unhit background")
	print("PW2_B_PIXEL view=", _view, " brighter=", brighter, " samples=", samples,
		" pulse=", state.brightness("player_gauge", Time.get_ticks_msec()), " streak=", state.consecutive_hits,
		" obstacles=", obstacles.size(), " builds=", rebuilds, " card=", card, " path=", path)
	state.reset()
	_main.set("ball_pos", Vector2(Policy.get_width(_main) - 50, 375))
	_main.set("ball_prev", _main.get("ball_pos"))
	_main.set("ball_vel", Vector2.ZERO)
	# Release module/texture-bearing dictionaries before the parent tears down Main.
	context.clear()
	draw_context.clear()
	obstacles = []
	registry = null
	builder = null
	drawer = null
	state = null
	return await super._capture("rally")
