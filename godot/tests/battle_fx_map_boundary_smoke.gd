extends SceneTree

# Production host creation, accepted final score, map transition and route draw.
# Tower acceptance/scoreboard presentation are fixtures, not a full playthrough.
const MatchFlow := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const TowerFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const DetachedRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const EffectsDrawer := preload("res://scripts/core/battle_playfield_effects_drawer.gd")
const Stage1Actor := preload("res://scripts/stages/stage1/stage1_actor_renderer.gd")
const HermesRenderer := preload("res://scripts/items/mythic_item_hermes_field_renderer.gd")
const HermesState := preload("res://scripts/items/hermes_shoes_state.gd")
const Electrocution := preload("res://scripts/effects/boss_electrocution_field_fx_host.gd")
const MolotovRenderer := preload("res://scripts/items/active_item_throw_molotov_renderer.gd")

var _failures: Array[String] = []
var _rows: Array[Dictionary] = []
var _output_dir := "res://.tmp/battle_fx_map_boundary"


class FlowFixture:
	extends RefCounted
	var calls := 0
	func begin_vertical_slice(_owner: Object, _finish: Callable, _context: Dictionary = {}) -> bool:
		calls += 1
		return true


class RegistryFixture:
	extends RefCounted
	var modules: Dictionary = {}
	func get_instance(key: String) -> Object:
		return modules.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)


const Stage2Actor := preload("res://scripts/stages/stage2/stage2_actor_renderer.gd")
const IdlePaths := preload("res://scripts/resources/battle_smasher_sprite_paths.gd")


class DrawCanvas:
	extends Node2D
	var actor: Object
	var registry: Object
	var context: Dictionary = {}
	var mode := "player"
	var drawer := EffectsDrawer.new()
	var draws := 0
	func _draw() -> void:
		draws += 1
		if mode == "player":
			actor.player_renderer.draw(self, context, Vector2.ZERO)
		elif mode == "route":
			drawer.draw_tower_route_player(self, registry, {"current_stage": 2}, context)


const SceneDrawer := preload("res://scripts/core/battle_playfield_scene_drawer.gd")
const ScoreEvent := preload("res://scripts/core/match_score_event_controller.gd")
const ScoreState := preload("res://scripts/core/match_score_state.gd")
const FrameFlow := preload("res://scripts/core/battle_frame_flow_controller.gd")
const EffectsUpdate := preload("res://scripts/effects/battle_effects_update_controller.gd")
const Supply := preload("res://scripts/characters/commando_supply_drop_state.gd")
const Warp := preload("res://scripts/characters/smasher_warp_gate_state.gd")
const Wheel := preload("res://scripts/characters/smasher_wheel_state.gd")
const Phantom := preload("res://scripts/characters/smasher_void_phantom_state.gd")
const Meteor := preload("res://scripts/characters/smasher_overdrive_state.gd")
const Plasma := preload("res://scripts/characters/smasher_plasma_state.gd")
const Viper := preload("res://scripts/characters/viper_skill_runtime.gd")


class ScoreboardFixture:
	extends RefCounted
	var starts := 0
	var finished := false
	func start(_player: int, _boss: int, match_finished: bool, _side: String) -> void:
		starts += 1
		finished = match_finished
	func is_active() -> bool:
		return starts > 0


class AuditCanvas:
	extends Node2D
	var render_callback: Callable
	var draw_count := 0
	func _draw() -> void:
		draw_count += 1
		if render_callback.is_valid():
			render_callback.call(self)


const MatchEvent := preload("res://scripts/core/battle_scene_match_event_driver.gd")

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	TowerFlags.debug_set_vertical_slice_enabled(true)
	_output_dir += "/%s_%d" % [DisplayServer.get_name(), OS.get_process_id()]
	DirAccess.make_dir_recursive_absolute(_output_dir)
	get_root().size = Vector2i(760, 750)
	get_root().content_scale_size = Vector2i(760, 750)
	RenderingServer.set_default_clear_color(Color(0.10, 0.12, 0.16))
	for kind: String in ["hermes", "electrocution", "molotov", "firearm"]:
		await _probe(kind)
	for nested: bool in [false, true]:
		await _rain_probe(nested)
	await _web_probe()
	for kind: String in ["supply", "warp", "wheel", "phantom", "meteor_linger", "meteor_locked", "plasma", "chaos", "emp"]:
		await _extended_probe(kind)
	var file := FileAccess.open(_output_dir.path_join("results.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"rows": _rows, "failures": _failures}, "\t"))
	file.close()
	TowerFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("battle_fx_map_boundary_smoke: cases=%d captures=%s" % [_rows.size(), _output_dir])
		print("battle_fx_map_boundary_smoke: ok")
		quit(0)
	else:
		for message: String in _failures:
			push_error(message)
		quit(1)


func _probe(kind: String) -> void:
	var owner := Node2D.new()
	owner.name = "BoundaryAuditOwner"
	get_root().add_child(owner)
	var nested := Node2D.new()
	nested.name = "PlayfieldCanvas"
	owner.add_child(nested)
	var actor: Object = Stage1Actor.new()
	var registry := RegistryFixture.new()
	var flow := FlowFixture.new()
	registry.modules = {"tower_ascent_flow_owner": flow, "stage1_actor_renderer": actor}
	var renderer: Object = null
	var host: Node = null
	if kind == "hermes":
		renderer = HermesRenderer.new()
		var state: Object = HermesState.new()
		state.player_center = Vector2(380, 640)
		state.player_size = Vector2(155, 50)
		state.last_move_delta_x = 13.0
		renderer.draw_hermes_shoes_effect(nested, Vector2.ZERO, state, true, 24.0, 2.0)
		await process_frame
		renderer.draw_hermes_shoes_effect(nested, Vector2.ZERO, state, true, 24.0, 2.0)
		host = DetachedRegistry.find_host(nested, "MythicHermesShoesFxHost")
	elif kind == "electrocution":
		Electrocution.drive_from_context(nested, Vector2(380, 180), {
			"boss_electric_stun_active": true, "game_offset": Vector2.ZERO,
			"render_scale": 1.0, "status_boss_stun_ratio": 1.0,
		})
		await process_frame
		host = DetachedRegistry.find_host(nested, Electrocution.HOST_NAME)
	elif kind == "molotov":
		renderer = MolotovRenderer.new()
		renderer._sync_molotov_fx_hosts(nested, [], Vector2.ZERO)
		await process_frame
		renderer._sync_molotov_fx_hosts(nested, [{
			"zone_id": 1, "position": Vector2(380, 320), "width": 180.0,
			"height": 60.0, "duration_frames": 600.0,
			"max_duration_frames": 600.0, "age_frames": 30.0,
		}], Vector2.ZERO)
		var hosts: Array = renderer.get("_molotov_fx_hosts")
		host = hosts[0]
	else:
		renderer = actor.get("commando_firearm_renderer")
		var context := {"commando_firearm_lingering_effects": [{
			"pos": Vector2(380, 320), "kind": "fire_zone", "width": 150.0, "height": 60.0,
		}]}
		renderer._sync_fx_host(nested, renderer.build_draw_items(context), Vector2.ZERO, context)
		await process_frame
		host = nested.get_node_or_null("CommandoFirearmFxHost")
	await create_timer(0.40).timeout
	if host == null:
		_failures.append(kind + ": production creation failed")
		owner.free()
		return
	var initial_id := host.get_instance_id()
	var before := _snapshot(host)
	_expect(bool(before["visible"]), kind + ": activation must be visible")
	if kind == "hermes":
		_expect(DetachedRegistry.has_registered_target(host, nested), "Hermes host must register its nested canvas before the map boundary")
		var unrelated := Node2D.new()
		get_root().add_child(unrelated)
		_expect(DetachedRegistry.tear_down_from_canvas(unrelated, false) == 0 and bool(_snapshot(host)["visible"]), "unrelated canvas cleanup must preserve Hermes presentation")
		unrelated.free()
	await _capture(kind + "_before")
	var started: bool = MatchFlow.new()._try_start_tower_ascent_vertical_slice(registry, Callable(), owner)
	_expect(started and flow.calls == 1, kind + ": real match-flow boundary must execute once")
	var after_boundary := _snapshot(host)
	# Mirrors the ROUTE_AIM production renderer's cleanup branch. Empty context
	# stops before drawing the player; it does not bypass transient cleanup.
	EffectsDrawer.new().draw_tower_route_player(nested, registry, {"current_stage": 1}, {})
	await create_timer(2.0).timeout
	var after_route := _snapshot(host)
	_expect(not bool(after_route["visible"]), kind + ": map must retire field FX")
	var residual_image: Image = await _capture(kind + "_after_2s")
	_expect(host.get_instance_id() == initial_id, kind + ": map cleanup must preserve warmed host")
	host.call("tear_down", false)
	await process_frame
	await process_frame
	var clean_image: Image = await _capture(kind + "_clean")
	_expect(_changed_pixels(residual_image, clean_image) <= 0, kind + ": map pixels must equal clean canvas")
	var row := {
		"kind": kind,
		"before": before, "after_boundary": after_boundary,
		"after_route_2s": after_route, "after_explicit_cleanup": _snapshot(host),
		"changed_pixels_after_vs_clean": _changed_pixels(residual_image, clean_image),
	}
	_rows.append(row)
	print("FX_MAP_CHECK ", JSON.stringify(row))
	DetachedRegistry.tear_down_from_canvas(owner, true)
	owner.queue_free()
	await process_frame
	await process_frame

func _setup() -> Dictionary:
	var owner := Node2D.new()
	get_root().add_child(owner)
	var canvas := DrawCanvas.new()
	owner.add_child(canvas)
	var actor: Object = Stage2Actor.new()
	var registry := RegistryFixture.new()
	registry.modules = {"tower_ascent_flow_owner": FlowFixture.new(), "stage1_actor_renderer": actor}
	canvas.actor = actor
	canvas.registry = registry
	canvas.context = {
		"player_pos": Vector2(302.5, 640), "player_paddle_size": Vector2(155, 50),
		"player_sprite_draw_size": Vector2(160, 160), "selected_character_type": "smasher",
		"player_idle_sprite_texture": load(IdlePaths.PLAYER_IDLE_SPRITE_PATH),
		"player_idle_grid_cols": 4, "player_idle_grid_rows": 2, "player_idle_frame_count": 8,
		"player_idle_frame": 0, "player_idle_cell_width": 160.0, "player_idle_cell_height": 160.0,
		"render_scale": 1.0, "game_offset": Vector2.ZERO, "game_size": Vector2(760, 750),
		"weather_type": "rain", "weather_event_active": true,
	}
	return {"owner": owner, "canvas": canvas, "actor": actor, "registry": registry}

func _redraw(canvas: DrawCanvas, samples: int) -> void:
	for sample in range(samples):
		canvas.context["current_msec"] = 1000 + canvas.draws * 250
		canvas.queue_redraw()
		await process_frame
		await process_frame

func _rain_snapshot(host: Node) -> Dictionary:
	var result := _snapshot(host)
	result["wetness"] = host.call("get_wetness")
	result["layers"] = host.call("get_layer_status")
	return result

func _rain_probe(nested_boundary: bool) -> void:
	var fixture := _setup()
	var owner: Node = fixture["owner"]
	var canvas: DrawCanvas = fixture["canvas"]
	var registry: Object = fixture["registry"]
	await _redraw(canvas, 6)
	var host := DetachedRegistry.find_host(canvas, "PlayerRainWetnessFxHost")
	if host == null:
		_failures.append("rain: actual player draw did not create host")
		owner.free()
		return
	var label := "rain_nested" if nested_boundary else "rain_direct"
	var before := _rain_snapshot(host)
	_expect(bool(before["visible"]) and float(before["wetness"]) > 0.99, label + ": must start fully wet")
	await _capture(label + "_before")
	# Direct proves the existing fallback; nested mirrors the playfield owner split.
	var boundary_owner: Node = owner if nested_boundary else canvas
	_expect(MatchFlow.new()._try_start_tower_ascent_vertical_slice(registry, Callable(), boundary_owner), label + ": boundary")
	var after_boundary := _rain_snapshot(host)
	_expect(not bool(after_boundary["visible"]) and float(after_boundary["wetness"]) == 0.0, label + ": direct and nested boundaries retire rain")
	canvas.mode = "route"
	await _redraw(canvas, 6)
	var after_route := _rain_snapshot(host)
	_expect(not bool(after_route["visible"]) and float(after_route["wetness"]) == 0.0, label + ": route draw must not reactivate wetness")
	await _capture(label + "_route")
	# NODE_MODAL does not call the route-player draw: remove immediate commands,
	# then leave the detached host untouched for two real seconds.
	canvas.mode = "none"
	await _redraw(canvas, 1)
	await create_timer(2.0).timeout
	var after_modal := _rain_snapshot(host)
	var residue: Image = await _capture(label + "_modal_2s")
	_expect(not bool(after_modal["visible"]), label + ": modal must stay clear without further draws")
	host.call("tear_down", false)
	var clean: Image = await _capture(label + "_clean")
	_expect(_changed_pixels(residue, clean) <= 0, label + ": no residue pixels")
	# Negative control: reset plus a dry route context must not reactivate.
	canvas.context["weather_type"] = ""
	canvas.context["weather_event_active"] = false
	canvas.mode = "route"
	await _redraw(canvas, 6)
	var dry_control := _rain_snapshot(host)
	_expect(not bool(dry_control["visible"]) and float(dry_control["wetness"]) == 0.0, label + ": reset and dry-context control")
	var row := {"kind": label, "before": before, "after_boundary": after_boundary,
		"after_route": after_route, "after_modal_2s": after_modal, "dry_control": dry_control,
		"residual_pixels": _changed_pixels(residue, clean)}
	_rows.append(row)
	print("FX_MAP_CHECK ", JSON.stringify(row))
	owner.free()
	await process_frame

func _web_probe() -> void:
	var fixture := _setup()
	var owner: Node = fixture["owner"]
	var canvas: DrawCanvas = fixture["canvas"]
	canvas.mode = "none"
	canvas.context["weather_type"] = ""
	canvas.context["weather_event_active"] = false
	var registry: Object = fixture["registry"]
	var actor: Object = fixture["actor"]
	var renderer: Object = actor.get("variant_boss_renderer")
	renderer.prewarm_assets()
	var traps := [{"pos": Vector2(380, 620), "radius": 65.0, "remaining": 4.0,
		"expand": 0.0, "visual_rotation": 0.31, "rage": false, "golden": false}]
	renderer._sync_arachne_web_texture_host(canvas, canvas.context, traps, Vector2.ZERO)
	await process_frame
	var host: Node = renderer.get("_arachne_web_fx_host")
	var host_id := host.get_instance_id()
	var before := _snapshot(host)
	_expect(bool(before["visible"]), "web: actual host must activate")
	await _capture("web_before")
	_expect(MatchFlow.new()._try_start_tower_ascent_vertical_slice(registry, Callable(), owner), "web: boundary")
	await create_timer(2.0).timeout
	var boundary_only := _snapshot(host)
	var residue: Image = await _capture("web_boundary_only_2s")
	_expect(not bool(boundary_only["visible"]), "web: map must clean even without route draw")
	canvas.mode = "route"
	await _redraw(canvas, 2)
	var after_route := _snapshot(host)
	_expect(not bool(after_route["visible"]) and host.get_parent() == null, "web: actual route cleanup hides and detaches")
	canvas.mode = "none"
	await _redraw(canvas, 1)
	var clean: Image = await _capture("web_after_route_clean")
	# Reattach while suspended: a stale trap snapshot cannot reveal the host.
	renderer._sync_arachne_web_texture_host(canvas, canvas.context, traps, Vector2.ZERO)
	_expect(not host.is_visible_in_tree(), "web: stale map sync stays hidden")
	MatchEvent.new()._reset_ball(owner, registry)
	# A real next-round reset permits the same warmed pool to render again.
	renderer._sync_arachne_web_texture_host(canvas, canvas.context, traps, Vector2.ZERO)
	_expect(host.get_instance_id() == host_id and host.is_visible_in_tree(), "web: retained pool must reuse")
	_expect(MatchFlow.new()._try_start_tower_ascent_vertical_slice(registry, Callable(), owner), "web: second map boundary")
	var second_map := _snapshot(host)
	_expect(not bool(second_map["visible"]), "web: reused host is still covered by automatic registration")
	var second_map_image: Image = await _capture("web_second_map")
	_expect(_changed_pixels(residue, clean) <= 0 and _changed_pixels(second_map_image, clean) <= 0, "web: no residue pixels")
	var row := {"kind": "arachne_web", "before": before, "boundary_only_2s": boundary_only,
		"after_route": after_route, "second_map": second_map,
		"residual_pixels_without_route": _changed_pixels(residue, clean),
		"second_map_pixels": _changed_pixels(second_map_image, clean)}
	_rows.append(row)
	print("FX_MAP_CHECK ", JSON.stringify(row))
	renderer.clear_transient_canvas_items()
	owner.free()
	await process_frame

func _draw_once(canvas: AuditCanvas) -> void:
	canvas.queue_redraw()
	await process_frame
	await process_frame

func _extended_probe(kind: String) -> void:
	var owner := Node2D.new()
	get_root().add_child(owner)
	var canvas := AuditCanvas.new()
	owner.add_child(canvas)
	var registry := RegistryFixture.new()
	var actor: Object = Stage1Actor.new()
	var effects := EffectsDrawer.new()
	var scene := SceneDrawer.new()
	var now := Time.get_ticks_msec()
	var draw_context := {"selected_character_type": "smasher", "character_type": "smasher",
		"player_pos": Vector2(302.5, 640), "player_paddle_size": Vector2(155, 50),
		"player_sprite_draw_size": Vector2(160, 160), "game_offset": Vector2.ZERO,
		"render_scale": 1.0, "game_size": Vector2(760, 750),
		"player_idle_sprite_texture": load(IdlePaths.PLAYER_IDLE_SPRITE_PATH),
		"player_idle_grid_cols": 4, "player_idle_grid_rows": 2, "player_idle_frame_count": 8,
		"player_idle_cell_width": 160.0, "player_idle_cell_height": 160.0,
		"current_msec": now, "ball_active": false, "waiting_for_serve": false}
	# Retain draw owners just as GameplayModuleRegistry does in the real scene.
	# Replacing the canvas callback must not retire a renderer as a side effect.
	registry.modules = {"tower_ascent_flow_owner": FlowFixture.new(), "stage1_actor_renderer": actor,
		"battle_playfield_scene_drawer": scene, "battle_playfield_effects_drawer": effects}
	var state: Object
	var key := ""
	var host: Node
	var layout := {"game_offset": Vector2.ZERO, "render_scale": 1.0}
	if kind == "supply":
		state = Supply.new()
		state.prewarm_assets()
		state.get("_effect_state").spawn_aircraft_explosion(Vector2(380, 340))
		key = "commando_supply_drop_state"
		draw_context["selected_character_type"] = "commando"
		draw_context["character_type"] = "commando"
		canvas.render_callback = func(target: CanvasItem) -> void:
			effects.draw_commando_supply_drop_effects(target, registry, Vector2.ZERO, draw_context)
	elif kind == "warp":
		state = Warp.new()
		state.prewarm_assets()
		state.active = true
		state.start_msec = now
		state.end_msec = now + Warp.BASE_DURATION_MSEC
		key = "smasher_warp_gate_state"
		canvas.render_callback = func(target: CanvasItem) -> void:
			effects.draw_warp_gate_effects(target, registry, Vector2.ZERO, draw_context)
	elif kind == "wheel":
		state = Wheel.new()
		state.prewarm_assets()
		state.active = true
		state.direction = 1
		state.start_msec = now
		state.end_msec = now + Wheel.DURATION_MSEC
		state.set("_last_player_pos", Vector2(302.5, 640))
		key = "smasher_wheel_state"
		canvas.render_callback = func(target: CanvasItem) -> void:
			effects.draw_smasher_wheel_effects(target, registry, Vector2.ZERO, draw_context)
	elif kind == "phantom":
		state = Phantom.new()
		state.charging = true
		state.set("_charge_elapsed_frames", 45.0)
		state.set("_charge_ball_pos", Vector2(380, 340))
		key = "smasher_void_phantom_state"
		canvas.render_callback = func(target: CanvasItem) -> void:
			scene._draw_void_phantom_decoys(target, registry, Vector2.ZERO, {}, {"node_fx_layout": layout})
	elif kind.begins_with("meteor"):
		state = Meteor.new()
		state.prewarm_assets()
		state.active = kind == "meteor_locked"
		state.set("_meteor_active", true)
		state.set("_meteor_serial", 1)
		state.set("_meteor_impact_pos", Vector2(380, 340))
		state.set("_meteor_break_locked", kind == "meteor_locked")
		state.set("_meteor_elapsed_frames", 15.0 if kind == "meteor_locked" else 50.0)
		key = "smasher_overdrive_state"
		canvas.render_callback = func(target: CanvasItem) -> void:
			effects.draw_smasher_overdrive_meteor_effect(target, registry, draw_context, Vector2.ZERO)
	elif kind in ["chaos", "emp"]:
		state = Viper.new()
		state.fx_host_controller.prewarm_viper_fx_hosts(state, canvas)
		draw_context["selected_character_type"] = "viper"
		draw_context["character_type"] = "viper"
		if kind == "chaos":
			state.chaos_state = "blackhole"
			state.chaos_target = Vector2(380, 340)
			state.chaos_current = Vector2(380, 340)
		else:
			state.dive_active = true
			state.dive_phase = 2
			state.dive_shockwave_timer = 20.0
			state.dive_shockwave_pos = Vector2(380, 580)
			state.dive_shockwave_max_radius = 180.0
		key = "viper_skill_runtime"
		canvas.render_callback = func(target: CanvasItem) -> void:
			effects.draw_viper_skill_effects(target, registry, Vector2.ZERO, draw_context)
	else:
		state = Plasma.new()
		state.charging = true
		state.charge_size = 40.0
		state.charge_time_frames = 60.0
		key = "smasher_plasma_state"
		canvas.render_callback = func(target: CanvasItem) -> void:
			effects.draw_plasma_effects(target, registry, Vector2.ZERO, draw_context)
	registry.modules[key] = state
	for sample in range(3):
		await _draw_once(canvas)
	if kind == "supply":
		host = state.get_fx_host()
	elif kind == "warp":
		host = state.get("_presentation").get_fx_host_for_tests()
	elif kind == "wheel":
		host = state.get("cloud_fx_host")
	elif kind == "phantom":
		host = scene.get("_void_phantom_renderer").get("_fx_host")
	elif kind.begins_with("meteor"):
		host = state.get("_meteor_presentation").get_fx_host_for_tests()
	elif kind in ["chaos", "emp"]:
		host = state.get("chaos_fx_host" if kind == "chaos" else "emp_fx_host")
	else:
		host = canvas.get_node_or_null("SmasherPlasmaFxHost")
	if host == null:
		_failures.append(kind + ": production creation failed")
		owner.free()
		return
	var before := _snapshot(host)
	_expect(bool(before["visible"]), kind + ": before must be visible")
	await _capture(kind + "_before")
	var score := ScoreState.new()
	score.force_score(ScoreState.WIN_GOAL - 1, 0)
	var scoreboard := ScoreboardFixture.new()
	var deps := {"score_state": score, "scoreboard_state": scoreboard, "current_stage": 1, key: state}
	ScoreEvent.new().handle_score_event("player", deps, {})
	_expect(scoreboard.finished and scoreboard.starts == 1, kind + ": accepted final score must start scoreboard")
	var after_score := _snapshot(host)
	var update := EffectsUpdate.new()
	var frame_flow := FrameFlow.new()
	var callbacks := {"update_effects": func(delta: float) -> void: update.update(delta, draw_context, deps)}
	# The production scoreboard branch runs effect updates, not player input.
	for frame in range(360):
		draw_context["current_msec"] = now + int(float(frame + 1) * 1000.0 / 60.0)
		frame_flow.update(1.0 / 60.0, deps, callbacks)
		if frame % 30 == 29:
			await _draw_once(canvas)
	var after_scoreboard := _snapshot(host)
	var logical_after_scoreboard := _logical_snapshot(kind, state, draw_context)
	await _capture(kind + "_scoreboard_6s")
	_expect(MatchFlow.new()._try_start_tower_ascent_vertical_slice(registry, Callable(), owner), kind + ": map boundary")
	var after_boundary := _snapshot(host)
	canvas.render_callback = func(target: CanvasItem) -> void:
		effects.draw_tower_route_player(target, registry, {"current_stage": 1}, draw_context)
	await _draw_once(canvas)
	await _draw_once(canvas)
	var after_route := _snapshot(host)
	canvas.render_callback = Callable()
	await _draw_once(canvas)
	await create_timer(2.0).timeout
	var after_modal := _snapshot(host)
	_expect(not bool(after_modal["visible"]), kind + ": map must remain clear after final score")
	var residue: Image = await _capture(kind + "_modal_2s")
	# Compare the suspended map against a fully retired host.
	if host.has_method("tear_down"):
		host.call("tear_down", false)
	else:
		host.call("set_active", false)
	var clean: Image = await _capture(kind + "_clean")
	_expect(_changed_pixels(residue, clean) <= 0, kind + ": no residue pixels")
	_expect(not host.is_visible_in_tree(), kind + ": explicit cleanup control")
	var row := {"kind": kind, "before": before, "after_score": after_score,
		"after_scoreboard_6s": after_scoreboard, "after_boundary": after_boundary,
		"after_route": after_route, "after_modal_2s": after_modal,
		"logical_after_scoreboard": logical_after_scoreboard,
		"residual_pixels": _changed_pixels(residue, clean), "scoreboard_starts": scoreboard.starts}
	_rows.append(row)
	print("EXTENDED_FX_MAP_CHECK ", JSON.stringify(row))
	owner.free()
	await process_frame

func _logical_snapshot(kind: String, state: Object, context: Dictionary) -> Dictionary:
	var result := {"has_visible_effects": bool(state.has_visible_effects())}
	if kind == "emp":
		result["shockwave_timer_frames"] = state.dive_shockwave_timer
		result["dive_active"] = state.dive_active
	elif kind == "chaos":
		result["chaos_state"] = state.chaos_state
	elif kind == "supply":
		result["explosion_count"] = state.get("_effect_state").get_explosion_effect_count()
	elif kind == "warp":
		result["remaining_msec"] = maxi(0, int(state.end_msec) - int(context["current_msec"]))
	elif kind.begins_with("meteor"):
		result["break_locked"] = state.get("_meteor_break_locked")
		result["elapsed_frames"] = state.get("_meteor_elapsed_frames")
	return result

func _snapshot(host: Node) -> Dictionary:
	var row := {"visible": (host as CanvasItem).is_visible_in_tree(), "processing": host.is_processing()}
	if host.has_method("get_debug_status"):
		row["debug"] = host.call("get_debug_status")
	if host.has_method("is_field_active_for_tests"):
		row["active"] = host.call("is_field_active_for_tests")
	return row

func _capture(label: String) -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	await process_frame
	await RenderingServer.frame_post_draw
	var captured := get_root().get_texture().get_image()
	captured.save_png(_output_dir.path_join(label + ".png"))
	return captured

func _changed_pixels(left: Image, right: Image) -> int:
	if left == null or right == null:
		return -1
	var count := 0
	for y in range(left.get_height()):
		for x in range(left.get_width()):
			if left.get_pixel(x, y) != right.get_pixel(x, y):
				count += 1
	return count

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
