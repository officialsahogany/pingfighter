extends RefCounted

const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")
const StageClearResultShapeHelper := preload("res://scripts/ui/stage_clear_result_shape_helper.gd")
const StageClearResultTextLayoutHelper := preload("res://scripts/ui/stage_clear_result_text_layout_helper.gd")

# Three soul motes drift around the result orb, mirroring the field halo
# shader's motes instead of the retired stroke wisps.
const MOTE_COUNT := 3


static func draw_ingame_starpoint_visual(
	canvas: CanvasItem,
	visual_state: Dictionary,
	draw_amount: bool
) -> void:
	if canvas == null:
		return
	var star_center: Vector2 = visual_state.get("star_center", Vector2.ZERO)
	var star_radius: float = float(visual_state.get("star_radius", 34.0))
	var glow_layers_value: Variant = visual_state.get("glow_layers", [])
	var glow_layers: Array = glow_layers_value if glow_layers_value is Array else []
	for layer_value in glow_layers:
		if not (layer_value is Dictionary):
			continue
		var layer: Dictionary = layer_value
		var radius: float = float(layer.get("radius", 0.0))
		var color: Color = layer.get("color", Color.TRANSPARENT)
		if radius > 0.0 and color.a > 0.001:
			canvas.draw_circle(star_center, radius, color)

	StageClearResultShapeHelper.draw_soul_orb(
		canvas,
		star_center,
		star_radius,
		float(visual_state.get("orb_phase", 0.0)),
		visual_state.get("orb_fill", Color(0.30, 0.05, 0.58, 1.0)),
		visual_state.get("orb_rim", Color(0.86, 0.72, 1.0, 1.0)),
		float(visual_state.get("orb_rim_width", 3.0)),
		visual_state.get("orb_haze", Color(0.70, 0.40, 1.0, 1.0)),
		visual_state.get("core_color", Color(0.98, 0.94, 1.0, 1.0)),
		CommonStarpointVisualHost.peek_orb_texture()
	)
	draw_muhon_motes(canvas, star_center, star_radius, visual_state)

	if not draw_amount:
		return
	var amount: int = int(visual_state.get("amount", 1))
	var font: Font = ThemeDB.fallback_font
	StageClearResultTextLayoutHelper.draw_centered_text(
		canvas,
		font,
		"x %d" % amount,
		visual_state.get("text_rect", Rect2(star_center + Vector2(-56.0, 38.0), Vector2(112.0, 32.0))),
		int(round(float(visual_state.get("amount_font_size", 22.0)))),
		visual_state.get("text_color", Color(1.0, 0.97, 0.70, 1.0))
	)


static func draw_muhon_motes(
	canvas: CanvasItem,
	center: Vector2,
	radius: float,
	visual_state: Dictionary
) -> void:
	if canvas == null:
		return
	var mote_color: Color = visual_state.get("mote_color", Color.TRANSPARENT)
	if mote_color.a <= 0.001 or radius <= 0.0:
		return
	var phase: float = float(visual_state.get("mote_phase", 0.0))
	var halo_texture: Texture2D = CommonStarpointVisualHost.peek_halo_texture()
	for index in range(MOTE_COUNT):
		var fi: float = float(index)
		var orbit_angle: float = phase * 0.55 + fi * (TAU / float(MOTE_COUNT))
		var orbit_radius: float = radius * (1.42 + 0.12 * sin(phase * 1.7 + fi * 1.3))
		var mote_pos: Vector2 = center + Vector2(cos(orbit_angle), sin(orbit_angle)) * orbit_radius
		var twinkle: float = 0.65 + 0.35 * sin(phase * 4.1 + fi * 2.1)
		var mote_radius: float = maxf(1.5, radius * 0.075) * twinkle
		if halo_texture != null:
			var glow_half: float = mote_radius * 3.2
			canvas.draw_texture_rect(
				halo_texture,
				Rect2(mote_pos - Vector2.ONE * glow_half, Vector2.ONE * glow_half * 2.0),
				false,
				Color(mote_color.r, mote_color.g, mote_color.b, mote_color.a * 0.9 * twinkle)
			)
		else:
			canvas.draw_circle(mote_pos, mote_radius * 2.2, Color(mote_color.r, mote_color.g, mote_color.b, mote_color.a * 0.32 * twinkle))
		var bright: Color = mote_color.lightened(0.55)
		bright.a = minf(1.0, mote_color.a * 1.35 * twinkle)
		canvas.draw_circle(mote_pos, mote_radius, bright)
