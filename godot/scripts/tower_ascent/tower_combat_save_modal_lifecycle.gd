extends RefCounted

const LoopAudio := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")

var _active := false
var _owner: Object
var _registry: Object
var _driver: Object
var _runtime: Object


func enter(owner: Object, registry: Object) -> void:
	if _active or owner == null or registry == null: return
	_driver = registry.get_instance("battle_scene_skill_tooltip_driver")
	_runtime = registry.get_instance("runtime_perk_state")
	_owner = owner
	_registry = registry
	# Same GRT-058 hooks as the Tower/choice lifecycle, with an independent
	# clock lease because an ordinary waiting score still accepts other modals.
	_runtime.call("_capture_resume_pre_choice_velocity", owner)
	_driver.pause_skill_cooldowns(owner, registry, get_instance_id())
	LoopAudio.stop_all(registry.get_instance("game_audio"))
	_active = true


func leave() -> void:
	if not _active: return
	_driver.resume_skill_cooldowns(_owner, _registry, get_instance_id())
	if not _driver.has_skill_cooldown_pause():
		_runtime.call("_try_arm_resume_safety", _owner, _registry)
	_active = false
	_owner = null
	_registry = null
	_driver = null
	_runtime = null
