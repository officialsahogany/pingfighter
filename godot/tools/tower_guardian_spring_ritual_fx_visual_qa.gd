extends SceneTree

# CF 실창 Vulkan 픽셀 QA — 수호의 샘터 의식 절차 FX.
# 같은 의식 시각을 두 번 그린다. 한 번은 FX 라우트를 끊은 즉시모드 기준선,
# 한 번은 조각+셰이더+파티클+트윈 호스트가 붙은 실제 화면. 둘의 픽셀 차이가
# 곧 이번 배치가 실제로 더한 빛이다.

const PresentationState := preload(
	"res://scripts/tower_ascent/tower_guardian_spring_presentation_state.gd"
)
const FlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const AssetCatalog := preload(
	"res://scripts/tower_ascent/tower_guardian_spring_presentation_asset_catalog.gd"
)
const ModalLocalization := preload("res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd")
const Language := preload("res://scripts/core/language_settings.gd")

const VIEW_SIZE := Vector2i(760, 750)
const RENDER_SIZE := Vector2i(950, 938)
const ACQUISITION_TARGET := Vector2(380.0, 690.0)
const BACKDROP := Color(0.024, 0.075, 0.068)
const OUTPUT_DIR := "res://.godot/codex_captures/tower_guardian_spring_ritual_fx"
const SETTLE_SEC := 0.42
const PIXEL_EPSILON := 3

var _failures: Array[String] = []
var _viewport: SubViewport = null
var _canvas: Node2D = null


class SpringCanvas:
	extends Node2D

	var renderer: Object = null
	var presentation: Dictionary = {}
	var model: Dictionary = {}
	var render_context: Dictionary = {}

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), BACKDROP, true)
		if renderer == null or presentation.is_empty():
			return
		# 생산 진입점 그대로. 승인된 배경 · 조각상 · 의식 조각 위에 절차 FX 가
		# 얹히는 실제 플레이어 화면을 찍는다.
		renderer.call(
			"_draw_guardian_spring_presentation",
			self,
			model,
			presentation,
			render_context
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("guardian spring ritual FX QA requires a real window")
	if RenderingServer.get_rendering_device() == null:
		_fail("guardian spring ritual FX QA requires a Vulkan rendering device")
	if not _failures.is_empty():
		_finish()
		return

	_viewport = SubViewport.new()
	_viewport.size = RENDER_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	_canvas = SpringCanvas.new()
	_canvas.scale = Vector2(1.25, 1.25)
	_canvas.renderer = FlowRenderer.new()
	var bundle: Dictionary = AssetCatalog.new().prewarm_all()
	_expect(
		bool(bundle.get("ready", false)),
		"the approved Guardian Spring scene bundle prewarms for the capture"
	)
	_canvas.render_context = {"guardian_spring_presentation_assets": bundle}
	_viewport.add_child(_canvas)
	var preview := TextureRect.new()
	preview.texture = _viewport.get_texture()
	preview.size = Vector2(RENDER_SIZE)
	root.add_child(preview)
	root.content_scale_size = RENDER_SIZE

	var state: Object = PresentationState.new()
	state.prewarm_ritual_fx()
	var status: Dictionary = state.get_ritual_fx_status()
	_expect(bool(status.get("route_ready", false)), "the procedural FX route prewarms before capture")
	_expect(
		int(status.get("shader_material_count", 0)) == 11
		and int(status.get("particle_layer_count", 0)) == 4,
		"the capture runs against the full eleven-material four-particle recipe"
	)
	var host: Node2D = state.get_ritual_fx_host()

	# 기준선: 라우트를 끊어 즉시모드 겹만 남긴다.
	host.set_force_resource_failure_for_tests(true)
	_begin_palm(state)
	var baseline: Image = await _capture(state, 0.9)
	host.set_force_resource_failure_for_tests(false)
	state.close_scene()

	# 본선: 손바닥 3.4초 상승 -> 0.4초 계시 -> 수락 -> 3.0초 흡수 -> 착탄.
	_begin_palm(state)
	var start_immediate: Image = await _capture(state, 0.0, 0.0)
	var ascend: Image = await _capture(state, 0.9)
	var ascend_late: Image = await _capture(state, 2.0)
	var reveal: Image = await _capture(state, 0.6)
	_expect(
		str(state.get_debug_state().get("phase", "")) == "reveal",
		"3.5s of the approved 3.8s palm window lands on the reveal flash"
	)
	var confirm_hold: Image = await _capture(state, 0.45)
	_expect(
		str(state.get_debug_state().get("phase", "")) == "confirm",
		"the remaining reveal time hands the frame to the owned confirmation"
	)
	# Same production CONFIRM frame, with only the detached host hidden.
	host.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var confirm_without_fx := _viewport.get_texture().get_image()
	host.visible = true
	var panel: Rect2 = _canvas.presentation.get("confirmation_panel_rect", Rect2())
	var question := Rect2i(_canvas.global_transform * Rect2(panel.position + Vector2(20, 35), Vector2(panel.size.x - 40, 32)))
	_expect(confirm_hold.get_size() == RENDER_SIZE, "non-unit canvas scale uses actual framebuffer capture dimensions")
	var confirm_delta := _region_mean_difference(confirm_hold, confirm_without_fx, question)
	var contrast := _question_contrast(confirm_hold, question)
	_expect(confirm_delta < 0.02, "CONFIRM question FX contribution < 0.02 (actual=%f)" % confirm_delta)
	_expect(contrast >= 4.5, "CONFIRM question contrast >= 4.5 (actual=%f)" % contrast)
	host.set_confirmation_clip_disabled_for_tests(true)
	var confirm_reverse: Image = await _capture(state, 0.0, 0.0)
	var reverse_delta := _region_mean_difference(confirm_reverse, confirm_without_fx, question)
	_expect(reverse_delta >= 0.02, "clip-disabled counterproof must violate the 0.02 gate (actual=%f)" % reverse_delta)
	host.set_confirmation_clip_disabled_for_tests(false)
	await _capture(state, 0.0, 0.0)
	print("FB24_E2_PIXELS mean=%f contrast=%f reverse_mean=%f" % [confirm_delta, contrast, reverse_delta])
	_expect(bool(state.confirm_palm_absorption(true)), "the capture accepts the soul summon")
	var absorb: Image = await _capture(state, 1.4)
	var impact: Image = await _capture(state, 1.8)
	var after: Image = null
	await _capture(state, 0.5)
	var completed: Dictionary = state.take_completed_action()
	_expect(
		str(completed.get("id", "")) == "guardian_spring:palm",
		"the captured ritual still dispatches its transaction"
	)
	after = await _capture(state, 0.0)
	# 은퇴 증명은 같은 위상끼리 비교해야 한다. 완료 후 위상은 menu 라서 의식
	# 기준선과는 애초에 그리는 가지가 다르다. 같은 menu 프레임을 라우트만 끊어
	# 한 장 더 찍고, 그 차이가 0 에 수렴하는지를 본다.
	host.set_force_resource_failure_for_tests(true)
	var after_without_route: Image = await _capture(state, 0.0)
	host.set_force_resource_failure_for_tests(false)

	for image_value in [
		baseline,
		ascend,
		ascend_late,
		reveal,
		confirm_hold,
		absorb,
		impact,
		after,
		after_without_route,
	]:
		if image_value == null:
			_fail("every capture stage must produce an image")
			_finish()
			return
		(image_value as Image).convert(Image.FORMAT_RGBA8)

	var added := _changed_pixels(ascend, baseline)
	_expect(
		added > 20000,
		"the procedural FX host must add a large lit area over the immediate-mode base (added=%d)" % added
	)
	var retired := _changed_pixels(after, after_without_route)
	_expect(
		retired < 400,
		(
			"a retired host must contribute no pixels; the same menu frame with the "
			+ "route cut has to be identical (retired=%d)"
		) % retired
	)
	var host_status: Dictionary = state.get_ritual_fx_status()
	_expect(
		not bool(host_status.get("active", true)) and not bool(host_status.get("visible", true)),
		"the capture ends with the host retired"
	)
	_expect(
		int(host_status.get("burst_fire_count", 0)) == 2,
		"reveal and impact each fired the burst layer exactly once"
	)

	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create the guardian spring ritual FX capture directory")
	else:
		var panels := {
			"fb24_e1_start_first_frames": start_immediate,
			"fb24_e1_origin_128": start_immediate.get_region(Rect2i(0, 0, 128, 128)),
			"fb24_e2_confirm_on": confirm_hold,
			"fb24_e2_confirm_off": confirm_without_fx,
			"fb24_e2_confirm_diff": _difference_image(confirm_hold, confirm_without_fx),
			"fb24_e2_clip_disabled_reverse": confirm_reverse,
			"00_baseline_immediate_only": baseline,
			"01_ascend_early": ascend,
			"02_ascend_late": ascend_late,
			"03_reveal_burst": reveal,
			"04_confirm_hold": confirm_hold,
			"05_absorb_converge": absorb,
			"06_impact": impact,
			"07_after_completion": after,
		}
		for panel_name in panels.keys():
			var path := output_dir.path_join("%s_vulkan.png" % str(panel_name))
			_expect(
				(panels[panel_name] as Image).save_png(path) == OK,
				"%s capture must save" % str(panel_name)
			)
		var sheet := _build_contact_sheet([
			baseline, ascend, ascend_late, reveal, confirm_hold, absorb, impact, after
		])
		var sheet_path := output_dir.path_join("contact_sheet_vulkan.png")
		_expect(sheet.save_png(sheet_path) == OK, "contact sheet must save")
		print("[GuardianSpringRitualFxQA] evidence=%s" % sheet_path)
	print(
		"[GuardianSpringRitualFxQA] ADDED_PIXELS=%d RETIRED_PIXELS=%d BURSTS=%d VULKAN=true"
		% [added, retired, host_status.get("burst_fire_count", 0)]
	)
	_finish()


func _begin_palm(state: Object) -> void:
	state.configure(true, ACQUISITION_TARGET)
	_expect(bool(state.reveal_menu()), "capture fixture reveals the spring menu")
	_expect(
		bool(state.begin_ritual({
			"id": "guardian_spring:palm",
			"label": "손바닥을 대본다",
			"enabled": true,
			"payload": {"operation": "palm", "cost": 0},
		})),
		"capture fixture starts the palm ritual"
	)


func _capture(state: Object, advance_sec: float, settle_sec: float = SETTLE_SEC) -> Image:
	if advance_sec > 0.0:
		state.advance(advance_sec)
	_canvas.presentation = state.build_visual_model([], Vector2(VIEW_SIZE))
	# Match NodeModalState's production localization enrichment, including real glyphs.
	_canvas.presentation["confirmation_question"] = ModalLocalization.text(ModalLocalization.KEY_SPRING_PALM_CONFIRM)
	_canvas.presentation["confirmation_no_text"] = Language.translate("main_menu.no")
	_canvas.presentation["confirmation_yes_text"] = Language.translate("main_menu.yes")
	_canvas.model = {
		"view_size": Vector2(VIEW_SIZE),
		"content_scale": 1.0,
		"content_offset": Vector2.ZERO,
		"title": "수호의 샘터",
		"gold_text": "1,240",
		"muhon_text": "12",
		"status_text": "",
		"actions": [],
		"action_rects": [],
		"interaction_visuals": [],
		"selected_index": 0,
		"hovered_index": -1,
	}
	_canvas.queue_redraw()
	# 파티클은 실제 경과 시간으로만 전진한다. 셰이더/트윈도 같은 창에서 돈다.
	await create_timer(settle_sec).timeout
	_canvas.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return _viewport.get_texture().get_image()


func _region_mean_difference(actual: Image, baseline: Image, region: Rect2i) -> float:
	var total := 0.0
	var bounds := region.intersection(Rect2i(Vector2i.ZERO, actual.get_size()))
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var a := actual.get_pixel(x, y)
			var b := baseline.get_pixel(x, y)
			total += (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) / 3.0
	return total / maxf(1, bounds.get_area())


func _question_contrast(actual: Image, region: Rect2i) -> float:
	var foreground := 0.0
	var background := 1.0
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var pixel := actual.get_pixel(x, y).srgb_to_linear()
			var luminance := pixel.r * 0.2126 + pixel.g * 0.7152 + pixel.b * 0.0722
			foreground = maxf(foreground, luminance)
			background = minf(background, luminance)
	return (foreground + 0.05) / (background + 0.05)


func _difference_image(actual: Image, baseline: Image) -> Image:
	var result := Image.create(actual.get_width(), actual.get_height(), false, Image.FORMAT_RGBA8)
	for y in range(actual.get_height()):
		for x in range(actual.get_width()):
			var a := actual.get_pixel(x, y)
			var b := baseline.get_pixel(x, y)
			result.set_pixel(x, y, Color(absf(a.r - b.r), absf(a.g - b.g), absf(a.b - b.b), 1))
	return result


func _changed_pixels(actual: Image, baseline: Image) -> int:
	if actual == null or baseline == null or actual.get_size() != baseline.get_size():
		_fail("pixel comparison needs two equally sized captures")
		return 0
	var changed := 0
	for y in range(actual.get_height()):
		for x in range(actual.get_width()):
			var a := actual.get_pixel(x, y)
			var b := baseline.get_pixel(x, y)
			var delta := maxi(
				absi(int(round(a.r * 255.0)) - int(round(b.r * 255.0))),
				maxi(
					absi(int(round(a.g * 255.0)) - int(round(b.g * 255.0))),
					absi(int(round(a.b * 255.0)) - int(round(b.b * 255.0)))
				)
			)
			if delta > PIXEL_EPSILON:
				changed += 1
	return changed


func _build_contact_sheet(images: Array) -> Image:
	var columns := 4
	var rows := int(ceil(float(images.size()) / float(columns)))
	var cell := Vector2i(VIEW_SIZE.x / 2, VIEW_SIZE.y / 2)
	var sheet := Image.create(
		cell.x * columns,
		cell.y * maxi(1, rows),
		false,
		Image.FORMAT_RGBA8
	)
	sheet.fill(Color(0.02, 0.03, 0.03, 1.0))
	for index in range(images.size()):
		var source: Image = (images[index] as Image).duplicate()
		source.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(
			source,
			Rect2i(Vector2i.ZERO, cell),
			Vector2i((index % columns) * cell.x, int(index / columns) * cell.y)
		)
	return sheet


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _fail(message: String) -> void:
	_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("tower_guardian_spring_ritual_fx_visual_qa: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
