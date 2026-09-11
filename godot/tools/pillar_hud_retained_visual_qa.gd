extends SceneTree

const Ui := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Host := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const Orbs := preload("res://scripts/hud/pillar_orb_drawer.gd")
const Status := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const Skills := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const SIZE := Vector2i(2020, 1246)
const GAME_SIZE := Vector2(1094.4, 1080.0)
const OFFSET := Vector2(462.8, 83.0)
const N := 60

var failures := 0
var output_dir := ""
var baseline_only := false
var reverse_redraw := false
var probe: Probe


class Probe:
	extends Node2D
	var ui: Object
	var context: Dictionary
	var time := 13.25
	var show_hud := true
	var overlay := false
	var parent_draws := 0
	var last_draw_usec := 0
	func _draw() -> void:
		var started := Time.get_ticks_usec()
		parent_draws += 1
		draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color(0.09, 0.12, 0.15))
		draw_rect(Rect2(OFFSET, GAME_SIZE), Color(0.28, 0.24, 0.18))
		if show_hud:
			ui.draw(self, OFFSET, GAME_SIZE, time, context)
			ui.draw_gold_hud(self, OFFSET, GAME_SIZE, {"height": 750.0, "gold_hud_amount": context.gold_hud_amount, "tower_muhon_hud_visible": true, "tower_muhon_hud_amount": context.tower_muhon_hud_amount})
		if overlay:
			draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color(0.2, 0.1, 0.4, 0.75))
		last_draw_usec = Time.get_ticks_usec() - started


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("D1 pixel seal requires windowed Vulkan")
		quit(1)
		return
	root.size = SIZE
	for arg in OS.get_cmdline_user_args():
		if arg == "--baseline-only":
			baseline_only = true
		if arg == "--reverse-static-redraw":
			reverse_redraw = true
		if arg.begins_with("--output-dir="):
			output_dir = arg.trim_prefix("--output-dir=")
	if output_dir == "":
		output_dir = ProjectSettings.globalize_path("res://.godot/codex_artifacts/d1_pillar")
	DirAccess.make_dir_recursive_absolute(output_dir)
	var ui := Ui.new()
	var orbs := Orbs.new()
	var status := Status.new()
	status.prewarm_caches([79.2])
	while not orbs.prewarm_static_layers_step():
		await process_frame
	var dash_radius: float = status.dash_renderer.get_orb_content_radius(79.2, null, true)
	_prewarm_glass(orbs, dash_radius, Color(1.0, 0.56, 0.50, 1.0))
	_prewarm_glass(orbs, dash_radius, Color(0.86, 0.56, 1.0, 1.0))
	_prewarm_glass(orbs, 79.2 * 1.15, Color(0.50, 0.74, 1.0, 1.0))
	var radius := maxf(10.0, 79.2 * 0.42)
	ui._sensor_static_layer_cache.build_now(ui._sensor_bezel_cache_key(radius, 1.44), ui._build_sensor_bezel_ops(radius, 1.44))
	probe = Probe.new()
	probe.ui = ui
	probe.context = {
		"height": 750.0, "selected_character_type": "smasher", "pillar_drawer": orbs,
		"skill_orb_renderer": Skills.new(), "status_orb_renderer": status,
		"special_gauge": 500.0, "gauge_max": 500.0,
		"skill_config_snapshot": {"max_slots": 5, "equipped_skills": ["drive", "power_smashing", "soul_summon_art"], "skill_costs": {"drive": 150.0, "power_smashing": 300.0, "soul_summon_art": 100.0}, "skill_colors": {"drive": Color.CORNFLOWER_BLUE, "power_smashing": Color.CYAN, "soul_summon_art": Color.GOLD}},
		"skill_duration_pool_fill_ratios": {"soul_summon_art": 0.6},
		"dash_snapshot": {"tokens": 2, "max_tokens": 3, "charge_timer": 150.0, "recharge_frames": 300.0, "available_timer": 1.0},
		"boss_dash_snapshot": {"tokens": 1, "max_tokens": 2, "charge_progress": 0.4, "available_timer": 1.0},
		"sensor_context": {"active": true, "ready": true, "enabled": true, "cooldown_progress": 0.65},
		"gold_hud_amount": 1234, "tower_muhon_hud_amount": 567,
		"gauge_frame_texture": load(Paths.GAUGE_ORB_FRAME_TEXTURE_PATH),
		"gauge_orb_ki_jade_ornament_texture": load(Paths.GAUGE_ORB_KI_JADE_ORNAMENT_TEXTURE_PATH),
		"dash_frame_texture": load(Paths.DASH_TOKEN_FRAME_TEXTURE_PATH),
		"boss_dash_frame_texture": load(Paths.DASH_TOKEN_FRAME_TEXTURE_PATH),
		"dash_orb_state_atlas_texture": load(Paths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH),
		"dash_token_bell_cell_texture": load(Paths.DASH_TOKEN_BELL_CELL_TEXTURE_PATH),
		"cluster_frame_texture": load(Paths.SMASHER_SKILL_CLUSTER_FRAME_TEXTURE_PATH),
		"cluster_frame_slots": 5,
	}
	root.add_child(probe)
	if ui.has_method("prepare_retained_hud"):
		ui.prepare_retained_hud(probe)
	else:
		Host.prepare(probe)
	var host := Host.find_host(probe)
	await _frames(5)
	for case in range(3):
		if case == 1:
			probe.context.special_gauge = 90.0
			probe.context.dash_snapshot.tokens = 0
			probe.context.skill_cooldown_remaining_ratios = {"drive": 0.4}
			probe.context.gold_hud_amount = 4321
			probe.context.tower_muhon_hud_amount = 765
			probe.context.sensor_context.ready = false
		elif case == 2:
			probe.context.special_gauge = 500.0
			probe.context.dash_snapshot.tokens = 3
			probe.context.skill_config_snapshot.equipped_skills = ["soul_summon_art", "drive"]
			probe.context.skill_cooldown_remaining_ratios = {}
			probe.context.duration_fill_active = true
		host.set_immediate(true)
		var before := await _capture("case%d_before" % case)
		if baseline_only:
			continue
		host.set_immediate(false)
		var after := await _capture("case%d_after" % case)
		var changed := _changed(before, after)
		print("D1_PIXEL case=%d changed_pixels=%d" % [case, changed])
		_expect(changed == 0, "exact full-canvas before/after pixels case %d" % case)
	if baseline_only:
		probe.free()
		print("D1_BASELINE_SOURCE_CAPTURE cases=3")
		print("pillar_hud_retained_visual_qa: ok failures=0")
		quit(0)
		return
	var initial: Dictionary = host.get_counts()
	for frame in range(N):
		if reverse_redraw:
			for layer in host.layers:
				if not layer.animated:
					layer.invalidate()
		await _frames(1)
	var settled: Dictionary = host.get_counts()
	var static_draws := int(settled.static_draws) - int(initial.static_draws)
	var dynamic_draws := int(settled.dynamic_draws) - int(initial.dynamic_draws)
	print("D1_REDRAW N=%d static_draws=%d dynamic_draws=%d" % [N, static_draws, dynamic_draws])
	_expect(static_draws == 0 and dynamic_draws > 0, "real engine draws retain static while dynamic is live")
	var reverse_initial: Dictionary = host.get_counts()
	for frame in range(12):
		for layer in host.layers:
			if not layer.animated:
				layer.invalidate()
		await _frames(1)
	var reverse_counts: Dictionary = host.get_counts()
	var reverse_draws := int(reverse_counts.static_draws) - int(reverse_initial.static_draws)
	_expect(reverse_draws > 0, "forced invalidation reverse detects static redraw regression")
	print("D1_REVERSE static_draws=%d frames=12" % reverse_draws)
	probe.context.dash_snapshot.boost_charging_active = true
	await _capture("boost_active_before_hide")
	probe.show_hud = false
	var hidden := await _capture("hidden")
	print("D1_HIDE calls=%d refs=%d pending=%s previous=%s" % [host.hide_count, host.fx_refs.size(), host._hud_submitted, host._had_hud])
	for reference in host.fx_refs:
		var fx: Object = reference.get_ref()
		if fx != null:
			print("D1_HIDE_FX name=%s instance=%d" % [fx.name, fx.get_instance_id()])
	var hidden_changed := 0
	for y in range(SIZE.y):
		for x in range(SIZE.x):
			if (x < 450 or x > 1580) and hidden.get_pixel(x, y) != hidden.get_pixel(10, 10):
				hidden_changed += 1
	_expect(hidden_changed == 0, "modal/loading hide clears pillar HUD and effects")
	probe.show_hud = true
	var restored := await _capture("restored")
	_expect(_changed(restored, hidden) > 0, "production HUD and boost return after hide")
	probe.context.dash_snapshot.boost_charging_active = false
	probe.overlay = true
	host.set_immediate(true)
	var inline_overlay := await _capture("overlay_before")
	host.set_immediate(false)
	host.set_frame_immediate(true)
	var retained_overlay := await _capture("overlay_after")
	var overlay_changed := _changed(inline_overlay, retained_overlay)
	print("D1_OVERLAY changed_pixels=%d" % overlay_changed)
	_expect(overlay_changed == 0, "later parent overlay preserves original HUD ordering")
	probe.overlay = false
	host.set_frame_immediate(false)
	var cost_legs: Array = []
	for arm in ["OFF1", "ON1", "ON2", "OFF2"]:
		host.set_immediate(arm.begins_with("OFF"))
		await _frames(8)
		var samples: Array[int] = []
		for frame in range(120):
			await _frames(1)
			samples.append(probe.last_draw_usec + host.retained_usec)
		var total := 0
		for elapsed in samples:
			total += elapsed
		var sorted := samples.duplicate()
		sorted.sort()
		var row := {"arm": arm, "frames": samples.size(), "mean_us": float(total) / samples.size(), "p95_us": sorted[114], "max_us": sorted.back(), "samples_us": samples}
		cost_legs.append(row)
		print("D1_DIAGNOSTIC_COST arm=%s mean_us=%.2f p95_us=%d max_us=%d" % [arm, row.mean_us, row.p95_us, row.max_us])
	var cost_file := FileAccess.open(output_dir.path_join("diagnostic_cost.json"), FileAccess.WRITE)
	cost_file.store_string(JSON.stringify({"diagnostic_only": true, "live_acceptance": false, "legs": cost_legs}, "\t"))
	cost_file.close()
	probe.free()
	print("pillar_hud_retained_visual_qa: %s failures=%d" % ["ok" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)


func _frames(count: int) -> void:
	for frame in range(count):
		probe.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw


func _prewarm_glass(orbs: Object, radius: float, color: Color) -> void:
	var chrome: Object = orbs.chrome_drawer
	chrome._static_layer_cache.build_now(chrome._glass_cache_key(radius, color), chrome._build_glass_ops(radius, color))


func _capture(label: String) -> Image:
	await _frames(5)
	var picture := root.get_texture().get_image()
	picture.save_png(output_dir.path_join(label + ".png"))
	return picture


func _changed(a: Image, b: Image) -> int:
	var aa := a.get_data()
	var bb := b.get_data()
	var stride := aa.size() / (SIZE.x * SIZE.y)
	var count := 0
	for pixel in range(SIZE.x * SIZE.y):
		for channel in range(stride):
			if aa[pixel * stride + channel] != bb[pixel * stride + channel]:
				count += 1
				break
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
