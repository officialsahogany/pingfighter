extends SceneTree

const VIEW_SIZE := Vector2i(1920, 1080)
const MAIN_MENU_SCENE_PATH := "res://scenes/main_menu.tscn"
const CAPTURE_PATH := "res://../tmp/r5a4_main_menu_ambient_vulkan_1920x1080.png"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var display_server := DisplayServer.get_name()
	if display_server.to_lower().contains("headless"):
		_fail("windowed renderer required")
		return
	root.size = VIEW_SIZE
	root.content_scale_size = VIEW_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE

	var packed := load(MAIN_MENU_SCENE_PATH) as PackedScene
	if packed == null:
		_fail("main menu scene failed to load")
		return
	var menu := packed.instantiate()
	if menu == null:
		_fail("main menu scene failed to instantiate")
		return
	root.add_child(menu)
	current_scene = menu
	_stop_background_prewarm(menu)

	for _frame_index in range(8):
		await process_frame
	var reveal := menu.get_node_or_null("RevealLayer")
	if reveal != null and reveal.has_method("_finish_reveal"):
		reveal.call("_finish_reveal")
	var ambient := menu.get_node_or_null("AmbientLayer") as Control
	if ambient == null:
		_fail("production AmbientLayer was not created")
		await _cleanup(menu)
		return
	ambient.set_process(false)
	ambient.set("elapsed_time", 10.55)
	ambient.queue_redraw()
	for _frame_index in range(8):
		await process_frame

	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("viewport capture failed")
		await _cleanup(menu)
		return
	if image.get_size() != VIEW_SIZE:
		_fail("unexpected capture size: %s" % str(image.get_size()))
		await _cleanup(menu)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../tmp"))
	var save_error := image.save_png(ProjectSettings.globalize_path(CAPTURE_PATH))
	if save_error != OK:
		_fail("capture save failed: %d" % save_error)
		await _cleanup(menu)
		return

	await _cleanup(menu)
	print(
		"main_menu_ambient_vulkan_qa: display=%s size=%s capture=%s" % [
			display_server,
			str(VIEW_SIZE),
			ProjectSettings.globalize_path(CAPTURE_PATH),
		]
	)
	print("main_menu_ambient_vulkan_qa: ok")
	quit(0)


func _stop_background_prewarm(menu: Node) -> void:
	menu.set_process(false)
	var prewarm := menu.get("character_select_prewarm") as Object
	if prewarm != null and prewarm.has_method("cancel_and_drain_current_request"):
		prewarm.call("cancel_and_drain_current_request")
	menu.set("character_select_prewarm_finished", true)
	menu.set("character_select_prewarm", null)


func _cleanup(menu: Node) -> void:
	current_scene = null
	menu.queue_free()
	for _frame_index in range(3):
		await process_frame


func _fail(message: String) -> void:
	push_error("main_menu_ambient_vulkan_qa: %s" % message)
	quit(1)
