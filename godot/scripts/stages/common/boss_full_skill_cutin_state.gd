extends RefCounted

## Presentation clock only. The battle frame owner advances it once per tick.
const DURATION_SEC := 1.65
var _active := false
var _elapsed := 0.0


func begin() -> void:
	_active = true
	_elapsed = 0.0


func advance(delta: float) -> void:
	if _active:
		_elapsed = minf(DURATION_SEC, _elapsed + maxf(0.0, delta))
		_active = _elapsed < DURATION_SEC


func reset() -> void:
	_active = false
	_elapsed = 0.0


func is_active() -> bool:
	return _active


func get_progress() -> float:
	return _elapsed / DURATION_SEC


func get_phase() -> String:
	var progress := get_progress()
	if progress < 0.11:
		return "wipe"
	if progress < 0.73:
		return "main"
	if progress < 0.82:
		return "text"
	return "flash" if progress < 1.0 else "done"
