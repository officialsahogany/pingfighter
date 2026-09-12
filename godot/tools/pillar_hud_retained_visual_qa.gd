extends SceneTree

const Ui := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Host := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const Orbs := preload("res://scripts/hud/pillar_orb_drawer.gd")
const Status := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const Skills := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Boss := preload("res://scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd")
const Podo := preload("res://scripts/stages/stage1/stage1_pododaejang_boss_skill_hud_renderer.gd")
const Ponk := preload("res://scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd")
const Spec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const Active := preload("res://scripts/hud/active_item_hud_renderer.gd")
const ActiveLayout := preload("res://scripts/hud/active_item_hud_layout.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const EmberCache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Perf := preload("res://scripts/core/battle_perf_logger.gd")
const SIZE := Vector2i(2020, 1246)
const GAME_SIZE := Vector2(1094.4, 1080.0)
const OFFSET := Vector2(462.8, 83.0)
const N := 60

var failures := 0
var output_dir := ""
var baseline_only := false
var priority_gate := ""
var reverse_redraw := false
var foreground_overlays := false
var reverse_overlay_order := false
var probe: Probe
var hud_viewport: SubViewport


class FrozenSlots:
	extends RefCounted
	var ratio := 0.4
	var selected := 0
	func get_selected_index(_state) -> int:
		return selected
	func get_time_since_round_start(_now: int, _start: int) -> int:
		return 10000
	func get_item_data(items: Array, index: int, _count: int) -> Dictionary:
		return items[index] if index < items.size() else {}
	func get_slot_status(_state, _index: int, _item: Dictionary, _now: int, _age: int, _registry, _perks) -> Dictionary:
		return {"cooldown_remaining_ratio": ratio, "throw_lock_remaining_seconds": 2}


class Probe:
	extends Node2D
	var perf := Perf.new()
	var ui: Object
	var boss := Boss.new()
	var boss_context: Dictionary = {}
	var active := Active.new()
	var active_layout: Dictionary = {}
	var items: Array = [{"name": "qa_a"}, {"name": "qa_b"}]
	var board := Board.new()
	var stakes: Dictionary = {"ember_mode": true, "ember_row": {"rules_active": true, "player_current": 3, "boss_current": 4, "player_max": 7, "boss_max": 7, "envelope": {"animating": false}}}
	var player_score := 3
	var context: Dictionary
	var time := 13.25
	var show_hud := true
	var overlay := false
	var parent_draws := 0
	var last_draw_usec := 0
	var ponk := Ponk.new()
	var gauge_cases: Array[Dictionary] = []
	var gauge_reference := false
	var foreground: Object
	var skip_foreground_policy := false
	var rail_renderer: Object
	var rail_cases: Array[Dictionary] = []
	func _draw() -> void:
		var started := Time.get_ticks_usec()
		if foreground != null and not skip_foreground_policy:
			Host.begin_scene_frame(self, Callable(foreground, "get_module"))
		parent_draws += 1
		draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color(0.09, 0.12, 0.15))
		draw_rect(Rect2(OFFSET, GAME_SIZE), Color(0.28, 0.24, 0.18))
		if not rail_cases.is_empty():
			board.set_top_mini_visible(self, false)
			Host.mark_hud_draw(self, perf)
			Host.begin_boss(self)
			for card in rail_cases:
				rail_renderer._draw_card(self, card.rect, card.skill, 1.44, time)
			Host.defer_shell_sample(self, perf, started)
			return
		if not gauge_cases.is_empty():
			board.set_top_mini_visible(self, false)
			for gauge in gauge_cases:
				if gauge_reference:
					Spec.draw_skillcard_gauge_fill(self, gauge.rect, gauge.texture, gauge.source, gauge.fill, Color(0.20, 0.18, 0.16, 1.0), Color(1.0, 0.96, 0.90, 1.0))
				else:
					ponk._draw_skillcard_gauge(self, gauge.rect, gauge.id, gauge.fill, Color.CORAL)
			return
		if show_hud:
			board.set_top_mini_visible(self, true)
			ui.draw(self, OFFSET, GAME_SIZE, time, context)
			ui.draw_gold_hud(self, OFFSET, GAME_SIZE, {"height": 750.0, "gold_hud_amount": context.gold_hud_amount, "tower_muhon_hud_visible": true, "tower_muhon_hud_amount": context.tower_muhon_hud_amount})
			boss.draw(self, boss_context)
			active.draw_slots(self, active_layout, items, 0, null, null)
			board.draw_top_mini(self, OFFSET, GAME_SIZE, 760.0, player_score, 4, false, 0.0, 0.35, time, 1.0, stakes)
		else:
			board.set_top_mini_visible(self, false)
		if overlay:
			draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color(0.2, 0.1, 0.4, 0.75))
		if foreground != null:
			foreground.draw(self)
		last_draw_usec = Time.get_ticks_usec() - started
		Host.defer_shell_sample(self, perf, started)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("D1 pixel seal requires windowed Vulkan")
		quit(1)
		return
	root.size = SIZE
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--priority-gate="):
			priority_gate = arg.trim_prefix("--priority-gate=")
		if arg == "--baseline-only":
			baseline_only = true
		if arg == "--reverse-static-redraw":
			reverse_redraw = true
		if arg == "--foreground-overlays":
			foreground_overlays = true
		if arg == "--reverse-overlay-order":
			reverse_overlay_order = true
		if arg.begins_with("--output-dir="):
			output_dir = arg.trim_prefix("--output-dir=")
	if not priority_gate.is_empty():
		var deadline := Time.get_ticks_msec() + 15000
		while not FileAccess.file_exists(priority_gate) and Time.get_ticks_msec() < deadline:
			await process_frame
		var receipt: Variant = JSON.parse_string(FileAccess.get_file_as_string(priority_gate))
		if not (receipt is Dictionary) or int(receipt.get("pid", -1)) != OS.get_process_id() or receipt.get("priority", "") != "BelowNormal":
			push_error("D1 actual-engine priority receipt missing or mismatched")
			quit(1)
			return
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
	probe.perf.log_checked = true
	probe.perf.log_enabled = true
	probe.context.battle_perf_logger = probe.perf
	probe.active.slot_context_builder = FrozenSlots.new()
	probe.active_layout = ActiveLayout.new().build_layout(Vector2(SIZE), OFFSET, GAME_SIZE, 760.0, 2, 3)
	probe.boss_context = {"current_stage": 3, "stage3_boss_skill_hud_active": true, "view_size": Vector2(SIZE), "game_offset": OFFSET, "game_size": GAME_SIZE, "time_seconds": 13.25,
		"stage3_boss_skill_hud_show_boss_gauge": false,
		"stage3_boss_skill_hud_skills": [
			{"id": "tear_shower", "status": "charging", "progress": 0.4},
			{"id": "curse_chest", "status": "ready", "ready": true, "progress": 1.0},
			{"id": "psycho_ball", "status": "locked", "progress": 0.0}]}
	probe.boss_context.battle_perf_logger = probe.perf
	probe.boss.prewarm_assets()
	Spec.get_trigger_marker_texture()
	Loader.load_texture(Paths.TOP_BAR_CHROME_TEXTURE_PATH)
	Loader.load_texture(Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH)
	Loader.load_texture(Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH)
	Loader.load_texture(Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH)
	EmberCache.prewarm()
	# A viewport texture is shown in the real Vulkan window. Input is explicitly
	# supplied to this viewport, so the user's mouse cannot change a paired image.
	hud_viewport = SubViewport.new()
	hud_viewport.size = SIZE
	hud_viewport.disable_3d = true
	hud_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(hud_viewport)
	hud_viewport.add_child(probe)
	var preview := TextureRect.new()
	preview.texture = hud_viewport.get_texture()
	preview.size = Vector2(SIZE)
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(preview)
	if ui.has_method("prepare_retained_hud"):
		ui.prepare_retained_hud(probe)
	else:
		Host.prepare(probe)
	if probe.board.has_method("prepare_retained_hud"):
		probe.board.prepare_retained_hud(probe)
	var host := Host.find_host(probe)
	await _frames(5)
	if foreground_overlays:
		await _verify_foreground_overlays(host)
		probe.free()
		print("pillar_hud_retained_visual_qa: %s failures=%d" % ["ok" if failures == 0 else "FAILED", failures])
		quit(0 if failures == 0 else 1)
		return
	for case in range(4):
		if case == 1:
			probe.player_score = 1
			probe.stakes.ember_row.player_current = 1
			probe.active.slot_context_builder.ratio = 0.8
			probe.active.slot_context_builder.selected = 1
			probe.boss_context.stage3_boss_skill_hud_skills[0].status = "ready"
			probe.boss_context.stage3_boss_skill_hud_skills[0].ready = true
			probe.context.special_gauge = 90.0
			probe.context.dash_snapshot.tokens = 0
			probe.context.skill_cooldown_remaining_ratios = {"drive": 0.4}
			probe.context.gold_hud_amount = 4321
			probe.context.tower_muhon_hud_amount = 765
			probe.context.sensor_context.ready = false
		elif case == 2:
			probe.player_score = 3
			probe.stakes.ember_row.player_current = 3
			probe.active.slot_context_builder.ratio = 0.4
			probe.active.slot_context_builder.selected = 0
			probe.boss_context.stage3_boss_skill_hud_skills[0].status = "charging"
			probe.boss_context.stage3_boss_skill_hud_skills[0].ready = false
			probe.context.special_gauge = 500.0
			probe.context.dash_snapshot.tokens = 3
			probe.context.skill_config_snapshot.equipped_skills = ["soul_summon_art", "drive"]
			probe.context.skill_cooldown_remaining_ratios = {}
			probe.context.duration_fill_active = true
		elif case == 3:
			probe.context.pillar_hud_static_lod = true
			probe.context.hud_lod_scale = 0.58
		if host != null:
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
		print("D1_BASELINE_SOURCE_CAPTURE cases=4")
		print("pillar_hud_retained_visual_qa: ok failures=0")
		quit(0)
		return
	_set_pointer(Vector2(280, 620))
	host.set_immediate(true)
	var tooltip_before := await _capture("tooltip_before")
	host.set_immediate(false)
	var tooltip_after := await _capture("tooltip_after")
	_expect(host.layers[255].visible, "controlled boss hover reaches the real tooltip layer")
	var tooltip_changed := _changed(tooltip_before, tooltip_after)
	print("D1_TOOLTIP changed_pixels=%d" % tooltip_changed)
	_expect(tooltip_changed == 0, "boss tooltip preserves ordered pixels")
	_set_pointer(Vector2.ZERO)
	await _frames(5)
	_expect(not host.layers[255].visible, "tooltip hover exit clears retained commands")
	var mini_host: Node = probe.get_node("TopMiniScoreboardRetainedHost")
	var mini_builds: int = mini_host.command_build_count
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
	var static_builds := int(settled.static_builds) - int(initial.static_builds)
	print("D1_REV2_BUILD N=%d static_builds=%d mini_builds=%d" % [N, static_builds, mini_host.command_build_count - mini_builds])
	_expect(static_builds == 0 and mini_host.command_build_count == mini_builds, "same revision skips static command generation including mini board")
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
	await _verify_changing_values(host)
	await _verify_moving_rail(host)
	probe.context.pillar_hud_static_lod = false
	var boost_idle := await _capture("boost_idle")
	probe.context.dash_snapshot.boost_charging_active = true
	var boost_active := await _capture("boost_active_before_hide")
	_expect(_changed(boost_idle, boost_active) > 0, "boost FX is visibly active before hide")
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
	probe.context.pillar_hud_static_lod = true
	var cost_legs: Array = []
	for arm in ["OFF1", "ON1", "ON2", "OFF2"]:
		host.set_immediate(arm.begins_with("OFF"))
		await _frames(8)
		probe.perf.samples.clear()
		probe.perf.counters.clear()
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
		row["attribution"] = probe.perf.samples.duplicate(true)
		row["counters"] = probe.perf.counters.duplicate(true)
		cost_legs.append(row)
		print("[BattlePerf-Samples] fixture_arm=%s | %s" % [arm, probe.perf._build_sample_summary()])
		print("D1_DIAGNOSTIC_COST arm=%s mean_us=%.2f p95_us=%d max_us=%d" % [arm, row.mean_us, row.p95_us, row.max_us])
	var cost_file := FileAccess.open(output_dir.path_join("diagnostic_cost.json"), FileAccess.WRITE)
	cost_file.store_string(JSON.stringify({"diagnostic_only": true, "live_acceptance": false, "legs": cost_legs}, "\t"))
	cost_file.close()
	await _verify_ponk_gauge_pixels(host)
	probe.free()
	print("pillar_hud_retained_visual_qa: %s failures=%d" % ["ok" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)


func _verify_ponk_gauge_pixels(host: Node) -> void:
	# Compare the production Stage4 gauge against the shared cover-crop helper.
	# Patterned wide art and a tall atlas cell make stretching visibly different.
	host.set_immediate(true)
	probe.show_hud = false
	var wide_image := Image.create(400, 100, false, Image.FORMAT_RGBA8)
	var atlas_image := Image.create(400, 1600, false, Image.FORMAT_RGBA8)
	for image in [wide_image, atlas_image]:
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				image.set_pixel(x, y, Color(float(x % 79) / 78.0, float(y % 67) / 66.0, 0.35, 1.0))
	var wide := ImageTexture.create_from_image(wide_image)
	var atlas := ImageTexture.create_from_image(atlas_image)
	probe.ponk._textures[Ponk.MAGNETIC_FIELD_SKILLCARD_TEXTURE_PATH] = wide
	probe.ponk._textures[Ponk.MEDITATION_SKILLCARD_TEXTURE_PATH] = atlas
	var sources := [Rect2(Vector2.ZERO, wide.get_size()), Rect2(Vector2(100, 400), Vector2(100, 400))]
	_expect(Ponk.CARD_TEXTURE_COLS == 4 and Ponk.CARD_TEXTURE_ROWS == 4, "Stage4 atlas fixture matches declared grid")
	for column in range(2):
		for row in range(3):
			probe.gauge_cases.append({
				"id": "magnetic_field" if column == 0 else "meditation",
				"texture": wide if column == 0 else atlas, "source": sources[column],
				"rect": Rect2(Vector2(520 + column * 420, 180 + row * 240), Vector2(300, 150)),
				"fill": [0.0, 0.4, 1.0][row],
			})
	probe.gauge_reference = false
	var actual := await _capture("stage4_gauge_production")
	probe.gauge_reference = true
	var expected := await _capture("stage4_gauge_shared_helper")
	var changed := _changed(actual, expected)
	print("D1_STAGE4_GAUGE cases=6 changed_pixels=%d" % changed)
	_expect(changed == 0, "Stage4 production gauge matches shared cover-crop pixels at empty/partial/full fill")


func _verify_foreground_overlays(host: Node) -> void:
	var cases: Object = load("res://tools/pillar_hud_foreground_visual_cases.gd").new()
	var prepared: bool = cases.prepare(probe)
	_expect(prepared, "production foreground fixtures prepare")
	if not prepared:
		return
	probe.foreground = cases
	probe.skip_foreground_policy = reverse_overlay_order
	var saved_reverse := OS.get_environment(Host.REVERSE_ENV)
	for kind in ["reward", "reward_upgrade", "info", "map", "scoreboard"]:
		cases.select("")
		host.set_frame_immediate(false)
		host.set_immediate(false)
		await _frames(5)
		_expect(Host.is_active(probe), "battle keeps retention before " + kind)
		# Baseline uses the exact environment-selected immediate route.
		OS.set_environment(Host.REVERSE_ENV, "1")
		host.set_immediate(OS.get_environment(Host.REVERSE_ENV) == "1")
		cases.select(kind)
		await _frames(1)
		var before := hud_viewport.get_texture().get_image()
		before.save_png(output_dir.path_join(kind + "_inline.png"))
		cases.select("")
		OS.set_environment(Host.REVERSE_ENV, "0")
		host.set_immediate(false)
		host.set_frame_immediate(false)
		await _frames(5)
		# Open after the previous render, with retained HUD commands still live.
		cases.select(kind)
		await _frames(1)
		var after := hud_viewport.get_texture().get_image()
		after.save_png(output_dir.path_join(kind + "_retained.png"))
		var changed := _changed(before, after)
		print("D1_FOREGROUND case=%s first_frame_changed_pixels=%d inline=%s" % [kind, changed, host.frame_immediate])
		if not reverse_overlay_order:
			_expect(host.frame_immediate, "foreground is active at actual draw entry: " + kind)
		_expect(changed == 0, "same-render foreground pixels match immediate HUD: " + kind)
		cases.select("")
		await _frames(1)
		_expect(Host.is_active(probe), "foreground close restores retained HUD: " + kind)
	OS.set_environment(Host.REVERSE_ENV, saved_reverse)
	cases.close()
	probe.foreground = null


func _set_pointer(position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	hud_viewport.push_input(event, true)
	_expect(Spec.get_mouse_position(probe) == position, "fixture pointer is local to the rendered viewport")


func _frames(count: int) -> void:
	for frame in range(count):
		probe.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw


func _prewarm_glass(orbs: Object, radius: float, color: Color) -> void:
	var chrome: Object = orbs.chrome_drawer
	chrome._static_layer_cache.build_now(chrome._glass_cache_key(radius, color), chrome._build_glass_ops(radius, color))


func _verify_moving_rail(host: Node2D) -> void:
	probe.rail_renderer = Podo.new()
	probe.rail_renderer.prewarm_assets()
	probe.rail_cases = [
		{"rect": Rect2(100.25, 200.0, 150.5, 50.0), "skill": {"id": "patrol_guards", "status": "charging", "progress": 0.4}},
		{"rect": Rect2(125.25, 220.0, 150.5, 50.0), "skill": {"id": "arrest_rope", "status": "charging", "progress": 0.7}},
	]
	await _frames(5)
	var slots := [int(host._boss_slots["boss_patrol_guards"]) + 1, int(host._boss_slots["boss_arrest_rope"]) + 1]
	var builds := [host.layers[slots[0]].command_build_count, host.layers[slots[1]].command_build_count]
	for frame in range(N):
		probe.rail_cases.reverse()
		for card in probe.rail_cases:
			card.rect.position.y += 1.0
		await _frames(1)
	for index in range(slots.size()):
		_expect(host.layers[slots[index]].command_build_count == builds[index], "moving/reordering cards do not rebuild chrome")
	var retained := await _capture("rev6_rail_retained")
	host.set_immediate(true)
	var immediate := await _capture("rev6_rail_inline")
	var changed := _changed(retained, immediate)
	print("D1_REV6_RAIL frames=%d chrome_builds=0 changed_pixels=%d" % [N, changed])
	_expect(changed == 0, "moving/reordered overlapping production cards preserve immediate pixels")
	probe.rail_cases.clear()
	host.set_immediate(false)
	await _frames(5)


func _verify_changing_values(host: Node2D) -> void:
	# Production draw path: changing numbers/timers must not rebuild chrome.
	var saved_context: Dictionary = probe.context.duplicate(true)
	var saved_stakes: Dictionary = probe.stakes.duplicate(true)
	var saved_items: Array = probe.items.duplicate(true)
	var saved_ratio: float = probe.active.slot_context_builder.ratio
	var saved_boss: Dictionary = probe.boss_context.duplicate(true)
	probe.context.special_gauge = 310.0
	probe.context.dash_snapshot.tokens = 1
	await _frames(5)
	const CHROME_SLOTS := [0, 2, 4, 5, 9, 60, 62, 72, 97, 104, 106]
	var mini_host: Node = probe.get_node("TopMiniScoreboardRetainedHost")
	var mini_chrome_builds: int = mini_host.part_layers[0].command_build_count
	var mini_chrome_draws: int = mini_host.part_layers[0].draw_invocation_count
	var before: Dictionary = {}
	for slot in CHROME_SLOTS:
		before[slot] = [host.layers[slot].command_build_count, host.layers[slot].draw_invocation_count]
	probe.perf.samples.clear()
	probe.perf.counters.clear()
	for frame in range(N):
		probe.context.special_gauge = 311.0 + frame
		probe.context.gauge_frame_spin_angle = float(frame + 1) * 0.02
		probe.context.dash_frame_spin_angle = float(frame + 1) * 0.02
		probe.context.dash_snapshot.tokens = 1 + frame % 2
		probe.context.dash_snapshot.charge_timer = 149.0 - frame
		probe.context.duration_fill_active = frame % 2 == 0
		probe.active.slot_context_builder.ratio = 0.2 + float(frame) * 0.005
		probe.items[0]["hp"] = frame
		probe.items[0]["cooldown"] = float(frame) * 0.01
		probe.stakes.ember_row.player_current = 1 + frame % 3
		probe.boss_context.stage3_boss_skill_hud_skills[0].progress = float(frame) / 100.0
		await _frames(1)
	for slot in CHROME_SLOTS:
		var builds: int = host.layers[slot].command_build_count - int(before[slot][0])
		var draws: int = host.layers[slot].draw_invocation_count - int(before[slot][1])
		print("D1_REV5_CHROME label=%s frames=%d builds=%d draws=%d" % [host.layers[slot].metric_label, N, builds, draws])
		_expect(builds == 0 and draws == 0, "changing values leave chrome unchanged: " + host.layers[slot].metric_label)
	print("[BattlePerf-Samples] fixture_arm=REV5_MUTATIONS | " + probe.perf._build_sample_summary())
	_expect(int(probe.perf.counters.get("draw.pillar.retained.key_changed.gauge.value.gauge_value", {}).get("total", 0)) == N, "gauge digits have exactly N field invalidations")
	_expect(int(probe.perf.counters.get("draw.pillar.retained.key_changed.gauge.frame.frame_spin_angle", {}).get("total", 0)) == 0, "frame rotation cannot invalidate static commands")
	_expect(int(probe.perf.counters.get("draw.pillar.retained.transform.gauge.frame", {}).get("total", 0)) == N, "frame rotation has exactly N CanvasItem transform updates")
	_expect(int(probe.perf.counters.get("draw.pillar.retained.key_changed.top_mini.hp.player_hp", {}).get("total", 0)) == N, "top mini HP invalidation stays observable")
	print("D1_REV5_CHROME label=top_mini.chrome frames=%d builds=%d draws=%d" % [N, mini_host.part_layers[0].command_build_count - mini_chrome_builds, mini_host.part_layers[0].draw_invocation_count - mini_chrome_draws])
	_expect(mini_host.part_layers[0].command_build_count == mini_chrome_builds and mini_host.part_layers[0].draw_invocation_count == mini_chrome_draws, "HP changes cannot rebuild/redraw top mini chrome")
	_expect(int(probe.perf.counters.get("draw.pillar.retained.clear_calls", {}).get("total", -1)) == 0, "retained combat does not clear CanvasItems")
	var retained := await _capture("rev5_values_retained")
	host.set_immediate(true)
	var immediate := await _capture("rev5_values_inline")
	var changed := _changed(retained, immediate)
	print("D1_REV5_VALUES_PIXEL changed_pixels=%d" % changed)
	_expect(changed == 0, "changing-value endpoint retains exact pixels")
	host.set_immediate(false)
	probe.context = saved_context
	probe.stakes = saved_stakes
	probe.items = saved_items
	probe.boss_context = saved_boss
	probe.active.slot_context_builder.ratio = saved_ratio
	await _frames(5)


func _capture(label: String) -> Image:
	await _frames(5)
	var picture := hud_viewport.get_texture().get_image()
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
