extends SceneTree

const State := preload("res://scripts/core/boss_soul_ascension_state.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Gate := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const FrameFlow := preload("res://scripts/core/battle_frame_flow_controller.gd")
const FrameController := preload("res://scripts/core/battle_scene_frame_controller.gd")
const FxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const Boot := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const Router := preload("res://scripts/stages/stage_runtime_router.gd")

var failures: Array[String] = []
var checks := 0


class Owner:
	extends Node2D
	var boss_soul_ascension_hidden := false
	var boss_soul_ascension_active := false
	var redraws := 0
	func request_battle_redraw() -> void:
		redraws += 1


class Registry:
	extends RefCounted
	var instances: Dictionary = {}
	func get_instance(key: String) -> Object:
		return instances.get(key)
	func get_cached_instance(key: String) -> Object:
		return instances.get(key)


class Scoreboard:
	extends RefCounted
	var won := true
	func is_match_won() -> bool:
		return won
	func is_active() -> bool:
		return false
	func release_final_victory_handoff() -> void:
		pass


class Online:
	extends RefCounted
	var active := false
	func is_active() -> bool:
		return active


class LazyOnlineRegistry:
	extends Registry
	# Mirrors GameplayModuleRegistry: get_instance builds a missing module,
	# get_cached_instance never does.
	var cold_creations: Array[String] = []
	func get_instance(key: String) -> Object:
		if not instances.has(key) and key.begins_with("online_match_"):
			cold_creations.append(key)
			instances[key] = Online.new()
		return instances.get(key)


class AudioFixture:
	extends RefCounted
	var stops := 0
	var sweeps := 0
	func stop_stage2_quake_loop() -> void:
		stops += 1
	func play_tower_floor_reveal() -> void:
		sweeps += 1


class PauseFixture:
	extends RefCounted
	var leases: Dictionary = {}
	func pause_skill_cooldowns(_owner: Object, _registry: Object, lease: int = 0) -> void:
		leases[lease] = true
	func resume_skill_cooldowns(_owner: Object, _registry: Object, lease: int = 0) -> void:
		leases.erase(lease)


class RendererFixture:
	extends RefCounted
	var calls := 0
	func draw(_canvas: CanvasItem, _context: Dictionary, _shake: Vector2, _perf: Object = null) -> void:
		calls += 1
	func draw_background(_canvas: CanvasItem, _context: Dictionary) -> void:
		pass
	func draw_dash_trail(_canvas: CanvasItem, _context: Dictionary, _shake: Vector2) -> void:
		pass
	func draw_boss_glow(_canvas: CanvasItem, _context: Dictionary, _shake: Vector2, _front: bool) -> void:
		pass
	func clear_transient_canvas_items() -> void:
		pass


class ActorFixture:
	extends RefCounted
	var boss_renderer := RendererFixture.new()
	func get_boss_soul_renderer(_context: Dictionary) -> Object:
		return boss_renderer


class RouterFixture:
	extends RefCounted
	var actor := ActorFixture.new()
	func get_instance(_registry: Object, _stage: int, _role: String) -> Object:
		return actor


class ContextFixture:
	extends RefCounted
	var texture: Texture2D
	func build_scene_context(_owner: Object, _shake: Vector2, _registry: Object) -> Dictionary:
		return {"current_stage": 1}
	func build_scene_deps(_registry: Object, _feedback: Object, _power: Object, _scene: Dictionary) -> Dictionary:
		return {}
	func build_actor_context(_scene: Dictionary, _deps: Dictionary) -> Dictionary:
		return {"boss_defeat_sheet": texture, "boss_defeat_active": true, "boss_pos": Vector2(320, 200),
			"boss_paddle_size": Vector2(100, 40), "boss_sprite_draw_size": Vector2(96, 112)}


class LoggedState:
	extends State
	var events: Array[String] = []
	func start(owner: Object, registry: Object, callback: Callable) -> bool:
		var accepted := super.start(owner, registry, callback)
		if accepted:
			events.append("soul")
		return accepted


class Driver:
	extends "res://scripts/core/battle_scene_match_flow_driver.gd"
	var tower := false
	var events: Array[String] = []
	func _prepare_tower_ascent_vertical_slice(_registry: Object, _owner: Object) -> bool:
		return true
	func _try_start_victory_margin_transform(_registry: Object, _owner: Object, _reset: Callable) -> bool:
		if tower:
			events.append("margin")
		return tower
	func _try_start_victory_highlight_or_loot(_registry: Object, _owner: Object, _reset: Callable) -> bool:
		events.append("highlight")
		return true


func _init() -> void:
	call_deferred("run")


func run() -> void:
	Pieces.prewarm()
	await verify_route(false)
	await verify_route(true)
	await verify_rejections()
	await verify_online_guard_peek()
	await verify_lifecycle()
	await verify_quality_timing()
	verify_actor_gates()
	verify_prewarm_contract()
	for failure in failures:
		print("FAIL: ", failure)
	print("fb25_e3_boss_soul_ascension_smoke: PASS=%d FAIL=%d" % [checks - failures.size(), failures.size()])
	if failures.is_empty():
		print("fb25_e3_boss_soul_ascension_smoke: ok")
	quit(0 if failures.is_empty() else 1)


func fixture() -> Dictionary:
	var owner := Owner.new()
	root.add_child(owner)
	var registry := Registry.new()
	var state := LoggedState.new()
	var context := ContextFixture.new()
	context.texture = Pieces.get_texture(Pieces.PIECE_SPARK)
	registry.instances = {
		"boss_soul_ascension_state": state, "battle_draw_context": context,
		"stage_runtime_router": RouterFixture.new(), "scoreboard_state": Scoreboard.new(),
		"online_match_session": Online.new(), "game_audio": AudioFixture.new(),
		"battle_scene_skill_tooltip_driver": PauseFixture.new(),
	}
	var boot := Boot.new()
	boot.set("_perk_overlay_node_prewarm_step", 5)
	var frames := 0
	while not boot._finish_runtime_perk_overlay_node_step(owner, registry.get_instance):
		frames += 1
		expect(frames < 8, "boot host must complete in bounded staged frames")
		if frames >= 8:
			break
		await process_frame
	return {"owner": owner, "registry": registry, "state": state, "context": context}


func verify_route(tower: bool) -> void:
	var f := await fixture()
	var state: Object = f.state
	var driver := Driver.new()
	driver.tower = tower
	state.events = driver.events
	expect(driver._try_start_victory_presentation(f.registry, f.owner, Callable()), "victory accepted")
	if tower:
		expect(driver.events == ["margin"], "tower margin precedes soul")
		driver._finish_victory_margin_transform(f.registry, Callable(), f.owner)
	expect(driver.events == (["margin", "soul"] if tower else ["soul"]), "soul once before highlight")
	expect(state.is_active(), "ascension active")
	expect(f.owner.boss_soul_ascension_hidden, "live boss hidden")
	var scene_builder := preload("res://scripts/core/battle_draw_playfield_scene_context.gd").new()
	var live_scene: Dictionary = scene_builder.build(f.owner, Vector2.ZERO, f.registry)
	var actor_builder := preload("res://scripts/core/battle_draw_actor_context.gd").new()
	var live_actor: Dictionary = actor_builder.build(live_scene, {})
	expect(bool(live_actor.get("boss_soul_ascension_hidden", false)), "owner flag reaches production scene and actor contexts")
	expect(Gate.new().should_block_battle_physics(f.registry.get_instance), "physics blocked by E3 itself")
	expect(f.registry.get_instance("game_audio").stops == 1, "gameplay loop cleanup at entry")
	expect(f.registry.get_instance("battle_scene_skill_tooltip_driver").leases.size() == 1, "own cooldown pause lease")
	var frozen_ticks := [0]
	FrameFlow.new().update(0.1, {"boss_soul_ascension_state": state}, {
		"update_effects": func(_delta: float): frozen_ticks[0] += 1,
		"update_player_control": func(_delta: float): frozen_ticks[0] += 1,
	})
	expect(frozen_ticks[0] == 0 and is_zero_approx(state.elapsed), "inner frame flow cannot tick gameplay or double tick E3")
	FrameController.new().process_physics(0.1, f.owner, f.registry, f.registry.get_instance, {
		"is_battle_initialized": func(): return true,
		"is_stage_landing_intro_started": func(): return true,
	})
	expect(is_equal_approx(state.elapsed, 0.1), "outer production physics gate advances E3 exactly once")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	state.handle_input(key)
	expect(state.is_active(), "skip before 0.5 seconds ignored")
	state.update(0.4)
	state.handle_input(key)
	expect(not state.is_active() and not f.owner.boss_soul_ascension_hidden, "skip finishes and unhides")
	expect(driver.events == (["margin", "soul", "highlight"] if tower else ["soul", "highlight"]), "single ordered continuation")
	expect(state.get_fx_host().active_layer_count() == 0, "skip retires every FX layer")
	expect(f.registry.get_instance("battle_scene_skill_tooltip_driver").leases.is_empty(), "pause lease released")
	f.owner.free()
	await process_frame


func verify_rejections() -> void:
	var f := await fixture()
	var state: Object = f.state
	f.registry.get_instance("online_match_session").active = true
	expect(not state.start(f.owner, f.registry, Callable()), "online rejects")
	f.registry.get_instance("online_match_session").active = false
	f.registry.get_instance("scoreboard_state").won = false
	expect(not state.start(f.owner, f.registry, Callable()), "loss rejects")
	f.registry.get_instance("scoreboard_state").won = true
	f.context.texture = null
	var driver := Driver.new()
	expect(driver._try_start_victory_presentation(f.registry, f.owner, Callable()), "missing texture keeps old ladder")
	expect(driver.events == ["highlight"] and state.events.is_empty(), "no-texture bypass has zero soul starts")
	expect(not f.owner.boss_soul_ascension_hidden, "rejection never hides live boss")
	f.owner.free()
	await process_frame


func verify_online_guard_peek() -> void:
	# Offline victory must not cold-build the online session just to ask
	# is_active(): that compile froze the victory frame for ~200 ms (10/04 live).
	var f := await fixture()
	var state: Object = f.state
	var lazy := LazyOnlineRegistry.new()
	lazy.instances = f.registry.instances.duplicate()
	lazy.instances.erase("online_match_session")
	expect(state.start(f.owner, lazy, Callable()), "offline soul start accepted without online modules")
	expect(lazy.cold_creations.is_empty(), "online guard peeks instead of instantiating: %s" % str(lazy.cold_creations))
	expect(lazy.get_cached_instance("online_match_session") == null, "online session stays unbuilt")
	state.reset()
	f.owner.free()
	await process_frame


func verify_lifecycle() -> void:
	var f := await fixture()
	var state: Object = f.state
	var finished := [0]
	seed(250913)
	var expected_random := randf()
	seed(250913)
	expect(state.start(f.owner, f.registry, func(): finished[0] += 1), "natural completion starts")
	state.update(1.2)
	state.update(1.2)
	expect(randf() == expected_random, "presentation RNG does not advance gameplay RNG")
	expect(finished[0] == 1 and not state.is_active(), "2.4 second timeline finishes once")
	state.update(10.0)
	expect(finished[0] == 1, "late ticks cannot double finish")
	for boundary in ["score", "serve", "reset", "cancel"]:
		expect(state.start(f.owner, f.registry, func(): finished[0] += 1), "reuse after " + boundary)
		var host_id: int = state.get_fx_host().get_instance_id()
		state.update(1.2)
		if boundary == "reset":
			state.reset()
		else:
			FxRegistry.tear_down_from_canvas(f.owner)
		expect(state.get_fx_host().get_instance_id() == host_id, "warm host retained across " + boundary)
		expect(state.get_fx_host().active_layer_count() == 0, boundary + ": no active layers")
		expect(not state.is_active() and not f.owner.boss_soul_ascension_hidden, boundary + ": flags cleared")
	expect(finished[0] == 1, "cancel boundaries never invoke success continuation")
	expect(state.start(f.owner, f.registry, Callable()), "scene-exit starts")
	f.owner.free()
	await process_frame
	expect(not state.is_active() and state.get_fx_host() == null, "scene exit retires the pooled host")


func verify_quality_timing() -> void:
	var f := await fixture()
	var saved_cap := Engine.max_fps
	for cap: int in [30, 90, 144]:
		Engine.max_fps = cap
		var state: Object = f.state
		expect(state.start(f.owner, f.registry, Callable()), "LOD starts at %d FPS" % cap)
		var host: Object = state.get_fx_host()
		var reduced := cap != 90
		expect(host.reduced_fx == reduced and host.wisps.amount == (32 if reduced else 64)
			and host.dust.amount == (8 if reduced else 16), "LOD halves both particle pools at %d FPS" % cap)
		state.update(1.9)
		expect(host.halo.visible == not reduced, "LOD suppresses halo at %d FPS" % cap)
		state.update(0.49)
		expect(state.is_active(), "LOD still active at 2.39 seconds, %d FPS" % cap)
		state.update(0.02)
		expect(not state.is_active() and is_equal_approx(state.elapsed, 2.4), "LOD ends at 2.4 seconds, %d FPS" % cap)
	Engine.max_fps = saved_cap
	f.owner.free()
	await process_frame


func verify_actor_gates() -> void:
	var routes := Router.STAGE_MODULES.duplicate(true)
	# Stage 8's renderer exists but is not registered in this baseline router.
	# Audit its draw gate without inventing a new playable stage route.
	routes[8] = {"actor_renderer": "stage8_minotaur_actor_renderer"}
	for stage: int in routes:
		var key: String = routes[stage].actor_renderer
		var catalog := preload("res://scripts/resources/gameplay_module_catalog.gd").new()
		var path: String = "res://scripts/stages/stage8/stage8_minotaur_actor_renderer.gd" if stage == 8 else str(catalog.get_spec(key).path)
		var actor: Object = load(path).new()
		for property: Dictionary in actor.get_property_list():
			var property_name := str(property.name)
			if property_name.ends_with("_renderer") or property_name == "alice_mirror_presentation":
				actor.set(property_name, RendererFixture.new())
		var context := {"boss_soul_ascension_hidden": true, "current_stage": stage}
		var canvas := Node2D.new()
		root.add_child(canvas)
		var renderer: Object = actor.get_boss_soul_renderer(context)
		actor.draw(canvas, context)
		expect(renderer.calls == 0, "stage %d live boss hidden" % stage)
		context.boss_soul_ascension_hidden = false
		actor.draw(canvas, context)
		expect(renderer.calls == 1, "stage %d live boss restored" % stage)
		var variants: Array = ["molewang", "arachne"] if stage == 2 else (["teddy_bear", "alice"] if stage == 3 else [])
		for variant: String in variants:
			context["stage_boss_variant"] = variant
			context.boss_soul_ascension_hidden = true
			var variant_renderer: Object = actor.get_boss_soul_renderer(context)
			var before: int = variant_renderer.calls
			actor.draw(canvas, context)
			expect(variant_renderer.calls == before, variant + " body hidden")
			context.boss_soul_ascension_hidden = false
			actor.draw(canvas, context)
			expect(variant_renderer.calls == before + 1, variant + " body restored")
		canvas.free()


func verify_prewarm_contract() -> void:
	var host_source := FileAccess.get_file_as_string("res://scripts/effects/boss_soul_ascension_fx_host.gd")
	expect(host_source.begins_with('extends "res://scripts/core/battle_field_fx_host.gd"'), "new host admitted to FX scope inventory by base")
	var pso_source := FileAccess.get_file_as_string("res://scripts/core/battle_pso_prewarmer.gd")
	expect('"res://shaders/boss_soul_dissolve.gdshader": "battle_pso.step30"' in pso_source, "body shader PSO registered")
	expect('"res://shaders/boss_soul_light.gdshader": "battle_pso.step30"' in pso_source, "soul shader PSO registered")


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
