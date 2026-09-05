extends RefCounted

# Diagnostic-only, explicitly armed by the G probe. No clock, allocation or
# formatting at disabled call sites. Events are buffered; disk I/O is after load.
const LABELS := [
	"texture_get_main", "texture_get_worker", "texture_cache_commit",
	"texture_create_submission", "harvest_join", "script_load_sync",
	"script_get", "script_request", "script_request_lookahead",
	"lookahead_call", "render_server_frame",
]
const CAPACITY := 65536
static var enabled := false
static var in_lookahead := false
static var _lock := Mutex.new()
static var _start := PackedInt64Array()
static var _end := PackedInt64Array()
static var _label := PackedInt32Array()
static var _worker := PackedByteArray()
static var _count := 0
static var _overflow := false
static var texture_commit_count := 0
static var texture_commit_rgba8_base_bytes := 0
static var _rgba8_bytes := PackedInt64Array()


static func arm() -> void:
	_start.resize(CAPACITY)
	_end.resize(CAPACITY)
	_label.resize(CAPACITY)
	_worker.resize(CAPACITY)
	_rgba8_bytes.resize(CAPACITY)
	texture_commit_count = 0
	texture_commit_rgba8_base_bytes = 0
	_count = 0
	_overflow = false
	enabled = true


static func begin() -> int:
	return Time.get_ticks_usec() if enabled else 0


static func finish(label: int, started: int, worker: bool = false, rgba8_base_bytes: int = 0) -> void:
	if started <= 0:
		return
	var ended := Time.get_ticks_usec()
	_lock.lock()
	if _count < CAPACITY:
		_start[_count] = started
		_end[_count] = ended
		_label[_count] = label
		_worker[_count] = int(worker)
		_rgba8_bytes[_count] = rgba8_base_bytes
		if label == 2:
			texture_commit_count += 1
			texture_commit_rgba8_base_bytes += rgba8_base_bytes
		_count += 1
	else:
		_overflow = true
	_lock.unlock()


static func dump(path: String) -> Dictionary:
	# Called after the measured loading boundary; worker completion is joined by
	# the production owner before events are expected to be final.
	_lock.lock()
	var lines := PackedStringArray(["start_usec\tend_usec\tlabel\tworker\trgba8_base_bytes"])
	for index in range(_count):
		lines.append("%d\t%d\t%s\t%d\t%d" % [
			_start[index], _end[index], LABELS[_label[index]], _worker[index], _rgba8_bytes[index],
		])
	var result := {"events": _count, "overflow": _overflow, "path": path}
	_lock.unlock()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		result["error"] = FileAccess.get_open_error()
	else:
		file.store_string("\n".join(lines) + "\n")
		file.close()
	return result
