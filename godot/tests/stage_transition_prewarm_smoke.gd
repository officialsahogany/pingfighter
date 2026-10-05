extends SceneTree

const Controller := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const Actor := preload("res://scripts/stages/stage3/stage3_actor_renderer.gd")
const Rig := preload("res://scripts/stages/stage3/stage3_center_seal_rig.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Cursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")
const Player := preload("res://scripts/stages/stage1/stage1_player_actor_renderer.gd")
const CloudHost := preload("res://scripts/characters/smasher_wheel_cloud_fx_host.gd")
const PATHS := [Rig.SEALED_PLATE_PATH, Rig.AWAKENED_BODY_PATH, Rig.AWAKENED_AURA_PATH, Rig.TAIL_BELL_PATH]
var failures: Array[String] = []

class WarmRenderer extends RefCounted:
	func prewarm_assets_step() -> bool:
		return true

func _init() -> void:
	_run.call_deferred()

func _expect(value: bool, message: String) -> void:
	if not value:
		failures.append(message)

func _observed_rig() -> Object:
	# Subclass only the exact production method body; count calls without replacing
	# its loader/cursor, assets, parent renderer or production controller.
	var source := FileAccess.get_file_as_string("res://scripts/stages/stage3/stage3_center_seal_rig.gd").replace("\r", "")
	var body := source.get_slice("func prewarm_step() -> bool:\n", 1).get_slice("\n\nfunc ", 0)
	if OS.get_environment("STAGE_TRANSITION_PREWARM_REVERSE") == "1":
		body = "\tif _load_attempted:\n\t\treturn true\n\t_load_attempted = true\n"
		for pair in [["sealed_plate", "SEALED_PLATE_PATH"], ["awakened_body", "AWAKENED_BODY_PATH"], ["awakened_aura", "AWAKENED_AURA_PATH"], ["tail_bell", "TAIL_BELL_PATH"]]:
			body += "\t%s = Loader.load_imported_texture(%s)\n" % pair
		body += "\treturn true\n"
	var script := GDScript.new()
	script.source_code = 'extends "res://scripts/stages/stage3/stage3_center_seal_rig.gd"\nvar observed_sync_loads := 0\nfunc prewarm_step() -> bool:\n' + body.replace("Loader.load_imported_texture(", "_count_sync_texture(") + "\nfunc _count_sync_texture(path: String) -> Texture2D:\n\tobserved_sync_loads += 1\n\treturn Loader.load_imported_texture(path)\n"
	_expect(script.reload() == OK, "instrumented production method compiles")
	return script.new()

func _run() -> void:
	_verify_pending_cache_cleanup()
	var previous_reverse := OS.get_environment(Cursor.REVERSE_ENV)
	OS.set_environment(Cursor.REVERSE_ENV, "0")
	var controller := Controller.new()
	var actor := Actor.new()
	for key in ["player_renderer", "boss_renderer", "variant_boss_renderer", "alice_mirror_presentation", "skill_effect_renderer", "commando_firearm_renderer"]:
		actor.set(key, WarmRenderer.new())
	var rig: Object = _observed_rig()
	actor.playfield_renderer.set("_center_seal_rig", rig)
	var getter := func(key: String) -> Object: return actor if key == "stage3_actor_renderer" else null
	var calls := 0
	var done := false
	var labels: Dictionary = {}
	while calls < 2000 and not done:
		var before_sync := int(rig.observed_sync_loads)
		done = controller.prewarm_stage3_playfield_resources_step(getter)
		_expect(int(rig.observed_sync_loads) == before_sync, "production step performs zero synchronous rig loads; call=%d delta=%d" % [calls, int(rig.observed_sync_loads) - before_sync])
		labels[controller.stage_runtime_prewarm_detail_label] = true
		calls += 1
		if calls == 1:
			_expect(not done and not rig.is_ready(), "cold rig yields before publishing readiness")
		if not done:
			await process_frame
	_expect(done and controller.battle_stage3_playfield_resources_prewarmed, "production controller completes")
	_expect(calls > 7, "rig loads span multiple frames before checker prewarm")
	for key in ["sealed_plate", "awakened_body", "awakened_aura", "tail_bell"]:
		_expect(rig.get(key) is Texture2D, "complete rig has non-null " + key)
	_expect(rig.is_ready(), "complete rig is ready before battle")
	_expect(str(labels).contains("center_seal") and str(labels).contains("checker"), "production labels separate rig and checker")
	var player := Player.new()
	player._prewarm_step_index = 11
	var cloud_loads := CloudHost.get_cloud_texture_load_count_for_tests()
	var cloud_done := false
	for _call in range(2000):
		cloud_done = player.prewarm_runtime_assets_step()
		_expect(CloudHost.get_cloud_texture_load_count_for_tests() == cloud_loads, "nimbus prewarm never invokes synchronous host texture load")
		if cloud_done:
			break
		await process_frame
	_expect(cloud_done and Player._nimbus_cloud_texture != null, "nimbus finishes with authored texture")
	_expect(Player._nimbus_cloud_texture == CloudHost._cloud_texture and CloudHost._prewarmed, "nimbus preserves host cache and material prewarm")
	# The reverse switch retains the original synchronous preload contract.
	OS.set_environment(Cursor.REVERSE_ENV, "1")
	var reverse_rig: Object = _observed_rig()
	_expect(reverse_rig.prewarm_step(), "reverse synchronous step completes immediately")
	_expect(int(reverse_rig.observed_sync_loads) == 4, "reverse performs original four synchronous loads")
	_expect(reverse_rig.is_ready(), "reverse keeps authored plates")
	# Null fallback is still terminal and never lazily repaired by is_ready.
	var missing := Rig.new()
	missing.set("_load_attempted", true)
	_expect(missing.prewarm_step() and not missing.is_ready(), "missing plates retain null fallback")
	OS.set_environment(Cursor.REVERSE_ENV, previous_reverse)
	Cursor.cancel_all_and_wait()
	print("STAGE_TRANSITION_SEAL calls=%d sync_loads=%d plates=4 failures=%d" % [calls, int(rig.observed_sync_loads), failures.size()])
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("stage_transition_prewarm_smoke: ok")
	quit(0 if failures.is_empty() else 1)


func _verify_pending_cache_cleanup() -> void:
	# Execute the production public cache reset with only the native request
	# status/get boundary instrumented. A deterministic pending request avoids
	# relying on disk speed to win a race against a decoder in this seal.
	var source := FileAccess.get_file_as_string("res://scripts/resources/project_resource_loader.gd").replace("\r", "")
	if OS.get_environment("STAGE_TRANSITION_CLEANUP_REVERSE") == "1":
		var begin := source.find("static func _drain_threaded_texture_prewarm()")
		var end := source.find("\n\nstatic func ", begin + 1)
		var original := source.substr(begin, end - begin)
		var mutated := original.replace("_detached_threaded_texture_paths[path] = true", "resource = ResourceLoader.load_threaded_get(path)")
		_expect(mutated != original, "cleanup reverse restores the old pending synchronous get")
		source = source.substr(0, begin) + mutated + source.substr(end)
	var globals_begin := source.find("const HARVEST_KIND_TEXTURE :=")
	source = source.substr(0, globals_begin) + source.substr(globals_begin).replace("ResourceLoader.load_threaded_get_status(", "_probe_status(").replace("ResourceLoader.load_threaded_get(", "_probe_get(")
	source += "\nstatic var _probe_gets := 0\nstatic func _probe_status(_path: String, _progress: Array = []) -> int:\n\treturn ResourceLoader.THREAD_LOAD_IN_PROGRESS\nstatic func _probe_get(_path: String) -> Resource:\n\t_probe_gets += 1\n\treturn null\n"
	var script := GDScript.new()
	script.source_code = source
	var compiled := script.reload() == OK
	_expect(compiled, "instrumented loader compiles")
	if not compiled:
		return
	var loader: Object = script.new()
	loader._threaded_texture_prewarm_path = PATHS[0]
	loader.clear_caches()
	_expect(int(loader._probe_gets) == 0, "cache reset never gets a pending request synchronously")
	_expect(loader._detached_threaded_texture_paths.has(PATHS[0]), "cache reset detaches pending request with terminal owner retained")
	_expect(str(loader._threaded_texture_prewarm_path).is_empty(), "cache reset releases the shared slot")
	print("STAGE_TRANSITION_CLEANUP sync_gets=%d detached=%s" % [int(loader._probe_gets), loader._detached_threaded_texture_paths.has(PATHS[0])])
	loader._threaded_texture_prewarm_path = PATHS[1]
	loader.clear_caches_except([PATHS[0]])
	_expect(int(loader._probe_gets) == 0 and loader._detached_threaded_texture_paths.has(PATHS[1]), "retained-cache reset also detaches pending request without a synchronous get")
