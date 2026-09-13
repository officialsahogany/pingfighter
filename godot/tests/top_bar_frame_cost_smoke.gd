extends SceneTree

# GRT-043: product default is tested without the D1 enable variable. Run the
# same production canvas under Vulkan with --pixels for the three-size seal.
const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Hud := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Host := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const Perf := preload("res://scripts/core/battle_perf_logger.gd")
const Cost := preload("res://scripts/hud/top_bar_frame_cost.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Cache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Skills := preload("res://scripts/characters/smasher_skill_config.gd")
const SkillOrbs := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")
const VictoryFx := preload("res://scripts/hud/ember_victory_fx_host.gd")
const SIZES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2020, 1246)]
const FRAMES := 60
const WARMUP := 3
const BUDGET_USEC := 350.0
const WARN_USEC := 332.0
const QA_FPS := 48
# rev2.1: max current-code 48fps matrix mean 65.2us (control-tower product
# run; local six legs max 59.315789us) * 1.2. Fixed, never learned from this run.
# Calibration and retained failed legs: docs/top_bar_frame_cost_seal_report_20260912.md.
const PREPARE_BUDGET_USEC := 78.24
const PREPARE_WARN_USEC := PREPARE_BUDGET_USEC * 0.95

var failures: Array[String] = []
var pixels := false
var reverse_immediate := false
var reverse_sum := false
var reverse_prepare := false
var output_dir := ""
var priority_gate := ""
var reports: Array[Dictionary] = []

class CountingSkills:
	extends Skills
	var snapshot_calls := 0
	func get_snapshot() -> Dictionary:
		snapshot_calls += 1
		return super.get_snapshot()

class Probe:
	extends Node2D
	var fixture := Fixture.new(7, 7, 7, true)
	var board := Board.new()
	var hud := Hud.new()
	var perf := Perf.new()
	var context: Dictionary = {}
	var layout: Dictionary
	var resolution: Vector2i
	var draws := 0
	var late_context: Dictionary = {}
	func setup(size: Vector2i) -> void:
		resolution = size
		layout = Layout.new().build_game_layout(Vector2(size), 760, 750)
		fixture.round_state.waiting_for_serve = false
		fixture.ember.battle_started_msec = 0
		fixture.registry.entries.merge({"scoreboard_renderer": board, "stage1_pillar_ui_renderer": hud,
			"round_flow_state": fixture.round_state, "smasher_skill_config": CountingSkills.new(),
			"smasher_skill_orb_renderer": SkillOrbs.new()})
		board.debug_map_hint_pointer_override = Vector2(-100, -100)
		context = {"width": 760.0, "height": 750.0, "current_stage": 1,
			"selected_character_type": "smasher", "view_size": Vector2(size), "battle_perf_logger": perf}
	func _draw() -> void:
		var started := perf.begin_sample()
		var pillar_host := Host.find_host(self)
		if pillar_host != null:
			pillar_host.force_immediate = board._top_mini_reverse
		Host.begin_scene_frame(self, Callable(fixture.registry, "get_cached_instance"))
		Host.mark_hud_draw(self, perf)
		draw_rect(Rect2(Vector2.ZERO, Vector2(resolution)), Color(0.07, 0.075, 0.085))
		draw_rect(Rect2(layout.game_offset, layout.game_size), Color(0.045, 0.055, 0.067))
		fixture.pillar.draw_top_bar(self, context, fixture.registry, {"scoreboard_state": fixture.board},
			layout.game_offset, layout.game_size, 10.0)
		# Production's active-item pass receives a separate LOD context. Its gold
		# owner must reuse the submitted snapshot, and its preparation is counted.
		late_context = {"width": 760.0, "height": 750.0, "current_stage": 1,
			"selected_character_type": "smasher", "view_size": Vector2(resolution)}
		fixture.pillar._draw_gold_hud(self, late_context, fixture.registry, layout.game_offset, layout.game_size)
		board.draw_top_bar_tooltip_overlay(self)
		draws += 1
		Host.defer_shell_sample(self, perf, started)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		pixels = pixels or arg == "--pixels"
		reverse_immediate = reverse_immediate or arg == "--reverse-immediate"
		reverse_sum = reverse_sum or arg == "--reverse-sum"
		reverse_prepare = reverse_prepare or arg == "--reverse-prepare"
		if arg.begins_with("--output-dir="):
			output_dir = arg.trim_prefix("--output-dir=")
		if arg.begins_with("--priority-gate="):
			priority_gate = arg.trim_prefix("--priority-gate=")
	if not priority_gate.is_empty():
		while not FileAccess.file_exists(priority_gate):
			await process_frame
	OS.set_environment("PINGFIGHTER_BATTLE_PERF_LOG", "1")
	OS.set_environment("PINGFIGHTER_BATTLE_PERF_DETAIL", "1")
	# Product-cadence seal: forward and reverse must both use 48fps. A 144Hz
	# measurement cannot stand in for the product preparation budget.
	Engine.max_fps = QA_FPS
	if pixels:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("TOP_BAR_CADENCE fps=", QA_FPS, " frames=", FRAMES, " warmup=", WARMUP)
	OS.unset_environment(Host.REVERSE_ENV)
	if pixels:
		_expect(DisplayServer.get_name() != "headless", "PIXELS requires a real Vulkan window")
		_expect(RenderingServer.get_current_rendering_driver_name() == "vulkan", "PIXELS driver=vulkan")
		DirAccess.make_dir_recursive_absolute(output_dir)
	for path: String in [Paths.TOP_BAR_CHROME_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH]:
		_expect(Loader.load_texture(path) != null, "PREWARM " + path)
	Cache.prewarm()
	_expect(Chrome.texture() != null, "c07 preparation path must be live")
	_verify_peeks()
	if not failures.is_empty():
		_finish()
		return
	for enabled in [false, true]:
		if enabled:
			OS.set_environment(Host.ENABLE_ENV, "1")
		else:
			OS.unset_environment(Host.ENABLE_ENV)
		Host._enabled = null
		for size: Vector2i in (SIZES if pixels else [Vector2i(1920, 1080)]):
			await _measure(enabled, size)
	if not output_dir.is_empty():
		var report := FileAccess.open(output_dir.path_join("report.json"), FileAccess.WRITE)
		report.store_string(JSON.stringify({"fps": QA_FPS, "frames": FRAMES, "warmup": WARMUP,
			"prepare_budget_usec": PREPARE_BUDGET_USEC, "prepare_warning_usec": PREPARE_WARN_USEC,
			"total_budget_usec": BUDGET_USEC, "total_warning_usec": WARN_USEC,
			"reports": reports, "failures": failures}, "\t"))
	_finish()


func _measure(enabled: bool, size: Vector2i) -> void:
	Presentation.clear(0)
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var display: TextureRect
	if pixels:
		root.size = size
		display = TextureRect.new()
		display.texture = viewport.get_texture()
		display.size = Vector2(size)
		root.add_child(display)
	var probe := Probe.new()
	probe.setup(size)
	probe.board._top_mini_reverse = reverse_immediate
	viewport.add_child(probe)
	Host.prepare(probe)
	probe.board.prepare_retained_hud(probe)
	await process_frame
	await process_frame
	var host: Node2D = probe.get_node("TopMiniScoreboardRetainedHost")
	var requests_before := 0
	var builds_before := 0
	var measured_started := 0
	for frame in range(FRAMES):
		if frame == WARMUP:
			probe.perf.samples.clear()
			probe.perf.counters.clear()
			requests_before = host.redraw_request_count
			builds_before = probe.hud.top_bar_hud_layout_builds
			measured_started = Time.get_ticks_usec()
		await _frame(probe)
	var measured_usec := Time.get_ticks_usec() - measured_started
	_expect(probe.context.has("top_bar_currency_context"), "actual currency preparation was not skipped")
	_expect(probe.late_context.get("top_bar_currency_context") == probe.context.top_bar_currency_context, "later LOD pass uses actual submitted currency layout")
	_expect(Host.is_enabled() == enabled, "D1 mode did not match fixture")
	_expect(OS.has_environment(Host.ENABLE_ENV) == enabled, "product default must unset enable env")
	if reverse_sum:
		probe.perf.counters[Cost.PREFIX + "hint.sum_usec"].total += 1
	if reverse_prepare:
		# Inject only the preparation fault. Keep the parent and counter sums
		# consistent so the corrected cap, not PARTITION_RED, must reject it.
		var label := Cost.PREFIX + "prepare"
		var forced := int(ceil((PREPARE_BUDGET_USEC + 1.0) * (FRAMES - WARMUP)))
		var added := forced - int(probe.perf.samples[label].total_usec)
		for target: String in [label, Cost.TOTAL]:
			probe.perf.samples[target].total_usec += added
			probe.perf.counters[target + ".sum_usec"].total += added
			var peak_added := maxi(0, int(ceil(float(added) / (FRAMES - WARMUP))))
			probe.perf.samples[target].max_usec += peak_added
			probe.perf.counters[target + ".sum_usec"].max += peak_added
	var row := _read_report(probe.perf, enabled, size)
	row["elapsed_usec"] = measured_usec
	row["draw_cadence_fps"] = float(FRAMES - WARMUP) * 1000000.0 / maxi(1, measured_usec)
	row["redraw_requests"] = host.redraw_request_count - requests_before
	row["layout_rebuilds"] = probe.hud.top_bar_hud_layout_builds - builds_before
	reports.append(row)
	print("TOP_BAR_COST ", JSON.stringify(row))
	print("[BattlePerf-Samples] stage=1 char=smasher | ", probe.perf._build_sample_summary())
	_expect(int(row.n) == FRAMES - WARMUP, "frame denominator must include zero-redraw frames")
	_expect(float(row.total_usec) <= BUDGET_USEC, "BUDGET_RED mean=%.3fus limit=350us mode=%s" % [row.total_usec, row.mode])
	if float(row.total_usec) > WARN_USEC:
		print("TOP_BAR_BUDGET_WARN mean=%.3fus warning=332us" % row.total_usec)
	_expect(float(row.prepare) <= PREPARE_BUDGET_USEC, "PREPARE_RED mean=%.3fus limit=%.3fus" % [row.prepare, PREPARE_BUDGET_USEC])
	if float(row.prepare) > PREPARE_WARN_USEC:
		print("TOP_BAR_PREPARE_WARN mean=%.3fus warning=%.3fus limit=%.3fus" % [row.prepare, PREPARE_WARN_USEC, PREPARE_BUDGET_USEC])
	_expect(int(row.sum_error_usec) == 0, "PARTITION_RED child_sum-parent=%dus" % row.sum_error_usec)
	_expect(int(row.redraw_sum_error_usec) == 0, "REDRAW_PARTITION_RED")
	if not reverse_immediate:
		_expect(int(row.redraw_requests) == 0, "stationary retained redraw requests must be zero")
		_expect(int(row.layout_rebuilds) == 0, "stationary layout builds must be zero")
	if pixels:
		var retained := viewport.get_texture().get_image()
		probe.board._top_mini_reverse = true
		await _frame(probe)
		var immediate := viewport.get_texture().get_image()
		var tag := "%s_%dx%d" % [row.mode, size.x, size.y]
		retained.save_png(output_dir.path_join(tag + "_retained.png"))
		immediate.save_png(output_dir.path_join(tag + "_immediate.png"))
		var changed := _changed_pixels(retained, immediate)
		row["pixel_diff"] = changed
		print("TOP_BAR_PIXELS mode=%s resolution=%dx%d changed=%d" % [row.mode, size.x, size.y, changed])
		_expect(changed == 0, "PIXEL_RED " + tag)
		probe.board._top_mini_reverse = false
		await _frame(probe)
	if not reverse_immediate and not reverse_sum and not reverse_prepare:
		if pixels:
			await _verify_detached_partition(probe, host)
		_verify_preparation_inputs(probe)
		_verify_intro_reason(probe, host)
	probe.board.set_top_mini_visible(probe, false)
	if display != null:
		display.free()
	viewport.free()
	await process_frame


func _frame(probe: Probe) -> void:
	probe.queue_redraw()
	await process_frame
	if DisplayServer.get_name() == "headless":
		await process_frame
	else:
		await RenderingServer.frame_post_draw


func _read_report(logger: Object, enabled: bool, size: Vector2i) -> Dictionary:
	var sample: Dictionary = logger.samples.get(Cost.TOTAL, {})
	var n: int = int(sample.get("count", 0))
	var total: int = int(sample.get("total_usec", 0))
	var result := {"mode": "enable1" if enabled else "unset", "resolution": "%dx%d" % [size.x, size.y],
		"n": n, "total_usec": float(total) / maxi(1, n)}
	var child_sum := 0
	var redraw_children := 0
	for part: String in Cost.PARTS:
		var counter: Dictionary = logger.counters.get(Cost.PREFIX + part + ".sum_usec", {})
		var value := int(counter.get("total", 0))
		result[part] = float(value) / maxi(1, n)
		child_sum += value
		if part.begins_with("redraw."):
			redraw_children += value
		_expect(int(counter.get("count", 0)) == n, "partition denominator " + part)
	result["sum_error_usec"] = child_sum - total
	result["redraw_sum_error_usec"] = redraw_children - int(logger.samples.get(Cost.PREFIX + "redraw", {}).get("total_usec", 0))
	return result


func _verify_detached_partition(probe: Probe, host: Node2D) -> void:
	probe.perf.samples.clear()
	probe.perf.counters.clear()
	host._has_state = false
	for layer in host.part_layers:
		layer.invalidate()
	await _frame(probe)
	var row := _read_report(probe.perf, Host.is_enabled(), probe.resolution)
	_expect(int(row.n) == 1 and int(row.sum_error_usec) == 0 and int(row.redraw_sum_error_usec) == 0, "detached parent/child sums include render callbacks")
	for part: String in ["redraw.chrome", "redraw.currency", "redraw.row", "redraw.digits"]:
		_expect(float(row[part]) > 0.0, "detached redraw label must record actual drawing: " + part)
	print("TOP_BAR_DETACHED ", JSON.stringify(row))


func _verify_peeks() -> void:
	var fixture := Fixture.new()
	for ember_mode in [false, true]:
		if ember_mode:
			fixture.score.configure_ember_goal(7, 7)
		else:
			fixture.score.reset()
		for points in [Vector2i(0, 0), Vector2i(4, 4), Vector2i(6, 6), Vector2i(7, 3)]:
			fixture.score.player_score = points.x
			fixture.score.boss_score = points.y
			for deuce in [false, true]:
				fixture.score.deuce_mode = deuce
				var original: Dictionary = fixture.score.get_snapshot()
				var peek: Dictionary = fixture.score.peek_top_mini_state()
				_expect(peek.player_score == original.player_score and peek.boss_score == original.boss_score and peek.deuce_mode == original.get("last_ember_both", original.deuce_mode), "score peek matches public snapshot consumers")
	var fx := VictoryFx.new()
	fixture.board._ember_victory_fx = fx
	fixture.board._victory_margin_reward_amount = 7
	for mode in [false, true]:
		fixture.board._ember_victory_mode = mode
		for active in [false, true]:
			fixture.board._victory_margin_transform_active = active
			for available in [false, true]:
				fx.hud_available = available
				for elapsed in [0.0, 0.3, 1.0, 2.0, 4.0, 10.0]:
					fixture.board._victory_margin_elapsed = elapsed
					var peek: Dictionary = fixture.board.peek_top_bar_muhon(56)
					_expect(peek.tower_muhon_hud_amount == fixture.board.get_ember_victory_display_amount(56) and peek.tower_muhon_hud_pulse == fixture.board.get_ember_victory_hud_pulse(), "currency peek matches public animation getters")
	fixture.board._ember_victory_fx = null
	fx.free()
	var no_fx: Dictionary = fixture.board.peek_top_bar_muhon(56)
	_expect(no_fx.tower_muhon_hud_pulse == fixture.board.get_ember_victory_hud_pulse(), "missing FX peek pulse")
	var economy: Dictionary = fixture.run.export_economy()
	_expect(fixture.run.peek_hud_currencies() == {"gold": economy.gold, "muhon": economy.muhon}, "currency peek matches settled economy")
	print("TOP_BAR_PEEKS score_cases=16 animation_cases=48 missing_fx=true settled_economy=true")


func _verify_intro_reason(probe: Probe, host: Node2D) -> void:
	# Reproduce the handoff probe: a just-created Round defaults to serve wait,
	# and begin_battle published an intro timestamp. Stable HP is not stable pixels.
	Presentation.clear(0)
	probe.fixture.round_state.waiting_for_serve = true
	probe.fixture.ember.battle_started_msec = 10000
	var before: int = host.redraw_request_count
	var hp_before: int = host.part_layers[1].redraw_request_count
	var unchanged := 0
	var previous: Array = []
	for index in range(60):
		Presentation.update_presentation({"ember_run_life_state": probe.fixture.ember, "round_state": probe.fixture.round_state}, 10100 + index)
		var stakes: Dictionary = host._draw_args[10].duplicate()
		stakes["ember_row"] = Presentation.get_row_payload(probe.fixture.ember)
		var key: Array = probe.board._build_top_mini_state_key(probe.layout.game_offset, probe.layout.game_size, 760, 7, 7, false, 1.0, stakes, 0.0, true)
		unchanged += int(key == previous)
		previous = key
		_expect(bool(key[34]), "intro fixture must actually set hp_animating")
		var args: Array = host._draw_args.duplicate()
		args[10] = stakes
		host.update_state(probe.board.top_mini_renderer, args, key, true)
	_expect(host.redraw_request_count - before == 60 and host.part_layers[1].redraw_request_count - hp_before == 60, "intro routes continuous HP redraws")
	_expect(unchanged == 59, "intro redraw is a continuous flag, not key churn")
	print("TOP_BAR_F4 intro_waiting=true hp_animating=true redraw_requests=60 hp_requests=60 unchanged_keys=59/59 combat_redraw_requests=0")
	probe.fixture.round_state.waiting_for_serve = false
	Presentation.clear()


func _verify_preparation_inputs(probe: Probe) -> void:
	var skills: Object = probe.fixture.registry.get_instance("smasher_skill_config")
	_expect(skills.snapshot_calls == 0, "preparation must peek slots without skill snapshots")
	var source: Dictionary = probe.context.top_bar_currency_context.duplicate(true)
	var offset: Vector2 = probe.layout.game_offset
	var size: Vector2 = probe.layout.game_size
	var hud := Hud.new()
	var cases: Array[Dictionary] = [
		{"height": 900.0}, {"view_size": Vector2(2560, 1440)}, {"current_stage": 3},
		{"selected_character_type": "viper"}, {"boss_dash_visible": false},
		{"skill_config_snapshot": {"max_slots": 9}},
		{"top_left_hud_rects": [Rect2(20, 20, 160, 140)]},
		{"top_bar_currency_rect": Rect2(30, 10, 130, 38), "top_bar_currency_divider_x": 87.0},
		{"gold_hud_amount": 99999999}, {"tower_muhon_hud_amount": 8888888},
		{"tower_muhon_hud_visible": false}, {"top_bar_currency_inside": true},
	]
	for change in cases:
		var context := source.duplicate(true)
		hud.build_top_bar_hud_rects(offset, size, context)
		context.merge(change, true)
		_expect(hud.build_top_bar_hud_rects(offset, size, context) == hud._build_top_bar_hud_rects(offset, size, context), "cached collision geometry must match owner: " + str(change.keys()))
	for delta: Vector2 in [Vector2(10, 0), Vector2(0, 10)]:
		_expect(hud.build_top_bar_hud_rects(offset + delta, size + delta, source) == hud._build_top_bar_hud_rects(offset + delta, size + delta, source), "offset/size epoch")
	var borrowed := source.duplicate(true)
	borrowed["top_left_hud_rects"] = [Rect2(20, 20, 20, 20)]
	hud.build_top_bar_hud_rects(offset, size, borrowed)
	borrowed.top_left_hud_rects[0] = Rect2(30, 30, 80, 80)
	_expect(hud.build_top_bar_hud_rects(offset, size, borrowed) == hud._build_top_bar_hud_rects(offset, size, borrowed), "borrowed avoidance array mutation invalidates")
	var previous: Dictionary = probe.context.top_bar_currency_context
	probe.fixture.run.apply_economy_transaction({"gold": 1}, {"muhon": 2})
	probe.fixture.pillar.prepare_top_bar_currency(probe.context, probe.fixture.registry, offset, size)
	_expect(int(probe.context.top_bar_currency_context.gold_hud_amount) == 1233 and int(probe.context.top_bar_currency_context.tower_muhon_hud_amount) == 58, "live currency values update through cached preparation")
	_expect(int(previous.gold_hud_amount) == 1234, "previous argument snapshot survives currency update")
	skills.item_skill_slot_bonus = 2
	probe.fixture.pillar.prepare_top_bar_currency(probe.context, probe.fixture.registry, offset, size)
	_expect(int(probe.context.top_bar_currency_context.skill_config_snapshot.max_slots) == skills.get_max_skill_slots(), "slot bonus invalidates preparation epoch")
	_expect(skills.snapshot_calls == 0, "slot mutation still avoids snapshots")
	print("TOP_BAR_PREPARE_INPUTS geometry_cases=15 live_currencies=true slot_bonus=true skill_snapshots=0")


func _changed_pixels(a: Image, b: Image) -> int:
	if a.get_size() != b.get_size():
		return -1
	a.convert(Image.FORMAT_RGBA8)
	b.convert(Image.FORMAT_RGBA8)
	var left := a.get_data()
	var right := b.get_data()
	var changed := 0
	for index in range(0, left.size(), 4):
		if left[index] != right[index] or left[index + 1] != right[index + 1] or left[index + 2] != right[index + 2] or left[index + 3] != right[index + 3]:
			changed += 1
	return changed


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


func _finish() -> void:
	for message in failures:
		push_error(message)
	print("top_bar_frame_cost_smoke: %s failures=%d" % ["ok" if failures.is_empty() else "RED", failures.size()])
	quit(0 if failures.is_empty() else 1)
