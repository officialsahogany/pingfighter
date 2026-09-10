extends Node2D

const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const BattleFxScope := preload("res://scripts/core/battle_field_fx_scope.gd")


# New battle-only hosts use this base and attach through this entry point.
func attach_to_canvas(canvas: Node, deferred: bool = false) -> void:
	BattleFxRegistry.attach_host(self, canvas, deferred)


func _enter_tree() -> void:
	if not _has_scope_parent():
		push_error("Battle FX must use attach_to_canvas / BattleFxRegistry.attach_host: " + str(name))
		hide()
		process_mode = Node.PROCESS_MODE_DISABLED


func _notification(what: int) -> void:
	# A forgotten factory call must stay hidden even if a subclass's _ready or
	# later sync tries to show it again. Do not reenter effect-specific teardown.
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree() and visible and not _has_scope_parent():
		hide()


func _has_scope_parent() -> bool:
	var ancestor := get_parent()
	while ancestor is CanvasItem and not (ancestor is BattleFxScope):
		ancestor = ancestor.get_parent()
	return ancestor is BattleFxScope and BattleFxRegistry.has_registered_target(self, ancestor.get_parent())


# Override to retire effect-specific state, particles, audio and tweens, then
# call super.tear_down(free_self). Re-activation must restore process mode.
func tear_down(free_self: bool = false) -> void:
	hide()
	set_process(false)
	set_physics_process(false)
	process_mode = Node.PROCESS_MODE_DISABLED
	if free_self:
		queue_free()
