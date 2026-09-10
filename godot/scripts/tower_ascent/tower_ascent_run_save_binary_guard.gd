extends RefCounted

# Codec v1 accepts data, never engine objects or typed object/script containers.
# Walk the wire BEFORE bytes_to_var so depth/count limits precede allocation.
# Header layout: Godot 4.6 core/io/marshalls.cpp. Unknown types fail closed.
const MAX_PAYLOAD_BYTES := 1048576
const MAX_DEPTH := 32
const MAX_VALUES := 100000
const DATA_TYPES := [TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME,
	TYPE_VECTOR2, TYPE_COLOR, TYPE_DICTIONARY, TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY,
	TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY,
	TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY]

var _bytes := PackedByteArray()
var _offset := 0
var _values := 0
var _depth_seen := 0
var _reason := ""


func inspect(bytes: PackedByteArray) -> Dictionary:
	_bytes = bytes
	_offset = 0
	_values = 0
	_depth_seen = 0
	_reason = ""
	if bytes.is_empty() or bytes.size() > MAX_PAYLOAD_BYTES:
		_reason = "payload_size"
	elif not _walk(0):
		if _reason.is_empty(): _reason = "binary_structure"
	elif _offset != bytes.size():
		_reason = "binary_trailing_bytes"
	_bytes = PackedByteArray()
	return {"ok": _reason.is_empty(), "reason": _reason, "depth": _depth_seen, "values": _values}


func _walk(depth: int) -> bool:
	_depth_seen = maxi(_depth_seen, depth)
	_values += 1
	if depth > MAX_DEPTH or _values > MAX_VALUES:
		_reason = "payload_depth_or_values"
		return false
	var header := _word()
	if header < 0: return false
	var kind := header & 0xFF
	if kind not in DATA_TYPES:
		_reason = "binary_forbidden_type_%d" % kind
		return false
	var flags := header >> 16
	if header & 0xFF00: return false
	match kind:
		TYPE_ARRAY, TYPE_DICTIONARY:
			if flags & ~15: return false
			if kind == TYPE_ARRAY and flags > 3: return false
			if not _container_type(flags & 3): return false
			if kind == TYPE_DICTIONARY and not _container_type((flags >> 2) & 3): return false
			var count := _word()
			var entries := count * (2 if kind == TYPE_DICTIONARY else 1)
			if count < 0 or entries > MAX_VALUES - _values or entries * 4 > _bytes.size() - _offset:
				return false
			for _index in range(entries):
				if not _walk(depth + 1): return false
			return true
		TYPE_INT, TYPE_FLOAT, TYPE_VECTOR2:
			if flags not in [0, 1]: return false
			return _skip((8 if flags == 1 else 4) * (2 if kind == TYPE_VECTOR2 else 1))
	if flags != 0: return false
	match kind:
		TYPE_NIL: return true
		TYPE_BOOL: return _word() in [0, 1]
		# Existing shop stock stores Color. Godot 4.6 always writes four f32s,
		# independent of real_t precision; flags and truncation still fail closed.
		TYPE_COLOR: return _skip(16)
		TYPE_STRING, TYPE_STRING_NAME: return _string()
		TYPE_PACKED_STRING_ARRAY:
			var count := _word()
			if count < 0 or count > MAX_VALUES - _values or count * 4 > _bytes.size() - _offset: return false
			_values += count
			for _index in range(count):
				if not _string(): return false
			return true
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY:
			var count := _word()
			if count < 0: return false
			var width := 1 if kind == TYPE_PACKED_BYTE_ARRAY else (8 if kind in [TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT64_ARRAY] else 4)
			return _skip((count * width + 3) & ~3)
	return false


func _container_type(kind: int) -> bool:
	if kind == 0: return true
	if kind != 1:
		_reason = "binary_object_container"
		return false
	var builtin := _word()
	if builtin not in DATA_TYPES or builtin == TYPE_NIL:
		_reason = "binary_forbidden_container_type"
		return false
	return true


func _word() -> int:
	if not _skip(4): return -1
	return _bytes.decode_u32(_offset - 4)


func _string() -> bool:
	var length := _word()
	return length >= 0 and _skip((length + 3) & ~3)


func _skip(length: int) -> bool:
	if length < 0 or length > _bytes.size() - _offset: return false
	_offset += length
	return true
