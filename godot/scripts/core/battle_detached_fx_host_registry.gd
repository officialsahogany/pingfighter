extends RefCounted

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
