extends RefCounted

const Language := preload("res://scripts/core/language_settings.gd")
const Gamepad := preload("res://scripts/core/gamepad_input.gd")

signal confirmed
signal cancelled

var new_button: Button
var dialog: Control
var prompt: Label
var confirm_button: Button
var cancel_button: Button
var notice: Label
var busy := false
var deletion_pending := false
var _available := false
var _notice_key := ""


func configure(menu: Control, stack: VBoxContainer, template: Control, font: Font) -> void:
	new_button = Button.new()
	new_button.name = "NewJourneyButton"
	new_button.custom_minimum_size = Vector2(280, 40)
	new_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	new_button.add_theme_font_override("font", font)
	new_button.add_theme_font_size_override("font_size", 22)
	new_button.mouse_filter = Control.MOUSE_FILTER_STOP
	stack.add_child(new_button)
	new_button.pressed.connect(open_confirmation)
	# Reuse the menu's established confirmation layout, fonts and panel styles.
	# No signal connections are duplicated from the quit dialog.
	dialog = template.duplicate(Node.DUPLICATE_SCRIPTS) as Control
	dialog.name = "NewJourneyConfirmOverlay"
	dialog.visible = false
	menu.add_child(dialog)
	var panel := dialog.get_node("DialogPanel") as Control
	panel.custom_minimum_size.x = 800.0
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt = dialog.get_node("DialogPanel/DialogMargin/DialogVBox/PromptLabel") as Label
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_button = dialog.get_node("DialogPanel/DialogMargin/DialogVBox/ButtonRow/YesButton") as Button
	cancel_button = dialog.get_node("DialogPanel/DialogMargin/DialogVBox/ButtonRow/NoButton") as Button
	confirm_button.pressed.connect(_confirm)
	cancel_button.pressed.connect(close_confirmation)
	notice = Label.new()
	notice.name = "RunResumeNotice"
	notice.add_theme_font_override("font", font)
	notice.add_theme_font_size_override("font_size", 20)
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	notice.offset_left = -400
	notice.offset_right = 400
	notice.offset_top = -235
	notice.offset_bottom = -185
	refresh_language()
	set_available(false)


func set_available(available: bool) -> void:
	_available = available
	if new_button != null: new_button.visible = available


func set_busy(value: bool) -> void:
	busy = value
	new_button.disabled = value
	confirm_button.disabled = value
	cancel_button.disabled = value or deletion_pending


func is_confirmation_open() -> bool:
	return dialog != null and dialog.visible


func open_confirmation() -> void:
	if busy or not _available or is_confirmation_open(): return
	dialog.visible = true
	cancel_button.grab_focus()


func close_confirmation() -> void:
	if busy or deletion_pending or not is_confirmation_open(): return
	dialog.visible = false
	new_button.grab_focus()
	cancelled.emit()


func _confirm() -> void:
	if busy or not is_confirmation_open(): return
	set_busy(true)
	confirmed.emit()


func handle_confirmation_input(event: InputEvent) -> bool:
	if not is_confirmation_open(): return false
	if busy: return true
	if Gamepad.is_cancel_event(event) or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		close_confirmation()
	elif Gamepad.is_confirm_event(event):
		if dialog.get_viewport().gui_get_focus_owner() == confirm_button:
			_confirm()
		else:
			close_confirmation()
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			if dialog.get_viewport().gui_get_focus_owner() == confirm_button:
				cancel_button.grab_focus()
			else:
				confirm_button.grab_focus()
	# Native Controls own pointer and keyboard focus navigation. Other menu
	# shortcuts are suppressed while the dialog is open.
	return Gamepad.is_gamepad_event(event) or (event is InputEventKey and event.keycode == KEY_ESCAPE)


func refresh_language() -> void:
	new_button.text = Language.translate("main_menu.new_journey")
	prompt.text = Language.translate("main_menu.new_journey_prompt")
	confirm_button.text = Language.translate("main_menu.new_journey")
	cancel_button.text = Language.translate("main_menu.cancel")
	if not _notice_key.is_empty(): notice.text = Language.translate(_notice_key)


func show_failure(key: String = "main_menu.resume_failed") -> void:
	_notice_key = key
	notice.text = Language.translate(key)
