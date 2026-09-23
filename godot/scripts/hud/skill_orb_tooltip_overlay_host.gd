extends RefCounted

const SkillOrbTooltipOverlay := preload("res://scripts/hud/skill_orb_tooltip_overlay.gd")

# 초식 툴팁 등장(화면 전환 연출 조사 2026-09-23 §5-1). 게임에서 가장 자주 여는 창인데 호버 프레임에
# visible=true 로 즉시 튀어나왔다. 1400줄 렌더러는 건드리지 않고 이 호스트가 자기 노드의 알파와
# 위치만 움직여 짧게 떠오르게 한다(노드 변환이라 하위 렌더러의 draw_set_transform 초기화와 무관, GRT-061).
# 닫힘은 즉시 그대로 둔다: 포인터가 떠나면 바로 사라지는 것이 호버 툴팁의 정석이고, 늦게 걷히는
# 페이드아웃은 다음 구슬의 툴팁과 겹쳐 굼떠 보인다.
# 시계는 벽시계(ms). 호버 중 매 물리 틱 queue_redraw 가 불리므로 그 호출이 진행을 갱신한다.
const REVEAL_SECONDS := 0.14
const REVEAL_RISE_PX := 8.0
# 구슬 사이를 훑으며 잠깐 숨었다 다시 뜨는 경우는 새로 떠오르지 않고 바로 보인다(깜빡임 방지).
const REVEAL_REARM_MSEC := 180

var _overlay: Node2D = null
var _shown_since_msec := -1
var _hidden_at_msec := -1000000


func queue_redraw(owner: Object, registry: Object, now_msec: int = -1) -> void:
	var overlay: Node2D = _get_overlay(owner)
	if overlay == null:
		return
	if overlay.has_method("configure"):
		overlay.configure(owner, registry)
	var now := _now(now_msec)
	if not overlay.visible:
		if now - _hidden_at_msec >= REVEAL_REARM_MSEC:
			_shown_since_msec = now
		else:
			_shown_since_msec = now - int(REVEAL_SECONDS * 1000.0)
	_apply_reveal(overlay, now)
	overlay.visible = true
	overlay.queue_redraw()


func hide(now_msec: int = -1) -> void:
	if _overlay == null:
		return
	if not is_instance_valid(_overlay):
		_overlay = null
		return
	if _overlay.visible:
		_hidden_at_msec = _now(now_msec)
	_overlay.visible = false
	_overlay.modulate = Color.WHITE
	_overlay.position = Vector2.ZERO


func clear() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
	_shown_since_msec = -1
	_hidden_at_msec = -1000000


# 0..1. 보이지 않으면 0.
func get_reveal_progress(now_msec: int = -1) -> float:
	if _overlay == null or not is_instance_valid(_overlay) or not _overlay.visible or _shown_since_msec < 0:
		return 0.0
	return clampf(float(_now(now_msec) - _shown_since_msec) / (REVEAL_SECONDS * 1000.0), 0.0, 1.0)


func _apply_reveal(overlay: Node2D, now: int) -> void:
	var progress := clampf(float(now - _shown_since_msec) / (REVEAL_SECONDS * 1000.0), 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - progress, 3.0)
	overlay.modulate = Color(1.0, 1.0, 1.0, eased)
	overlay.position = Vector2(0.0, REVEAL_RISE_PX * (1.0 - eased))


func _get_overlay(owner: Object) -> Node2D:
	if _overlay != null and is_instance_valid(_overlay):
		return _overlay
	var owner_node: Node = owner as Node
	if owner_node == null:
		return null
	var overlay: Node2D = SkillOrbTooltipOverlay.new()
	overlay.name = "SkillOrbTooltipOverlay"
	overlay.top_level = true
	overlay.z_index = 1000
	overlay.visible = false
	# 등장 동안 위치를 움직이므로 전역 물리 보간을 끈다(스폰·재배치 글라이드, GRT-039).
	overlay.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	owner_node.add_child(overlay)
	_overlay = overlay
	return _overlay


func _now(now_msec: int) -> int:
	return now_msec if now_msec >= 0 else Time.get_ticks_msec()
