extends RefCounted

const TexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const DEFAULT_SOURCE_SIZE := Vector2(250.0, 650.0)
const DEFAULT_GAUGE_CENTER := Vector2(141.0, 564.0)
const SLOT_SHADOW_OFFSET_BASE := Vector2(0.5, 1.5)
# The painted well's alpha ends at ~0.875 of its texture rect. A shadow sized to
# the rect showed as a hard flat crescent outside the rim (GRT-057), so the
# shadow hugs the painted silhouette and feathers out in thin layers.
const PAINTED_WELL_SILHOUETTE_RATIO := 0.875
const SLOT_SHADOW_LAYER_COUNT := 4
const SLOT_SHADOW_SPREAD_START_BASE := -0.4
const SLOT_SHADOW_SPREAD_STEP_BASE := 0.75
const SLOT_SHADOW_LAYER_COLOR := Color(0.0, 0.0, 0.0, 0.08)
# Source-gold mean luminance is 0.595 vs 0.480 on v3: 0.73 leaves ~90%.
const PAINTED_SOCKET_MODULATE := Color(0.73, 0.73, 0.73, 1.0)


static func has_painted_well(context: Dictionary) -> bool:
	var texture: Texture2D = context.get("skill_orb_frame_texture") as Texture2D
	return texture != null and texture.resource_path == TexturePaths.SKILL_ORB_FRAME_TEXTURE_PATH


func draw(
	canvas: CanvasItem,
	center: Vector2,
	orb_radius: float,
	icon_radius: float,
	positions: Array[Vector2],
	scale_factor: float,
	context: Dictionary
) -> void:
	var cluster_frame_texture = context.get("cluster_frame_texture", null)
	var cluster_frame_slots: int = int(context.get("cluster_frame_slots", positions.size()))
	var painted_sockets := has_painted_well(context)
	# Five-slot clusters bake the old dense sockets into one image. Use the same
	# individual painted sockets as the six-slot layout when the new art is ready.
	if not painted_sockets and cluster_frame_texture is Texture2D and cluster_frame_slots == positions.size():
		var frame_size: Vector2 = _as_vector2(context.get("cluster_source_size", DEFAULT_SOURCE_SIZE), DEFAULT_SOURCE_SIZE) * scale_factor
		var gauge_center: Vector2 = _as_vector2(context.get("cluster_gauge_center", DEFAULT_GAUGE_CENTER), DEFAULT_GAUGE_CENTER)
		var frame_pos: Vector2 = center - gauge_center * scale_factor
		var cluster_texture: Texture2D = cluster_frame_texture
		canvas.draw_texture_rect(cluster_texture, Rect2(frame_pos, frame_size), false)
		return

	var frame_safe_pad: float = float(context.get("frame_safe_pad", 8.0))
	var frame_size_f: float = max(1.0, (icon_radius + frame_safe_pad * scale_factor) * 2.0)
	var frame_radius: float = frame_size_f * 0.5
	var shadow_silhouette_radius: float = frame_radius * (PAINTED_WELL_SILHOUETTE_RATIO if painted_sockets else 1.0)
	var connector_width: float = max(4.0, round(icon_radius * 0.30))
	for i in range(positions.size() - 1):
		_draw_cluster_connector(canvas, positions[i], positions[i + 1], connector_width)
	for slot_pos in positions:
		var dir: Vector2 = (center - slot_pos).normalized()
		var slot_edge: Vector2 = slot_pos + dir * (frame_radius * 0.55)
		var gauge_edge: Vector2 = center - dir * (orb_radius + 18.0 * scale_factor)
		_draw_cluster_connector(canvas, slot_edge, gauge_edge, max(3.0, connector_width - 1.0))
		_draw_slot_shadow(canvas, slot_pos, shadow_silhouette_radius, scale_factor)
		var skill_orb_frame_texture = context.get("skill_orb_frame_texture", null)
		if skill_orb_frame_texture is Texture2D:
			var frame_rect: Rect2 = Rect2(slot_pos - Vector2(frame_size_f, frame_size_f) * 0.5, Vector2(frame_size_f, frame_size_f))
			var frame_texture: Texture2D = skill_orb_frame_texture
			canvas.draw_texture_rect(frame_texture, frame_rect, false, PAINTED_SOCKET_MODULATE if painted_sockets else Color.WHITE)
		else:
			canvas.draw_circle(slot_pos, frame_radius, Color(16.0 / 255.0, 18.0 / 255.0, 23.0 / 255.0, 225.0 / 255.0))
			canvas.draw_circle(slot_pos, frame_radius, Color(145.0 / 255.0, 112.0 / 255.0, 58.0 / 255.0, 230.0 / 255.0), false, 3.0 * scale_factor)
			canvas.draw_circle(slot_pos, max(1.0, frame_radius - 5.0 * scale_factor), Color(35.0 / 255.0, 195.0 / 255.0, 230.0 / 255.0, 145.0 / 255.0), false, 1.0)


func _draw_slot_shadow(canvas: CanvasItem, slot_pos: Vector2, silhouette_radius: float, scale_factor: float) -> void:
	var shadow_center: Vector2 = slot_pos + SLOT_SHADOW_OFFSET_BASE * scale_factor
	for layer_index in range(SLOT_SHADOW_LAYER_COUNT):
		var spread: float = (SLOT_SHADOW_SPREAD_START_BASE + float(layer_index) * SLOT_SHADOW_SPREAD_STEP_BASE) * scale_factor
		canvas.draw_circle(shadow_center, max(1.0, silhouette_radius + spread), SLOT_SHADOW_LAYER_COLOR, true, -1.0, true)


func _draw_cluster_connector(canvas: CanvasItem, start: Vector2, end: Vector2, width: float) -> void:
	if width <= 0.0:
		return
	canvas.draw_line(start, end, Color(0.0, 0.0, 0.0, 118.0 / 255.0), width + 8.0)
	canvas.draw_line(start, end, Color(18.0 / 255.0, 11.0 / 255.0, 6.0 / 255.0, 238.0 / 255.0), width + 4.0)
	canvas.draw_line(start, end, Color(83.0 / 255.0, 48.0 / 255.0, 20.0 / 255.0, 230.0 / 255.0), width)
	canvas.draw_line(start, end, Color(190.0 / 255.0, 126.0 / 255.0, 42.0 / 255.0, 205.0 / 255.0), max(1.0, width / 3.0))
	canvas.draw_line(start, end, Color(22.0 / 255.0, 81.0 / 255.0, 70.0 / 255.0, 150.0 / 255.0), max(1.0, width / 4.0))


func _as_vector2(value, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
