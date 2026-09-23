extends SceneTree

# 엔딩 선택 확정 계약 실창 픽셀 QA (UI-001 idle/hover 쌍 + 지정 상태, UI-009 맞춤 확인).
#
# 헤드리스 스모크는 입력 계약을 봉인한다. 이 QA 는 생산 렌더러가 실제로 그 상태를 그리는지
# 픽셀로 본다: 평소(하산 선택) → 호버(더 오른다로 강조 이동) → 지정(더 오른다 눌림 + 하산
# 가라앉음 + 확인 문구). 각 단계가 해당 버튼 칸과 문구 줄에서 실제로 화소를 바꿨는지 재고,
# 캡처를 남겨 사람이 맞춤(UI-009)을 본다.
#
# 하네스는 ui007_node_modal_unified_button_smoke 와 같다: 실제 흐름 소유자를 상속한 ProbeFlow 가
# 국면 이름만 ENDING_CHOICE 로 주고, 그리기는 생산 tower_ascent_flow_renderer.draw() 를 탄다.
# 입력 경로 자체는 헤드리스 스모크가 봉인했으므로 여기선 상태만 주입한다.

const Renderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const FlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const OUTPUT_DIR := "res://.godot/codex_captures/ending_choice_confirm"
const VIEW := Vector2i(760, 750)
# 생산 레이아웃(tower_transition_presentation_renderer._draw_ending_choice)과 같은 칸.
const BUTTON_RECTS := [Rect2(158.0, 382.0, 444.0, 50.0), Rect2(158.0, 446.0, 444.0, 50.0)]
const PROMPT_RECT := Rect2(132.0, 532.0, 496.0, 22.0)
const LIT_DELTA := 12.0
const MIN_CHANGED := 120


class ProbeFlow:
	extends FlowOwner

	func is_active() -> bool:
		return true

	func get_phase_name() -> String:
		return "ENDING_CHOICE"


class ProbeCanvas:
	extends Node2D
	var renderer: Object
	var flow: Object

	func _draw() -> void:
		renderer.draw(self, flow)


var _failures: Array[String] = []
var _viewport: SubViewport
var _canvas: ProbeCanvas
var _flow: ProbeFlow
var _metrics: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		_expect(false, "capture requires a real Vulkan window")
		_finish()
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	_flow = ProbeFlow.new()
	var state: Object = _flow.get("_ending_state")
	state.reset()
	state.set("_judgment", "choice_required")
	state.set("_choice_required", true)
	_viewport = SubViewport.new()
	_viewport.size = VIEW
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	_canvas = ProbeCanvas.new()
	_canvas.renderer = Renderer.new()
	_canvas.flow = _flow
	_viewport.add_child(_canvas)
	root.size = VIEW

	for locale in ["ko", "en", "ru"]:
		LanguageSettings.set_test_locale_override(locale)
		await _run_locale(locale, state)
	LanguageSettings.set_test_locale_override("ko")

	_canvas.queue_free()
	_viewport.queue_free()
	await process_frame
	_finish()


func _run_locale(locale: String, state: Object) -> void:
	state.set("_selected_choice_index", 0)
	state.set("_armed_choice_index", -1)
	var idle := await _capture("%s_idle" % locale)
	state.set("_selected_choice_index", 1)
	var hover := await _capture("%s_hover" % locale)
	state.set("_armed_choice_index", 1)
	var armed := await _capture("%s_armed" % locale)
	if idle == null or hover == null or armed == null:
		_expect(false, "%s: capture failed" % locale)
		return
	# 호버: 강조가 하산 → 더 오른다로 옮겨 간다(두 칸 모두 바뀐다).
	var hover_continue := _changed(idle, hover, BUTTON_RECTS[1])
	var hover_descend := _changed(idle, hover, BUTTON_RECTS[0])
	_expect(hover_continue >= MIN_CHANGED, "%s: hover lights the 'climb higher' button (%d px)" % [locale, hover_continue])
	_expect(hover_descend >= MIN_CHANGED, "%s: hover releases the 'descend' button (%d px)" % [locale, hover_descend])
	# 지정: 눌린 버튼과 확인 문구가 바뀌고, 다른 버튼은 건드리지 않는다(레이아웃 흔들림 없음).
	var armed_continue := _changed(hover, armed, BUTTON_RECTS[1])
	var armed_descend := _changed(hover, armed, BUTTON_RECTS[0])
	var armed_prompt := _changed(hover, armed, PROMPT_RECT)
	_expect(armed_continue >= MIN_CHANGED, "%s: arming presses the chosen button (%d px)" % [locale, armed_continue])
	_expect(armed_descend == 0, "%s: arming leaves the other button untouched (%d px)" % [locale, armed_descend])
	_expect(armed_prompt >= MIN_CHANGED, "%s: arming swaps the prompt to its confirm copy (%d px)" % [locale, armed_prompt])
	# 반증: 같은 상태를 두 번 찍으면 변화가 0 이어야 한다(측정이 캡처 잡음을 세지 않음).
	var repeat := await _capture("%s_armed_repeat" % locale, false)
	var noise := _changed(armed, repeat, Rect2(Vector2.ZERO, Vector2(VIEW)))
	_expect(noise == 0, "%s: identical state recaptures with zero changed pixels (%d)" % [locale, noise])
	_metrics.append("%s hover(continue=%d descend=%d) armed(continue=%d descend=%d prompt=%d) noise=%d" % [
		locale, hover_continue, hover_descend, armed_continue, armed_descend, armed_prompt, noise,
	])


func _capture(label: String, save: bool = true) -> Image:
	_canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	if image != null and save:
		image.save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUTPUT_DIR, label]))
	return image


func _changed(before: Image, after: Image, rect: Rect2) -> int:
	var count := 0
	var x0 := maxi(0, int(rect.position.x))
	var y0 := maxi(0, int(rect.position.y))
	var x1 := mini(mini(before.get_width(), after.get_width()), int(rect.end.x))
	var y1 := mini(mini(before.get_height(), after.get_height()), int(rect.end.y))
	for y in range(y0, y1):
		for x in range(x0, x1):
			var a: Color = before.get_pixel(x, y)
			var b: Color = after.get_pixel(x, y)
			var delta := 255.0 * maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b))
			if delta >= LIT_DELTA:
				count += 1
	return count


func _finish() -> void:
	for line in _metrics:
		print("tower_ascent_ending_choice_confirm_vulkan_qa: " + line)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("tower_ascent_ending_choice_confirm_vulkan_qa: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("tower_ascent_ending_choice_confirm_vulkan_qa: " + label)
