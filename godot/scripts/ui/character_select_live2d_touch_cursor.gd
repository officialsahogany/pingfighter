extends RefCounted

const CURSOR_TEXTURE_PATH := "res://assets/ui/cursors/han_miryang_touch_hand.svg"
const CHEST_HOVER_CURSOR_TEXTURE_PATH := (
	"res://assets/ui/cursors/han_miryang_touch_hand_chest_hover.svg"
)
const CURSOR_HOTSPOT := Vector2(22.0, 4.0)
const FULL_LIVE2D_REGION := Rect2(0.0, 0.0, 1.0, 1.0)

var _cursor_texture: Texture2D = null
var _chest_hover_cursor_texture: Texture2D = null
var _installed := false
var _active := false
var _chest_hover := false


func setup(owner: Control) -> void:
	if Engine.is_editor_hint() or owner == null:
		return
	_cursor_texture = load(CURSOR_TEXTURE_PATH) as Texture2D
	if _cursor_texture == null:
		push_warning("Failed to load character Live2D touch cursor: %s" % CURSOR_TEXTURE_PATH)
		return
	_chest_hover_cursor_texture = load(CHEST_HOVER_CURSOR_TEXTURE_PATH) as Texture2D
	if _chest_hover_cursor_texture == null:
		push_warning(
			"Failed to load character Live2D chest-hover cursor: %s" %
			CHEST_HOVER_CURSOR_TEXTURE_PATH
		)
	Input.set_custom_mouse_cursor(
		_cursor_texture,
		Input.CURSOR_POINTING_HAND,
		CURSOR_HOTSPOT
	)
	_installed = true
	_set_active(owner, false)


func update(
	owner: Control,
	preview: Control,
	character: Dictionary,
	screen_position: Vector2,
	preview_rect: Rect2,
	interaction_locked: bool
) -> void:
	if not _installed or owner == null:
		return
	var preview_available := preview != null and preview.visible
	var region_hit := false
	if preview_available and preview.has_method("is_point_in_live2d_region"):
		region_hit = bool(preview.call(
			"is_point_in_live2d_region",
			screen_position - preview.position,
			FULL_LIVE2D_REGION
		))
	var chest_region_hit := false
	var chest_hit_rect := chest_hover_hit_rect(character)
	if region_hit and chest_hit_rect.has_area():
		chest_region_hit = bool(preview.call(
			"is_point_in_live2d_region",
			screen_position - preview.position,
			chest_hit_rect
		))
	var keep_active_during_reaction := _active and preview_rect.has_point(screen_position)
	var next_active := should_activate(
		str(character.get("id", "")),
		interaction_locked,
		preview_available,
		region_hit,
		keep_active_during_reaction
	)
	_set_chest_hover(next_active and chest_region_hit)
	_set_active(owner, next_active)


func teardown(owner: Control) -> void:
	if owner != null:
		owner.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_active = false
	_chest_hover = false
	if _installed:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)
	_installed = false
	_cursor_texture = null
	_chest_hover_cursor_texture = null


func is_active() -> bool:
	return _active


func is_chest_hover() -> bool:
	return _chest_hover


static func chest_hover_hit_rect(character: Dictionary) -> Rect2:
	if bool(character.get("chest_click_motion_disabled", false)):
		return Rect2()
	if str(character.get("chest_click_motion_sheet_path", "")).is_empty():
		return Rect2()
	var hit_value: Variant = character.get("chest_click_hit_rect", Rect2())
	if not (hit_value is Rect2):
		return Rect2()
	var hit_rect: Rect2 = hit_value
	return hit_rect if hit_rect.has_area() else Rect2()


static func should_activate(
	character_id: String,
	interaction_locked: bool,
	preview_available: bool,
	region_hit: bool,
	keep_active_during_reaction: bool
) -> bool:
	return (
		not character_id.is_empty()
		and not interaction_locked
		and preview_available
		and (region_hit or keep_active_during_reaction)
	)


func _set_active(owner: Control, value: bool) -> void:
	if _active == value:
		return
	_active = value
	owner.mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND if _active else Control.CURSOR_ARROW
	)


func _set_chest_hover(value: bool) -> void:
	if _chest_hover == value:
		return
	_chest_hover = value
	if not _installed or _cursor_texture == null:
		return
	var next_texture := _cursor_texture
	if _chest_hover and _chest_hover_cursor_texture != null:
		next_texture = _chest_hover_cursor_texture
	Input.set_custom_mouse_cursor(
		next_texture,
		Input.CURSOR_POINTING_HAND,
		CURSOR_HOTSPOT
	)
