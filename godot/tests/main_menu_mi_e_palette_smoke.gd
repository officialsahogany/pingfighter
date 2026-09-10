extends SceneTree

# Real scene/native GUI input. Windowed mode adds UI-008 pixel counterproof;
# headless mode only certifies state routing and palette contracts.
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const VIEW_SIZE := Vector2i(1920, 1080)
const OUTSIDE := Vector2(100, 500)

var failure_count := 0
var capture_dir := ""
var red_outline := false
var menu: Control
var receipts: Array[Dictionary] = []


func _init() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--mi-e-capture-dir="):
			capture_dir = argument.trim_prefix("--mi-e-capture-dir=")
		if argument == "--mi-e-red-outline":
			red_outline = true
	call_deferred("_run")


func _run() -> void:
	LanguageSettings.set_test_locale_override("ko")
	var save_service := root.get_node_or_null("TowerRunSaveCoordinator")
	if save_service != null:
		var private_path := ProjectSettings.globalize_path("res://.godot/mi_e_palette_%d.cfg" % OS.get_process_id())
		_expect(bool(save_service.call("set_save_path", private_path)), "palette QA must use a private empty save slot")
	root.size = VIEW_SIZE
	root.content_scale_size = VIEW_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	if not capture_dir.is_empty():
		_expect(DisplayServer.get_name() != "headless", "pixel evidence requires a real window")
		DirAccess.make_dir_recursive_absolute(capture_dir)
	var packed := load("res://scenes/main_menu.tscn") as PackedScene
	menu = packed.instantiate() as Control
	root.add_child(menu)
	current_scene = menu
	await _settle()
	menu.get_node("RevealLayer").call("_finish_reveal")
	await _settle()
	# Freeze unrelated clocks, not input/state owners, for exact pixel deltas.
	menu.set_process(false)
	var ambient := menu.get_node("AmbientLayer") as Control
	ambient.set_process(false)
	ambient.set("elapsed_time", 10.55)
	ambient.queue_redraw()
	var prompt: Control = menu.get("touch_start_prompt")
	prompt.set("elapsed_sec", 0.0)
	prompt.call("sync_visual", false)
	await _settle()
	var label := prompt.get_node("PromptTextCenter/PromptText") as Label
	var ink := label.get_theme_color("font_color")
	_expect(ink.r < 0.25 and ink.g < 0.25 and ink.b < 0.25, "live prompt must have ink glyph interiors")
	_expect(label.get_theme_constant("outline_size") == 0, "live prompt must not depend on an outline")
	await _exercise(menu.get_node("OnlineButton") as Button, "online")
	_expect(current_scene == menu and not bool(menu.get("transitioning")), "drag-off press must not navigate")
	_cancel_input()
	await _settle()
	var overlay := menu.get_node("QuitConfirmOverlay") as Control
	_expect(overlay.visible, "production gamepad cancel input must open quit confirmation")
	var row := "QuitConfirmOverlay/DialogPanel/DialogMargin/DialogVBox/ButtonRow/"
	await _exercise(menu.get_node(row + "YesButton") as Button, "quit_yes")
	await _exercise(menu.get_node(row + "NoButton") as Button, "quit_no")
	_expect(overlay.visible and not bool(menu.get("transitioning")), "drag-off confirmation presses must not quit/cancel")
	_cancel_input()
	await _settle()
	_expect(not overlay.visible, "production gamepad cancel must dismiss quit confirmation")
	if not capture_dir.is_empty():
		var file := FileAccess.open(capture_dir.path_join("pixel_receipts.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(receipts, "\t"))
	LanguageSettings.set_test_locale_override("")
	current_scene = null
	menu.queue_free()
	await _settle()
	if failure_count == 0:
		print("main_menu_mi_e_palette_smoke: ok")
	quit(0 if failure_count == 0 else 1)


func _exercise(button: Button, tag: String) -> void:
	var previous_failures := failure_count
	_expect(button.is_visible_in_tree() and not button.disabled, "%s must be live" % tag)
	var normal := button.get_theme_stylebox("normal") as StyleBoxFlat
	var hover := button.get_theme_stylebox("hover") as StyleBoxFlat
	var pressed := button.get_theme_stylebox("pressed") as StyleBoxFlat
	var focus := button.get_theme_stylebox("focus") as StyleBoxFlat
	_expect(normal.border_color == hover.border_color and normal.border_color == pressed.border_color, "%s must keep border color fixed" % tag)
	for style in [normal, hover, pressed]:
		var fill: Color = style.bg_color
		_expect(fill.r >= fill.g and fill.g >= fill.b and fill.r - fill.b < 0.12, "%s must use neutral ink, without cyan, purple or gold" % tag)
	_expect(focus.get_border_width_min() == 0 and focus.bg_color.a > 0.0, "%s focus must be an interior fill" % tag)
	var previous_focus := root.gui_get_focus_owner()
	if previous_focus != null:
		previous_focus.release_focus()
	_move(OUTSIDE)
	await _settle()
	_expect(button.get_draw_mode() == BaseButton.DRAW_NORMAL, "%s idle input state" % tag)
	var idle := await _capture(tag + "_idle")
	if red_outline:
		# Deliberate UI-008 regression, on a duplicated style in this test process.
		var broken := hover.duplicate() as StyleBoxFlat
		broken.set_border_width_all(4)
		broken.border_color = Color.WHITE
		broken.set_corner_radius_all(0)
		broken.expand_margin_left = 4.0
		broken.expand_margin_top = 4.0
		broken.expand_margin_right = 4.0
		broken.expand_margin_bottom = 4.0
		button.add_theme_stylebox_override("hover", broken)
	_move(button.get_global_rect().get_center())
	await _settle()
	_expect(button.get_draw_mode() == BaseButton.DRAW_HOVER, "%s native mouse enter must hover" % tag)
	var hovered := await _capture(tag + "_hover")
	_press(button.get_global_rect().get_center(), true)
	await _settle()
	_expect(button.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED], "%s native button down must press" % tag)
	var pushed := await _capture(tag + "_pressed")
	_move(OUTSIDE, MOUSE_BUTTON_MASK_LEFT)
	_press(OUTSIDE, false)
	button.release_focus()
	await _settle()
	_expect(button.get_draw_mode() == BaseButton.DRAW_NORMAL, "%s native mouse exit/release must return idle" % tag)
	var restored := await _capture(tag + "_restored")
	button.grab_focus()
	await _settle()
	_expect(button.has_focus(), "%s keyboard focus must be visible" % tag)
	var focused := await _capture(tag + "_focus")
	button.release_focus()
	if not capture_dir.is_empty():
		_expect(idle.get_size() == VIEW_SIZE, "acceptance capture must be 1920x1080")
		_check_pixels(button.get_global_rect(), idle, hovered, pushed, restored, focused, tag)
	if red_outline:
		button.add_theme_stylebox_override("hover", hover)
	if failure_count == previous_failures:
		print("MI_E_INPUT %s idle>hover>pressed>outside>idle>focus verified" % tag)


func _check_pixels(rect: Rect2, idle: Image, hovered: Image, pushed: Image, restored: Image, focused: Image, tag: String) -> void:
	var bounds := Rect2i(rect)
	var corners := 0
	var pressed_corners := 0
	var focus_corners := 0
	var restored_delta := 0
	var interior_hover := 0.0
	var interior_press := 0.0
	var interior_focus := 0.0
	var count := 0
	for y in range(bounds.position.y - 4, bounds.end.y + 4):
		for x in range(bounds.position.x - 4, bounds.end.x + 4):
			var point := Vector2i(x, y)
			var a := idle.get_pixelv(point)
			var h := hovered.get_pixelv(point)
			var p := pushed.get_pixelv(point)
			var f := focused.get_pixelv(point)
			var local := point - bounds.position
			var corner := (local.x < 2 or local.x >= bounds.size.x - 2) and (local.y < 2 or local.y >= bounds.size.y - 2)
			if not bounds.has_point(point) or corner:
				corners += int(a != h)
				pressed_corners += int(a != p)
				focus_corners += int(a != f)
			if a != restored.get_pixelv(point):
				restored_delta += 1
			if bounds.grow(-8).has_point(point):
				interior_hover += h.get_luminance() - a.get_luminance()
				interior_press += p.get_luminance() - h.get_luminance()
				interior_focus += f.get_luminance() - a.get_luminance()
				count += 1
	interior_hover /= maxi(count, 1)
	interior_press /= maxi(count, 1)
	interior_focus /= maxi(count, 1)
	var receipt := {"button": tag, "rect": [bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y], "outside_hover_changed_pixels": corners, "outside_pressed_changed_pixels": pressed_corners, "outside_focus_changed_pixels": focus_corners, "restored_changed_pixels": restored_delta, "interior_hover_luminance_delta": interior_hover, "interior_press_luminance_delta": interior_press, "interior_focus_luminance_delta": interior_focus}
	receipts.append(receipt)
	print("MI_E_PIXELS " + JSON.stringify(receipt))
	_expect(corners == 0 and pressed_corners == 0 and focus_corners == 0, "UI-008 %s outside silhouette rectangular-corner delta must be zero" % tag)
	_expect(interior_hover > 0.02 and interior_press < -0.02 and interior_focus > 0.02, "UI-001 %s must visibly lift/darken inside its silhouette" % tag)
	_expect(restored_delta == 0, "%s reverse input must restore idle pixels exactly" % tag)


func _capture(tag: String) -> Image:
	if capture_dir.is_empty():
		return null
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image()
	_expect(result.save_png(capture_dir.path_join(tag + ".png")) == OK, "capture must save: " + tag)
	return result


func _move(point: Vector2, mask: int = 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = mask
	root.push_input(event, true)


func _press(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event, true)


func _cancel_input() -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_B
	event.pressed = true
	root.push_input(event, true)
	var release := InputEventJoypadButton.new()
	release.button_index = JOY_BUTTON_B
	release.pressed = false
	root.push_input(release, true)


func _settle() -> void:
	for _frame in range(4):
		await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failure_count += 1
		push_error(message)
