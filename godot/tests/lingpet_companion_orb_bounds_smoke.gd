extends SceneTree

# 수호령(링펫 지상 동행) 이동 범위 = 기력구슬/활주구슬 앞 경계(실플레이 7차, 2026-09-16): 풀블리드에서
# 동행이 구슬 뒤로 들어가 갇히던 결함. 패들 로프와 같은 원천(필드 앵커 + 패들 밴드 현)으로 배회 범위를
# 좁히고, 경계 밖 위치는 sync_lane 이 안쪽으로 되돌리며, 실제 update 배회 1200틱이 범위를 벗어나지
# 않는다. 760 은 옛 가장자리 마진 그대로.

const Motion := preload("res://scripts/lingpet/lingpet_companion_motion_state.gd")
const Layout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const RopeGeometry := preload("res://scripts/characters/hud_rope_bounce_resolver.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

var _failures: Array[String] = []


class Owner extends RefCounted:
	var values: Dictionary = {}
	func _get(key: StringName) -> Variant:
		return values.get(str(key), null)
	func _set(key: StringName, value: Variant) -> bool:
		values[str(key)] = value
		return true


func _init() -> void:
	_verify_wide()
	_verify_legacy()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("lingpet_companion_orb_bounds_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _make_owner(width: float) -> Owner:
	var owner := Owner.new()
	owner.set("playfield_width", width)
	owner.set("player_paddle_width", 155.0)
	owner.set("player_paddle_height", 50.0)
	owner.set("player_floor_y", Policy.get_player_lane_y(width, 50.0))
	owner.set("selected_character_type", "smasher")
	return owner


func _chord(width: float, key: String, band: Rect2) -> Vector2:
	var anchors: Dictionary = Layout.get_field_anchors(width, 750.0, "smasher")
	return RopeGeometry.horizontal_span({"shape": "circle", "center": anchors[key], "radius": Layout.PILLAR_ORB_RADIUS_BASE}, band)


func _verify_wide() -> void:
	var width := 1334.0
	var owner := _make_owner(width)
	var floor_y: float = Policy.get_player_lane_y(width, 50.0)
	var band := Rect2(0.0, floor_y, width, 50.0)
	var gauge := _chord(width, "gauge_center", band)
	var dash := _chord(width, "player_dash_center", band)
	_expect(gauge.x <= gauge.y and dash.x <= dash.y, "both HUD orbs cut the player band")
	var motion := Motion.new()
	motion.initialize(owner, false, 3, 70.0, 135.0)
	var expected_min := gauge.y + Motion.COMPANION_RADIUS + Motion.COMPANION_ORB_CLEARANCE
	var expected_max := dash.x - Motion.COMPANION_RADIUS - Motion.COMPANION_ORB_CLEARANCE
	_expect(is_equal_approx(motion.patrol_min_x, expected_min), "wide lane starts in front of the gauge orb (%.1f vs %.1f)" % [motion.patrol_min_x, expected_min])
	_expect(is_equal_approx(motion.patrol_max_x, expected_max), "wide lane ends in front of the dash orb (%.1f vs %.1f)" % [motion.patrol_max_x, expected_max])
	_expect(motion.patrol_min_x > Layout.get_field_anchors(width, 750.0, "smasher").gauge_center.x, "companion never walks behind the gauge orb")
	# 경계 밖(구슬 뒤)에 있던 동행은 lane 동기화에서 안쪽으로 돌아온다.
	motion.pos = Vector2(30.0, motion.patrol_lane_y)
	motion.sync_lane(owner)
	_expect(is_equal_approx(motion.pos.x, motion.patrol_min_x), "companion trapped behind the gauge is pushed back inside (%.1f)" % motion.pos.x)
	motion.pos = Vector2(width - 20.0, motion.patrol_lane_y)
	motion.sync_lane(owner)
	_expect(is_equal_approx(motion.pos.x, motion.patrol_max_x), "companion trapped behind the dash orb is pushed back inside (%.1f)" % motion.pos.x)
	# 실제 배회 1200틱(패들 없이, 방어 개입 없음): 범위 안.
	var min_seen := INF
	var max_seen := -INF
	for tick in range(1200):
		motion.update(1.0 / 60.0, owner, false, 0.0, 3, 120.0, 70.0, 135.0)
		min_seen = minf(min_seen, motion.pos.x)
		max_seen = maxf(max_seen, motion.pos.x)
	_expect(min_seen >= motion.patrol_min_x - 0.01 and max_seen <= motion.patrol_max_x + 0.01, "1200-tick patrol stays between the orbs (%.1f..%.1f)" % [min_seen, max_seen])
	_expect(max_seen - min_seen > 200.0, "patrol still roams a wide span (%.1f)" % (max_seen - min_seen))
	print("PW10_COMPANION_BOUNDS wide lane=", motion.patrol_min_x, "..", motion.patrol_max_x, " seen=", min_seen, "..", max_seen)


func _verify_legacy() -> void:
	var owner := _make_owner(760.0)
	var motion := Motion.new()
	motion.initialize(owner, false, 3, 70.0, 135.0)
	_expect(is_equal_approx(motion.patrol_min_x, Motion.COMPANION_PATROL_EDGE_MARGIN), "760 keeps the legacy left margin (%.1f)" % motion.patrol_min_x)
	_expect(is_equal_approx(motion.patrol_max_x, 760.0 - Motion.COMPANION_PATROL_EDGE_MARGIN), "760 keeps the legacy right margin (%.1f)" % motion.patrol_max_x)


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)
