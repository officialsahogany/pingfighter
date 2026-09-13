extends SceneTree

const YanguiFixture := preload(
	"res://tests/support/feedback13_yangui_wave_sheet_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const EXPECTED_SHEET_PATH := (
	"res://assets/sprites/effects/yangui_hoechun_wave_right_facing_imagegen_v1.png"
)
const EXPECTED_MANIFEST_PATH := (
	"res://assets/sprites/effects/"
	+ "yangui_hoechun_wave_right_facing_imagegen_v1_manifest.json"
)
const EXPECTED_SHEET_SIZE := Vector2i(2364, 788)
const EXPECTED_SHEET_SHA256 := (
	"E02C68E4919B49ABBB329AB21BF05209D89284D84C87D5CDD6A6F71F0D873DB0"
)
const EXPECTED_SOURCE_RECT := Rect2(0.0, 0.0, 2364.0, 788.0)
const EXPECTED_ALPHA_CONTENT_RECT := Rect2(183.0, 129.0, 1996.0, 534.0)
const EXPECTED_FRONT_ANCHOR_UV := Vector2(2179.0 / 2364.0, 0.5)

var _failures: Array[String] = []


class DrawHarness:
	extends Node2D

	var fixture: Object = null
	var ball_active := false
	var ball_visual_type := ""

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("08111f"), true)
		fixture.draw_production(self)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	var fixture := YanguiFixture.new()
	fixture.build(true)
	var controller_status: Dictionary = fixture.get_controller_status()
	_expect(
		int(controller_status.get("controller_calls", 0)) > 0
		and int(controller_status.get("pending_activations", -1)) == 0
		and is_equal_approx(float(controller_status.get("gauge", 0.0)), 70.0)
		and int(controller_status.get("wave_count", 0)) == 1
		and bool(controller_status.get("visible", false)),
		"production perk signal and MythicItemRuntime.update must activate one Yangui pair"
	)
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	get_root().add_child(viewport)
	var canvas := DrawHarness.new()
	canvas.fixture = fixture
	viewport.add_child(canvas)
	var source_image := Image.new()
	_expect(
		source_image.load(EXPECTED_SHEET_PATH) == OK
		and source_image.get_size() == EXPECTED_SHEET_SIZE
		and source_image.get_format() == Image.FORMAT_RGBA8
		and FileAccess.get_sha256(EXPECTED_SHEET_PATH).to_upper()
		== EXPECTED_SHEET_SHA256,
		"approved V6-B source must retain canonical RGBA dimensions and SHA-256"
	)

	var direction_before: Dictionary = fixture.get_direction_snapshot()
	Engine.max_fps = 48
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var status: Dictionary = fixture.get_pipeline_status()
	var bitmap_reverse := (
		OS.get_environment("FEEDBACK13_V6_BITMAP_ROUTE_REVERSE") == "1"
	)
	if bitmap_reverse:
		_expect(
			status.get("draw_routes", []).has(
				"filled_procedural_resource_load_fallback"
			)
			and not bool(status.get("approved_bitmap_promoted", true))
			and str(status.get("fallback", ""))
			== "filled_procedural_resource_load_fallback",
			"bitmap-route reversal must traverse only the resource-load fallback"
		)
	_expect(
		status.get("draw_routes", []).has("approved_right_facing_bitmap")
		and status.get("sheet_mirror_by_side", {}).get("left", false)
		and not status.get("sheet_mirror_by_side", {}).get("right", true),
		"production drawer must use the approved right-facing bitmap and mirror only left"
	)
	var origin_guards: Dictionary = status.get("origin_guard_by_side", {})
	var left_guard: Dictionary = origin_guards.get("left", {})
	var right_guard: Dictionary = origin_guards.get("right", {})
	_expect(
		bool(left_guard.get("preserved", false))
		and bool(right_guard.get("preserved", false))
		and float(left_guard.get("inner_x", INF))
			<= float(left_guard.get("origin_x", -INF)) + 0.001
		and float(right_guard.get("inner_x", -INF))
			>= float(right_guard.get("origin_x", INF)) - 0.001,
		"each bitmap body must remain on its own side of the emission origin"
	)
	# A negative-width rect flips in place (FLIP_H + abs width, no position
	# shift), so the mirrored left body must be proven to extend outward from
	# the origin: its outer edge sits at or beyond the authoritative front.
	_expect(
		float(left_guard.get("outer_x", INF))
			<= float(left_guard.get("front_x", -INF)) + 0.001
		and float(right_guard.get("outer_x", -INF))
			>= float(right_guard.get("front_x", INF)) - 0.001
		and float(left_guard.get("front_x", INF))
			< float(left_guard.get("origin_x", -INF))
		and float(right_guard.get("front_x", -INF))
			> float(right_guard.get("origin_x", INF)),
		"each bitmap body must extend outward from its origin past its own front"
	)
	# 발사 단면 (사용자 지적 2026-09-13): 원점 크롭이 알파 몸통 안에 떨어지는
	# 0.5초 픽스처에서 양쪽 꼬리는 페더링되어 안쪽 모서리 알파가 0 이어야 한다.
	var feathers: Dictionary = status.get("tail_feather_by_side", {})
	var left_feather: Dictionary = feathers.get("left", {})
	var right_feather: Dictionary = feathers.get("right", {})
	_expect(
		str(status.get("draw_primitive", "")) == "two_textured_quads_feather_plus_solid"
		and bool(left_feather.get("cropped_in_body", false))
		and bool(right_feather.get("cropped_in_body", false))
		and float(left_feather.get("feather_length", 0.0)) > 20.0
		and float(right_feather.get("feather_length", 0.0)) > 20.0
		and float(left_feather.get("inner_edge_alpha", 1.0)) <= 0.001
		and float(right_feather.get("inner_edge_alpha", 1.0)) <= 0.001,
		"a body cropped at the emission origin must feather its tail to alpha zero instead of showing a cut face"
	)
	_expect(
		bool(status.get("prewarm_attempted", false))
		and bool(status.get("approved_sheet_enabled", false))
		and bool(status.get("approved_bitmap_promoted", false))
		and bool(status.get("sheet_ready", false))
		and status.get("sheet_size", Vector2.ZERO) == Vector2(EXPECTED_SHEET_SIZE)
		and status.get("sheet_grid", Vector2i.ZERO) == Vector2i(1, 1)
		and int(status.get("sheet_frame_count", 0)) == 1
		and str(status.get("fallback", "x")) == "none",
		"MythicItemRuntime prewarm must promote the approved single-frame bitmap"
	)
	var front_anchor_value: Variant = status.get("front_anchor_uv", Vector2.ZERO)
	var front_anchor_uv := Vector2.ZERO
	if front_anchor_value is Vector2:
		front_anchor_uv = front_anchor_value as Vector2
	_expect(
		str(status.get("approved_sheet_path", "")) == EXPECTED_SHEET_PATH
		and str(status.get("approved_manifest_path", "")) == EXPECTED_MANIFEST_PATH
		and status.get("approved_sheet_size", Vector2i.ZERO) == EXPECTED_SHEET_SIZE
		and status.get("source_rect", Rect2()) == EXPECTED_SOURCE_RECT
		and status.get("alpha_content_rect", Rect2()) == EXPECTED_ALPHA_CONTENT_RECT
		and front_anchor_uv.is_equal_approx(EXPECTED_FRONT_ANCHOR_UV)
		and is_equal_approx(float(status.get("reference_half_height", 0.0)), 92.0)
		and is_equal_approx(float(status.get("reference_draw_length", 0.0)), 320.0)
		and str(status.get("placement", ""))
		== "aspect_fit_full_3_to_1_source_no_nonuniform_stretch"
		and str(status.get("origin_guard", ""))
		== "crop_back_extent_at_emission_origin"
		and str(status.get("source_facing", "")) == "right"
		and bool(status.get("left_side_mirrored", false))
		and str(status.get("load_route", ""))
		== "ProjectResourceLoader.load_imported_texture",
		"renderer must seal path, full-aspect geometry, facing, mirror, and load owner"
	)
	_expect(
		_verify_imported_texture_contract(EXPECTED_SHEET_PATH),
		"approved V6-B bitmap must have a materialized alpha-safe VRAM import"
	)
	_expect(
		_verify_manifest_contract(status),
		"V6-B manifest must seal alpha, geometry, prewarm, blend, fallback, and import"
	)
	var route_status: Dictionary = fixture.get_production_route_status()
	_expect(
		int(route_status.get("battle_scene_draw_count", 0)) > 0
		and int(route_status.get("scene_context_build_count", 0)) > 0
		and int(route_status.get("actor_context_build_count", 0)) > 0
		and route_status.get("mythic_field_draw_routes", []).has(
			"approved_right_facing_bitmap"
		),
		"UI-004 must traverse BattleSceneDrawer -> playfield -> MythicItemRuntime"
	)
	_expect(
		str(status.get("lod_reason", "")) == "fps_cap",
		"48 FPS static-HUD route must keep the approved golden wave visible"
	)
	_expect(
		fixture.get_direction_snapshot() == direction_before,
		"renderer draw must not mutate B7-owned wave direction or gameplay state"
	)

	Engine.max_fps = 144
	canvas.queue_redraw()
	await process_frame
	await process_frame
	status = fixture.get_pipeline_status()
	_expect(
		str(status.get("lod_reason", "")) == "high_refresh"
		and status.get("draw_routes", []).has("approved_right_facing_bitmap")
		and status.get("sheet_mirror_by_side", {}).get("left", false)
		and not status.get("sheet_mirror_by_side", {}).get("right", true),
		"144 FPS LOD must preserve the approved bitmap and direction contract"
	)
	_expect(
		fixture.get_direction_snapshot() == direction_before,
		"high-refresh bitmap rendering must not rewrite production direction state"
	)

	viewport.queue_free()
	fixture.cleanup()
	Engine.max_fps = old_max_fps
	await process_frame
	if _failures.is_empty():
		print("feedback13_v6_yangui_bitmap_seal: size=2364x788 grid=1x1 facing=right left_mirror=true")
		print("feedback13_v6_yangui_wave_sheet_boundary_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_imported_texture_contract(source_path: String) -> bool:
	var import_config := ConfigFile.new()
	if import_config.load("%s.import" % source_path) != OK:
		return false
	if str(import_config.get_value("remap", "importer", "")) != "texture":
		return false
	if str(import_config.get_value("remap", "type", "")) != "CompressedTexture2D":
		return false
	if str(import_config.get_value("deps", "source_file", "")) != source_path:
		return false
	if int(import_config.get_value("params", "compress/mode", -1)) != 2:
		return false
	if not bool(import_config.get_value("params", "compress/high_quality", false)):
		return false
	if not bool(import_config.get_value("params", "process/fix_alpha_border", false)):
		return false
	if bool(import_config.get_value("params", "mipmaps/generate", true)):
		return false
	if int(import_config.get_value("params", "process/size_limit", -1)) != 0:
		return false
	var destinations_value: Variant = import_config.get_value("deps", "dest_files", [])
	if not (destinations_value is Array) or (destinations_value as Array).is_empty():
		return false
	var destinations := destinations_value as Array
	var destination_paths: Array[String] = []
	for destination_value: Variant in destinations:
		var destination := str(destination_value)
		if (
			destination.is_empty()
			or not destination.ends_with(".ctex")
			or not FileAccess.file_exists(destination)
		):
			return false
		destination_paths.append(destination)
	var remap_paths: Array[String] = []
	for key_value: Variant in import_config.get_section_keys("remap"):
		var key := str(key_value)
		if key == "path" or key.begins_with("path."):
			var remap_path := str(import_config.get_value("remap", key, ""))
			if not remap_path.is_empty():
				remap_paths.append(remap_path)
	if remap_paths.is_empty():
		return false
	for remap_path in remap_paths:
		if remap_path not in destination_paths or not FileAccess.file_exists(remap_path):
			return false
	return true


func _verify_manifest_contract(status: Dictionary) -> bool:
	if not FileAccess.file_exists(EXPECTED_MANIFEST_PATH):
		return false
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(EXPECTED_MANIFEST_PATH)
	)
	if not (parsed is Dictionary):
		return false
	var manifest := parsed as Dictionary
	var alpha_value: Variant = manifest.get("alpha_contract", {})
	var geometry_value: Variant = manifest.get("geometry", {})
	var runtime_value: Variant = manifest.get("runtime_contract", {})
	var import_value: Variant = manifest.get("import_policy", {})
	if not (
		alpha_value is Dictionary
		and geometry_value is Dictionary
		and runtime_value is Dictionary
		and import_value is Dictionary
	):
		return false
	var alpha := alpha_value as Dictionary
	var geometry := geometry_value as Dictionary
	var runtime_contract := runtime_value as Dictionary
	var import_policy := import_value as Dictionary
	return (
		manifest.get("source_size", []) == [2364.0, 788.0]
		and str(manifest.get("sha256", "")) == EXPECTED_SHEET_SHA256
		and int(alpha.get("threshold", -1)) == 4
		and alpha.get("content_bbox", []) == [183.0, 129.0, 1996.0, 534.0]
		and int(alpha.get("content_pixel_count", -1)) == 591808
		and int(alpha.get("edge_alpha_pixels", -1)) == 0
		and int(geometry.get("cols", 0)) == 1
		and int(geometry.get("rows", 0)) == 1
		and int(geometry.get("frames", 0)) == 1
		and geometry.get("source_rect", []) == [0.0, 0.0, 2364.0, 788.0]
		and geometry.get("alpha_content_bbox", []) == [183.0, 129.0, 1996.0, 534.0]
		and str(geometry.get("source_facing", "")) == "right"
		and str(geometry.get("left_wave_transform", ""))
		== "horizontal_mirror_about_front_anchor"
		and geometry.get("front_anchor_uv", []) == [0.9217428088, 0.5]
		and is_equal_approx(float(geometry.get("reference_half_height", 0.0)), 92.0)
		and is_equal_approx(float(geometry.get("reference_draw_length", 0.0)), 320.0)
		and str(geometry.get("placement", ""))
		== "aspect_fit_full_3_to_1_source_no_nonuniform_stretch"
		and str(runtime_contract.get("prewarm_owner", "")).contains(
			"mythic_item_yangui_hoechun_field_renderer.gd"
		)
		and str(runtime_contract.get("production_entry", "")).begins_with(
			"BattleSceneDrawer"
		)
		and not str(runtime_contract.get("blend", "")).is_empty()
		and str(runtime_contract.get("fallback_source", "")).ends_with(
			"load_failure_only"
		)
		and int(import_policy.get("compress_mode", -1)) == 2
		and bool(import_policy.get("compress_high_quality", false))
		and bool(import_policy.get("fix_alpha_border", false))
		and not bool(import_policy.get("mipmaps_generate", true))
		and int(import_policy.get("size_limit", -1)) == 0
		and str(import_policy.get("load_route", ""))
		== "ProjectResourceLoader.load_imported_texture"
		and status.get("source_rect", Rect2()) == EXPECTED_SOURCE_RECT
		and status.get("alpha_content_rect", Rect2()) == EXPECTED_ALPHA_CONTENT_RECT
	)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
