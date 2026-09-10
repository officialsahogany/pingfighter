extends SceneTree

const BASE_PATH := "res://assets/ui/main_menu/lingpia_main_menu_bg_no_logo.png"
const BAKED_PATH := "res://assets/ui/main_menu/lingpia_main_menu_bg_logo.png"
const TITLE_PATH := "res://assets/ui/main_menu/main_menu_hwangyeokjeon_title_lockup_a.png"
const BANNER_PATH := "res://assets/ui/main_menu/main_menu_hwangyeokjeon_banner_text_layer.png"
const FRAME_PATH := "res://assets/ui/main_menu/main_menu_hwangyeokjeon_gold_frame_layer.png"
const FOG_LEFT_PATH := "res://assets/ui/main_menu/main_menu_fog_left.png"
const FOG_RIGHT_PATH := "res://assets/ui/main_menu/main_menu_fog_right.png"
const FOG_LOWER_PATH := "res://assets/ui/main_menu/main_menu_fog_lower.png"
const MANIFEST_PATH := "res://assets/ui/main_menu/main_menu_hwangyeokjeon_artwork_manifest.json"
const BAKER_PATH := "res://tools/bake_main_menu_hwangyeokjeon_artwork.py"
const TITLE_SOURCE_PATH := "res://../docs/references/main_menu_hwangyeokjeon_lockup_hybrid_v4_alpha.png"
const PAPER_SOURCE_PATH := "res://../docs/art_candidates/main_menu_ink_plate/candidate/mi_b_v3/plate_paper_1920x1080.png"
const DISTANT_INK_SOURCE_PATH := "res://../docs/art_candidates/main_menu_ink_plate/candidate/mi_b_v3/plate_distant_ink_1920x1080.png"
const CLOUD_SOURCE_PATH := "res://../docs/art_candidates/main_menu_ink_plate/candidate/ink_cloud_motif_alpha_2048.png"
const CLOUD_SOURCE_RECT := Rect2i(343, 777, 1343, 621)
const EXPECTED_SIZE := Vector2i(1920, 1080)

var _failures: Array[String] = []


func _init() -> void:
	_verify_raster_layers()
	_verify_manifest_and_baker_contract()
	if _failures.is_empty():
		print("main_menu_hwangyeokjeon_artwork_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_raster_layers() -> void:
	var base := _load_image(BASE_PATH)
	var baked := _load_image(BAKED_PATH)
	var title := _load_image(TITLE_PATH)
	var banner := _load_image(BANNER_PATH)
	var frame := _load_image(FRAME_PATH)
	var fog_left := _load_image(FOG_LEFT_PATH)
	var fog_right := _load_image(FOG_RIGHT_PATH)
	var fog_lower := _load_image(FOG_LOWER_PATH)
	var approved_plate := _compose_approved_ink_plate()
	for entry in [
		{"label": "textless plate", "image": base},
		{"label": "baked menu art", "image": baked},
		{"label": "Hangul title layer", "image": title},
		{"label": "retired talisman compatibility layer", "image": banner},
		{"label": "R7 gold border layer", "image": frame},
	]:
		var image: Image = entry.get("image")
		_expect(image != null and not image.is_empty(), "%s should load as an imported raster" % entry.get("label"))
		if image != null and not image.is_empty():
			_expect(image.get_size() == EXPECTED_SIZE, "%s should remain 1920x1080" % entry.get("label"))
	if base == null or baked == null or title == null or banner == null or frame == null:
		return
	var title_used_rect := title.get_used_rect()
	_expect(title_used_rect.size.x <= 700 and title_used_rect.size.y <= 300, "R7 title lockup should preserve the compact R6 footprint")
	var solid_title_pixels := _count_alpha_pixels(title, 230.0 / 255.0)
	_expect(solid_title_pixels >= 25000 and solid_title_pixels <= 43000, "R7 thin-calligraphy title should reduce solid stroke coverage by about 30%")
	_expect(title.get_pixel(1000, 140).a >= 0.90, "title layer should contain the centered dynamic-brush Hangul lockup")
	_expect(title.get_pixel(1300, 100).a >= 0.50, "title layer should contain the reduced adjacent Chinese seal")
	_expect(_count_alpha_pixels(banner, 1.0 / 255.0) == 0, "retired banner layer must stay transparent so lettering cannot return as detached UI")
	_expect(_color_delta(base.get_pixel(1000, 140), baked.get_pixel(1000, 140)) >= 0.15, "baked art should composite the title over the textless plate")
	_expect(_color_delta(base.get_pixel(540, 550), baked.get_pixel(540, 550)) <= 0.02, "title/frame bake must leave the authored cloud stroke unchanged")
	_expect(approved_plate != null, "approved MI-B v3 layers and authored cloud must remain reproducible")
	if approved_plate != null:
		# Keep the exact former left-banner region; its new invariant is the
		# approved paper/landscape/cloud composite, without a muddy R6 fog pass.
		var left_recipe_delta := _mean_sample_delta(base, approved_plate, Rect2i(470, 382, 180, 430), 12)
		print("MI-C artwork: solid_title=%d title_alpha=(%.6f,%.6f) title_delta=%.6f cloud_delta=%.6f left_recipe_delta=%.6f" % [solid_title_pixels, title.get_pixel(1000, 140).a, title.get_pixel(1300, 100).a, _color_delta(base.get_pixel(1000, 140), baked.get_pixel(1000, 140)), _color_delta(base.get_pixel(540, 550), baked.get_pixel(540, 550)), left_recipe_delta])
		_expect(left_recipe_delta <= 0.02, "left ink field must match the approved three-layer composite")
		_expect(_mean_sample_delta(base, approved_plate, Rect2i(1274, 382, 166, 430), 12) <= 0.02, "right ink field must match the approved three-layer composite")
		_expect(_mean_sample_delta(base, approved_plate, Rect2i(0, 0, 1920, 1080), 12) <= 0.005, "entire base must preserve the B placement and approved paper without extra static fog")
	_expect(frame.get_pixel(18, 18).a >= 0.35, "R7 gold frame should retain the inset top-left corner ornament")
	_expect(frame.get_pixel(960, 18).a >= 0.25, "R7 gold frame should retain the thin top border")
	_expect(_color_delta(base.get_pixel(960, 18), baked.get_pixel(960, 18)) >= 0.03, "baked art should composite the R7 gold frame")
	var capsule_frame := frame.duplicate()
	capsule_frame.resize(460, 259, Image.INTERPOLATE_LANCZOS)
	_expect(_count_alpha_pixels(capsule_frame, 0.08) >= 450, "R7 gold frame should survive the 460px capsule downscale")
	for entry in [
		{"label": "left moving fog", "image": fog_left},
		{"label": "right moving fog", "image": fog_right},
		{"label": "lower moving fog", "image": fog_lower},
	]:
		var fog: Image = entry.get("image")
		_expect(fog != null and not fog.is_empty(), "%s should load as a transparent raster" % entry.get("label"))
		if fog != null and not fog.is_empty():
			_expect(fog.get_size() == Vector2i(960, 540), "%s should use the fixed half-resolution budget" % entry.get("label"))
			_expect(_count_alpha_pixels(fog, 0.02) >= 12000, "%s should contain a usable soft alpha field" % entry.get("label"))
			_expect(fog.get_pixel(480, 480).r <= 0.22 and fog.get_pixel(480, 480).b <= 0.22, "moving fog must be neutral dark ink, not luminous blue-white")
			_expect(fog.get_used_rect().position.y >= 320, "moving ink mist must stay below the paper/title field")


func _verify_manifest_and_baker_contract() -> void:
	_expect(FileAccess.file_exists(MANIFEST_PATH), "artwork manifest should ship with the baked assets")
	var manifest_variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	_expect(manifest_variant is Dictionary, "artwork manifest should parse as JSON")
	if not manifest_variant is Dictionary:
		return
	var manifest: Dictionary = manifest_variant
	_expect(int(manifest.get("schema_version", 0)) == 8, "MI-C artwork manifest must use schema 8")
	_expect(manifest.get("polish_round", "") == "MI-C+MI-D", "plate and seven ambient decisions must ship as one batch")
	_expect(manifest.get("title_style", "") == "ink_gold_hybrid_v4", "artwork manifest should seal the dynamic-brush gold-leaf hybrid lockup")
	_expect(manifest.get("title_source", "") == "docs/references/main_menu_hwangyeokjeon_lockup_hybrid_v4_alpha.png", "artwork manifest should seal the approved hybrid title source")
	_expect(FileAccess.file_exists(TITLE_SOURCE_PATH), "R7.1 hybrid title source should remain reproducible in docs/references")
	_expect(is_equal_approx(float(manifest.get("title_stroke_scale", 0.0)), 0.70), "R7 title stroke scale should be reduced to 70%")
	_expect(manifest.get("title_seal_style", "") == "red_brown_plaque", "R7 title seal should become a bordered red-brown plaque")
	_expect(is_equal_approx(float(manifest.get("title_scale", 0.0)), 0.82), "R6 title scale should be 82% of the previous lockup")
	_expect(is_equal_approx(float(manifest.get("title_seal_scale", 0.0)), 0.75), "R6 title seal should be reduced to 75%")
	var canvas_size: Array = manifest.get("canvas_size", [])
	_expect(canvas_size.size() == 2 and int(canvas_size[0]) == 1920 and int(canvas_size[1]) == 1080, "manifest should seal the 1920x1080 canvas")
	_expect(manifest.get("plate_source", "") == PAPER_SOURCE_PATH.trim_prefix("res://../"), "manifest must identify the approved MI-B v3 paper")
	_expect(manifest.get("plate_sha256", "") == FileAccess.get_sha256(PAPER_SOURCE_PATH).to_upper(), "manifest must hash the actual approved paper source")
	var plate_layers: Array = manifest.get("plate_layers", [])
	_expect(plate_layers.size() == 2, "manifest must preserve both approved MI-B v3 inputs")
	for layer in plate_layers:
		var source_path := "res://../" + str(layer.get("source", ""))
		_expect(FileAccess.file_exists(source_path) and str(layer.get("sha256", "")) == FileAccess.get_sha256(source_path).to_upper(), "each plate input must match its source hash")
	var cloud: Dictionary = manifest.get("ink_cloud", {})
	# Godot JSON numbers are floats; compare exact values without truncation.
	_expect(cloud.get("source_bbox", []) == [343.0, 777.0, 1686.0, 1398.0], "manifest must preserve the authored alpha crop")
	_expect(cloud.get("target_rect", []) == [460.0, 399.0, 1000.0, 462.0], "B placement must be the shared source of future MT-B coordinates")
	_expect(cloud.get("sha256", "") == FileAccess.get_sha256(CLOUD_SOURCE_PATH).to_upper(), "cloud source pixels must retain their provenance")
	_expect(manifest.get("title_target_box", []) == [688.0, 58.0, 1232.0, 284.0], "title placement must remain unchanged")
	_expect(manifest.get("static_fog_pass", "") == "disabled_for_hanji", "the old dark-plate fog pass must stay disabled")
	_expect(not manifest.has("banner_patch_source"), "blank banners should not depend on the rejected lettering patch")
	_expect(manifest.get("banner_text_mode", "") == "none", "banner lettering should be removed from the artwork")
	_expect(not bool(manifest.get("runtime_banner_layer", true)), "runtime banner compositing must remain disabled")
	_expect(manifest.get("mood_reference", "") == "docs/art_candidates/main_menu_ink_plate/references/hwangyeokjeon_ink_cloud_user_source_2048.jpg", "manifest must point to the user's ink painting")
	_expect(manifest.get("mood_reference_sha256", "") == "F336DD800C3AE007BD731BE3E7A41FC8DCC2E228B44E6BCBD52045F59D87B603", "user painting identity must remain pinned")
	_expect(manifest.get("environment_layers", []) == ["hanji_paper_fibers", "distant_ink_mountains", "lower_ink_mist", "authored_auspicious_ink_cloud"], "manifest must describe the approved ink plate, not the retired gate")
	_expect(manifest.has("gold_frame"), "R7 manifest should record the baked gold frame contract")
	_expect(manifest.get("title", "") == "환격전", "manifest should seal the approved Hangul title")
	_expect(manifest.get("title_seal", "") == "幻擊戰", "manifest should seal the adjacent Chinese title seal")
	_expect(not manifest.has("left_banner") and not manifest.has("right_banner"), "removed banner copy should not remain in the production manifest")
	var banner_integration: Dictionary = manifest.get("banner_surface_integration", {})
	_expect(banner_integration.get("method", "") == "approved_hanji_ink_composite", "retired banner regions now follow the approved ink composition")
	_expect(not bool(banner_integration.get("lettering", true)) and not bool(banner_integration.get("stamp", true)), "blank banners should contain neither lettering nor stamps")
	var moving_fog: Array = manifest.get("moving_fog_layers", [])
	_expect(moving_fog.size() == 3, "manifest should register left, right, and lower moving fog layers")
	var outputs: Dictionary = manifest.get("outputs", {})
	_expect(not outputs.has("banner_layer"), "production outputs must not advertise a detached banner layer")
	var baker_source := FileAccess.get_file_as_string(BAKER_PATH)
	for required_copy in ["환격전", "幻擊戰"]:
		_expect(baker_source.find(required_copy) >= 0, "deterministic baker should retain exact copy: %s" % required_copy)
	_expect(baker_source.find("귀문봉인") < 0 and baker_source.find("벽사진경") < 0, "retired banner copy should be absent from the production baker")


func _compose_approved_ink_plate() -> Image:
	var paper := _load_image(PAPER_SOURCE_PATH)
	var distant := _load_image(DISTANT_INK_SOURCE_PATH)
	var cloud := _load_image(CLOUD_SOURCE_PATH)
	if paper == null or distant == null or cloud == null:
		return null
	_expect(paper.get_size() == EXPECTED_SIZE and distant.get_size() == EXPECTED_SIZE, "approved layers must be native 1920x1080")
	_expect(cloud.get_used_rect() == CLOUD_SOURCE_RECT, "authored cloud alpha bbox must remain exact")
	paper.convert(Image.FORMAT_RGBA8)
	distant.convert(Image.FORMAT_RGBA8)
	paper.blend_rect(distant, Rect2i(Vector2i.ZERO, EXPECTED_SIZE), Vector2i.ZERO)
	var fitted := cloud.get_region(CLOUD_SOURCE_RECT)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	var placement: Array = manifest["ink_cloud"]["target_rect"]
	var target := Rect2i(placement[0], placement[1], placement[2], placement[3])
	fitted.resize(target.size.x, target.size.y, Image.INTERPOLATE_LANCZOS)
	paper.blend_rect(fitted, Rect2i(Vector2i.ZERO, target.size), target.position)
	return paper


func _load_image(path: String) -> Image:
	var image := Image.new()
	if image.load(ProjectSettings.globalize_path(path)) != OK:
		return null
	return image


func _color_delta(a: Color, b: Color) -> float:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b))


func _mean_sample_delta(a: Image, b: Image, rect: Rect2i, step: int) -> float:
	var total := 0.0
	var count := 0
	for y in range(rect.position.y, rect.end.y, step):
		for x in range(rect.position.x, rect.end.x, step):
			total += _color_delta(a.get_pixel(x, y), b.get_pixel(x, y))
			count += 1
	return total / maxf(float(count), 1.0)


func _count_alpha_pixels(image: Image, threshold: float) -> int:
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a >= threshold:
				count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
