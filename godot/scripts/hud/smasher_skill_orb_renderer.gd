extends "res://scripts/hud/smasher_skill_orb_layout.gd"

const SmasherSkillOrbUnderlayRenderer := preload("res://scripts/hud/smasher_skill_orb_underlay_renderer.gd")
const SmasherSkillOrbSlotRenderer := preload("res://scripts/hud/smasher_skill_orb_slot_renderer.gd")
const UNDERLAY_FIELDS := ["field_anchors", "skill_orb_radius", "max_slots", "gauge_gap", "orb_radius_base", "slot_base_angle", "slot_angle_step", "cluster_frame_texture", "cluster_frame_slots", "cluster_source_size", "cluster_gauge_center", "frame_safe_pad", "skill_orb_frame_texture"]


func retained_underlay_key(context: Dictionary) -> Array:
	var key: Array = []
	for field in UNDERLAY_FIELDS:
		key.append(field)
		key.append(context.get(field))
	return key

var underlay_renderer: Object = SmasherSkillOrbUnderlayRenderer.new()
var slot_renderer: Object = SmasherSkillOrbSlotRenderer.new()


func draw(canvas: CanvasItem, center: Vector2, orb_radius: float, t: float, scale_factor: float, context: Dictionary) -> void:
	if canvas == null:
		return

	draw_underlay(canvas, center, orb_radius, scale_factor, context)
	draw_orbs(canvas, center, orb_radius, t, scale_factor, context)


func draw_underlay(canvas: CanvasItem, center: Vector2, orb_radius: float, scale_factor: float, context: Dictionary) -> void:
	if canvas == null:
		return

	var icon_radius: float = float(context.get("skill_orb_radius", 24.0)) * scale_factor
	var positions := get_slot_positions(center, orb_radius, scale_factor, context)

	underlay_renderer.draw(canvas, center, orb_radius, icon_radius, positions, scale_factor, context)


func draw_orbs(canvas: CanvasItem, center: Vector2, orb_radius: float, t: float, scale_factor: float, context: Dictionary) -> void:
	if canvas == null:
		return

	var icon_radius: float = float(context.get("skill_orb_radius", 24.0)) * scale_factor
	var positions := get_slot_positions(center, orb_radius, scale_factor, context)

	slot_renderer.draw(canvas, center, icon_radius, positions, t, scale_factor, context)
