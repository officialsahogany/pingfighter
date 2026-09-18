extends RefCounted

# Only metadata is loaded with the shell. The two controller constructors own
# detached RefCounted state (no SceneTree, asset IO, or gameplay RNG). Their
# scripts and instances are prepared before any normal frame callback runs.
const Trace := preload("res://scripts/core/stutter_f_boot_phase_diagnostics.gd")
const FRAME_REVERSE_ENV := "STUTTER_F6_FRAME_COLD_REVERSE"
const INTRO_REVERSE_ENV := "STUTTER_F6_INTRO_COLD_REVERSE"
const RESOURCE_REVERSE_ENV := "STUTTER_F6_RESOURCE_EARLY_REVERSE"
const BUDGET_USEC := 24000
const KEYS := ["battle_scene_frame_controller", "battle_boot_warmup_controller", "battle_resources"]

var requested: Dictionary = {}
var completed: Dictionary = {}
var finished := false


func begin(registry: Object) -> void:
	step(registry)


func step(registry: Object) -> bool:
	if finished:
		return true
	if registry == null:
		return false
	# Registries without the threaded-script contract (legacy shells, test doubles)
	# have nothing to prepare here; the sibling boot drivers guard the same way.
	if not registry.has_method("request_threaded_script") or not registry.has_method("request_threaded_instance"):
		finished = true
		return true
	var deadline := Time.get_ticks_usec() + BUDGET_USEC
	for key in KEYS:
		if _is_reversed(key) or completed.has(key):
			continue
		var started := Trace.begin()
		if not requested.has(key):
			registry.request_threaded_script(key)
			requested[key] = true
			Trace.finish("boot.prepare.%s.script_request" % key, started)
			# Never follow a native request with construction in the same slice.
			return false
		var ready := bool(registry.is_threaded_script_ready(key))
		Trace.finish("boot.prepare.%s.script_poll" % key, started)
		if ready:
			if key == "battle_resources":
				completed[key] = true
			else:
				started = Trace.begin()
				if not registry.has_threaded_instance_in_flight(key):
					registry.request_threaded_instance(key)
				else:
					registry.is_threaded_instance_ready(key)
				Trace.finish("boot.prepare.%s.instance_poll" % key, started)
				if registry.get_cached_instance(key) != null:
					completed[key] = true
		if Time.get_ticks_usec() >= deadline:
			return false
	for key in KEYS:
		if not _is_reversed(key) and not completed.has(key):
			return false
	finished = true
	return true


func draw_loading(canvas: CanvasItem, registry: Object, view_size: Vector2) -> void:
	var cached_getter := Callable(registry, "get_cached_instance")
	var intro: Object = registry.get_cached_instance("battle_scene_intro_frame_controller")
	if intro != null:
		# Empty readiness callbacks deliberately hold the existing boot renderer.
		intro.draw_intro_or_boot(canvas, canvas, registry, cached_getter, {}, view_size)


static func _is_reversed(key: String) -> bool:
	match key:
		"battle_scene_frame_controller":
			return OS.get_environment(FRAME_REVERSE_ENV) == "1"
		"battle_boot_warmup_controller":
			return OS.get_environment(INTRO_REVERSE_ENV) == "1"
		"battle_resources":
			return OS.get_environment(RESOURCE_REVERSE_ENV) == "1"
	return false
