extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const SkillOrbLayout := preload("res://scripts/hud/smasher_skill_orb_layout.gd")
static var _field_anchor_cache: Dictionary = {}
static var _field_orbit := SkillOrbLayout.new()

const DashBody := preload("res://scripts/hud/pillar_dash_orb_body_renderer.gd")
var _dash_body := DashBody.new()
var _layout_key: Array = []
var _layout: Dictionary = {}

const PLAYER_SKILL_ORB_RADIUS := 24.0
const PLAYER_SKILL_ORB_GAUGE_GAP := 38.0
const PLAYER_SKILL_ORB_SOCKET_RADIUS_OVERLAP := 1.0
const PLAYER_SKILL_ORB_FRAME_SAFE_PAD := 8.0
const PLAYER_SKILL_CLUSTER_SOURCE_SIZE := Vector2(250.0, 650.0)
# Source-space center of the large player gauge inside the generated full
# skill-cluster frame. Keep this aligned with the runtime slot orbit center.
const PLAYER_SKILL_CLUSTER_GAUGE_CENTER := Vector2(141.0, 559.0)

const PILLAR_UI_SURFACE_LEFT_SIZE := Vector2(250.0, 650.0)
const PILLAR_UI_SIDE_MARGIN := 50.0
const PILLAR_UI_LEFT_SIDE_MARGIN := 25.0
const PILLAR_UI_BOTTOM_MARGIN := 10.0
const PILLAR_ORB_RADIUS_BASE := 55.0
const CURRENCY_BAND_BOTTOM_BASE := 48.0
const MOBILE_LEFT_HUD_LIFT_BASE := 155.0
const MOBILE_RIGHT_HUD_LIFT_BASE := 210.0
const SMASHER_COMBO_ANCHOR_SIZE := Vector2(116.0, 42.0)
const SMASHER_COMBO_ANCHOR_TO_BAR_GAP := 18.0
const SMASHER_COMBO_CLUSTER_GAP := 12.0
const SMASHER_COMBO_BELOW_LABEL_CLEARANCE := 24.0


static func get_skill_orb_slot_layout(character_type: Variant, wide: bool = false) -> Dictionary:
	var normalized: String = str(character_type).strip_edges().to_lower()
	if normalized in ["viper", "serin"]:
		return {
			"base_angle": 195.0 if wide else 155.0,
			"angle_step": 32.0,
		}
	return {
		"base_angle": 205.0 if wide else 165.0,
		"angle_step": 33.0,
	}


func build_layout(game_offset: Vector2, game_size: Vector2, context: Dictionary) -> Dictionary:
	var key: Array = [game_offset, game_size, context.get("height", 750.0), _is_mobile_runtime()]
	if key == _layout_key:
		return _layout
	_layout_key = key
	_layout = _build_layout(game_offset, game_size, context)
	_layout.make_read_only()
	return _layout


func _build_layout(game_offset: Vector2, game_size: Vector2, context: Dictionary) -> Dictionary:
	var height: float = float(context.get("height", 750.0))
	var scale_factor: float = game_size.y / height
	var width := game_size.x / maxf(0.001, scale_factor)
	if PlayfieldWidthPolicy.is_full_bleed(width):
		return _build_layout_wide(game_offset, game_size, width, height)
	var left_hud_lift: float = MOBILE_LEFT_HUD_LIFT_BASE * scale_factor if _is_mobile_runtime() else 0.0
	var right_hud_lift: float = MOBILE_RIGHT_HUD_LIFT_BASE * scale_factor if _is_mobile_runtime() else 0.0
	var left_center := Vector2(
		game_offset.x - (PILLAR_UI_LEFT_SIDE_MARGIN + (PILLAR_UI_SURFACE_LEFT_SIZE.x - PILLAR_ORB_RADIUS_BASE * 2.0) * 0.5) * scale_factor,
		game_offset.y + game_size.y - (PILLAR_UI_BOTTOM_MARGIN + PILLAR_ORB_RADIUS_BASE) * scale_factor - left_hud_lift
	)
	var right_center_x := get_right_orb_center_x(game_offset, game_size, scale_factor)
	left_center.x = maxf(left_center.x, (PLAYER_SKILL_CLUSTER_GAUGE_CENTER.x + PLAYER_SKILL_ORB_FRAME_SAFE_PAD) * scale_factor)
	var right_center := Vector2(
		right_center_x,
		game_offset.y + game_size.y - (PILLAR_UI_BOTTOM_MARGIN + 70.0) * scale_factor - right_hud_lift
	)
	var boss_right_top_center := Vector2(
		right_center_x,
		game_offset.y + (PILLAR_ORB_RADIUS_BASE + 15.0) * scale_factor
	)
	return {
		"scale_factor": scale_factor,
		"left_center": left_center,
		"right_center": right_center,
		"boss_right_top_center": boss_right_top_center,
		# Same target rect consumed by the atlas renderer, including its bezel.
		"boss_dash_rect": _dash_body.get_state_atlas_draw_rect(boss_right_top_center, PILLAR_ORB_RADIUS_BASE * scale_factor),
		"orb_radius": PILLAR_ORB_RADIUS_BASE * scale_factor,
		"mobile_hud_lifted": left_hud_lift > 0.0 or right_hud_lift > 0.0,
	}


# Field units are the shared source for presentation and the later bumper batch.
# Optional dimensions preserve the three-argument API while describing every
# visible socket, inventory capacity and dynamic card top boundary.
static func get_field_anchors(
	width: float, height: float, character_type: String,
	skill_slots: int = 5, item_capacity: int = 3, boss_card_top_limit: float = 48.0,
	boss_card_size: Vector2 = Vector2.ZERO, skill_geometry: Dictionary = {}
) -> Dictionary:
	if not PlayfieldWidthPolicy.is_full_bleed(width):
		return {}
	var key := "%s|%s|%s|%d|%d|%s|%s|%s" % [width, height, character_type, skill_slots, item_capacity, boss_card_top_limit, boss_card_size, hash(skill_geometry)]
	if _field_anchor_cache.has(key):
		return _field_anchor_cache[key]
	# 2026-09-15 실플레이: 목업 좌표 127 은 현행 궤도(165°)의 좌하 초식구슬 2개를 화면 밖(16:9 -20px,
	# 16:10 -27px)으로 내보낸다. +20 단위로 군집 전체를 안으로. PW-3 궤도 회전 뒤 재조정 대상.
	var gauge := Vector2(147.0, height - 100.0)
	var slot_layout := get_skill_orb_slot_layout(character_type, true)
	var orbit := {
		"max_slots": skill_slots, "skill_orb_radius": PLAYER_SKILL_ORB_RADIUS,
		"gauge_gap": PLAYER_SKILL_ORB_GAUGE_GAP, "orb_radius_base": PILLAR_ORB_RADIUS_BASE,
		"slot_base_angle": slot_layout.base_angle, "slot_angle_step": slot_layout.angle_step,
	}
	orbit.merge(skill_geometry, true)
	var centers: Array[Vector2] = _field_orbit.get_slot_positions(gauge, PILLAR_ORB_RADIUS_BASE, 1.0, orbit)
	var tray_height := float(maxi(1, item_capacity)) * 42.0 + float(maxi(0, item_capacity - 1)) * 2.0 + 8.0
	var anchors := {
		"field_width": width, "field_height": height,
		"gauge_center": gauge,
		"player_dash_center": Vector2(width - 91.0, height - 97.0),
		"boss_orb_center": Vector2(width - 91.0, PlayfieldWidthPolicy.get_boss_orb_y(width)),
		"item_tray_rect": Rect2(width - 84.0, 390.0 - tray_height * 0.5, 50.0, tray_height),
		"boss_card_origin": Vector2(24.0, boss_card_top_limit + 4.0),
		"boss_card_rect": Rect2(Vector2(24.0, boss_card_top_limit + 4.0), boss_card_size),
		"skill_orb_centers": centers,
	}
	centers.make_read_only()
	anchors.make_read_only()
	_field_anchor_cache[key] = anchors
	return anchors


# Transform renderers preserve their existing orbit parameters; only wide
# geometry is published through the same field-anchor owner as ball bumpers.
static func get_skill_geometry(context: Dictionary) -> Dictionary:
	var geometry: Dictionary = {}
	for key in ["max_slots", "skill_orb_radius", "gauge_gap", "orb_radius_base", "slot_base_angle", "slot_angle_step"]:
		if context.has(key):
			geometry[key] = context[key]
	return geometry


static func apply_wide_skill_anchors(result: Dictionary, base_context: Dictionary) -> void:
	var anchors: Dictionary = base_context.get("field_anchors", {})
	if anchors.is_empty():
		return
	result["field_anchors"] = get_field_anchors(float(anchors.field_width), float(anchors.field_height),
		"smasher", int(result.max_slots), 3, 48.0, Vector2.ZERO, get_skill_geometry(result))


func _build_layout_wide(game_offset: Vector2, game_size: Vector2, width: float, height: float) -> Dictionary:
	var scale_factor := game_size.y / height
	var anchors := get_field_anchors(width, height, "smasher")
	var boss_center: Vector2 = game_offset + anchors.boss_orb_center * scale_factor
	return {
		"scale_factor": scale_factor,
		"left_center": game_offset + anchors.gauge_center * scale_factor,
		"right_center": game_offset + anchors.player_dash_center * scale_factor,
		"boss_right_top_center": boss_center,
		"boss_dash_rect": _dash_body.get_state_atlas_draw_rect(boss_center, PILLAR_ORB_RADIUS_BASE * scale_factor),
		"orb_radius": PILLAR_ORB_RADIUS_BASE * scale_factor,
		"mobile_hud_lifted": false,
	}


static func get_right_orb_center_x(game_offset: Vector2, game_size: Vector2, scale_factor: float) -> float:
	var width := game_size.x / maxf(0.001, scale_factor)
	if PlayfieldWidthPolicy.is_full_bleed(width):
		return game_offset.x + float(get_field_anchors(width, 750.0, "smasher").player_dash_center.x) * scale_factor
	# The centered playfield has equally wide left and right pillars.
	# Touch-control avoidance shares this clamped column with the renderer.
	var right_margin := minf(PILLAR_UI_SIDE_MARGIN * scale_factor, maxf(0.0, game_offset.x - PILLAR_ORB_RADIUS_BASE * 2.0 * scale_factor))
	return game_offset.x + game_size.x + right_margin + PILLAR_ORB_RADIUS_BASE * scale_factor


func build_skill_orb_context(context: Dictionary, orb_drawer: Object, game_size: Vector2 = Vector2.ZERO) -> Dictionary:
	var skill_config_snapshot: Dictionary = _get_dict(context.get("skill_config_snapshot", {}))
	var max_slots: int = int(skill_config_snapshot.get("max_slots", 5))
	var slot_layout: Dictionary = get_skill_orb_slot_layout(context.get("selected_character_type", "smasher"), PlayfieldWidthPolicy.is_full_bleed(game_size.x / maxf(0.001, game_size.y / float(context.get("height", 750.0)))))
	var skill_context := {
		"cluster_frame_texture": context.get("cluster_frame_texture", null),
		"cluster_frame_slots": int(context.get("cluster_frame_slots", max_slots)),
		"skill_orb_frame_texture": context.get("skill_orb_frame_texture", null),
		"skill_icons": context.get("skill_icons", {}),
		"skill_icon_tints": context.get("skill_icon_tints", {}),
		"skill_state": context.get("skill_state", null),
		"pillar_drawer": orb_drawer,
		"pillar_hud_static_lod": bool(context.get("pillar_hud_static_lod", false)),
		"special_gauge": context.get("special_gauge", 0.0),
		"max_slots": max_slots,
		"equipped_skills": skill_config_snapshot.get("equipped_skills", []),
		"nimbus_ride": context.get("nimbus_ride", {}),
		"skill_costs": skill_config_snapshot.get("skill_costs", {}),
		"skill_colors": skill_config_snapshot.get("skill_colors", {}),
		"cooldown_seconds": skill_config_snapshot.get("cooldown_seconds", {}),
		"skill_ready_overrides": context.get("skill_ready_overrides", {}),
		"duration_fill_active": bool(context.get("duration_fill_active", false)),
		"skill_cooldown_remaining_ratios": context.get(
			"skill_cooldown_remaining_ratios",
			{}
		),
		"skill_duration_pool_fill_ratios": context.get(
			"skill_duration_pool_fill_ratios",
			{}
		),
		"cleanse_status_active": bool(context.get("cleanse_status_active", false)),
		"skill_orb_radius": PLAYER_SKILL_ORB_RADIUS,
		"gauge_gap": PLAYER_SKILL_ORB_GAUGE_GAP,
		"socket_overlap": PLAYER_SKILL_ORB_SOCKET_RADIUS_OVERLAP,
		"frame_safe_pad": PLAYER_SKILL_ORB_FRAME_SAFE_PAD,
		"slot_base_angle": slot_layout.get("base_angle", 165.0),
		"slot_angle_step": slot_layout.get("angle_step", 33.0),
		"cluster_source_size": PLAYER_SKILL_CLUSTER_SOURCE_SIZE,
		"cluster_gauge_center": PLAYER_SKILL_CLUSTER_GAUGE_CENTER,
		"orb_radius_base": PILLAR_ORB_RADIUS_BASE,
	}
	var field_size: Vector2 = context.get("game_size", game_size)
	var height := float(context.get("height", 750.0))
	var width := field_size.x * height / maxf(0.001, field_size.y)
	if PlayfieldWidthPolicy.is_full_bleed(width):
		skill_context["field_anchors"] = get_field_anchors(width, height, str(context.get("selected_character_type", "smasher")), max_slots)
	return skill_context


func build_combo_rect(left_center: Vector2, scale_factor: float, skill_cluster_bounds: Rect2 = Rect2()) -> Rect2:
	var safe_scale: float = max(0.45, scale_factor)
	var combo_anchor_size := SMASHER_COMBO_ANCHOR_SIZE * scale_factor
	var cluster_top_y: float = left_center.y - (
		PILLAR_ORB_RADIUS_BASE
		+ PLAYER_SKILL_ORB_RADIUS
		+ PLAYER_SKILL_ORB_GAUGE_GAP
		+ PLAYER_SKILL_ORB_FRAME_SAFE_PAD
	) * scale_factor
	var cluster_center_x: float = left_center.x
	if skill_cluster_bounds.size.x > 0.0 and skill_cluster_bounds.size.y > 0.0:
		cluster_top_y = skill_cluster_bounds.position.y
		cluster_center_x = skill_cluster_bounds.position.x + skill_cluster_bounds.size.x * 0.5
	var bar_h: float = max(max(14.0, 20.0 * safe_scale), min(combo_anchor_size.y * 0.42, 22.0 * safe_scale))
	var bar_y: float = (
		cluster_top_y
		- SMASHER_COMBO_CLUSTER_GAP * safe_scale
		- SMASHER_COMBO_BELOW_LABEL_CLEARANCE * safe_scale
		- bar_h
	)
	var combo_anchor_pos := Vector2(
		cluster_center_x - combo_anchor_size.x * 0.5,
		bar_y - SMASHER_COMBO_ANCHOR_TO_BAR_GAP * safe_scale - combo_anchor_size.y
	)
	return Rect2(combo_anchor_pos, combo_anchor_size)


func _get_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _is_mobile_runtime() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
