extends Node2D

const ATTACHMENT_SCOPE_META := &"battle_fx_attachment_scope"

# Identity canvas transform: each effect retains its own clipping and layout.
var battle_enabled := true
var _pending_roots: Array[WeakRef] = []


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	# Deferred roots are not children yet. Retiring their canvas must own them too.
	for host_ref: WeakRef in _pending_roots:
		var host: Node = host_ref.get_ref() as Node
		if is_instance_valid(host) and host.get_parent() == null and _owns_attachment(host):
			host.free()
	_pending_roots.clear()


func set_battle_enabled(enabled: bool) -> void:
	battle_enabled = enabled
	visible = enabled
	process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED


func attach(host: Node, deferred: bool) -> void:
	host.set_meta(ATTACHMENT_SCOPE_META, weakref(self))
	if deferred:
		var host_ref: WeakRef = weakref(host)
		_pending_roots.append(host_ref)
		call_deferred("_attach_pending", host_ref)
	else:
		_attach(host)


func _attach_pending(host_ref: WeakRef) -> void:
	_pending_roots.erase(host_ref)
	var host: Node = host_ref.get_ref() as Node
	if is_instance_valid(host) and _owns_attachment(host):
		_attach(host)


func _owns_attachment(host: Node) -> bool:
	var scope_ref: WeakRef = host.get_meta(ATTACHMENT_SCOPE_META, null)
	return scope_ref != null and scope_ref.get_ref() == self


func _attach(host: Node) -> void:
	if not is_instance_valid(host) or host.is_queued_for_deletion():
		return
	if host.get_parent() != self:
		if host.get_parent() != null:
			host.reparent(self, false)
		else:
			add_child(host)
	if not battle_enabled:
		_retire(host)


func _retire(host: Node) -> void:
	if host.has_method("tear_down"):
		host.call("tear_down", false)
	else:
		for child: Node in host.get_children():
			_retire(child)
