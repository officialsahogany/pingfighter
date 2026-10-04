extends RefCounted

const SKILL_PHANTOM_KICK := "phantom_kick"
const END_EPSILON_SECONDS := 0.00001

var _active: bool = false
var _presentation_suppressed := false
var _elapsed: float = 0.0
var _duration: float = 0.0
var _skill_name: String = SKILL_PHANTOM_KICK


func begin(freeze_duration: float, skill_name: String = SKILL_PHANTOM_KICK) -> void:
	_active = true
	_presentation_suppressed = false
	_elapsed = 0.0
	_duration = max(0.1, freeze_duration)
	_skill_name = skill_name if skill_name != "" else SKILL_PHANTOM_KICK


func update(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	if _elapsed + END_EPSILON_SECONDS >= _duration:
		_active = false


func reset() -> void:
	_active = false
	_presentation_suppressed = false
	_elapsed = 0.0
	_duration = 0.0
	_skill_name = SKILL_PHANTOM_KICK


func is_active() -> bool:
	return _active


func suppress_presentation() -> void:
	# Asset readiness affects this cast's artwork only, never its logical time.
	_presentation_suppressed = true


func is_presentation_suppressed() -> bool:
	return _presentation_suppressed


func get_progress() -> float:
	if _duration <= 0.0:
		return 0.0
	return clampf(_elapsed / _duration, 0.0, 1.0)


func get_phase() -> String:
	var p: float = get_progress()
	if p < 0.11:
		return "wipe"
	if p < 0.73:
		return "main"
	if p < 0.82:
		return "text"
	if p < 1.0:
		return "flash"
	return "done"


func get_elapsed() -> float:
	return _elapsed


func get_duration() -> float:
	return _duration


func get_skill_name() -> String:
	return _skill_name
