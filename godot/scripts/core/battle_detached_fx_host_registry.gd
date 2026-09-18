extends RefCounted

const BattleFieldFxScope := preload("res://scripts/core/battle_field_fx_scope.gd")
const SCOPE_NAME := "BattleFieldFxScope"
# 스코프 종류(캔버스마다 최대 3개, 필요할 때 만든다):
# - SCOPE_BATTLE: 전투 전용 플레이필드 FX. 탑 진입·이벤트 전투 복귀의 suspend 가 숨긴다. 경화수월 반전을 받는다.
# - SCOPE_MAP_PHASE: ROUTE_AIM 픽업 솟구침·경로 픽업 광원처럼 지도 국면에서도 떠야 하는 플레이필드 표현 호스트.
#   suspend 는 이 스코프를 숨기지 않고 등록 대상 tear_down(호스트 자체 숨김)만 한다 — 다음 live sync 가 다시 켠다
#   (코덱스 리뷰 P2 67b98d41e, 2026-09-19). 경화수월 반전을 받는다.
# - SCOPE_SCREEN: HUD 등 스크린 공간 호스트(구슬 찌그러짐). suspend 는 배틀 스코프처럼 받지만 반전은 절대 받지 않는다.
const SCOPE_BATTLE := 0
const SCOPE_MAP_PHASE := 1
const SCOPE_SCREEN := 2
const MAP_PHASE_SCOPE_NAME := "BattleFieldFxMapPhaseScope"
const SCREEN_SCOPE_NAME := "BattleFieldFxScreenScope"
const GROUP_SCOPED_BATTLE_FX := &"scoped_battle_fx"

const GROUP_PLAYER_RAIN_WETNESS := &"player_rain_wetness"
const GROUP_STAGE4_PONK := &"stage4_ponk"
const GROUP_STAGE_BALL_SPAWN_INTRO := &"stage_ball_spawn_intro"
const GROUP_CORE_BATTLE_PRESENTATION := &"core_battle_presentation"

const STAGE4_PONK_REGISTERED_CLEANUP_REVERSE_FIXTURE_ENV := (
	"FEEDBACK17_Z2_DISABLE_REGISTERED_HOST_CLEANUP_FIXTURE"
)
const DEFAULT_DIRECT_HOST_FALLBACK_NAMES: Array[String] = [
	"EnergyBallFxHost",
	"PlayerRainWetnessFxHost",
	"PonkMagneticFxHost",
	"PonkMeditationFxHost",
	"PonkIllusionRippleFxHost",
	"PonkAwakenAuraFxHost",
]

static var _entries: Array[Dictionary] = []
static var _scopes: Array[Dictionary] = []
static var _suspended_canvases: Array[WeakRef] = []


static func prepare_canvas(canvas: Node) -> void:
	if is_instance_valid(canvas):
		_get_scope(canvas)


# Register before attachment, including deferred hosts and nested clipping roots.
static func attach_host(
	host: Node,
	canvas: Node,
	deferred: bool = false,
	attachment_root: Node = null,
	group: StringName = GROUP_SCOPED_BATTLE_FX,
	scope_kind: int = SCOPE_BATTLE
) -> void:
	if not is_instance_valid(host) or not is_instance_valid(canvas):
		return
	assert(host.has_method("tear_down"), "Battle FX attachment requires explicit tear_down")
	assert(attachment_root == null or attachment_root == host or attachment_root.is_ancestor_of(host))
	register_target(host, canvas, group)
	var scope: BattleFieldFxScope = _get_scope(canvas, scope_kind)
	scope.attach(attachment_root if attachment_root != null else host, deferred)


# 지도 국면에서도 보여야 하는 플레이필드 표현 호스트 전용 진입점(SCOPE_MAP_PHASE 참조).
static func attach_map_phase_host(host: Node, canvas: Node, deferred: bool = false) -> void:
	attach_host(host, canvas, deferred, null, GROUP_SCOPED_BATTLE_FX, SCOPE_MAP_PHASE)


# HUD 등 스크린 공간 호스트 전용 진입점(SCOPE_SCREEN 참조): 경화수월 반전을 받지 않는다.
static func attach_screen_host(host: Node, canvas: Node, deferred: bool = false) -> void:
	attach_host(host, canvas, deferred, null, GROUP_SCOPED_BATTLE_FX, SCOPE_SCREEN)


static func is_map_phase_scope(node: Node) -> bool:
	return node is BattleFieldFxScope and str(node.name) == MAP_PHASE_SCOPE_NAME


static func is_screen_scope(node: Node) -> bool:
	return node is BattleFieldFxScope and str(node.name) == SCREEN_SCOPE_NAME


# 경화수월(스테이지3 앨리스) 좌우 반전: 즉시 드로우는 draw_set_transform 으로 뒤집히지만 노드 호스트는 그 변환을 물려받지
# 않는다(코덱스 리뷰 P2 67b98d41e: 솟구침이 반대편에 남았다). 씬 드로어가 프레임당 1회 플레이필드 변환을 해석한 직후
# 이 함수로 배틀·지도 국면 스코프에 "전장 중심축(셰이크 포함) 기준 x 반전"을 건다 — 스코프 자식 호스트는 unmirrored
# 스크린 배치를 그대로 두고도 플레이어와 같은 자리에, 같은 방향으로 뒤집혀 그려진다. 스크린 스코프(HUD)는 건드리지 않는다.
# 반전이 꺼지면 항등으로 되돌린다. axis_x = origin.x − width·rs/2 (origin 은 셰이크를 포함한 플레이필드 변환 원점).
static func sync_playfield_mirror(canvas: Node, mirrored: bool, axis_x: float) -> void:
	if not is_instance_valid(canvas):
		return
	for entry: Dictionary in _scopes:
		var scope := (entry["scope"] as WeakRef).get_ref() as BattleFieldFxScope
		var owner: Node = (entry["owner"] as WeakRef).get_ref() as Node
		if not is_instance_valid(scope) or not _target_belongs_to_canvas(scope, owner, canvas):
			continue
		if int(entry.get("kind", SCOPE_BATTLE)) == SCOPE_SCREEN:
			continue
		scope.set_playfield_mirror(mirrored, axis_x)


static func find_host(canvas: Node, host_name: String) -> Node:
	if not is_instance_valid(canvas):
		return null
	for entry: Dictionary in _entries:
		var owner_ref: WeakRef = entry.get("owner")
		var target_ref: WeakRef = entry.get("target")
		var target: Object = target_ref.get_ref()
		if owner_ref.get_ref() == canvas and is_instance_valid(target) and target is Node:
			if str(target.name) == host_name and not target.is_queued_for_deletion():
				return target as Node
	for entry: Dictionary in _scopes:
		var scope: Node = (entry["scope"] as WeakRef).get_ref() as Node
		if is_instance_valid(scope) and (entry["owner"] as WeakRef).get_ref() == canvas:
			var child: Node = scope.get_node_or_null(NodePath(host_name))
			if child != null and not child.is_queued_for_deletion():
				return child
	return canvas.get_node_or_null(NodePath(host_name))


static func is_host_on_canvas(host: Node, canvas: Node) -> bool:
	if not is_instance_valid(host):
		return false
	return find_host(canvas, str(host.name)) == host


static func has_registered_target(target: Object, canvas: Node) -> bool:
	for entry: Dictionary in _entries:
		if (entry["owner"] as WeakRef).get_ref() == canvas and (entry["target"] as WeakRef).get_ref() == target:
			return true
	return false


static func suspend_from_canvas(canvas: Object) -> int:
	if not (canvas is Node) or not is_instance_valid(canvas):
		return 0
	if _is_suspended(canvas as Node):
		return 0
	_suspended_canvases.append(weakref(canvas))
	_set_scopes_enabled(canvas as Node, false)
	return tear_down_from_canvas(canvas, false)


static func resume_from_canvas(canvas: Object) -> void:
	if not (canvas is Node) or not is_instance_valid(canvas):
		return
	# The reset owner retires targets before initializing the new round.
	for index in range(_suspended_canvases.size() - 1, -1, -1):
		var suspended: Object = _suspended_canvases[index].get_ref()
		if not is_instance_valid(suspended) or suspended == canvas or (canvas as Node).is_ancestor_of(suspended as Node):
			_suspended_canvases.remove_at(index)
	_set_scopes_enabled(canvas as Node, true)


static func _is_suspended(canvas: Node) -> bool:
	for index in range(_suspended_canvases.size() - 1, -1, -1):
		var owner: Object = _suspended_canvases[index].get_ref()
		if not is_instance_valid(owner):
			_suspended_canvases.remove_at(index)
		elif owner == canvas or (owner as Node).is_ancestor_of(canvas):
			return true
	return false


static func _get_scope(canvas: Node, scope_kind: int = SCOPE_BATTLE) -> BattleFieldFxScope:
	for index in range(_scopes.size() - 1, -1, -1):
		var entry: Dictionary = _scopes[index]
		var existing_scope := (entry["scope"] as WeakRef).get_ref() as BattleFieldFxScope
		if not is_instance_valid(existing_scope) or existing_scope.is_queued_for_deletion():
			_scopes.remove_at(index)
		elif (entry["owner"] as WeakRef).get_ref() == canvas and int(entry.get("kind", SCOPE_BATTLE)) == scope_kind:
			return existing_scope
	var scope := BattleFieldFxScope.new()
	match scope_kind:
		SCOPE_MAP_PHASE:
			scope.name = MAP_PHASE_SCOPE_NAME
		SCOPE_SCREEN:
			scope.name = SCREEN_SCOPE_NAME
		_:
			scope.name = SCOPE_NAME
	# 지도 국면 스코프는 suspend 상태와 무관하게 항상 켜져 있다(호스트는 자기 tear_down 으로만 내려간다).
	scope.set_battle_enabled(true if scope_kind == SCOPE_MAP_PHASE else not _is_suspended(canvas))
	_scopes.append({"scope": weakref(scope), "owner": weakref(canvas), "kind": scope_kind})
	canvas.add_child(scope)
	return scope


static func _set_scopes_enabled(canvas: Node, enabled: bool) -> void:
	for entry: Dictionary in _scopes:
		if int(entry.get("kind", SCOPE_BATTLE)) == SCOPE_MAP_PHASE:
			continue
		var scope := (entry["scope"] as WeakRef).get_ref() as BattleFieldFxScope
		var owner: Node = (entry["owner"] as WeakRef).get_ref() as Node
		if is_instance_valid(scope) and _target_belongs_to_canvas(scope, owner, canvas):
			scope.set_battle_enabled(enabled)


static func register_target(target: Object, owner: Node, group: StringName) -> void:
	if target == null or not is_instance_valid(target):
		return
	if owner == null or not is_instance_valid(owner):
		return
	var target_id: int = target.get_instance_id()
	for entry: Dictionary in _entries:
		var target_ref: WeakRef = entry.get("target", null)
		var existing: Object = target_ref.get_ref() if target_ref != null else null
		if existing != null and is_instance_valid(existing) and existing.get_instance_id() == target_id:
			entry["owner"] = weakref(owner)
			entry["group"] = group
			return
	_entries.append({
		"target": weakref(target),
		"owner": weakref(owner),
		"group": group,
	})


static func tear_down_from_canvas(canvas: Object, free_self: bool = false) -> int:
	return _tear_down_from_canvas(
		canvas,
		free_self,
		StringName(),
		DEFAULT_DIRECT_HOST_FALLBACK_NAMES
	)


static func tear_down_group_from_canvas(
	canvas: Object,
	free_self: bool,
	group: StringName,
	direct_host_fallback_names: Array
) -> int:
	return _tear_down_from_canvas(
		canvas,
		free_self,
		group,
		direct_host_fallback_names
	)


static func _tear_down_from_canvas(
	canvas: Object,
	free_self: bool,
	group: StringName,
	direct_host_fallback_names: Array
) -> int:
	if canvas == null or not is_instance_valid(canvas):
		return 0
	var candidates: Array[Object] = []
	for entry_index in range(_entries.size() - 1, -1, -1):
		var entry: Dictionary = _entries[entry_index]
		var target_ref: WeakRef = entry.get("target", null)
		var owner_ref: WeakRef = entry.get("owner", null)
		var target: Object = target_ref.get_ref() if target_ref != null else null
		var registered_owner: Node = owner_ref.get_ref() if owner_ref != null else null
		if target == null or not is_instance_valid(target):
			_entries.remove_at(entry_index)
			continue
		var entry_group := StringName(entry.get("group", StringName()))
		if not group.is_empty() and entry_group != group:
			continue
		if (
			entry_group == GROUP_STAGE4_PONK
			and OS.has_environment(STAGE4_PONK_REGISTERED_CLEANUP_REVERSE_FIXTURE_ENV)
		):
			continue
		if not _target_belongs_to_canvas(target, registered_owner, canvas):
			continue
		candidates.append(target)
	if canvas.has_method("get_node_or_null"):
		for host_name: String in direct_host_fallback_names:
			var direct_host: Variant = canvas.call("get_node_or_null", NodePath(host_name))
			if direct_host is Node and is_instance_valid(direct_host):
				candidates.append(direct_host)

	var handled_ids := {}
	var tear_down_count := 0
	for target: Object in candidates:
		if target == null or not is_instance_valid(target):
			continue
		if target is Node and (target as Node).is_queued_for_deletion():
			continue
		var target_id: int = target.get_instance_id()
		if handled_ids.has(target_id) or not target.has_method("tear_down"):
			continue
		target.call("tear_down", free_self)
		handled_ids[target_id] = true
		tear_down_count += 1
	if free_self and not handled_ids.is_empty():
		_remove_entries(handled_ids)
	return tear_down_count


static func _target_belongs_to_canvas(
	target: Object,
	registered_owner: Node,
	canvas: Object
) -> bool:
	if not (canvas is Node):
		return registered_owner == null or registered_owner == canvas
	var canvas_node := canvas as Node
	if registered_owner == canvas_node:
		return true
	if registered_owner != null and canvas_node.is_ancestor_of(registered_owner):
		return true
	if target is Node:
		var target_node := target as Node
		return target_node == canvas_node or canvas_node.is_ancestor_of(target_node)
	return false


static func _remove_entries(handled_ids: Dictionary) -> void:
	for entry_index in range(_entries.size() - 1, -1, -1):
		var entry: Dictionary = _entries[entry_index]
		var target_ref: WeakRef = entry.get("target", null)
		var target: Object = target_ref.get_ref() if target_ref != null else null
		if target == null or not is_instance_valid(target):
			_entries.remove_at(entry_index)
			continue
		if handled_ids.has(target.get_instance_id()):
			_entries.remove_at(entry_index)
