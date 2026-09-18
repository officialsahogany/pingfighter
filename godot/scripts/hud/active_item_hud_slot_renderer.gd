extends RefCounted

const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const ICON_FIELDS := ["rect", "scale", "empty", "overflow", "icon_texture", "icon_color"]
const CHROME_FIELDS := ["rect", "scale", "selected", "overflow", "slot_number", "font"]

const ActiveItemHudSlotIconRenderer := preload("res://scripts/hud/active_item_hud_slot_icon_renderer.gd")
const ActiveItemHudSlotStatusRenderer := preload("res://scripts/hud/active_item_hud_slot_status_renderer.gd")

const MAX_TEXT_SIZE_CACHE_ENTRIES := 32
const READY_GLOW_TICK_SCALE := 0.006

var icon_renderer: Object = ActiveItemHudSlotIconRenderer.new()
var status_renderer: Object = ActiveItemHudSlotStatusRenderer.new()
var _text_size_cache: Dictionary = {}


func draw_slot(
	canvas: Node2D,
	slot_rect: Rect2,
	item_data: Dictionary,
	scale_factor: float,
	visuals,
	slot_status: Dictionary,
	selected: bool,
	is_overflow_slot: bool,
	slot_number: String
) -> float:
	if not RetainedHud.is_active(canvas):
		return _draw_slot_part(canvas, slot_rect, item_data, scale_factor, visuals, slot_status, selected, is_overflow_slot, slot_number, -1)
	var host := RetainedHud.find_host(canvas)
	var base: int = host.active_slot
	host.active_slot += 4
	var empty: bool = item_data.is_empty() or bool(slot_status.get("flight_incoming", false))
	var animated_icon: bool = str(item_data.get("icon_sheet_path", "")) != "" or str(item_data.get("name", "")) == "megingjord"
	# Static icons consume only the resolved texture/fallback color. Item HP,
	# cooldown and other runtime fields belong to the status layer.
	var icon_key: Array = [slot_rect, scale_factor, empty, is_overflow_slot]
	if not empty and not animated_icon:
		icon_key.append_array(icon_renderer.get_retained_revision(item_data, visuals))
	var chrome_key: Array = [slot_rect, scale_factor, selected, is_overflow_slot, slot_number, ThemeDB.fallback_font]
	var snapshot: Dictionary = {}
	for part in range(3):
		if empty and part != 0:
			continue
		if part == 1 and not _has_status_commands(slot_status):
			continue
		var continuous := part == 1 or (part == 0 and animated_icon and not empty)
		var key: Array = icon_key if part == 0 else chrome_key
		if not continuous and host.layers[base + part].reuse(key, ICON_FIELDS if part == 0 else CHROME_FIELDS):
			continue
		if snapshot.is_empty():
			snapshot = slot_status.duplicate(true)
		host.layers[base + part].submit_owned(Callable(self, "_draw_slot_part"),
			[slot_rect, {} if part == 1 else item_data.duplicate(true), scale_factor, visuals, snapshot, selected, is_overflow_slot, slot_number, part], key, continuous)
	return 0.0 if empty else float(slot_status.get("cooldown_remaining_ratio", 0.0))


func _has_status_commands(status: Dictionary) -> bool:
	return float(status.get("cooldown_remaining_ratio", 0.0)) > 0.0 or float(status.get("cooldown_flash_pulse", 0.0)) > 0.0 or int(status.get("throw_lock_remaining_seconds", 0)) > 0 or float(status.get("alchemy_notice_ratio", 0.0)) > 0.0 or float(status.get("pickup_pop_pulse", 0.0)) > 0.0


func _draw_slot_part(canvas: Node2D, slot_rect: Rect2, item_data: Dictionary, scale_factor: float, visuals, slot_status: Dictionary, selected: bool, is_overflow_slot: bool, slot_number: String, part: int) -> float:
	if part in [-1, 0]:
		_draw_slot_background(canvas, slot_rect, is_overflow_slot, item_data.is_empty() or bool(slot_status.get("flight_incoming", false)))
		if item_data.is_empty():
			canvas.draw_rect(slot_rect, Color(40.0 / 255.0, 40.0 / 255.0, 50.0 / 255.0), false, 1.0)
			return 0.0

		# While an acquisition flight is still carrying this item into the slot, render the
		# destination as an empty box so the airborne icon reads as filling an EMPTY slot
		# (not duplicating an already-shown one). The renderer's flight pass draws the icon
		# on top; on landing this flag clears and the normal icon + pickup pop take over.
		if bool(slot_status.get("flight_incoming", false)):
			canvas.draw_rect(slot_rect, Color(40.0 / 255.0, 40.0 / 255.0, 50.0 / 255.0), false, 1.0)
			return 0.0

		icon_renderer.draw_icon(canvas, slot_rect, item_data, scale_factor, visuals)
	var remaining_ratio := float(slot_status.get("cooldown_remaining_ratio", 0.0))
	if part in [-1, 1]:
		remaining_ratio = status_renderer.draw_status_overlays(canvas, slot_rect, scale_factor, slot_status)
		_draw_pickup_pop(canvas, slot_rect, scale_factor, float(slot_status.get("pickup_pop_pulse", 0.0)))
	if part in [-1, 2]:
		_draw_slot_border(canvas, slot_rect, selected, is_overflow_slot)
		_draw_slot_number(
			canvas,
			slot_rect,
			slot_number,
			max(10, int(14.0 * scale_factor)),
			scale_factor
		)
	return remaining_ratio


static func is_slot_ready(item_data: Dictionary, slot_status: Dictionary) -> bool:
	if item_data.is_empty():
		return false
	if float(slot_status.get("cooldown_remaining_ratio", 0.0)) > 0.0:
		return false
	if int(slot_status.get("throw_lock_remaining_seconds", 0)) > 0:
		return false
	return true


func draw_group_cooldown_frame(canvas: Node2D, frame_rect: Rect2, remaining_ratio: float, scale_factor: float) -> void:
	status_renderer.draw_group_cooldown_frame(canvas, frame_rect, remaining_ratio, scale_factor)


func _draw_pickup_pop(canvas: Node2D, slot_rect: Rect2, scale_factor: float, pulse: float) -> void:
	pulse = clamp(pulse, 0.0, 1.0)
	if pulse <= 0.0:
		return
	var grow_amount: float = (2.0 + 5.0 * pulse) * scale_factor
	var flash_alpha: float = 0.08 + 0.24 * pulse
	var pop_rect: Rect2 = slot_rect.grow(grow_amount)
	canvas.draw_rect(slot_rect, Color(1.0, 0.95, 0.50, flash_alpha))
	canvas.draw_rect(pop_rect, Color(1.0, 0.92, 0.45, 0.55 * pulse), false, max(1.0, 2.0 * scale_factor))


func _draw_slot_background(canvas: Node2D, slot_rect: Rect2, is_overflow_slot: bool, empty: bool = false) -> void:
	if empty:
		canvas.draw_rect(slot_rect, Color(0.055, 0.12, 0.125, 0.22))
		return
	var slot_alpha: float = 60.0 / 255.0 if is_overflow_slot else 120.0 / 255.0
	canvas.draw_rect(slot_rect, Color(0.0, 0.0, 0.0, slot_alpha))


func _draw_slot_border(canvas: Node2D, slot_rect: Rect2, selected: bool, is_overflow_slot: bool) -> void:
	if selected:
		canvas.draw_rect(slot_rect.grow(1.0), Color(1.0, 220.0 / 255.0, 80.0 / 255.0), false, 2.0)
	elif is_overflow_slot:
		canvas.draw_rect(slot_rect, Color(50.0 / 255.0, 50.0 / 255.0, 65.0 / 255.0), false, 1.0)
	else:
		canvas.draw_rect(slot_rect, Color(60.0 / 255.0, 60.0 / 255.0, 80.0 / 255.0), false, 1.0)


func _draw_slot_number(canvas: Node2D, slot_rect: Rect2, text: String, font_size: int, scale_factor: float) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var text_size: Vector2 = _get_cached_text_size(font, text, font_size)
	var padding_x: float = max(2.0, floor(3.0 * scale_factor))
	var padding_y: float = max(1.0, floor(1.0 * scale_factor))
	var badge_size := Vector2(
		max(12.0 * scale_factor, text_size.x + padding_x * 2.0),
		max(11.0 * scale_factor, float(font_size) * 0.9 + padding_y * 2.0)
	)
	badge_size.x = min(badge_size.x, slot_rect.size.x - 4.0 * scale_factor)
	badge_size.y = min(badge_size.y, slot_rect.size.y - 4.0 * scale_factor)
	var badge_rect := Rect2(
		slot_rect.position + Vector2(3.0 * scale_factor, 3.0 * scale_factor),
		badge_size
	)
	canvas.draw_rect(badge_rect, Color(12.0 / 255.0, 16.0 / 255.0, 24.0 / 255.0, 0.88))
	canvas.draw_rect(badge_rect, Color(130.0 / 255.0, 205.0 / 255.0, 1.0, 0.72), false, max(1.0, scale_factor))
	canvas.draw_line(badge_rect.position + Vector2(1.0, 1.0), Vector2(badge_rect.end.x - 1.0, badge_rect.position.y + 1.0), Color(1.0, 1.0, 1.0, 0.24), 1.0)

	var text_x: float = badge_rect.position.x + (badge_rect.size.x - text_size.x) * 0.5
	var text_y: float = badge_rect.position.y + (badge_rect.size.y - text_size.y) * 0.5 + font.get_ascent(font_size)
	var pos := Vector2(text_x, text_y)
	canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 1, Color.BLACK)
	canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)


func _get_cached_text_size(font: Font, text: String, font_size: int) -> Vector2:
	var cache_key: String = "%s|%d" % [text, font_size]
	var cached: Variant = _text_size_cache.get(cache_key, null)
	if cached is Vector2:
		return cached
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	if _text_size_cache.size() >= MAX_TEXT_SIZE_CACHE_ENTRIES:
		_text_size_cache.clear()
	_text_size_cache[cache_key] = text_size
	return text_size
