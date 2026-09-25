extends RefCounted

# NR-1: this owner returns physical y through the player controller only.
const AfterimageState := preload("res://scripts/characters/smasher_warp_gate_afterimage_state.gd")
const Weather := preload("res://scripts/stages/common/weather_event_state.gd")
const SKILL_NAME := "nimbus_ride"
# 피드백28 A3(2026-09-17): 원치 않는 발동(플레이 중 S·A·D 두 번 누름)이 잦아 더블탭 창을 250 → 180ms 로 조인다.
# 발동(S S)·비행 중 대시(A A / D D)·운폭낙하(비행 중 S S) 모두 같은 창을 쓴다.
const DOUBLE_TAP_MSEC := 180
# 피드백26-2(2026-09-16): 비행 중 초식 3장(천뢰반격 = 좌클릭 2회, 뇌령주 = 우클릭, 운폭낙하 = S 2탭). 기존 초식은
# 전부 봉인(입력은 seal_skill_inputs 로 지우고, 공 접촉 초식은 skill router 가 airborne 으로 잠근다).
const SKILL_RUNTIME_KEY := "smasher_nimbus_skill_runtime"
const CARD_SOLAR_BOLT := "nimbus_solar_bolt"
const CARD_THUNDER_ORB := "nimbus_thunder_orb"
const CARD_CLOUD_DROP := "nimbus_cloud_drop"
const CARD_GLIDE_DASH := "nimbus_glide_dash"
const CLICK_DOUBLE_MSEC := 300
# 비행 중 A/D 더블탭 활공: 얼음 활주 초속의 1.5배(감쇠 동일 → 거리도 1.5배). 사용자 결정 2026-09-16.
const GLIDE_SPEED_SCALE := 1.5
# 방향/상승키도 지운다: 풍운천선무(A→W→D)·회복/정화(W) 같은 키 순서 초식이 비행 중 열리지 않도록. 이동·고도·활주는
# 컨트롤러가 원본 스냅샷에서 따로 읽는다(실플레이 9차 2026-09-16: 근두운 중 풍운천선무 발동).
const SEALED_INPUT_KEYS: Array[String] = [
	"left_pressed", "right_pressed", "up_pressed", "down_pressed",
	"action_pressed", "action_just_pressed", "action_just_released",
	"mouse_left_pressed", "mouse_left_just_pressed", "mouse_right_pressed",
	"secondary_action_pressed", "secondary_action_just_pressed",
	"mouse_middle_pressed", "mouse_middle_just_pressed", "firearm_reset_just_pressed",
]
const MIN_GAUGE := 150.0
const FLIGHT_SECONDS := 12.0
const LAUNCH_SECONDS := 0.8
const LAUNCH_HEIGHT := 160.0
const MAX_HEIGHT := 350.0
const VERTICAL_SPEED := 4.0
const FLY_SPEED_MULT := 1.80
const LAND_SPEED := 10.0
const LAND_FAST_SPEED := 24.0
const REARM_MSEC := 300
# 사용자 2026-09-25 "궤적의 구름에 공이 맞았을 때 전부 사라지는 게 아니라 맞은 구름 1개만": 예전엔 한 번 맞으면 궤적 전체가 연기로
# 흩어지고 1초 뒤에 다시 깔렸다(TRAIL_REGEN_MSEC). 이제 맞은 샘플 하나만 흩어지고 나머지와 새 샘플은 그대로 이어진다.
# 사용자 2026-09-25 "근두운활주 궤적 구름을 더 촘촘하게": 활주는 프레임당 ~37px 로 날아 120ms 간격 샘플이 250px 넘게 벌어졌다.
# 활주로 움직인 프레임은 시간 간격 대신 이동 거리 GLIDE_TRAIL_SPACING_PX 마다 샘플을 깔고, 그 창 동안 상한을 GLIDE_TRAIL_MAX_SAMPLES 로 연다.
const GLIDE_TRAIL_SPACING_PX := 36.0
const GLIDE_TRAIL_MAX_SAMPLES := 20
# 피드백29-7 (2026-09-18): 운폭낙하 구름 장막은 착지점에서 양쪽으로 0.5초 동안 300px(+100) 퍼진다. 판정은 보이는 조각까지만
# (퍼지기 전 자리의 공은 맞지 않는다). 판정 창은 그대로 hold+fade 1.9초, 표시 알파는 마지막 0.9초 동안 서서히 꺼진다.
# 코덱스 리뷰 P3(2026-09-19): 끝 조각까지 0.5초 안에 다 부푼다(앞선 0.3초 + 조각 부풀기 0.2초, WaveGeometry.front_seconds).
const WaveGeometry := preload("res://scripts/characters/smasher_nimbus_wave_geometry.gd")
const WAVE_SPREAD_MSEC := 500
const WAVE_HOLD_MSEC := 1500
const WAVE_FADE_MSEC := 400
const WAVE_VISUAL_FADE_MSEC := 900
const WAVE_REACH := 300.0
# 사용자 2026-09-25 "공이 닿은 부분만 흩어지고, 완전히 사라지지 않는 한 계속 반사": 장막은 더 이상 1회용이 아니다. 공이 닿은 조각 둘레만
# 흩어지고(WaveGeometry.consume_keys_near) 남은 조각은 판정 창(1.9초) 동안 계속 받아친다. 앞 겹이 다 흩어지면 판정도 끝난다.
# 흩어진 조각은 표현기가 이 시간 동안 조각 셋으로 갈라져 날아가며 사라지게 그린다.
const WAVE_SCATTER_MSEC := 420
const TRAIL_PROFILE := {
	"active_duration": 600, "sample_lifetime": 600, "max_samples": 4,
	"sample_interval": 120, "width_scale": 0.6, "height_scale": 0.5,
	"source": SKILL_NAME, "consume_single_sample": true,
}
enum Phase { IDLE, LAUNCH, FLY, LAND }

var state: Phase = Phase.IDLE
var offset_y := 0.0
var launch_t := 0.0
var flight_remaining_seconds := 0.0
var afterimage: RefCounted = AfterimageState.new()
var _down_pressed := false
var _first_tap_msec := -1
var _left_pressed := false
var _right_pressed := false
var _first_tap_msec_left := -1
var _first_tap_msec_right := -1
var _glide_speed := 0.0
var _glide_dir := 0.0
var _wave_spawn_msec := -1
var _wave_active_until_msec := -1
var _wave_center_x := 380.0
var _wave_floor_y := 700.0
var _wave_hit_available := false
var _wave_clock_msec := 0
var _owns_horizontal_motion := false
var _rearm_until_msec := 0
var _launch_x := 0.0
var _last_pos := Vector2.ZERO
var _paddle_size := Vector2(155.0, 50.0)
var _glide_trail_frame := false
var _wave_consumed: Dictionary = {}
var _wave_front_consumed := 0
var _fast_landing := false
var _force_floor_pending := false
var _skill_runtime: Object = null
var _first_click_msec := -1
var _card_cost_pending := 0.0
var _last_card_cast := ""


func _init() -> void:
	afterimage.configure(TRAIL_PROFILE)


func prewarm_assets_step() -> bool:
	return true


func reset_round() -> void:
	force_land()
	_rearm_until_msec = 0
	_down_pressed = false
	_left_pressed = false
	_right_pressed = false


func reset() -> void:
	reset_round()


func force_land() -> void:
	_force_floor_pending = true
	if state != Phase.IDLE and _skill_runtime != null and _skill_runtime.has_method("end_card_mode"):
		_skill_runtime.end_card_mode(Time.get_ticks_msec())
	_first_click_msec = -1
	state = Phase.IDLE
	offset_y = 0.0
	launch_t = 0.0
	flight_remaining_seconds = 0.0
	_clear_taps()
	_glide_speed = 0.0
	_glide_dir = 0.0
	_wave_spawn_msec = -1
	_wave_active_until_msec = -1
	_wave_hit_available = false
	_wave_consumed.clear()
	_wave_front_consumed = 0
	_owns_horizontal_motion = false
	_glide_trail_frame = false
	_fast_landing = false
	afterimage.reset()


func is_player_control_locked() -> bool:
	return state == Phase.LAUNCH


func is_airborne() -> bool:
	return state != Phase.IDLE


# 비행 중에는 기존 초식 전부 봉인(피드백26-2). 이름은 호환용 인자.
func is_sealing_skill(_skill_name: String) -> bool:
	return is_airborne()


# 조작 경로용: 비행 중 기존 초식이 읽는 입력 스냅샷에서 초식 트리거와 방향/상승키를 지운다(이동·고도·활주는
# 컨트롤러가 원본 스냅샷을 따로 읽는다).
# 쿨다운 틱은 계속 돌아야 하므로 각 초식의 update_input 은 그대로 부르고 스냅샷만 봉인한다.
static func seal_skill_inputs(snapshot: Dictionary) -> Dictionary:
	var sealed := snapshot.duplicate()
	for key in SEALED_INPUT_KEYS:
		if sealed.has(key):
			sealed[key] = false
	sealed["power_smash_direction"] = 0
	sealed["direction"] = 0.0
	return sealed


func get_skill_runtime() -> Object:
	return _skill_runtime


func get_last_card_cast() -> String:
	return _last_card_cast


func _resolve_skill_runtime(deps: Dictionary) -> Object:
	if _skill_runtime == null:
		var registry: Object = deps.get("registry", null)
		if registry != null and registry.has_method("get_cached_instance"):
			_skill_runtime = registry.get_cached_instance(SKILL_RUNTIME_KEY)
	return _skill_runtime


# 비행(FLY) 중 카드 입력. 좌클릭 1회 = 천뢰반격(사용자 결정 2026-09-16, 2연타 폐기), 우클릭 = 뇌령주.
# 비용은 호출자가 special_gauge 에서 뺀다.
func _update_card_inputs(snapshot: Dictionary, current_msec: int, special_gauge: float, player_pos: Vector2, deps: Dictionary) -> float:
	var runtime := _resolve_skill_runtime(deps)
	if runtime == null or state != Phase.FLY:
		_first_click_msec = -1
		return 0.0
	var cost := 0.0
	var origin := player_pos + Vector2(_paddle_size.x * 0.5, 0.0)
	_first_click_msec = -1
	if bool(snapshot.get("mouse_left_just_pressed", false)) and runtime.can_cast(CARD_SOLAR_BOLT, current_msec, special_gauge - cost):
		cost += float(runtime.request_cast(CARD_SOLAR_BOLT, current_msec, origin))
		_last_card_cast = CARD_SOLAR_BOLT
	if bool(snapshot.get("secondary_action_just_pressed", false)) and runtime.can_cast(CARD_THUNDER_ORB, current_msec, special_gauge - cost):
		cost += float(runtime.request_cast(CARD_THUNDER_ORB, current_msec, origin))
		_last_card_cast = CARD_THUNDER_ORB
	return cost


func is_flying() -> bool:
	return state == Phase.FLY


func update_input(snapshot: Dictionary, current_msec: int, special_gauge: float,
		player_pos: Vector2, config: Dictionary, deps: Dictionary) -> Dictionary:
	var down := bool(snapshot.get("down_pressed", false))
	var down_edge := down and not _down_pressed
	_down_pressed = down
	var left := bool(snapshot.get("left_pressed", false))
	var right := bool(snapshot.get("right_pressed", false))
	var left_edge := left and not _left_pressed
	var right_edge := right and not _right_pressed
	_left_pressed = left
	_right_pressed = right
	_owns_horizontal_motion = false
	_wave_clock_msec = current_msec
	_paddle_size = Vector2(float(config.get("paddle_width", 155.0)), float(config.get("paddle_height", 50.0)))
	var floor_y := float(config.get("player_floor_y", 750.0 - _paddle_size.y))
	var fps_scale := maxf(0.0, float(config.get("fps_scale", 1.0)))
	var skill_config: Object = deps.get("skill_config", null)
	var equipped: bool = skill_config != null and skill_config.is_skill_equipped(SKILL_NAME)
	var land_lock := bool(config.get("nimbus_land_lock", false))
	var hold_lock := bool(config.get("nimbus_hold_lock", false))
	var activated := false
	var mystic_landed := false
	var was_airborne := is_airborne()
	var runtime := _resolve_skill_runtime(deps)
	_card_cost_pending = 0.0
	if equipped and bool(config.get("ball_active", true)) and not land_lock and not hold_lock and state == Phase.FLY:
		_card_cost_pending = _update_card_inputs(snapshot, current_msec, special_gauge, player_pos, deps)
	if not equipped or not bool(config.get("ball_active", true)):
		force_land()
	elif land_lock:
		_clear_taps()
		if is_airborne():
			_begin_land(true)
	elif hold_lock:
		# Item poses keep flight ticking but must not retain a deferred S command.
		_clear_taps()
	elif bool(snapshot.get("mouse_left_pressed", false)):
		# GRT-019/050: synchronize levels, discard claimed taps, never defer them.
		_clear_taps()
	elif state == Phase.LAUNCH or state == Phase.LAND:
		_clear_taps()
	elif state == Phase.IDLE and not _can_launch(current_msec, special_gauge, deps):
		_clear_taps()
	elif down_edge:
		_first_tap_msec_left = -1
		_first_tap_msec_right = -1
		var double_tap := _first_tap_msec >= 0 and current_msec - _first_tap_msec <= DOUBLE_TAP_MSEC
		_first_tap_msec = -1 if double_tap else current_msec
		if double_tap and state == Phase.FLY:
			# 운폭낙하: 즉시 착지 + 구름장막(파동) + 비행 종료(비행당 1회, 기력 0).
			if runtime != null and runtime.has_method("request_cast"):
				runtime.request_cast(CARD_CLOUD_DROP, current_msec, player_pos)
				_last_card_cast = CARD_CLOUD_DROP
			_finish_land(current_msec, skill_config, deps)
			_wave_spawn_msec = current_msec
			_wave_active_until_msec = current_msec + WAVE_HOLD_MSEC + WAVE_FADE_MSEC
			_wave_floor_y = floor_y
			_wave_center_x = float(config.get("width", 760.0)) * 0.5
			_wave_hit_available = true
			mystic_landed = true
			_owns_horizontal_motion = true
			var audio: Object = deps.get("audio", null)
			if audio != null and audio.has_method("play_nimbus_launch"):
				audio.play_nimbus_launch()
		elif double_tap and _can_launch(current_msec, special_gauge, deps):
			state = Phase.LAUNCH
			# 사용자 2026-09-25 "대시 직후 통제불능 상태일 때도 즉시": 대시 후딜(경직) 중에도 뜬다. 비행 중엔 대시 상태기가 돌지
			# 않으므로(update_dash_recharge_only 만) 남은 경직이 착지 뒤로 밀려 되살아나지 않게 이륙 프레임에 끊는다.
			var launch_dash: Object = deps.get("dash_state", null)
			if launch_dash != null and launch_dash.has_method("is_recovering") and bool(launch_dash.is_recovering()) and launch_dash.has_method("clear_recovery"):
				launch_dash.clear_recovery()
			if runtime != null and runtime.has_method("begin_card_mode"):
				runtime.begin_card_mode(current_msec)
			_first_click_msec = -1
			launch_t = 0.0
			flight_remaining_seconds = FLIGHT_SECONDS
			_launch_x = player_pos.x
			_fast_landing = false
			afterimage.reset()
			activated = true
			var audio: Object = deps.get("audio", null)
			if audio != null and audio.has_method("play_nimbus_launch"):
				audio.play_nimbus_launch()
	elif left_edge or right_edge:
		_first_tap_msec = -1
		if state != Phase.FLY or (left_edge and right_edge):
			_clear_taps()
		else:
			var first := _first_tap_msec_left if left_edge else _first_tap_msec_right
			var double_tap := first >= 0 and current_msec - first <= DOUBLE_TAP_MSEC
			_clear_taps()
			if double_tap:
				_begin_glide(-1.0 if left_edge else 1.0, deps, current_msec, player_pos)
			elif left_edge:
				_first_tap_msec_left = current_msec
			else:
				_first_tap_msec_right = current_msec
	var next_pos := player_pos
	if mystic_landed:
		next_pos = Vector2(_wave_center_x - _paddle_size.x * 0.5, floor_y)
	var gauge := maxf(0.0, special_gauge - _get_skill_cost(skill_config)) if activated else special_gauge
	gauge = maxf(0.0, gauge - _card_cost_pending)
	if state == Phase.LAUNCH or state == Phase.FLY:
		# Start at 12 on the activation frame. Tick simulation time, including
		# launch and item holds; paused gameplay must not spend this duration.
		if not activated:
			flight_remaining_seconds = maxf(0.0, flight_remaining_seconds - fps_scale / 60.0)
		if state == Phase.LAUNCH:
			launch_t = minf(1.0, launch_t + fps_scale / (60.0 * LAUNCH_SECONDS))
			offset_y = LAUNCH_HEIGHT * (1.0 - pow(1.0 - launch_t, 3.0))
			next_pos.x = _launch_x
			if launch_t >= 1.0 or is_equal_approx(launch_t, 1.0):
				launch_t = 1.0
				state = Phase.FLY
		else:
			var vertical := float(bool(snapshot.get("up_pressed", false))) - float(down)
			if hold_lock:
				vertical = 0.0
			offset_y = clampf(offset_y + vertical * VERTICAL_SPEED * fps_scale, 0.0, MAX_HEIGHT)
		if is_zero_approx(flight_remaining_seconds):
			_begin_land()
	elif state == Phase.LAND:
		offset_y = maxf(0.0, offset_y - (LAND_FAST_SPEED if _fast_landing else LAND_SPEED) * fps_scale)
		if is_zero_approx(offset_y):
			_finish_land(current_msec, skill_config, deps)
	if state == Phase.FLY and _glide_speed > 0.0:
		_owns_horizontal_motion = true
		var target_x := next_pos.x + _glide_speed * _glide_dir * fps_scale
		var left_wall := float(config.get("play_left", 0.0))
		var right_wall := float(config.get("play_right", 760.0)) - _paddle_size.x
		next_pos.x = clampf(target_x, left_wall, right_wall)
		# 활주가 이 프레임을 옮겼다(벽에 닿아 멈추는 마지막 프레임 포함) → finalize_position 이 촘촘한 궤적으로 샘플링한다.
		_glide_trail_frame = true
		_glide_speed *= pow(Weather.ICE_DASH_SLIDE_DECAY, fps_scale)
		if _glide_speed < 1.0 or target_x <= left_wall or target_x >= right_wall:
			_glide_speed = 0.0
	if was_airborne or is_airborne() or land_lock or _force_floor_pending:
		next_pos.y = floor_y - offset_y
		_force_floor_pending = false
	_last_pos = next_pos
	# 사용자 2026-09-25: 이륙(LAUNCH) 부유 동안은 조작·카드가 잠긴다 → 카드 4장이 남은 이륙 비율만큼 짧은 쿨 링을 돌린다.
	# 카드 준비 판정(can_cast)도 같은 값을 본다(표시 = 실제 발동 술어).
	if runtime != null and runtime.has_method("set_launch_lock_ratio"):
		runtime.set_launch_lock_ratio(1.0 - launch_t if state == Phase.LAUNCH else 0.0)
	return {"player_pos": next_pos, "special_gauge": gauge, "activated": activated, "mystic_landed": mystic_landed}


func _clear_taps() -> void:
	_first_tap_msec = -1
	_first_tap_msec_left = -1
	_first_tap_msec_right = -1


func _begin_glide(direction: float, deps: Dictionary, current_msec: int = 0, player_pos: Vector2 = Vector2.ZERO) -> void:
	var dash: Object = deps.get("dash_state", null)
	if dash == null or not dash.has_full_dash_token():
		return
	# 피드백28 C8: 근두운활주 카드(쿨 5초). 쿨 중이면 활주 칸도 쓰지 않는다.
	var runtime := _resolve_skill_runtime(deps)
	if runtime != null and runtime.has_method("can_cast") and not bool(runtime.can_cast(CARD_GLIDE_DASH, current_msec, 0.0)):
		return
	if not dash.token_state.consume_full_dash_token(dash._get_dash_recharge_frames(deps.get("runtime_perk_state"), deps.get("registry"))):
		return
	_glide_speed = Weather.ICE_DASH_SLIDE_INITIAL_SPEED * GLIDE_SPEED_SCALE
	_glide_dir = direction
	if runtime != null and runtime.has_method("request_cast"):
		runtime.request_cast(CARD_GLIDE_DASH, current_msec, player_pos)
		_last_card_cast = CARD_GLIDE_DASH


func _finish_land(current_msec: int, skill_config: Object, deps: Dictionary) -> void:
	force_land()
	_rearm_until_msec = current_msec + REARM_MSEC
	var skill_state: Object = deps.get("skill_state", null)
	if skill_state != null:
		skill_state.trigger_configured_cooldown(SKILL_NAME, current_msec, skill_config)


func _get_skill_cost(skill_config: Object) -> float:
	return float(skill_config.get_skill_cost(SKILL_NAME)) if skill_config != null and skill_config.has_method("get_skill_cost") else MIN_GAUGE


func get_flight_remaining_seconds() -> float:
	return flight_remaining_seconds if state == Phase.LAUNCH or state == Phase.FLY else 0.0


func _can_launch(current_msec: int, gauge: float, deps: Dictionary) -> bool:
	if state != Phase.IDLE or gauge < _get_skill_cost(deps.get("skill_config")) or current_msec < _rearm_until_msec:
		return false
	# 활주 중에는 못 뜨지만 활주 뒤 경직(후딜) 중에는 뜬다(사용자 2026-09-25). 경직은 이륙 프레임에 끊는다.
	var dash: Object = deps.get("dash_state", null)
	if dash != null and dash.is_active():
		return false
	var wheel: Object = deps.get("smasher_wheel_state", null)
	if wheel != null and wheel.is_active():
		return false
	var skill_state: Object = deps.get("skill_state", null)
	return skill_state == null or skill_state.get_configured_cooldown_remaining(SKILL_NAME, current_msec, deps.get("skill_config")) <= 0.0


func _begin_land(fast: bool = false) -> void:
	_glide_speed = 0.0
	flight_remaining_seconds = 0.0
	state = Phase.LAND
	_fast_landing = _fast_landing or fast
	_clear_taps()
	afterimage.reset()


func apply_movement_config(config: Dictionary, player_speed: float, direction: float) -> Dictionary:
	if _owns_horizontal_motion:
		var owned := config.duplicate()
		owned["paddle_max_speed_multiplier"] = 0.0
		owned["gravitybelt_instant_movement"] = true
		return owned
	if state != Phase.FLY and state != Phase.LAND:
		return config
	var result := config.duplicate()
	result["paddle_max_speed_multiplier"] = float(config.get("paddle_max_speed_multiplier", 1.0)) * FLY_SPEED_MULT
	if player_speed * direction < 0.0:
		result["paddle_turn_decel"] = float(config.get("paddle_turn_decel", 1.0)) / 1.15
		result["paddle_accel"] = float(config.get("paddle_accel", 0.5)) / 1.15
	return result


func finalize_position(current_msec: int, player_pos: Vector2) -> void:
	_wave_clock_msec = current_msec
	# Sample after horizontal movement, so actor, collision and trail share one position.
	if is_flying() and _glide_trail_frame:
		afterimage.update_trail_dense(current_msec, player_pos, _paddle_size, GLIDE_TRAIL_SPACING_PX, GLIDE_TRAIL_MAX_SAMPLES)
	elif is_flying():
		afterimage.update_trail(current_msec, player_pos, _paddle_size)
	else:
		afterimage.update(current_msec, player_pos, _paddle_size)
	_glide_trail_frame = false
	_last_pos = player_pos


# 궤적 구름은 맞은 샘플 하나만 흩어진다(TRAIL_PROFILE.consume_single_sample). 나머지 구름과 이어지는 샘플은 계속 받아친다.
func consume_afterimage_hit(sample_id: int, impact_pos: Vector2, current_msec: int) -> bool:
	return bool(afterimage.consume_hit(sample_id, impact_pos, current_msec))


func get_ball_collision_context() -> Dictionary:
	var result: Dictionary = afterimage.get_ball_collision_context()
	if _wave_hit_available and _wave_clock_msec < _wave_active_until_msec:
		var keys: Array[int] = []
		var segments := _wave_segments(_wave_clock_msec, keys)
		# 아직 아무 조각도 보이지 않으면(착지 직후) 판정도 없다.
		if not segments.is_empty():
			# 조각마다 판정 사각 하나. 반사 각도는 조각이 아니라 보이는 구름 전체(bounce_rect)를 가상 패들로 삼는다(검출기 계약).
			# 조각은 이미 그려진 실루엣 안으로 물려 있으므로 검출기의 기본 5px 키움을 끈다(hitbox_padding=0) — 켜면 투명 여백을 맞춘다.
			# id = 조각 고정 키(WaveGeometry.puff_key): 맞은 조각을 consume_wave_hit 가 그대로 찾는다(목록 순서는 퍼지면서 바뀐다).
			var bounce_rect := _wave_span_rect(segments)
			var entries: Array = []
			for index in range(segments.size()):
				entries.append({"id": keys[index], "source": "nimbus_wave", "rect": segments[index], "bounce_rect": bounce_rect, "hitbox_padding": 0.0})
			result["warp_gate_afterimage_rects"] = entries
	return result


# 피드백29-7 코덱스 리뷰 P2(2026-09-18/19): 판정 = 지금 "보이는" 앞 겹 조각(부풀기 문턱 이상)마다의 2D 내접 사각.
# 표현기(stage1_nimbus_wave_presentation)와 같은 배치(smasher_nimbus_wave_geometry.puff_placement)를 쓰므로
# 그려진 조각 밖의 공(아직 안 부푼 자리, 위로 말린 끝 조각 아래 빈 공간)은 맞지 않는다.
func _wave_segments(current_msec: int, keys_out: Variant = null) -> Array[Rect2]:
	var age_sec := maxf(0.0, float(current_msec - _wave_spawn_msec)) / 1000.0
	return WaveGeometry.hit_segments(age_sec, _wave_full_half_width(), float(WAVE_SPREAD_MSEC) / 1000.0, _wave_visual_alpha(current_msec), _wave_center_x, _wave_floor_y, _paddle_size.y, _wave_consumed, keys_out)


# 보이는 구름 전체의 x 합집합 × 바닥 사각(패들 높이). 반사 가상 패들·표시 컨텍스트의 "rect". 조각이 없으면 폭 0.
func _wave_span_rect(segments: Array[Rect2]) -> Rect2:
	var span := WaveGeometry.segments_x_span(segments)
	if span.x > span.y:
		return Rect2(_wave_center_x, _wave_floor_y, 0.0, _paddle_size.y)
	return Rect2(span.x, _wave_floor_y, span.y - span.x, _paddle_size.y)


func _wave_full_half_width() -> float:
	return _paddle_size.x * 0.5 + WAVE_REACH


func _wave_visual_alpha(current_msec: int) -> float:
	return clampf(float(_wave_active_until_msec - current_msec) / WAVE_VISUAL_FADE_MSEC, 0.0, 1.0)


func _wave_rect() -> Rect2:
	return _wave_span_rect(_wave_segments(_wave_clock_msec))


# 공이 장막 조각 puff_key 에 닿았다(볼 경로가 충돌 항목 id 와 충돌 지점을 넘긴다). 그 조각 둘레만 흩어지고 장막은 남는다.
# 흩어진 조각은 판정·표시에서 빠지고, 앞 겹이 다 흩어지면 남은 뒤 겹도 함께 흩어지며 판정이 끝난다. 반환 = 실제로 흩어졌는가.
func consume_wave_hit(puff_key: int = -1, impact_pos: Vector2 = Vector2.INF) -> bool:
	if not _wave_hit_available or _wave_clock_msec >= _wave_active_until_msec or _wave_consumed.has(puff_key):
		return false
	var age_msec := maxi(0, _wave_clock_msec - _wave_spawn_msec)
	var age_sec := float(age_msec) / 1000.0
	var half_reach := _wave_full_half_width()
	var hit_index := WaveGeometry.key_index(puff_key)
	var hit_side := WaveGeometry.key_side(puff_key)
	var impact_offset_x := impact_pos.x - _wave_center_x if is_finite(impact_pos.x) else WaveGeometry.puff_offset_x(hit_index, hit_side, age_sec, half_reach, false)
	var keys := WaveGeometry.consume_keys_near(puff_key, impact_offset_x, age_sec, half_reach, float(WAVE_SPREAD_MSEC) / 1000.0, _wave_visual_alpha(_wave_clock_msec), _paddle_size.y)
	if keys.is_empty():
		return false
	var mark := Vector2(float(age_msec), impact_offset_x)
	for key in keys:
		_mark_wave_consumed(key, mark)
	if _wave_front_consumed >= WaveGeometry.front_puff_count(half_reach):
		_wave_hit_available = false
		for side: int in [1, -1]:
			for index in range(WaveGeometry.count_side(half_reach) + 1):
				if side > 0 or index > 0:
					_mark_wave_consumed(WaveGeometry.puff_key(index, side, true), mark)
	return true


func _mark_wave_consumed(key: int, mark: Vector2) -> void:
	if _wave_consumed.has(key):
		return
	_wave_consumed[key] = mark
	if not WaveGeometry.key_is_back(key):
		_wave_front_consumed += 1


func get_wave_consumed_count() -> int:
	return _wave_consumed.size()


func get_actor_draw_context() -> Dictionary:
	var puffs: Array[Dictionary] = afterimage.get_smoke_puffs().duplicate()
	if _wave_clock_msec < _wave_active_until_msec:
		var alpha := _wave_visual_alpha(_wave_clock_msec)
		var full_half_width := _wave_full_half_width()
		# consumed: 흩어진 조각(puff_key → Vector2(흩어진 장막 나이 ms, 충돌 x 오프셋)). 표현기가 빼고, 흩어지는 조각으로 그린다.
		puffs.append({"source": "nimbus_wave", "rect": _wave_rect(), "alpha": alpha,
			"full_rect": Rect2(_wave_center_x - full_half_width, _wave_floor_y, full_half_width * 2.0, _paddle_size.y),
			"center_x": _wave_center_x, "age_msec": maxi(0, _wave_clock_msec - _wave_spawn_msec), "spread_msec": WAVE_SPREAD_MSEC,
			"consumed": _wave_consumed, "scatter_msec": WAVE_SCATTER_MSEC})
	var now := Time.get_ticks_msec()
	return {"state": state, "offset_y": offset_y, "launch_t": launch_t,
		"trail_samples": afterimage.get_actor_draw_context().get("warp_gate_afterimage_samples", []),
		"smoke_puffs": puffs,
		"cloud_anchor": _last_pos + Vector2(_paddle_size.x * 0.5, _paddle_size.y),
		"airborne": is_airborne(),
		"card_mode": _skill_runtime != null and bool(_skill_runtime.is_card_mode()),
		"card_flip_progress": float(_skill_runtime.get_flip_progress(now)) if _skill_runtime != null else -1.0}


func get_snapshot() -> Dictionary:
	return {"state": state, "offset_y": offset_y, "launch_t": launch_t,
		"flight_remaining_seconds": get_flight_remaining_seconds()}


func apply_snapshot(snapshot: Dictionary, player_pos: Vector2, paddle_size: Vector2) -> void:
	state = clampi(int(snapshot.get("state", Phase.IDLE)), Phase.IDLE, Phase.LAND) as Phase
	offset_y = clampf(float(snapshot.get("offset_y", 0.0)), 0.0, MAX_HEIGHT)
	launch_t = clampf(float(snapshot.get("launch_t", 0.0)), 0.0, 1.0)
	flight_remaining_seconds = clampf(float(snapshot.get("flight_remaining_seconds", FLIGHT_SECONDS)), 0.0, FLIGHT_SECONDS) if state == Phase.LAUNCH or state == Phase.FLY else 0.0
	_last_pos = player_pos
	_paddle_size = paddle_size
