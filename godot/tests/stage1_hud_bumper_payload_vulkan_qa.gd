extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

func _capture(label: String) -> Image:
	_output = "res://.godot/pw3/captures"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output))
	if label != "rally" or _stage != 1:
		return await super._capture(label)
	var registry: Object = _main.get("gameplay_modules")
	var config: Object = _module("smasher_skill_config")
	var skill: Object = _module("smasher_skill_state")
	var hits: Object = _module("hud_obstacle_hit_state")
	var round_state: Object = _module("round_flow_state")
	var boss: Object = _module("boss_ai_state")
	var items: Object = _module("active_item_runtime")
	var anchors := Pillar.get_field_anchors(Policy.get_width(_main), 750, "smasher")
	var layout := Layout.new().build_game_layout(Vector2(_view), Policy.get_width(_main), 750)
	config.equipped_skills = ["drive", "power_smashing", "plasma", "recovery", "shield_kiting"]
	skill.reset_cooldowns()
	for name in config.equipped_skills:
		skill.trigger_cooldown(name, Time.get_ticks_msec(), 30)
	_main.set("special_gauge", 40.0)
	_main.set("ball_vel", Vector2.ZERO)
	hits.reset()
	var before := await super._capture("gauge_before")
	_log_owner("gauge_before")
	_hit_circle("player_gauge", anchors.gauge_center, "boss")
	_expect(float(_main.get("special_gauge")) == float(_main.get("special_gauge_max")), "real owner gauge full")
	_expect(skill.cooldowns.is_empty(), "all five real cooldowns ready")
	_expect(float(_module("ball_effects").get_hit_pulse_event().intensity) == 1.0, "payload pulse strength 1")
	var after := await _capture_now("gauge_after")
	_log_owner("gauge_after")
	var pulse_pixels := _changed_pixels(before, after, Rect2(anchors.gauge_center - Vector2(59, 59), Vector2(118, 118)), layout)
	_expect(pulse_pixels > 100, "gauge full and hit pulse visible pixels")
	var rings := 0
	for center in anchors.skill_orb_centers:
		var changed := _changed_pixels(before, after, Rect2(center - Vector2(25, 25), Vector2(50, 50)), layout)
		_expect(changed > 20, "ready slot has changed pixels")
		if changed > 20:
			rings += 1
	var flow := preload("res://scripts/core/battle_frame_flow_controller.gd").new()
	var frozen: Vector2 = _main.get("ball_pos")
	var stops: Array = []
	for tick in range(3):
		stops.append(flow._process_hitstop(1.0 / 60, {"round_state": round_state}, {}))
	_expect(stops == [true, true, false], "existing hitstop channel stops exactly 2 reference frames")
	_expect(_main.get("ball_pos") == frozen, "hitstop does not move ball")
	print("PW3_HITSTOP frames=", stops, " position=", frozen)

	boss.boss_dash_max_tokens = 2
	boss.boss_dash_tokens = 0
	boss.boss_dash_charge_timer_frames = 123
	hits.reset()
	_main.set("ball_vel", Vector2.ZERO)
	var boss_before := await super._capture("boss_before")
	_log_owner("boss_before")
	_hit_circle("boss_orb", anchors.boss_orb_center, "player")
	_expect(boss.boss_dash_tokens == 2 and boss.boss_dash_charge_timer_frames == 0, "boss real tokens 2/2")
	var boss_after := await _capture_now("boss_after")
	_log_owner("boss_after")
	var boss_pixels := _changed_pixels(boss_before, boss_after, Rect2(anchors.boss_orb_center - Vector2(60, 60), Vector2(120, 120)), layout)
	_expect(boss_pixels > 100, "boss refill visible pixels")
	round_state.cancel_hitstop()

	_main.set("active_item_slots", [items.item_catalog.build_item_by_name("grenade")])
	hits.reset()
	_main.set("ball_vel", Vector2.ZERO)
	await super._capture("item_before")
	_log_owner("item_before")
	var context: Dictionary = _module("ball_update_context").build_update_context(_main)
	var rect := Rect2()
	for obstacle in context.hud_obstacles:
		if obstacle.id == "item_slot_0":
			rect = obstacle.rect
	_expect(rect.has_area(), "real item face available")
	_module("ball_intensity").register_hit("player")
	_main.set("ball_pos", Vector2(rect.position.x - 22, rect.get_center().y))
	_main.set("ball_prev", _main.get("ball_pos"))
	_main.set("ball_vel", Vector2(20, 0))
	_module("battle_scene_ball_update_driver").update_ball(_main, registry, 1.0 / 60)
	_expect(_main.get("active_item_slots").is_empty(), "real item slot consumed")
	_expect(items.throw_controller.get_pending_throws().size() == 1, "real grenade windup started")
	await _capture_now("item_windup")
	_log_owner("item_after")
	for frame in range(90):
		items.throw_controller.update(_main, registry, 1.0 / 60)
		_main.queue_redraw()
		await process_frame
		if not items.throw_controller.get_grenades().is_empty():
			break
	var projectiles: Array = items.throw_controller.get_grenades()
	_expect(projectiles.size() == 1, "real grenade released")
	await super._capture("item_projectile")
	print("PW3_PROJECTILE ", projectiles)
	print("PW3_PIXEL gauge=", pulse_pixels, " ready_rings=", rings, " boss=", boss_pixels,
		" viewport=", _view, " frame_art=optional_null")

	items.reset()
	hits.reset()
	round_state.cancel_hitstop()
	_main.set("ball_pos", Vector2(Policy.get_width(_main) - 50, 375))
	_main.set("ball_prev", _main.get("ball_pos"))
	_main.set("ball_vel", Vector2.ZERO)
	context.clear()
	projectiles = []
	registry = null
	config = null
	skill = null
	hits = null
	round_state = null
	boss = null
	items = null
	flow = null
	return await super._capture("rally")


func _hit_circle(id: String, center: Vector2, hitter: String) -> void:
	_module("ball_intensity").register_hit(hitter)
	_main.set("ball_pos", center + Vector2(80, 0))
	_main.set("ball_prev", _main.get("ball_pos"))
	_main.set("ball_vel", Vector2(-20, 0))
	_main.set("ball_impact_boost", 1.0)
	_module("battle_scene_ball_update_driver").update_ball(_main, _main.get("gameplay_modules"), 1.0 / 60)
	_expect(_module("hud_obstacle_hit_state").last_hit_msec.has(id), "real driver hits " + id)
	_expect(_main.get("ball_vel").x > 0.0, "real driver reflected " + id)


func _capture_now(label: String) -> Image:
	_main.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var path := _output.path_join("%s_%s_%s.png" % [_tag, _view, label])
	_expect(image.save_png(ProjectSettings.globalize_path(path)) == OK, "save immediate capture")
	print("PW3_CAPTURE ", path)
	return image


func _changed_pixels(before: Image, after: Image, field_rect: Rect2, layout: Dictionary) -> int:
	var rect := Rect2(layout.game_offset + field_rect.position * float(layout.render_scale), field_rect.size * float(layout.render_scale))
	var count := 0
	for y in range(maxi(0, int(rect.position.y)), mini(_view.y, int(rect.end.y))):
		for x in range(maxi(0, int(rect.position.x)), mini(_view.x, int(rect.end.x))):
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.18:
				count += 1
	return count


func _log_owner(label: String) -> void:
	print("PW3_OWNER ", label, " ", JSON.stringify({
		"gauge": _main.get("special_gauge"), "gauge_max": _main.get("special_gauge_max"),
		"cooldowns": _module("smasher_skill_state").cooldowns.keys(),
		"boss_tokens": _module("boss_ai_state").boss_dash_tokens,
		"boss_max": _module("boss_ai_state").boss_dash_max_tokens,
		"slots": _main.get("active_item_slots").size(),
		"last_hit_by": _module("ball_intensity").get_last_hit_by(),
		"speed": _main.get("ball_vel").length(),
		"payload": _module("hud_obstacle_hit_state").last_payload}))
