extends SceneTree

const PillarOrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const PillarStatusOrbRenderer := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const Stage1PillarStatusOrbContextBuilder := preload(
	"res://scripts/hud/stage1_pillar_status_orb_context_builder.gd"
)
const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const GAME_OFFSET := Vector2(630.0, 248.0)
const GAME_SIZE := Vector2(760.0, 750.0)
const ORB_RADIUS := 55.0
const FRAME_WIDTH := 10.0
const PILLAR_COLOR := Color(0.035, 0.025, 0.055, 1.0)
const SAFE_SAMPLE_ANGLES := [0.0, 20.0, 70.0, 90.0, 110.0, 160.0, 180.0, 200.0, 250.0, 270.0, 290.0, 340.0]


class CaptureCanvas:
	extends Node2D

	var status_renderer: Object
	var orb_context: Dictionary = {}
	var orb_center := Vector2.ZERO

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.012, 0.015, 0.024, 1.0), true)
		draw_rect(Rect2(GAME_OFFSET, GAME_SIZE), Color(0.07, 0.09, 0.12, 1.0), true)
		draw_rect(
			Rect2(Vector2(GAME_OFFSET.x + GAME_SIZE.x, 0.0), Vector2(VIEW_SIZE.x - GAME_OFFSET.x - GAME_SIZE.x, VIEW_SIZE.y)),
			PILLAR_COLOR,
			true
		)
		draw_line(
			Vector2(GAME_OFFSET.x + GAME_SIZE.x, GAME_OFFSET.y),
			Vector2(GAME_OFFSET.x + GAME_SIZE.x, GAME_OFFSET.y + GAME_SIZE.y),
			Color(0.76, 0.61, 0.31, 0.9),
			3.0
		)
		status_renderer.draw_dash_orb(self, orb_center, ORB_RADIUS, 0.75, 1.0, orb_context)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("feedback15 N4 visual QA requires a windowed Vulkan renderer")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path(
		"res://.godot/codex_artifacts/feedback15_n4_boss_dash_orb"
	)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	DirAccess.make_dir_recursive_absolute(output_dir)

	var layout := Stage1PillarUiLayout.new()
	var live_layout: Dictionary = layout.build_layout(GAME_OFFSET, GAME_SIZE, {"height": 750.0})
	var orb_center: Vector2 = live_layout.get("boss_right_top_center", Vector2.ZERO)
	var orb_drawer := PillarOrbDrawer.new()
	var builder := Stage1PillarStatusOrbContextBuilder.new()
	var orb_context: Dictionary = builder.build_boss_dash_orb_context({
		"pillar_hud_static_lod": true,
		"boss_dash_snapshot": {
			"tokens": 1,
			"max_tokens": 2,
			"charge_progress": 1.0,
		},
	}, orb_drawer)
	var status_renderer := PillarStatusOrbRenderer.new()
	status_renderer.prewarm_caches([ORB_RADIUS])

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := CaptureCanvas.new()
	canvas.status_renderer = status_renderer
	canvas.orb_context = orb_context
	canvas.orb_center = orb_center
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var rendered: Image = viewport.get_texture().get_image()
	if rendered == null or rendered.is_empty():
		push_error("feedback15 N4 visual QA did not receive a rendered frame")
		quit(1)
		return
	var full_path := output_dir.path_join("feedback15_n4_boss_dash_orb_round_2020x1246.png")
	var closeup_path := output_dir.path_join("feedback15_n4_boss_dash_orb_round_closeup_180x180.png")
	if rendered.save_png(full_path) != OK:
		push_error("failed to save feedback15 N4 full capture")
		quit(1)
		return
	var crop_rect := Rect2i(Vector2i(orb_center) - Vector2i(90, 90), Vector2i(180, 180))
	var closeup := rendered.get_region(crop_rect)
	if closeup.save_png(closeup_path) != OK:
		push_error("failed to save feedback15 N4 close-up capture")
		quit(1)
		return
	var round_samples := _count_round_outer_band_samples(rendered, orb_center, orb_context)
	if round_samples < SAFE_SAMPLE_ANGLES.size() - 1:
		push_error(
			"boss glide orb outer band is not continuously circular: %d/%d samples"
			% [round_samples, SAFE_SAMPLE_ANGLES.size()]
		)
		quit(1)
		return
	print(
		"feedback15_n4_boss_dash_orb_visual_qa: round_band_samples=%d/%d center=%s"
		% [round_samples, SAFE_SAMPLE_ANGLES.size(), orb_center]
	)
	print("feedback15_n4_boss_dash_orb_visual_qa: capture=%s" % full_path)
	print("feedback15_n4_boss_dash_orb_visual_qa: closeup=%s" % closeup_path)
	print("feedback15_n4_boss_dash_orb_visual_qa: ok")
	quit(0)


func _count_round_outer_band_samples(image: Image, center: Vector2, context: Dictionary) -> int:
	var metal_dark := _get_context_color(context, "orb_metal_dark", Color(0.10, 0.06, 0.16, 1.0))
	var metal_mid := _get_context_color(context, "orb_metal_mid", Color(0.30, 0.20, 0.44, 1.0))
	var expected_band := Color(
		lerpf(metal_dark.r, metal_mid.r, 0.88),
		lerpf(metal_dark.g, metal_mid.g, 0.88),
		lerpf(metal_dark.b, metal_mid.b, 0.88),
		1.0
	)
	var sample_radius := ORB_RADIUS + FRAME_WIDTH - 1.5
	var outside_radius := ORB_RADIUS + FRAME_WIDTH + 3.0
	var accepted := 0
	for angle_deg in SAFE_SAMPLE_ANGLES:
		var direction := Vector2.from_angle(deg_to_rad(float(angle_deg)))
		var band_pixel := Vector2i((center + direction * sample_radius).round())
		var outside_pixel := Vector2i((center + direction * outside_radius).round())
		var band_distance := _color_distance(image.get_pixelv(band_pixel), expected_band)
		var outside_distance := _color_distance(image.get_pixelv(outside_pixel), PILLAR_COLOR)
		if band_distance <= 0.34 and outside_distance <= 0.18:
			accepted += 1
	return accepted


func _get_context_color(context: Dictionary, key: String, fallback: Color) -> Color:
	var value: Variant = context.get(key, fallback)
	if value is Color:
		return value
	return fallback


func _color_distance(first: Color, second: Color) -> float:
	return absf(first.r - second.r) + absf(first.g - second.g) + absf(first.b - second.b)
