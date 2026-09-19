extends RefCounted

const GamepadVibrationSettings := preload("res://scripts/core/gamepad_vibration_settings.gd")

const GAUGE_GAIN_FLASH_DURATION := 0.45
const DASH_FLASH_DURATION := 0.55
# 피드백29-1 보강(2026-09-19): 방울 흔들림은 충전 플래시(0.55초)와 따로 1.0초를 산다 — 플래시의 밝은 빛이 꺼진 뒤에도
# 흔들리는 방울이 남아야 "충전됐다" 가 눈에 들어온다.
const DASH_BELL_WOBBLE_DURATION := 1.0
const PADDLE_HIT_VIBRATION_BASE_SPEED := 7.65
const PADDLE_HIT_VIBRATION_MAX_SPEED := 35.0
const PADDLE_HIT_VIBRATION_MIN_INTERVAL_MSEC := 45
const PADDLE_HIT_VIBRATION_MIN_DURATION := 0.08
const PADDLE_HIT_VIBRATION_MAX_DURATION := 0.16
const PADDLE_HIT_VIBRATION_MIN_WEAK := 0.25
const PADDLE_HIT_VIBRATION_MAX_WEAK := 0.85
const PADDLE_HIT_VIBRATION_MIN_STRONG := 0.45
const PADDLE_HIT_VIBRATION_MAX_STRONG := 1.0
const PADDLE_HIT_VIBRATION_SPEED_CURVE := 0.75
const DRIVE_HIT_VIBRATION_WEAK := 0.78
const DRIVE_HIT_VIBRATION_STRONG := 1.0
const DRIVE_HIT_VIBRATION_DURATION := 0.18
const POWER_SMASH_HIT_VIBRATION_WEAK := 1.0
const POWER_SMASH_HIT_VIBRATION_STRONG := 1.0
const POWER_SMASH_HIT_VIBRATION_DURATION := 0.28
const SHAKE_TIMER_EPSILON := 0.000001

var screen_shake := 0.0
var screen_shake_intensity := 0.0
# 사각/지속 채널은 원본 pygame처럼 duration 동안 전체 진폭을 유지한 뒤 하드 스톱한다.
# 감쇠 채널은 별도 X/Y 피크에서 0까지 선형 감쇠하며 최종 진폭은 축별 max로 합친다.
var sustained_shake_timer := 0.0
var sustained_shake_intensity := 0.0
var decaying_shake_timer := 0.0
var decaying_shake_duration := 0.0
var decaying_shake_peak := Vector2.ZERO
var decaying_shake_envelopes: Array[Dictionary] = []
var fixed_shake_offset := Vector2.ZERO
var gauge_flash_timer := 0.0
var dash_flash_timer := 0.0
var dash_bell_wobble_timer := 0.0
var dash_divider_anim_progress := 1.0
var dash_prev_token_max := 1
var _last_paddle_hit_vibration_msec := -1000000


func update(delta: float, dash_token_max: int) -> void:
	fixed_shake_offset = Vector2.ZERO
	screen_shake = maxf(0.0, screen_shake - delta)
	if screen_shake <= SHAKE_TIMER_EPSILON:
		screen_shake = 0.0
		screen_shake_intensity = 0.0
	sustained_shake_timer = maxf(0.0, sustained_shake_timer - delta)
	if sustained_shake_timer <= SHAKE_TIMER_EPSILON:
		sustained_shake_timer = 0.0
		sustained_shake_intensity = 0.0
	var active_decaying_envelopes: Array[Dictionary] = []
	for envelope in decaying_shake_envelopes:
		var next_envelope := envelope.duplicate()
		next_envelope["timer"] = maxf(0.0, float(next_envelope.get("timer", 0.0)) - delta)
		if float(next_envelope.get("timer", 0.0)) > SHAKE_TIMER_EPSILON:
			active_decaying_envelopes.append(next_envelope)
	decaying_shake_envelopes = active_decaying_envelopes
	_sync_decaying_shake_summary()
	gauge_flash_timer = max(0.0, gauge_flash_timer - delta)
	dash_flash_timer = max(0.0, dash_flash_timer - delta)
	dash_bell_wobble_timer = maxf(0.0, dash_bell_wobble_timer - delta)
	if dash_token_max != dash_prev_token_max:
		dash_prev_token_max = dash_token_max
	# The retired divider reveal looked like a loose stick moving inside the orb.
	# Keep the static token separator for readability, but never animate its length.
	dash_divider_anim_progress = 1.0


func reset_round(dash_token_max: int) -> void:
	fixed_shake_offset = Vector2.ZERO
	screen_shake = 0.0
	screen_shake_intensity = 0.0
	sustained_shake_timer = 0.0
	sustained_shake_intensity = 0.0
	decaying_shake_timer = 0.0
	decaying_shake_duration = 0.0
	decaying_shake_peak = Vector2.ZERO
	decaying_shake_envelopes.clear()
	gauge_flash_timer = 0.0
	dash_flash_timer = 0.0
	dash_bell_wobble_timer = 0.0
	dash_divider_anim_progress = 1.0
	dash_prev_token_max = max(1, dash_token_max)
	stop_gamepad_vibration()


func set_screen_shake(amount: float, intensity: float) -> void:
	screen_shake = amount
	screen_shake_intensity = intensity


func max_screen_shake(amount: float, intensity: float) -> void:
	screen_shake = max(screen_shake, amount)
	screen_shake_intensity = max(screen_shake_intensity, intensity)


# duration초 동안 ±intensity를 감쇠 없이 유지한다(pygame 원본의 사각 포락 셰이크).
func max_sustained_screen_shake(duration: float, intensity: float) -> void:
	sustained_shake_timer = maxf(sustained_shake_timer, duration)
	sustained_shake_intensity = maxf(sustained_shake_intensity, intensity)


# X/Y 피크에서 0까지 duration초 동안 선형 감쇠한다. 재발동은 남은 시간과
# 새 요청 시간을 max로 합쳐 pygame의 max(timer, frames) 규칙을 보존한다.
func max_decaying_screen_shake(duration_sec: float, peak_x_px: float, peak_y_px: float) -> void:
	var safe_duration := maxf(0.0, duration_sec)
	var safe_peak := Vector2(maxf(0.0, peak_x_px), maxf(0.0, peak_y_px))
	if safe_duration <= SHAKE_TIMER_EPSILON or safe_peak == Vector2.ZERO:
		return
	for index in range(decaying_shake_envelopes.size()):
		var envelope := decaying_shake_envelopes[index]
		var envelope_peak: Vector2 = envelope.get("peak", Vector2.ZERO)
		if not envelope_peak.is_equal_approx(safe_peak):
			continue
		envelope["timer"] = maxf(float(envelope.get("timer", 0.0)), safe_duration)
		envelope["duration"] = maxf(float(envelope.get("duration", 0.0)), safe_duration)
		decaying_shake_envelopes[index] = envelope
		_sync_decaying_shake_summary()
		return
	decaying_shake_envelopes.append({
		"timer": safe_duration,
		"duration": safe_duration,
		"peak": safe_peak,
	})
	_sync_decaying_shake_summary()


func push_fixed_shake_offset(offset: Vector2) -> void:
	fixed_shake_offset += offset


func trigger_gauge_flash() -> void:
	gauge_flash_timer = GAUGE_GAIN_FLASH_DURATION


func trigger_dash_flash() -> void:
	dash_flash_timer = DASH_FLASH_DURATION
	dash_bell_wobble_timer = DASH_BELL_WOBBLE_DURATION


func trigger_paddle_hit_vibration(
	ball_speed: float,
	is_player: bool = true,
	drive_activated: bool = false,
	power_activated: bool = false
) -> bool:
	var vibration: Dictionary = GamepadVibrationSettings.apply_vibration_sensitivity(
		build_paddle_hit_vibration(ball_speed, is_player, drive_activated, power_activated)
	)
	if vibration.is_empty():
		return false
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_paddle_hit_vibration_msec < PADDLE_HIT_VIBRATION_MIN_INTERVAL_MSEC:
		return false
	if not _start_gamepad_vibration(vibration):
		return false
	_last_paddle_hit_vibration_msec = now_msec
	return true


func build_paddle_hit_vibration(
	ball_speed: float,
	is_player: bool = true,
	drive_activated: bool = false,
	power_activated: bool = false
) -> Dictionary:
	if not is_player or ball_speed <= 0.0:
		return {}
	if power_activated:
		return {
			"weak": POWER_SMASH_HIT_VIBRATION_WEAK,
			"strong": POWER_SMASH_HIT_VIBRATION_STRONG,
			"duration": POWER_SMASH_HIT_VIBRATION_DURATION,
			"speed_ratio": 1.0,
			"intensity": 1.0,
			"profile": "power_smash",
		}
	if drive_activated:
		return {
			"weak": DRIVE_HIT_VIBRATION_WEAK,
			"strong": DRIVE_HIT_VIBRATION_STRONG,
			"duration": DRIVE_HIT_VIBRATION_DURATION,
			"speed_ratio": 1.0,
			"intensity": 1.0,
			"profile": "drive",
		}
	var speed_span: float = max(0.001, PADDLE_HIT_VIBRATION_MAX_SPEED - PADDLE_HIT_VIBRATION_BASE_SPEED)
	var speed_ratio: float = clamp((ball_speed - PADDLE_HIT_VIBRATION_BASE_SPEED) / speed_span, 0.0, 1.0)
	var intensity: float = pow(speed_ratio, PADDLE_HIT_VIBRATION_SPEED_CURVE)
	return {
		"weak": lerp(PADDLE_HIT_VIBRATION_MIN_WEAK, PADDLE_HIT_VIBRATION_MAX_WEAK, intensity),
		"strong": lerp(PADDLE_HIT_VIBRATION_MIN_STRONG, PADDLE_HIT_VIBRATION_MAX_STRONG, intensity),
		"duration": lerp(PADDLE_HIT_VIBRATION_MIN_DURATION, PADDLE_HIT_VIBRATION_MAX_DURATION, intensity),
		"speed_ratio": speed_ratio,
		"intensity": intensity,
		"profile": "normal",
	}


func stop_gamepad_vibration() -> void:
	for joypad in Input.get_connected_joypads():
		Input.stop_joy_vibration(int(joypad))


func _start_gamepad_vibration(vibration: Dictionary) -> bool:
	var joypads: Array = Input.get_connected_joypads()
	if joypads.is_empty():
		return false
	for joypad in joypads:
		Input.start_joy_vibration(
			int(joypad),
			float(vibration.get("weak", 0.0)),
			float(vibration.get("strong", 0.0)),
			float(vibration.get("duration", 0.0))
		)
	return true


func get_shake_offset() -> Vector2:
	var amplitude := get_shake_amplitude_axes()
	var random_offset := Vector2.ZERO
	if amplitude != Vector2.ZERO:
		random_offset = Vector2(
			randf_range(-amplitude.x, amplitude.x),
			randf_range(-amplitude.y, amplitude.y)
		)
	return fixed_shake_offset + random_offset


# 스칼라 API는 기존 소비자 호환용이며 축별 최댓값을 반환한다.
func get_shake_amplitude() -> float:
	var amplitude_axes := get_shake_amplitude_axes()
	return maxf(amplitude_axes.x, amplitude_axes.y)


func get_shake_amplitude_axes() -> Vector2:
	var square_amplitude := 0.0
	if screen_shake > 0.0:
		square_amplitude = screen_shake_intensity
	if sustained_shake_timer > 0.0:
		square_amplitude = maxf(square_amplitude, sustained_shake_intensity)
	var amplitude := Vector2(square_amplitude, square_amplitude)
	var decaying_amplitude := get_decaying_shake_amplitude()
	return Vector2(
		maxf(amplitude.x, decaying_amplitude.x),
		maxf(amplitude.y, decaying_amplitude.y)
	)


func get_decaying_shake_amplitude() -> Vector2:
	var amplitude := Vector2.ZERO
	for envelope in decaying_shake_envelopes:
		var duration := float(envelope.get("duration", 0.0))
		if duration <= SHAKE_TIMER_EPSILON:
			continue
		var remaining_ratio := clampf(float(envelope.get("timer", 0.0)) / duration, 0.0, 1.0)
		var envelope_amplitude: Vector2 = envelope.get("peak", Vector2.ZERO) * remaining_ratio
		amplitude = Vector2(
			maxf(amplitude.x, envelope_amplitude.x),
			maxf(amplitude.y, envelope_amplitude.y)
		)
	return amplitude


func _sync_decaying_shake_summary() -> void:
	decaying_shake_timer = 0.0
	decaying_shake_duration = 0.0
	decaying_shake_peak = Vector2.ZERO
	for envelope in decaying_shake_envelopes:
		decaying_shake_timer = maxf(decaying_shake_timer, float(envelope.get("timer", 0.0)))
		decaying_shake_duration = maxf(decaying_shake_duration, float(envelope.get("duration", 0.0)))
		var envelope_peak: Vector2 = envelope.get("peak", Vector2.ZERO)
		decaying_shake_peak = Vector2(
			maxf(decaying_shake_peak.x, envelope_peak.x),
			maxf(decaying_shake_peak.y, envelope_peak.y)
		)


func get_gauge_flash_timer() -> float:
	return gauge_flash_timer


func get_gauge_flash_duration() -> float:
	return GAUGE_GAIN_FLASH_DURATION


func get_dash_flash_timer() -> float:
	return dash_flash_timer


func get_dash_flash_duration() -> float:
	return DASH_FLASH_DURATION


func get_dash_bell_wobble_timer() -> float:
	return dash_bell_wobble_timer


func get_dash_bell_wobble_duration() -> float:
	return DASH_BELL_WOBBLE_DURATION


func get_dash_divider_anim_progress() -> float:
	return dash_divider_anim_progress
