extends SceneTree

const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const PillarGaugeOrbRenderer := preload("res://scripts/hud/pillar_gauge_orb_renderer.gd")
const Stage1PillarStatusOrbContextBuilder := preload("res://scripts/hud/stage1_pillar_status_orb_context_builder.gd")

var _failures: Array[String] = []


func _init() -> void:
	var frame_path := BattleCoreTexturePaths.GAUGE_ORB_FRAME_TEXTURE_PATH
	_expect(frame_path.ends_with("gauge_orb_cloud_frame_painterly_imagegen_v2.png"), "ki orb must use the reference cloud-and-flower frame")
	_expect(FileAccess.file_exists(frame_path), "ki-orb frame PNG must exist")
	_expect(FileAccess.file_exists(frame_path + ".import"), "ki-orb frame PNG must ship with its import sidecar")

	var image := Image.load_from_file(ProjectSettings.globalize_path(frame_path))
	_expect(image != null and image.get_size() == Vector2i(1254, 1254), "ki-orb frame must match its measured source canvas")
	if image != null:
		var alpha_bbox := _alpha_bbox(image, 16.0 / 255.0)
		_expect(alpha_bbox.size.x >= 1230 and alpha_bbox.size.x <= 1234, "cloud wings must retain the accepted silhouette")
		_expect(alpha_bbox.size.y >= 973 and alpha_bbox.size.y <= 977, "painted top and bottom flowers must retain their measured 975px silhouette")
		var hole_width := _transparent_center_run_x(image, 16.0 / 255.0)
		var hole_height := _transparent_center_run_y(image, 16.0 / 255.0)
		_expect(hole_width >= 630 and hole_width <= 665, "ki-orb opening must remain clear for live liquid")
		_expect(hole_height >= 576 and hole_height <= 580, "painted ki-orb opening below the jade must preserve its measured 578px clearance")
		_expect(image.get_pixel(625, 596).a <= 0.01, "ki-orb frame center must stay transparent")
		_expect(image.get_pixel(0, 0).a <= 0.01, "ki-orb frame corners must stay transparent")
		_expect(_opaque_magenta_count(image) == 0, "ki-orb frame must not retain opaque magenta chroma pixels")
		_expect(_luminous_blue_pixel_count(image) > 0, "reference frame must retain its single blue jade accent")

	var ornament_path := BattleCoreTexturePaths.GAUGE_ORB_KI_JADE_ORNAMENT_TEXTURE_PATH
	_expect(ornament_path.ends_with("gauge_orb_ki_jade_ornament_imagegen_v1.png"), "ki orb must use the accepted single jade ornament")
	_expect(FileAccess.file_exists(ornament_path), "ki-orb jade ornament PNG must exist")
	_expect(FileAccess.file_exists(ornament_path + ".import"), "ki-orb jade ornament must ship with its import sidecar")
	var ornament_image := Image.load_from_file(ProjectSettings.globalize_path(ornament_path))
	_expect(ornament_image != null and ornament_image.get_size() == Vector2i(128, 128), "ki-orb jade ornament must preserve its 128x128 socket")
	if ornament_image != null:
		var ornament_bbox := _alpha_bbox(ornament_image, 16.0 / 255.0)
		_expect(ornament_bbox.size == Vector2i(68, 108), "ki-orb jade ornament alpha bbox must preserve the bell-paired silhouette")
		_expect(_opaque_magenta_count(ornament_image) == 0, "ki-orb jade ornament must not retain opaque magenta chroma pixels")
		_expect(_luminous_blue_pixel_count(ornament_image) >= 1000, "ki-orb jade ornament must retain one readable blue energy core")

	var texture_image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	texture_image.fill(Color.WHITE)
	var frame_texture := ImageTexture.create_from_image(texture_image)
	var ornament_texture := ImageTexture.create_from_image(texture_image)
	var builder := Stage1PillarStatusOrbContextBuilder.new()
	var gauge_context: Dictionary = builder.build_gauge_orb_context({
		"gauge_frame_texture": frame_texture,
		"gauge_orb_ki_jade_ornament_texture": ornament_texture,
	}, null)
	_expect(gauge_context.get("frame_texture", null) == frame_texture, "ki-orb context must receive the prewarmed v3 frame texture")
	_expect(gauge_context.get("ornament_texture", null) == ornament_texture, "ki-orb context must receive the prewarmed jade ornament texture")
	var renderer := PillarGaugeOrbRenderer.new()
	var cloud_texture := load(frame_path) as Texture2D
	_expect(cloud_texture is CompressedTexture2D, "cloud frame must load through its VRAM import")
	var cloud_context := gauge_context.duplicate()
	cloud_context["frame_texture"] = cloud_texture
	cloud_context["frame_spin_angle"] = 0.75
	_expect(renderer.build_ki_jade_ornament_draw_spec(Vector2(100, 100), 55.0, cloud_context).is_empty(), "baked jade must suppress the separate legacy ornament")
	_expect(is_zero_approx(renderer._get_frame_spin_angle(cloud_context)), "cloud wings and flowers must stay upright")
	var cloud_rect: Rect2 = renderer.get_cloud_frame_draw_rect(Vector2(100, 100), 55.0)
	var mapped_center := cloud_rect.position + PillarGaugeOrbRenderer.CLOUD_FRAME_SOURCE_CENTER * (cloud_rect.size.x / 1254.0)
	_expect(mapped_center.distance_to(Vector2(100, 100)) < 0.01, "measured opening must align with the live gauge center")
	_expect("frame_texture" in PillarGaugeOrbRenderer.ORNAMENT_FIELDS, "retained ornament cache must invalidate when its frame changes")
	_expect(not renderer.is_cloud_frame(frame_texture), "legacy fallback must remain reachable for a different frame")
	var six_context: Dictionary = builder.build_gauge_orb_context({"skill_config_snapshot": {"max_slots": 6}}, null)
	_expect(int(six_context.get("skill_slots", 0)) == 6, "six-slot count must reach the gauge owner")
	_expect(renderer.get_cloud_frame_source_rect(5) == Rect2(0, 0, 1254, 1254), "five-slot reverse leg restores the whole cloud frame")
	var six_source: Rect2 = renderer.get_cloud_frame_source_rect(6)
	var full_rect: Rect2 = renderer.get_cloud_frame_draw_rect(Vector2(147, 650), 55.0)
	var six_left := full_rect.position.x + six_source.position.x * full_rect.size.x / 1254.0
	var anchors: Dictionary = preload("res://scripts/hud/stage1_pillar_ui_layout.gd").get_field_anchors(1334, 750, "smasher", 6)
	var low_slot: Vector2 = anchors.skill_orb_centers[0]
	_expect(six_left > low_slot.x + 32.0, "six-slot cloud span must clear the lowest socket's frame-safe edge")
	_expect("skill_slots" in PillarGaugeOrbRenderer.FRAME_FIELDS, "retained collar invalidates across five/six-slot transitions")
	_expect(is_equal_approx(renderer.get_orb_content_radius(55.0, frame_texture), 63.25), "ki-orb liquid and glass must expand to the shared thin-ring socket")
	var ornament_draw_spec := renderer.build_ki_jade_ornament_draw_spec(Vector2(100.0, 100.0), 55.0, gauge_context)
	var ornament_rect: Rect2 = ornament_draw_spec.get("rect", Rect2())
	_expect(ornament_draw_spec.get("texture", null) == ornament_texture, "ki-orb ornament draw spec must retain texture identity")
	_expect(ornament_rect.size.is_equal_approx(Vector2(28.0, 28.0)), "ki-orb ornament must match the dash bell's 28px base draw size")
	_expect(is_equal_approx(ornament_rect.get_center().x, 100.0), "ki-orb ornament must stay centered at 12 o'clock")
	_expect(is_equal_approx(ornament_rect.get_center().y, 35.0), "ki-orb ornament must overlap the top rim without entering the liquid core")

	var resources := BattleResources.new()
	var frame_spec_count := 0
	var ornament_spec_count := 0
	for spec_value in resources._get_core_texture_specs():
		if not (spec_value is Dictionary):
			continue
		var spec: Dictionary = spec_value
		if str(spec.get("path", "")) == frame_path and "gauge_orb_frame_texture" in spec.get("keys", []):
			frame_spec_count += 1
			_expect(bool(spec.get("prefer_imported", false)), "cloud frame must prefer the compressed resource during core prewarm")
		if str(spec.get("path", "")) == ornament_path and "gauge_orb_ki_jade_ornament_texture" in spec.get("keys", []):
			ornament_spec_count += 1
	_expect(frame_spec_count == 1, "ki-orb shared v3 frame must join core staged prewarm exactly once")
	_expect(ornament_spec_count == 1, "ki-orb jade ornament must join core staged prewarm exactly once")

	var gauge_source := FileAccess.get_file_as_string("res://scripts/hud/pillar_gauge_orb_renderer.gd")
	var glass_index := gauge_source.find("pillar_drawer.draw_pillar_orb_glass(canvas")
	var frame_index := gauge_source.find("_draw_frame(canvas, pillar_drawer", glass_index)
	var ornament_index := gauge_source.find("_draw_ki_jade_ornament_overlay(canvas", frame_index)
	_expect(glass_index >= 0 and frame_index > glass_index, "ki-orb frame must remain the final foreground collar above the glass")
	_expect(ornament_index > frame_index, "ki-orb jade ornament must stay fixed above the rotating frame draw")
	_expect(gauge_source.count("\t_draw_ki_jade_ornament_overlay(canvas") == 1, "ki-orb must draw exactly one decorative jade ornament")
	var scene_drawer_source := FileAccess.get_file_as_string("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")
	_expect(
		scene_drawer_source.find("ui_context[\"gauge_orb_ki_jade_ornament_texture\"] = _get_value(textures, \"gauge_orb_ki_jade_ornament_texture\")") >= 0,
		"production pillar HUD chain must forward the prewarmed jade ornament texture"
	)

	if _failures.is_empty():
		print("gauge_orb_hwangyeok_frame_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _alpha_bbox(image: Image, threshold: float) -> Rect2i:
	var min_x := image.get_width()
	var min_y := image.get_height()
	var max_x := -1
	var max_y := -1
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			if image.get_pixel(x, y).a <= threshold:
				continue
			min_x = min(min_x, x)
			min_y = min(min_y, y)
			max_x = max(max_x, x)
			max_y = max(max_y, y)
	if max_x < min_x or max_y < min_y:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _transparent_center_run_x(image: Image, threshold: float) -> int:
	var y := int(image.get_height() * 0.5)
	var left := int(image.get_width() * 0.5)
	var right := left
	while left > 0 and image.get_pixel(left - 1, y).a <= threshold:
		left -= 1
	while right < image.get_width() - 1 and image.get_pixel(right + 1, y).a <= threshold:
		right += 1
	return right - left + 1


func _transparent_center_run_y(image: Image, threshold: float) -> int:
	var x := int(image.get_width() * 0.5)
	var top := int(image.get_height() * 0.5)
	var bottom := top
	while top > 0 and image.get_pixel(x, top - 1).a <= threshold:
		top -= 1
	while bottom < image.get_height() - 1 and image.get_pixel(x, bottom + 1).a <= threshold:
		bottom += 1
	return bottom - top + 1


func _opaque_magenta_count(image: Image) -> int:
	var count := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var color := image.get_pixel(x, y)
			if color.a > 16.0 / 255.0 and color.r > 0.86 and color.b > 0.70 and color.g < 0.32:
				count += 1
	return count


func _luminous_blue_pixel_count(image: Image) -> int:
	var count := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var color := image.get_pixel(x, y)
			if color.a > 0.50 and color.b > 0.59 and color.g > 0.27 and color.r < 0.25 and color.b > color.g * 1.15:
				count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
