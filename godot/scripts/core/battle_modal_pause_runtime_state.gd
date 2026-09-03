extends RefCounted

const GameplayLoopAudioCleanup := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")

var _active_item_cooldown_pause_active := false
var _gameplay_loop_audio_stop_active := false


func enter_modal_block(owner: Object, registry: Object, module_getter: Callable) -> void:
	_pause_active_item_cooldowns(owner, registry, module_getter)
	_stop_gameplay_loop_audio(module_getter)


func leave_modal_block(owner: Object, registry: Object, module_getter: Callable) -> void:
	_gameplay_loop_audio_stop_active = false
	if not _active_item_cooldown_pause_active:
		return
	_active_item_cooldown_pause_active = false
	var active_item_runtime: Object = _get_module(module_getter, "active_item_runtime")
	if active_item_runtime != null and active_item_runtime.has_method("resume_cooldowns"):
		active_item_runtime.resume_cooldowns(owner, registry)


func _pause_active_item_cooldowns(owner: Object, registry: Object, module_getter: Callable) -> void:
	if _active_item_cooldown_pause_active:
		return
	var active_item_runtime: Object = _get_module(module_getter, "active_item_runtime")
	if active_item_runtime == null or not active_item_runtime.has_method("pause_cooldowns"):
		return
	active_item_runtime.pause_cooldowns(owner, registry)
	_active_item_cooldown_pause_active = true


func _stop_gameplay_loop_audio(module_getter: Callable) -> void:
	if _gameplay_loop_audio_stop_active:
		return
	# Physics-blocking modals return before the update driver, which normally
	# syncs and stops loop audio. Stop every loop once on modal entry; the update
	# driver re-syncs any still-active loop after physics resumes.
	var audio: Object = _get_module(module_getter, "game_audio")
	if audio != null:
		GameplayLoopAudioCleanup.stop_all(audio)
	_gameplay_loop_audio_stop_active = true


func _get_module(module_getter: Callable, key: String) -> Object:
	if not module_getter.is_valid():
		return null
	var value: Variant = module_getter.call(key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null
