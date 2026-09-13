extends SceneTree

var resources: Array[Resource] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var mode := OS.get_environment("L1_TOKEN_MODE")
	if mode in ["race", "race_defer", "race_settle"]:
		var directory := "user://l1_token_race_%d" % OS.get_process_id()
		DirAccess.make_dir_recursive_absolute(directory)
		var deadline := Time.get_ticks_msec() + 60000
		for index in range(1000):
			var path := directory.path_join("resource_%d.tres" % index)
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string("[gd_resource type=\"Resource\" format=3]\n\n[resource]\n")
			file.close()
			if ResourceLoader.load_threaded_request(path, "Resource", false) != OK:
				quit(1)
				return
			# Native token race probe only. No production or performance leg uses
			# this busy poll: harvest at the first terminal observation so a worker
			# can still be releasing its internal reference.
			while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if Time.get_ticks_msec() > deadline:
					quit(1)
					return
			if mode == "race_defer":
				await process_frame
			elif mode == "race_settle":
				OS.delay_usec(2000)
			var resource: Resource = ResourceLoader.load_threaded_get(path)
			if resource == null:
				quit(1)
				return
			resource = null
		await process_frame
		await process_frame
		print("L1_TOKEN_PROBE mode=", mode, " submitted=1000 harvested=1000")
		print("L1_TOKEN_PROBE_END")
		quit(0)
		return
	var paths: Array[String] = [
		"res://scripts/core/stage_clear_result_stage_snapshot_builder.gd",
		"res://scripts/stages/stage2/stage2_actor_renderer.gd",
		"res://scripts/stages/stage3/stage3_actor_renderer.gd",
		"res://voice/dalzidefeat.mp3",
	]
	if mode == "none":
		paths.clear()
	for path in paths:
		if mode == "sync":
			resources.append(ResourceLoader.load(path))
		elif ResourceLoader.load_threaded_request(path, "", mode == "harvest_subthreads") != OK:
			push_error("L1 token request failed: " + path)
			quit(1)
			return
	if mode not in ["sync", "none"]:
		var deadline := Time.get_ticks_msec() + 90000
		for path in paths:
			while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if Time.get_ticks_msec() > deadline:
					push_error("L1 token timeout")
					quit(1)
					return
				await process_frame
			if mode in ["harvest", "harvest_subthreads"]:
				resources.append(ResourceLoader.load_threaded_get(path))
	var pending: Dictionary = {}
	for path in paths:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			pending[path] = status
	print("L1_TOKEN_PROBE mode=", mode, " pending=", JSON.stringify(pending), " resources=", resources.size())
	resources.clear()
	await process_frame
	await process_frame
	print("L1_TOKEN_PROBE_END")
	quit(0)
