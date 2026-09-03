extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const VIEW_SIZE := Vector2i(1920, 1080)
const MENU_PATH := "res://scenes/main_menu.tscn"
const IDLE_OUT := "res://../tmp/main_menu_hwangyeokjeon_idle.png"
const FOG_LATE_OUT := "res://../tmp/main_menu_hwangyeokjeon_fog_t10.png"
const OPENING_OUT := "res://../tmp/main_menu_hwangyeokjeon_opening.png"
const CAPSULE_OUT := "res://../tmp/main_menu_hwangyeokjeon_capsule_460.png"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().find("headless") >= 0:
		_fail("windowed renderer required")
		return
	LanguageSettings.set_test_locale_override("ko")
	root.size = VIEW_SIZE
	root.content_scale_size = VIEW_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	var packed := load(MENU_PATH) as PackedScene
	if packed == null:
		_fail("main menu scene failed to load")
		return
	var menu := packed.instantiate()
	root.add_child(menu)
	current_scene = menu
	for _frame_index in range(8):
		await process_frame
	var reveal := menu.get_node_or_null("RevealLayer")
	if reveal != null and reveal.has_method("_finish_reveal"):
		reveal.call("_finish_reveal")
	for _frame_index in range(8):
		await process_frame
	if not _capture(IDLE_OUT):
		await _cleanup(menu)
		return
	var ambient := menu.get_node_or_null("AmbientLayer") as Control
	if ambient != null:
		ambient.set_process(false)
		ambient.set("elapsed_time", 10.55)
		ambient.queue_redraw()
		for _frame_index in range(4):
			await process_frame
	if not _capture(FOG_LATE_OUT):
		await _cleanup(menu)
		return

	menu.set_process(false)
	var transition_state: Object = menu.get("start_transition_state")
	var transition_layer := menu.get_node_or_null("StartTransitionLayer") as Control
	if transition_state == null or transition_layer == null:
		_fail("gate transition owners were not created")
		await _cleanup(menu)
		return
	transition_state.begin()
	transition_state.advance(0.55)
	var button_stack := menu.get_node_or_null("ButtonStack") as Control
	if ambient != null:
		ambient.modulate.a = 0.0
	if button_stack != null:
		button_stack.modulate.a = 0.0
	transition_layer.visible = true
	transition_layer.queue_redraw()
	for _frame_index in range(8):
		await process_frame
	if not _capture(OPENING_OUT):
		await _cleanup(menu)
		return

	await _cleanup(menu)
	LanguageSettings.set_test_locale_override("")
	print("main_menu_hwangyeokjeon_live_pixel_qa: idle=%s fog_t10=%s opening=%s" % [ProjectSettings.globalize_path(IDLE_OUT), ProjectSettings.globalize_path(FOG_LATE_OUT), ProjectSettings.globalize_path(OPENING_OUT)])
	print("main_menu_hwangyeokjeon_live_pixel_qa: ok")
	quit(0)


func _capture(path: String) -> bool:
	var image := root.get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		_fail("viewport capture failed: %s" % path)
		return false
	if image.get_size() != VIEW_SIZE:
		_fail("unexpected capture size %s for %s" % [str(image.get_size()), path])
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../tmp"))
	var save_error := image.save_png(ProjectSettings.globalize_path(path))
	if save_error != OK:
		_fail("capture save failed (%d): %s" % [save_error, path])
		return false
	if path == IDLE_OUT:
		var capsule := image.duplicate()
		capsule.resize(460, 259, Image.INTERPOLATE_LANCZOS)
		var capsule_error: Error = capsule.save_png(ProjectSettings.globalize_path(CAPSULE_OUT))
		if capsule_error != OK:
			_fail("capsule capture save failed (%d)" % capsule_error)
			return false
	return true


func _cleanup(menu: Node) -> void:
	for property_name in ["main_menu_bgm_player", "start_transition_sfx_player"]:
		var player := menu.get(property_name) as AudioStreamPlayer
		if player != null:
			player.stop()
			player.stream = null
	current_scene = null
	menu.queue_free()
	for _frame_index in range(4):
		await process_frame


func _fail(message: String) -> void:
	LanguageSettings.set_test_locale_override("")
	push_error("main_menu_hwangyeokjeon_live_pixel_qa: %s" % message)
	quit(1)
