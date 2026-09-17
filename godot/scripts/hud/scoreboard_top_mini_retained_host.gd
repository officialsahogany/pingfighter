extends Node2D

const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const Layer := preload("res://scripts/hud/pillar_hud_retained_layer.gd")
const PART_INDICES := [
	[0, 1, 2, 6, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 32, 33, 35],
	[0, 1, 2, 6, 12, 13, 14, 28, 29, 30, 31, 32, 33, 34, 35],
	[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 28, 35],
]
const PART_NAMES := ["chrome", "hp", "score"]

# 상단 미니 스코어보드 리테인드 호스트.
#
# 미니 스코어보드는 정상 상태(스파클/듀스 애니메이션 없음)에서 픽셀 불변인데도
# 공유 필러 HUD 캔버스가 매 프레임 ~50개 프리미티브(크롬 + 7세그 숫자 + 콜론)를
# 즉시 드로우로 재발행하고 있었다(stage1.pillar.top_mini_scoreboard ~0.37ms/frame,
# 2026-07-23 S2 라이브 triage). CanvasItem은 드로우 커맨드를 리테인하므로 전용
# 자식 노드에 그리고, 상태 키가 바뀌거나(점수/듀스/스테이크/레이아웃/품질/스파클창
# 경계) 애니메이션 창(스파클 진행, 듀스 화염)일 때만 queue_redraw 한다.
# 드로우 자체는 기존 ScoreboardTopMiniRenderer.draw를 그대로 호출하므로 출력
# 픽셀은 즉시 경로와 동일하다(정확성-동일 위임 — 지오메트리 복제 없음).
#
# 전역 물리 보간 스폰-글라이드 트랩 준수: 이산 배치형 정지 오버레이 호스트는
# 생성 시 physics_interpolation_mode = OFF (docs/godot_runtime_traps.md).

# 스모크 직교 카운터: redraw 게이팅 계약을 엔진 draw 디스패치 없이 검증한다.
var draw_invocation_count: int = 0
var redraw_request_count: int = 0
var command_build_count: int = 0
var _animated := false

var _top_mini_renderer: Object = null
var _draw_args: Array = []
var _last_state_key: Array = []
var _has_state := false
var _presentation_visible := true
var metrics: RefCounted
var key_fields: Array = []
var part_layers: Array[Node2D] = []
var accounting_host: Node
var frame_cost: RefCounted
var _split_active := false
# Standalone consumers have no pillar host; keep the same accounting interface.
var retained_usec := 0
var static_redraws := 0


func _init() -> void:
	name = "TopMiniScoreboardRetainedHost"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for part in range(3):
		var layer := Layer.new()
		layer.name = PART_NAMES[part]
		layer.metric_label = "top_mini." + PART_NAMES[part]
		layer.dynamic_content = part == 1
		part_layers.append(layer)
		add_child(layer)


# 매 프레임 호출된다(즉시 경로와 같은 케이던스). 상태 키가 같고 애니메이션
# 창이 아니면 redraw를 요청하지 않는 것이 이 호스트의 존재 이유다. 키는 렌더
# 출력에 영향을 주는 모든 입력을 커버해야 한다(Lazy Applied-Key Re-Apply
# Trap — 키 누락 = 조용한 스테일 픽셀). 키 구성은
# scoreboard_renderer._build_top_mini_state_key가 단일 소스다.
func update_state(top_mini_renderer: Object, draw_args: Array, state_key: Array, animated: bool) -> void:
	if top_mini_renderer != null and top_mini_renderer.has_method("supports_retained_parts") and state_key.size() == 36:
		if not animated and _split_active and _has_state and state_key == _last_state_key and top_mini_renderer == _top_mini_renderer:
			_draw_args = draw_args
			return
		_update_parts(top_mini_renderer, draw_args, state_key)
		return
	if _split_active:
		_split_active = false
		for layer in part_layers:
			layer.suspend()
	var tracing: bool = metrics != null and metrics.enabled
	var started := Time.get_ticks_usec() if tracing else 0
	var diagnostics_before: int = metrics.diagnostics if tracing else 0
	var snapshot_before: int = metrics.snapshot if tracing else 0
	var canvas_before: int = metrics.canvas if tracing else 0
	if tracing:
		metrics.submit_calls += 1
		if not _has_state or state_key != _last_state_key:
			metrics.key_change("top_mini", key_fields, _last_state_key, state_key, _has_state, false)
	_top_mini_renderer = top_mini_renderer
	_draw_args = draw_args
	if animated or not _has_state or state_key != _last_state_key:
		_animated = animated
		command_build_count += 1
		_has_state = true
		var snapshot_started := Time.get_ticks_usec() if tracing else 0
		_last_state_key = state_key.duplicate(true)
		if tracing:
			metrics.snapshot += Time.get_ticks_usec() - snapshot_started
		redraw_request_count += 1
		var canvas_started := Time.get_ticks_usec() if tracing else 0
		queue_redraw()
		if tracing:
			metrics.queue_redraw_calls += 1
			metrics.canvas += Time.get_ticks_usec() - canvas_started
	if tracing:
		metrics.layer_update += maxi(0, Time.get_ticks_usec() - started - (metrics.diagnostics - diagnostics_before) - (metrics.snapshot - snapshot_before) - (metrics.canvas - canvas_before))


func _update_parts(renderer: Object, draw_args: Array, state_key: Array) -> void:
	if not _split_active:
		# Clear this parent's former full-board commands once when entering parts.
		var started := Time.get_ticks_usec() if metrics != null and metrics.enabled else 0
		queue_redraw()
		if started > 0:
			metrics.queue_redraw_calls += 1
			metrics.canvas += Time.get_ticks_usec() - started
	_split_active = true
	var renderer_changed := renderer != _top_mini_renderer
	_top_mini_renderer = renderer
	_draw_args = draw_args
	_has_state = true
	_last_state_key = state_key.duplicate(true)
	command_build_count += 1
	redraw_request_count += 1
	for part in range(3):
		var layer: Node2D = part_layers[part]
		layer.metrics = metrics
		layer.accounting_host = accounting_host
		layer.frame_cost = frame_cost
		if renderer_changed:
			layer.invalidate()
		var key: Array = []
		var fields: Array = []
		for index in PART_INDICES[part]:
			key.append(state_key[index])
			fields.append(key_fields[index] if index < key_fields.size() else "key_%d" % index)
		var continuous := bool(state_key[34]) if part == 1 else (part == 2 and (bool(state_key[5]) or bool(state_key[9])))
		if not continuous and layer.reuse(key, fields):
			continue
		var args := draw_args.duplicate()
		args[10] = draw_args[10].duplicate(true)
		args[10]["_retained_part"] = part
		layer.submit_owned(Callable(renderer, "draw"), args, key, continuous)


func can_reuse(state_key: Array) -> bool:
	var started := Time.get_ticks_usec() if metrics != null and metrics.enabled else 0
	var hit := _has_state and state_key == _last_state_key
	if started > 0:
		metrics.reuse_calls += 1
		metrics.key_compare += Time.get_ticks_usec() - started
	return hit


func set_presentation_visible(value: bool) -> void:
	if value == _presentation_visible:
		return
	var started := Time.get_ticks_usec() if metrics != null and metrics.enabled else 0
	_presentation_visible = value
	visible = value
	if started > 0:
		metrics.visibility_calls += 1
		metrics.visibility_usec += Time.get_ticks_usec() - started


func is_presentation_visible() -> bool:
	return _presentation_visible


func _draw() -> void:
	if not _presentation_visible:
		return
	draw_invocation_count += 1
	if _split_active:
		return
	var started := Time.get_ticks_usec()
	var redraw_before: int = frame_cost.redraw_sum() if frame_cost != null else 0
	render_to(self)
	if frame_cost != null:
		frame_cost.finish_dispatch(started, redraw_before)
	var host := RetainedHud.find_host(get_parent() as CanvasItem)
	if host != null:
		host.retained_usec += Time.get_ticks_usec() - started
		if not _animated:
			host.static_redraws += 1
			if metrics != null and metrics.enabled:
				metrics.static_redraw_frames = 1
				metrics.count_event("static_redraws.top_mini")


# 테스트 시임: 엔진 draw 디스패치 없이 위임 파이프라인(최신 인자 그대로 전달)을
# 검증할 수 있도록 렌더 위임을 분리한다. 실제 _draw는 self를 캔버스로 넘긴다.
func render_to(canvas: Node2D) -> void:
	if not _presentation_visible or _top_mini_renderer == null or _draw_args.size() != 11:
		return
	_top_mini_renderer.draw(
		canvas,
		_draw_args[0],
		_draw_args[1],
		_draw_args[2],
		_draw_args[3],
		_draw_args[4],
		_draw_args[5],
		_draw_args[6],
		_draw_args[7],
		_draw_args[8],
		_draw_args[9],
		_draw_args[10]
	)
