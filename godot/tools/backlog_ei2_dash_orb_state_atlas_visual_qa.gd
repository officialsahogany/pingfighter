extends SceneTree

const PillarOrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const PillarDashOrbBodyRenderer := preload("res://scripts/hud/pillar_dash_orb_body_renderer.gd")
const PillarStatusOrbRenderer := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const Stage1PillarStatusOrbContextBuilder := preload(
	"res://scripts/hud/stage1_pillar_status_orb_context_builder.gd"
)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")

const VIEW_SIZE := Vector2i(1920, 1080)
const PROBE_SIZE := Vector2i(256, 256)
const PROBE_CENTER := Vector2(128.0, 128.0)
const ORB_RADIUS := 55.0
const ATLAS_PATH := BattleCoreTexturePaths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH
const DEFAULT_OUTPUT_DIR := "res://.godot/codex_captures/backlog_ei2_dash_orb_1920x1080"
const BACKGROUND_COLOR := Color("090713")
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
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), BACKGROUND_COLOR, true)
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


class ProbeCanvas:
	extends Node2D

	var status_renderer: Object
	var context: Dictionary = {}
	var body_only := false

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(PROBE_SIZE)), BACKGROUND_COLOR, true)
		if body_only:
			var max_tokens := maxi(1, int(context.get("max_tokens", 1)))
			var available_tokens := clampi(int(context.get("tokens", 0)), 0, max_tokens)
			var dash_renderer: Object = status_renderer.dash_renderer
			var atlas_active := bool(dash_renderer.body_renderer.get_state_atlas_selection(
				available_tokens,
				max_tokens,
				context
			).get("uses_atlas", false))
			var content_radius: float = float(dash_renderer.get_orb_content_radius(
				ORB_RADIUS,
				context.get("frame_texture", null),
				atlas_active
			))
			dash_renderer.body_renderer.draw(
				self,
				context.get("pillar_drawer", null),
				PROBE_CENTER,
				ORB_RADIUS,
				10.0,
				0.75,
				available_tokens,
				max_tokens,
				0.0,
				1.0,
				context.get("frame_texture", null),
				context,
				content_radius
			)
			return
		status_renderer.draw_dash_orb(self, PROBE_CENTER, ORB_RADIUS, 0.75, 1.0, context)


var _viewport: SubViewport
var _canvas: CaptureCanvas
var _probe_viewport: SubViewport
var _probe_canvas: ProbeCanvas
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
	var frame_texture := ProjectResourceLoader.load_imported_texture(
		BattleCoreTexturePaths.DASH_TOKEN_FRAME_TEXTURE_PATH,
		"Missing legacy dash-orb frame at %s",
		"Failed to load legacy dash-orb frame at %s"
	)
	var bell_texture := ProjectResourceLoader.load_imported_texture(
		BattleCoreTexturePaths.DASH_TOKEN_BELL_CELL_TEXTURE_PATH,
		"Missing dash-orb bell at %s",
		"Failed to load dash-orb bell at %s"
	)
	if frame_texture == null or bell_texture == null:
		_fail("production loader did not resolve the legacy frame and bell references")
		return
	var builder := Stage1PillarStatusOrbContextBuilder.new()
	var orb_drawer := PillarOrbDrawer.new()
	var shared := {
		"dash_orb_state_atlas_texture": atlas_texture,
		"dash_frame_texture": frame_texture,
		"boss_dash_frame_texture": null,
		"dash_token_bell_cell_texture": bell_texture,
		"pillar_hud_static_lod": true,
	}
	var player_full: Dictionary = builder.build_dash_orb_context(shared.merged({
		"dash_snapshot": {"tokens": 2, "max_tokens": 2},
	}), orb_drawer)
	var player_half: Dictionary = builder.build_dash_orb_context(shared.merged({
		"dash_snapshot": {"tokens": 1, "max_tokens": 2},
	}), orb_drawer)
	var player_exhausted: Dictionary = builder.build_dash_orb_context(shared.merged({
		"dash_snapshot": {"tokens": 0, "max_tokens": 2},
	}), orb_drawer)
	var player_blocked: Dictionary = builder.build_dash_orb_context(shared.merged({
		"player_dash_blocked": true,
		"dash_snapshot": {"tokens": 2, "max_tokens": 2},
	}), orb_drawer)
	var boss_ready: Dictionary = builder.build_boss_dash_orb_context(shared.merged({
		"boss_dash_snapshot": {"tokens": 1, "max_tokens": 1, "charge_progress": 0.0},
	}), orb_drawer)
	var boss_exhausted: Dictionary = builder.build_boss_dash_orb_context(shared.merged({
		"boss_dash_snapshot": {"tokens": 0, "max_tokens": 1, "charge_progress": 0.0},
	}), orb_drawer)
	var boss_blocked: Dictionary = boss_ready.duplicate(true)
	boss_blocked["dash_blocked"] = true
	var contexts: Array[Dictionary] = [
		player_full,
		player_half,
		player_exhausted,
		boss_ready,
		boss_exhausted,
		player_blocked,
	]
	for context in contexts + [boss_blocked]:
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
	_probe_viewport = SubViewport.new()
	_probe_viewport.size = PROBE_SIZE
	_probe_viewport.transparent_bg = false
	_probe_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_probe_viewport)
	_probe_canvas = ProbeCanvas.new()
	_probe_canvas.status_renderer = status_renderer
	_probe_viewport.add_child(_probe_canvas)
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
	if not (lumas[0] > lumas[1] and lumas[1] > lumas[2]):
		_fail("player 2/2, 1/2, and 0/2 are not visibly ordered: %s" % [lumas.slice(0, 3)])
		return
	if not lumas[3] > lumas[4]:
		_fail("boss 1/1 and 0/1 are not visibly ordered: %s" % [lumas.slice(3, 5)])
		return
	var player_x_contrast := _blocked_x_contrast(image, ORB_CENTERS[5])
	var boss_blocked_image: Image = await _render_probe(boss_blocked, false)
	var boss_x_contrast := _blocked_x_contrast(boss_blocked_image, PROBE_CENTER)
	if absf(player_x_contrast) < 0.018 or absf(boss_x_contrast) < 0.018:
		_fail("blocked X is not structurally readable at 110px: player=%.4f boss=%.4f" % [player_x_contrast, boss_x_contrast])
		return
	var capture_specs: Array = [
		["player_2_of_2", player_full],
		["player_1_of_2", player_half],
		["player_0_of_2", player_exhausted],
		["boss_1_of_1", boss_ready],
		["boss_0_of_1", boss_exhausted],
	]
	var after_images: Array[Image] = []
	var before_images: Array[Image] = []
	for spec_value in capture_specs:
		var spec: Array = spec_value
		var label := str(spec[0])
		var context: Dictionary = spec[1]
		var after_image: Image = await _render_probe(context, false)
		var before_image: Image = await _render_probe(_make_legacy_context(context), false)
		after_images.append(after_image)
		before_images.append(before_image)
		if not _save_image(after_image, _output_dir.path_join("%s_after.png" % label)):
			return
	var player_blocked_after: Image = await _render_probe(player_blocked, false)
	var boss_blocked_after: Image = await _render_probe(boss_blocked, false)
	var player_blocked_before: Image = await _render_probe(_make_legacy_context(player_blocked), false)
	var boss_blocked_before: Image = await _render_probe(_make_legacy_context(boss_blocked), false)
	after_images.append(player_blocked_after)
	after_images.append(boss_blocked_after)
	before_images.append(player_blocked_before)
	before_images.append(boss_blocked_before)
	var blocked_pair := _compose_horizontal([player_blocked_after, boss_blocked_after])
	if not _save_image(blocked_pair, _output_dir.path_join("blocked_player_boss_after.png")):
		return
	var comparison := _compose_before_after(before_images, after_images)
	var comparison_path := _output_dir.path_join("before_81b6faad4_parent_vs_after_7state.png")
	if not _save_image(comparison, comparison_path):
		return
	var ring_changes: Array[int] = []
	for context in [player_full, player_half, player_exhausted, boss_ready, boss_exhausted]:
		var final_image: Image = await _render_probe(context, false)
		var atlas_only_image: Image = await _render_probe(context, true)
		ring_changes.append(_ring_band_mismatch_count(final_image, atlas_only_image))
	if ring_changes != [0, 0, 0, 0, 0]:
		_fail("live overlays changed atlas ring-band pixels: %s" % [ring_changes])
		return
	var legacy_diameter := _horizontal_visual_diameter(before_images[2])
	var atlas_diameter := _horizontal_visual_diameter(after_images[2])
	if absi(atlas_diameter - legacy_diameter) > 2:
		_fail("atlas visible diameter %d must match legacy diameter %d within 2px" % [atlas_diameter, legacy_diameter])
		return
	print("[BacklogEI2DashOrbVisualQA] renderer=PillarStatusOrbRenderer/PillarDashOrbRenderer/PillarDashOrbBodyRenderer driver=vulkan resolution=1920x1080 layout_diameter=110 atlas_draw_diameter=", PillarDashOrbBodyRenderer.STATE_ATLAS_DRAW_DIAMETER_BASE)
	print("[BacklogEI2DashOrbVisualQA] player_luma=%.4f,%.4f,%.4f boss_luma=%.4f,%.4f,%.4f" % lumas)
	print("[BacklogEI2DashOrbVisualQA] blocked_x_contrast=%.4f,%.4f" % [player_x_contrast, boss_x_contrast])
	print("[BacklogEI2DashOrbVisualQA] ring_band_changes player_2_1_0=%d,%d,%d boss_1_0=%d,%d" % ring_changes)
	print("[BacklogEI2DashOrbVisualQA] horizontal_visible_diameter legacy=%d atlas=%d delta=%d" % [legacy_diameter, atlas_diameter, atlas_diameter - legacy_diameter])
	print("[BacklogEI2DashOrbVisualQA] full=%s" % ProjectSettings.globalize_path(full_path))
	print("[BacklogEI2DashOrbVisualQA] closeup=%s" % ProjectSettings.globalize_path(closeup_path))
	print("[BacklogEI2DashOrbVisualQA] comparison=%s" % ProjectSettings.globalize_path(comparison_path))
	print("backlog_ei2_dash_orb_state_atlas_visual_qa: ok")
	quit(0)


func _render_probe(context: Dictionary, body_only: bool) -> Image:
	_probe_canvas.context = context
	_probe_canvas.body_only = body_only
	_probe_canvas.queue_redraw()
	for _frame in range(2):
		await process_frame
	await RenderingServer.frame_post_draw
	return _probe_viewport.get_texture().get_image()


func _make_legacy_context(context: Dictionary) -> Dictionary:
	var legacy := context.duplicate(true)
	legacy["state_atlas_texture"] = null
	legacy.erase("painted_orb")
	return legacy


func _save_image(image: Image, path: String) -> bool:
	if image == null or image.is_empty() or image.save_png(path) != OK:
		_fail("could not save EI-2 capture at %s" % path)
		return false
	return true


func _compose_horizontal(images: Array) -> Image:
	var source_format: Image.Format = images[0].get_format()
	var result := Image.create(PROBE_SIZE.x * images.size(), PROBE_SIZE.y, false, source_format)
	result.fill(BACKGROUND_COLOR)
	for index in range(images.size()):
		var source: Image = images[index]
		result.blit_rect(source, Rect2i(Vector2i.ZERO, PROBE_SIZE), Vector2i(index * PROBE_SIZE.x, 0))
	return result


func _compose_before_after(before_images: Array[Image], after_images: Array[Image]) -> Image:
	var count := mini(before_images.size(), after_images.size())
	var source_format: Image.Format = before_images[0].get_format()
	var result := Image.create(PROBE_SIZE.x * count, PROBE_SIZE.y * 2, false, source_format)
	result.fill(BACKGROUND_COLOR)
	for index in range(count):
		result.blit_rect(before_images[index], Rect2i(Vector2i.ZERO, PROBE_SIZE), Vector2i(index * PROBE_SIZE.x, 0))
		result.blit_rect(after_images[index], Rect2i(Vector2i.ZERO, PROBE_SIZE), Vector2i(index * PROBE_SIZE.x, PROBE_SIZE.y))
	return result


func _ring_band_mismatch_count(final_image: Image, atlas_only_image: Image) -> int:
	var mismatch_count := 0
	var inner_radius := (
		ORB_RADIUS
		* 2.0
		* PillarDashOrbBodyRenderer.STATE_ATLAS_DRAW_DIAMETER_RATIO
		* PillarDashOrbBodyRenderer.STATE_ATLAS_RING_INNER_SOURCE_RADIUS_PX
		/ float(PillarDashOrbBodyRenderer.STATE_ATLAS_CELL_SIZE.x)
	)
	var outer_radius := PillarDashOrbBodyRenderer.new().get_state_atlas_draw_diameter(ORB_RADIUS) * 0.5
	for y in range(PROBE_SIZE.y):
		for x in range(PROBE_SIZE.x):
			var radius := Vector2(float(x) - PROBE_CENTER.x, float(y) - PROBE_CENTER.y).length()
			if radius < inner_radius or radius > outer_radius:
				continue
			var baseline := atlas_only_image.get_pixel(x, y)
			if _color_max_delta(baseline, BACKGROUND_COLOR) <= (1.0 / 255.0):
				continue
			if _color_max_delta(final_image.get_pixel(x, y), baseline) > (1.0 / 255.0):
				mismatch_count += 1
	return mismatch_count


func _horizontal_visual_diameter(image: Image) -> int:
	var min_x := image.get_width()
	var max_x := -1
	var y := int(PROBE_CENTER.y)
	for x in range(image.get_width()):
		if _color_max_delta(image.get_pixel(x, y), BACKGROUND_COLOR) <= (2.0 / 255.0):
			continue
		min_x = mini(min_x, x)
		max_x = maxi(max_x, x)
	return 0 if max_x < min_x else max_x - min_x + 1


func _color_max_delta(a: Color, b: Color) -> float:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), maxf(absf(a.b - b.b), absf(a.a - b.a)))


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
