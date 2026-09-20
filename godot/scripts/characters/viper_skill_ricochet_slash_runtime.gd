extends RefCounted

# RS-1: player pass owns the swing; only the ball pass advances projectiles.
const WallLeap := preload("res://scripts/characters/viper_skill_wall_leap_runtime.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const ViperRicochetSlashFxHost := preload("res://scripts/characters/viper_ricochet_slash_fx_host.gd")
const BladePieces := preload("res://scripts/characters/viper_ricochet_blade_texture_cache.gd")
const SKILL_ID := "ricochet_slash"
# 피드백28 A3(2026-09-17): 검기탄 더블탭 창 250 → 180ms(원치 않는 발동 방지, 근두운비행과 같은 값).
const DOUBLE_TAP_MSEC := 180
const RETAP_IGNORE_MSEC := 200
const SWING_SECONDS := 0.4
const SLASH_FRAME_SECONDS := 0.032
const SLASH_FRAME_COUNT := 8
const SLASH_IMPACT_FRAME := 3
const RECOIL_SECONDS := 0.30
const RECOIL_DISTANCE := 96.0
const PROJECTILE_SPEED := 27.885
const PROJECTILE_RADIUS := 26.0
const CAPSULE_FRONT := 32.0
const CAPSULE_BACK := 88.0
# RS-11(실플레이 2026-09-16): 공 판정은 칼날 캡슐의 2배(반지름 26→52, 앞 32→64). 보스 캡슐·표시 접촉점은 원래 치수.
const BALL_CONTACT_RADIUS := 52.0
const BALL_CAPSULE_FRONT := 64.0
const LIFE_FRAMES := 96.0
const BALL_HIT_COOLDOWN := 12.0
const EXIT_BALL_HIT_COOLDOWN := 4.0
# RS-11: 닿은 공은 칼날 끝에 붙어 끝까지 딸려간다(RS-4 부착 모델 복귀, 18프레임 상한·75도 이탈·옆면 flick 폐기).
# 해제 = 보스 적중/보스 rect 접촉/수명/천장/공 비활성/카오스 인수. 부착 오프셋은 접촉점에서 칼날 끝으로 미끄러진다.
const CARRY_SNAP_RATE := 0.35
# 피드백29-5 (2026-09-18): 가장자리 접촉의 부착은 100% 가 아니다. 접촉 순간 칼날 가로 오프셋 비율(0 중앙 ~ 1 가장자리)이
# CARRY_SLIP_EDGE_START 이상이면 게임플레이 RNG(전역 randf, 표시 RNG 아님)로 "중간쯤 미끄러져 벗어남" 을 굴린다:
# 확률은 가장자리로 갈수록 MIN→MAX, 시점은 접촉 시 "남은 부착 길이"(수명과 천장 이탈까지의 프레임 중 짧은 쪽)의 45~65%.
# 벗어날 땐 붙었던 쪽으로 28° 비스듬히, 칼날 속력의 80%.
const CARRY_SLIP_EDGE_START := 0.45
const CARRY_SLIP_CHANCE_MIN := 0.25
const CARRY_SLIP_CHANCE_MAX := 0.65
const CARRY_SLIP_PROGRESS_MIN := 0.45
const CARRY_SLIP_PROGRESS_MAX := 0.65
const CARRY_SLIP_ANGLE_DEG := 28.0
const CARRY_SLIP_SPEED_SCALE := 0.8
const CARRY_TIP_GAP := 2.0
const RELEASE_SPEED_CAP := 30.0
# 피드백28 B1: 끌고 간 공을 보스가 가드하면 되돌아오는 속도 −40%(한 번).
const GUARD_RETURN_SPEED_SCALE := 0.6
const BOSS_STUN_FRAMES := 27.0
const BOSS_KNOCKBACK_VEL := 25.2
const MAX_PROJECTILES := 2
const STEEL := Color(0.78, 0.86, 0.96)
const BLADE_TINT := Color(1.0, 0.34, 0.26)
const TRAIL_TINT := Color(1.0, 0.22, 0.18)
# RS-FX-1 표시 전용. 밀기 수식·판정은 건드리지 않는다.
const FX_HOST_NAME := "ViperRicochetSlashFxHost"
# 마지막 검기/접촉/적중 뒤 호스트 잔여(파편 0.24s·섬광 0.14s·회수 트윈 0.16s)가 끝날 때까지
# 가시성 시계를 여는 꼬리 프레임. 끝나면 상태 소유자가 호스트를 직접 끈다(GRT-062).
const FX_TAIL_FRAMES := 18.0
const RIBBON_WIDTH_HEAD := 22.0
const RIBBON_WIDTH_TAIL := 6.0
const RIBBON_ALPHA_HEAD := 0.30
# 칼날 조각이 pos 뒤로 덮는 길이(along -122). 그 뒤부터 리본이 드러난다.
const RIBBON_BLADE_COVER_PX := 122.0
const RIBBON_TINT := Color(1.0, 0.40, 0.30)

var state := "idle"
var swing_elapsed := 0.0
var facing := 1
var current_pos := Vector2.ZERO
var recoil_ratio := 0.0
var projectiles: Array[Dictionary] = []
var _spawned := false
var _last_tap_msec := -100000
var _last_tap_direction := 0
var _last_activation_msec := -100000
var _presentation: Object = WallLeap.new()
var _carry_release_pending := false
var _carry_release_velocity := Vector2.ZERO
var _fx_tail_frames := 0.0
var _fx_elapsed_seconds := 0.0
var _fx_next_id := 1
var _fx_host: Node = null
var _fx_host_add_pending := false
var _boss_hit_fx: Dictionary = {"active": false, "pos": Vector2.ZERO, "dir": Vector2.RIGHT, "serial": 0, "fx_id": -1}
# 프레임마다 새 딕셔너리를 만들지 않는다. 배열/딕셔너리는 참조로 내준다.
var _fx_state: Dictionary = {"active": false, "game_offset": Vector2.ZERO, "render_scale": 1.0, "shake_offset": Vector2.ZERO,
	"elapsed_sec": 0.0, "life_frames": LIFE_FRAMES, "projectiles": [], "boss_hit": {}}
var _ribbon_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _ribbon_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _ribbon_uvs := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func bind_prewarmed_assets(wall_leap: Object) -> void:
	# Share already prepared textures only. Never load or create hosts in a hot path.
	_presentation._blade_trail_texture = wall_leap._blade_trail_texture
	_presentation._blade_burst_texture = wall_leap._blade_burst_texture


# 리본/불티/파편 조각 베이크 + 파티클 기본 머티리얼. viper_skill_runtime.prewarm_assets_step 의
# 한 단계(슬라이스)로 불린다.
func prewarm_assets_step() -> bool:
	return ViperRicochetSlashFxHost.prewarm_assets_step()


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


# 부트/스테이지 진입에서 호스트·슬롯·Tween 을 미리 만든다(드로우 경로 생성 금지).
func prewarm_runtime_nodes(owner: Object = null) -> void:
	ViperRicochetSlashFxHost.prewarm_assets()
	if not (owner is Node):
		return
	var host := _get_or_create_fx_host_for_prewarm(owner as Node)
	if host != null and host.has_method("prewarm_runtime_nodes"):
		host.prewarm_runtime_nodes()


func is_active() -> bool:
	return state == "swing"


func try_update_or_activate(runtime: Object, delta: float, player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary, input_state: Dictionary, now_msec: int) -> Dictionary:
	if is_ball_unavailable(runtime, config, deps):
		reset()
		return {}
	if is_active():
		_discard_input(runtime, input_state)
		return _update_swing(runtime, delta, special_gauge, config, deps, now_msec)
	if now_msec - _last_tap_msec > DOUBLE_TAP_MSEC:
		_last_tap_direction = 0
	if bool(input_state.get("left_pressed", false)) and bool(input_state.get("right_pressed", false)):
		_last_tap_direction = 0
		return {}
	var direction := -1 if bool(input_state.get("left_edge", false)) else (1 if bool(input_state.get("right_edge", false)) else 0)
	if direction == 0:
		return {}
	if not _can_enter(runtime, special_gauge, config, deps, now_msec) or now_msec - _last_activation_msec < RETAP_IGNORE_MSEC:
		_last_tap_direction = 0
		return {}
	var double_tap := direction == _last_tap_direction and now_msec >= _last_tap_msec and now_msec - _last_tap_msec <= DOUBLE_TAP_MSEC
	_last_tap_msec = now_msec
	_last_tap_direction = direction
	if not double_tap:
		return {}
	if bool(runtime.visibility_query.get_dash_snapshot(deps.get("dash_state", null)).get("recovering", false)):
		runtime.runtime_action_router.release_dash_recovery(deps)
	if runtime.blade_motion_active:
		# The shared body reset also clears combo windows; this handoff retains them.
		var air_frames: float = runtime.blade_air_fire_frames
		var air_window: bool = runtime.blade_air_combo_window
		var dark_frames: float = runtime.blade_dark_fire_frames
		var dark_window: bool = runtime.blade_dark_combo_window
		runtime._reset_blade_motion_only(deps)
		runtime.blade_air_fire_frames = air_frames
		runtime.blade_air_combo_window = air_window
		runtime.blade_dark_fire_frames = dark_frames
		runtime.blade_dark_combo_window = dark_window
	state = "swing"
	swing_elapsed = 0.0
	current_pos = player_pos
	facing = direction
	recoil_ratio = 0.0
	_spawned = false
	_last_activation_msec = now_msec
	_discard_input(runtime, input_state)
	return _handled_result(special_gauge, true)


func _can_enter(runtime: Object, gauge: float, config: Dictionary, deps: Dictionary, now_msec: int) -> bool:
	var query: Object = runtime.visibility_query
	var skill_config: Object = query.get_viper_skill_config(deps)
	return (str(config.get("selected_character_type", "viper")) == "viper"
		and gauge >= query.get_skill_cost(skill_config, SKILL_ID)
		and query.is_skill_equipped(skill_config, SKILL_ID)
		and query.is_configured_skill_ready(SKILL_ID, deps, now_msec)
		and not query.is_control_locked(deps)
		and not query.is_round_waiting_for_serve(deps)
		and not bool(config.get("waiting_for_serve", false))
		and not bool(query.get_dash_snapshot(deps.get("dash_state", null)).get("active", false))
		and runtime.shadow_windup_frames <= 0.0
		and not runtime.core_flip_attack_active
		and not runtime.marshal_active
		and not (runtime.blade_motion_active and runtime.blade_motion_phase < 2)
		and runtime.chaos_state not in ["startup", "flying", "impact"]
		and not runtime.wall_leap_state.is_active())


func _discard_input(runtime: Object, input_state: Dictionary) -> void:
	_last_tap_direction = 0
	runtime.command_tracker._discard_command_input(runtime,
		bool(input_state.get("down_pressed", false)), bool(input_state.get("up_pressed", false)),
		bool(input_state.get("left_pressed", false)), bool(input_state.get("right_pressed", false)))
	runtime._reset_ignition_aura_hold()
	runtime._reset_dive_hold()


func _update_swing(runtime: Object, delta: float, gauge: float, config: Dictionary, deps: Dictionary, now_msec: int) -> Dictionary:
	swing_elapsed = minf(SWING_SECONDS, swing_elapsed + maxf(0.0, delta))
	if not _spawned and swing_elapsed >= SLASH_FRAME_SECONDS * SLASH_IMPACT_FRAME:
		_spawned = true
		var size := Vector2(float(config.get("paddle_width", config.get("player_paddle_width", 155.0))), float(config.get("paddle_height", 50.0)))
		var origin := current_pos + size * 0.5 + Vector2(52.0 * facing, -10.0)
		var projectile := {"pos": origin, "vel": Vector2(facing * cos(deg_to_rad(40.0)), -sin(deg_to_rad(40.0))) * PROJECTILE_SPEED,
			"life_frames": LIFE_FRAMES, "ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []}
		_ensure_fx_fields(projectile)
		projectiles.append(projectile)
		if projectiles.size() > MAX_PROJECTILES:
			_queue_carry_release(projectiles.pop_front())
		_presentation._start_blade_burst(origin, facing)
		_presentation._play_slash_sound(deps)
		var skill_config: Object = runtime.visibility_query.get_viper_skill_config(deps)
		gauge = maxf(0.0, gauge - runtime.visibility_query.get_skill_cost(skill_config, SKILL_ID))
		runtime._trigger_configured_skill_cooldown(SKILL_ID, skill_config, deps, now_msec)
	# Exact integral of v0=2D/T with linear deceleration: independent of frame size.
	var ratio := clampf((swing_elapsed - SLASH_FRAME_SECONDS * SLASH_IMPACT_FRAME) / RECOIL_SECONDS, 0.0, 1.0)
	var next_recoil := 1.0 - (1.0 - ratio) * (1.0 - ratio)
	var paddle_width := float(config.get("paddle_width", config.get("player_paddle_width", 155.0)))
	current_pos.x = clampf(current_pos.x - facing * RECOIL_DISTANCE * (next_recoil - recoil_ratio), 0.0, maxf(0.0, float(config.get("width", 760.0)) - paddle_width))
	recoil_ratio = next_recoil
	if swing_elapsed >= SWING_SECONDS:
		state = "idle"
	# Keep the terminal frame handled so the jetpack resumes on the following frame.
	return _handled_result(gauge, false)


func _handled_result(gauge: float, activated: bool) -> Dictionary:
	return {"handled": true, "activated": activated, "skill_name": SKILL_ID,
		"player_pos": current_pos, "player_speed": 0.0, "special_gauge": gauge}


func apply_ball_motion(runtime: Object, fps_scale: float, scene: Dictionary, context: Dictionary, deps: Dictionary) -> Dictionary:
	if is_ball_unavailable(runtime, context, deps):
		reset()
		return consume_ball_release(runtime)
	var step := maxf(0.0, fps_scale)
	_presentation._update_presentation_effects(step / 60.0)
	_fx_elapsed_seconds += step / 60.0
	_boss_hit_fx["active"] = false
	if _fx_tail_frames > 0.0:
		_fx_tail_frames = maxf(0.0, _fx_tail_frames - step)
		if _fx_tail_frames <= 0.0 and projectiles.is_empty():
			_hide_fx_host()
	var result := consume_ball_release(runtime)
	var chaos_owns_ball: bool = runtime.chaos_state == "blackhole" or runtime.chaos_ball_motion_owned or runtime.chaos_release_pending
	# Reserve the ball for the whole pass, including its release frame. Array
	# order must not let a second projectile steal it from the existing carrier.
	var contact_reserved := chaos_owns_ball or has_carried_ball() or not result.is_empty()
	var width := float(context.get("width", 760.0))
	var ball_pos: Vector2 = context.get("ball_pos", Vector2.ZERO)
	var ball_vel: Vector2 = context.get("ball_vel", Vector2.ZERO)
	var previous_ball_pos: Vector2 = context.get("previous_ball_pos", ball_pos - ball_vel * step)
	var ball_radius := float(context.get("ball_size", 28.6)) * 0.5
	var boss_rect := Rect2(context.get("boss_pos", Vector2.ZERO), context.get("boss_paddle_size", Vector2(float(context.get("boss_paddle_width", 100.0)), float(context.get("boss_hitbox_height", 40.0)))))
	for projectile in projectiles:
		_ensure_fx_fields(projectile)
		projectile["released_frame"] = false
		var pos: Vector2 = projectile["pos"]
		var contact_pos := pos
		var velocity: Vector2 = projectile["vel"]
		var previous_direction := velocity.normalized()
		var trail: Array = projectile["trail"]
		trail.append(pos)
		if trail.size() > 10:
			trail.pop_front()
		pos += velocity * step
		projectile["life_frames"] = float(projectile["life_frames"]) - step
		projectile["ball_hit_cooldown"] = maxf(0.0, float(projectile["ball_hit_cooldown"]) - step)
		if chaos_owns_ball and bool(projectile.get("carrying", false)):
			# The later Chaos lane owns velocity, including this takeover frame.
			_end_push_contact(projectile)
		var bounced := false
		var bounce_pos := pos
		if pos.x <= 8.0:
			if not is_zero_approx(pos.x - contact_pos.x):
				bounce_pos = contact_pos.lerp(pos, clampf((8.0 - contact_pos.x) / (pos.x - contact_pos.x), 0.0, 1.0))
			bounce_pos.x = 8.0
			pos.x = 8.0
			velocity.x = absf(velocity.x)
			bounced = true
			projectile["reflect_normal"] = Vector2.RIGHT
		elif pos.x >= width - 8.0:
			if not is_zero_approx(pos.x - contact_pos.x):
				bounce_pos = contact_pos.lerp(pos, clampf((width - 8.0 - contact_pos.x) / (pos.x - contact_pos.x), 0.0, 1.0))
			bounce_pos.x = width - 8.0
			pos.x = width - 8.0
			velocity.x = -absf(velocity.x)
			bounced = true
			projectile["reflect_normal"] = Vector2.LEFT
		projectile["pos"] = pos
		projectile["vel"] = velocity
		projectile["prev_pos"] = contact_pos
		var direction := velocity.normalized()
		if bounced:
			projectile["reflect_serial"] = int(projectile.get("reflect_serial", 0)) + 1
			_fx_tail_frames = FX_TAIL_FRAMES
			var audio: Object = deps.get("audio", null)
			if audio != null and audio.has_method("play_wall_hit"):
				audio.play_wall_hit(PROJECTILE_SPEED, pos.x)
		if float(projectile["life_frames"]) <= 0.0 or pos.y < -40.0:
			_queue_carry_release(projectile)
			result.merge(consume_ball_release(runtime), true)
			_fx_tail_frames = FX_TAIL_FRAMES
			continue
		var just_captured := false
		var contact_kind := 0
		if not contact_reserved and bool(context.get("ball_active", false)) and float(projectile["ball_hit_cooldown"]) <= 0.0:
			contact_kind = _capsule_ball_contact(contact_pos, pos, previous_direction, direction, bounce_pos, bounced, previous_ball_pos, ball_pos, BALL_CONTACT_RADIUS + ball_radius, BALL_CAPSULE_FRONT)
		if contact_kind > 0:
			# 어느 면에 닿든 붙는다. 접촉 순간의 칼날 좌표계 오프셋을 저장하고 매 프레임 칼날 끝으로 미끄러뜨린다.
			var local := ball_pos - pos
			projectile["carrying"] = true
			projectile["ball_contact_kind"] = contact_kind
			projectile["carry_along"] = clampf(local.dot(direction), -CAPSULE_BACK, BALL_CAPSULE_FRONT + ball_radius)
			projectile["carry_across"] = clampf(local.dot(direction.orthogonal()), -(BALL_CONTACT_RADIUS + ball_radius), BALL_CONTACT_RADIUS + ball_radius)
			# 피드백29-5: 가장자리 접촉이면 중간쯤 미끄러져 벗어날 수 있다(접촉 순간 1회 굴림, 게임플레이 RNG).
			var edge_ratio := absf(float(projectile["carry_across"])) / (BALL_CONTACT_RADIUS + ball_radius)
			projectile["carry_slip_side"] = -1.0 if float(projectile["carry_across"]) < 0.0 else 1.0
			projectile["carry_slip_frames"] = _roll_carry_slip(edge_ratio, expected_carry_frames(pos, velocity, float(projectile["life_frames"])))
			projectile["carry_frames"] = 0.0
			just_captured = true
			contact_reserved = true
			runtime.blade_hit_speed_cap_active = RELEASE_SPEED_CAP
			result["ball_impact_boost"] = 1.0
			result["player_collision_cooldown"] = maxf(6.0, float(scene.get("player_collision_cooldown", 0.0)))
			projectile["ball_hit_cooldown"] = BALL_HIT_COOLDOWN
			var intensity: Object = deps.get("ball_intensity", null)
			if intensity != null and intensity.has_method("register_hit"):
				intensity.register_hit("player")
			if not bool(projectile["gauge_awarded"]):
				projectile["gauge_awarded"] = true
				var gauge_context := context.duplicate()
				gauge_context.merge(result, true)
				result.merge(runtime.runtime_action_router.award_special_gauge(deps, 30.0, gauge_context), true)
		if not bool(projectile["boss_hit"]) and _capsule_boss_contact(contact_pos, pos, previous_direction, direction, bounce_pos, bounced, boss_rect):
			projectile["boss_hit"] = true
			var status: Object = deps.get("status_effect_state", null)
			if status != null and status.has_method("apply_status"):
				status.apply_status("boss", "stun", BOSS_STUN_FRAMES, {"knockback_vel": signf(velocity.x) * BOSS_KNOCKBACK_VEL, "knockback_frames": 18.0,
					"knockback_decay_per_frame": 0.92, "knockback_stop_threshold": 0.3, "knockback_active": true, "cleansable": true}, SKILL_ID)
			runtime.runtime_action_router.trigger_feedback(deps, 0.20, 6.0)
			var audio: Object = deps.get("audio", null)
			if audio != null and audio.has_method("play_viper_ricochet_boss_hit"):
				audio.play_viper_ricochet_boss_hit()
			# 표시 전용: 적중 프레임에 1회 갱신(serial 증가). 호스트가 파열/섬광/슬롯 회수를 맡는다.
			_boss_hit_fx["active"] = true
			_boss_hit_fx["pos"] = pos
			_boss_hit_fx["dir"] = velocity.normalized() if velocity.length_squared() > 0.0001 else Vector2.RIGHT
			_boss_hit_fx["serial"] = int(_boss_hit_fx["serial"]) + 1
			_boss_hit_fx["fx_id"] = int(projectile.get("fx_id", -1))
			_fx_tail_frames = FX_TAIL_FRAMES
		if bool(projectile.get("carrying", false)):
			# 부착: 공은 칼날 좌표계의 오프셋 자리에 놓이고(끝으로 미끄러짐) 자기 스텝을 건너뛴다(skip_ball_motion_step).
			var snap := 1.0 - pow(1.0 - CARRY_SNAP_RATE, step)
			var tip_along := BALL_CAPSULE_FRONT + ball_radius - CARRY_TIP_GAP
			projectile["carry_along"] = lerpf(float(projectile.get("carry_along", tip_along)), tip_along, snap)
			projectile["carry_across"] = lerpf(float(projectile.get("carry_across", 0.0)), 0.0, snap)
			var carried_pos := pos + direction * float(projectile["carry_along"]) + direction.orthogonal() * float(projectile["carry_across"])
			carried_pos.x = clampf(carried_pos.x, ball_radius, width - ball_radius)
			# 표시 전용 접촉 기록(불티/파열): 같은 시점(스텝 전) 칼날 끝 + 반지름 = 접촉점, 법선 = 진행 방향.
			projectile["contact_point"] = contact_pos + direction * (CAPSULE_FRONT + PROJECTILE_RADIUS)
			projectile["contact_normal"] = direction
			projectile["contact_slip"] = 0.0
			var ball_extent := Vector2.ONE * ball_radius
			var touches_boss := Rect2(ball_pos - ball_extent, ball_extent * 2.0).intersects(boss_rect)
			touches_boss = touches_boss or Rect2(carried_pos + velocity * step - ball_extent, ball_extent * 2.0).intersects(boss_rect)
			projectile["carry_frames"] = float(projectile.get("carry_frames", 0.0)) + (0.0 if just_captured else step)
			var slip_frames := float(projectile.get("carry_slip_frames", -1.0))
			if bool(projectile["boss_hit"]) or touches_boss:
				_queue_carry_release(projectile)
				result.merge(consume_ball_release(runtime), true)
				# 피드백28 B1: 보스 앞에서 놓은 공 — 보스가 가드해 되돌리면 그 속도를 한 번 −40%.
				if runtime.has_method("arm_blade_carry_guard_slow"):
					runtime.arm_blade_carry_guard_slow()
			elif slip_frames >= 0.0 and float(projectile["carry_frames"]) >= slip_frames:
				# 피드백29-5: 미끄러져 벗어남 — 붙었던 쪽으로 비스듬히, 칼날보다 느리게. 같은 칼날의 즉시 재부착은 쿨다운으로 막는다.
				_queue_carry_slip_release(projectile, direction)
				result.merge(consume_ball_release(runtime), true)
			else:
				result["ball_pos"] = carried_pos
				result["ball_vel"] = velocity
				result["skip_ball_motion_step"] = true
				result["ball_impact_boost"] = 1.0
				projectile["contact_active"] = true
	projectiles = projectiles.filter(func(projectile: Dictionary) -> bool:
		return float(projectile["life_frames"]) > 0.0 and (projectile["pos"] as Vector2).y >= -40.0 and not bool(projectile["boss_hit"]))
	return result


func _capsule_ball_contact(previous_pos: Vector2, pos: Vector2, previous_direction: Vector2, direction: Vector2, bounce_pos: Vector2, bounced: bool, previous_ball: Vector2, ball: Vector2, radius: float, capsule_front: float = CAPSULE_FRONT) -> int:
	var front := pos + direction * capsule_front
	var previous_front := previous_pos + previous_direction * capsule_front
	var radius_squared := radius * radius
	if ball.distance_squared_to(_segment_closest_point(pos - direction * CAPSULE_BACK, front, ball)) <= radius_squared:
		return 1 # Current capsule.
	if previous_ball.distance_squared_to(_segment_closest_point(previous_pos - previous_direction * CAPSULE_BACK, previous_front, previous_ball)) <= radius_squared:
		return 2 # Previous capsule and previous ball, on the same clock.
	if bounced:
		# Do not bridge the rotating front tips or use the overshot wall position.
		if _segment_distance_squared(previous_front, bounce_pos + previous_direction * capsule_front, previous_ball, ball) <= radius_squared:
			return 3
		return 3 if _segment_distance_squared(bounce_pos + direction * capsule_front, front, previous_ball, ball) <= radius_squared else 0
	return 3 if _segment_distance_squared(previous_front, front, previous_ball, ball) <= radius_squared else 0


func _capsule_boss_contact(previous_pos: Vector2, pos: Vector2, previous_direction: Vector2, direction: Vector2, bounce_pos: Vector2, bounced: bool, rect: Rect2) -> bool:
	var front := pos + direction * CAPSULE_FRONT
	var previous_front := previous_pos + previous_direction * CAPSULE_FRONT
	if _segment_near_rect(pos - direction * CAPSULE_BACK, front, rect, PROJECTILE_RADIUS) or _segment_near_rect(previous_pos - previous_direction * CAPSULE_BACK, previous_front, rect, PROJECTILE_RADIUS):
		return true
	if bounced:
		return _segment_near_rect(previous_front, bounce_pos + previous_direction * CAPSULE_FRONT, rect, PROJECTILE_RADIUS) or _segment_near_rect(bounce_pos + direction * CAPSULE_FRONT, front, rect, PROJECTILE_RADIUS)
	return _segment_near_rect(previous_front, front, rect, PROJECTILE_RADIUS)


func _segment_closest_point(from: Vector2, to: Vector2, point: Vector2) -> Vector2:
	var axis := to - from
	var length_squared := axis.length_squared()
	if length_squared <= 0.000001:
		return from
	return from + axis * clampf((point - from).dot(axis) / length_squared, 0.0, 1.0)


func _segment_distance_squared(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
		return 0.0
	return minf(minf(a.distance_squared_to(_segment_closest_point(c, d, a)), b.distance_squared_to(_segment_closest_point(c, d, b))), minf(c.distance_squared_to(_segment_closest_point(a, b, c)), d.distance_squared_to(_segment_closest_point(a, b, d))))


func _segment_near_rect(from: Vector2, to: Vector2, rect: Rect2, radius: float) -> bool:
	if rect.has_point(from) or rect.has_point(to):
		return true
	var top_left := rect.position
	var top_right := Vector2(rect.end.x, rect.position.y)
	var bottom_right := rect.end
	var bottom_left := Vector2(rect.position.x, rect.end.y)
	var nearest := minf(minf(_segment_distance_squared(from, to, top_left, top_right), _segment_distance_squared(from, to, top_right, bottom_right)), minf(_segment_distance_squared(from, to, bottom_right, bottom_left), _segment_distance_squared(from, to, bottom_left, top_left)))
	return nearest <= radius * radius


func has_carried_ball() -> bool:
	for projectile in projectiles:
		if bool(projectile.get("carrying", false)):
			return true
	return false


func is_ball_unavailable(runtime: Object, context: Dictionary, deps: Dictionary) -> bool:
	# Chaos's shared skip flag means owned motion, not a serve/freeze boundary.
	# BallUpdate observes it again after the Chaos pass; do not reset this skill.
	# RS-11: 우리 부착(carry)이 세운 skip 플래그도 같은 취급(RS-4 규약).
	if bool(context.get("skip_ball_motion_step", false)) and (has_carried_ball() or _carry_release_pending or runtime.chaos_state == "blackhole" or runtime.chaos_ball_motion_owned or runtime.chaos_release_pending):
		var availability := context.duplicate()
		availability["skip_ball_motion_step"] = false
		return runtime.wall_leap_state.is_ball_unavailable(availability, deps)
	return runtime.wall_leap_state.is_ball_unavailable(context, deps)


func _queue_carry_release(projectile: Dictionary) -> void:
	if not bool(projectile.get("carrying", false)):
		return
	_end_push_contact(projectile)
	_carry_release_pending = true
	_carry_release_velocity = projectile["vel"]


# 피드백29-5: 접촉 순간의 굴림. 반환 = 미끄러지는 시점(부착 후 프레임), 미끄러지지 않으면 -1.
static func carry_slip_chance(edge_ratio: float) -> float:
	if edge_ratio < CARRY_SLIP_EDGE_START:
		return 0.0
	return lerpf(CARRY_SLIP_CHANCE_MIN, CARRY_SLIP_CHANCE_MAX, clampf((edge_ratio - CARRY_SLIP_EDGE_START) / (1.0 - CARRY_SLIP_EDGE_START), 0.0, 1.0))


static func roll_carry_slip_frames(edge_ratio: float, remaining_life_frames: float, chance_roll: float, timing_roll: float) -> float:
	if chance_roll >= carry_slip_chance(edge_ratio):
		return -1.0
	return maxf(1.0, remaining_life_frames * lerpf(CARRY_SLIP_PROGRESS_MIN, CARRY_SLIP_PROGRESS_MAX, clampf(timing_roll, 0.0, 1.0)))


# 접촉 시점에 남은 부착 길이: 수명과 천장(y < -40) 이탈까지의 프레임 중 짧은 쪽. 벽 반사는 세로 속도를 바꾸지 않는다.
static func expected_carry_frames(pos: Vector2, velocity: Vector2, remaining_life_frames: float) -> float:
	var frames := remaining_life_frames
	if velocity.y < -0.001:
		frames = minf(frames, (pos.y + 40.0) / -velocity.y)
	return maxf(1.0, frames)


# 중앙 접촉은 굴림 자체를 하지 않아 전역 RNG 를 건드리지 않는다(검기파 RNG 차분 씰 계약). 가장자리 접촉만 1~2회 뽑는다.
func _roll_carry_slip(edge_ratio: float, remaining_life_frames: float) -> float:
	if carry_slip_chance(edge_ratio) <= 0.0:
		return -1.0
	var chance_roll := randf()
	if chance_roll >= carry_slip_chance(edge_ratio):
		return -1.0
	return roll_carry_slip_frames(edge_ratio, remaining_life_frames, chance_roll, randf())


# carry_across 는 direction.orthogonal()(= (y, -x)) 기준이고 rotated(+θ) 는 그 반대쪽으로 돈다 → 붙었던 쪽으로 가려면 -θ·side.
static func carry_slip_velocity(direction: Vector2, side: float) -> Vector2:
	var safe_direction := direction.normalized() if direction.length_squared() > 0.0001 else Vector2.UP
	return safe_direction.rotated(-signf(side) * deg_to_rad(CARRY_SLIP_ANGLE_DEG)) * PROJECTILE_SPEED * CARRY_SLIP_SPEED_SCALE


func _queue_carry_slip_release(projectile: Dictionary, direction: Vector2) -> void:
	if not bool(projectile.get("carrying", false)):
		return
	_end_push_contact(projectile)
	projectile["ball_hit_cooldown"] = BALL_HIT_COOLDOWN
	projectile["carry_slipped"] = true
	_carry_release_pending = true
	_carry_release_velocity = carry_slip_velocity(direction, float(projectile.get("carry_slip_side", 1.0)))


func _end_push_contact(projectile: Dictionary) -> void:
	projectile["carrying"] = false
	projectile["ball_hit_cooldown"] = EXIT_BALL_HIT_COOLDOWN
	# 표시 전용: 접촉이 끝난 프레임 표시 + 시리얼(같은 프레임 2회 sync 에도 1회만 터진다).
	if bool(projectile.get("contact_active", false)):
		projectile["released_frame"] = true
		projectile["release_serial"] = int(projectile.get("release_serial", 0)) + 1
		_fx_tail_frames = FX_TAIL_FRAMES
	projectile["contact_active"] = false


func consume_ball_release(runtime: Object) -> Dictionary:
	if not _carry_release_pending:
		return {}
	var velocity := _carry_release_velocity
	_carry_release_pending = false
	_carry_release_velocity = Vector2.ZERO
	# Chaos owns the later motion lane. Discard any old push release that could
	# overwrite its orbit or a later serve.
	if runtime.chaos_state == "blackhole" or runtime.chaos_ball_motion_owned or runtime.chaos_release_pending:
		return {}
	runtime.blade_hit_speed_cap_active = RELEASE_SPEED_CAP
	return {"ball_vel": velocity.normalized() * minf(velocity.length(), RELEASE_SPEED_CAP),
		"skip_ball_motion_step": false, "ball_impact_boost": 1.0}


func has_visible_effects() -> bool:
	return is_active() or not projectiles.is_empty() or _presentation.has_visible_effects() or _fx_tail_frames > 0.0


func needs_ball_motion_update() -> bool:
	return _carry_release_pending or not projectiles.is_empty() or _presentation.has_visible_effects() or _fx_tail_frames > 0.0


func get_snapshot() -> Dictionary:
	return {"ricochet_slash_state": state, "ricochet_slash_projectiles": _build_projectile_entries(false),
		"ricochet_slash_swing_elapsed": swing_elapsed, "ricochet_slash_facing": facing,
		"ricochet_slash_recoil_ratio": recoil_ratio, "ricochet_slash_current_pos": current_pos}


func _build_projectile_entries(with_fx: bool) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for projectile in projectiles:
		var entry := {"pos": projectile["pos"], "vel": projectile["vel"], "life_ratio": clampf(float(projectile["life_frames"]) / LIFE_FRAMES, 0.0, 1.0)}
		if with_fx:
			entry["contact"] = {"active": bool(projectile.get("contact_active", false)), "point": projectile.get("contact_point", Vector2.ZERO),
				"normal": projectile.get("contact_normal", Vector2.ZERO), "slip": float(projectile.get("contact_slip", 0.0))}
			entry["released_frame"] = bool(projectile.get("released_frame", false))
		entries.append(entry)
	return entries


func get_actor_draw_context() -> Dictionary:
	var context := get_snapshot()
	# RS-FX-1 표시 전용 키. 게임플레이 스냅샷(get_snapshot) 스키마는 그대로다.
	context["ricochet_slash_projectiles"] = _build_projectile_entries(true)
	context["ricochet_slash_boss_hit"] = {"active": bool(_boss_hit_fx["active"]), "pos": _boss_hit_fx["pos"],
		"dir": _boss_hit_fx["dir"], "serial": int(_boss_hit_fx["serial"])}
	if is_active() and swing_elapsed < SLASH_FRAME_SECONDS * SLASH_FRAME_COUNT:
		context.merge({"player_hit_active": true, "player_hit_center": false, "player_hit_side": facing,
			"player_hit_frame": mini(7, int(swing_elapsed / SLASH_FRAME_SECONDS)), "player_hit_frame_count": SLASH_FRAME_COUNT,
			"player_hit_timer": SLASH_FRAME_SECONDS * SLASH_FRAME_COUNT - swing_elapsed,
			"player_hit_anim_duration": SLASH_FRAME_SECONDS * SLASH_FRAME_COUNT,
			"player_hit_effective_anim_duration": SLASH_FRAME_SECONDS * SLASH_FRAME_COUNT,
			"player_hit_lunge_x": 0.0, "player_hit_lunge_y": 0.0, "player_hit_scale_x": 0.0, "player_hit_scale_y": 0.0,
			# 검기파 참격은 발차기(기본 타격 시트)가 아니라 칼 휘두르기다(사용자 지적 2026-09-20).
			"player_hit_variant": "viper_slash"}, true)
	return context


func draw_effects(canvas: CanvasItem, shake_offset: Vector2 = Vector2.ZERO, node_fx_layout: Dictionary = {}) -> void:
	var host := sync_fx_host(canvas, shake_offset, node_fx_layout)
	var ribbon: Texture2D = BladePieces.get_texture("ribbon")
	# RS-FX-2 롤백: 칼날 본체는 RS-3 의 월담야습 트레일 비트맵 붉은 틴트 쿼드(along -122/+26, across +-32)로
	# 즉시 드로우한다(사용자 결정 2026-09-14). 불티·이탈/반사 one-shot·보스 파열은 호스트, 잔광은 글로우 리본.
	var texture: Texture2D = _presentation._blade_trail_texture
	for projectile in projectiles:
		if ribbon != null:
			var pulse := 0.0
			if host != null:
				pulse = float(host.get_ribbon_pulse(int(projectile.get("fx_id", -1))))
			_draw_trail_ribbon(canvas, ribbon, projectile, shake_offset, pulse)
		if texture == null:
			continue
		var center: Vector2 = projectile["pos"] + shake_offset
		var along: Vector2 = (projectile["vel"] as Vector2).normalized()
		var across := along.orthogonal()
		var points := PackedVector2Array([center - along * 122.0 - across * 32.0, center + along * 26.0 - across * 32.0,
			center + along * 26.0 + across * 32.0, center - along * 122.0 + across * 32.0])
		var source: Rect2 = WallLeap.BLADE_TRAIL_SOURCE_RECT
		var uv0 := source.position / texture.get_size()
		var uv1 := source.end / texture.get_size()
		canvas.draw_primitive(points, PackedColorArray([BLADE_TINT]), PackedVector2Array([uv0, Vector2(uv1.x, uv0.y), uv1, Vector2(uv0.x, uv1.y)]), texture)
	if _presentation.blade_burst_active and _presentation._blade_burst_texture != null:
		var ratio := clampf(float(_presentation.blade_burst_elapsed_seconds) / WallLeap.BLADE_BURST_SECONDS, 0.0, 1.0)
		var size: Vector2 = WallLeap.BLADE_BURST_DRAW_SIZE * lerpf(0.9, 1.4, ratio)
		_presentation._draw_directional_texture_region(canvas, _presentation._blade_burst_texture, WallLeap.BLADE_BURST_SOURCE_RECT,
			Rect2(_presentation.blade_burst_pos + shake_offset - size * 0.5, size), _presentation.blade_burst_direction, Color(BLADE_TINT, 1.0 - ratio))


# 잔광 리본: trail[<=10] + 현재 위치를 따라 소프트 글로우 조각을 폭 22→6, 알파 0.30→0 으로
# 이어 붙인 draw_primitive 스트립(GRT-066). 선이 아니라 빛이다. 반사 지점에서는 점별 접선으로
# 리본이 꺾인다. 렌더 스케일과 무관한 캔버스 즉시 드로우라 호스트가 아니다. 드로우 경로 무할당:
# 패킹 배열 4칸을 재사용한다. 칼날 본체(pos 뒤 122px)가 덮는 구간은 폭·알파를 머리값으로 두고,
# 본체 뒤로 드러나는 구간에서 꼬리까지 잦아든다(덮인 자리에서 이미 사그라지면 잔광이 안 보인다).
func _draw_trail_ribbon(canvas: CanvasItem, ribbon: Texture2D, projectile: Dictionary, shake_offset: Vector2, pulse: float) -> void:
	var trail: Array = projectile["trail"]
	var count := trail.size() + 1
	if count < 2:
		return
	var head: Vector2 = projectile["pos"]
	var last_index := count - 1
	var total_arc := 0.0
	for index in range(1, count):
		var a: Vector2 = trail[index - 1]
		var b: Vector2 = trail[index] if index < last_index else head
		total_arc += a.distance_to(b)
	var visible_arc := maxf(1.0, total_arc - RIBBON_BLADE_COVER_PX)
	var arc := 0.0
	var previous_point := Vector2.ZERO
	var previous_raw := Vector2.ZERO
	var previous_normal := Vector2.ZERO
	var previous_half_width := 0.0
	var previous_color := Color.WHITE
	var previous_u := 0.0
	for index in range(count):
		var raw: Vector2 = trail[index] if index < last_index else head
		var point := raw + shake_offset
		var before: Vector2 = (trail[index - 1] if index > 0 else raw) + shake_offset
		var after: Vector2 = ((trail[index + 1] if index + 1 < last_index else head) + shake_offset) if index < last_index else point
		var tangent := after - before
		if tangent.length_squared() <= 0.0001:
			tangent = (projectile["vel"] as Vector2)
		if tangent.length_squared() <= 0.0001:
			tangent = Vector2.RIGHT
		var normal := tangent.normalized().orthogonal()
		if index > 0:
			arc += previous_raw.distance_to(raw)
		# t = 0 꼬리 .. 1 칼날 본체가 덮기 시작하는 지점(그 앞은 1 로 고정).
		var t := clampf(arc / visible_arc, 0.0, 1.0)
		var u := float(index) / float(last_index)
		var half_width := lerpf(RIBBON_WIDTH_TAIL, RIBBON_WIDTH_HEAD, t) * 0.5
		var color := Color(RIBBON_TINT.r, RIBBON_TINT.g, RIBBON_TINT.b, (RIBBON_ALPHA_HEAD + pulse) * t)
		if index > 0:
			_ribbon_points[0] = previous_point - previous_normal * previous_half_width
			_ribbon_points[1] = point - normal * half_width
			_ribbon_points[2] = point + normal * half_width
			_ribbon_points[3] = previous_point + previous_normal * previous_half_width
			_ribbon_colors[0] = previous_color
			_ribbon_colors[1] = color
			_ribbon_colors[2] = color
			_ribbon_colors[3] = previous_color
			_ribbon_uvs[0] = Vector2(previous_u, 0.0)
			_ribbon_uvs[1] = Vector2(u, 0.0)
			_ribbon_uvs[2] = Vector2(u, 1.0)
			_ribbon_uvs[3] = Vector2(previous_u, 1.0)
			canvas.draw_primitive(_ribbon_points, _ribbon_colors, _ribbon_uvs, ribbon)
		previous_point = point
		previous_raw = raw
		previous_normal = normal
		previous_half_width = half_width
		previous_color = color
		previous_u = u


# 호스트 표시 전환은 이 한 경로(sync_state)로만 한다. 드로어는 상태 시계만 소비한다(GRT-007).
# 상태 딕셔너리는 재사용하고 검기 배열·적중 기록은 참조로 내준다(프레임당 할당 0).
func sync_fx_host(canvas: CanvasItem, shake_offset: Vector2, node_fx_layout: Dictionary) -> Node:
	var host := _get_or_create_fx_host(canvas)
	if host == null or not host.has_method("sync_state"):
		return null
	var active := not projectiles.is_empty() or _fx_tail_frames > 0.0
	_fx_state["active"] = active
	_fx_state["game_offset"] = node_fx_layout.get("game_offset", Vector2.ZERO)
	_fx_state["game_size"] = node_fx_layout.get("game_size", Vector2(760.0, 750.0) * float(node_fx_layout.get("render_scale", 1.0)))
	_fx_state["render_scale"] = maxf(0.01, float(node_fx_layout.get("render_scale", 1.0)))
	_fx_state["shake_offset"] = shake_offset
	_fx_state["elapsed_sec"] = _fx_elapsed_seconds
	_fx_state["life_frames"] = LIFE_FRAMES
	_fx_state["projectiles"] = projectiles
	_fx_state["boss_hit"] = _boss_hit_fx
	for projectile in projectiles:
		_ensure_fx_fields(projectile)
	host.sync_state(_fx_state, active)
	return host


func get_fx_host() -> Node:
	return _fx_host if _is_valid_fx_host() else null


func _ensure_fx_fields(projectile: Dictionary) -> void:
	if projectile.has("fx_id"):
		return
	projectile["fx_id"] = _fx_next_id
	_fx_next_id += 1
	projectile["contact_active"] = false
	projectile["contact_point"] = Vector2.ZERO
	projectile["contact_normal"] = Vector2.ZERO
	projectile["contact_slip"] = 0.0
	projectile["released_frame"] = false
	projectile["release_serial"] = 0
	projectile["reflect_serial"] = 0
	projectile["reflect_normal"] = Vector2.ZERO


func _get_or_create_fx_host(canvas: CanvasItem) -> Node:
	if _is_valid_fx_host():
		return _fx_host
	_fx_host = null
	_fx_host_add_pending = false
	if not (canvas is Node):
		return null
	var parent := canvas as Node
	var existing: Node = BattleFxRegistry.find_host(parent, FX_HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		_fx_host = existing
		return _fx_host
	_fx_host = ViperRicochetSlashFxHost.new()
	_fx_host.name = FX_HOST_NAME
	_fx_host.visible = false
	if not _fx_host_add_pending:
		_fx_host_add_pending = true
		# 공용 배틀 FX 스코프 부착. 레지스트리가 등록과 지연 add_child 를 함께 처리한다.
		_fx_host.attach_to_canvas(parent, true)
	return _fx_host


func _get_or_create_fx_host_for_prewarm(parent: Node) -> Node:
	if _is_valid_fx_host():
		return _fx_host
	_fx_host = null
	_fx_host_add_pending = false
	var existing: Node = BattleFxRegistry.find_host(parent, FX_HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		_fx_host = existing
		return _fx_host
	_fx_host = ViperRicochetSlashFxHost.new()
	_fx_host.name = FX_HOST_NAME
	_fx_host.visible = false
	_fx_host.attach_to_canvas(parent, false)
	return _fx_host


func _hide_fx_host() -> void:
	if _is_valid_fx_host() and _fx_host.has_method("set_active"):
		_fx_host.set_active(false)


func _is_valid_fx_host() -> bool:
	return _fx_host != null and is_instance_valid(_fx_host) and not _fx_host.is_queued_for_deletion()


func reset(preserve_ball_release: bool = true) -> void:
	if preserve_ball_release:
		for projectile in projectiles:
			_queue_carry_release(projectile)
	else:
		# Never retain an old launch velocity that could overwrite a new round.
		_carry_release_pending = false
		_carry_release_velocity = Vector2.ZERO
	state = "idle"
	swing_elapsed = 0.0
	recoil_ratio = 0.0
	current_pos = Vector2.ZERO
	_spawned = false
	_last_tap_msec = -100000
	_last_tap_direction = 0
	_last_activation_msec = -100000
	projectiles.clear()
	_fx_tail_frames = 0.0
	_boss_hit_fx["active"] = false
	_presentation.reset()
	# 득점/서브/리셋/취소는 이 reset 으로 수렴한다. 가시성이 닫히면 다음 sync 가 오지 않으니
	# 상태 소유자가 호스트를 직접 끈다(GRT-062).
	_hide_fx_host()
