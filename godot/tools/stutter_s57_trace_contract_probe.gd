extends SceneTree

# Production producer contract only. The fake player proves event ordering;
# real decoding/video coverage still requires the exclusive Vulkan entry legs.
const Trace := preload("res://scripts/core/battle_perf_event_trace.gd")
const Profile := preload("res://tools/stutter_s57_trace_profile.gd")
const BattleProbe := preload("res://tools/stutter_f_battle_perf_probe.gd")
const FireMachine := preload("res://scripts/stages/stage5/stage5_hongryun_fire_machine_event.gd")
const Tetriser := preload("res://scripts/stages/stage6/stage6_tetriser_state.gd")
const Akamu := preload("res://scripts/stages/stage7/stage7_akamu_state.gd")
const Prebattle := preload("res://scripts/stages/stage7/stage7_akamu_prebattle_presentation.gd")
const PrewarmOwner := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const PillarHud := preload("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")

var _events: Array[Vector2i] = []
var _failures: Array[String] = []

class GoldRendererProbe extends RefCounted:
	var received: Dictionary = {}
	func draw_gold_hud(_canvas: CanvasItem, _offset: Vector2, _size: Vector2, context: Dictionary) -> void:
		received = context

class GoldRegistryProbe extends RefCounted:
	var renderer: Object
	func get_cached_instance(key: String) -> Object:
		return renderer if key == "stage1_pillar_ui_renderer" else null

class GoldPerfProbe extends RefCounted:
	var detail := true
	func should_sample_detail() -> bool:
		return detail

class NoCallbackProbe extends Node:
	var marker := 0

class ProcessCallbackProbe extends Node:
	func _process(_delta: float) -> void:
		pass

class PhysicsCallbackProbe extends Node:
	func _physics_process(_delta: float) -> void:
		pass

class InheritedCallbackProbe extends ProcessCallbackProbe:
	func _physics_process(_delta: float) -> void:
		pass

class VideoHost extends Control:
	var accepts_start := true
	func begin_video(_stream: VideoStream, _muted: bool) -> bool:
		Trace.emit(99, 1)
		return accepts_start
	func set_inactive() -> void:
		Trace.emit(99, 2)
	func sync_layout(_view: Vector2, _offset: Vector2, _game: Vector2) -> void:
		pass


func _init() -> void:
	call_deferred("_run")


func _record(code: int, parameter: int) -> void:
	_events.append(Vector2i(code, parameter))


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _run() -> void:
	var prewarm_owner := PrewarmOwner.new()
	for stage in [5, 6, 7]:
		var labels := Profile.build(stage, BattleProbe.COMPONENT_LABELS)
		_check(labels.size() <= 160, "stage profile exceeds capacity")
		_check(labels.has("physics.callback.ball"), "shared production label lost")
		_check(labels.has("stage1.pillar_ui.cluster_bounds"), "shared Stage1 pillar HUD detail lost")
		_check(not labels.has("actors.stage2.playfield"), "unrelated stage detail retained")
		_check(labels.has("stage%d.pillar.background" % stage), "current stage label missing")
		var entry_labels := Profile.build_entry(stage, BattleProbe.COMPONENT_LABELS, prewarm_owner)
		_check(entry_labels.size() <= 160, "entry profile exceeds capacity")
		_check(entry_labels.has("stage1.pillar_ui.cluster_bounds"), "entry shared HUD label lost")
		_check(entry_labels.has("process.frame.stage_runtime_prewarm.step.10.lingpet_runtime"), "entry common prewarm label lost")
		_check(entry_labels.has("process.frame.stage_transition_loading.step.10"), "entry final work step lost")
		_check(entry_labels.has("stage%d.pillar.background" % stage), "entry current stage label lost")
		_check(entry_labels.has("stage1.pillar.gold_hud.prepare"), "entry gold preparation detail lost")
		_check(entry_labels.has("stage1.pillar.gold_hud.submit"), "entry gold submission detail lost")
		_check(entry_labels.has("process.intro.initialize_battle"), "entry video handoff initialization lost")
		_check(entry_labels.has("process.intro.begin_stage_landing"), "entry video handoff landing start lost")
		_check(entry_labels.has("process.intro.stage_landing_update"), "entry landing update lost")
		var own_pillar_found := false
		for label: String in entry_labels:
			if label.begins_with("process.frame.stage_runtime_prewarm.step.") and label.contains("stage%d_" % stage):
				own_pillar_found = true
		_check(own_pillar_found, "entry stage production plan labels missing")
		print("[S57TraceProfile] stage=%d steady=%d entry=%d" % [stage, labels.size(), entry_labels.size()])
	Trace.attach(Callable(self, "_record"))
	var machine := FireMachine.new()
	machine.call("_activate")
	machine.call("_activate")
	_check(_events.count(Vector2i(11, 503)) == 1, "fire machine activation missing or duplicated")
	var tetriser := Tetriser.new()
	tetriser.debug_force_spawn_tetromino()
	tetriser.debug_force_spawn_guard()
	_check(not _events.has(Vector2i(11, 602)), "insufficient-gauge guard emitted a spawn")
	tetriser.debug_set_gauge(50.0)
	tetriser.debug_force_spawn_guard()
	_check(_events.count(Vector2i(11, 602)) == 1, "single-cost guard spawn missing or duplicated")
	tetriser.debug_force_spawn_wall(57)
	var shield: Object = tetriser.get("_crystal_shield")
	shield.call("start_activation", Vector2(380.0, 45.0))
	shield.call("start_activation", Vector2(380.0, 45.0))
	tetriser.debug_set_gauge(1000.0)
	tetriser.call("_update_super_state", 0.01)
	for parameter in [601, 602, 603, 604, 605]:
		_check(_events.has(Vector2i(11, parameter)), "Tetriser producer missing: %d" % parameter)
	_check(_events.count(Vector2i(11, 604)) == 1, "rejected shield activation emitted cast")
	var akamu := Akamu.new()
	akamu.call("_start_shuriken_cast", {})
	_check(_events.has(Vector2i(11, 705)), "Akamu shuriken producer missing")
	Trace.detach()
	var prior_count := _events.size()
	machine.reset()
	machine.call("_activate")
	_check(_events.size() == prior_count and not Trace.enabled, "detached trace still emits")
	_check(machine.is_active(), "disabled tracing changed production activation")
	_test_video_order()
	_test_gold_detail_forwarding()
	_test_callback_query_equivalence()
	Trace.detach()
	if not _failures.is_empty():
		for failure in _failures:
			push_error("stutter_s57_trace_contract_probe: " + failure)
		quit(1)
		return
	print("stutter_s57_trace_contract_probe: ok")
	quit(0)


func _test_video_order() -> void:
	var presentation := Prebattle.new()
	var host := VideoHost.new()
	root.add_child(host)
	presentation.set("_host", host)
	presentation.set("_video_stream", VideoStreamTheora.new())
	Trace.attach(Callable(self, "_record"))
	_events.clear()
	_check(bool(presentation.call("_start_loaded_video", null, null)), "video fixture rejected")
	presentation.call("_finish_video")
	_check(_events == [Vector2i(18, 1), Vector2i(99, 1), Vector2i(99, 2), Vector2i(18, 0)],
		"video events do not bracket player start and stop")
	host.accepts_start = false
	_events.clear()
	_check(not bool(presentation.call("_start_loaded_video", null, null)), "failed player became success")
	_check(_events == [Vector2i(18, 1), Vector2i(99, 1), Vector2i(18, -1)], "video failure marker missing")
	presentation.set("_host", null)
	host.free()


func _test_gold_detail_forwarding() -> void:
	var hud := PillarHud.new()
	var renderer := GoldRendererProbe.new()
	var registry := GoldRegistryProbe.new()
	registry.renderer = renderer
	var perf := GoldPerfProbe.new()
	var canvas := Node2D.new()
	var context := {"current_stage": 5, "runtime_perk_gold": 123, "battle_perf_logger": perf}
	hud.call("_draw_gold_hud", canvas, context, registry, Vector2.ZERO, Vector2(760.0, 750.0))
	_check(renderer.received.get("battle_perf_logger") == perf, "production gold HUD lost detail logger")
	_check(renderer.received.get("gold_hud_amount") == 123, "detail forwarding changed the currency amount")
	perf.detail = false
	hud.call("_draw_gold_hud", canvas, context, registry, Vector2.ZERO, Vector2(760.0, 750.0))
	_check(not renderer.received.has("battle_perf_logger"), "DETAIL OFF canonical unexpectedly forwarded gold detail")
	canvas.free()


func _test_callback_query_equivalence() -> void:
	# Investigate an allocation-free callback query before changing the reporter.
	# Native virtuals, script inheritance and disabled callbacks must match the
	# current production get_script_method_list declaration semantics exactly.
	var nodes: Array[Node] = [Node.new(), Node2D.new(), Control.new(), Timer.new(),
		NoCallbackProbe.new(), ProcessCallbackProbe.new(), PhysicsCallbackProbe.new(),
		InheritedCallbackProbe.new()]
	for node: Node in nodes:
		node.set_process(false)
		node.set_physics_process(false)
		for callback: String in ["_process", "_physics_process"]:
			var legacy := false
			var script: Script = node.get_script() as Script
			if script != null:
				for method: Dictionary in script.get_script_method_list():
					if str(method.get("name", "")) == callback:
						legacy = true
			var queried := script != null and node.has_method(callback)
			_check(queried == legacy, "callback query changed declarations: %s %s" % [node.get_class(), callback])
		node.free()
