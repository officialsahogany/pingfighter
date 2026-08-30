extends SceneTree

const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const AliceMirrorFixture := preload(
	"res://tests/support/feedback13_alice_mirror_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const OUTPUT_DIR := "res://.godot/codex_captures/stage3_alice_mirror_al1"
const CAPTURE_SPECS := [
	{"name": "off_before", "mode": "inactive", "elapsed": 0.0},
	{"name": "00_activation_moment", "mode": "active", "elapsed": 0.03},
	{"name": "01_just_after", "mode": "active", "elapsed": 0.25},
	{"name": "02_sustain", "mode": "active", "elapsed": 1.50, "max_fps": 48},
	{"name": "02_sustain_high_refresh", "mode": "active", "elapsed": 1.50, "max_fps": 144},
	{"name": "03_pre_release", "mode": "active", "elapsed": 2.97},
	{"name": "off_after_expiry", "mode": "active", "elapsed": 3.05},
]


class AliceQaPlayfieldRenderer:
	extends RefCounted

	func prewarm_assets_step() -> bool:
		return true

	func draw(
		canvas: CanvasItem,
		_context: Dictionary,
		_shake_offset: Vector2 = Vector2.ZERO,
		_perf_logger: Object = null
	) -> void:
		canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(760.0, 750.0)), Color("182335"), true)
		canvas.draw_rect(Rect2(36.0, 158.0, 74.0, 118.0), Color("d75d70"), true)
		canvas.draw_circle(Vector2(610.0, 570.0), 42.0, Color("5b8fd8"))
		canvas.draw_rect(Rect2(118.0, 638.0, 230.0, 20.0), Color("28445e"), true)

	func reset() -> void:
		pass


class AliceQaPlayerRenderer:
	extends RefCounted

	func prewarm_assets_step() -> bool:
		return true

	func draw(
		canvas: CanvasItem,
		context: Dictionary,
		shake_offset: Vector2 = Vector2.ZERO,
		_perf_logger: Object = null
	) -> void:
		var pos: Vector2 = context.get("player_pos", Vector2(96.0, 580.0))
		var size: Vector2 = context.get("player_paddle_size", Vector2(155.0, 50.0))
		canvas.draw_rect(Rect2(pos + shake_offset, size), Color("a8e6ff"), true)


class AliceQaBossRenderer:
	extends RefCounted

	func prewarm_assets_step() -> bool:
		return true

	func draw(
		canvas: CanvasItem,
		context: Dictionary,
		shake_offset: Vector2 = Vector2.ZERO,
		_perf_logger: Object = null
	) -> void:
		var pos: Vector2 = context.get("boss_draw_pos", Vector2(330.0, 25.0))
		canvas.draw_circle(pos + Vector2(50.0, 42.0) + shake_offset, 34.0, Color("f4d7ef"))
		canvas.draw_rect(
			Rect2(pos + Vector2(18.0, 66.0) + shake_offset, Vector2(64.0, 66.0)),
			Color("b86aa8"),
			true
		)


class MirrorCaptureCanvas:
	extends Node2D

	var fixture: Object = null
	var context: Dictionary = {}
	var ball_active := true

	func _draw() -> void:
		fixture.draw_production(self, context, Vector2(VIEW_SIZE))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("stage3_alice_mirror_visual_qa requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("stage3_alice_mirror_visual_qa requires a Vulkan rendering device")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create Alice mirror visual QA output directory")
		return
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE),
		760.0,
		750.0
	)
	var fixture := AliceMirrorFixture.new()
	fixture.build(
		AliceQaPlayfieldRenderer.new(),
		AliceQaPlayerRenderer.new(),
		AliceQaBossRenderer.new()
	)
	var bitmap_status: Dictionary = fixture.get_fx_status()
	if (
		not bool(bitmap_status.get("approved_identity_textures_promoted", false))
		or int(bitmap_status.get("identity_bitmap_piece_count", 0)) != 3
		or str(bitmap_status.get("texture_piece_source", "")) != "approved_imagegen_v1"
		or str(bitmap_status.get("shader_load_route", "")) != "dynamic_resource"
		or str(bitmap_status.get("identity_bitmap_runtime_role", ""))
		!= "resource_load_failure_fallback"
	):
		_fail("Alice 3-piece bitmap fallback did not prewarm through the production owner")
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := MirrorCaptureCanvas.new()
	canvas.fixture = fixture
	viewport.add_child(canvas)
	var images: Dictionary = {}
	var old_max_fps := int(Engine.max_fps)
	for spec_value in CAPTURE_SPECS:
		var spec: Dictionary = spec_value
		Engine.max_fps = int(spec.get("max_fps", 0))
		if str(spec.get("mode", "active")) == "inactive":
			canvas.context = fixture.build_inactive_context(layout)
		else:
			canvas.context = fixture.build_active_context(
				float(spec.get("elapsed", 0.0)),
				layout
			)
		var judgment_before: Dictionary = fixture.get_judgment_snapshot()
		canvas.queue_redraw()
		for _frame_index in range(4):
			await process_frame
		if fixture.get_judgment_snapshot() != judgment_before:
			_fail("production draw mutated Alice judgment state")
			return
		var name := str(spec.get("name", "capture"))
		var status: Dictionary = fixture.get_fx_status()
		var frame_layers: Dictionary = status.get("frame_layer_invocations", {})
		if bool(canvas.context.get("stage3_alice_mirror_active", false)) and (
			str(status.get("background_render_route", ""))
			!= "modular_shader_particles_primary"
			or int(frame_layers.get("legacy_identity_bitmap", -1)) != 0
			or int(frame_layers.get("legacy_procedural", -1)) != 0
		):
			_fail("healthy Alice capture invoked a legacy identity layer: %s" % name)
			return
		if name == "02_sustain" and str(status.get("lod_reason", "")) != "fps_cap":
			_fail("48 FPS capture did not traverse the FPS-cap LOD route")
			return
		if name == "02_sustain_high_refresh" and str(status.get("lod_reason", "")) != "high_refresh":
			_fail("144 FPS capture did not traverse the high-refresh LOD route")
			return
		var image := viewport.get_texture().get_image()
		var output_path := output_dir.path_join("%s.png" % name)
		if image == null or image.is_empty() or image.save_png(output_path) != OK:
			_fail("Alice mirror visual QA capture failed: %s" % output_path)
			return
		images[name] = image
		print("[Stage3AliceMirrorVisualQA] evidence=%s" % output_path)
	fixture.set_force_legacy_overlap_for_tests(true)
	Engine.max_fps = 48
	canvas.context = fixture.build_active_context(1.50, layout)
	var overlap_judgment_before: Dictionary = fixture.get_judgment_snapshot()
	canvas.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	var overlap_status: Dictionary = fixture.get_fx_status()
	var overlap_layers: Dictionary = overlap_status.get("frame_layer_invocations", {})
	if (
		str(overlap_status.get("background_render_route", ""))
		!= "pre_fix_modular_plus_identity_bitmap_for_tests"
		or int(overlap_layers.get("legacy_identity_bitmap", 0)) != 1
		or int(overlap_layers.get("legacy_procedural", -1)) != 0
		or not bool(overlap_status.get("active", false))
		or not bool(overlap_status.get("visible", false))
		or not bool(overlap_status.get("modular_route_ready", false))
		or not bool(overlap_status.get("force_legacy_identity_overlap_for_tests", false))
		or fixture.get_judgment_snapshot() != overlap_judgment_before
	):
		_fail("feedback14 H2 pre-fix overlap route seal failed")
		return
	var overlap_name := "04_pre_fix_identity_overlap_reference"
	var overlap_image: Image = viewport.get_texture().get_image()
	var overlap_path := output_dir.path_join("%s.png" % overlap_name)
	if (
		overlap_image == null
		or overlap_image.is_empty()
		or overlap_image.save_png(overlap_path) != OK
	):
		_fail("Alice mirror pre-fix overlap capture failed: %s" % overlap_path)
		return
	images[overlap_name] = overlap_image
	print("[Stage3AliceMirrorVisualQA] evidence=%s" % overlap_path)
	fixture.set_force_legacy_overlap_for_tests(false)
	Engine.max_fps = old_max_fps
	var route_status: Dictionary = fixture.get_production_route_status()
	if (
		int(route_status.get("battle_scene_draw_count", 0)) < CAPTURE_SPECS.size() + 1
		or int(route_status.get("scene_context_build_count", 0)) < CAPTURE_SPECS.size() + 1
		or int(route_status.get("actor_context_build_count", 0)) < CAPTURE_SPECS.size() + 1
		or int(route_status.get("stage_router_actor_lookup_count", 0)) < CAPTURE_SPECS.size() + 1
	):
		_fail("UI-004 production drawer route counters were not traversed")
		return
	var clean_active_delta := _image_difference(images["off_before"], images["02_sustain"])
	print("stage3_alice_mirror_pixel_delta: off_vs_clean=%.6f" % clean_active_delta)
	if clean_active_delta < 0.07:
		_fail("active mirror background/overlay did not materially replace the off frame")
		return
	var overlap_route_delta := _image_difference(
		images["02_sustain"],
		images["04_pre_fix_identity_overlap_reference"]
	)
	print("feedback14_h2_pixel_delta: clean_vs_pre_fix_overlap=%.6f" % overlap_route_delta)
	if overlap_route_delta < 0.001:
		_fail("pre-fix bitmap overlap was not distinguishable from the clean modular route")
		return
	if _image_difference(images["off_before"], images["off_after_expiry"]) > 0.004:
		_fail("Alice mirror background or overlay remained after expiry")
		return
	var sustain_luma := _average_luma(images["02_sustain"])
	var activation_luma := _average_luma(images["00_activation_moment"])
	var just_after_luma := _average_luma(images["01_just_after"])
	var pre_release_luma := _average_luma(images["03_pre_release"])
	if activation_luma <= just_after_luma + 0.04 or just_after_luma <= sustain_luma + 0.04:
		_fail("public mirror phase did not produce a monotonic white/cyan entry fade")
		return
	if pre_release_luma <= sustain_luma + 0.04:
		_fail("public mirror phase did not produce the expected release cover")
		return
	if absf(pre_release_luma - activation_luma) > 0.08:
		_fail("equal-ratio public entry and release snapshots must have equivalent cover")
		return
	var paddle_color := Color("a8e6ff")
	var off_paddle_x := _color_centroid_x(images["off_before"], paddle_color)
	var active_paddle_x := _color_centroid_x(images["02_sustain"], paddle_color)
	if off_paddle_x >= VIEW_SIZE.x * 0.5 or active_paddle_x <= VIEW_SIZE.x * 0.5:
		_fail("BattleSceneDrawer did not mirror the asymmetric production playfield")
		return
	print("stage3_alice_mirror_visual_qa: captures=8")
	print("stage3_alice_mirror_visual_qa: fallback_bitmap_prewarmed=true pieces=3")
	print("feedback14_h2_alice_visual_qa: healthy_legacy_calls=0 pre_fix_overlap_calls=1")
	print("feedback14_h2_alice_visual_qa: pre_fix_overlap_modular_host_visible=true")
	print("stage3_alice_mirror_visual_qa: production_controller=true production_drawer=true")
	print("stage3_alice_mirror_visual_qa: static_hud_capture=02_sustain high_refresh_capture=02_sustain_high_refresh")
	print("stage3_alice_mirror_visual_qa: ok")
	quit(0)


func _image_difference(a: Image, b: Image) -> float:
	var total := 0.0
	var samples := 0
	for y in range(0, VIEW_SIZE.y, 5):
		for x in range(0, VIEW_SIZE.x, 5):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			total += absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			samples += 3
	return total / maxf(1.0, float(samples))


func _average_luma(image: Image) -> float:
	var total := 0.0
	var samples := 0
	for y in range(0, VIEW_SIZE.y, 4):
		for x in range(0, VIEW_SIZE.x, 4):
			var color := image.get_pixel(x, y)
			total += color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722
			samples += 1
	return total / maxf(1.0, float(samples))


func _color_centroid_x(image: Image, target: Color) -> float:
	var total_x := 0.0
	var samples := 0
	for y in range(VIEW_SIZE.y):
		for x in range(VIEW_SIZE.x):
			var color := image.get_pixel(x, y)
			if (
				absf(color.r - target.r) <= 0.04
				and absf(color.g - target.g) <= 0.04
				and absf(color.b - target.b) <= 0.04
			):
				total_x += float(x)
				samples += 1
	if samples <= 0:
		return -1.0
	return total_x / float(samples)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
