extends SceneTree

const Runtime := preload("res://scripts/items/mythic_item_runtime.gd")
const Catalog := preload("res://scripts/items/mythic_item_catalog.gd")
const CinematicRuntime := preload("res://scripts/items/mythic_item_acquisition_cinematic_runtime.gd")

var _failures: Array[String] = []
var _output := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_output = OS.get_environment("STUTTER_H_HOST_PROBE_OUTPUT")
	if _output.is_empty() or DisplayServer.get_name() == "headless":
		push_error("H host probe requires a window and an output directory")
		quit(1)
		return
	var main_result := await _verify_host(false)
	var worker_result := await _verify_host(true)
	_expect(main_result.get("node_types") == worker_result.get("node_types"), "both build lanes must retain the same node graph")
	var report := {
		"main": main_result, "worker": worker_result,
		"display_server": DisplayServer.get_name(),
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"rendering_driver": RenderingServer.get_current_rendering_driver_name(),
		"video_adapter_api": RenderingServer.get_video_adapter_api_version(),
		"acceptance": "targeted_functional_only; timings may be contaminated; second lane has warm assets",
		"failures": _failures,
	}
	var file := FileAccess.open(_output.path_join("host.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	for failure in _failures:
		push_error(failure)
	print("stutter_h_cinematic_host_probe: %s main_build_us=%d main_poll_frames=%d worker_poll_frames=%d" % ["ok" if _failures.is_empty() else "FAILED", main_result.get("build_usec", 0), main_result.get("build_poll_frames", 0), worker_result.get("build_poll_frames", 0)])
	await process_frame
	quit(0 if _failures.is_empty() else 1)


func _verify_host(worker: bool) -> Dictionary:
	if worker:
		OS.set_environment(CinematicRuntime.THREADED_HOST_BUILD_REVERSE_FIXTURE_ENV, "1")
	var runtime := Runtime.new()
	while not runtime.prewarm_initialization_step(true, false):
		pass
	var owner := Node2D.new()
	root.add_child(owner)
	var calls := 0
	var poll_frames := 0
	var done := false
	while not done and calls < 1200:
		calls += 1
		done = runtime.prewarm_acquisition_cinematic_step(owner)
		if runtime.get_acquisition_cinematic_prewarm_debug_label() == "host.build_poll":
			poll_frames += 1
		await process_frame
	_expect(done, "staged acquisition host must finish: worker=" + str(worker))
	var host: Node2D = runtime.acquisition_cinematic
	var result := {"calls": calls, "build_poll_frames": poll_frames, "build_usec": runtime.acquisition_cinematic_runtime.host_build_elapsed_usec}
	if host != null:
		_expect(host.get_parent() == owner and not host.visible, "completed host must be attached and hidden")
		var types: Array[String] = []
		for node in host.find_children("*", "", true, false):
			types.append(node.get_class())
		types.sort()
		result["node_types"] = types
		var item := Catalog.new().build_item_by_name("heavenly_cape")
		_expect(runtime.start_acquisition_cinematic(item, Vector2(220, 330), owner), "prewarmed host must support first acquisition")
		_expect(runtime.acquisition_cinematic == host, "first acquisition must reuse the prewarmed host")
		for delta in [1.21, 0.41, 0.51, 0.51]:
			host.update(delta)
		for _frame in range(8):
			await process_frame
		await RenderingServer.frame_post_draw
		var capture := root.get_texture().get_image()
		_expect(capture.get_size() == Vector2i(760, 750), "capture must preserve the full 760x750 playfield")
		_expect(capture.save_png(_output.path_join("host_worker.png" if worker else "host_main.png")) == OK, "capture must be saved")
		runtime.reset_round()
		_expect(not host.visible and not runtime.is_acquisition_cinematic_active(), "round reset must hide and deactivate the retained host")
		runtime.acquisition_cinematic = null
	else:
		_expect(false, "staged prewarm must materialize the production host")
	owner.queue_free()
	await process_frame
	if worker:
		OS.unset_environment(CinematicRuntime.THREADED_HOST_BUILD_REVERSE_FIXTURE_ENV)
	return result


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
