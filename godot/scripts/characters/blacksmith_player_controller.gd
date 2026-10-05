extends RefCounted

const SmasherPlayerController := preload("res://scripts/characters/smasher_player_controller.gd")

const MOVEMENT_SPEED_KEYS := [
	"paddle_speed",
	"paddle_max_speed",
	"paddle_accel",
	"paddle_decel",
	"paddle_turn_decel",
]


## Dash lane while the Thor Shield is up (see update()). The shared controller
## reads only down_pressed from dash_input_reader, so this never polls the real
## input reader a second time (GRT-019).
class ShieldDashBlockReader:
	extends RefCounted

	func get_snapshot() -> Dictionary:
		return {"down_pressed": false, "dash_blocked": true}


var shared_controller: Object = SmasherPlayerController.new()
var _shield_dash_block_reader: Object = ShieldDashBlockReader.new()


func update(
	delta: float,
	frame_counter: int,
	player_pos: Vector2,
	player_speed: float,
	config: Dictionary,
	deps: Dictionary
) -> Dictionary:
	var input_reader: Object = deps.get("input_reader", null)
	var input_snapshot: Dictionary = input_reader.get_snapshot() if input_reader != null and input_reader.has_method("get_snapshot") else {}
	var motion_config: Dictionary = config.duplicate(true)
	if _is_active_item_control_locked(deps.get("active_item_runtime", null)) or _is_shared_player_stun_active(deps):
		motion_config["player_skill_input_locked"] = true
	var next_special_gauge: float = float(motion_config.get("special_gauge", 0.0))
	var shield_state: Object = deps.get("blacksmith_thor_shield_state", null)
	var turret_state: Object = deps.get("blacksmith_turret_state", null)
	# 원본: 건설 HUD 가 열린 동안 키 입력은 HUD 가 먹는다. 토르 실드 들기·스윙도 그동안 쉰다.
	var turret_menu_open: bool = (
		turret_state != null
		and turret_state.has_method("is_build_menu_open")
		and bool(turret_state.is_build_menu_open())
	)
	var shield_result: Dictionary = {}
	var shield_hard_rooted := false
	if shield_state != null and shield_state.has_method("update_input"):
		shield_result = shield_state.update_input(
			delta,
			{} if turret_menu_open else input_snapshot,
			Time.get_ticks_msec(),
			next_special_gauge,
			player_pos,
			motion_config,
			deps
		)
		next_special_gauge = float(shield_result.get("special_gauge", next_special_gauge))
		if not bool(motion_config.get("horn_strawberry_transformed", false)):
			shield_hard_rooted = _apply_speed_multiplier(motion_config, shield_state)
			_apply_guard_turn_brake(motion_config, shield_state, input_snapshot, player_speed)
		if shield_state.has_method("is_swing_recovery_locked") and bool(shield_state.is_swing_recovery_locked()):
			# Swing post-lag: no steering and no dash until it wears off.
			motion_config["horizontal_input_locked"] = true
	# 화차 건설(2026-10-06): 건설 HUD·청사진 망치질·화차·미사일이 이 한 곳에서 돈다. 망치질은 기력을 쓴다.
	if turret_state != null and turret_state.has_method("update_control"):
		var turret_result: Dictionary = turret_state.update_control(
			delta,
			input_snapshot,
			next_special_gauge,
			player_pos,
			motion_config,
			deps
		)
		next_special_gauge = float(turret_result.get("special_gauge", next_special_gauge))
		shield_result["special_gauge"] = next_special_gauge
	motion_config["special_gauge"] = next_special_gauge
	var shared_deps: Dictionary = deps
	var turret_blocks_dash: bool = (
		turret_state != null
		and turret_state.has_method("blocks_dash")
		and bool(turret_state.blocks_dash())
	)
	if turret_blocks_dash or (shield_state != null and shield_state.has_method("blocks_dash") and bool(shield_state.blocks_dash())):
		# Original parity: no dash (활주) while the Thor Shield is up, from the
		# deploy press to the fold's last tick (user 2026-10-04), nor while the
		# 화차 ↓-first lock holds (↓/right-click pressed before a direction). The shared
		# controller takes its dash trigger only from the dash_input_reader lane;
		# swap that lane for this call alone and leave the caller's deps untouched.
		shared_deps = deps.duplicate()
		shared_deps["dash_input_reader"] = _shield_dash_block_reader
	var shared_result: Dictionary = shared_controller.update(
		delta,
		frame_counter,
		player_pos,
		# A multiplier of 0 zeroes accel/max_speed/decel, but move_toward with a
		# 0 decel step PRESERVES pre-existing speed — the paddle would keep
		# sliding through the whole deploy. Zero the carried speed itself so the
		# Thor Shield deploy/retract root is an actual stop (original
		# umbrella_lock_active sets current_speed = 0).
		0.0 if shield_hard_rooted else player_speed,
		motion_config,
		shared_deps
	)
	_apply_swing_motion(shared_result, motion_config, shield_state, player_pos)
	if shared_result.has("special_gauge"):
		shield_result["special_gauge"] = float(shared_result.get("special_gauge", next_special_gauge))
	for key in shield_result.keys():
		shared_result[str(key)] = shield_result[key]
	return shared_result


func _apply_guard_turn_brake(config: Dictionary, shield_state: Object, input_snapshot: Dictionary, player_speed: float) -> void:
	# Original guard turn: reversing under the raised shield brakes with the
	# plain deceleration (no instant turn, no reverse push) until the old speed
	# has nearly stopped. Runs after the guard multiplier so the brake is 25%.
	if not shield_state.has_method("should_brake_guard_turn"):
		return
	var input_direction: float = float(input_snapshot.get(
		"movement_direction",
		input_snapshot.get("direction", 0.0)
	))
	if not bool(shield_state.should_brake_guard_turn(input_direction, player_speed)):
		return
	config["paddle_accel"] = 0.0
	config["paddle_turn_decel"] = float(config.get("paddle_decel", 0.0))


func _apply_swing_motion(result: Dictionary, config: Dictionary, shield_state: Object, fallback_pos: Vector2) -> void:
	# The swing sequence carries 벼리 (windup backstep, dash, slide) on top of
	# the normal guard movement, clamped to the same field walls.
	if shield_state == null or not shield_state.has_method("consume_swing_motion_step"):
		return
	var step: float = float(shield_state.consume_swing_motion_step())
	if absf(step) <= 0.0001:
		return
	var pos_value: Variant = result.get("player_pos", fallback_pos)
	var pos: Vector2 = pos_value if pos_value is Vector2 else fallback_pos
	var play_left: float = float(config.get("play_left", 0.0))
	var paddle_width: float = float(config.get("paddle_width", 0.0))
	var play_right: float = max(play_left, float(config.get("play_right", 760.0)) - paddle_width)
	pos.x = clampf(pos.x + step, play_left, play_right)
	result["player_pos"] = pos


func _apply_speed_multiplier(config: Dictionary, source: Object) -> bool:
	# Returns true when the multiplier is a hard root (0) so the caller can also
	# zero the carried player_speed.
	if source == null or not source.has_method("get_player_speed_multiplier"):
		return false
	var speed_multiplier: float = max(0.0, float(source.get_player_speed_multiplier()))
	if abs(speed_multiplier - 1.0) <= 0.001:
		return false
	for key in MOVEMENT_SPEED_KEYS:
		if config.has(key):
			config[key] = float(config[key]) * speed_multiplier
	return speed_multiplier <= 0.001


func _is_active_item_control_locked(active_item_runtime: Object) -> bool:
	return (
		active_item_runtime != null
		and active_item_runtime.has_method("is_player_control_locked")
		and bool(active_item_runtime.is_player_control_locked())
	)


func _is_shared_player_stun_active(deps: Dictionary) -> bool:
	var status_effect_state: Object = deps.get("status_effect_state", null)
	if status_effect_state == null:
		return false
	if status_effect_state.has_method("is_player_stun_active") and bool(status_effect_state.is_player_stun_active()):
		return true
	if status_effect_state.has_method("has_status") and bool(status_effect_state.has_status("player", "stun")):
		return true
	if status_effect_state.has_method("get_player_control_context"):
		var context: Variant = status_effect_state.get_player_control_context()
		if context is Dictionary:
			return bool(context.get("player_stun_active", false)) or float(context.get("player_stun_ratio", 0.0)) > 0.0
	return false
