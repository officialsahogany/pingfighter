extends RefCounted

const TexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const PillarOrbLiquidRouteReceipt := preload("res://scripts/hud/pillar_orb_liquid_route_receipt.gd")
const PillarOrbLiquidDetail := preload("res://scripts/hud/pillar_orb_liquid_detail.gd")
const PillarOrbLiquidFxHost := preload("res://scripts/hud/pillar_orb_liquid_fx_host.gd")

# FB23-E1: the ki orb liquid sat 5px inside its socket. The accepted
# dash_token_frame_imagegen_v3 socket opens at a measured 63.50px draw radius
# for orb_radius 55 (720-ray alpha scan, min over rays) and content_radius is
# 63.25px, so the old `- 5.0 * scale` inset left a visible ring of bare radial
# background between the jade rim and the liquid. Half a pixel of guard is
# enough to stay inside the socket.
const SOCKET_GUARD_BASE_PX := 0.5
const LIQUID_SLOT_KEY := "ki_gauge"


func draw(
	canvas: CanvasItem,
	pillar_drawer: Object,
	center: Vector2,
	radius: float,
	t: float,
	scale_factor: float,
	full_ratio: float,
	context: Dictionary = {}
) -> void:
	if canvas == null or pillar_drawer == null:
		return

	var frame_texture: Variant = context.get("frame_texture", null)
	var painted: bool = frame_texture is Texture2D and frame_texture.resource_path == TexturePaths.GAUGE_ORB_FRAME_TEXTURE_PATH
	var palette: Dictionary = _get_fill_palette(full_ratio, painted)
	var fill_top_color: Color = palette["top"]
	var fill_bottom_color: Color = palette["bottom"]
	var wave_glow: Color = palette["glow"]
	var inner_radius: float = maxf(2.0, radius - SOCKET_GUARD_BASE_PX * scale_factor)
	# Keep the gauge liquid animated even when static HUD LOD trims the surrounding
	# ornament layers. The rising fill is core gameplay feedback, not decoration.
	# FB23-E1: the shader host draws the liquid when it is attached; the CPU
	# polygon path below stays as the headless / early-boot fallback and the
	# route is recorded either way (GRT-040).
	if not _draw_liquid_via_shader_host(
		canvas,
		center,
		inner_radius,
		full_ratio,
		t,
		fill_top_color,
		fill_bottom_color,
		wave_glow,
		context
	):
		pillar_drawer.draw_pillar_liquid_fill(
			canvas,
			center,
			inner_radius,
			full_ratio,
			t,
			fill_top_color,
			fill_bottom_color,
			wave_glow,
			float(context.get("hud_lod_scale", 1.0))
		)
	if bool(context.get("pillar_hud_static_lod", false)) or painted:
		return
	_draw_fill_glow(canvas, center, radius, full_ratio, wave_glow)


func _get_fill_palette(full_ratio: float, painted: bool = false) -> Dictionary:
	if painted:
		# Keep the same charge thresholds while matching the painted jade collar.
		if full_ratio >= 0.999:
			return {"top": Color(0.78, 0.67, 0.40), "bottom": Color(0.40, 0.30, 0.14), "glow": Color(0.84, 0.76, 0.56)}
		if full_ratio >= 0.75:
			return {"top": Color(0.43, 0.67, 0.71), "bottom": Color(0.16, 0.36, 0.46), "glow": Color(0.68, 0.79, 0.78)}
		if full_ratio < 0.35:
			return {"top": Color(0.26, 0.45, 0.56), "bottom": Color(0.10, 0.23, 0.32), "glow": Color(0.54, 0.68, 0.72)}
		return {"top": Color(0.33, 0.56, 0.65), "bottom": Color(0.13, 0.30, 0.41), "glow": Color(0.61, 0.74, 0.76)}
	var fill_top_color: Color = Color(0.36, 0.70, 1.0, 1.0)
	var fill_bottom_color: Color = Color(0.10, 0.26, 0.72, 1.0)
	var wave_glow: Color = Color(0.82, 0.94, 1.0, 1.0)
	if full_ratio >= 0.999:
		fill_top_color = Color(1.0, 0.92, 0.62, 1.0)
		fill_bottom_color = Color(0.70, 0.52, 0.16, 1.0)
		wave_glow = Color(1.0, 0.95, 0.82, 1.0)
	elif full_ratio >= 0.75:
		fill_top_color = Color(0.58, 0.86, 1.0, 1.0)
		fill_bottom_color = Color(0.18, 0.46, 0.88, 1.0)
	elif full_ratio < 0.35:
		fill_top_color = Color(0.22, 0.46, 0.92, 1.0)
		fill_bottom_color = Color(0.07, 0.17, 0.48, 1.0)
	return {
		"top": fill_top_color,
		"bottom": fill_bottom_color,
		"glow": wave_glow,
	}


func _draw_fill_glow(canvas: CanvasItem, center: Vector2, radius: float, full_ratio: float, wave_glow: Color) -> void:
	if full_ratio <= 0.0:
		return
	canvas.draw_circle(center, radius * (0.20 + full_ratio * 0.24), Color(wave_glow.r, wave_glow.g, wave_glow.b, 0.12 + full_ratio * 0.16))
	canvas.draw_circle(center + Vector2(0.0, radius * 0.10), radius * (0.10 + full_ratio * 0.12), Color(1.0, 1.0, 1.0, 0.06 + full_ratio * 0.07))


# 셰이더 호스트가 붙어 있으면 액체를 GPU 쿼드 1장으로 넘긴다. 호스트가 없거나
# 셰이더가 준비되지 않았으면 false 를 돌려 호출자가 기존 CPU 경로를 그린다.
func _draw_liquid_via_shader_host(
	canvas: CanvasItem,
	center: Vector2,
	inner_radius: float,
	full_ratio: float,
	t: float,
	top_color: Color,
	bottom_color: Color,
	wave_glow: Color,
	context: Dictionary
) -> bool:
	var host_value: Variant = context.get("orb_liquid_fx_host", null)
	if not (host_value is Object):
		PillarOrbLiquidRouteReceipt.record_fallback(LIQUID_SLOT_KEY, "no_host")
		return false
	var host: Object = host_value
	if host is Node and not (host as Node).is_inside_tree():
		PillarOrbLiquidRouteReceipt.record_fallback(LIQUID_SLOT_KEY, "host_detached")
		return false
	if not host.has_method("sync_slot"):
		PillarOrbLiquidRouteReceipt.record_fallback(LIQUID_SLOT_KEY, "host_contract")
		return false
	var claimed: bool = bool(host.sync_slot(
		LIQUID_SLOT_KEY,
		center,
		inner_radius,
		full_ratio,
		t,
		{"top": top_color, "bottom": bottom_color, "glow": wave_glow},
		PillarOrbLiquidDetail.detail_scale(context)
	))
	if not claimed:
		PillarOrbLiquidRouteReceipt.record_fallback(LIQUID_SLOT_KEY, "slot_unavailable")
		return false
	# 오프스크린 슬롯을 렌더러가 원래 액체를 그리던 그 자리에 블릿한다.
	# 이래야 유리 하이라이트 / 종 / 개수 글자가 액체 위에 그대로 남는다.
	var spec: Dictionary = host.get_slot_draw_spec(LIQUID_SLOT_KEY) if host.has_method("get_slot_draw_spec") else {}
	var texture_value: Variant = spec.get("texture", null)
	var region_value: Variant = spec.get("region", null)
	if not (texture_value is Texture2D) or not (region_value is Rect2):
		PillarOrbLiquidRouteReceipt.record_fallback(LIQUID_SLOT_KEY, "offscreen_not_ready")
		return false
	var quad: float = inner_radius * PillarOrbLiquidFxHost.QUAD_RADIUS_FACTOR
	canvas.draw_texture_rect_region(
		texture_value as Texture2D,
		Rect2(center - Vector2(quad, quad), Vector2(quad, quad) * 2.0),
		region_value as Rect2
	)
	return true
