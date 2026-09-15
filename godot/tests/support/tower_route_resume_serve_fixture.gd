extends SceneTree

const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Entry := preload("res://scripts/tower_ascent/tower_ascent_resume_entry.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
var _mode := ""
var _token := ""
var _checks := 0
var _failures: Array[String] = []
var _writer := false
var _checkpoint := false

class UnsyncedRoute:
	extends "res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd"
	func _reset_owner_ball_interpolation() -> void: pass

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--s9-mode="): _mode = argument.trim_prefix("--s9-mode=")
		if argument.begins_with("--s9-token="): _token = argument.trim_prefix("--s9-token=")
	if not _token.begins_with("tower_s9_") or OS.get_user_data_dir().get_file() != _token:
		quit(1); return
	_writer = _mode in ["normal", "checkpoint_write"]
	_checkpoint = _mode.begins_with("checkpoint_")
	call_deferred("_run")

func _run() -> void:
	# The control starts in an ordinary battle, then uses the production victory
	# handoff. A new Tower run would instead stop at its start-card/map gate.
	Flags.debug_set_vertical_slice_enabled(not _writer)
	print("S9_CHILD_BEGIN mode=%s pid=%d userdir=%s" % [_mode, OS.get_process_id(), OS.get_user_data_dir()])
	var selection := root.get_node("GameSelectionState")
	var entry := Entry.new()
	if _writer:
		selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "스매셔"} if _checkpoint else {"id": "viper", "runtime_id": "viper", "name": "격령사"})
		selection.set_stage(1 if _checkpoint else 2)
		selection.set_league_mode("champion")
		selection.tower_map_seed = Arrival.find_initial_route_seed("guardian_spring")
		selection.tower_map_seed_available = true
	else:
		entry.inspect_slot(OS.get_user_data_dir().path_join("s9_checkpoint_resume.cfg" if _checkpoint else "s9_boundary.cfg"))
		_expect(entry.has_save() and entry.install(selection), "disk resume installed before bootstrap")
		if not _failures.is_empty(): _finish(); return
	selection.request_skip_battle_logo_once()
	_expect(change_scene_to_file("res://scenes/main.tscn") == OK, "production main scene")
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		if not _writer and entry.state in ["active", "failed"]: break
		if _writer and current_scene != null and current_scene._is_boot_warmup_finished() and current_scene._is_battle_initialized():
			var battle_flow: Object = current_scene.gameplay_modules.get_instance("battle_scene_flow_controller")
			if bool(battle_flow.get("_stage_landing_intro_started")) and int(current_scene.get("ball_interp_last_physics_usec")) > 0: break
		await process_frame
	_expect(current_scene != null and current_scene._is_boot_warmup_finished(), "actual boot completed")
	if not _writer: _expect(entry.state == "active", "resume activated: " + entry.failure_reason)
	if not _failures.is_empty(): _finish(); return
	var owner := current_scene
	var registry: Object = owner.gameplay_modules
	var flow: Object = registry.get_instance("tower_ascent_flow_owner")
	if _mode == "checkpoint_read":
		var transition: Object = registry.get_instance("battle_scene_match_event_driver")
		if DisplayServer.get_name() == "headless":
			# No framebuffer is drawn headlessly. Only acknowledge the loading
			# presentation barrier; production loading/owner restore still run.
			transition.set("_stage_transition_loading_drawn_once", true)
			print("S9_HEADLESS_LOADING_DRAW_ACK")
		var restore_deadline := Time.get_ticks_msec() + 60000
		while Time.get_ticks_msec() < restore_deadline and (flow.combat_checkpoint_gate.has_restore() or transition.is_stage_transition_loading_active()):
			await process_frame
		_expect(not flow.combat_checkpoint_gate.has_restore() and not transition.is_stage_transition_loading_active(), "checkpoint production loading finished")
	for frame in range(25): await process_frame
	print("S9_POST_BOOT " + JSON.stringify(_fields(owner, registry)))
	# Freeze only automatic ticking while deterministic production calls inspect
	# the same owner/registry; rendering remains enabled for Vulkan captures.
	owner.set_process(false)
	owner.set_physics_process(false)
	if not _writer and OS.get_environment("S9_REVERSE") == "interpolation":
		flow.get("_route_serve_runtime").cancel()
		flow.set("_route_serve_runtime", UnsyncedRoute.new())
	if _writer or _checkpoint:
		Flags.debug_set_vertical_slice_enabled(true)
		if _mode == "checkpoint_write":
			await preload("res://tests/support/tower_route_resume_checkpoint_probe.gd").new().write(self, owner, registry, flow, _expect)
		if _mode == "checkpoint_read":
			_expect(registry.get_instance("match_score_state").boss_score == 1, "fresh checkpoint restores accepted score")
			_expect(is_equal_approx(registry.get_instance("active_item_runtime").effect_controller.milk_bottle_scale, 1.2), "checkpoint restores non-default scale")
		registry.get_instance("battle_scene_effects_update_driver").update_effects(owner, registry, 1.0 / 60.0)
		if not _checkpoint:
			flow.call("_reset_runtime_state", true)
			_expect(flow.prepare_vertical_slice_combat(owner, {"registry": registry, "current_stage": 2, "map_seed": selection.tower_map_seed}), "normal Tower combat prepared")
			flow.configure_ember_battle(registry, owner)
		var score: Object = registry.get_instance("match_score_state")
		_expect(score.is_ember_mode() == Flags.is_ember_rules_enabled(), "actual battle score rules match Ember lane")
		print("S9_SCORE_RULES mode=%s ember=%s goal=%s restored_boss_score=%s" % [_mode, score.is_ember_mode(), score.get_win_goal(), score.boss_score])
		var score_events: Object = registry.get_instance("battle_scene_match_event_driver")
		for point in range(score.get_win_goal()): score_events.handle_score_event("player", owner, registry)
		_expect(score.is_match_won(), "production accepted scores reach victory")
		# Reward presentation is outside this diagnostic. Invoke its real finish
		# callback after an accepted victory, retaining the actual combat owners.
		registry.get_instance("battle_scene_match_flow_driver").call("_continue_after_victory_presentation", registry, Callable(), owner)
		_expect(flow.get_phase_name() == "ROUTE_AIM", "normal victory finish opens map")
	if _mode == "normal":
		print("S9_NORMAL_TARGETS seed=%s targets=%s" % [selection.tower_map_seed, flow.get_route_aim_targets()])
		var target_id := ""
		for target: Dictionary in flow.get_route_aim_targets():
			if str(target.get("kind", "")) == "guardian_spring": target_id = str(target.id)
		_expect(not target_id.is_empty(), "connected guardian spring node")
		flow.call("_resolve_route_target", target_id)
		for frame in range(360): flow.update_selective(1.0 / 60.0, owner)
		_expect(flow.get_phase_name() == "NODE_MODAL", "actual stable node boundary")
		var snapshot: Dictionary = flow.export_persistable_snapshot()
		var store := Store.new()
		store.set_save_path(OS.get_user_data_dir().path_join("s9_boundary.cfg"))
		_expect(bool(store.save(selection.get_selection(), snapshot).get("ok", false)), "stable boundary durable on disk")
		var meta := ConfigFile.new()
		meta.set_value("normal", "pid", OS.get_process_id())
		meta.save("user://s9_normal.cfg")
	if not _checkpoint:
		_expect(flow.get_phase_name() == "NODE_MODAL", "same stable node before route")
		_expect(bool(flow.call("_enter_route_aim")), "shared route entry")
	if _mode == "resume" and OS.get_environment("S9_REVERSE") == "radius": owner.set("ball_size", 400.0)
	var fields := _fields(owner, registry)
	print("S9_FIRST_SERVE mode=%s fields=%s" % [_mode, JSON.stringify(fields)])
	print("S9_INTERPOLATION_BEFORE mode=%s previous=%s last_physics_usec=%s reset=%s" % [_mode, owner.get("ball_pos_prev"), owner.get("ball_interp_last_physics_usec"), owner.get("ball_interp_reset_requested")])
	var proof := ConfigFile.new()
	var fields_path := "user://s9_checkpoint_fields.cfg" if _checkpoint else "user://s9_fields.cfg"
	if _writer:
		proof.set_value("owner", "fields", fields)
		proof.save(fields_path)
	else:
		proof.load(fields_path)
		var normal: Dictionary = proof.get_value("owner", "fields", {})
		var diff := {}
		for key: String in fields:
			if fields[key] != normal.get(key): diff[key] = {"normal": normal.get(key), "resume": fields[key]}
		print("S9_OWNER_DIFF " + JSON.stringify(diff))
		_expect(diff.is_empty(), "normal/resume first-serve owner parity")
	_expect(is_equal_approx(float(owner.get("ball_size")), 28.6), "first-serve production ball size")
	_contact_probes(owner, registry, flow)
	await _flight(owner, registry, flow)
	_finish()

func _flight(owner: Object, registry: Object, flow: Object) -> void:
	var route: Object = flow.get("_route_serve_runtime")
	var targets: Array[Dictionary] = flow.get_route_aim_targets()
	_expect(not targets.is_empty(), "real route target exists")
	if targets.is_empty(): return
	var target: Dictionary = targets[0]
	# A calm roll is a production-supported scenario. Control wind and gameplay
	# RNG equally so the differential tests isolate resume state, not aiming.
	var calm := preload("res://scripts/tower_ascent/tower_ascent_route_wind_policy.gd").calm_model()
	route.set("_wind_model", calm)
	flow.set("_route_wind_model", calm)
	seed(912)
	var waiting_builder: Object = registry.get_instance("battle_draw_context")
	var waiting_context: Dictionary = waiting_builder.build_scene_context(owner, Vector2.ZERO, registry)
	var waiting_draw: Dictionary = waiting_builder.build_ball_draw(waiting_context, {"round_state": registry.get_instance("round_flow_state")})
	var origin: Vector2 = waiting_draw.draw_pos
	var direction: Vector2 = (target.position - origin).normalized()
	route.set("_aim_angle_degrees", rad_to_deg(atan2(direction.x, -direction.y)))
	route.call("_serve_live_ball")
	_expect(route.is_ball_in_flight(), "production first serve launches")
	print("S9_LAUNCH mode=%s size=%s velocity=%s nominal_speed=%s boost=%s effective_speed=%s" % [_mode, owner.get("ball_size"), owner.get("ball_vel"), owner.get("ball_vel").length() * 60.0, owner.get("ball_impact_boost"), owner.get("ball_vel").length() * 60.0 * owner.get("ball_impact_boost")])
	var trace: Array[Dictionary] = []
	var pickups: Array[Dictionary] = []
	var max_render_gap := 0.0
	if OS.get_environment("S9_VISUAL") == "1":
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(2020, 1246)
		root.content_scale_size = root.size
	for frame in range(240):
		var before: Vector2 = owner.get("ball_pos")
		var outcome: Dictionary = route.update(1.0 / 60.0, targets, pickups)
		if outcome.status == "hit":
			_expect(flow.call("_begin_route_target_arrival_flash", str(outcome.target_id)), "real node-hit presentation accepts physical contact")
		var draw_builder: Object = registry.get_instance("battle_draw_context")
		var draw_context: Dictionary = draw_builder.build_scene_context(owner, Vector2.ZERO, registry)
		var draw_deps: Dictionary = draw_builder.build_scene_deps(registry, registry.get_instance("battle_feedback_state"), null, draw_context)
		var draw: Dictionary = draw_builder.build_ball_draw(draw_context, draw_deps)
		var render_gap: float = draw.draw_pos.distance_to(owner.get("ball_pos"))
		max_render_gap = maxf(max_render_gap, render_gap)
		trace.append({"frame": frame, "before": before, "position": owner.get("ball_pos"), "velocity": owner.get("ball_vel"), "outcome": outcome, "render": draw.draw_pos, "gap": render_gap, "previous": owner.get("ball_pos_prev"), "last_physics_usec": owner.get("ball_interp_last_physics_usec"), "fraction": Engine.get_physics_interpolation_fraction()})
		if frame % 12 == 0: print("S9_RENDER mode=%s frame=%d physics=%s render=%s gap=%s previous=%s last_physics_usec=%s fraction=%s reset=%s" % [_mode, frame, owner.get("ball_pos"), draw.draw_pos, render_gap, owner.get("ball_pos_prev"), owner.get("ball_interp_last_physics_usec"), Engine.get_physics_interpolation_fraction(), owner.get("ball_interp_reset_requested")])
		# The actual drawer consumes this one-frame reset after submission.
		preload("res://scripts/ball/ball_render_interpolation.gd").consume_reset_on_owner(owner)
		if OS.get_environment("S9_VISUAL") == "1":
			owner.queue_redraw()
			await RenderingServer.frame_post_draw
			if frame % 12 == 0 or frame >= 28 or outcome.status == "hit":
				var image := root.get_texture().get_image()
				var path := OS.get_user_data_dir().path_join("%s_f%03d.png" % [_mode, frame])
				_expect(image.save_png(path) == OK, "real framebuffer captured")
		if outcome.status == "hit":
			print("S9_HIT mode=%s frame=%d position=%s target=%s distance=%f radius=%f" % [_mode, frame, owner.get("ball_pos"), outcome.target_id, owner.get("ball_pos").distance_to(target.position), float(target.hit_radius) + float(owner.get("ball_size")) * 0.5])
			break
	if OS.get_environment("S9_VISUAL") == "1" and flow.is_route_arrival_flash_active():
		flow.update_selective(0.12, owner)
		owner.queue_redraw()
		await RenderingServer.frame_post_draw
		_expect(root.get_texture().get_image().save_png(OS.get_user_data_dir().path_join(_mode + "_arrival.png")) == OK, "production node-hit flash framebuffer")
	var trace_file := FileAccess.open(OS.get_user_data_dir().path_join(_mode + "_flight.json"), FileAccess.WRITE)
	trace_file.store_string(JSON.stringify(trace, "\t"))
	trace_file.close()
	_expect(not trace.is_empty() and trace.back().outcome.status == "hit", "first route reaches a real node")
	print("S9_MAX_RENDER_GAP mode=%s gap=%s" % [_mode, max_render_gap])
	_expect(max_render_gap <= 16.0, "render remains within one real physics step")
	_expect(registry.get_instance("ball_motion_stepper") == route.get("_motion_stepper"), "production motion owner used")
	var physics_trace: Array = []
	for point: Dictionary in trace: physics_trace.append([point.position, point.velocity, point.outcome])
	var parity := ConfigFile.new()
	var trace_path := "user://s9_checkpoint_trace.cfg" if _checkpoint else "user://s9_trace.cfg"
	if _writer:
		parity.set_value("trace", "physics", physics_trace)
		parity.save(trace_path)
	else:
		parity.load(trace_path)
		_expect(physics_trace == parity.get_value("trace", "physics", []), "entire first-flight physics parity")

func _contact_probes(owner: Object, registry: Object, flow: Object) -> void:
	var route: Object = flow.get("_route_serve_runtime")
	var radius: float = route.call("_ball_radius")
	var pickups: Array[Dictionary] = [
		{"id": "inside", "position": Vector2(380, 400 + 10 + 14.3 - 0.1), "hit_radius": 10.0},
		{"id": "outside", "position": Vector2(380, 400 + 10 + 14.3 + 0.1), "hit_radius": 10.0},
		{"id": "far180", "position": Vector2(380, 580), "hit_radius": 10.0},
	]
	var contacts: Array = route.call("_find_hit_pickup_ids", Vector2(370, 400), Vector2(390, 400), radius, pickups)
	_expect(contacts == ["inside"], "pickup admits only normal collision radius")
	print("S9_PICKUP mode=%s radius=%s contacts=%s" % [_mode, radius, contacts])
	var context: Dictionary = route.call("_build_route_motion_context")
	var installation := [{"rect": Rect2(300, 360, 160, 20)}]
	# Existing installations may persist in item owners; the route intentionally
	# excludes them from its motion context. Inverse imports that forbidden data.
	if OS.get_environment("S9_REVERSE") == "installation": context["trampolines"] = installation
	var motion: Object = registry.get_instance("ball_motion_stepper")
	var result: Dictionary = motion.step(Vector2(380, 330), Vector2(0, 60), Vector2.DOWN * 6.85, context)
	_expect(result.event == "none", "route has zero invisible installation collisions")
	# Probe the real paddle preserved by the combat checkpoint, including a
	# Stage 1 paddle centered at x=500 before the route returns to width 760.
	var paddle_center_x := Vector2(context.player_pos).x + Vector2(context.player_paddle_size).x * 0.5
	var paddle: Dictionary = motion.step(Vector2(paddle_center_x, 660), Vector2(0, 50), Vector2.DOWN * 6.85, context)
	_expect(paddle.event == "player_paddle", "only real bottom player paddle collides")
	print("S9_COLLISION mode=%s installation=%s paddle=%s size=%s" % [_mode, result.event, paddle.event, owner.get("ball_size")])

func _fields(owner: Object, registry: Object) -> Dictionary:
	var result := {}
	for key in ["ball_size", "ball_impact_boost", "ball_vel", "player_pos", "player_paddle_width", "player_paddle_height"]:
		result[key] = owner.get(key)
	var effects: Object = registry.get_instance("active_item_runtime").effect_controller
	if effects == null:
		_expect(false, "production active-item effect owner initialized")
		return result
	for property: Dictionary in effects.get_property_list():
		var key := str(property.name)
		if key.ends_with("_particles"): continue # presentation RNG is not checkpointed
		if key.contains("scale") or key.contains("stopwatch") or key.contains("brick") or key.contains("trampoline"):
			var value: Variant = effects.get(key)
			if not value is Object: result["effects." + key] = value
	return result

func _finish() -> void:
	print("S9_CHILD_CHECKS mode=%s assertions=%d failures=%s" % [_mode, _checks, JSON.stringify(_failures)])
	print("S9_CHILD_DONE mode=%s failures=%d" % [_mode, _failures.size()])
	if current_scene != null:
		var scene := current_scene
		var registry: Object = scene.get("gameplay_modules")
		if registry != null:
			var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner")
			if flow != null: flow.call("_reset_runtime_state")
			registry.clear_all()
		current_scene = null
		scene.queue_free()
		for frame in range(4): await process_frame
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if _failures.is_empty() else 1)

func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)
