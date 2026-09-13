extends SceneTree

const Cursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const PATH := "res://assets/sprites/hud/stage2_layered_tree_sprites_imagegen_v3.png"

var cursor: RefCounted
var retained: RefCounted
var quit_marked := false


func _init() -> void:
	if OS.get_environment("L1_QUIT_CASE") == "init_quit":
		node_added.connect(_watch_quit_coordinator)
		cursor = Cursor.new()
		cursor.texture_step(PATH)
		print("L1_QUIT_INFLIGHT pool=%d" % Cursor.active_task_count())
		_quit_now()
		return
	_run.call_deferred()


func _watch_quit_coordinator(node: Node) -> void:
	if node.name == "ApplicationQuitCoordinator":
		node.tree_exited.connect(_record_drained)


func _run() -> void:
	var mode := OS.get_environment("L1_QUIT_CASE")
	root.get_node("ApplicationQuitCoordinator").tree_exited.connect(_record_drained)
	if mode == "managed":
		root.get_node("ApplicationQuitCoordinator").current_scene_released.connect(_late_admission)
	elif mode == "event_drop":
		retained = load("res://scripts/stages/stage2/stage2_monkey_banana_event.gd").new()
	elif mode == "controller_drop":
		retained = load("res://scripts/core/battle_boot_resource_prewarm_controller.gd").new()
	elif mode == "scene_teardown":
		retained = load("res://scripts/core/battle_scene_teardown_lifecycle.gd").new()
	if mode in ["native", "facade_error"]:
		ResourceLoader.load_threaded_request(PATH, "Texture2D", true)
		while ResourceLoader.load_threaded_get_status(PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await process_frame
		Loader._threaded_texture_prewarm_path = PATH
		Loader._start_threaded_resource_harvest(PATH, Loader.HARVEST_KIND_TEXTURE)
	if mode == "event_drop":
		retained.prewarm_assets_step()
	else:
		cursor = Cursor.new()
		cursor.texture_step(PATH)
	print("L1_QUIT_INFLIGHT pool=%d" % Cursor.active_task_count())
	if mode in ["cursor_drop", "event_drop", "controller_drop", "scene_teardown"]:
		_mark_quit()
	if mode == "cursor_drop":
		cursor = null
	elif mode == "event_drop":
		retained = null
	elif mode == "controller_drop":
		retained = null
	elif mode == "scene_teardown":
		var owner := Node.new()
		retained.exit_tree(owner, null, Callable(), {})
		owner.free()
	if mode in ["cursor_drop", "event_drop", "controller_drop", "scene_teardown"]:
		print("L1_LIFECYCLE_REMAINING=%d" % Cursor.active_task_count())
	if mode == "facade_error":
		_quit_now.call_deferred()
		_invoke_broken_facade()
		return
	_quit_now()


func _invoke_broken_facade() -> void:
	print("L1_EXPECTED_FACADE_ERROR")
	var broken_facade: Object = RefCounted.new()
	broken_facade.l1_missing_facade_method()


func _quit_now() -> void:
	_mark_quit()
	if OS.get_environment("L1_QUIT_CASE") == "managed":
		root.get_node("ApplicationQuitCoordinator").request_quit()
	else:
		quit(0)


func _mark_quit() -> void:
	if not quit_marked:
		quit_marked = true
		print("[L1-Quit] wall=%.6f case=%s" % [Time.get_unix_time_from_system(), OS.get_environment("L1_QUIT_CASE")])


func _record_drained() -> void:
	var native := Loader.get_threaded_resource_harvest_diagnostics_for_tests()
	print("L1_QUIT_DRAIN pool=%d native=%s" % [Cursor.active_task_count(), native.active_path])


func _late_admission() -> void:
	var late := Cursor.new()
	late.texture_step(PATH)
	print("L1_LATE_ADMISSION=%d" % Cursor.active_task_count())
