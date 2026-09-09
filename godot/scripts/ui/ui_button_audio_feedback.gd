extends RefCounted

## Input-owned audio edge. Call only with the button hit-test result; cards use -1.
const MIN_HOVER_INTERVAL_MSEC := 60
var _scope := ""
var _index := -1
var _last_hover_msec := -MIN_HOVER_INTERVAL_MSEC


func reset() -> void:
	_scope = ""
	_index = -1


func motion(event: InputEvent, scope: String, index: int, audio: Object, now_msec: int = -1) -> bool:
	if not event is InputEventMouseMotion:
		return false
	var changed := scope != _scope or index != _index
	_scope = scope
	_index = index
	if not changed or index < 0:
		return false
	var now := Time.get_ticks_msec() if now_msec < 0 else now_msec
	if now - _last_hover_msec < MIN_HOVER_INTERVAL_MSEC:
		return false
	_last_hover_msec = now
	play(audio, "play_ui_button_hover")
	return true


static func play(audio: Object, method: String) -> void:
	if audio != null and is_instance_valid(audio) and audio.has_method(method):
		audio.call(method)


static func registry_audio(registry: Object) -> Object:
	if registry != null and registry.has_method("get_instance"):
		var value: Variant = registry.get_instance("game_audio")
		return value as Object if value is Object else null
	return null


static func play_registry(registry: Object, method: String) -> void:
	play(registry_audio(registry), method)


static func is_escape(event: InputEvent) -> bool:
	return event is InputEventKey and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE)
