extends RefCounted

const FieldLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const SmasherSkillOrbRenderer := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")

const SKILL_ONE := "baekrin_mount_skill_1"
const SKILL_TWO := "baekrin_mount_skill_2"
const SKILL_ORDER := [SKILL_ONE, SKILL_TWO]
const SKILL_COLORS := {
	SKILL_ONE: Color(0.70, 0.78, 0.88),
	SKILL_TWO: Color(0.83, 0.67, 0.30),
}
const SKILL_DATA := {
	SKILL_ONE: {
		"name": SKILL_ONE,
		"korean": "백린 전용기술 I",
		"description": "백린 탑승 중 사용하는 전용 기술 슬롯입니다. 기술 효과는 추후 추가됩니다.",
		"how_to_use": "현재는 사용할 수 없습니다.",
		"cost": 0.0,
		"cooldown": 0.0,
		"color": Color(0.70, 0.78, 0.88),
	},
	SKILL_TWO: {
		"name": SKILL_TWO,
		"korean": "백린 전용기술 II",
		"description": "백린 탑승 중 사용하는 전용 기술 슬롯입니다. 기술 효과는 추후 추가됩니다.",
		"how_to_use": "현재는 사용할 수 없습니다.",
		"cost": 0.0,
		"cooldown": 0.0,
		"color": Color(0.83, 0.67, 0.30),
	},
}

var fallback_orb_renderer: Object = SmasherSkillOrbRenderer.new()


func is_active(mount_context: Dictionary) -> bool:
	return bool(mount_context.get("mounted", false))


func build_skill_orb_context(
	mount_context: Dictionary,
	_special_gauge: float,
	orb_drawer: Object,
	base_context: Dictionary = {}
) -> Dictionary:
	var result := {
		"cluster_frame_texture": null,
		"cluster_frame_slots": 2,
		"skill_orb_frame_texture": base_context.get("skill_orb_frame_texture", null),
		"skill_icons": {},
		"skill_state": null,
		"pillar_drawer": orb_drawer,
		"pillar_hud_static_lod": bool(base_context.get("pillar_hud_static_lod", false)),
		"special_gauge": 0.0,
		"max_slots": 2,
		"equipped_skills": SKILL_ORDER.duplicate(),
		"skill_costs": {SKILL_ONE: 0.0, SKILL_TWO: 0.0},
		"skill_colors": SKILL_COLORS.duplicate(),
		"cooldown_seconds": {SKILL_ONE: 0.0, SKILL_TWO: 0.0},
		"skill_cooldown_remaining_ratios": {SKILL_ONE: 0.0, SKILL_TWO: 0.0},
		"skill_ready_overrides": {SKILL_ONE: false, SKILL_TWO: false},
		"skill_active_overrides": {SKILL_ONE: false, SKILL_TWO: false},
		"skill_orb_radius": float(base_context.get("skill_orb_radius", 24.0)),
		"gauge_gap": float(base_context.get("gauge_gap", 28.0)),
		"socket_overlap": float(base_context.get("socket_overlap", 1.0)),
		"frame_safe_pad": float(base_context.get("frame_safe_pad", 8.0)),
		"slot_base_angle": 153.0,
		"slot_angle_step": 54.0,
		"cluster_source_size": base_context.get("cluster_source_size", Vector2(250.0, 650.0)),
		"cluster_gauge_center": base_context.get("cluster_gauge_center", Vector2(141.0, 559.0)),
		"orb_radius_base": float(base_context.get("orb_radius_base", 55.0)),
		"baekrin_mount_context": mount_context,
	}

	FieldLayout.apply_wide_skill_anchors(result, base_context)
	return result


func draw_underlay(canvas: CanvasItem, center: Vector2, orb_radius: float, scale_factor: float, context: Dictionary) -> void:
	fallback_orb_renderer.draw_underlay(canvas, center, orb_radius, scale_factor, context)


func draw_orbs(canvas: CanvasItem, center: Vector2, orb_radius: float, t: float, scale_factor: float, context: Dictionary) -> void:
	fallback_orb_renderer.draw_orbs(canvas, center, orb_radius, t, scale_factor, context)
	if canvas == null:
		return
	var positions := get_slot_positions(center, orb_radius, scale_factor, context)
	var icon_radius := float(context.get("skill_orb_radius", 24.0)) * scale_factor
	for index in range(mini(positions.size(), SKILL_ORDER.size())):
		_draw_placeholder_symbol(canvas, positions[index], icon_radius, index)


func get_slot_positions(center: Vector2, orb_radius: float, scale_factor: float, context: Dictionary) -> Array[Vector2]:
	return fallback_orb_renderer.get_slot_positions(center, orb_radius, scale_factor, context)


func get_cluster_bounds(center: Vector2, orb_radius: float, scale_factor: float, context: Dictionary) -> Rect2:
	return fallback_orb_renderer.get_cluster_bounds(center, orb_radius, scale_factor, context)


func get_skill_data_map() -> Dictionary:
	return SKILL_DATA.duplicate(true)


func get_skill_order() -> Array:
	return SKILL_ORDER.duplicate()


func find_hovered_skill(
	mouse_pos: Vector2,
	left_center: Vector2,
	orb_radius: float,
	scale_factor: float,
	skill_context: Dictionary
) -> Dictionary:
	var positions := get_slot_positions(left_center, orb_radius, scale_factor, skill_context)
	var icon_radius := float(skill_context.get("skill_orb_radius", 24.0)) * scale_factor
	for index in range(mini(positions.size(), SKILL_ORDER.size())):
		var slot_rect := Rect2(
			positions[index] - Vector2(icon_radius, icon_radius),
			Vector2(icon_radius * 2.0, icon_radius * 2.0)
		)
		if slot_rect.has_point(mouse_pos):
			var data: Dictionary = SKILL_DATA[SKILL_ORDER[index]].duplicate(true)
			data["slot_rect"] = slot_rect
			return data
	return {}


func _draw_placeholder_symbol(canvas: CanvasItem, center: Vector2, radius: float, index: int) -> void:
	if radius <= 0.0:
		return
	var ink := Color(0.86, 0.89, 0.94, 0.58) if index == 0 else Color(0.96, 0.79, 0.39, 0.58)
	var width := maxf(1.0, radius * 0.085)
	# 안장 형태의 U자와 슬롯 번호 점. 비활성 슬롯임을 유지하면서도 탑승 전용임을 보인다.
	canvas.draw_arc(center + Vector2(0.0, -radius * 0.05), radius * 0.42, 0.08 * PI, 0.92 * PI, 12, ink, width, true)
	canvas.draw_line(center + Vector2(-radius * 0.34, radius * 0.08), center + Vector2(-radius * 0.22, radius * 0.42), ink, width, true)
	canvas.draw_line(center + Vector2(radius * 0.34, radius * 0.08), center + Vector2(radius * 0.22, radius * 0.42), ink, width, true)
	for dot_index in range(index + 1):
		var x := center.x + (float(dot_index) - float(index) * 0.5) * radius * 0.22
		canvas.draw_circle(Vector2(x, center.y - radius * 0.43), maxf(1.5, radius * 0.07), ink)
