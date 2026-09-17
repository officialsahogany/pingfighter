extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("PW9 Vulkan capture requires a real window")
		quit(2)
		return
	_expect(RenderingServer.get_rendering_device() != null, "Vulkan device")
	_full_bleed = true
	_view = Vector2i(1920, 1080)
	_output = "res://.godot/pw9_stage2/captures"
	_stage = 2
	_variant = "cheongringwi"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = int(arg.trim_prefix("--stage="))
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--variant="):
			_variant = arg.trim_prefix("--variant=")
		elif arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--output="):
			_output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output))
	AudioServer.set_bus_mute(0, true)
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(_stage, "dalji", false, _variant)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_geometry()
	_main = MainScene.instantiate()
	root.add_child(_main)
	current_scene = _main
	var ready := false
	for frame in range(7200):
		_geometry()
		await process_frame
		var warm: Object = _module("battle_boot_warmup_controller")
		if warm != null and warm.is_finished():
			ready = true
			break
		if frame % 600 == 0:
			print("PW9_PREWARM stage=", _stage, " frame=", frame)
	_expect(ready, "production prewarm")
	if not ready:
		await _finish()
		return
	_main.set_process(false)
	_main.set_physics_process(false)
	var texture_paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
	var loader := preload("res://scripts/resources/project_resource_loader.gd")
	for path: String in [texture_paths.GAUGE_ORB_FRAME_TEXTURE_PATH, texture_paths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH, texture_paths.ACTIVE_ITEM_TRAY_FRAME_TEXTURE_PATH, texture_paths.TOP_BAR_CHROME_TEXTURE_PATH, preload("res://scripts/stages/common/boss_skill_card_tray_drawer.gd").PATH]:
		var hud_texture: Texture2D = loader.get_cached_texture(path)
		_expect(hud_texture is CompressedTexture2D, "production boot prewarms reference HUD: " + path)
		if hud_texture != null:
			_expect(hud_texture.get_image().is_compressed(), "reference HUD remains VRAM compressed: " + path)
	for key in ["penguin_logo_intro", "stage_landing_intro", "stage_ball_spawn_intro"]:
		var intro: Object = _module(key)
		if intro != null:
			if intro.has_method("reset"):
				intro.reset()
			intro.set("active", false)
	var flow: Object = _module("battle_scene_flow_controller")
	flow.set("_battle_initialized", true)
	flow.set("_stage_landing_intro_started", true)
	flow.set("_ball_spawn_intro_started", true)
	var tower: Object = _module("tower_ascent_flow_owner")
	tower.set("_map_overlay_active", false)
	tower.set("_map_overlay_closing", false)
	tower.set("_active", false)
	tower.set("_phase", 0)
	_expect(str(_main.get("stage_boss_variant")) == _variant, "requested production variant")
	var width := Policy.get_width(_main)
	_expect(int(_main.get("current_stage")) == _stage and width == 1334.0, "requested stage and wide production owner")
	_module("round_flow_state").prepare_serve_after_intro()
	_module("battle_scene_ball_update_driver").reset_ball(_main, _main.get("gameplay_modules"))
	_main.set("ball_pos", Vector2(width * 0.5, 650.0))
	_main.set("ball_prev", _main.get("ball_pos"))
	_main.set("ball_active", false)
	var score: Object = _module("match_score_state")
	score.configure_ember_goal(5, 5)
	_module("scoreboard_state").sync_score_rules(score, null)
	_module("battle_scene_effects_update_driver").update_effects(_main, _main.get("gameplay_modules"), 0.0)
	_expect(float(_main.get("boss_paddle_width")) == (130.0 if _variant == "arachne" else 100.0), "production variant collision width applied")
	_expect(float(_main.get("boss_hitbox_height")) == (52.0 if _variant == "arachne" else 40.0), "production variant collision height applied")
	_set_active_tray_items(3)
	_set_ember_hud_state(7, 7, 3, 3)
	await _capture("serve")
	var hud := _hud_geometry()
	if _stage == 2 and _view == Vector2i(1334, 750):
		await _capture_skill_tray_states()
		await _capture_active_tray_states()
		await _capture_ember_bar_states()
	await _gimmicks()
	if _stage == 2 and _view == Vector2i(1334, 750):
		await _capture_reference_hud_slots()
	if OS.has_environment("PW9_STAGE2_COMPARE_BASELINE"):
		await _mobile_pixel_parity()
	var floor_texture := _get_floor_texture()
	_expect(floor_texture != null, "production floor texture resident; no fallback acceptance")
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var context: Dictionary = _module("ball_update_context").build_update_context(_main)
	_expect(not context.get("hud_obstacles", []).is_empty(), "visible shared HUD collision geometry")
	var receipt := {"stage": _stage, "variant": _variant, "hud": hud, "view": str(_view), "width": width,
		"field": str(Rect2(layout.game_offset, layout.game_size)), "reserved_y": str(Policy.get_layout_margins_y(width)),
		"boss_y": _main.get("boss_pos").y, "player_y": _main.get("player_pos").y,
		"hud_obstacles": context.get("hud_obstacles", []).size(), "renderer": RenderingServer.get_current_rendering_method(),
		"floor_texture_resident": floor_texture != null, "floor_source_size": str(floor_texture.get_size()) if floor_texture != null else "missing"}
	var file := FileAccess.open(_output.path_join("%s_%dx%d_geometry.json" % [_variant, _view.x, _view.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipt, "\t"))
	file.close()
	print("PW9_STAGE2_VULKAN ", JSON.stringify(receipt))
	context.clear()
	floor_texture = null
	flow = null
	tower = null
	await _finish()


func _capture_skill_tray_states() -> void:
	var tray := preload("res://scripts/stages/common/boss_skill_card_tray_drawer.gd")
	var loader := preload("res://scripts/resources/project_resource_loader.gd")
	var texture: Texture2D = tray._texture
	_expect(texture is CompressedTexture2D and texture == loader.get_cached_texture(tray.PATH), "shared skill tray uses the production boot import")
	var before := _hud_geometry()
	var bounds: Array = before.tray_rect
	var rail := Rect2i(int(bounds[0]), int(bounds[1]) + 25, 6, int(bounds[3]) - 50)
	var painted: Image = await _capture("skill_tray_painted")
	tray._texture = null
	var absent: Image = await _capture("skill_tray_absent")
	_expect(tray._texture == null, "skill tray draw does not sync-load missing art")
	var without_art := _hud_geometry()
	_expect(before.cards == without_art.cards and before.tray_rect == without_art.tray_rect, "missing chrome preserves cards and obstacle bounds")
	_expect(_tray_gold_pixels(painted, rail) > _tray_gold_pixels(absent, rail) + 15, "skill tray gold rails disappear on the missing-art reverse leg")
	tray._texture = texture
	var restored: Image = await _capture("skill_tray_restored")
	_expect(_tray_gold_pixels(restored, rail) > _tray_gold_pixels(absent, rail) + 15, "skill tray rails return after restoring the same prewarmed texture")
	print("PAINTED_SKILL_TRAY reverse_missing=PASS restored=PASS cards=", before.cards, " bounds=", bounds)


func _set_ember_hud_state(player_current: int, player_max: int, boss_current: int, boss_max: int) -> void:
	var run: Object = _module("tower_ascent_run_state")
	if not run.has_started():
		run.begin("painted-ember-hud-qa", {"gold": 679, "muhon": 4})
	run.ember_current = player_current
	run.ember_max = player_max
	run.ember_intro_seen = true
	var score: Object = _module("match_score_state")
	score.configure_ember_goal(player_current, boss_max)
	score.player_score = boss_max - boss_current
	var ember: Object = _module("ember_run_life_state")
	ember.begin_battle(run, score)
	ember.battle_started_msec = 0
	ember.sync()
	_module("scoreboard_state").sync_score_rules(score, ember)


func _capture_ember_bar_states() -> void:
	var mini: Object = _module("scoreboard_renderer").top_mini_renderer
	_expect(mini.last_ember_row_draw_count > 0, "production ember row draws live flames over the painted band")
	_expect(mini.last_cloud_draw_count > 0, "production painted clouds occupy empty rail space")
	_set_ember_hud_state(2, 7, 1, 3)
	await _capture("ember_partial")
	_set_ember_hud_state(12, 12, 12, 12)
	await _capture("ember_twelve")
	_set_ember_hud_state(0, 12, 0, 12)
	await _capture("ember_empty")
	_set_ember_hud_state(7, 7, 3, 3)
	await _capture("ember_restored")
	_expect(mini.last_cloud_draw_count > 0, "clouds return after maximum-capacity shrink")


func _set_active_tray_items(count: int) -> void:
	var catalog := preload("res://scripts/items/active_item_catalog.gd").new()
	var items: Array = []
	var names := ["gauge_charge", "ammo_box", "gauge_charge"]
	var state: Object = _module("active_item_hud_state")
	for index in range(count):
		var item: Dictionary = catalog.build_item_by_name(names[index % names.size()])
		_expect(not item.is_empty(), "active tray uses registered item icons")
		items.append(item)
		state.get_slot_status(index, item, Time.get_ticks_msec() - 500, 5000)
	_main.set("active_item_slots", items)
	state.set_selected_index(0)


func _capture_active_tray_states() -> void:
	var registry: Object = _main.get("gameplay_modules")
	var builder: Object = _module("active_item_hud_layout")
	var layout: Dictionary = builder.build_layout(Vector2(_view), Vector2.ZERO, Vector2(1334, 750), 1334, 3, 3)
	var interaction: Object = _module("active_item_hud_interaction")
	var mouse := InputEventMouseMotion.new()
	mouse.position = layout.slot_rects[1].get_center()
	interaction.handle_input(mouse, _main, registry, Callable(_main, "_get_module"), true)
	_expect(interaction.get_hovered_slot_index() == 1, "live hover resolves inside the unchanged second slot")
	await _capture("active_tray_hover")
	mouse.position = Vector2(600, 300)
	interaction.handle_input(mouse, _main, registry, Callable(_main, "_get_module"), true)
	var items: Array = (_main.get("active_item_slots") as Array).duplicate(true)
	items[0]["last_use_msec"] = _module("active_item_runtime").get_active_item_cooldown_time_msec(Time.get_ticks_msec()) - 1000
	_main.set("active_item_slots", items)
	var status: Dictionary = _module("active_item_hud_state").get_slot_status(0, items[0], Time.get_ticks_msec(), 5000, registry, _module("runtime_perk_state"))
	_expect(float(status.cooldown_remaining_ratio) > 0.0, "live cooldown remains visible over the new tray")
	await _capture("active_tray_cooldown")
	_set_active_tray_items(8)
	await _capture("active_tray_eight")
	_set_active_tray_items(0)
	await _capture("active_tray_empty")
	_set_active_tray_items(3)
	var restored: Image = await _capture("active_tray_three_restored")
	var loader := preload("res://scripts/resources/project_resource_loader.gd")
	var path: String = preload("res://scripts/resources/battle_core_texture_paths.gd").ACTIVE_ITEM_TRAY_FRAME_TEXTURE_PATH
	loader.evict_cached_texture(path)
	var fallback: Image = await _capture("active_tray_fallback")
	_expect(loader.get_cached_texture(path) == null, "missing-art draw must not trigger lazy disk loading")
	var strip := Rect2i(1246, 340, 5, 95)
	_expect(_tray_gold_pixels(restored, strip) > _tray_gold_pixels(fallback, strip) + 30, "reference gold rails disappear on the missing-cache reverse leg")
	loader.load_imported_texture(path)
	await _capture("active_tray_final")


func _tray_gold_pixels(shot: Image, rect: Rect2i) -> int:
	var count := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var color := shot.get_pixel(x, y)
			if color.r > 0.45 and color.g > 0.25 and color.r > color.g * 1.08 and color.b < color.g * 0.7:
				count += 1
	return count


func _capture_reference_hud_slots() -> void:
	var config: Object = _module("smasher_skill_config")
	var saved_bonus: int = config.item_skill_slot_bonus
	var saved_gauge: float = _main.get("special_gauge")
	_main.set("special_gauge", 500.0)
	await _capture("hud_full_gauge")
	config.set_item_skill_slot_bonus(1)
	_expect(config.get_max_skill_slots() == 6, "six-slot production owner fixture")
	await _capture("hud_six_slots")
	config.set_item_skill_slot_bonus(saved_bonus)
	_main.set("special_gauge", saved_gauge)
	_expect(config.get_max_skill_slots() == 5, "five-slot reverse leg")
	await _capture("hud_five_slots_restored")


func _get_floor_texture() -> Texture2D:
	match _stage:
		2:
			return _module("stage2_actor_renderer").playfield_renderer.get_floor_texture()
		3:
			return _module("stage3_actor_renderer").playfield_renderer.get_floor_texture()
		4:
			return _module("stage4_actor_renderer").playfield_renderer.center_background
		5:
			return _module("stage5_hongryun_pillar_background").base_texture
		6:
			return _module("stage6_tetriser_pillar_background").base_texture
		7:
			return _module("stage7_akamu_pillar_background").field_texture
	return null


func _hud_geometry() -> Dictionary:
	var width := Policy.get_width(_main)
	var registry: Object = _main.get("gameplay_modules")
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var context: Dictionary = _module("battle_draw_context").build_pillar_scene_context(_main, Vector2(_view), layout, 0.35)
	var drawer: Object = _module("stage2_pillar_scene_drawer").hud_scene_drawer
	drawer.prepare_top_bar_currency(context, registry, layout.game_offset, layout.game_size)
	drawer._sync_boss_card_avoid_rect_for_boss_hud(context, registry, layout.game_offset, layout.game_size)
	context.merge(_module("stage2_boss_skill_state").get_hud_context(_module("stage2_pillar_background"), context), true)
	var cards: Dictionary = _module("stage2_boss_skill_hud_renderer").build_card_layout(context)
	_expect(cards.get("rects", []).size() >= 3, "three visible variant cards")
	var spec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
	var tray: Rect2 = spec.get_tray_rect(cards.get("stack_rect", Rect2()), context)
	var boss := Rect2(layout.game_offset + (_main.get("boss_pos") as Vector2) * float(layout.render_scale), Vector2(float(_main.get("boss_paddle_width")), float(_main.get("boss_hitbox_height"))) * float(layout.render_scale))
	var chrome: Dictionary = _module("scoreboard_renderer").get_top_bar_layout()
	_expect(not chrome.is_empty(), "production top bar present")
	var ui: Dictionary = Pillar.new().build_layout(layout.game_offset, layout.game_size, {"height": 750.0})
	var boss_orb_frame := _boss_orb_visible_frame(ui.boss_dash_rect)
	var obstructions: Array = [chrome.get("board_rect", Rect2()), context.get("top_bar_currency_rect", Rect2())]
	for region: Dictionary in chrome.get("regions", []):
		obstructions.append(region.rect)
	var occlusion := 0.0
	var tray_overlap := 0.0
	var orb_overlap := 0.0
	for rect: Rect2 in obstructions:
		occlusion += _overlap_area(boss, rect)
		tray_overlap += _overlap_area(tray, rect)
		orb_overlap += _overlap_area(boss_orb_frame, rect)
	_expect(occlusion == 0.0 and tray_overlap == 0.0 and orb_overlap == 0.0, "boss, orb frame and card tray clear top chrome")
	_expect(tray.has_area() and Rect2(layout.game_offset, layout.game_size).encloses(tray), "wide tray is inside court")
	return {"boss_rect": _rect_data(boss), "tray_rect": _rect_data(tray), "boss_orb_frame": _rect_data(boss_orb_frame), "boss_occluded_px2": occlusion, "tray_top_overlap_px2": tray_overlap, "orb_top_overlap_px2": orb_overlap, "cards": cards.get("rects", []).size()}


func _gimmicks() -> void:
	var registry: Object = _main.get("gameplay_modules")
	var width := Policy.get_width(_main)
	_module("round_flow_state").begin_serve(Time.get_ticks_msec())
	_main.set("ball_active", true)
	_main.set("ball_pos", Vector2(width * 0.8, 400.0))
	_main.set("ball_vel", Vector2(6.0, -8.0))
	var context: Dictionary = _module("battle_update_context").build_effects_context(_main, registry)
	context["waiting_for_serve"] = false
	context["ball_active"] = true
	var background: Object = _module("stage2_pillar_background")
	var router: Object = _module("stage2_boss_skill_state")
	var deps := {"stage_background": background}
	router.update(0.0, context, deps)
	await _capture("rally")
	match _variant:
		"cheongringwi":
			router.quake_cooldown = 0.0
			router.update(1.0 / 60.0, context, deps)
			background.update(0.6, context, deps)
			_expect(background.rocks.size() > 0, "Cheongringwi live quake rocks")
			await _capture("quake")
		"molewang":
			var mole: Object = router.molewang_state
			mole.tunnel_cooldown = 0.0
			router.update(1.0 / 60.0, context, deps)
			mole.friend_moles_active = true
			mole._update_friend_moles(1.5, context, deps)
			for tick in range(50):
				var result: Dictionary = router.update(1.0 / 60.0, context, deps)
				_module("battle_scene_effects_update_result_applier").apply_effects_result(_main, result)
				context.merge(result, true)
				background.update(1.0 / 60.0, context, deps)
			_expect(mole.tunnel_active and mole.tunnel_phase == "travel", "Molewang live tunnel travels after dig")
			await _capture("tunnel")
		"arachne":
			var arachne: Object = router.arachne_state
			arachne._build_rage_targets(context)
			for index in range(3):
				arachne._spawn_rage_projectile(context, index, deps)
			arachne._update_rage_projectiles(0.7, context, deps)
			for trap: Dictionary in arachne.web_traps:
				trap.expand = 0.0
			_expect(arachne.web_traps.size() == 3, "Arachne live rage webs")
			await _capture("rage_webs")
			var renderer: Object = _module("stage2_actor_renderer").variant_boss_renderer
			var host: Object = renderer._arachne_web_fx_host
			var clip: Dictionary = host.get_debug_status()
			_expect(clip.active_count == 3, "production shader draws all three webs")
			var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
			_expect((clip.fragment_clip_max_px - clip.fragment_clip_min_px).is_equal_approx(layout.game_size), "production web framebuffer clip follows wide field")
			await _web_pixel_probe()


func _web_pixel_probe() -> void:
	# Real ADD shader, measured independently on black so the floor cannot mask bleed.
	var Host := preload("res://scripts/stages/stage2/stage2_arachne_web_fx_host.gd")
	var viewport := SubViewport.new()
	viewport.size = _view
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var host := Host.new()
	viewport.add_child(host)
	host.prewarm_node_pipeline()
	var scale := float(_view.y - 80) / 750.0
	var offset := Vector2((float(_view.x) - 1334.0 * scale) * 0.5, 40.0)
	var context := {"width": 1334.0, "height": 750.0, "render_scale": scale, "game_offset": offset}
	host.sync_state(context, [{"pos": Vector2(1324.0, 700.0), "radius": 50.0}])
	await process_frame

	await RenderingServer.frame_post_draw
	var shot := viewport.get_texture().get_image()
	var inside := 0
	var outside := 0
	var edge := offset.x + 1334.0 * scale
	for y in range(int(offset.y + 650.0 * scale), mini(_view.y, int(offset.y + 750.0 * scale))):
		for x in range(int(edge - 70.0 * scale), mini(_view.x, int(edge + 70.0 * scale))):
			if shot.get_pixel(x, y).a > 0.1 and shot.get_pixel(x, y).get_luminance() > 0.15:
				if float(x) > ceilf(edge):
					outside += 1
				else:
					inside += 1
	_expect(inside > 100 and outside == 0, "wide right-edge web lights inside with zero outside pixels")
	shot.save_png(_output.path_join("web_clip_%dx%d.png" % [_view.x, _view.y]))
	var receipt := {"inside_pixels": inside, "outside_pixels": outside, "clip": host.get_debug_status()}
	var file := FileAccess.open(_output.path_join("web_clip_%dx%d.json" % [_view.x, _view.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipt, "\t"))
	file.close()
	print("PW9_STAGE2_WEB_PIXELS ", JSON.stringify(receipt))
	viewport.queue_free()
	await process_frame


func _mobile_pixel_parity() -> void:
	var fixture := preload("res://tests/support/stage2_mobile_pixel_fixture.gd").new()
	var skill: Object = _module("stage2_boss_skill_state")
	var context: Dictionary = skill.get_hud_context(_module("stage2_pillar_background"), {})
	context.merge({"current_stage": 2, "stage_boss_variant": _variant, "width": 760.0, "height": 750.0,
		"view_size": Vector2(1280.0, 800.0), "game_offset": Vector2(260.0, 25.0), "game_size": Vector2(760.0, 750.0), "render_scale": 1.0,
		"boss_pos": Vector2(315.0 if _variant == "arachne" else 330.0, 25.0), "player_pos": Vector2(302.5, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0), "ball_pos": Vector2(400.0, 420.0), "time_seconds": 4.0,
		"arachne_web_traps": [{"pos": Vector2(690.0, 700.0), "radius": 50.0, "expand": 0.0}]}, true)
	var candidate := fixture.build(self, "res://scripts/stages/stage2/", context)
	var baseline := fixture.build(self, "res://.godot/pw9_stage2/baseline/", context)
	await process_frame

	await RenderingServer.frame_post_draw
	var a := candidate.get_texture().get_image()
	var b := baseline.get_texture().get_image()
	var equal := a.get_data() == b.get_data()
	_expect(equal, "760 baseline floor/card/variant/web framebuffer equality")
	a.save_png(_output.path_join("mobile_%s_candidate.png" % _variant))
	b.save_png(_output.path_join("mobile_%s_baseline.png" % _variant))
	print("PW9_STAGE2_MOBILE_PIXELS variant=", _variant, " equal=", equal, " size=", a.get_size())
	candidate.queue_free()
	baseline.queue_free()
	await process_frame


func _capture(label: String) -> Image:
	var shot: Image = await super._capture(label)
	var waiting := bool(_module("round_flow_state").is_waiting_for_serve())
	var expects_serve_wait := label == "serve" or label.begins_with("active_tray_") or label.begins_with("ember_") or label.begins_with("skill_tray_")
	_expect(waiting == expects_serve_wait, "capture uses actual serve/rally transition: " + label)
	var receipt := {"phase": label, "variant": _variant, "view": [_view.x, _view.y], "ball_active": _main.get("ball_active"), "waiting_for_serve": waiting, "boss_pos": str(_main.get("boss_pos")), "player_pos": str(_main.get("player_pos"))}
	var file := FileAccess.open(_output.path_join("%s_%dx%d_%s_state.json" % [_variant, _view.x, _view.y, label]), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipt, "\t"))
	file.close()
	return shot


func _finish() -> void:
	# Return from the fixture before the production quit owner releases the scene.
	# Calling _exit_tree manually leaves the parent's suspended locals alive and
	# bypasses the current-scene lifetime used by normal game shutdown.
	if _failures.is_empty():
		print("stage2_wide_vulkan_qa: ok Vulkan")
	else:
		for failure: String in _failures:
			push_error(failure)
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if _failures.is_empty() else 1)
