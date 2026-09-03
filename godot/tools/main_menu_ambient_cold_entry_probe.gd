extends SceneTree

const VIEW_SIZE := Vector2i(1920, 1080)
const MAIN_MENU_SCENE_PATH := "res://scenes/main_menu.tscn"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = VIEW_SIZE
	root.content_scale_size = VIEW_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE

	var total_started_usec := Time.get_ticks_usec()
	var load_started_usec := Time.get_ticks_usec()
	var packed := load(MAIN_MENU_SCENE_PATH) as PackedScene
	var load_usec := Time.get_ticks_usec() - load_started_usec
	if packed == null:
		_fail("main menu scene failed to load")
		return

	var instantiate_started_usec := Time.get_ticks_usec()
	var menu := packed.instantiate()
	var instantiate_usec := Time.get_ticks_usec() - instantiate_started_usec
	if menu == null:
		_fail("main menu scene failed to instantiate")
		return

	var attach_started_usec := Time.get_ticks_usec()
	root.add_child(menu)
	current_scene = menu
	var attach_ready_usec := Time.get_ticks_usec() - attach_started_usec
	_stop_background_prewarm(menu)

	var first_frame_started_usec := Time.get_ticks_usec()
	await process_frame
	var first_frame_usec := Time.get_ticks_usec() - first_frame_started_usec
	var total_usec := Time.get_ticks_usec() - total_started_usec
	var ambient := menu.get_node_or_null("AmbientLayer")
	if ambient == null:
		_fail("production AmbientLayer was not created")
		await _cleanup(menu)
		return

	print(
		"main_menu_ambient_cold_entry_probe: load_us=%d instantiate_us=%d attach_ready_us=%d first_frame_us=%d total_us=%d" % [
			load_usec,
			instantiate_usec,
			attach_ready_usec,
			first_frame_usec,
			total_usec,
		]
	)
	await _cleanup(menu)
	print("main_menu_ambient_cold_entry_probe: ok")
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
	for _frame_index in range(2):
		await process_frame


func _fail(message: String) -> void:
	push_error("main_menu_ambient_cold_entry_probe: %s" % message)
	quit(1)
