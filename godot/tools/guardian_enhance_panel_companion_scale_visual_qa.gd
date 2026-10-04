extends SceneTree

# Windowed Vulkan pixel QA for the guardian art inside the Guardian Enhancement
# result panel (user 2026-10-04: the guardian art read too small). The production
# host draws on the production base canvas (2020x1246). Every catalog guardian is
# measured against the ink enso and the panel copy bands by differencing each
# capture against the same panel drawn without the guardian.

const GuardianEnhanceHost := preload(
	"res://scripts/hud/lingpet_guardian_enhance_cutin_overlay_host.gd"
)
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const OUTPUT_ENV := "GUARDIAN_ENHANCE_SCALE_QA_DIR"
const DEFAULT_OUTPUT_DIR := "D:/tmp/bosspong_guardian_enhance_scale_qa"
const FRAME_SAMPLE_STEP := 12
const DIFF_THRESHOLD := 0.09
# Frame-0 body (larger side) against the enso diameter. The panel used to stop at
# 0.24~0.40; the enso-framed guardian must read as the subject of the ring.
const MIN_BODY_ENSO_RATIO := 0.50
const MAX_BODY_ENSO_RATIO := 0.92
const COPY_CLEARANCE := 2.0
const CONTACT_SCALE := 0.5
const CONTACT_COLUMNS := 5


class FakeRuntime:
	extends RefCounted

	var snapshot: Dictionary = {}

	func is_guardian_enhance_cutin_active() -> bool:
		return true

	func get_guardian_enhance_cutin_snapshot() -> Dictionary:
		return snapshot.duplicate(true)


class CaptureCanvas:
	extends Node2D

	var host: Object
	var runtime: Object

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.055, 0.085, 0.12), true)
		draw_rect(Rect2(0.0, 1000.0, float(VIEW_SIZE.x), 246.0), Color(0.025, 0.05, 0.07), true)
		if host != null and runtime != null:
			host.draw(self, runtime, Vector2(VIEW_SIZE))


var _viewport: SubViewport
var _canvas: CaptureCanvas
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("guardian_enhance_panel_companion_scale_visual_qa requires a real window")
		quit(1)
		return
	if RenderingServer.get_rendering_device() == null:
		push_error("guardian_enhance_panel_companion_scale_visual_qa requires Vulkan")
		quit(1)
		return
	var output_dir := OS.get_environment(OUTPUT_ENV).strip_edges()
	if output_dir == "":
		output_dir = DEFAULT_OUTPUT_DIR
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("failed to create capture directory: %s" % output_dir)
		quit(1)
		return
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	_canvas = CaptureCanvas.new()
	_viewport.add_child(_canvas)

	var panel := _production_panel_rect()
	var enso_diameter := panel.size.y * GuardianEnhanceHost.ENSO_STROKE_RADIUS_HEIGHT_RATIO * 2.0
	var copy_top := panel.position.y + panel.size.y * 0.742
	var source_label_bottom := panel.position.y + panel.size.y * 0.195 + 4.0
	var pet_ids: Array[String] = []
	for raw_pet_id in LingpetCatalog.get_pet_ids():
		pet_ids.append(str(raw_pet_id))
	var crops: Array[Image] = []
	var measured := 0
	for pet_id in pet_ids:
		var host: Object = GuardianEnhanceHost.new()
		if not bool(host.prewarm_pet_assets_step(pet_id, true)):
			_failures.append("%s reaction sheet failed to prewarm" % pet_id)
			continue
		var contract: Dictionary = host.get_animation_contract(pet_id)
		var frame_count := maxi(1, int(contract.get("frame_count", 1)))
		var runtime := FakeRuntime.new()
		_canvas.host = host
		_canvas.runtime = runtime
		runtime.snapshot = _snapshot(pet_id, {"visual_key": ""}, 0)
		var baseline := await _render()
		var frame0_rect := Rect2()
		var union_rect := Rect2()
		var has_union := false
		var sample_frames: Array[int] = []
		for sample_frame in range(0, frame_count, FRAME_SAMPLE_STEP):
			sample_frames.append(sample_frame)
		if not sample_frames.has(frame_count - 1):
			sample_frames.append(frame_count - 1)
		for frame in sample_frames:
			runtime.snapshot = _snapshot(pet_id, contract, frame)
			var image := await _render()
			var body := _diff_bounds(image, baseline, panel)
			if body.size.x > 0.0 and body.size.y > 0.0:
				if not has_union or body.position.y < union_rect.position.y:
					_save(image.get_region(Rect2i(panel.grow(12.0))), output_dir, "%s_peak.png" % pet_id)
				union_rect = body if not has_union else union_rect.merge(body)
				has_union = true
			if frame == 0:
				frame0_rect = body
				crops.append(image.get_region(Rect2i(panel.grow(12.0))))
				if pet_id == "maribo":
					_save(image, output_dir, "maribo_full_canvas.png")
				_save(image.get_region(Rect2i(panel.grow(12.0))), output_dir, "%s_frame0.png" % pet_id)
		_canvas.host = null
		_canvas.runtime = null
		host = null
		ProjectResourceLoader.clear_caches()
		if frame0_rect.size.x <= 0.0 or not has_union:
			_failures.append("%s guardian was not drawn (vacuous capture)" % pet_id)
			continue
		measured += 1
		var body_ratio := maxf(frame0_rect.size.x, frame0_rect.size.y) / maxf(1.0, enso_diameter)
		print(
			"guardian_enhance_panel_companion_scale_qa: pet=%s body=%.0fx%.0f body_enso_ratio=%.3f union=(%.0f,%.0f)-(%.0f,%.0f) top_clear=%.1f bottom_clear=%.1f"
			% [
				pet_id,
				frame0_rect.size.x,
				frame0_rect.size.y,
				body_ratio,
				union_rect.position.x - panel.position.x,
				union_rect.position.y - panel.position.y,
				union_rect.end.x - panel.position.x,
				union_rect.end.y - panel.position.y,
				union_rect.position.y - source_label_bottom,
				copy_top - union_rect.end.y,
			]
		)
		if body_ratio < MIN_BODY_ENSO_RATIO:
			_failures.append("%s body reads too small in the enso (%.3f < %.2f)" % [pet_id, body_ratio, MIN_BODY_ENSO_RATIO])
		if body_ratio > MAX_BODY_ENSO_RATIO:
			_failures.append("%s body overflows the enso (%.3f > %.2f)" % [pet_id, body_ratio, MAX_BODY_ENSO_RATIO])
		if union_rect.position.y < source_label_bottom + COPY_CLEARANCE:
			_failures.append("%s reaction reaches the title/source-label band" % pet_id)
		if union_rect.end.y > copy_top - COPY_CLEARANCE:
			_failures.append("%s reaction reaches the result copy band" % pet_id)
		if union_rect.position.x < panel.position.x or union_rect.end.x > panel.end.x:
			_failures.append("%s reaction leaves the panel horizontally" % pet_id)
	if not crops.is_empty():
		_save(_contact_sheet(crops), output_dir, "contact_sheet.png")
	print("guardian_enhance_panel_companion_scale_qa: panel=%s enso_diameter=%.1f measured=%d/%d dir=%s" % [
		str(panel),
		enso_diameter,
		measured,
		pet_ids.size(),
		output_dir,
	])
	if measured != pet_ids.size():
		_failures.append("measured %d of %d guardians" % [measured, pet_ids.size()])
	if _failures.is_empty():
		print("guardian_enhance_panel_companion_scale_qa: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _snapshot(pet_id: String, contract: Dictionary, frame: int) -> Dictionary:
	return {
		"active": true,
		"phase": "reaction",
		"pet_id": pet_id,
		"roll_progress": 1.0,
		"phase_progress": 0.5,
		"phase_elapsed": 1.0,
		"reaction_active": true,
		"animation_frame": frame,
		"animation_contract": contract,
		"feedback_text": "방어율 증가 +8%",
		"result": {
			"trigger_source_label": "수호령 흡수",
			"result_detail": {"kind": "stat", "stat_amount": 8.0, "stat_unit": "percent"},
		},
	}


func _render() -> Image:
	_canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	return _viewport.get_texture().get_image()


func _production_panel_rect() -> Rect2:
	var view := Vector2(VIEW_SIZE)
	var available := Vector2(
		maxf(1.0, minf(GuardianEnhanceHost.PANEL_MAX_SIZE.x, view.x - 36.0)),
		maxf(1.0, minf(GuardianEnhanceHost.PANEL_MAX_SIZE.y, view.y - 56.0))
	)
	var size := Vector2(available.x, available.x / GuardianEnhanceHost.PANEL_IMAGE_ASPECT)
	if size.y > available.y:
		size = Vector2(available.y * GuardianEnhanceHost.PANEL_IMAGE_ASPECT, available.y)
	return Rect2((view - size) * 0.5, size)


func _diff_bounds(image: Image, baseline: Image, area: Rect2) -> Rect2:
	var x0 := int(area.position.x)
	var y0 := int(area.position.y)
	var x1 := int(area.end.x)
	var y1 := int(area.end.y)
	var min_x := x1
	var min_y := y1
	var max_x := -1
	var max_y := -1
	for y in range(y0, y1):
		for x in range(x0, x1):
			var a := image.get_pixel(x, y)
			var b := baseline.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > DIFF_THRESHOLD:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if max_x < 0:
		return Rect2()
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x + 1, max_y - min_y + 1))


func _contact_sheet(crops: Array[Image]) -> Image:
	var cell := Vector2i(
		int(round(float(crops[0].get_width()) * CONTACT_SCALE)),
		int(round(float(crops[0].get_height()) * CONTACT_SCALE))
	)
	var rows := int(ceil(float(crops.size()) / float(CONTACT_COLUMNS)))
	var sheet := Image.create(cell.x * CONTACT_COLUMNS, cell.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.02, 0.03, 0.04, 1.0))
	for index in range(crops.size()):
		var scaled: Image = crops[index].duplicate() as Image
		scaled.convert(Image.FORMAT_RGBA8)
		scaled.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(
			scaled,
			Rect2i(Vector2i.ZERO, cell),
			Vector2i((index % CONTACT_COLUMNS) * cell.x, (index / CONTACT_COLUMNS) * cell.y)
		)
	return sheet


func _save(image: Image, output_dir: String, file_name: String) -> void:
	var path := "%s/%s" % [output_dir, file_name]
	if image == null or image.is_empty() or image.save_png(path) != OK:
		_failures.append("failed to save capture: %s" % path)
