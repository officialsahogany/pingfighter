extends SceneTree

const PillarOrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const PillarDashTokenFillRenderer := preload(
	"res://scripts/hud/pillar_dash_token_fill_renderer.gd"
)
const PillarGaugeOrbFillRenderer := preload(
	"res://scripts/hud/pillar_gauge_orb_fill_renderer.gd"
)

const VIEW_SIZE := Vector2i(2020, 1246)
const DISPLAY_CENTER := Vector2(1010.0, 623.0)
const ORB_RADIUS := 32.0
const DISPLAY_SCALE := 4.0
const FAST_LOD_QUALITY := 0.58
const SAMPLE_TIME := 3.45
const LOW_FILL_RATIO := 0.08
const NORMAL_FILL_RATIO := 0.55
const PIXEL_DELTA_THRESHOLD := 0.035
const LIVE_CENTER := Vector2(-88.833320617675781, 1713.63330078125)
const LIVE_RADIUS := 134.75166666666667
const LIVE_TIME := 68.646
const LIVE_FILL_RATIO := 0.11183851532165506

var _failed := false
var _output_dir := "res://.godot/codex_artifacts/pillar_liquid_fast_lod"
var _probe: LiquidOrbProbe = null
var _live_degenerate_input := false


class LiquidOrbProbe:
	extends Node2D

	var branch := "dash"
	var fill_ratio := 0.0
	var pillar_drawer: Object = null
	var dash_fill_renderer: Object = null
	var gauge_fill_renderer: Object = null

	func _draw() -> void:
		draw_rect(
			Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)),
			Color(0.012, 0.018, 0.032, 1.0),
			true
		)
		if branch == "live":
			# Preserve the captured float geometry; move only the canvas transform.
			draw_set_transform(DISPLAY_CENTER - LIVE_CENTER)
			gauge_fill_renderer.draw(
				self, pillar_drawer, LIVE_CENTER, LIVE_RADIUS + 5.0,
				LIVE_TIME, 1.0, fill_ratio,
				{"hud_lod_scale": FAST_LOD_QUALITY, "pillar_hud_static_lod": true}
			)
			draw_set_transform(Vector2.ZERO)
			return
		draw_set_transform(DISPLAY_CENTER, 0.0, Vector2.ONE * DISPLAY_SCALE)
		draw_circle(Vector2.ZERO, ORB_RADIUS + 3.0, Color(0.60, 0.72, 0.90, 0.95))
		draw_circle(Vector2.ZERO, ORB_RADIUS + 1.0, Color(0.025, 0.045, 0.085, 1.0))
		if branch == "dash":
			dash_fill_renderer.draw_tokens(
				self,
				pillar_drawer,
				Vector2.ZERO,
				ORB_RADIUS,
				1,
				0,
				fill_ratio,
				SAMPLE_TIME,
				1.0,
				1.0,
				-PI * 0.5,
				TAU,
				{"hud_lod_scale": FAST_LOD_QUALITY}
			)
		else:
			gauge_fill_renderer.draw(
				self,
				pillar_drawer,
				Vector2.ZERO,
				ORB_RADIUS + 5.0,
				SAMPLE_TIME,
				1.0,
				fill_ratio,
				{
					"hud_lod_scale": FAST_LOD_QUALITY,
					"pillar_hud_static_lod": true,
				}
			)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _init() -> void:
	_parse_args()
	get_root().size = VIEW_SIZE
	RenderingServer.set_default_clear_color(Color.BLACK)
	_probe = LiquidOrbProbe.new()
	_probe.pillar_drawer = PillarOrbDrawer.new()
	_probe.dash_fill_renderer = PillarDashTokenFillRenderer.new()
	_probe.gauge_fill_renderer = PillarGaugeOrbFillRenderer.new()
	get_root().add_child(_probe)
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_expect(false, "pillar liquid pixel QA requires a non-headless display server")
		_finish()
		return

	var mkdir_error := DirAccess.make_dir_recursive_absolute(_output_dir)
	_expect(mkdir_error == OK, "failed to create output directory: %s" % _output_dir)

	var dash_empty := await _capture("dash", 0.0)
	var low_fill := await _capture("dash", LOW_FILL_RATIO)
	var gauge_empty := await _capture("gauge", 0.0)
	var normal_fill := await _capture("gauge", NORMAL_FILL_RATIO)
	if dash_empty == null or low_fill == null or gauge_empty == null or normal_fill == null:
		_finish()
		return

	var low_fill_pixels := _count_changed_pixels(dash_empty, low_fill, true)
	var normal_fill_pixels := _count_changed_pixels(gauge_empty, normal_fill, false)
	_expect(low_fill_pixels > 0, "fill_ratio 0.08 must retain visible liquid pixels")
	_expect(normal_fill_pixels > low_fill_pixels, "normal fill must cover more pixels than low fill")

	var low_path := _output_dir.path_join(
		"pillar_liquid_low_fill_008_2020x1246.png"
	)
	var normal_path := _output_dir.path_join(
		"pillar_liquid_normal_fill_055_2020x1246.png"
	)
	_expect(low_fill.save_png(low_path) == OK, "failed to save low-fill capture")
	_expect(normal_fill.save_png(normal_path) == OK, "failed to save normal-fill capture")
	print(
		"pillar_liquid_fast_lod_visual_qa: "
		+ "low_fill_pixels=%d normal_fill_pixels=%d"
		% [low_fill_pixels, normal_fill_pixels]
	)
	print(
		"pillar_liquid_fast_lod_visual_qa: "
		+ "production_paths=dash_token_fill,gauge_orb_fill lod=0.58 captures=2"
	)
	if _live_degenerate_input:
		var live_empty := await _capture("live", 0.0)
		var live_fallback := await _capture("live", LIVE_FILL_RATIO)
		if live_empty != null and live_fallback != null:
			var visible_pixels := _count_changed_pixels(live_empty, live_fallback, false)
			_expect(visible_pixels > 0, "captured degenerate input must keep a visible surface fallback")
			_expect(live_fallback.save_png(_output_dir.path_join("pillar_liquid_live_degenerate_surface.png")) == OK,
				"failed to save captured production fallback")
			print("pillar_liquid_fast_lod_visual_qa: live_degenerate_surface_pixels=%d" % visible_pixels)
	_finish()


func _capture(branch: String, fill_ratio: float) -> Image:
	_probe.branch = branch
	_probe.fill_ratio = fill_ratio
	_probe.queue_redraw()
	for _frame in range(4):
		await process_frame
	var texture := get_root().get_texture()
	if texture == null:
		_expect(false, "windowed QA must obtain the viewport texture")
		return null
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		_expect(false, "windowed QA must obtain a non-empty viewport image")
		return null
	_expect(image.get_size() == VIEW_SIZE, "capture must use the 2020x1246 acceptance resolution")
	return image


func _count_changed_pixels(
	empty_image: Image,
	fill_image: Image,
	bottom_cap_only: bool
) -> int:
	var half_extent := int(ceil((ORB_RADIUS + 4.0) * DISPLAY_SCALE))
	var left := maxi(0, int(DISPLAY_CENTER.x) - half_extent)
	var top := maxi(0, int(DISPLAY_CENTER.y) - half_extent)
	if bottom_cap_only:
		top = maxi(
			top,
			int(floor(DISPLAY_CENTER.y + ORB_RADIUS * DISPLAY_SCALE * 0.60))
		)
	var right := mini(VIEW_SIZE.x, int(DISPLAY_CENTER.x) + half_extent + 1)
	var bottom := mini(VIEW_SIZE.y, int(DISPLAY_CENTER.y) + half_extent + 1)
	var count := 0
	for y in range(top, bottom):
		for x in range(left, right):
			var empty_color := empty_image.get_pixel(x, y)
			var fill_color := fill_image.get_pixel(x, y)
			var delta := (
				absf(empty_color.r - fill_color.r)
				+ absf(empty_color.g - fill_color.g)
				+ absf(empty_color.b - fill_color.b)
			)
			if delta > PIXEL_DELTA_THRESHOLD:
				count += 1
	return count


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--live-degenerate-input":
			_live_degenerate_input = true
		if arg.begins_with("--output-dir="):
			_output_dir = arg.trim_prefix("--output-dir=")
	if _output_dir.begins_with("res://") or _output_dir.begins_with("user://"):
		_output_dir = ProjectSettings.globalize_path(_output_dir)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)


func _finish() -> void:
	if _failed:
		quit(1)
		return
	print("pillar_liquid_fast_lod_visual_qa: ok")
	quit(0)
