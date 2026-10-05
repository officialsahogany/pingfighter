extends Node2D

# 초식 툴팁 미리보기 창 잘라내기(리뷰 P2 2026-10-05: 확대한 미리보기가 창 밖·툴팁 밖으로 나갔다).
# 미리보기 장면은 창 중심 기준 고정 px 로 짜여 있고 일부(회천비륜 방패 궤적, 천뢰진각 파동 등)는 원래 창 밖까지 그린다.
# 즉시 그리기에는 영역 자르기가 없으므로, 툴팁을 그리는 캔버스 밑에 이 자식 노드를 두고 노드 그리기 영역을 창 안쪽 구멍으로
# 잘라(RenderingServer canvas_item_set_clip + custom rect, 축 정렬 사각형) 그 안에 바탕과 장면을 그린다.
# 부모가 그리는 금테 창틀은 구멍 바깥이고 미리보기 창은 툴팁에서 마지막으로 그리는 칸이라 위에 덮이는 것이 없다.
# 노드 변환(오버레이 등장 위치)은 그대로 따라가지만 부모의 draw_set_transform 은 따라가지 않는다(호출부 3곳 모두 쓰지 않음).
#
# 잘라내기는 _draw 첫머리에서 매번 다시 건다. 다시 그리기(canvas_item_clear)가 clip 플래그를 끄기 때문이다.
# Control 이 clip_contents 를 NOTIFICATION_DRAW 마다 다시 거는 것과 같은 이유다(2026-10-05 실창 실험: 바깥에서 한 번 건
# clip 은 다음 queue_redraw 뒤 풀려 500px 사각형이 통째로 그려졌고, _draw 에서 다시 걸면 구멍만 남았다).
#
# 보이기 계약: 부모가 그릴 때마다(draw 신호) 그 그리기가 끝난 뒤의 확인을 지연 호출로 건다. 확인 때까지 show_preview() 가
# 없었으면 숨긴다. 지연 호출은 같은 프레임 다시 그리기 처리 안에서 돈다. 표시 플래그는 신호가 아니라 확인에서 내리므로,
# 부모가 _draw() 로 그리든(신호가 먼저) draw 신호에 먼저 연결한 처리기로 그리든(신호가 나중) 결과가 같다.
# 그래서 툴팁이 사라지면(카드 호버 끝, 모달 열림) 같은 프레임에 장면도 사라진다.

const NODE_NAME := "SkillOrbTooltipPreviewClip"

var preview_renderer: Object = null
# 바탕(먹물 산수·스킬 색 빛)을 그리는 툴팁 렌더러. draw_preview_backdrop(target, inner, color, scale, has_chrome).
var backdrop_renderer: Object = null
var clip_rect := Rect2()
var _params: Dictionary = {}
var _shown_in_parent_draw := false
var _visibility_check_pending := false
var _parent_hooked: CanvasItem = null


func _ready() -> void:
	_hook_parent()


# 부모 _draw 안에서 부른다. params: clip_rect(창 안쪽 구멍), window_rect(장면 변환 기준), effect_type, color, scale_factor,
# character(미리보기 인물 캐릭터), has_chrome(바탕 그림 여부).
func show_preview(params: Dictionary) -> void:
	_params = params
	clip_rect = params.get("clip_rect", Rect2())
	_shown_in_parent_draw = true
	if is_inside_tree():
		_hook_parent()
	visible = true
	queue_redraw()


func is_shown_for_tests() -> bool:
	return visible and not _params.is_empty()


func _hook_parent() -> void:
	var parent := get_parent() as CanvasItem
	if parent == null or parent == _parent_hooked:
		return
	if _parent_hooked != null and is_instance_valid(_parent_hooked) and _parent_hooked.draw.is_connected(_on_parent_drawn):
		_parent_hooked.draw.disconnect(_on_parent_drawn)
	parent.draw.connect(_on_parent_drawn)
	_parent_hooked = parent


func _on_parent_drawn() -> void:
	if _visibility_check_pending:
		return
	_visibility_check_pending = true
	_resolve_visibility.call_deferred()


func _resolve_visibility() -> void:
	_visibility_check_pending = false
	if not _shown_in_parent_draw:
		visible = false
		_params = {}
	_shown_in_parent_draw = false


func _draw() -> void:
	var item := get_canvas_item()
	RenderingServer.canvas_item_set_clip(item, true)
	RenderingServer.canvas_item_set_custom_rect(item, true, clip_rect)
	if _params.is_empty():
		return
	if backdrop_renderer != null and backdrop_renderer.has_method("draw_preview_backdrop"):
		backdrop_renderer.call("draw_preview_backdrop", self, clip_rect, _params.get("color", Color.WHITE), float(_params.get("scale_factor", 1.0)), bool(_params.get("has_chrome", false)))
	if preview_renderer != null and preview_renderer.has_method("set_actor_character") and _params.has("character"):
		preview_renderer.call("set_actor_character", str(_params.get("character", "")))
	if preview_renderer != null and preview_renderer.has_method("draw_in_window"):
		preview_renderer.call(
			"draw_in_window",
			self,
			_params.get("window_rect", clip_rect),
			str(_params.get("effect_type", "")),
			_params.get("color", Color.WHITE),
			float(_params.get("scale_factor", 1.0))
		)
