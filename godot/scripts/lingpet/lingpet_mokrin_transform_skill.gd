extends RefCounted

# 백린 (baekrin) active skill — 목린변신 / Mokrin Transform.
#
# P0 contract (사용자 재확정 2026-08-16): a 5-second window in which the
# transformed COMPANION BODY uses the AIPill (신령환) guard-tracking calculation.
# Each companion-body guard multiplies that ball's velocity by 1.15. The player
# paddle keeps its normal input and collision behavior.
#
# Ownership split (D15 / registration matrix):
# - This module owns ONLY the transform window state (active + elapsed timer).
# - Companion movement is owned by lingpet_companion_motion_state, which reuses
#   active_item_aipill_behavior's apply_player_control() math with companion-body
#   coordinates. This module never touches player_pos or companion_pos directly.
# - Cooldown (40s) is owned by companion_skill_persistence via the launch path
#   (complete_launch cooldown_seconds from catalog data) — not by this module.
# - The transform DISPLAY (companion_puppet_control sheet, D5a grid meta, D5c
#   y-offset delta, ink flash palette) is S1b render wiring; this module only
#   exposes the progress scalar the surface router will consume.
# - Guard counting / stage SFX and the cumulative 1.15 ball-speed multiplier are
#   consumed only after a confirmed companion-body collision in the egg runtime.
#
# Reset boundaries (D14): natural expiry ticks down here; round reset / stow /
# pet swap arrive through the host fanout (reset_round -> cancel -> reset, and
# end_for_stow -> reset). Cooldown is NOT refunded on any of them because it
# lives in companion_skill_persistence, untouched by this module.

const TRANSFORM_DURATION_SECONDS := 5.0
# ㉮ (rev7): the transform sheet plays 0 -> 1 over 0.60s, then holds f12.
const TRANSFORM_PROGRESS_SECONDS := 0.60
# ㉯ (rev8): guard stage = min(guard_count, 3); each stage fires its entry SFX
# exactly once (the confirmed cue is the shared play_active_item — no new audio
# source, zero game_audio.gd contact).
const GUARD_STAGE_MAX := 3
const BALL_HIT_SPEED_MULTIPLIER := 1.15

var _active := false
var _elapsed := 0.0
var _duration_seconds := TRANSFORM_DURATION_SECONDS
var _guard_count := 0
var _last_guard_stage_fired := 0


func prewarm() -> void:
	# C5: the transform sheet / card prewarm joins the S1b catalog wiring; the
	# S1a module has no assets of its own to warm.
	pass


func reset() -> void:
	_active = false
	_elapsed = 0.0
	_duration_seconds = TRANSFORM_DURATION_SECONDS
	_guard_count = 0
	_last_guard_stage_fired = 0


func cancel(_owner: Object = null, _registry: Object = null) -> void:
	reset()


func launch(_origin: Vector2, _owner: Object = null, launch_context: Dictionary = {}) -> bool:
	# C2 backing: while the window is live a relaunch must fail (the host's
	# is_launch_blocked arm also gates earlier, at _should_arm).
	if _active:
		return false
	var supplied_duration := float(launch_context.get("transform_duration", 0.0))
	_duration_seconds = supplied_duration if supplied_duration > 0.0 else TRANSFORM_DURATION_SECONDS
	_elapsed = 0.0
	_active = true
	return true


func update(delta: float, _owner: Object, _registry: Object = null, _launch_context: Dictionary = {}) -> void:
	if not _active:
		return
	_elapsed += maxf(0.0, delta)
	if _elapsed >= _duration_seconds:
		# Natural expiry (D14 boundary #1). The next companion-motion frame returns
		# to ordinary patrol/defense — no teardown beyond this state flip exists.
		reset()


func is_active() -> bool:
	# C4 liveness: needs_runtime_update_for_skill()'s generic is_active() probe
	# keeps this module ticking through frames with zero visible effects.
	return _active


func is_transform_active() -> bool:
	# Peek target for companion motion, collision and render surfaces.
	return _active


func has_visible_effects() -> bool:
	# S1a: this module draws nothing (D1~D3 N/A — the body swap is renderer-owned
	# S1b work). Liveness while invisible is exactly what is_active() covers.
	return false


func get_transform_progress() -> float:
	# D5 consumer (S1b surface router): 0..1 over the first 0.60s, then held at 1.
	if not _active:
		return 0.0
	return clampf(_elapsed / TRANSFORM_PROGRESS_SECONDS, 0.0, 1.0)


func get_companion_cast_pose_progress() -> float:
	# D5 duck-typed surface consumed by the companion surface router: -1 while
	# inactive (cast pose off -> normal body), else the held 0..1 sheet progress.
	if not _active:
		return -1.0
	return get_transform_progress()


func notify_guard(registry: Object = null) -> void:
	# Called only after the transformed companion body confirms a ball collision.
	# Counts a guard and fires each stage's entry SFX exactly once.
	if not _active:
		return
	_guard_count += 1
	var stage: int = mini(_guard_count, GUARD_STAGE_MAX)
	if stage <= _last_guard_stage_fired:
		return
	_last_guard_stage_fired = stage
	_play_guard_stage_sfx(registry)


func apply_ball_hit_speed_boost(ball_vel: Vector2, was_active_on_contact: bool = true) -> Dictionary:
	if not was_active_on_contact:
		return {"boosted": false, "ball_vel": ball_vel}
	return {
		"boosted": true,
		"ball_vel": ball_vel * BALL_HIT_SPEED_MULTIPLIER,
		"speed_multiplier": BALL_HIT_SPEED_MULTIPLIER,
	}


func get_guard_count() -> int:
	return _guard_count


func get_guard_stage() -> int:
	if not _active:
		return 0
	return mini(_guard_count, GUARD_STAGE_MAX)


func _play_guard_stage_sfx(registry: Object) -> void:
	if registry == null:
		return
	var audio: Object = null
	if registry.has_method("get_cached_instance"):
		var cached: Variant = registry.get_cached_instance("game_audio")
		if typeof(cached) == TYPE_OBJECT and is_instance_valid(cached):
			audio = cached as Object
	if audio == null and registry.has_method("get_instance"):
		var value: Variant = registry.get_instance("game_audio")
		if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
			audio = value as Object
	if audio != null and audio.has_method("play_active_item"):
		audio.play_active_item()


func get_remaining_seconds() -> float:
	if not _active:
		return 0.0
	return maxf(0.0, _duration_seconds - _elapsed)


func get_snapshot() -> Dictionary:
	return {
		"mokrin_transform_active": _active,
		"mokrin_transform_progress": get_transform_progress(),
		"mokrin_transform_remaining_seconds": get_remaining_seconds(),
		"mokrin_transform_guard_count": _guard_count,
		"mokrin_transform_guard_stage": get_guard_stage(),
	}
