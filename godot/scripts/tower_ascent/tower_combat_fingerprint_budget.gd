extends RefCounted

# Stream the exact var_to_bytes Dictionary/Array encoding used by v1 saves.
# Native encoding remains authoritative for headers, types and scalar leaves.
var _hash := HashingContext.new()
var _stack: Array[Dictionary] = []
var digest := ""
var failed := false


func begin(base: Dictionary) -> void:
	_stack.clear()
	digest = ""
	failed = false
	_hash.start(HashingContext.HASH_SHA256)
	var fields := base.duplicate(false)
	fields.erase("combat_checkpoint")
	_stack.append({"value": fields, "opened": false, "index": 0})


func advance(deadline_usec: int) -> bool:
	while not _stack.is_empty() and not failed:
		var frame: Dictionary = _stack.back()
		var value: Variant = frame.value
		if not value is Array and not value is Dictionary:
			if typeof(value) in [TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID]:
				failed = true
				return true
			_hash.update(var_to_bytes(value))
			_stack.pop_back()
		elif not frame.opened:
			var empty: Variant = value.duplicate(false)
			empty.clear()
			var header := var_to_bytes(empty)
			header.encode_u32(header.size() - 4, value.size())
			_hash.update(header)
			frame.opened = true
			frame.keys = value.keys() if value is Dictionary else []
		elif int(frame.index) >= value.size() * (2 if value is Dictionary else 1):
			_stack.pop_back()
		else:
			var index: int = frame.index
			frame.index += 1
			var next: Variant = value[index] if value is Array else (frame.keys[index >> 1] if index % 2 == 0 else value[frame.keys[index >> 1]])
			if _stack.size() > 64:
				failed = true
				return true
			_stack.append({"value": next, "opened": false, "index": 0})
		if Time.get_ticks_usec() >= deadline_usec: break
	if _stack.is_empty() and digest.is_empty(): digest = _hash.finish().hex_encode()
	return not digest.is_empty() or failed
