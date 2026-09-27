extends SceneTree

const MapGenerator := preload("res://scripts/tower_ascent/tower_ascent_map_generator.gd")
const FeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TitleCatalog := preload("res://scripts/tower_ascent/tower_ascent_floor_title_catalog.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const STEP := 1.0 / 60.0
const CAPTURE_SIZE := Vector2i(2020, 1246)
const ALLOWED_KINDS := ["boss", "combat", "enraged", "shop", "training"]

var _flow: Object
var _main: Node2D
var _registry: Object
var _viewport: SubViewport
var _container: SubViewportContainer
var _failures: Array[String] = []
var _frame := 0
var _live := false
var _trace: FileAccess
var _output_dir := ""
var _floor_stats: Dictionary = {}
var _captures: Dictionary = {}
var _combat_returns := 0
var _modal_returns := 0
var _skip_titles := false
var _hitch_titles := false
var _hitches: Dictionary = {}
var _skip_count := 0
var _previous_title_floor := 0
var _first_entry_arrivals: Array[Dictionary] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_live = OS.get_cmdline_user_args().has("--live")
	_output_dir = ProjectSettings.globalize_path(
		"res://.godot/fb2_9_evidence/run_%d" % Time.get_ticks_usec()
	)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			_output_dir = argument.trim_prefix("--output-dir=")
	DirAccess.make_dir_recursive_absolute(_output_dir)
	_trace = FileAccess.open(_output_dir.path_join("frames.jsonl"), FileAccess.WRITE)
	_expect(_trace != null, "frame trace must open")
	FeatureFlags.debug_set_vertical_slice_enabled(true)
	LanguageSettings.set_test_locale_override("ko")
	if _live:
		_expect(RenderingServer.get_rendering_device() != null, "live QA requires Vulkan")
		_expect(not DisplayServer.get_name().contains("headless"), "live QA requires a window")
	await _prepare_main_scene()
	if _flow == null:
		_expect(false, "production flow must exist")
		await _finish()
		return
	var plan := _find_generated_route()
	_expect(not plan.is_empty(), "generated route must visit a floor-2 modal then cross into floor-3 combat")
	if not plan.is_empty():
		print("[FloorEntryRoute] seed=%d path=%s" % [plan.seed, plan.path])
		await _drive_first_map(int(plan.seed))
		await _drive_route(plan)
	for floor_number in [1, 2, 3]:
		var stats: Dictionary = _floor_stats.get(floor_number, {})
		print("[FloorEntryResult] floor=%d stats=%s" % [floor_number, JSON.stringify(stats)])
		_expect(int(stats.get("visible_frames", 0)) > 0, "floor %d must have visible title frames through the production route" % floor_number)
		_expect(int(stats.get("starts", 0)) == 1, "floor %d must appear once, including combat and modal returns" % floor_number)
		_expect(float(stats.get("max_effective_alpha", 0.0)) > 0.99, "floor %d title must reach full opacity after the fullscreen fade" % floor_number)
		_expect(int(stats.get("obscured_frames", 0)) == 0, "floor %d reveal clock must not run beneath blackout" % floor_number)
		_expect(absf(float(stats.get("duration", 0.0)) - 2.0) < STEP * 1.1, "floor %d title must receive the full two-second window" % floor_number)
	_expect(_modal_returns > 0, "production modal input must return to the map route")
	_expect(_combat_returns > 0, "production combat completion must re-enter the route")
	if _live:
		_expect(_captures.has(1) and _captures.has(2) and _captures.has(3), "live QA must capture all three floor titles")
	print("[FloorEntryProduction] combat_returns=%d modal_returns=%d trace=%s" % [_combat_returns, _modal_returns, _output_dir])
	_verify_localization()
	if not _live and not plan.is_empty() and _failures.is_empty():
		var normal_snapshot: Dictionary = _flow.export_snapshot()
		_flow.call("_reset_runtime_state")
		_skip_titles = true
		await _drive_route(plan)
		var skip_snapshot: Dictionary = _flow.export_snapshot()
		_expect(_skip_count == 2, "one consumed click must skip each new-floor title")
		_expect(skip_snapshot.get("gameplay_rng_state", {}) == normal_snapshot.get("gameplay_rng_state", {}), "skipping presentation must not change gameplay RNG")
		_expect(skip_snapshot.get("route_history", []) == normal_snapshot.get("route_history", []), "skipping presentation must preserve the committed route")
		_flow.call("_reset_runtime_state")
		_skip_titles = false
		_hitch_titles = true
		_floor_stats.clear()
		await _drive_route(plan)
		for floor_number in [2, 3]:
			var hitch_stats: Dictionary = _floor_stats.get(floor_number, {})
			_expect(float(hitch_stats.get("max_effective_alpha", 0.0)) > 0.99, "suspension must not cancel floor %d before display" % floor_number)
			_expect(float(hitch_stats.get("duration", 0.0)) >= 2.0 - STEP, "suspension must preserve floor %d presentation duration" % floor_number)
		print("[FloorEntryNegativePaths] skip_count=%d hitch_count=%d rng_unchanged=true" % [_skip_count, _hitches.size()])
		_flow.call("_reset_runtime_state")
		_skip_titles = true
		_hitch_titles = false
		await _drive_first_map(int(plan.seed))
	await _finish()


func _find_generated_route() -> Dictionary:
	var generator := MapGenerator.new()
	for seed_value in range(1, 65):
		var graph: Dictionary = generator.generate_tower(seed_value)
		var phase: Dictionary = graph.get("phases", [{}])[0]
		var nodes: Dictionary = {}
		var outgoing: Dictionary = {}
		for node: Dictionary in phase.get("nodes", []):
			nodes[str(node.id)] = node
		for edge: Dictionary in phase.get("edges", []):
			if not outgoing.has(str(edge.from)):
				outgoing[str(edge.from)] = []
			outgoing[str(edge.from)].append(str(edge.to))
		var queue: Array[Dictionary] = [{"id": str(phase.get("entry_node_id", "")), "path": [], "modal": false}]
		var visited: Dictionary = {}
		while not queue.is_empty():
			var current: Dictionary = queue.pop_front()
			var source: Dictionary = nodes.get(current.id, {})
			var source_floor := int(source.get("segment_floor", source.get("floor", 0)))
			for next_id: String in outgoing.get(current.id, []):
				var target: Dictionary = nodes.get(next_id, {})
				var kind := str(target.get("kind", ""))
				if kind not in ALLOWED_KINDS or bool(target.get("route_disabled", false)):
					continue
				var target_floor := int(target.get("segment_floor", target.get("floor", 0)))
				if target_floor > 3:
					continue
				var modal_crossing := bool(current.modal) or (target_floor == 2 and kind in ["shop", "training"])
				var path: Array = current.path.duplicate()
				path.append(next_id)
				if source_floor == 2 and target_floor == 3 and modal_crossing and kind in ["boss", "combat", "enraged"]:
					return {"seed": seed_value, "path": path}
				var key := "%s:%s" % [next_id, modal_crossing]
				if not visited.has(key):
					visited[key] = true
					queue.append({"id": next_id, "path": path, "modal": modal_crossing})
	return {}


func _drive_first_map(map_seed: int) -> void:
	var context := {"registry": _registry, "run_id": "fb23-c-first-map", "current_stage": 4, "map_seed": map_seed}
	_expect(_flow.prepare_new_run_map(_main, context), "first map must prepare before prologue completion")
	var rng_before: Dictionary = _flow.export_snapshot().get("gameplay_rng_state", {}).duplicate(true)
	_first_entry_arrivals.clear()
	_expect(_flow.begin_new_run_map(_main, _on_combat_arrival, context), "first map must enter without combat victory")
	var entry_id := str(_flow.get_selected_target_id())
	_expect(_flow.is_map_overlay_active(), "first title must show the fullscreen graph before automatic arrival")
	var route_aim_seen := false
	for _step in range(180):
		await _tick()
		route_aim_seen = route_aim_seen or int(_flow.get_phase()) == int(_flow.PHASE_ROUTE_AIM)
	_expect(not _flow.is_floor_reveal_pending(), "first title must finish its visible window")
	_expect(not _flow.is_active() and not route_aim_seen, "first title must automatically enter combat without ROUTE_AIM")
	_expect(_first_entry_arrivals.size() == 1 and str(_first_entry_arrivals[0].get("node_id", "")) == entry_id, "first title must dispatch the authored first combat exactly once")
	_expect(_flow.export_snapshot().get("gameplay_rng_state", {}) == rng_before, "first title completion or skip must preserve gameplay RNG")
	print("[FB23CFirstTitle] skip=%s route_aim=%s first_combat_transitions=%d rng_unchanged=true" % [_skip_titles, route_aim_seen, _first_entry_arrivals.size()])
	_flow.call("_reset_runtime_state")


func _drive_route(plan: Dictionary) -> void:
	# Start at the production battle-victory and legal route-selection boundaries.
	# No graph node, reveal timer, phase, or transition progress is injected.
	var started: bool = _flow.begin_vertical_slice(_main, _on_combat_arrival, {
		"registry": _registry, "run_id": "fb2-9-%d" % Time.get_ticks_usec(),
		"current_stage": 4, "map_seed": int(plan.seed),
	})
	_expect(started, "entry boss victory must start the production route")
	if not started:
		return
	# Stage-entry prewarm normally completes while the player aims. This replay
	# commits immediately, so drain that same production prewarm before selecting.
	for warm_step in range(4000):
		if bool(_flow.is_node_modal_render_context_ready()):
			print("[FloorEntryPrewarm] steps=%d" % warm_step)
			break
		_flow.prewarm_node_modal_render_modules_step()
		await process_frame
	_expect(bool(_flow.is_node_modal_render_context_ready()), "entry render prewarm must finish before scripted selection")
	for target_id: String in plan.path:
		var targets: Array = _flow.get_route_aim_targets()
		var target_index := -1
		for index in range(targets.size()):
			if str(targets[index].get("id", targets[index].get("node_id", ""))) == target_id:
				target_index = index
		_expect(target_index >= 0, "generated target must remain selectable: %s targets=%s" % [target_id, str(targets)])
		if target_index < 0:
			return
		_flow.call("_resolve_route_target", target_id)
		var entered_transition := str(_flow.get_phase_name()) == "MAP_TRANSITION"
		for _step in range(1800):
			await _tick()
			var phase := str(_flow.get_phase_name())
			entered_transition = entered_transition or phase == "MAP_TRANSITION"
			if entered_transition and phase != "MAP_TRANSITION":
				break
		_expect(entered_transition, "legal route selection must start MAP_TRANSITION")
		var phase := str(_flow.get_phase_name())
		_expect(phase in ["NODE_MODAL", "COMBAT"], "transition must reach its real node: %s" % phase)
		if phase == "NODE_MODAL":
			for _step in range(18):
				await _tick()
			var close := InputEventKey.new()
			close.keycode = KEY_ESCAPE
			close.pressed = true
			_main.call("_unhandled_input", close)
			_expect(str(_flow.get_phase_name()) == "ROUTE_AIM", "node-modal ESC must return through production input")
			_modal_returns += 1
		elif phase == "COMBAT":
			await _before_combat_return()
			_expect(_flow.prepare_vertical_slice_combat(_main, {"registry": _registry}), "combat victory must preserve and prepare the generated run")
			_expect(_flow.begin_vertical_slice(_main, _on_combat_arrival, {"registry": _registry}), "combat victory must re-enter ROUTE_AIM")
			_combat_returns += 1
		else:
			return


func _before_combat_return() -> void:
	# Derived input seals can exercise reward modals on this same generated route.
	pass


func _on_combat_arrival(encounter: Dictionary) -> void:
	_expect(not encounter.is_empty(), "combat arrival must deliver its authoritative encounter")
	_first_entry_arrivals.append(encounter)


func _tick() -> void:
	var before: Dictionary = _flow.get_floor_reveal_visual_model()
	if not _live and _flow.is_map_overlay_active():
		# The headless state leg supplies visibility; live mode exercises the
		# fullscreen draw hook through MainScene instead.
		_flow.call("_mark_new_run_map_visible")
	var delta := STEP
	if _hitch_titles and bool(before.get("pending", false)):
		var hitch_key := "%d:%s" % [int(before.get("target_floor", 0)), bool(before.get("active", false))]
		if not _hitches.has(hitch_key):
			_hitches[hitch_key] = true
			delta = 1.25
	_flow.update_selective(delta, _main)
	_frame += 1
	var model: Dictionary = _flow.get_floor_reveal_visual_model()
	var fade: Dictionary = _flow.get_map_transition_visual_model()
	var floor_number := int(model.get("target_floor", 0))
	var progress := float(model.get("progress", 0.0))
	var active := bool(model.get("active", false))
	var alpha := TitleCatalog.title_alpha(progress) if active else 0.0
	var blackout := float(_flow.get_fullscreen_fade_alpha())
	var effective := alpha * (1.0 - blackout)
	if bool(before.get("active", false)):
		var previous_floor := int(before.get("target_floor", 0))
		var previous_stats: Dictionary = _floor_stats.get(previous_floor, {})
		previous_stats["duration"] = float(previous_stats.get("duration", 0.0)) + minf(delta, 0.1)
		_floor_stats[previous_floor] = previous_stats
	if active:
		var stats: Dictionary = _floor_stats.get(floor_number, {})
		if floor_number != _previous_title_floor:
			stats["starts"] = int(stats.get("starts", 0)) + 1
		stats["visible_frames"] = int(stats.get("visible_frames", 0)) + (1 if effective > 0.001 else 0)
		stats["max_effective_alpha"] = maxf(float(stats.get("max_effective_alpha", 0.0)), effective)
		stats["obscured_frames"] = int(stats.get("obscured_frames", 0)) + (1 if alpha > 0.001 and blackout > 0.001 else 0)
		_floor_stats[floor_number] = stats
	_previous_title_floor = floor_number if active else 0
	if _skip_titles and active and progress >= 0.25:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		_main.call("_unhandled_input", click)
		_expect(not bool(_flow.is_floor_reveal_pending()), "skip press must finish title immediately")
		_skip_count += 1
	if _trace != null and (bool(before.get("pending", false)) or bool(model.get("pending", false)) or str(_flow.get_phase_name()) == "MAP_TRANSITION"):
		_trace.store_line(JSON.stringify({
			"frame": _frame, "phase": _flow.get_phase_name(), "target": _flow.get_selected_target_id(),
			"floor": floor_number, "pending": model.get("pending", false), "visible": active,
			"elapsed": progress * 2.0, "title_alpha": alpha, "blackout": blackout,
			"effective_alpha": effective, "segment": fade.get("segment", ""),
			"map_visible": fade.get("map_visible", false),
		}))
	if _live:
		# Only map frames are needed by this capture. They still traverse the
		# MainScene drawer; battle and loading art are outside this replay's scope.
		_main.visible = (str(_flow.get_phase_name()) == "MAP_TRANSITION" or _flow.is_map_overlay_active()) and bool(_flow.should_draw_fullscreen_map())
		_main.queue_redraw()
		await process_frame
		if active and floor_number in [1, 2, 3] and progress >= 0.5 and not _captures.has(floor_number):
			await RenderingServer.frame_post_draw
			var capture := _viewport.get_texture().get_image()
			var path := _output_dir.path_join("floor_%02d_title.png" % floor_number)
			_expect(capture != null and capture.get_size() == CAPTURE_SIZE, "capture must use acceptance resolution")
			if capture != null:
				_expect(capture.save_png(path) == OK, "capture must save")
				_captures[floor_number] = path
				print("[FloorEntryCapture] frame=%d floor=%d alpha=%.4f blackout=%.4f path=%s" % [_frame, floor_number, alpha, blackout, path])


func _prepare_main_scene() -> void:
	Engine.max_fps = 60
	if _live:
		DisplayServer.window_set_title("FB2-9 production floor entry title QA")
	var selection: Node = get_root().get_node_or_null("GameSelectionState")
	if selection != null:
		selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "Smasher"})
		selection.set_stage(4)
		selection.set_league_mode("champion")
		selection.request_skip_battle_logo_once()
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	_main.visible = false
	_main.set_process(false)
	_main.set_physics_process(false)
	_main.set_process_unhandled_input(false)
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.size = Vector2(CAPTURE_SIZE)
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_root().add_child(_container)
	_viewport = SubViewport.new()
	_viewport.size = CAPTURE_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_container.add_child(_viewport)
	_viewport.add_child(_main)
	_main.set_process(false)
	_main.set_physics_process(false)
	_main.set_process_unhandled_input(false)
	_registry = _main.get("gameplay_modules")
	_flow = _registry.get_instance("tower_ascent_flow_owner")
	for key in ["penguin_logo_intro", "stage_landing_intro", "stage_ball_spawn_intro"]:
		var module: Object = _registry.get_instance(key)
		if module != null:
			module.set("active", false)
	var warmup: Object = _registry.get_instance("battle_boot_warmup_controller")
	warmup.set("boot_warmup_finished", true)
	warmup.set("boot_warmup_step", 999)
	# 69bacd6f35 gates shell input on the first-frame preparation receipt too.
	# This fixture freezes normal processing and supplies its ready boot state.
	_main.get("_boot_frame_preparation").finished = true
	var battle_flow: Object = _registry.get_instance("battle_scene_flow_controller")
	battle_flow.set("_battle_initialized", true)
	battle_flow.set("_stage_landing_intro_started", true)
	battle_flow.set("_ball_spawn_intro_started", true)
	var spawn_intro: Object = _registry.get_instance("stage_ball_spawn_intro")
	spawn_intro.reset()
	spawn_intro.set("active", false)
	spawn_intro.set("overlay_active", false)
	_main.set("current_stage", 4)
	_main.set("selected_character_type", "smasher")
	_main.set("ball_active", false)
	_main.set("player_pos", Vector2(230.0, 680.0))
	_main.set("ball_pos", Vector2(307.5, 650.0))
	_main.set("ball_vel", Vector2.ZERO)
	await process_frame


func _verify_localization() -> void:
	var checked := 0
	for locale in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		var labels: Dictionary = {}
		for floor_number in range(1, 13):
			var title := TitleCatalog.floor_title(floor_number)
			_expect(not title.is_empty() and not title.contains("—"), "floor title must exist without em dash: %s %d" % [locale, floor_number])
			_expect(not labels.has(title), "floor titles must remain distinct: %s %d" % [locale, floor_number])
			labels[title] = true
			if locale == "ko":
				_expect(title == TitleCatalog.FLOOR_TITLES[floor_number], "Korean canonical floor title must remain unchanged")
			else:
				_expect(title != TitleCatalog.FLOOR_TITLES[floor_number], "floor title must resolve through the selected locale: %s %d" % [locale, floor_number])
			_expect(TitleCatalog.floor_label(floor_number).contains(str(floor_number)), "localized floor label must retain its number")
			checked += 1
	LanguageSettings.set_test_locale_override("ko")
	print("[FloorEntryLocalization] locales=7 titles=%d" % checked)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _trace != null:
		_trace.close()
		_trace = null
	if _flow != null:
		_flow.call("_reset_runtime_state")
	_flow = null
	if _registry != null:
		_registry.clear_all()
	_registry = null
	if is_instance_valid(_main):
		_main.set_script(null)
	_main = null
	if is_instance_valid(_container):
		_container.queue_free()
	_container = null
	_viewport = null
	FeatureFlags.debug_clear_vertical_slice_override()
	LanguageSettings.set_test_locale_override("")
	for _frame_index in range(3):
		await process_frame
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("tower_floor_entry_title_production_smoke: ok")
	quit(0 if _failures.is_empty() else 1)
