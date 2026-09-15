extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

const Geometry := preload("res://scripts/stages/stage3/stage3_playfield_geometry.gd")
const CardSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
var _mobile_width := false

class ActorMask extends Node2D:
	var renderer: Object
	var context: Dictionary
	func _draw() -> void:
		renderer.draw(self, context, Vector2.ZERO)

func _run() -> void:
	_stage = 3
	_variant = "yeonmyo"
	_full_bleed = true
	_view = Vector2i(1920, 1080)
	_output = "res://.godot/pw9_stage3/captures"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--variant="):
			_variant = arg.trim_prefix("--variant=")
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg == "--mobile-width":
			_mobile_width = true
	_expect(RenderingServer.get_rendering_device() != null, "Vulkan device required")
	AudioServer.set_bus_mute(0, true)
	Flags.debug_set_vertical_slice_enabled(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output))
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(3, "dalji", false, _variant)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_geometry()
	_main = MainScene.instantiate()
	root.add_child(_main)
	create_timer(240.0).timeout.connect(func(): quit(2))
	var ready := false
	for frame in range(7200):
		await process_frame
		var warm: Object = _module("battle_boot_warmup_controller")
		if warm != null and warm.is_finished():
			ready = true
			break
		if frame % 600 == 0:
			print("PW9_STAGE3_PREWARM frame=", frame)
	_expect(ready, "production boot prewarm completed")
	if not ready:
		await _finish()
		return
	_main.set_process(false)
	_main.set_physics_process(false)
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
	tower.set("_active", false)
	tower.set("_phase", 0)
	_expect(str(_main.get("stage_boss_variant")) == _variant, "requested production boss identity")
	_expect(Policy.get_width(_main) == 1334.0, "Stage 3 entry selects wide policy")
	if _mobile_width:
		_main.set("playfield_width", 760.0)
		_main.set("boss_pos", Geometry.boss_origin({"width": 760.0}))
	var width := Policy.get_width(_main)
	var registry: Object = _main.get("gameplay_modules")
	var state: Object = _module("stage3_boss_skill_state")
	_module("battle_scene_match_event_driver")._sync_stage_boss_variant_states(_main, registry)
	var round_state: Object = _module("round_flow_state")
	round_state.prepare_serve_after_intro()
	_main.set("player_pos", Geometry.player_origin({"width": width}))
	_module("battle_scene_ball_update_driver").reset_ball(_main, registry)
	_main.set("ball_active", false)
	await _capture("serve")
	await _log_geometry("serve")
	round_state.begin_serve(0)
	_main.set("ball_active", true)
	_main.set("ball_pos", Vector2(width * 0.76, 520.0))
	_main.set("ball_prev", _main.get("ball_pos"))
	_main.set("ball_vel", Vector2(8.0, -13.0))
	for tick in range(20):
		_module("battle_scene_actor_update_driver").update_boss_ai(_main, registry, 1.0 / 60.0)
		_module("battle_scene_ball_update_driver").update_ball(_main, registry, 1.0 / 60.0)
	var idle := await _capture("rally")
	await _log_geometry("rally")
	var context: Dictionary = _module("battle_update_context").build_effects_context(_main, registry)
	_expect(context.get("width") == width, "production effects context width")
	context["ball_active"] = true
	context["waiting_for_serve"] = false
	state.update(0.0, context, {})
	match _variant:
		"yeonmyo":
			state.get("_tear_shower_state").tears_cooldown = 0.0
			state.get("_curse_chest_state").curse_cooldown = 0.0
			state.force_kuromi_awake()
			state.get("_tail_whip_state").activate(Vector2(width * 0.84, 490.0), 1000, context)
			for tick in range(10):
				state.update(0.05, context, {})
			for tear: Dictionary in state.get("_tear_shower_state").falling_tears:
				tear.y += 480.0
		"teddy_bear":
			state.teddy_bear_state._launch_cotton_bombs(context)
			state.teddy_bear_state.deadly_hug_timer = 3.0
			state.teddy_bear_state._launch_cotton_throw(context)
		"alice":
			state.alice_state.mirror_cooldown = 0.0
			state.update(0.01, context, {})
			state.alice_state._launch_rabbits(context, {})
			for tick in range(30):
				state.update(0.05, context, {})
	var active := await _capture("gimmick")
	var delta := _pixel_delta(idle, active)
	_expect(delta > 0.002, "gimmick visibly changes production framebuffer")
	await _log_geometry("gimmick", delta)
	state.reset()
	await _capture("cleanup")
	await _log_geometry("cleanup")
	# The inherited shutdown retires the registry before draining queued hosts.
	# Do not retain its modules in this suspended coroutine until engine shutdown.
	_module("stage3_actor_renderer").clear_transient_canvas_items()
	context.clear()
	state = null
	round_state = null
	flow = null
	tower = null
	registry = null
	print("PW9_STAGE3_VULKAN variant=", _variant, " size=", _view, " width=", width, " failures=", _failures.size())
	if _failures.is_empty():
		print("stage3_wide_vulkan_qa: ok")
	await _finish()

func _capture(label: String) -> Image:
	# Physics is deliberately paused for each receipt. Snap the previous pose so
	# the framebuffer and geometry JSON describe the same actor position.
	_main.set("boss_pos_prev", _main.get("boss_pos"))
	return await super._capture(label)


func _log_geometry(phase: String, pixel_delta: float = 0.0) -> void:
	var width := Policy.get_width(_main)
	var registry: Object = _main.get("gameplay_modules")
	var layout := Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var context: Dictionary = _module("battle_draw_context").build_pillar_scene_context(_main, Vector2(_view), layout, 0.0)
	var drawer: Object = _module("stage3_pillar_scene_drawer").hud_scene_drawer
	drawer.prepare_top_bar_currency(context, registry, layout.game_offset, layout.game_size)
	drawer._sync_boss_card_avoid_rect_for_boss_hud(context, registry, layout.game_offset, layout.game_size)
	context.merge(_module("stage3_boss_skill_state").get_hud_context(null, context), true)
	var cards: Dictionary = _module("stage3_boss_skill_hud_renderer").build_card_layout(context)
	var tray := CardSpec.get_tray_rect(cards.get("stack_rect", Rect2()), context)
	var field := Rect2(layout.game_offset, layout.game_size)
	var boss_pos: Vector2 = _main.get("boss_pos")
	var boss_size := Vector2(float(_main.get("boss_paddle_width")), float(_main.get("boss_hitbox_height")))
	var boss_rect := Rect2(layout.game_offset + boss_pos * float(layout.render_scale), boss_size * float(layout.render_scale))
	var visual := await _measure_actor_alpha(width)
	var visual_rect := Rect2(layout.game_offset + visual.position * float(layout.render_scale), visual.size * float(layout.render_scale))
	# Conservative full-width band, including the normal scoreboard's 2px stroke.
	# Its production height is max(30, floor(41 * scale)); mobile keeps it outside.
	var band := Rect2(field.position, Vector2(field.size.x, maxf(30.0, floorf(41.0 * float(layout.render_scale))) + 2.0))
	if _mobile_width:
		band = Rect2(0.0, 0.0, _view.x, maxf(0.0, field.position.y - 1.0))
	var top_overlap := band.intersection(visual_rect).get_area() if band.intersects(visual_rect) else 0.0
	_expect(visual.has_area(), "production actor alpha mask is nonempty")
	_expect(top_overlap == 0.0, "top band does not cover rendered boss silhouette")
	_expect(is_equal_approx(boss_pos.y, Policy.get_boss_lane_y(width)), "boss collision lane remains policy-owned")
	_expect(not cards.is_empty(), "visible skill cards on full bleed")
	_expect(cards.get("rects", []).size() == (4 if _variant == "teddy_bear" else 3), "selected variant cards persist through serve/rally/reset")
	if not _mobile_width:
		# 1334:750 differs from 16:9 by less than one framebuffer row.
		_expect(absf(field.position.y) < 0.5, "no whole-pixel vertical margin")
		_expect(field.encloses(tray), "skill tray inside full field")
	var actor: Object = _module("stage3_actor_renderer")
	var fx: Dictionary = {}
	if _variant == "teddy_bear":
		fx = actor.variant_boss_renderer.get("_teddy_skill_fx_host").get_pipeline_status()
		_expect(fx.playfield_clip_size == Vector2(width, 750.0), "teddy clip at capture resolution")
	elif _variant == "alice":
		fx = actor.alice_mirror_presentation.get_modular_fx_status()
	var report := {"variant": _variant, "phase": phase, "resolution": [_view.x, _view.y], "width": width,
		"field": _rect_data(field), "boss": _rect_data(boss_rect), "boss_visual_alpha": _rect_data(visual_rect), "top_band": _rect_data(band), "tray": _rect_data(tray),
		"card_count": cards.get("rects", []).size(), "top_band_boss_overlap_px2": top_overlap,
		"pixel_delta": pixel_delta, "fx": fx, "failures": _failures}
	var file := FileAccess.open(_output.path_join("%s_%s_%dx%d_%s.json" % [_tag, _variant, _view.x, _view.y, phase]), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))


func _measure_actor_alpha(width: float) -> Rect2:
	var actor: Object = _module("stage3_actor_renderer")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(int(width), 750)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var mask := ActorMask.new()
	mask.renderer = actor.variant_boss_renderer if _variant in ["alice", "teddy_bear"] else actor.boss_renderer
	mask.context = _module("stage3_boss_skill_state").get_actor_draw_context(true)
	mask.context.merge({"width": width, "stage_boss_variant": _variant, "boss_pos": _main.get("boss_pos"),
		"boss_paddle_size": Vector2(float(_main.get("boss_paddle_width")), float(_main.get("boss_hitbox_height"))), "boss_soul_snapshot": true}, true)
	viewport.add_child(mask)
	for frame in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var bounds := Rect2(viewport.get_texture().get_image().get_used_rect())
	mask.renderer = null
	viewport.queue_free()
	await process_frame
	return bounds

func _pixel_delta(a: Image, b: Image) -> float:
	if a == null or b == null:
		return 0.0
	var total := 0.0
	var samples := 0
	for y in range(0, a.get_height(), 8):
		for x in range(0, a.get_width(), 8):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			total += absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			samples += 3
	return total / maxf(1.0, samples)
