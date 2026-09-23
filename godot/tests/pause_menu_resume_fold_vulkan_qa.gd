extends SceneTree

# 일시정지 재개 접힘 + 설정 페이지 앵커 실창 픽셀 QA (화면 전환 연출 조사 2026-09-23 §5-1).
#
# 헤드리스 스모크는 시계와 곡선을 봉인한다. 이 QA 는 생산 PauseMenuOverlay.draw() 가 그 시계로
# 실제 화면을 바꾸는지 본다.
#   A. 재개 접힘: 정착한 본판 → 접힘 25%/50%/75% → 끝. 각 단계가 본판 화소를 점점 더 많이 바꾸고
#      (단조 증가), 끝나면 아무것도 그리지 않는다.
#   B. 설정 페이지(전투 경로): 본판이 1초 떠 있은 뒤 설정으로 들어간 첫 프레임이 정착한 설정
#      페이지와 달라야 한다(0.18초 grow·슬라이드가 실제로 보인다). 전에는 첫 프레임이 이미 정착 상태.
# 반증: 같은 상태를 두 번 찍은 변화는 0 이어야 한다.

const PauseMenuOverlay := preload("res://scripts/hud/pause_menu_overlay.gd")
const PauseMenuContentCatalog := preload("res://scripts/hud/pause_menu_content_catalog.gd")

const OUTPUT_DIR := "res://.godot/codex_captures/pause_menu_resume_fold"
const VIEW := Vector2i(760, 750)
const LIT_DELTA := 12.0


class ProbeCanvas:
	extends Node2D
	var menu: Object

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(760, 750)), Color(0.18, 0.2, 0.24), true)
		if menu != null:
			menu.draw(self, null, null, Vector2(760, 750))


var _failures: Array[String] = []
var _viewport: SubViewport
var _canvas: ProbeCanvas
var _metrics: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		_expect(false, "capture requires a real Vulkan window")
		_finish()
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	_viewport = SubViewport.new()
	_viewport.size = VIEW
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	_canvas = ProbeCanvas.new()
	_viewport.add_child(_canvas)
	root.size = VIEW
	await _resume_fold_leg()
	await _options_anchor_leg()
	_canvas.queue_free()
	_viewport.queue_free()
	await process_frame
	_finish()


func _resume_fold_leg() -> void:
	var menu := PauseMenuOverlay.new()
	_canvas.menu = menu
	menu.open()
	for _frame in range(20):
		menu.update(0.05)
	var settled := await _capture("fold_0_settled")
	var repeat := await _capture("fold_0_settled_repeat", false)
	var noise := _changed(settled, repeat)
	_expect(noise == 0, "fold: identical settled state recaptures with zero changed pixels (%d)" % noise)
	menu.close_animated()
	_expect(menu.is_closing(), "fold: resume starts a fold")
	var previous := 0
	var steps := [0.05, 0.05, 0.05]
	var labels := ["fold_1_q1", "fold_2_mid", "fold_3_q3"]
	for index in range(steps.size()):
		menu.update(float(steps[index]))
		var image := await _capture(labels[index])
		var changed := _changed(settled, image)
		_metrics.append("%s changed=%d time=%.3f" % [labels[index], changed, float(menu.animation_time)])
		_expect(changed > previous, "fold: %s changes more of the panel than the previous step (%d > %d)" % [labels[index], changed, previous])
		previous = changed
	for _frame in range(4):
		menu.update(0.05)
	_expect(not menu.is_active(), "fold: the fold ends in a real close")
	var closed := await _capture("fold_4_closed")
	var background_only := _canvas_background_only()
	var residue := _changed(closed, background_only)
	_expect(residue == 0, "fold: a closed menu leaves no pixels behind (%d)" % residue)


func _options_anchor_leg() -> void:
	var menu := PauseMenuOverlay.new()
	_canvas.menu = menu
	menu.open()
	for _frame in range(20):
		menu.update(0.05)
	menu.call("_activate_entry", PauseMenuContentCatalog.MENU_OPTIONS, null, null)
	var first := await _capture("options_0_first_frame")
	menu.update(0.3)
	var settled := await _capture("options_1_settled")
	var growth := _changed(first, settled)
	_metrics.append("options first->settled changed=%d" % growth)
	_expect(growth >= 400, "options: the first frame differs from the settled page (the grow/slide is visible) (%d)" % growth)


var _background_image: Image = null


func _canvas_background_only() -> Image:
	if _background_image == null:
		_background_image = Image.create(VIEW.x, VIEW.y, false, Image.FORMAT_RGBA8)
		_background_image.fill(Color(0.18, 0.2, 0.24))
	return _background_image


func _capture(label: String, save: bool = true) -> Image:
	_canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	if image != null:
		image.convert(Image.FORMAT_RGBA8)
		if save:
			image.save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUTPUT_DIR, label]))
	return image


func _changed(before: Image, after: Image) -> int:
	if before == null or after == null:
		return -1
	var count := 0
	var width := mini(before.get_width(), after.get_width())
	var height := mini(before.get_height(), after.get_height())
	for y in range(0, height, 2):
		for x in range(0, width, 2):
			var a: Color = before.get_pixel(x, y)
			var b: Color = after.get_pixel(x, y)
			if 255.0 * maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b)) >= LIT_DELTA:
				count += 1
	return count


func _finish() -> void:
	for line in _metrics:
		print("pause_menu_resume_fold_vulkan_qa: " + line)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("pause_menu_resume_fold_vulkan_qa: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("pause_menu_resume_fold_vulkan_qa: " + label)
