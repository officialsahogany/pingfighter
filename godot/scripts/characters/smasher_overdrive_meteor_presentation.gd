extends RefCounted

const SmasherOverdriveMeteorFxHost := preload(
	"res://scripts/characters/smasher_overdrive_meteor_fx_host.gd"
)

const FIELD_SIZE := Vector2(760.0, 750.0)
const HOST_NAME := "SmasherOverdriveMeteorFxHost"

const PIPELINE_WARM_MAX_POLLS := 400
const PIPELINE_WARM_PENDING := "pending"
const PIPELINE_WARM_COMPLETE := "complete"
const PIPELINE_WARM_TIMED_OUT := "timed_out"

var _fx_host: Node = null
var _fx_host_add_pending := false
var _pipeline_warm_requested := false
var _pipeline_warm_status := PIPELINE_WARM_PENDING
var _pipeline_warm_polls := 0
var _prewarm_step_index := 0
var _prewarm_complete := false


func prewarm_step() -> bool:
	if _prewarm_complete:
		return true
	match _prewarm_step_index:
		0:
			SmasherOverdriveMeteorFxHost.prewarm_assets()
		1:
			var probe: Node = SmasherOverdriveMeteorFxHost.new()
			if probe.has_method("prewarm_node_pipeline"):
				probe.prewarm_node_pipeline()
			probe.free()
		_:
			_prewarm_complete = true
			return true
	_prewarm_step_index += 1
	return false


func prewarm_runtime_nodes(owner: Object) -> void:
	if not (owner is Node):
		return
	var parent: Node = owner as Node
	var host: Node = _get_or_create_fx_host(parent, false)
	if host == null:
		return
	if host.has_method("set_active") and not _pipeline_warm_requested:
		host.set_active(false)
	# 캔버스 파이프라인은 노드가 처음 그려질 때 컴파일된다. 로딩 중에 한 번
	# 제출해 두지 않으면 휘도 게이트 셰이더의 컴파일 비용이 첫 시전 프레임에
	# 얹힌다. 완료 계약은 prewarm_runtime_nodes_step 이 가진다.
	if not _pipeline_warm_requested and host.has_method("begin_pipeline_warm_draw"):
		_pipeline_warm_requested = true
		host.call("begin_pipeline_warm_draw")


# 파이프라인 컴파일이 끝날 때까지 false 를 반환해 로딩을 붙잡는다.
# ⚠️폴 상한은 무한 대기 방지용 **fail-open** 일 뿐이다. 상한으로 풀린 경우를
# 완료와 같은 상태로 접으면 "실제로 그려진 뒤에만 완료"라는 계약이 도로 열린다 —
# draw 가 나간 적 없는 종료는 TIMED_OUT 으로 따로 기록하고, 프리웜 성공이나
# "첫 시전 무컴파일"의 근거로는 쓰지 않는다.
func prewarm_runtime_nodes_step(owner: Object) -> bool:
	prewarm_runtime_nodes(owner)
	if _pipeline_warm_status != PIPELINE_WARM_PENDING:
		return true
	var host: Node = _fx_host if _is_valid_fx_host() else null
	if host == null or not host.has_method("poll_pipeline_warm"):
		# 호스트를 못 만든 경우도 "컴파일됨"이 아니다.
		_pipeline_warm_status = PIPELINE_WARM_TIMED_OUT
		return true
	_pipeline_warm_polls += 1
	if bool(host.poll_pipeline_warm()):
		_pipeline_warm_status = PIPELINE_WARM_COMPLETE
		return true
	if _pipeline_warm_polls >= PIPELINE_WARM_MAX_POLLS:
		_pipeline_warm_status = PIPELINE_WARM_TIMED_OUT
		if host.has_method("set_active"):
			host.set_active(false)
		return true
	return false


func get_pipeline_warm_status() -> String:
	return _pipeline_warm_status


func draw(
	canvas: CanvasItem,
	meteor_state: Dictionary,
	shake_offset: Vector2,
	node_fx_layout: Dictionary
) -> void:
	if canvas == null or not bool(meteor_state.get("active", false)):
		hide_node_fx()
		return
	var host: Node = _get_or_create_fx_host(canvas, true)
	if host == null or not host.is_inside_tree() or not host.has_method("sync_state"):
		return
	var screen_state: Dictionary = build_screen_state_for_tests(
		meteor_state,
		shake_offset,
		node_fx_layout
	)
	host.sync_state(screen_state, true)


func hide_node_fx() -> void:
	if _is_valid_fx_host() and _fx_host.has_method("set_active"):
		_fx_host.set_active(false)


func get_fx_host_for_tests() -> Node:
	return _fx_host if _is_valid_fx_host() else null


func build_screen_state_for_tests(
	meteor_state: Dictionary,
	shake_offset: Vector2,
	node_fx_layout: Dictionary
) -> Dictionary:
	var render_scale: float = maxf(0.001, float(node_fx_layout.get("render_scale", 1.0)))
	var game_offset: Vector2 = _vector2(node_fx_layout.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	var impact_pos: Vector2 = _vector2(meteor_state.get("impact_pos", Vector2.ZERO), Vector2.ZERO)
	var screen_state: Dictionary = meteor_state.duplicate(true)
	screen_state["impact_screen_pos"] = game_offset + (impact_pos + shake_offset) * render_scale
	screen_state["clip_position"] = game_offset
	screen_state["clip_size"] = node_fx_layout.get("game_size", FIELD_SIZE * render_scale)
	screen_state["render_scale"] = render_scale
	return screen_state


func _get_or_create_fx_host(parent_value: Object, deferred_add: bool) -> Node:
	if not (parent_value is Node):
		return null
	var parent: Node = parent_value as Node
	if _is_valid_fx_host() and _fx_host.get_parent() == parent:
		return _fx_host
	if _is_valid_fx_host():
		if _fx_host.has_method("set_active"):
			_fx_host.set_active(false)
		_fx_host = null
		_fx_host_add_pending = false
	var existing: Node = parent.get_node_or_null(HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		_fx_host = existing
		_fx_host_add_pending = false
		return _fx_host
	_fx_host = SmasherOverdriveMeteorFxHost.new()
	_fx_host.name = HOST_NAME
	if _fx_host.has_method("set_active"):
		_fx_host.set_active(false)
	if deferred_add:
		if not _fx_host_add_pending:
			_fx_host_add_pending = true
			parent.call_deferred("add_child", _fx_host)
	else:
		parent.add_child(_fx_host)
		_fx_host_add_pending = false
	return _fx_host


func _is_valid_fx_host() -> bool:
	return (
		_fx_host != null
		and is_instance_valid(_fx_host)
		and not _fx_host.is_queued_for_deletion()
	)


func _vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback
