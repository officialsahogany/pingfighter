extends RefCounted

# The caller owns and freezes the input image for this operation. Live owner
# reads happen before this cursor; only private data is traversed across frames.
# Admission cannot consume a partial image or one containing live references.
const FRAME_BUDGET_USEC := 2000
const MAX_DEPTH := 64

var _stack: Array[Dictionary] = []
var _snapshot: Dictionary = {}
var _started := false
var _taken := false
var failed := false


func begin(snapshot: Dictionary) -> void:
	_stack.clear()
	_started = true
	_taken = false
	failed = false
	_snapshot = _open_container(snapshot, 0)


func advance(deadline_usec: int) -> bool:
	if not _started or failed: return true
	while not _stack.is_empty():
		var frame: Dictionary = _stack.back()
		if int(frame.index) >= int(frame.count):
			_stack.pop_back()
		else:
			var key: Variant = frame.keys[frame.index] if frame.source is Dictionary else frame.index
			frame.index += 1
			if key is Array or key is Dictionary or _invalid_leaf(key):
				failed = true
				return true
			var value: Variant = frame.source[key]
			var depth := int(frame.depth) + 1
			if depth > MAX_DEPTH or _invalid_leaf(value):
				failed = true
				return true
			if value is Array or value is Dictionary:
				frame.target[key] = _open_container(value, depth)
				if failed: return true
			elif typeof(value) >= TYPE_PACKED_BYTE_ARRAY and typeof(value) <= TYPE_PACKED_VECTOR4_ARRAY:
				frame.target[key] = value.duplicate()
		if Time.get_ticks_usec() >= deadline_usec: return is_complete()
	return true


func is_complete() -> bool:
	return _started and not failed and not _taken and _stack.is_empty()


func take_snapshot() -> Dictionary:
	if not is_complete(): return {}
	_taken = true
	var result := _snapshot
	_snapshot = {}
	return result


func _open_container(source: Variant, depth: int) -> Variant:
	if source is Array:
		if source.get_typed_builtin() == TYPE_OBJECT: failed = true
	else:
		if source.get_typed_key_builtin() == TYPE_OBJECT or source.get_typed_value_builtin() == TYPE_OBJECT: failed = true
	# Native shallow copying preserves typed containers. Packed values also get
	# their own wrapper before handoff; a Dictionary-held packed array can mutate.
	# Nested containers are replaced by private copies as the cursor advances.
	var target: Variant = source.duplicate(false)
	_stack.append({"source": source, "target": target, "depth": depth,
		"keys": source.keys() if source is Dictionary else [], "index": 0, "count": source.size()})
	return target


static func _invalid_leaf(value: Variant) -> bool:
	# Container keys are not part of the save schema. Reject them rather than
	# allowing a nested object to evade the admission traversal through a key.
	return typeof(value) in [TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID]
