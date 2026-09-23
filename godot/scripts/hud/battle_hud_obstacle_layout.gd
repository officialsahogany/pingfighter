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
	var item_rects := resolve_item_slot_rects(anchors, capacity)
	for index in range(item_rects.size()):
		result.append({"id": "item_slot_%d" % index, "shape": "rect", "rect": item_rects[index]})
	_append_caps(result, "item_tray_cap", anchors.item_tray_rect, item_rects)
	_append_tray_backwall(result, "item_tray_backwall", anchors.item_tray_rect, width)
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

# 슬롯 면은 필드 앵커가 싣는 `item_slot_rects` 를 쓴다(아이템 창 페이징이면 보이는 칸과 이동 줄 오프셋까지 반영).
# 그 키가 없는 앵커(페이징 이전 생산자)에서는 같은 격자(트레이 안쪽 4px, 44px 간격, 42px 칸)를 용량만큼 만든다.
# 8칸 이하에서는 두 결과가 같다. 6c878a6a9 가 소비 쪽만 착지해 HEAD 에서는 키 접근 오류로 장애물 빌드가 통째로 끊겼다.
static func resolve_item_slot_rects(anchors: Dictionary, capacity: int) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if anchors.has("item_slot_rects"):
		for rect: Rect2 in anchors["item_slot_rects"]:
			rects.append(rect)
		return rects
	var tray: Rect2 = anchors.get("item_tray_rect", Rect2())
	for index in range(capacity):
		rects.append(Rect2(tray.position + Vector2(4, 4 + index * 44), Vector2(42, 42)))
	return rects

# 트레이 뒤 통로 봉쇄(사용자 요청 2026-09-22 "액티브 아이템 슬롯도 벽처럼"): 아이템 트레이는 오른쪽 프레임에서
# 34px 떨어져 있어 공(지름 28.6)이 겨우 들어가는 통로가 생기고, 그 안에 들어간 공은 벽과 트레이 사이를 프레임마다
# 튕기며 아래로 미끄러진다(실플레이 2026-09-22). 트레이 뒤를 프레임까지 채워 통로 자체를 없앤다 — 그리는 트레이
# 위치·크기는 그대로고, 공은 트레이 안쪽 면에서 벽처럼 튕긴다. 보스 카드 트레이(왼쪽 24px)는 공이 못 들어가 대상 아님.
func _append_tray_backwall(result: Array[Dictionary], id: String, tray: Rect2, width: float) -> void:
	if not tray.has_area():
		return
	var gap := width - tray.end.x
	if gap <= 0.0:
		return
	result.append({"id": id, "shape": "rect", "rect": Rect2(tray.end.x, tray.position.y, gap, tray.size.y)})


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
