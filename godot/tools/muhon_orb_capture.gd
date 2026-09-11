extends SceneTree

# Windowed pixel QA for the 무혼 soul-orb presentation. Renders the GPU drop
# path (starpoint_drop + soft halo shaders through CommonStarpointVisualHost),
# the shared CPU fallback (draw_muhon_fallback) and the result-screen reward
# composition side by side on dark and light grounds, at gameplay (12px),
# HUD-icon (~9px), absorption (15px) and result (34/68px) radii. Saves a PNG
# and asserts violet-dominant lit pixels inside each orb plus a specular glint.

const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")
const StageClearResultRewardVisualResolver := preload("res://scripts/ui/stage_clear_result_reward_visual_resolver.gd")
const StageClearResultStarpointDrawHelper := preload("res://scripts/ui/stage_clear_result_starpoint_draw_helper.gd")
const Stage1PillarUiRenderer := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")

const GAME_SIZE := Vector2(760.0, 750.0)
const DEFAULT_OUTPUT_PATH := "res://.godot/codex_captures/muhon_orb_capture.png"

# (center, radius, detector_bonus) for the GPU row and the CPU row.
const SAMPLE_RADII: Array = [9.0, 12.0, 15.0, 24.0, 34.0]
const ROW_GPU_Y := 130.0
const ROW_CPU_Y := 330.0
const ROW_RESULT_Y := 560.0
const COLUMN_X0 := 90.0
const COLUMN_STEP := 120.0


class CaptureCanvas:
	extends Node2D

	var elapsed: float = 0.0
	var host: Node = null
	var hud_renderer: Object = Stage1PillarUiRenderer.new()

	func _ready() -> void:
		CommonStarpointVisualHost.prewarm_assets()
		host = CommonStarpointVisualHost.new()
		add_child(host)

	func _process(delta: float) -> void:
		elapsed += delta
		if host != null and host.has_method("sync_drop"):
			host.begin_frame()
			for index in range(SAMPLE_RADII.size()):
				var radius: float = float(SAMPLE_RADII[index])
				host.sync_drop({
					"pos": Vector2(COLUMN_X0 + COLUMN_STEP * float(index), ROW_GPU_Y),
					"size": radius,
					"life": 255.0,
					"rotation": float(index) * 1.3,
					"glow_intensity": 1.0,
					"star_detector_bonus": index == 1,
					"elapsed": elapsed,
					"glow_color": CommonStarpointVisualHost.MUHON_GLOW_COLOR,
					"fill_color": CommonStarpointVisualHost.MUHON_FILL_COLOR,
					"outline_color": CommonStarpointVisualHost.MUHON_OUTLINE_COLOR,
					"core_color": CommonStarpointVisualHost.MUHON_CORE_COLOR,
				})
			# Light-ground GPU sample at gameplay radius.
			host.sync_drop({
				"pos": Vector2(680.0, ROW_GPU_Y),
				"size": 12.0,
				"life": 255.0,
				"rotation": 2.4,
				"glow_intensity": 1.0,
				"star_detector_bonus": false,
				"elapsed": elapsed,
			})
			host.end_frame()
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, GAME_SIZE), Color(0.035, 0.045, 0.075))
		# Light parchment strip on the right so contrast against bright chrome
		# is visible in the same capture.
		draw_rect(Rect2(620.0, 0.0, 140.0, GAME_SIZE.y), Color(0.86, 0.78, 0.62))
		# Warm ember-like reference disc so the violet reads apart from orange.
		draw_circle(Vector2(560.0, ROW_CPU_Y), 12.0, Color(1.0, 0.55, 0.12))
		for index in range(SAMPLE_RADII.size()):
			var radius: float = float(SAMPLE_RADII[index])
			CommonStarpointVisualHost.draw_muhon_fallback(
				self,
				Vector2(COLUMN_X0 + COLUMN_STEP * float(index), ROW_CPU_Y),
				radius,
				1.0,
				1.0,
				index == 1,
				elapsed * 2.8 + float(index)
			)
		CommonStarpointVisualHost.draw_muhon_fallback(self, Vector2(680.0, ROW_CPU_Y), 12.0, 1.0, 1.0, false, elapsed * 2.8)
		# Result-screen reward at the accepted layout scale (draw_scale 2.0 ->
		# 68px radius) and at 1.0.
		var state_large: Dictionary = StageClearResultRewardVisualResolver.get_reward_starpoint_visual_state(
			3, Vector2(200.0, ROW_RESULT_Y), 2.0, 1.0, 1.0, elapsed, 0.0
		)
		StageClearResultStarpointDrawHelper.draw_ingame_starpoint_visual(self, state_large, true)
		var state_small: Dictionary = StageClearResultRewardVisualResolver.get_reward_starpoint_visual_state(
			1, Vector2(440.0, ROW_RESULT_Y), 1.0, 1.0, 1.0, elapsed, 1.0
		)
		StageClearResultStarpointDrawHelper.draw_ingame_starpoint_visual(self, state_small, true)
		# Top-bar currency nameplate (gold + 무혼) through the production HUD
		# entry so the icon size next to the coin is inspected on a real frame.
		hud_renderer.draw_gold_hud(self, Vector2(0.0, 0.0), GAME_SIZE, {
			"gold_hud_amount": 1234,
			"tower_muhon_hud_visible": true,
			"tower_muhon_hud_amount": 27,
			"height": GAME_SIZE.y,
			"top_bar_currency_rect": Rect2(40.0, 660.0, 300.0, 44.0),
			"top_bar_currency_inside": true,
		})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("muhon_orb_capture requires a windowed renderer")
		quit(1)
		return
	var output_path: String = ProjectSettings.globalize_path(DEFAULT_OUTPUT_PATH)
	for arg in OS.get_cmdline_user_args():
		if str(arg).begins_with("--output="):
			output_path = str(arg).trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	var viewport := SubViewport.new()
	viewport.size = Vector2i(GAME_SIZE)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := CaptureCanvas.new()
	viewport.add_child(canvas)
	for _frame_index in range(30):
		await process_frame
	var image: Image = viewport.get_texture().get_image()
	var failures: Array[String] = []
	# GPU row: violet-dominant lit pixels inside each orb body.
	for index in range(SAMPLE_RADII.size()):
		var radius: float = float(SAMPLE_RADII[index])
		var center := Vector2(COLUMN_X0 + COLUMN_STEP * float(index), ROW_GPU_Y)
		var violet: int = _count_violet(image, center, radius)
		if violet < int(PI * radius * radius * 0.30):
			failures.append("gpu orb r=%.0f violet=%d below body threshold" % [radius, violet])
		var glint: int = _count_bright(image, center + Vector2(-0.36, -0.40) * radius, maxf(1.5, radius * 0.30))
		if radius >= 12.0 and glint < 1:
			failures.append("gpu orb r=%.0f has no specular glint" % radius)
	# CPU row: same checks through the shared fallback.
	for index in range(SAMPLE_RADII.size()):
		var radius: float = float(SAMPLE_RADII[index])
		var center := Vector2(COLUMN_X0 + COLUMN_STEP * float(index), ROW_CPU_Y)
		var violet: int = _count_violet(image, center, radius)
		if violet < int(PI * radius * radius * 0.30):
			failures.append("cpu orb r=%.0f violet=%d below body threshold" % [radius, violet])
		var glint: int = _count_bright(image, center + Vector2(-0.36, -0.40) * radius, maxf(1.5, radius * 0.30))
		if radius >= 12.0 and glint < 1:
			failures.append("cpu orb r=%.0f has no specular glint" % radius)
	# Result reward: large orb body on the result row.
	var result_center := Vector2(200.0, ROW_RESULT_Y - 16.0)
	if _count_violet(image, result_center, 68.0) < int(PI * 68.0 * 68.0 * 0.30):
		failures.append("result orb r=68 violet body below threshold")
	# No warm (orange/red-dominant) pixels inside any orb body: the reward must
	# not read as an ember.
	for index in range(SAMPLE_RADII.size()):
		var radius: float = float(SAMPLE_RADII[index])
		var warm_gpu: int = _count_warm(image, Vector2(COLUMN_X0 + COLUMN_STEP * float(index), ROW_GPU_Y), radius)
		var warm_cpu: int = _count_warm(image, Vector2(COLUMN_X0 + COLUMN_STEP * float(index), ROW_CPU_Y), radius)
		if warm_gpu > 0 or warm_cpu > 0:
			failures.append("orb r=%.0f has warm pixels gpu=%d cpu=%d" % [radius, warm_gpu, warm_cpu])
	var save_error: Error = image.save_png(output_path)
	if save_error != OK:
		failures.append("capture save failed (%d): %s" % [save_error, output_path])
	print("muhon_orb_capture: %s" % output_path)
	if failures.is_empty():
		print("MUHON_ORB_CAPTURE_OK")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


static func _count_violet(image: Image, center: Vector2, radius: float) -> int:
	var count := 0
	var r2: float = radius * radius
	for y in range(int(center.y - radius), int(center.y + radius) + 1):
		for x in range(int(center.x - radius), int(center.x + radius) + 1):
			if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
				continue
			if (float(x) - center.x) * (float(x) - center.x) + (float(y) - center.y) * (float(y) - center.y) > r2:
				continue
			var color: Color = image.get_pixel(x, y)
			# Violet: blue leads, red between, green trails; lit above the ground.
			if color.b > 0.22 and color.b >= color.r and color.r >= color.g * 0.9 and color.b - color.g > 0.10:
				count += 1
	return count


static func _count_warm(image: Image, center: Vector2, radius: float) -> int:
	var count := 0
	var r2: float = radius * radius
	for y in range(int(center.y - radius), int(center.y + radius) + 1):
		for x in range(int(center.x - radius), int(center.x + radius) + 1):
			if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
				continue
			if (float(x) - center.x) * (float(x) - center.x) + (float(y) - center.y) * (float(y) - center.y) > r2:
				continue
			var color: Color = image.get_pixel(x, y)
			if color.r > 0.45 and color.r > color.b + 0.15 and color.g < color.r:
				count += 1
	return count


static func _count_bright(image: Image, center: Vector2, radius: float) -> int:
	var count := 0
	var r2: float = radius * radius
	for y in range(int(center.y - radius), int(center.y + radius) + 1):
		for x in range(int(center.x - radius), int(center.x + radius) + 1):
			if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
				continue
			if (float(x) - center.x) * (float(x) - center.x) + (float(y) - center.y) * (float(y) - center.y) > r2:
				continue
			var color: Color = image.get_pixel(x, y)
			# Linear filtering softens the baked glint at small radii; a lit
			# near-white pixel still proves the highlight survived.
			if color.r > 0.72 and color.g > 0.66 and color.b > 0.74:
				count += 1
	return count
