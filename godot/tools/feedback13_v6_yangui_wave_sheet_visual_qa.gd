extends SceneTree

const YanguiFixture := preload(
	"res://tests/support/feedback13_yangui_wave_sheet_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback13_v6"
const CAPTURE_SPECS := [
	{
		"name": "01_approved_golden_wave_static_lod",
		"max_fps": 48,
		"lod": "fps_cap",
		"advance": 0.0,
	},
	{
		"name": "02_approved_golden_wave_high_refresh",
		"max_fps": 144,
		"lod": "high_refresh",
		"advance": 0.85,
	},
]

var _failures: Array[String] = []


class CaptureHarness:
	extends Node2D

	var fixture: Object = null
	var draw_effect_enabled := true
	var ball_active := false
	var ball_visual_type := ""

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("08111f"), true)
		_draw_field_guides()
		if draw_effect_enabled:
			fixture.draw_production(self)

	func _draw_field_guides() -> void:
		draw_rect(Rect2(8.0, 8.0, 744.0, 734.0), Color("9b7135"), false, 2.0)
		draw_rect(Rect2(302.5, 690.0, 155.0, 50.0), Color("47301f"), true)
		draw_rect(Rect2(307.5, 695.0, 145.0, 40.0), Color("d7b65b"), false, 3.0)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("Feedback13 V6 visual QA requires a Vulkan window")
		_finish(null, null, 0)
		return
	var old_max_fps := int(Engine.max_fps)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var fixture := YanguiFixture.new()
	fixture.build(true)
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	get_root().add_child(viewport)
	var canvas := CaptureHarness.new()
	canvas.fixture = fixture
	viewport.add_child(canvas)
	var captures := 0
	for spec in CAPTURE_SPECS:
		var advance_sec := float(spec.get("advance", 0.0))
		if advance_sec > 0.0:
			fixture.advance_production_controller(advance_sec)
		Engine.max_fps = int(spec.get("max_fps", 0))
		var before: Dictionary = fixture.get_direction_snapshot()
		var baseline := await _capture(viewport, canvas, false)
		var image := await _capture(viewport, canvas, true)
		var after: Dictionary = fixture.get_direction_snapshot()
		var status: Dictionary = fixture.get_pipeline_status()
		if before != after:
			_fail("production renderer mutated B7-owned direction state: " + str(spec["name"]))
		if str(status.get("lod_reason", "")) != str(spec.get("lod", "")):
			_fail("capture did not traverse forced LOD route: " + str(spec["name"]))
		if not status.get("draw_routes", []).has("approved_right_facing_bitmap"):
			_fail("approved golden qi bitmap was not drawn: " + str(spec["name"]))
		if not bool(status.get("approved_bitmap_promoted", false)):
			_fail("approved golden qi bitmap was not reported as promoted: " + str(spec["name"]))
		if (
			status.get("sheet_size", Vector2.ZERO) != Vector2(2364.0, 788.0)
			or status.get("source_rect", Rect2())
			!= Rect2(0.0, 0.0, 2364.0, 788.0)
			or str(status.get("placement", ""))
			!= "aspect_fit_full_3_to_1_source_no_nonuniform_stretch"
		):
			_fail("approved bitmap geometry drifted: " + str(spec["name"]))
		if not (
			status.get("sheet_mirror_by_side", {}).get("left", false)
			and not status.get("sheet_mirror_by_side", {}).get("right", true)
		):
			_fail("approved right-facing source was not mirrored only on the left")
		var delta := _pixel_delta(baseline, image)
		if delta < 0.001:
			_fail("Yangui wave pixel delta was too small: " + str(spec["name"]))
		var save_path := OUTPUT_DIR + "/" + str(spec["name"]) + ".png"
		if image == null or image.is_empty() or image.save_png(save_path) != OK:
			_fail("failed to save V6 capture: " + save_path)
		else:
			captures += 1
			print("feedback13_v6_pixel_delta: name=%s delta=%.6f" % [spec["name"], delta])
			print("feedback13_v6_capture: %s lod=%s" % [
				ProjectSettings.globalize_path(save_path),
				status.get("lod_reason", ""),
			])

	var route_status: Dictionary = fixture.get_production_route_status()
	if (
		int(route_status.get("battle_scene_draw_count", 0)) < 2
		or int(route_status.get("scene_context_build_count", 0)) < 2
		or int(route_status.get("actor_context_build_count", 0)) < 2
		or not route_status.get("mythic_field_draw_routes", []).has(
			"approved_right_facing_bitmap"
		)
	):
		_fail("visual QA did not traverse the top-level production drawer route")
	_finish(fixture, viewport, captures, old_max_fps)


func _capture(
	viewport: SubViewport,
	canvas: CaptureHarness,
	draw_enabled: bool
) -> Image:
	canvas.draw_effect_enabled = draw_enabled
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


func _pixel_delta(baseline: Image, image: Image) -> float:
	if (
		baseline == null
		or baseline.is_empty()
		or image == null
		or image.is_empty()
		or baseline.get_size() != image.get_size()
	):
		return 0.0
	var sum := 0.0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var before := baseline.get_pixel(x, y)
			var after := image.get_pixel(x, y)
			sum += (
				absf(after.r - before.r)
				+ absf(after.g - before.g)
				+ absf(after.b - before.b)
			) / 3.0
	return sum / float(image.get_width() * image.get_height())


func _finish(
	fixture: Object,
	viewport: SubViewport,
	captures: int,
	old_max_fps: int = 0
) -> void:
	if fixture != null:
		fixture.cleanup()
	if viewport != null:
		viewport.queue_free()
	Engine.max_fps = old_max_fps
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		push_error("feedback13_v6_yangui_wave_sheet_visual_qa: failed")
		quit(1)
		return
	print("feedback13_v6_yangui_wave_sheet_visual_qa: captures=%d" % captures)
	print("feedback13_v6_yangui_wave_sheet_visual_qa: production_drawer=true production_controller=true")
	print("feedback13_v6_yangui_wave_sheet_visual_qa: source_facing=right left_mirror=true")
	print("feedback13_v6_yangui_wave_sheet_visual_qa: geometry=2364x788 draw=320x106.667 aspect_fit=true")
	print("feedback13_v6_yangui_wave_sheet_visual_qa: static_hud_captures=1 high_refresh_captures=1")
	print("feedback13_v6_yangui_wave_sheet_visual_qa: approved_bitmap_promoted=true")
	print("feedback13_v6_yangui_wave_sheet_visual_qa: ok")
	quit(0)


func _fail(message: String) -> void:
	_failures.append(message)
