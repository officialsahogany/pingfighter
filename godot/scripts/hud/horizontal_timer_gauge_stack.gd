extends RefCounted

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Pillar := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const DashBody := preload("res://scripts/hud/pillar_dash_orb_body_renderer.gd")
const Geometry := preload("res://scripts/hud/sustained_timer_gauge_geometry.gd")
const WIDE_FRAME_GAP := 12.0
const TIMER_BAR_SIZE := Vector2(150.0, 12.0)
const TIMER_BAR_MARGIN := Vector2(16.0, 28.0)
const TIMER_STACK_SPACING := 18.0
const SUSTAINED_ROW_SPAN := 2


static func get_timer_bar_position(row: int, field_width: float = 760.0) -> Vector2:
	var right := field_width - TIMER_BAR_MARGIN.x
	if Policy.is_full_bleed(field_width):
		var center: Vector2 = Pillar.get_field_anchors(field_width, 750.0, "smasher").player_dash_center
		# Reserve the complete atlas quad, including all decoration and filtering.
		var frame_radius := Pillar.PILLAR_ORB_RADIUS_BASE * DashBody.STATE_ATLAS_DRAW_DIAMETER_RATIO
		right = center.x - frame_radius - WIDE_FRAME_GAP - Geometry.get_right_overhang(TIMER_BAR_SIZE.x)
	return Vector2(right - TIMER_BAR_SIZE.x,
		750.0 - TIMER_BAR_MARGIN.y - float(maxi(0, row)) * TIMER_STACK_SPACING)

var active_order: Array[String] = []
var seen_this_frame: Dictionary = {}
var row_span_by_key: Dictionary = {}
var frame_open := false


func reset() -> void:
	active_order.clear()
	seen_this_frame.clear()
	row_span_by_key.clear()
	frame_open = false


func begin_frame() -> void:
	seen_this_frame.clear()
	frame_open = true


func claim(key: String, active: bool = true) -> int:
	return claim_rows(key, active, 1)


func claim_rows(key: String, active: bool = true, row_span: int = 1) -> int:
	if key == "":
		return -1
	if not active:
		deactivate(key)
		return -1
	if frame_open:
		seen_this_frame[key] = true
	if not active_order.has(key):
		active_order.append(key)
	row_span_by_key[key] = maxi(1, row_span)
	return _get_row_index(key)


func deactivate(key: String) -> void:
	var index: int = active_order.find(key)
	if index >= 0:
		active_order.remove_at(index)
	seen_this_frame.erase(key)
	row_span_by_key.erase(key)


func end_frame() -> void:
	if not frame_open:
		return
	for index in range(active_order.size() - 1, -1, -1):
		var key: String = active_order[index]
		if not seen_this_frame.has(key):
			active_order.remove_at(index)
			row_span_by_key.erase(key)
	seen_this_frame.clear()
	frame_open = false


func get_index(key: String) -> int:
	return _get_row_index(key)


func get_active_order() -> Array[String]:
	var snapshot: Array[String] = []
	snapshot.append_array(active_order)
	return snapshot


func _get_row_index(key: String) -> int:
	var order_index: int = active_order.find(key)
	if order_index < 0:
		return -1
	var row_index := 0
	for index in range(1, order_index + 1):
		var preceding_key: String = active_order[index - 1]
		var current_key: String = active_order[index]
		row_index += maxi(_get_row_span(preceding_key), _get_row_span(current_key))
	return row_index


func _get_row_span(key: String) -> int:
	return maxi(1, int(row_span_by_key.get(key, 1)))
