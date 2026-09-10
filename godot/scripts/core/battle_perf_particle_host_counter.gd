extends RefCounted

const Counts := preload("res://scripts/core/battle_perf_content_counters.gd")

var _host: WeakRef
var _active := false


# One observer is constructed alongside each native-particle FX host. Signals
# observe visibility/parent visibility and retirement without polling a tree.
# Active means an in-tree, visible host that owns native particle emitters;
# this is a host count, not emitting nodes or individual live particles.
func _init(host: CanvasItem) -> void:
	if Engine.is_editor_hint():
		return
	_host = weakref(host)
	host.visibility_changed.connect(_sync)
	host.tree_entered.connect(_sync)
	host.tree_exiting.connect(_retire)
	_sync()


func _sync() -> void:
	var host := _host.get_ref() as CanvasItem
	var next_active := is_instance_valid(host) and host.is_inside_tree() and host.is_visible_in_tree()
	if next_active == _active:
		return
	_active = next_active
	if _active:
		Counts.host_activated()
	else:
		Counts.host_retired()


func _retire() -> void:
	if _active:
		_active = false
		Counts.host_retired()
