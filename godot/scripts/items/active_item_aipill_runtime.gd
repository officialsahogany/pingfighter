extends RefCounted

const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")

const AIPILL_FLASH_FRAMES := 12.0
const AIPILL_PHASE_ADVANCE_PER_FRAME := 0.18
const GANGSIN_CANCEL_DOWN_HOLD_SECONDS := 1.0

var _gangsin_cancel_down_hold_elapsed_sec := 0.0


func start_state() -> Dictionary:
	reset_gangsin_cancel_down_hold()
	return {
		"active": true,
		"phase": 0.0,
		"flash_timer_frames": AIPILL_FLASH_FRAMES,
	}


func update_state(
	active: bool,
	phase: float,
	flash_timer_frames: float,
	owner_available: bool,
	special_gauge: float,
	delta: float
) -> Dictionary:
	if not active:
		return clear_state()

	if not owner_available or special_gauge <= 0.0:
		return clear_state()

	var fps_scale: float = delta * 60.0
	return {
		"active": true,
		"phase": fmod(phase + AIPILL_PHASE_ADVANCE_PER_FRAME * fps_scale, TAU),
		"flash_timer_frames": max(0.0, flash_timer_frames - fps_scale),
	}


func apply_update(
	target: Object,
	owner: Object,
	active: bool,
	phase: float,
	flash_timer_frames: float,
	delta: float,
	state_applier: Object
) -> void:
	state_applier.apply_aipill_state(target, update_state(
		active,
		phase,
		flash_timer_frames,
		owner != null,
		float(BattleSceneOwnerReader.get_value(owner, "special_gauge", 0.0)),
		delta
	))


func flash_state(active: bool, phase: float) -> Dictionary:
	return {
		"active": active,
		"phase": phase,
		"flash_timer_frames": AIPILL_FLASH_FRAMES,
	}


func advance_gangsin_cancel_down_hold(
	active: bool,
	cancel_enabled: bool,
	down_pressed: bool,
	delta: float
) -> bool:
	if not active or not cancel_enabled or not down_pressed:
		reset_gangsin_cancel_down_hold()
		return false
	_gangsin_cancel_down_hold_elapsed_sec = minf(
		GANGSIN_CANCEL_DOWN_HOLD_SECONDS,
		_gangsin_cancel_down_hold_elapsed_sec + maxf(0.0, delta)
	)
	if _gangsin_cancel_down_hold_elapsed_sec + 0.000001 < GANGSIN_CANCEL_DOWN_HOLD_SECONDS:
		return false
	reset_gangsin_cancel_down_hold()
	return true


func reset_gangsin_cancel_down_hold() -> void:
	_gangsin_cancel_down_hold_elapsed_sec = 0.0


func get_gangsin_cancel_down_hold_elapsed_sec() -> float:
	return _gangsin_cancel_down_hold_elapsed_sec


func clear_state() -> Dictionary:
	reset_gangsin_cancel_down_hold()
	return {
		"active": false,
		"phase": 0.0,
		"flash_timer_frames": 0.0,
	}
