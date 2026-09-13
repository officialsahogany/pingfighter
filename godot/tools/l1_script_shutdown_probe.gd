extends "res://scripts/core/loading_script_scene_tree.gd"

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const PATH := "res://assets/sprites/hud/stage2_layered_tree_sprites_imagegen_v3.png"


func _initialize() -> void:
	super._initialize()
	print("L1_SCRIPT_INITIALIZE ticks_ms=%d" % Time.get_ticks_msec())
	# Isolate the SceneTree hook from rev1-c's autoload safety net. This is before
	# root enters the tree, so freeing this node does not invoke its exit hook.
	var coordinator := root.get_node_or_null("ApplicationQuitCoordinator")
	if coordinator != null:
		coordinator.free()
	quit(1)
	print("L1_SCRIPT_REQUEST_BEGIN ticks_ms=%d" % Time.get_ticks_msec())
	var request := ResourceLoader.load_threaded_request(PATH, "Texture2D", true)
	if request != OK:
		push_error("L1 native request failed")
		return
	var deadline := Time.get_ticks_msec() + 3000
	while ResourceLoader.load_threaded_get_status(PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if Time.get_ticks_msec() >= deadline:
			push_error("L1 native request deadline")
			return
		OS.delay_msec(1)
	print("L1_SCRIPT_REQUEST_TERMINAL ticks_ms=%d" % Time.get_ticks_msec())
	Loader._threaded_texture_prewarm_path = PATH
	if not Loader._start_threaded_resource_harvest(PATH, Loader.HARVEST_KIND_TEXTURE):
		push_error("L1 native harvest did not start")
		return
	print("L1_SCRIPT_NATIVE_STARTED autoload_absent=%s" % (root.get_node_or_null("ApplicationQuitCoordinator") == null))
	match OS.get_environment("L1_SCRIPT_SHUTDOWN_PROBE_MODE"):
		"orphan":
			Loader._threaded_resource_harvest_path = ""
		"error":
			print("L1_EXPECTED_PROPERTY_ERROR")
			var facade: Object = RefCounted.new()
			print(facade.tree_source_image)
			return
		"wm":
			notification(Window.NOTIFICATION_WM_CLOSE_REQUEST)
		"root_close":
			root.close_requested.emit()
	quit(0)
