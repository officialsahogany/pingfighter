extends RefCounted

const FieldLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
var _key := ""
var _obstacles: Array[Dictionary] = []
var _empty: Array[Dictionary] = []
var build_count := 0

func _init() -> void:
	_empty.make_read_only()

func build_obstacles(width: float, height: float, context: Dictionary) -> Array[Dictionary]:
	if not Policy.is_full_bleed(width):
		return _empty
	var character := str(context.get("selected_character_type", "smasher"))
	var slots := maxi(0, int(context.get("max_slots", 5)))
	var capacity := maxi(1, int(context.get("item_capacity", 3)))
	var top := float(context.get("boss_card_top_limit", 48.0))
	var card_size: Vector2 = context.get("boss_card_size", Vector2.ZERO)
	var geometry: Dictionary = context.get("skill_geometry", {})
	var cards: Array = context.get("boss_cards", [])
	var key := "%s|%s|%s|%d|%d|%s|%s|%s|%s" % [width, height, character, slots, capacity, top, card_size, hash(geometry), hash(cards)]
	if key == _key:
		return _obstacles
	var anchors := FieldLayout.get_field_anchors(width, height, character, slots, capacity, top, card_size, geometry)
	var result: Array[Dictionary] = []
	result.append(_circle("player_gauge", anchors.gauge_center, FieldLayout.PILLAR_ORB_RADIUS_BASE))
	for index in range(anchors.skill_orb_centers.size()):
		result.append(_circle("skill_orb_%d" % index, anchors.skill_orb_centers[index], FieldLayout.PLAYER_SKILL_ORB_RADIUS))
	result.append(_circle("player_dash", anchors.player_dash_center, FieldLayout.PILLAR_ORB_RADIUS_BASE))
	result.append(_circle("boss_orb", anchors.boss_orb_center, FieldLayout.PILLAR_ORB_RADIUS_BASE))
	var item_rects: Array[Rect2] = []
	for index in range(capacity):
		var rect := Rect2(anchors.item_tray_rect.position + Vector2(4, 4 + index * 44), Vector2(42, 42))
		item_rects.append(rect)
		result.append({"id": "item_slot_%d" % index, "shape": "rect", "rect": rect})
	_append_caps(result, "item_tray_cap", anchors.item_tray_rect, item_rects)
	var card_rects: Array[Rect2] = []
	for index in range(cards.size()):
		var card: Dictionary = cards[index].duplicate()
		card["id"] = "boss_card_%d" % index
		card["shape"] = "rect"
		card_rects.append(card.rect)
		result.append(card)
	_append_caps(result, "boss_tray_cap", anchors.boss_card_rect, card_rects)
	for obstacle in result:
		obstacle.make_read_only()
	result.make_read_only()
	_key = key
	_obstacles = result
	build_count += 1
	return _obstacles

# Exposed top/bottom caps reflect without covering the playable slot face.
func _append_caps(result: Array[Dictionary], id: String, tray: Rect2, faces: Array[Rect2]) -> void:
	if not tray.has_area():
		return
	var top := tray.end.y
	var bottom := tray.position.y
	for face in faces:
		top = minf(top, face.position.y)
		bottom = maxf(bottom, face.end.y)
	if faces.is_empty():
		result.append({"id": id + "_empty", "shape": "rect", "rect": tray})
		return
	if top > tray.position.y:
		result.append({"id": id + "_top", "shape": "rect", "rect": Rect2(tray.position, Vector2(tray.size.x, top - tray.position.y))})
	if bottom < tray.end.y:
		result.append({"id": id + "_bottom", "shape": "rect", "rect": Rect2(tray.position.x, bottom, tray.size.x, tray.end.y - bottom)})


func get_cached_obstacles() -> Array[Dictionary]:
	return _obstacles

func _circle(id: String, center: Vector2, radius: float) -> Dictionary:
	return {"id": id, "shape": "circle", "center": center, "radius": radius}
