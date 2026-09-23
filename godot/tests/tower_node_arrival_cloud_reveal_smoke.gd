extends SceneTree

# 노드 도착 구름 걷힘 봉인 (화면 전환 연출 조사 2026-09-23 §5-1).
#
#  1. 시계: begin 이 표시 시계를 0 으로 세우고 update 가 가림 진행도와 같은 delta 로 흘린다.
#     종전 가림 계약(0.05초에 0.2, 0.25초에 1.0)은 그대로이고 표시 시계는 가림이 끝난 뒤
#     꼬리(TOTAL_SEC)까지 이어진다. QA 세터는 두 시계를 같은 시점에 맞추고 1.0 은 정착이다.
#     reset 과 begin_map_transition 은 도착 연출을 끝낸다.
#  2. 곡선: 첫 프레임은 검은 막 1.0, 두 둑은 대칭으로 단조롭게 벌어지고, 0.25초에 가운데
#     3/5 이상이 트이고, 끝에서는 가장자리까지 화면 밖이며 둑 알파가 0 이다.
#  3. 생산 경로: 실제 BattleSceneDrawer 가 NODE_MODAL 프레임에 flow.draw_fullscreen_fade 를
#     부르고, 그 안에서 지도 구름 텍스처로 둑과 앞 구름을 그린다(영수증). 틱은 생산
#     update_selective 로 흘린다.
#  4. 반대 다리: 텍스처가 프리웜되지 않았으면 구름을 그리지 않고 종전 검은 막으로 떨어진다.
#     지도 오버레이 닫힘 페이드, NODE_MODAL 이 아닌 국면, 꼬리가 끝난 뒤에도 그리지 않는다.

const Reveal := preload("res://scripts/tower_ascent/tower_node_arrival_cloud_reveal.gd")
const FadeState := preload("res://scripts/tower_ascent/tower_ascent_transition_fade_state.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Fixture := preload("res://tests/support/ember_top_bar_over_surface_fixture.gd")

const LEG_COUNT := 4

var _failures: Array[String] = []
# 다리 하나가 스크립트 오류로 중단되면 단언 0건인 채 ok 가 찍힌다(GRT-040). 끝까지 간 다리만 센다.
var _legs_completed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_clock_contract()
	_curve_contract()
	await _production_draw_path()
	await _missing_texture_falls_back()
	if _legs_completed != LEG_COUNT:
		_failures.append("tower_node_arrival_cloud_reveal_smoke: only %d of %d legs completed (a leg aborted)" % [_legs_completed, LEG_COUNT])
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("tower_node_arrival_cloud_reveal_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _clock_contract() -> void:
	var state: Object = FadeState.new()
	_expect(not Reveal.is_running(float(state.get_node_arrival_elapsed_sec())), "clock: idle before any arrival")
	state.begin_node_modal_fade()
	_expect(is_zero_approx(float(state.get_node_arrival_elapsed_sec())), "clock: begin starts the arrival reveal at 0")
	_expect(is_zero_approx(float(state.get_node_modal_fade_progress())), "clock: begin still covers the old fade at 0")
	state.update_node_modal_fade(0.05)
	_expect(is_equal_approx(float(state.get_node_modal_fade_progress()), 0.2), "clock: the old 0.25s cover contract is unchanged (0.05s -> 0.2)")
	_expect(is_equal_approx(float(state.get_node_arrival_elapsed_sec()), 0.05), "clock: the display clock moves with the same delta")
	for _step in range(4):
		state.update_node_modal_fade(0.05)
	_expect(is_equal_approx(float(state.get_node_modal_fade_progress()), 1.0), "clock: the cover still completes at 0.25s")
	var tail := float(state.get_node_arrival_elapsed_sec())
	_expect(is_equal_approx(tail, 0.25) and Reveal.is_running(tail), "clock: the display tail keeps running after the cover completes (%.3f)" % tail)
	var guard := 0
	while Reveal.is_running(float(state.get_node_arrival_elapsed_sec())) and guard < 100:
		state.update_node_modal_fade(0.05)
		guard += 1
	var finished := float(state.get_node_arrival_elapsed_sec())
	_expect(not Reveal.is_running(finished) and finished < Reveal.TOTAL_SEC + 0.051, "clock: the tail ends right after TOTAL_SEC (%.3f)" % finished)

	state.set_node_modal_fade_progress_for_qa(0.4)
	_expect(is_equal_approx(float(state.get_node_arrival_elapsed_sec()), 0.4 * Tuning.TEMP_NODE_MODAL_FADE_IN_SEC), "clock: the QA setter maps cover progress onto the same real-time point")
	state.set_node_modal_fade_progress_for_qa(1.0)
	_expect(not Reveal.is_running(float(state.get_node_arrival_elapsed_sec())), "clock: QA progress 1.0 is the settled screen (no tail)")
	state.set_node_modal_fade_progress_for_qa(0.0)
	_expect(is_zero_approx(float(state.get_node_arrival_elapsed_sec())), "clock: QA progress 0.0 is the first arrival frame")

	state.capture_node_arrival_textures({"probe": true})
	state.reset()
	_expect(not Reveal.is_running(float(state.get_node_arrival_elapsed_sec())), "clock: reset ends the arrival reveal")
	_expect(not state.has_captured_node_arrival_textures() and state.get_node_arrival_textures().is_empty(), "clock: reset drops the captured texture refs")
	state.begin_node_modal_fade()
	state.capture_node_arrival_textures({"probe": true})
	state.begin_map_transition()
	_expect(not Reveal.is_running(float(state.get_node_arrival_elapsed_sec())), "clock: a new map transition ends the arrival reveal")
	_expect(not state.has_captured_node_arrival_textures(), "clock: a new map transition drops the captured texture refs")
	state.begin_node_modal_fade()
	_expect(not state.has_captured_node_arrival_textures(), "clock: every arrival captures its textures afresh")
	_legs_completed += 1


func _curve_contract() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2(1334, 750))
	_expect(is_equal_approx(Reveal.veil_alpha(0.0), 1.0), "curve: the first frame is the opaque black veil")
	_expect(is_zero_approx(Reveal.veil_alpha(Reveal.VEIL_END_RATIO)), "curve: the veil is gone after its short lift")
	_expect(is_equal_approx(Reveal.top_edge_y(rect, 0.0), rect.get_center().y) and is_equal_approx(Reveal.bottom_edge_y(rect, 0.0), rect.get_center().y), "curve: both banks start closed at the center")
	var previous_top := INF
	var previous_bottom := -INF
	var monotonic := true
	var symmetric := true
	for step in range(0, 21):
		var s := float(step) / 20.0
		var top := Reveal.top_edge_y(rect, s)
		var bottom := Reveal.bottom_edge_y(rect, s)
		if step > 0 and (top >= previous_top or bottom <= previous_bottom):
			monotonic = false
		if absf((top + bottom) * 0.5 - rect.get_center().y) > 0.001:
			symmetric = false
		previous_top = top
		previous_bottom = bottom
	_expect(monotonic, "curve: the banks part monotonically")
	_expect(symmetric, "curve: the banks part symmetrically about the center")
	var cover_end := Tuning.TEMP_NODE_MODAL_FADE_IN_SEC / Reveal.TOTAL_SEC
	var cover_fringe_end := Reveal.top_edge_y(rect, cover_end) + Reveal.fringe_height(rect)
	_expect(cover_fringe_end < rect.position.y + rect.size.y * 0.20, "curve: when the old cover would finish (0.25s) only the top/bottom fifth still holds fringe (%.1f)" % cover_fringe_end)
	_expect(Reveal.top_edge_y(rect, 1.0) + Reveal.fringe_height(rect) <= rect.position.y + 0.5, "curve: at the end the fringe has fully left the screen")
	_expect(Reveal.bottom_edge_y(rect, 1.0) - Reveal.fringe_height(rect) >= rect.end.y - 0.5, "curve: at the end the bottom fringe has fully left the screen")
	_expect(is_zero_approx(Reveal.bank_alpha(1.0)) and is_equal_approx(Reveal.bank_alpha(Reveal.BANK_FADE_START_RATIO), 1.0), "curve: banks fade only in the tail")
	_expect(is_zero_approx(Reveal.light_envelope(0.0)) and is_zero_approx(Reveal.light_envelope(1.0)) and Reveal.light_envelope(0.2) > 0.5, "curve: the seam light rises early and is gone at the end")
	_legs_completed += 1


func _production_draw_path() -> void:
	var fixture := Fixture.new()
	var flow: Object = fixture.flow
	var prewarm: Dictionary = flow.call("_prewarm_map_scroll_assets")
	_expect(bool(prewarm.get("ready", false)), "production: the tower map cloud textures prewarm")
	fixture.open_modal("shop", 1.0, "qa:arrival-shop")
	var canvas := Fixture.ScreenCanvas.new()
	canvas.fixture = fixture
	canvas.view_size = Vector2(1334, 750)
	root.add_child(canvas)
	var fade_state: Object = flow.get("_transition_fade_state")
	await _render(canvas)
	var settled_serial := int(Reveal.get_last_draw_receipt().get("serial", 0))
	await _render(canvas)
	_expect(int(Reveal.get_last_draw_receipt().get("serial", 0)) == settled_serial, "production: a settled node modal draws no reveal")

	# 생산 도착(tower_ascent_flow_ending_progress: _phase=NODE_MODAL -> _open_node_modal -> begin_node_modal_fade).
	fade_state.begin_node_modal_fade()
	await _render(canvas)
	var first: Dictionary = Reveal.get_last_draw_receipt()
	_expect(int(first.get("serial", 0)) > settled_serial, "production: the arrival frame goes through the cloud reveal")
	_expect(is_equal_approx(float(first.get("veil_alpha", 0.0)), 1.0) and int(first.get("quad_count", -1)) == 0, "production: the arrival frame is the opaque veil only, continuing the map fade-out")
	_expect(fade_state.has_captured_node_arrival_textures() and fade_state.get_node_arrival_textures().size() == Reveal.TEXTURE_KEYS.size(), "production: the arrival captures all five prewarmed cloud textures once")

	flow.update_selective(0.10)
	await _render(canvas)
	var mid: Dictionary = Reveal.get_last_draw_receipt()
	var view := canvas.get_viewport_rect()
	_expect(int(mid.get("quad_count", 0)) >= 8, "production: mid reveal draws both cloud banks (%d quads)" % int(mid.get("quad_count", 0)))
	_expect(int(mid.get("motif_count", 0)) >= 2, "production: front swirl clouds ride the parting edges (%d)" % int(mid.get("motif_count", 0)))
	_expect(float(mid.get("veil_alpha", 1.0)) < 0.001, "production: the black veil is gone mid reveal")
	_expect(float(mid.get("light_alpha", 0.0)) > 0.05, "production: light leaks through the parting seam")
	var mid_center := (float(mid.get("top_edge_y", 0.0)) + float(mid.get("bottom_edge_y", 0.0))) * 0.5
	_expect(absf(mid_center - view.get_center().y) < 0.5, "production: the banks part around the real viewport center")
	_expect(float(flow.get_fullscreen_fade_alpha()) > 0.0, "production: the old cover clock is still mid-way at 0.10s")

	flow.update_selective(0.20)
	await _render(canvas)
	var tail: Dictionary = Reveal.get_last_draw_receipt()
	_expect(is_zero_approx(float(flow.get_fullscreen_fade_alpha())), "production: the old cover reports clear at 0.30s")
	_expect(int(tail.get("serial", 0)) > int(mid.get("serial", 0)) and float(tail.get("bank_alpha", 0.0)) > 0.9, "production: the parted banks keep receding in the display tail")

	# 반대 다리 둘. 각각 뒤에 같은 시점의 양성 렌더를 붙여 공허 통과를 막는다.
	var closing_serial := int(tail.get("serial", 0))
	flow.set("_map_overlay_closing", true)
	await _render(canvas)
	_expect(int(Reveal.get_last_draw_receipt().get("serial", 0)) == closing_serial, "negative: the map overlay closing fade keeps the old black cover")
	flow.set("_map_overlay_closing", false)
	flow.set("_phase", flow.PHASE_ROUTE_AIM)
	await _render(canvas)
	_expect(int(Reveal.get_last_draw_receipt().get("serial", 0)) == closing_serial, "negative: a non NODE_MODAL phase draws no arrival reveal")
	flow.set("_phase", flow.PHASE_NODE_MODAL)
	await _render(canvas)
	_expect(int(Reveal.get_last_draw_receipt().get("serial", 0)) > closing_serial, "negative legs are not vacuous: the same tail frame draws again once restored")

	flow.update_selective(0.35)
	var done_serial := int(Reveal.get_last_draw_receipt().get("serial", 0))
	await _render(canvas)
	_expect(int(Reveal.get_last_draw_receipt().get("serial", 0)) == done_serial, "production: nothing is drawn once the tail has ended")
	_expect(not Reveal.is_running(float(fade_state.get_node_arrival_elapsed_sec())), "production: the tail ends on the production tick")
	fixture.close()
	canvas.queue_free()
	await process_frame
	_legs_completed += 1


func _missing_texture_falls_back() -> void:
	var fixture := Fixture.new()
	var flow: Object = fixture.flow
	fixture.open_modal("shop", 1.0, "qa:arrival-fallback")
	var canvas := Fixture.ScreenCanvas.new()
	canvas.fixture = fixture
	canvas.view_size = Vector2(1334, 750)
	root.add_child(canvas)
	var fade_state: Object = flow.get("_transition_fade_state")
	fade_state.begin_node_modal_fade()
	flow.update_selective(0.10)
	var before := int(Reveal.get_last_draw_receipt().get("serial", 0))
	await _render(canvas)
	_expect(int(Reveal.get_last_draw_receipt().get("serial", 0)) == before, "fallback: without prewarmed map clouds the reveal draws nothing (old black cover draws)")
	_expect(fade_state.has_captured_node_arrival_textures() and fade_state.get_node_arrival_textures().is_empty(), "fallback: the missing textures are looked up once per arrival, not every frame")
	_expect(float(flow.get_fullscreen_fade_alpha()) > 0.5, "fallback: the old cover is what remains to draw")
	fixture.close()
	canvas.queue_free()
	await process_frame
	_legs_completed += 1


func _render(canvas: Node2D) -> void:
	canvas.queue_redraw()
	await process_frame
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append("tower_node_arrival_cloud_reveal_smoke: " + message)
