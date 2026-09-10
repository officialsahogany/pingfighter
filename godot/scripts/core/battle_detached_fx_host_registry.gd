extends RefCounted

const BattleFieldFxScope := preload("res://scripts/core/battle_field_fx_scope.gd")
const SCOPE_NAME := "BattleFieldFxScope"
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
	group: StringName = GROUP_SCOPED_BATTLE_FX
) -> void:
	if not is_instance_valid(host) or not is_instance_valid(canvas):
		return
	assert(host.has_method("tear_down"), "Battle FX attachment requires explicit tear_down")
	assert(attachment_root == null or attachment_root == host or attachment_root.is_ancestor_of(host))
	register_target(host, canvas, group)
	var scope: BattleFieldFxScope = _get_scope(canvas)
	scope.attach(attachment_root if attachment_root != null else host, deferred)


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


static func _get_scope(canvas: Node) -> BattleFieldFxScope:
	for index in range(_scopes.size() - 1, -1, -1):
		var entry: Dictionary = _scopes[index]
		var existing_scope := (entry["scope"] as WeakRef).get_ref() as BattleFieldFxScope
		if not is_instance_valid(existing_scope) or existing_scope.is_queued_for_deletion():
			_scopes.remove_at(index)
		elif (entry["owner"] as WeakRef).get_ref() == canvas:
			return existing_scope
	var scope := BattleFieldFxScope.new()
	scope.name = SCOPE_NAME
	scope.set_battle_enabled(not _is_suspended(canvas))
	_scopes.append({"scope": weakref(scope), "owner": weakref(canvas)})
	canvas.add_child(scope)
	return scope


static func _set_scopes_enabled(canvas: Node, enabled: bool) -> void:
	for entry: Dictionary in _scopes:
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
