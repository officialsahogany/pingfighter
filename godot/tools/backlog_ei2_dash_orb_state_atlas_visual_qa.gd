extends SceneTree

const PillarOrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const PillarStatusOrbRenderer := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const Stage1PillarStatusOrbContextBuilder := preload(
	"res://scripts/hud/stage1_pillar_status_orb_context_builder.gd"
)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const VIEW_SIZE := Vector2i(1920, 1080)
const ORB_RADIUS := 55.0
const ATLAS_PATH := "res://assets/sprites/orbs/dash_orb_hud_state_atlas_imagegen_v1.png"
const DEFAULT_OUTPUT_DIR := "res://.godot/codex_captures/backlog_ei2_dash_orb_1920x1080"
const ORB_CENTERS := [
	Vector2(560.0, 330.0),
	Vector2(960.0, 330.0),
	Vector2(1360.0, 330.0),
	Vector2(560.0, 750.0),
	Vector2(960.0, 750.0),
	Vector2(1360.0, 750.0),
]


class CaptureCanvas:
	extends Node2D

	var status_renderer: Object
	var contexts: Array[Dictionary] = []
	var orb_drawer: Object

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("090713"), true)
		for row in range(2):
			var panel_rect := Rect2(Vector2(300.0, 160.0 + float(row) * 420.0), Vector2(1320.0, 340.0))
			draw_rect(panel_rect, Color("11101c") if row == 0 else Color("0b0814"), true)
			draw_rect(panel_rect, Color("3b2f44") if row == 0 else Color("332447"), false, 2.0)
		for index in range(contexts.size()):
			status_renderer.draw_dash_orb(
				self,
				ORB_CENTERS[index],
				ORB_RADIUS,
				0.75,
				1.0,
				contexts[index]
			)


var _viewport: SubViewport
var _canvas: CaptureCanvas
var _output_dir := DEFAULT_OUTPUT_DIR


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("EI-2 dash-orb visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("EI-2 dash-orb visual QA requires Vulkan")
		return
	for argument in OS.get_cmdline_user_args():
		if str(argument).begins_with("--output-dir="):
			_output_dir = str(argument).substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output_dir)) != OK:
		_fail("could not create EI-2 capture directory")
		return
	var atlas_texture := ProjectResourceLoader.load_imported_texture(
		ATLAS_PATH,
		"Missing EI-2 dash-orb atlas at %s",
		"Failed to load EI-2 dash-orb atlas at %s"
	)
	if atlas_texture == null:
		_fail("production loader did not resolve the EI-2 atlas")
		return
	var builder := Stage1PillarStatusOrbContextBuilder.new()
	var orb_drawer := PillarOrbDrawer.new()
	var shared := {
		"dash_orb_state_atlas_texture": atlas_texture,
		"dash_frame_texture": atlas_texture,
		"boss_dash_frame_texture": atlas_texture,
		"pillar_hud_static_lod": true,
	}
	var player_ready: Dictionary = builder.build_dash_orb_context(shared.merged({
		"dash_snapshot": {"tokens": 1, "max_tokens": 1},
	}), orb_drawer)
	var player_exhausted: Dictionary = builder.build_dash_orb_context(shared.merged({
		"dash_snapshot": {"tokens": 0, "max_tokens": 1},
	}), orb_drawer)
	var player_blocked: Dictionary = builder.build_dash_orb_context(shared.merged({
		"player_dash_blocked": true,
		"dash_snapshot": {"tokens": 1, "max_tokens": 1},
	}), orb_drawer)
	var boss_ready: Dictionary = builder.build_boss_dash_orb_context(shared.merged({
		"boss_dash_snapshot": {"tokens": 1, "max_tokens": 1},
	}), orb_drawer)
	var boss_exhausted: Dictionary = builder.build_boss_dash_orb_context(shared.merged({
		"boss_dash_snapshot": {"tokens": 0, "max_tokens": 1},
	}), orb_drawer)
	var boss_blocked: Dictionary = boss_ready.duplicate(true)
	boss_blocked["dash_blocked"] = true
	var contexts: Array[Dictionary] = [
		player_ready,
		player_exhausted,
		player_blocked,
		boss_ready,
		boss_exhausted,
		boss_blocked,
	]
	for context in contexts:
		context["show_count_text"] = false
		context["show_half_label"] = false
	var status_renderer := PillarStatusOrbRenderer.new()
	status_renderer.prewarm_caches([ORB_RADIUS])
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_canvas = CaptureCanvas.new()
	_canvas.status_renderer = status_renderer
	_canvas.contexts = contexts
	_canvas.orb_drawer = orb_drawer
	_viewport.add_child(_canvas)
	_canvas.queue_redraw()
	for _frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
		_fail("EI-2 visual QA did not produce a 1920x1080 framebuffer")
		return
	var full_path := _output_dir.path_join("dash_orb_state_atlas_6state_1920x1080.png")
	if image.save_png(full_path) != OK:
		_fail("could not save EI-2 full capture")
		return
	var closeup_rect := Rect2i(430, 200, 1060, 680)
	var closeup := image.get_region(closeup_rect)
	var closeup_path := _output_dir.path_join("dash_orb_state_atlas_6state_110px_closeup.png")
	if closeup.save_png(closeup_path) != OK:
		_fail("could not save EI-2 six-state close-up")
		return
	var lumas: Array[float] = []
	for center in ORB_CENTERS:
		lumas.append(_average_circle_luminance(image, center, 44.0))
	if not (lumas[0] > lumas[1] and lumas[0] > lumas[2]):
		_fail("player states are not visibly separated by value: %s" % [lumas.slice(0, 3)])
		return
	if not (lumas[3] > lumas[4] and lumas[3] > lumas[5]):
		_fail("boss states are not visibly separated by value: %s" % [lumas.slice(3, 6)])
		return
	var player_x_contrast := _blocked_x_contrast(image, ORB_CENTERS[2])
	var boss_x_contrast := _blocked_x_contrast(image, ORB_CENTERS[5])
	if absf(player_x_contrast) < 0.018 or absf(boss_x_contrast) < 0.018:
		_fail("blocked X is not structurally readable at 110px: player=%.4f boss=%.4f" % [player_x_contrast, boss_x_contrast])
		return
	print("[BacklogEI2DashOrbVisualQA] renderer=PillarStatusOrbRenderer/PillarDashOrbRenderer/PillarDashOrbBodyRenderer driver=vulkan resolution=1920x1080 diameter=110")
	print("[BacklogEI2DashOrbVisualQA] player_luma=%.4f,%.4f,%.4f boss_luma=%.4f,%.4f,%.4f" % lumas)
	print("[BacklogEI2DashOrbVisualQA] blocked_x_contrast=%.4f,%.4f" % [player_x_contrast, boss_x_contrast])
	print("[BacklogEI2DashOrbVisualQA] full=%s" % ProjectSettings.globalize_path(full_path))
	print("[BacklogEI2DashOrbVisualQA] closeup=%s" % ProjectSettings.globalize_path(closeup_path))
	print("backlog_ei2_dash_orb_state_atlas_visual_qa: ok")
	quit(0)


func _average_circle_luminance(image: Image, center: Vector2, radius: float) -> float:
	var total := 0.0
	var count := 0
	var center_i := Vector2i(center)
	var radius_i := ceili(radius)
	var radius_sq := radius * radius
	for y in range(center_i.y - radius_i, center_i.y + radius_i + 1):
		for x in range(center_i.x - radius_i, center_i.x + radius_i + 1):
			var delta := Vector2(float(x) - center.x, float(y) - center.y)
			if delta.length_squared() > radius_sq:
				continue
			var color := image.get_pixel(x, y)
			total += color.get_luminance()
			count += 1
	return total / maxf(1.0, float(count))


func _blocked_x_contrast(image: Image, center: Vector2) -> float:
	var diagonal_total := 0.0
	var diagonal_count := 0
	var off_total := 0.0
	var off_count := 0
	for y in range(-40, 41):
		for x in range(-40, 41):
			var radius := Vector2(float(x), float(y)).length()
			if radius < 16.0 or radius > 40.0:
				continue
			var diagonal_distance := mini(absi(x - y), absi(x + y))
			var luma := image.get_pixel(int(center.x) + x, int(center.y) + y).get_luminance()
			if diagonal_distance <= 3:
				diagonal_total += luma
				diagonal_count += 1
			elif diagonal_distance >= 12:
				off_total += luma
				off_count += 1
	return off_total / maxf(1.0, float(off_count)) - diagonal_total / maxf(1.0, float(diagonal_count))


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
