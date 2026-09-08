extends SceneTree

const Preparation := preload("res://scripts/core/battle_boot_frame_preparation.gd")
const Registry := preload("res://scripts/resources/gameplay_module_registry.gd")
const Entry := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const Shell := preload("res://scripts/core/battle_scene_shell.gd")

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var shell := Shell.new()
	_expect(shell._get_battle_frame_controller() == null, "cold getter must return null")
	_expect(shell.gameplay_modules.cache.instance_cache.is_empty(), "peek must not instantiate any owner")
	_expect(shell.gameplay_modules.cache.script_cache.is_empty(), "peek must not load any script")
	shell.free()
	var requests := Entry.collect_script_requests("smasher", 4)
	var expected := ["battle_scene_frame_controller.gd", "battle_boot_warmup_controller.gd", "battle_resources.gd"]
	for index in range(expected.size()):
		_expect(str(requests[index]["path"]).get_file() == expected[index],
			"confirmed request priority must include " + expected[index])
	var registry := Registry.new()
	var preparation := Preparation.new()
	seed(609_2026)
	var rng_tail := randi()
	seed(609_2026)
	preparation.begin(registry)
	_expect(not preparation.finished, "submission alone must not open frame callbacks")
	var deadline := Time.get_ticks_msec() + 20000
	while not preparation.step(registry) and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect(preparation.finished, "boot preparation must finish via real request/poll/harvest")
	for key in ["battle_scene_frame_controller", "battle_boot_warmup_controller"]:
		_expect(registry.get_cached_instance(key) != null, "preparation must construct " + key)
	_expect(preparation.completed.has("battle_resources"), "resources script must be ready before normal intro")
	_expect(randi() == rng_tail, "detached controller preparation must preserve gameplay RNG")
	var frame: Object = registry.get_cached_instance("battle_scene_frame_controller")
	for _repeat in range(3):
		_expect(preparation.step(registry), "completed preparation must be idempotent")
		_expect(registry.get_cached_instance("battle_scene_frame_controller") == frame,
			"repeat polls must retain the prepared frame owner")
	registry.clear_all()
	_expect(not registry.has_threaded_instance_in_flight(), "teardown must join all owned workers")
	if failures.is_empty():
		print("stutter_f6_boot_owners_smoke: ok")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("stutter_f6_boot_owners_smoke: FAILED count=%d" % failures.size())
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
