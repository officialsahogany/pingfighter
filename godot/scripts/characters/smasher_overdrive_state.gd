extends RefCounted

const BallSpeedPolicy := preload("res://scripts/ball/ball_speed_policy.gd")
const SmasherDriveCutinState := preload("res://scripts/characters/smasher_drive_cutin_state.gd")
const SmasherOverdriveMeteorPresentation := preload(
	"res://scripts/characters/smasher_overdrive_meteor_presentation.gd"
)

signal kinked(event: Dictionary)
signal active_changed(active: bool)

const SKILL_NAME := "smasher_overdrive"
# Safety backstop only. The designed terminator is the boss guard
# (notify_boss_guard); this cap exists so a ball that never reaches the boss
# line (wall ping-pong, exotic hijacks) cannot leave the trajectory field armed
# forever.
const DURATION_FRAMES := 360 # project.godot physics tick 72 Hz * 5 seconds
const SPEED_MULTIPLIER := 1.30
const SPEED_CAP := 30.0
const CUTIN_DURATION_SEC := 1.20

# 시그니처 유성은 발사가 아니라 **역꺾임 지점**에 꽂힌다. 이 스킬의 정체성은
# "보스가 회복할 수 없는 늦은 단발 역꺾임"인데, 유성이 발사 프레임에 플레이어
# 발밑으로 떨어지면 (a) 결정적 순간에는 트레일 꺾임밖에 남지 않고 (b) 꺾임이
# 화면 상단에서 일어나는 동안 시선을 화면 하단으로 끌어간다. 타점을 꺾임
# 좌표/프레임으로 옮기면 유성이 꺾임의 **원인**으로 읽힌다.
# 초 단위 감각을 60fps-equivalent frame으로 보존하고, 실제 72Hz 물리에서는
# fps_scale로 진행한다.
const METEOR_DESCENT_FRAMES := 12.0
const METEOR_IMPACT_FRAMES := 8.0
const METEOR_LINGER_FRAMES := 24.0
const METEOR_TOTAL_FRAMES := METEOR_DESCENT_FRAMES + METEOR_IMPACT_FRAMES + METEOR_LINGER_FRAMES
const FIELD_SIZE := Vector2(760.0, 750.0)
# 유성이 타점까지 훑고 오는 진입 거리(게임 px)와 진입 방향 성분. 꺾임 지점은
# 보스 인터셉트 라인 + BREAK_LEAD_FRAMES 라 y≈180~260 사이 — 수직 낙하로는 보이는
# 활주로가 200px 남짓뿐이다. 꺾임의 반대편 상공에서 비스듬히 들어와 활주로를
# 늘리고, 동시에 "때려서 저쪽으로 꺾었다"는 인과를 만든다. 진행 방향의 x 부호는
# break_sign 과 같다(= 유성이 미는 쪽 = 공이 최종적으로 가는 쪽).
const METEOR_APPROACH_TRAVEL := 430.0
const METEOR_APPROACH_LATERAL := 0.72
const METEOR_APPROACH_VERTICAL := 0.69

# --- 유성 궤도 (bait glide -> late reversal) -------------------------------
# The boss predictor (boss_ai_prediction_state._predict_x_until_boss_line) is an
# EXACT per-frame integrator of the ball's INSTANTANEOUS velocity, re-run every
# frame. A smooth curve is therefore continuously re-tracked and a symmetric
# sawtooth averages out -- both are easy to guard. Its only blind spot is future
# acceleration, so the shape here is: glide confidently to ONE side (the boss
# commits and its predictive brake parks it at ~zero velocity there), then a
# SINGLE hard reversal inside the last few frames of flight. The reversal brake
# (boss_ai_turn_inertia_resolver._brake_through_reversal) only decelerates at
# 0.82x decel, so a committed boss cannot come back.
#
# Bait lateral, measured from vertical. Kept well under the 40-degree ceiling
# that smasher_power_smash_motion_resolver documents as "drifts into the side
# wall, loses speed to the 0.95 wall damping, and is trivial to guard".
const GLIDE_ANGLE_RAD := deg_to_rad(18.0)
# Break lateral, from vertical. Same ceiling reasoning.
const BREAK_ANGLE_RAD := deg_to_rad(34.0)
# How fast the heading rotates INTO the bait angle. A snap would read as a kink
# and would also hand the boss the deviation early; a rotation reads as a glide
# and keeps the boss's prediction confident.
const GLIDE_TURN_RATE_RAD := deg_to_rad(2.6)
# Remaining flight time, in 60fps-equivalent frames, at which the break fires.
# ball_vel is px per 60fps-frame, so remaining_y / |vel.y| is already in that
# unit and needs no fps_scale. Tuned so the boss cannot walk it (from-rest
# coverage in ~8 frames is well under the 69.3 px miss threshold) while still
# sitting inside the boss dash-rescue gate's 18-frame window, which keeps the
# 30% / 60% / 100% per-league dash save as real counterplay.
const BREAK_LEAD_FRAMES := 8.0
# Fallback boss intercept line when the caller supplies no geometry context.
# Mirrors boss_ai_prediction_state._get_boss_intercept_y defaults.
const DEFAULT_BOSS_INTERCEPT_Y := 84.3

const PHASE_GLIDE := "glide"
const PHASE_BREAK := "break"

var ball_speed_policy: Object = BallSpeedPolicy.new()

var active := false
var armed := false
var remaining_frames := 0
var base_heading := Vector2.ZERO
# +1 = the break lands the ball on the RIGHT, -1 = on the LEFT. This is the
# direction the player pressed (the answer to "어느 쪽에 꽂을까"); the bait
# glide runs the OPPOSITE way.
var break_sign := -1
var glide_sign := 1
var phase := PHASE_GLIDE
var launch_direction := 0
var boost_pending := false
var boosted_effective_speed_floor := 0.0
var last_kink_event: Dictionary = {}
var kink_serial := 0
var cutin_state: Object = SmasherDriveCutinState.new()
var _meteor_active := false
var _meteor_elapsed_frames := 0.0
var _meteor_serial := 0
var _meteor_impact_pos := Vector2(FIELD_SIZE.x * 0.5, DEFAULT_BOSS_INTERCEPT_Y + 120.0)
# 강하 구간 동안 시계는 자유 진행이 아니라 "예측된 남은 비행 프레임"에 잠긴다.
# 그래야 예측 좌표에 오차가 있어도 명중 프레임만은 꺾임과 정확히 일치한다.
var _meteor_break_locked := false
var _meteor_approach_dir := Vector2(0.0, 1.0)
var _meteor_break_heading := Vector2(0.0, -1.0)
var _meteor_presentation: Object = SmasherOverdriveMeteorPresentation.new()


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


func prewarm_assets_step() -> bool:
	return bool(_meteor_presentation.prewarm_step())


func prewarm_runtime_nodes(owner: Object) -> void:
	_meteor_presentation.prewarm_runtime_nodes(owner)


# 유성 FX 호스트는 휘도 게이트 ShaderMaterial 을 쓴다. 캔버스 파이프라인은 실제
# 2D draw 에서만 컴파일되므로, 프리웜 draw 가 한 프레임 그려질 때까지 false 를
# 반환해 로딩 안에서 컴파일을 끝낸다.
func prewarm_runtime_nodes_step(owner: Object) -> bool:
	return bool(_meteor_presentation.prewarm_runtime_nodes_step(owner))


# "complete" 만이 실제로 한 프레임 그려져 파이프라인이 컴파일됐다는 뜻이다.
# "timed_out" 은 로딩을 풀어주기 위한 fail-open 이지 성공이 아니다.
func get_meteor_pipeline_warm_status() -> String:
	return str(_meteor_presentation.get_pipeline_warm_status())


func update_input(
	input_snapshot: Dictionary,
	current_msec: int,
	special_gauge: float,
	_configured_player_pos: Vector2,
	config: Dictionary,
	deps: Dictionary
) -> Dictionary:
	var result := {"special_gauge": special_gauge, "activated": false, "armed": false}
	var skill_config: Object = deps.get("skill_config", null)
	if not _is_skill_equipped(skill_config):
		if (
			active
			or armed
			or cutin_state.is_active()
			or _meteor_active
		):
			reset()
		return result
	if active:
		# Temporary transform/control locks and shared stuns pause the frame-based
		# window. Round/character/equipment teardown remains explicit elsewhere.
		if bool(config.get("player_skill_input_locked", false)):
			return result
		if _has_conflicting_ball_control(deps):
			reset()
			return result
		_tick_active_frame()
		return result

	# Arming is free: no gauge, no cooldown. The cost is paid at the paddle
	# contact that actually launches the trajectory (power_smashing precedent).
	armed = (
		bool(input_snapshot.get("secondary_action_pressed", false))
		and _can_activate(current_msec, special_gauge, config, deps)
	)
	result["armed"] = armed
	return result


# Player paddle contact resolved this frame while the skill was held. `ball_vel`
# is the FINAL outgoing bounce velocity (the natural hit angle, after power
# smash / drive / spin have had their say), so seeding from it is what makes the
# no-direction case literally "맞은 각도로 발사".
func try_launch_on_player_hit(ball_vel: Vector2, context: Dictionary, deps: Dictionary) -> Dictionary:
	var result := {"launched": false}
	if active:
		return result
	if ball_vel.length_squared() <= 0.0001:
		return result
	var input_reader: Object = deps.get("input_reader", null)
	if input_reader == null or not input_reader.has_method("get_snapshot"):
		return result
	# The ball path holds the RAW smasher reader (ball_dependency_context.
	# _append_smasher_update_deps), not the lock/curse proxies, so the lock must
	# be replicated here exactly as power smash does.
	if _is_player_skill_input_locked(context, deps):
		return result
	var input_snapshot: Dictionary = input_reader.get_snapshot()
	if not bool(input_snapshot.get("secondary_action_pressed", false)):
		return result
	var current_msec: int = int(context.get("current_msec", Time.get_ticks_msec()))
	var special_gauge: float = float(context.get("special_gauge", 0.0))
	var launch_config := {
		"ball_active": bool(context.get("ball_active", true)),
		"player_skill_input_locked": false,
	}
	if not _can_activate(current_msec, special_gauge, launch_config, deps):
		return result

	var direction: int = int(input_snapshot.get("power_smash_direction", 0))
	_activate(
		ball_vel,
		max(0.001, float(context.get("ball_impact_boost", 1.0))),
		direction,
		context
	)
	cutin_state.begin(CUTIN_DURATION_SEC)
	_play_activation_sound(deps)
	_trigger_cooldown(current_msec, deps)
	result["launched"] = true
	result["special_gauge"] = max(0.0, special_gauge - _get_skill_cost(deps.get("skill_config", null)))
	return result


func apply_ball_motion(
	ball_pos: Vector2,
	ball_vel: Vector2,
	impact_boost: float = 1.0,
	context: Dictionary = {}
) -> Dictionary:
	if not active or ball_vel.length_squared() <= 0.0001:
		return {}
	var safe_boost: float = max(0.001, impact_boost)
	var effective_speed: float = ball_vel.length() * safe_boost
	var heading := ball_vel.normalized()
	if boost_pending:
		base_heading = heading
		boost_pending = false
	effective_speed = min(max(effective_speed, boosted_effective_speed_floor), SPEED_CAP)

	# 물리는 72Hz 이고 볼 변위는 ball_vel * boost * fps_scale 이다. 예측 적분이
	# 이 틱 스케일을 무시하면 헤딩 회전이 1.2배 과하게 돌아 타점이 어긋난다.
	var fps_scale: float = clampf(float(context.get("fps_scale", 1.0)), 0.01, 4.0)
	if phase == PHASE_GLIDE:
		var flight_frames: float = _remaining_flight_frames(ball_pos, ball_vel, safe_boost, context)
		if flight_frames >= 0.0 and flight_frames <= BREAK_LEAD_FRAMES:
			# 급전 직전의 진행 방향. 연출(급전 폭발)이 꺾임 각을 실제 기하로
			# 그리려면 들어온 방향이 필요하다 — 드로우 시점의 ball_vel 은 이미
			# 꺾인 뒤라 여기서 신호로 실어 보낸다.
			var incoming_heading: Vector2 = heading
			heading = _resolve_break_heading()
			phase = PHASE_BREAK
			base_heading = heading
			kink_serial += 1
			last_kink_event = {
				"pos": ball_pos,
				"heading": heading,
				"incoming_heading": incoming_heading,
				"zig_sign": break_sign,
				"break_sign": break_sign,
				"serial": kink_serial,
			}
			_land_meteor_on_break(ball_pos, heading)
			kinked.emit(last_kink_event.duplicate(true))
		else:
			_sync_break_meteor(ball_pos, heading, effective_speed, flight_frames, fps_scale, context)
			heading = _advance_glide_heading(heading)
	else:
		heading = base_heading

	return {
		"ball_vel": heading * (effective_speed / safe_boost),
		"smasher_overdrive_active": true,
		"smasher_overdrive_remaining_frames": remaining_frames,
		"smasher_overdrive_ball_boost_active": true,
		"smasher_overdrive_phase": phase,
	}


func notify_ball_reflected(ball_vel: Vector2, _impact_pos: Vector2 = Vector2.ZERO) -> void:
	if not active or ball_vel.length_squared() <= 0.0001:
		return
	base_heading = ball_vel.normalized()
	# A wall / barrier reflection re-opens the approach: the boss re-predicts
	# from the new heading, so the bait-then-break cycle re-arms against that
	# fresh commitment instead of coasting in on a spent break.
	phase = PHASE_GLIDE
	_reseed_glide_from_heading(base_heading)


# The boss committed a normal return: 벽력유성's effect ends here by design.
func notify_boss_guard() -> void:
	if not active:
		return
	reset(false)


func is_active() -> bool:
	return active


func is_partial_cutin_active() -> bool:
	return cutin_state.is_active()


func is_armed() -> bool:
	return armed


func get_speed_cap() -> float:
	return SPEED_CAP if active else 0.0


func get_timer_snapshot() -> Dictionary:
	return {
		"id": SKILL_NAME,
		"active": active,
		"remaining_frames": remaining_frames,
		"total_frames": DURATION_FRAMES,
		"remaining_ratio": float(remaining_frames) / float(DURATION_FRAMES) if active else 0.0,
	}


func update_effects(fps_scale: float, _context: Dictionary, _deps: Dictionary) -> void:
	var safe_fps_scale: float = maxf(0.0, fps_scale)
	if cutin_state.is_active():
		cutin_state.update(safe_fps_scale / 60.0)
	# 강하 구간은 볼-패스(apply_ball_motion)가 남은 비행 프레임으로 직접 몰아준다.
	# 여기서 같이 굴리면 두 경로가 같은 시계를 이중으로 전진시킨다.
	if _meteor_active and not _meteor_break_locked:
		_meteor_elapsed_frames += safe_fps_scale
		if _meteor_elapsed_frames >= METEOR_TOTAL_FRAMES:
			_meteor_active = false
			_meteor_presentation.hide_node_fx()


func draw_meteor_fx(
	canvas: CanvasItem,
	shake_offset: Vector2 = Vector2.ZERO,
	node_fx_layout: Dictionary = {}
) -> void:
	if not _meteor_active:
		_meteor_presentation.hide_node_fx()
		return
	_meteor_presentation.draw(
		canvas,
		get_meteor_fx_snapshot(),
		shake_offset,
		node_fx_layout
	)


func has_visible_effects() -> bool:
	return _meteor_active


func needs_effect_update() -> bool:
	return cutin_state.is_active() or _meteor_active


func hide_meteor_fx() -> void:
	_meteor_presentation.hide_node_fx()


func get_meteor_fx_snapshot() -> Dictionary:
	var fx_phase := "descent"
	var phase_progress := 0.0
	if _meteor_elapsed_frames < METEOR_DESCENT_FRAMES:
		phase_progress = _meteor_elapsed_frames / METEOR_DESCENT_FRAMES
	elif _meteor_elapsed_frames < METEOR_DESCENT_FRAMES + METEOR_IMPACT_FRAMES:
		fx_phase = "impact"
		phase_progress = (
			(_meteor_elapsed_frames - METEOR_DESCENT_FRAMES)
			/ METEOR_IMPACT_FRAMES
		)
	else:
		fx_phase = "linger"
		phase_progress = (
			(_meteor_elapsed_frames - METEOR_DESCENT_FRAMES - METEOR_IMPACT_FRAMES)
			/ METEOR_LINGER_FRAMES
		)
	# phase_progress 는 단계마다 0으로 리셋되므로 크기 곡선의 소스로 쓰면
	# impact -> linger 경계에서 눈에 띄는 수축 팝이 난다. 폭발 크기는 두 단계를
	# 가로지르는 단조 진행도로 뽑는다.
	var burst_progress: float = clampf(
		(_meteor_elapsed_frames - METEOR_DESCENT_FRAMES) / (METEOR_IMPACT_FRAMES + METEOR_LINGER_FRAMES),
		0.0,
		1.0
	)
	return {
		"active": _meteor_active,
		"phase": fx_phase,
		"phase_progress": clampf(phase_progress, 0.0, 1.0),
		"burst_progress": burst_progress,
		"elapsed_frames": _meteor_elapsed_frames,
		"total_frames": METEOR_TOTAL_FRAMES,
		"impact_pos": _meteor_impact_pos,
		"approach_dir": _meteor_approach_dir,
		"approach_travel": METEOR_APPROACH_TRAVEL,
		"break_heading": _meteor_break_heading,
		"break_pending": _meteor_break_locked,
		"serial": _meteor_serial,
	}


func get_meteor_screen_state_for_tests(
	shake_offset: Vector2,
	node_fx_layout: Dictionary
) -> Dictionary:
	return _meteor_presentation.build_screen_state_for_tests(
		get_meteor_fx_snapshot(),
		shake_offset,
		node_fx_layout
	)


func get_meteor_fx_host_for_tests() -> Node:
	return _meteor_presentation.get_fx_host_for_tests()


func get_snapshot() -> Dictionary:
	return {
		"smasher_overdrive_active": active,
		"smasher_overdrive_armed": armed,
		"smasher_overdrive_remaining_frames": remaining_frames,
		"smasher_overdrive_ball_boost_active": active,
		"smasher_overdrive_phase": phase,
		"base_heading": base_heading,
		"zig_sign": break_sign,
		"break_sign": break_sign,
		"glide_sign": glide_sign,
		"launch_direction": launch_direction,
		"last_kink_event": last_kink_event.duplicate(true),
		"kink_serial": kink_serial,
		"boosted_effective_speed_floor": boosted_effective_speed_floor,
		"meteor_fx": get_meteor_fx_snapshot(),
	}


func reset_round() -> void:
	reset()


func reset(reset_presentation: bool = true) -> void:
	var was_active := active
	active = false
	armed = false
	remaining_frames = 0
	base_heading = Vector2.ZERO
	break_sign = -1
	glide_sign = 1
	phase = PHASE_GLIDE
	launch_direction = 0
	boost_pending = false
	boosted_effective_speed_floor = 0.0
	last_kink_event.clear()
	if reset_presentation:
		cutin_state.reset()
		_clear_meteor_fx()
	elif _meteor_break_locked:
		# 보스 가드나 안전 백스톱으로 궤도가 꺾임 전에 끝나면 예고 중이던 유성은
		# 명중할 대상이 없다. 이 시계는 볼-패스가 몰아주므로 그냥 두면 화면에
		# 얼어붙은 채 영구히 남는다.
		_clear_meteor_fx()
	if was_active:
		active_changed.emit(false)


func _play_activation_sound(deps: Dictionary) -> void:
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_smasher_overdrive_activation"):
		audio.play_smasher_overdrive_activation()


func _activate(ball_vel: Vector2, impact_boost: float, direction: int, context: Dictionary) -> void:
	active = true
	armed = false
	remaining_frames = DURATION_FRAMES
	base_heading = ball_vel.normalized() if ball_vel.length_squared() > 0.0001 else Vector2(0.0, -1.0)
	launch_direction = direction
	phase = PHASE_GLIDE
	# Direction key = where the ball FINALLY lands. The bait therefore runs the
	# other way. With no key the natural hit angle is left untouched as the bait
	# ("맞은 각도로 발사") and the break reverses it.
	if direction < 0:
		break_sign = -1
	elif direction > 0:
		break_sign = 1
	else:
		break_sign = _resolve_auto_break_sign(base_heading, context)
	glide_sign = -break_sign
	boost_pending = true
	boosted_effective_speed_floor = min(ball_vel.length() * impact_boost * SPEED_MULTIPLIER, SPEED_CAP)
	last_kink_event.clear()
	# 유성은 여기서 뜨지 않는다. 발사 피드백은 하프 컷인 + 발동음 + 부스트
	# 트레일이 맡고, 유성 본체는 역꺾임 예고 창에서 뜬다(_sync_break_meteor).
	_clear_meteor_fx()
	_resolve_meteor_approach_dir()
	active_changed.emit(true)


# 역꺾임까지 남은 비행이 강하 길이 안으로 들어오면 유성을 띄우고, 강하 진행도를
# 그 남은 프레임에 잠근다. 좌표는 매 프레임 다시 예측하므로 벽반사나 속도 변화가
# 있어도 타점이 따라붙고, 실제 꺾임 프레임에 _land_meteor_on_break 가 참값으로
# 스냅한다.
func _sync_break_meteor(
	ball_pos: Vector2,
	heading: Vector2,
	step_speed: float,
	flight_frames: float,
	fps_scale: float,
	context: Dictionary
) -> void:
	if flight_frames < 0.0:
		return
	# 값싼 스칼라 게이트: 예고 창 근처가 아니면 적분 자체를 돌리지 않는다. 이
	# 추정치는 현재 vy 기준이라 실제와 어긋날 수 있으므로(특히 벽반사 직후 재시드)
	# 넉넉히 잡는다 — 판정은 어디까지나 아래 예측기가 한다.
	if flight_frames - BREAK_LEAD_FRAMES > METEOR_DESCENT_FRAMES * 2.0 + 6.0:
		return
	var forecast: Dictionary = _predict_break(
		ball_pos,
		heading,
		step_speed,
		fps_scale,
		_get_boss_intercept_y(context),
		float(context.get("ball_size", 28.6)),
		maxf(1.0, float(context.get("width", FIELD_SIZE.x)))
	)
	var lead_frames: float = float(forecast.get("frames", -1.0))
	if lead_frames < 0.0 or lead_frames > METEOR_DESCENT_FRAMES:
		return
	if not (_meteor_active and _meteor_break_locked):
		# 이미 명중해 자유 시계로 넘어간 유성이 남아 있어도, 새 꺾임 사이클
		# (벽반사 후 재시드)이 열렸으면 새 예고로 갈아탄다.
		_meteor_active = true
		_meteor_serial += 1
		_meteor_break_locked = true
		_resolve_meteor_approach_dir()
	_meteor_impact_pos = forecast.get("pos", ball_pos)
	_meteor_elapsed_frames = clampf(METEOR_DESCENT_FRAMES - lead_frames, 0.0, METEOR_DESCENT_FRAMES)


func _land_meteor_on_break(break_pos: Vector2, break_heading: Vector2) -> void:
	if not _meteor_active:
		_meteor_active = true
		_meteor_serial += 1
		_resolve_meteor_approach_dir()
	_meteor_break_locked = false
	_meteor_impact_pos = break_pos
	_meteor_break_heading = break_heading
	# 예고 창이 없었던 초단거리 발사(발사 즉시 꺾임)에서도 폭발만은 꺾임
	# 프레임에 확실히 터뜨린다.
	_meteor_elapsed_frames = maxf(_meteor_elapsed_frames, METEOR_DESCENT_FRAMES)


func _clear_meteor_fx() -> void:
	_meteor_active = false
	_meteor_break_locked = false
	_meteor_elapsed_frames = 0.0
	_meteor_presentation.hide_node_fx()


func _resolve_meteor_approach_dir() -> void:
	_meteor_approach_dir = Vector2(
		METEOR_APPROACH_LATERAL * float(break_sign),
		METEOR_APPROACH_VERTICAL
	).normalized()


# 글라이드는 결정론적이다(회전율 고정 + 목표각 클램프). 실전 한 틱과 같은 순서로
# 앞당겨 적분한다: heading 을 먼저 굴리고(_advance_glide_heading), 그 heading 으로
# 변위를 주고(step_motion 의 ball_vel * boost * fps_scale), 그 다음 프레임 상태에서
# **실제 꺾임 조건을 그대로 재평가**한다. 남은 시간을 현재 vel.y 로 한 번만 나누면
# 적분 중 수직 속도가 계속 변해 타점이 어긋난다.
# 반환 frames 는 60fps-equivalent 단위(= 틱 수 x fps_scale)라 유성 시계와 같은 축이다.
func _predict_break(
	ball_pos: Vector2,
	heading: Vector2,
	step_speed: float,
	fps_scale: float,
	intercept_y: float,
	ball_size: float,
	width: float
) -> Dictionary:
	var pos := ball_pos
	var next_heading := heading
	var safe_fps_scale: float = maxf(0.01, fps_scale)
	var wall_margin: float = maxf(0.0, ball_size) * 0.5
	var max_ticks: int = int(ceil((METEOR_DESCENT_FRAMES + 6.0) / safe_fps_scale)) + 2
	var ticks := 0
	while ticks < max_ticks:
		next_heading = _advance_glide_heading(next_heading)
		pos += next_heading * step_speed * safe_fps_scale
		# ⚠️벽을 건너서는 예보하지 않는다. 생산 반사는 ball_motion_collision_detector
		# 의 반지름 경계 보정 + wall_bounce_state 의 양축 WALL_DAMPING + 그에 이은
		# notify_ball_reflected 재시드(글라이드 재개, break_sign 반전 가능)까지가
		# 한 묶음이라, 여기서 heading.x 만 뒤집어 흉내내면 두 벌의 물리가 갈라진다.
		# 반사가 끼면 예보를 포기하고, 실제 반사가 끝난 뒤 다음 프레임에 다시
		# 예보한다 — 예고는 "증명 가능한 타점"에만 뜬다.
		if pos.x - wall_margin <= 0.0 or pos.x + wall_margin >= width:
			return {"pos": pos, "frames": -1.0}
		ticks += 1
		var rise_per_frame: float = absf(next_heading.y) * step_speed
		if rise_per_frame <= 0.0001:
			break
		var remaining_y: float = pos.y - intercept_y
		if remaining_y <= 0.0 or (remaining_y / rise_per_frame) <= BREAK_LEAD_FRAMES:
			return {"pos": pos, "frames": float(ticks) * safe_fps_scale}
	return {"pos": pos, "frames": -1.0}


# With no direction key the launch keeps the hit angle, so the break must pick a
# side itself: reverse the natural horizontal travel. A near-vertical bounce has
# no horizontal to reverse, so fall back to the side the ball is NOT already
# hugging, which keeps the break away from the nearest wall.
func _resolve_auto_break_sign(heading: Vector2, context: Dictionary) -> int:
	if absf(heading.x) > 0.08:
		return -1 if heading.x > 0.0 else 1
	var width: float = maxf(1.0, float(context.get("width", 760.0)))
	var ball_x: float = _get_vector2(context, "ball_pos", Vector2(width * 0.5, 0.0)).x
	return -1 if ball_x > width * 0.5 else 1


func _reseed_glide_from_heading(heading: Vector2) -> void:
	if launch_direction < 0:
		break_sign = -1
	elif launch_direction > 0:
		break_sign = 1
	elif absf(heading.x) > 0.08:
		break_sign = -1 if heading.x > 0.0 else 1
	glide_sign = -break_sign
	# 반사로 꺾임 방향이 뒤집히면 유성 진입 방향도 같이 뒤집힌다(진입 x 부호는
	# 항상 break_sign 과 같아야 "밀어서 저쪽으로 꺾었다"가 유지된다).
	_resolve_meteor_approach_dir()


# Rotate the live heading toward the bait angle at a bounded rate so the glide
# reads as an arc the boss can confidently track, then commit to it.
func _advance_glide_heading(heading: Vector2) -> Vector2:
	var vertical_sign: float = -1.0 if heading.y <= 0.0 else 1.0
	var target := Vector2(
		sin(GLIDE_ANGLE_RAD) * float(glide_sign),
		cos(GLIDE_ANGLE_RAD) * vertical_sign
	).normalized()
	var delta_angle: float = heading.angle_to(target)
	var step: float = clampf(delta_angle, -GLIDE_TURN_RATE_RAD, GLIDE_TURN_RATE_RAD)
	var next_heading: Vector2 = heading.rotated(step)
	return ball_speed_policy.ensure_min_vertical_component(next_heading, vertical_sign)


func _resolve_break_heading() -> Vector2:
	var vertical_sign: float = -1.0 if base_heading.y <= 0.0 else 1.0
	var heading := Vector2(
		sin(BREAK_ANGLE_RAD) * float(break_sign),
		cos(BREAK_ANGLE_RAD) * vertical_sign
	).normalized()
	return ball_speed_policy.ensure_min_vertical_component(heading, vertical_sign)


# The break must fire on REMAINING FLIGHT TIME, not on an elapsed timer: the
# whole point is that it lands inside the boss's un-recoverable window whatever
# the ball speed or launch height is. ball_vel is px per 60fps-frame, so
# remaining_y / |vel.y| is already in 60fps-frame units.
# Returns -1 when the ball is not on an ascending approach to the boss line
# (nothing to break, and nothing for the meteor to telegraph).
func _remaining_flight_frames(
	ball_pos: Vector2,
	ball_vel: Vector2,
	impact_boost: float,
	context: Dictionary
) -> float:
	if ball_vel.y >= -0.001:
		return -1.0
	var intercept_y: float = _get_boss_intercept_y(context)
	var remaining_y: float = ball_pos.y - intercept_y
	if remaining_y <= 0.0:
		return -1.0
	var rise_per_frame: float = absf(ball_vel.y) * impact_boost
	if rise_per_frame <= 0.0001:
		return -1.0
	return remaining_y / rise_per_frame


func _get_boss_intercept_y(context: Dictionary) -> float:
	if not context.has("boss_pos"):
		return DEFAULT_BOSS_INTERCEPT_Y
	var boss_pos: Vector2 = _get_vector2(context, "boss_pos", Vector2.ZERO)
	var boss_paddle_size: Vector2 = _get_vector2(context, "boss_paddle_size", Vector2(100.0, 40.0))
	return (
		boss_pos.y
		+ boss_paddle_size.y
		+ float(context.get("hitbox_padding", 5.0))
		+ float(context.get("ball_size", 28.6)) * 0.5
	)


func _tick_active_frame() -> void:
	remaining_frames -= 1
	if remaining_frames <= 0:
		reset(false)


func _can_activate(current_msec: int, special_gauge: float, config: Dictionary, deps: Dictionary) -> bool:
	if not bool(config.get("ball_active", false)) or bool(config.get("player_skill_input_locked", false)):
		return false
	if _has_conflicting_ball_control(deps):
		return false
	var skill_config: Object = deps.get("skill_config", null)
	if not _is_skill_equipped(skill_config):
		return false
	if special_gauge < _get_skill_cost(skill_config):
		return false
	var skill_state: Object = deps.get("skill_state", null)
	if skill_state != null and skill_state.has_method("get_configured_cooldown_remaining"):
		return float(skill_state.get_configured_cooldown_remaining(SKILL_NAME, current_msec, skill_config)) <= 0.0
	return true


func _is_skill_equipped(skill_config: Object) -> bool:
	return (
		skill_config != null
		and skill_config.has_method("is_skill_equipped")
		and bool(skill_config.is_skill_equipped(SKILL_NAME))
	)


func _has_conflicting_ball_control(deps: Dictionary) -> bool:
	for key in ["smasher_magnum_grip_state", "smasher_wheel_state"]:
		var state: Object = deps.get(key, null)
		if state != null and state.has_method("is_active") and bool(state.is_active()):
			return true
	# 파워스매싱/빙혼비격은 같은 패들 접촉에서 발동하는 형제 스킬이고 자기
	# 속도장(포물선 아크)을 매 프레임 쓴다. 벽력유성은 그보다 뒤에서
	# (ball_update_controller :118 vs :69) heading 을 덮으므로 동시 활성은
	# 서로의 궤도를 망가뜨린다 — 양손 클릭 시 파워스매싱이 이긴다.
	var power_state: Object = deps.get("power_state", null)
	if power_state == null:
		return false
	for method_name in ["is_parabola_active", "is_freeze_active"]:
		if power_state.has_method(method_name) and bool(power_state.call(method_name)):
			return true
	return false


# Mirrors paddle_bounce_skill_router._is_player_skill_input_locked: the ball path
# carries the raw input reader, so transform / stun locks must be re-checked.
func _is_player_skill_input_locked(context: Dictionary, deps: Dictionary) -> bool:
	var nimbus: Object = deps.get("smasher_nimbus_ride_state", null)
	if nimbus != null and nimbus.has_method("is_airborne") and bool(nimbus.is_airborne()):
		return true
	if bool(context.get("player_skill_input_locked", false)) or bool(deps.get("player_skill_input_locked", false)):
		return true
	var status_effect_state: Object = deps.get("status_effect_state", null)
	if status_effect_state != null:
		if status_effect_state.has_method("is_player_stun_active") and bool(status_effect_state.is_player_stun_active()):
			return true
		if status_effect_state.has_method("has_status") and bool(status_effect_state.has_status("player", "stun")):
			return true
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime == null:
		return false
	for method_name in [
		"is_horn_strawberry_skills_locked",
		"is_horn_strawberry_control_locked",
		"is_odins_eye_skills_locked",
		"is_odins_eye_control_locked",
	]:
		if mythic_item_runtime.has_method(method_name) and bool(mythic_item_runtime.call(method_name)):
			return true
	return false


func _trigger_cooldown(current_msec: int, deps: Dictionary) -> void:
	var skill_state: Object = deps.get("skill_state", null)
	if skill_state != null and skill_state.has_method("trigger_configured_cooldown"):
		skill_state.trigger_configured_cooldown(SKILL_NAME, current_msec, deps.get("skill_config", null))


func _get_skill_cost(skill_config: Object) -> float:
	if skill_config != null and skill_config.has_method("get_skill_cost"):
		return float(skill_config.get_skill_cost(SKILL_NAME))
	return 220.0


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	return value if value is Vector2 else fallback
