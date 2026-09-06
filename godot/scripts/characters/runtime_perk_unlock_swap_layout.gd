extends RefCounted

const RuntimePerkRuntimeStateAccess := preload("res://scripts/characters/runtime_perk_runtime_state_access.gd")

const RuntimePerkPayloadAccess := preload("res://scripts/characters/runtime_perk_payload_access.gd")

# c01 source anchors from candidate_anchors.json, transformed after bbox crop.
const PANEL_SIZE := Vector2(1920, 793)
const SOURCE_OFFSET := Vector2(-63, -2)
const INNER_CONTENT_RECT := Rect2(160, 300, 1650, 360)
const DEFAULT_CARD_SIZE := Vector2(138, 138)
const DEFAULT_CARD_GAP := 10.0


func build_layout(pending_unlock_swap: Dictionary, view_size: Vector2) -> Dictionary:
	var candidates: Array = RuntimePerkPayloadAccess.as_array(pending_unlock_swap.get("candidates", []))
	var count := maxi(1, candidates.size())
	var scale := minf(view_size.x / 760.0, view_size.y / 750.0)
	var width := 736.0 * scale
	var source_scale := width / PANEL_SIZE.x
	var panel_size := PANEL_SIZE * source_scale
	var panel_pos := (view_size - panel_size) * 0.5
	var content := Rect2(panel_pos + (INNER_CONTENT_RECT.position + SOURCE_OFFSET) * source_scale, INNER_CONTENT_RECT.size * source_scale)
	var gap := DEFAULT_CARD_GAP * scale
	var side := floorf(minf(content.size.y, (content.size.x - gap * (count - 1)) / count))
	var total := side * count + gap * (count - 1)
	return {
		"panel_rect": Rect2(panel_pos, panel_size),
		"inner_content_rect": content,
		"scale": scale,
		"title_pos": panel_pos + (Vector2(985, 148) + SOURCE_OFFSET) * source_scale,
		"new_skill_pos": panel_pos + (Vector2(985, 250) + SOURCE_OFFSET) * source_scale,
		"cards_start": content.position + Vector2((content.size.x - total) * 0.5, (content.size.y - side) * 0.5),
		"card_size": Vector2(side, side),
		"card_gap": gap,
		"hint_pos": panel_pos + (Vector2(985, 700) + SOURCE_OFFSET) * source_scale,
	}


static func build_option_content_layout(rect: Rect2) -> Dictionary:
	var socket_size := Vector2(1241, 1145) * (rect.size.x * 0.61 / 1241.0)
	var socket := Rect2(rect.position + Vector2((rect.size.x - socket_size.x) * 0.5, rect.size.y * 0.13), socket_size)
	var socket_scale := socket_size.x / 1241.0
	var center := socket.position + Vector2(620, 559) * socket_scale
	var diameter := 850.0 * socket_scale
	var icon := Rect2(center - Vector2.ONE * diameter * 0.5, Vector2.ONE * diameter)
	var label_size := clampi(int(rect.size.x * 0.11), 10, 22)
	var label_pos := Vector2(rect.get_center().x, rect.position.y + rect.size.y * 0.82)
	return {"socket_rect": socket, "icon_rect": icon, "label_baseline": label_pos,
		"label_font_size": label_size, "icon_text_gap": label_pos.y - label_size - icon.end.y}

func build_layout_from_runtime_state(runtime_state: Object, view_size: Vector2) -> Dictionary:
	return build_layout(RuntimePerkRuntimeStateAccess.get_dict(runtime_state, "pending_unlock_swap"), view_size)


func get_option_rects(pending_unlock_swap: Dictionary, view_size: Vector2) -> Array:
	var layout: Dictionary = build_layout(pending_unlock_swap, view_size)
	var candidates: Array = RuntimePerkPayloadAccess.as_array(pending_unlock_swap.get("candidates", []))
	var card_size: Vector2 = RuntimePerkPayloadAccess.as_vector2(layout.get("card_size", DEFAULT_CARD_SIZE))
	var start: Vector2 = RuntimePerkPayloadAccess.as_vector2(layout.get("cards_start", Vector2.ZERO))
	var gap: float = float(layout.get("card_gap", DEFAULT_CARD_GAP))
	var rects: Array = []
	for index in range(candidates.size()):
		rects.append(Rect2(start + Vector2(float(index) * (card_size.x + gap), 0.0), card_size))
	return rects


func get_option_rects_from_runtime_state(runtime_state: Object, view_size: Vector2) -> Array:
	return get_option_rects(RuntimePerkRuntimeStateAccess.get_dict(runtime_state, "pending_unlock_swap"), view_size)


func get_index_at(pending_unlock_swap: Dictionary, position: Vector2, view_size: Vector2) -> int:
	var rects: Array = get_option_rects(pending_unlock_swap, view_size)
	for index in range(rects.size()):
		var rect: Rect2 = rects[index]
		if rect.has_point(position):
			return index
	return -1


func get_index_at_from_runtime_state(runtime_state: Object, position: Vector2, view_size: Vector2) -> int:
	return get_index_at(RuntimePerkRuntimeStateAccess.get_dict(runtime_state, "pending_unlock_swap"), position, view_size)
