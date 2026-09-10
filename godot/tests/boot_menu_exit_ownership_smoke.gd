extends SceneTree

# expect-zero-object-leaks

const BOOT_SCENE := preload("res://scenes/boot_flow.tscn")
const MAIN_MENU_SCENE := preload("res://scenes/main_menu.tscn")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

var failure_count: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _verify_boot_exit()
	await _verify_main_menu_exit()
	# Let deferred renderer/audio releases finish before the zero-leak exit gate.
	ProjectResourceLoader.clear_caches()
	await process_frame
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if failure_count > 0:
		quit(1)
		return
	print("boot_menu_exit_ownership_smoke: ok")
	quit(0)


func _verify_boot_exit() -> void:
	var boot := BOOT_SCENE.instantiate()
	root.add_child(boot)
	await process_frame
	root.remove_child(boot)
	_expect(boot.logo_intro == null, "boot exit should release the logo intro owner")
	_expect(boot.view_layout == null, "boot exit should release the view-layout owner")
	_expect(
		boot.character_select_prewarm == null,
		"boot exit should release the character-select prewarm owner"
	)
	_expect(
		boot.main_menu_audio_controller == null,
		"boot exit should release its menu-audio controller reference"
	)
	boot.free()


func _verify_main_menu_exit() -> void:
	var menu := MAIN_MENU_SCENE.instantiate()
	root.add_child(menu)
	await process_frame
	var reveal := menu.get_node_or_null("RevealLayer")
	if reveal != null and reveal.has_method("_finish_reveal"):
		reveal.call("_finish_reveal")
	var settings_button := menu.get_node_or_null("ButtonStack/SettingsButton") as Button
	_expect(settings_button != null, "main-menu exit probe should expose settings")
	if settings_button != null:
		settings_button.pressed.emit()
		await process_frame
	var settings_overlay: Object = menu.get("main_menu_settings_overlay")
	_expect(
		settings_overlay != null
		and settings_overlay.has_method("is_options_open")
		and bool(settings_overlay.is_options_open()),
		"main-menu exit probe should exercise the live settings session"
	)
	var escape_event := InputEventKey.new()
	escape_event.pressed = true
	@warning_ignore("int_as_enum_without_cast")
	escape_event.keycode = KEY_ESCAPE
	@warning_ignore("int_as_enum_without_cast")
	escape_event.physical_keycode = KEY_ESCAPE
	menu._input(escape_event)
	await process_frame
	_expect(
		settings_overlay != null
		and settings_overlay.has_method("is_active")
		and not bool(settings_overlay.is_active()),
		"main-menu exit probe should close settings before terminal teardown"
	)
	var ambient := menu.get_node_or_null("AmbientLayer")
	var title := menu.get_node("TitleLayer")
	# Interrupt the new owner mid-animation, not only after its normal finish.
	title.begin_reveal()
	root.remove_child(menu)
	_expect(not title.is_processing() and title.reveal_material == null and title.material == null and title.texture == null, "title exit must stop the alpha clock and release its material/textures")
	_expect(
		menu.character_select_prewarm == null,
		"main-menu exit should drain and release its background prewarm"
	)
	_expect(
		menu.start_transition_state == null,
		"main-menu exit should release the transition state owner"
	)
	_expect(
		menu.main_menu_audio_controller == null,
		"main-menu exit should release the audio controller owner"
	)
	_expect(ambient != null, "main-menu scene should include the ambient layer")
	if ambient != null:
		_expect(
			ambient.get("_ambient_state") == null,
			"ambient exit should release its RefCounted simulation state"
		)
	menu.free()


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failure_count += 1
	push_error(message)
