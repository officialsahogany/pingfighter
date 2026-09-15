extends RefCounted

class BattleOwner extends "res://scripts/core/battle_scene_shell.gd":
	func _ready() -> void:
		pass
	func _exit_tree() -> void:
		pass
	func _process(_delta: float) -> void:
		pass
	func _physics_process(_delta: float) -> void:
		pass
	func _draw() -> void:
		pass

class Registry extends RefCounted:
	var modules: Dictionary = {
		"battle_scene_config": preload("res://scripts/core/battle_scene_config.gd").new(),
		"battle_view_layout": preload("res://scripts/core/battle_view_layout.gd").new(),
	}
	func get_instance(key: String) -> Object:
		return modules.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)

class SelectionState extends Node:
	var selection: Dictionary = {}
	func get_selection() -> Dictionary:
		return selection
	func set_stage(stage: int, _variant: String = "", _explicit: bool = false, _stage_variant: String = "") -> void:
		selection["stage_id"] = stage

class SelectionOwner extends RefCounted:
	var state := preload("res://scripts/core/battle_scene_state.gd").new()
	var selection_state: Object
	func _get(key: StringName) -> Variant:
		return state.get_value(str(key))
	func _set(key: StringName, value: Variant) -> bool:
		state.set_value(str(key), value)
		return true
	func get_node_or_null(path: NodePath) -> Object:
		return selection_state if str(path) == "/root/GameSelectionState" else null
	func request_battle_redraw() -> void:
		pass
