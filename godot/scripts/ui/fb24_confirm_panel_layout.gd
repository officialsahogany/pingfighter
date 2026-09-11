extends PanelContainer
const Language := preload("res://scripts/core/language_settings.gd")
# v1 manifest safe inset [34,7,34,7] at 200x54. StyleBoxTexture uses
# source [64,28] slices at 1:1, hence its safe inset is twice the 2x target.
const BUTTON_SAFE_INSET := Vector2(68, 14)
const BUTTON_TEXT_GAP := 6.0
const BUTTON_OUTLINE := 3.0
## Content minima can shrink after wrapped/localized labels receive their width.
var _fit_pending := false


func _draw() -> void:
	var chrome := get_theme_stylebox("panel")
	if chrome.has_method("draw_segmented"):
		chrome.draw_segmented(get_canvas_item(), Rect2(Vector2.ZERO, size))


func _ready() -> void:
	fit_buttons()
	minimum_size_changed.connect(_queue_fit)
	visibility_changed.connect(_queue_fit)
	_queue_fit()

func fit_buttons() -> void:
	var row := get_node("DialogMargin/DialogVBox/ButtonRow")
	var width := 200.0
	var height := 64.0
	for button: Button in row.get_children():
		var font := button.get_theme_font("font")
		var font_size := button.get_theme_font_size("font_size")
		for locale in Language.get_language_options():
			for key in ["main_menu.new_journey", "main_menu.cancel", "main_menu.yes", "main_menu.no"]:
				var label := str(Language.TEXT.get(locale, {}).get(key, key))
				width = maxf(width, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 2 * (BUTTON_SAFE_INSET.x + BUTTON_TEXT_GAP + BUTTON_OUTLINE))
		height = maxf(height, font.get_height(font_size) + 2 * (BUTTON_SAFE_INSET.y + BUTTON_TEXT_GAP + BUTTON_OUTLINE))
	for button: Button in row.get_children():
		button.custom_minimum_size = Vector2(ceilf(width), ceilf(height))
		button.add_theme_constant_override("outline_size", int(BUTTON_OUTLINE))

static func button_safe_rect(rect: Rect2) -> Rect2:
	return rect.grow_individual(-BUTTON_SAFE_INSET.x, -BUTTON_SAFE_INSET.y, -BUTTON_SAFE_INSET.x, -BUTTON_SAFE_INSET.y)


func _queue_fit() -> void:
	if _fit_pending:
		return
	_fit_pending = true
	call_deferred("_fit_content")


func _fit_content() -> void:
	_fit_pending = false
	if not is_inside_tree():
		return
	var desired := get_combined_minimum_size()
	size = desired
	position = (get_parent_area_size() - size) * 0.5
	queue_redraw()
