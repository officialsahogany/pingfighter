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
	var key := "%s|%s|%s|%d|%d|%s|%s|%s" % [width, height, character, slots, capacity, top, card_size, hash(geometry)]
	if key == _key:
		return _obstacles
	var anchors := FieldLayout.get_field_anchors(width, height, character, slots, capacity, top, card_size, geometry)
	var result: Array[Dictionary] = []
	result.append(_circle("player_gauge", anchors.gauge_center, FieldLayout.PILLAR_ORB_RADIUS_BASE))
	for index in range(anchors.skill_orb_centers.size()):
		result.append(_circle("skill_orb_%d" % index, anchors.skill_orb_centers[index], FieldLayout.PLAYER_SKILL_ORB_RADIUS))
	result.append(_circle("player_dash", anchors.player_dash_center, FieldLayout.PILLAR_ORB_RADIUS_BASE))
	result.append(_circle("boss_orb", anchors.boss_orb_center, FieldLayout.PILLAR_ORB_RADIUS_BASE))
	result.append({"id": "item_tray", "shape": "rect", "rect": anchors.item_tray_rect})
	if anchors.boss_card_rect.has_area():
		result.append({"id": "boss_card_tray", "shape": "rect", "rect": anchors.boss_card_rect})
	for obstacle in result:
		obstacle.make_read_only()
	result.make_read_only()
	_key = key
	_obstacles = result
	build_count += 1
	return _obstacles

func get_cached_obstacles() -> Array[Dictionary]:
	return _obstacles

func _circle(id: String, center: Vector2, radius: float) -> Dictionary:
	return {"id": id, "shape": "circle", "center": center, "radius": radius}
