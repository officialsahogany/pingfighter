extends RefCounted

# NR-1: this owner returns physical y through the player controller only.
const AfterimageState := preload("res://scripts/characters/smasher_warp_gate_afterimage_state.gd")
const CloudHost := preload("res://scripts/characters/smasher_nimbus_cloud_host.gd")
const SKILL_NAME := "nimbus_ride"
const DOUBLE_TAP_MSEC := 250
const MIN_GAUGE := 80.0
const DRAIN_PER_SECOND := 40.0
const LAUNCH_SECONDS := 0.8
const LAUNCH_HEIGHT := 160.0
const MAX_HEIGHT := 350.0
const VERTICAL_SPEED := 4.0
const FLY_SPEED_MULT := 1.80
const LAND_SPEED := 10.0
const LAND_FAST_SPEED := 24.0
const REARM_MSEC := 300
const TRAIL_REGEN_MSEC := 1000
const TRAIL_PROFILE := {
	"active_duration": 600, "sample_lifetime": 600, "max_samples": 4,
	"sample_interval": 120, "width_scale": 0.6, "height_scale": 0.5,
	"source": SKILL_NAME,
}
enum Phase { IDLE, LAUNCH, FLY, LAND }

var state: Phase = Phase.IDLE
var offset_y := 0.0
var launch_t := 0.0
var afterimage: RefCounted = AfterimageState.new()
var _down_pressed := false
var _first_tap_msec := -1
var _rearm_until_msec := 0
var _launch_x := 0.0
var _last_pos := Vector2.ZERO
var _paddle_size := Vector2(155.0, 50.0)
var _trail_regen_at_msec := 0
var _fast_landing := false
var _force_floor_pending := false
var _cloud_host: Control = null


func _init() -> void:
	afterimage.configure(TRAIL_PROFILE)


func prewarm_assets() -> void:
	if not is_instance_valid(_cloud_host):
		_cloud_host = CloudHost.new()
		_cloud_host.prepare()


func prewarm_assets_step() -> bool:
	prewarm_assets()
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_cloud_host) and _cloud_host.get_parent() == null:
		_cloud_host.free()


func reset_round() -> void:
	force_land()
	_rearm_until_msec = 0
	_down_pressed = false


func reset() -> void:
	reset_round()


func force_land() -> void:
	_force_floor_pending = true
	if is_instance_valid(_cloud_host):
		_cloud_host.clear()
	state = Phase.IDLE
	offset_y = 0.0
	launch_t = 0.0
	_first_tap_msec = -1
	_trail_regen_at_msec = 0
	_fast_landing = false
	afterimage.reset()


func is_player_control_locked() -> bool:
	return state == Phase.LAUNCH


func is_airborne() -> bool:
	return state != Phase.IDLE


func is_flying() -> bool:
	return state == Phase.FLY


func update_input(snapshot: Dictionary, current_msec: int, special_gauge: float,
		player_pos: Vector2, config: Dictionary, deps: Dictionary) -> Dictionary:
	var down := bool(snapshot.get("down_pressed", false))
	var down_edge := down and not _down_pressed
	_down_pressed = down
	_paddle_size = Vector2(float(config.get("paddle_width", 155.0)), float(config.get("paddle_height", 50.0)))
	var floor_y := float(config.get("player_floor_y", 750.0 - _paddle_size.y))
	var fps_scale := maxf(0.0, float(config.get("fps_scale", 1.0)))
	var skill_config: Object = deps.get("skill_config", null)
	var equipped: bool = skill_config != null and skill_config.is_skill_equipped(SKILL_NAME)
	var blocked := bool(config.get("nimbus_external_control_locked", false)) or bool(config.get("player_skill_input_locked", false))
	var activated := false
	var was_airborne := is_airborne()
	if not equipped or not bool(config.get("ball_active", true)):
		force_land()
	elif blocked:
		_first_tap_msec = -1
		if is_airborne():
			_begin_land(true)
	elif bool(snapshot.get("mouse_left_pressed", false)):
		# GRT-019/050: synchronize levels, discard claimed taps, never defer them.
		_first_tap_msec = -1
	elif state == Phase.LAUNCH or state == Phase.LAND:
		_first_tap_msec = -1
	elif state == Phase.IDLE and not _can_launch(current_msec, special_gauge, deps):
		_first_tap_msec = -1
	elif down_edge:
		var double_tap := _first_tap_msec >= 0 and current_msec - _first_tap_msec <= DOUBLE_TAP_MSEC
		_first_tap_msec = -1 if double_tap else current_msec
		if double_tap and state == Phase.FLY:
			_begin_land()
		elif double_tap and _can_launch(current_msec, special_gauge, deps):
			state = Phase.LAUNCH
			launch_t = 0.0
			_launch_x = player_pos.x
			_trail_regen_at_msec = 0
			_fast_landing = false
			afterimage.reset()
			activated = true
			var audio: Object = deps.get("audio", null)
			if audio != null and audio.has_method("play_nimbus_launch"):
				audio.play_nimbus_launch()
	var next_pos := player_pos
	var gauge := special_gauge
	if state == Phase.LAUNCH or state == Phase.FLY:
		gauge = maxf(0.0, gauge - DRAIN_PER_SECOND / 60.0 * fps_scale)
		if is_equal_approx(gauge, 0.0):
			gauge = 0.0
		if state == Phase.LAUNCH:
			launch_t = minf(1.0, launch_t + fps_scale / (60.0 * LAUNCH_SECONDS))
			offset_y = LAUNCH_HEIGHT * (1.0 - pow(1.0 - launch_t, 3.0))
			next_pos.x = _launch_x
			if launch_t >= 1.0 or is_equal_approx(launch_t, 1.0):
				launch_t = 1.0
				state = Phase.FLY
		else:
			var vertical := float(bool(snapshot.get("up_pressed", false))) - float(down)
			offset_y = clampf(offset_y + vertical * VERTICAL_SPEED * fps_scale, 0.0, MAX_HEIGHT)
		if gauge == 0.0:
			_begin_land()
	elif state == Phase.LAND:
		offset_y = maxf(0.0, offset_y - (LAND_FAST_SPEED if _fast_landing else LAND_SPEED) * fps_scale)
		if is_zero_approx(offset_y):
			force_land()
			_rearm_until_msec = current_msec + REARM_MSEC
			var skill_state: Object = deps.get("skill_state", null)
			if skill_state != null:
				skill_state.trigger_configured_cooldown(SKILL_NAME, current_msec, skill_config)
	if was_airborne or is_airborne() or blocked or _force_floor_pending:
		next_pos.y = floor_y - offset_y
		_force_floor_pending = false
	_last_pos = next_pos
	return {"player_pos": next_pos, "special_gauge": gauge, "activated": activated}


func _can_launch(current_msec: int, gauge: float, deps: Dictionary) -> bool:
	if state != Phase.IDLE or gauge < MIN_GAUGE or current_msec < _rearm_until_msec:
		return false
	var dash: Object = deps.get("dash_state", null)
	if dash != null and (dash.is_active() or dash.is_recovering()):
		return false
	var wheel: Object = deps.get("smasher_wheel_state", null)
	if wheel != null and wheel.is_active():
		return false
	var skill_state: Object = deps.get("skill_state", null)
	return skill_state == null or skill_state.get_configured_cooldown_remaining(SKILL_NAME, current_msec, deps.get("skill_config")) <= 0.0


func _begin_land(fast: bool = false) -> void:
	state = Phase.LAND
	_fast_landing = _fast_landing or fast
	_first_tap_msec = -1
	_trail_regen_at_msec = 0
	afterimage.reset()


func apply_movement_config(config: Dictionary, player_speed: float, direction: float) -> Dictionary:
	if state != Phase.FLY and state != Phase.LAND:
		return config
	var result := config.duplicate()
	result["paddle_max_speed_multiplier"] = float(config.get("paddle_max_speed_multiplier", 1.0)) * FLY_SPEED_MULT
	if player_speed * direction < 0.0:
		result["paddle_turn_decel"] = float(config.get("paddle_turn_decel", 1.0)) / 1.3
		result["paddle_accel"] = float(config.get("paddle_accel", 0.5)) / 1.3
	return result


func finalize_position(current_msec: int, player_pos: Vector2) -> void:
	# Sample after horizontal movement, so actor, collision and trail share one position.
	if is_flying() and _trail_regen_at_msec > 0 and current_msec >= _trail_regen_at_msec:
		afterimage.reset()
		_trail_regen_at_msec = 0
	if is_flying() and _trail_regen_at_msec == 0:
		afterimage.update_trail(current_msec, player_pos, _paddle_size)
	else:
		afterimage.update(current_msec, player_pos, _paddle_size)
	_last_pos = player_pos


func consume_afterimage_hit(sample_id: int, impact_pos: Vector2, current_msec: int) -> bool:
	var consumed: bool = afterimage.consume_hit(sample_id, impact_pos, current_msec)
	if consumed:
		_trail_regen_at_msec = current_msec + TRAIL_REGEN_MSEC
	return consumed


func get_ball_collision_context() -> Dictionary:
	return afterimage.get_ball_collision_context()


func get_actor_draw_context() -> Dictionary:
	return {"state": state, "offset_y": offset_y, "launch_t": launch_t,
		"cloud_host": _cloud_host,
		"trail_samples": afterimage.get_actor_draw_context().get("warp_gate_afterimage_samples", []),
		"smoke_puffs": afterimage.get_smoke_puffs(),
		"cloud_anchor": _last_pos + Vector2(_paddle_size.x * 0.5, _paddle_size.y),
		"paddle_size": _paddle_size, "airborne": is_airborne()}


func get_snapshot() -> Dictionary:
	return {"state": state, "offset_y": offset_y, "launch_t": launch_t}


func apply_snapshot(snapshot: Dictionary, player_pos: Vector2, paddle_size: Vector2) -> void:
	state = clampi(int(snapshot.get("state", Phase.IDLE)), Phase.IDLE, Phase.LAND) as Phase
	offset_y = clampf(float(snapshot.get("offset_y", 0.0)), 0.0, MAX_HEIGHT)
	launch_t = clampf(float(snapshot.get("launch_t", 0.0)), 0.0, 1.0)
	_last_pos = player_pos
	_paddle_size = paddle_size
