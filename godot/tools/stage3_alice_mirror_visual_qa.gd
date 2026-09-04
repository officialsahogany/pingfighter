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
const CC_LEGACY_TRANSFORM_NAME := "05_cc_legacy_center_transform_reference"
const CC_FIELD_GAIN_MIN := 0.012
const CC_LETTERBOX_TOLERANCE := 0.004
const CC_LETTERBOX_LEAK_MIN := 0.004
const PADDLE_SEARCH_TOP_RATIO := 0.55
const PADDLE_LIFT_MAX := 0.22
const PADDLE_MIN_SAMPLES := 1500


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
	# 피드백22 CC 픽셀 층위 역방향 RED. 이전 세대 좌표(캔버스 한가운데·무배율·
	# 클립 없음)를 강제하면 (a) 플레이필드 내부의 절차 발광이 빠지고 (b) 왼쪽
	# 레터박스로 장이 새어나간다. 두 가지가 동시에 관측되어야 CC 좌표/발광 씰이
	# 공허 GREEN 이 아니다.
	fixture.set_force_legacy_center_transform_for_tests(true)
	canvas.context = fixture.build_active_context(1.50, layout)
	canvas.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	var legacy_image: Image = viewport.get_texture().get_image()
	var legacy_path := output_dir.path_join("%s.png" % CC_LEGACY_TRANSFORM_NAME)
	if (
		legacy_image == null
		or legacy_image.is_empty()
		or legacy_image.save_png(legacy_path) != OK
	):
		_fail("Alice mirror CC legacy-transform capture failed: %s" % legacy_path)
		return
	images[CC_LEGACY_TRANSFORM_NAME] = legacy_image
	print("[Stage3AliceMirrorVisualQA] evidence=%s" % legacy_path)
	fixture.set_force_legacy_center_transform_for_tests(false)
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
	# 미러 플립 씰. 이전 세대는 패들을 a8e6ff 절대색 +-0.04 로 찾았는데, 그건
	# "경화수월 이펙트가 실제로 보이면 통과할 수 없는" 프로브였다(가산 발광이
	# 패들 픽셀을 들어올려 매칭 0건). 가산광은 채널을 올리기만 하므로 하한은
	# 좁게, 상한만 열어두고 패들이 사는 아래쪽 띠로 검색을 한정한다.
	var paddle_color := Color("a8e6ff")
	var off_paddle := _paddle_centroid_x(images["off_before"], paddle_color)
	var active_paddle := _paddle_centroid_x(images["02_sustain"], paddle_color)
	print(
		"feedback22_cc_mirror_flip: off_x=%.1f off_px=%d active_x=%.1f active_px=%d"
		% [
			float(off_paddle.get("x", -1.0)),
			int(off_paddle.get("samples", 0)),
			float(active_paddle.get("x", -1.0)),
			int(active_paddle.get("samples", 0)),
		]
	)
	if (
		int(off_paddle.get("samples", 0)) < PADDLE_MIN_SAMPLES
		or int(active_paddle.get("samples", 0)) < PADDLE_MIN_SAMPLES
	):
		_fail("mirror-flip probe did not find the player paddle in both frames")
		return
	if (
		float(off_paddle.get("x", 0.0)) >= VIEW_SIZE.x * 0.5
		or float(active_paddle.get("x", 0.0)) <= VIEW_SIZE.x * 0.5
	):
		_fail("BattleSceneDrawer did not mirror the asymmetric production playfield")
		return
	var render_scale := float(layout.get("render_scale", 1.0))
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var playfield_rect := Rect2(
		game_offset,
		Vector2(760.0, 750.0) * render_scale
	)
	var letterbox_rect := Rect2(
		Vector2.ZERO,
		Vector2(maxf(1.0, game_offset.x), float(VIEW_SIZE.y))
	)
	var playfield_clean := _region_luma(images["02_sustain"], playfield_rect)
	var playfield_legacy := _region_luma(images[CC_LEGACY_TRANSFORM_NAME], playfield_rect)
	var letterbox_off := _region_luma(images["off_before"], letterbox_rect)
	var letterbox_clean := _region_luma(images["02_sustain"], letterbox_rect)
	var letterbox_legacy := _region_luma(images[CC_LEGACY_TRANSFORM_NAME], letterbox_rect)
	print(
		"feedback22_cc_field_gain: playfield_clean=%.5f playfield_legacy=%.5f delta=%.5f"
		% [playfield_clean, playfield_legacy, playfield_clean - playfield_legacy]
	)
	print(
		"feedback22_cc_letterbox: off=%.5f clipped=%.5f legacy=%.5f"
		% [letterbox_off, letterbox_clean, letterbox_legacy]
	)
	if playfield_clean - playfield_legacy < CC_FIELD_GAIN_MIN:
		_fail("CC procedural field did not materially light the real playfield rect")
		return
	if absf(letterbox_clean - letterbox_off) > CC_LETTERBOX_TOLERANCE:
		_fail("CC playfield clip leaked the mirror field into the pillar letterbox")
		return
	if letterbox_legacy - letterbox_off < CC_LETTERBOX_LEAK_MIN:
		_fail("CC reverse leg did not reproduce the pre-fix letterbox leak")
		return
	# 프레임 비용: 절차 호스트가 붙은 값과 억제된 값을 같은 실행에서 잰다.
	# (다른 Godot 프로세스가 붙어 있을 수 있으므로 절대값이 아니라 같은 실행
	#  안의 상대 델타로 읽는다.)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	canvas.context = fixture.build_inactive_context(layout)
	var cost_inactive: float = await _measure_frame_ms(canvas)
	fixture.set_force_resource_fallback_for_tests(true)
	canvas.context = fixture.build_active_context(1.50, layout)
	var cost_without_host: float = await _measure_frame_ms(canvas)
	fixture.set_force_resource_fallback_for_tests(false)
	canvas.context = fixture.build_active_context(1.50, layout)
	var cost_with_host: float = await _measure_frame_ms(canvas)
	print(
		"feedback22_cc_frame_cost_ms: inactive=%.3f active_without_host=%.3f active_with_host=%.3f delta=%.3f"
		% [
			cost_inactive,
			cost_without_host,
			cost_with_host,
			cost_with_host - cost_without_host,
		]
	)
	print("stage3_alice_mirror_visual_qa: captures=9")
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


func _measure_frame_ms(canvas: MirrorCaptureCanvas) -> float:
	for _warm_index in range(24):
		canvas.queue_redraw()
		await process_frame
	var start_usec := Time.get_ticks_usec()
	var frame_count := 120
	for _frame_index in range(frame_count):
		canvas.queue_redraw()
		await process_frame
	return float(Time.get_ticks_usec() - start_usec) / (1000.0 * float(frame_count))


func _region_luma(image: Image, region: Rect2) -> float:
	var min_x := int(maxf(0.0, region.position.x))
	var min_y := int(maxf(0.0, region.position.y))
	var max_x := int(minf(float(VIEW_SIZE.x), region.position.x + region.size.x))
	var max_y := int(minf(float(VIEW_SIZE.y), region.position.y + region.size.y))
	var total := 0.0
	var samples := 0
	var y := min_y
	while y < max_y:
		var x := min_x
		while x < max_x:
			var color := image.get_pixel(x, y)
			total += color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722
			samples += 1
			x += 3
		y += 3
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


# 가산광에 견디는 패들 중심 x. 채널별 하한은 -0.05(어두워지면 패들이 아니다),
# 상한은 +PADDLE_LIFT_MAX(가산광은 올리기만 한다). 흰 글레어(전 채널 1.0)는
# 빨강 상한에서 걸러진다. 검색은 패들이 사는 아래쪽 띠로 한정한다.
func _paddle_centroid_x(image: Image, target: Color) -> Dictionary:
	var min_y := int(float(VIEW_SIZE.y) * PADDLE_SEARCH_TOP_RATIO)
	var total_x := 0.0
	var samples := 0
	for y in range(min_y, VIEW_SIZE.y):
		for x in range(VIEW_SIZE.x):
			var color := image.get_pixel(x, y)
			if (
				color.r < target.r - 0.05
				or color.g < target.g - 0.05
				or color.b < target.b - 0.05
				or color.r > target.r + PADDLE_LIFT_MAX
				or color.g > target.g + PADDLE_LIFT_MAX
			):
				continue
			total_x += float(x)
			samples += 1
	if samples <= 0:
		return {"x": -1.0, "samples": 0}
	return {"x": total_x / float(samples), "samples": samples}


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
