extends RefCounted

const WALK_SPEED := 4.0
const WALK_DECAY := 0.80
const DASH_SPEED := 28.0
const BOSS_DASH_SPEED := 14.0
const WALK_PUSH_FRAMES := 4.0
const WALK_PUSH_DISTANCE := 19.8
const DASH_DECAY := 0.86
const STAGGER_FRAMES := 5.0
const CONTACT_COOLDOWN := 10.0
# 피드백28 B4(2026-09-17, 플레이어 활주 접촉만): 경직(5프레임) 동안 반대키(=튕겨 나갈 방향)를 맞추면 더 멀리 튕기고,
# 발사 순간 진행키(구슬 쪽)를 누르고 있으면 아주 미세하게만 튕긴다. 중립은 그대로 1.0.
const COUNTER_BOUNCE_SCALE := 1.6
const INTO_BOUNCE_SCALE := 0.15
var cooldown_frames := 0.0
var stagger_frames := 0.0
var velocity := 0.0
var decay := WALK_DECAY
var pending_direction := 0
var _pending_audio: Object = null
var pending_walk_push := 0.0
var walk_push_frames := 0.0
var _player_motion := false
var _input_direction := 0.0
var _counter_seen := false
var last_bounce_scale := 1.0
var _pending_hits: Object = null
var _pending_obstacle_id := ""

func _init(player_motion: bool = false) -> void:
	# Boss AI retains the PW-4 impulse/lock profile through the default caller.
	_player_motion = player_motion

func reset() -> void:
	cooldown_frames = 0.0
	stagger_frames = 0.0
	velocity = 0.0
	pending_direction = 0
	_pending_audio = null
	pending_walk_push = 0.0
	walk_push_frames = 0.0
	_input_direction = 0.0
	_counter_seen = false
	last_bounce_scale = 1.0
	_pending_hits = null
	_pending_obstacle_id = ""

func is_active() -> bool:
	return stagger_frames > 0.0 or absf(velocity) > 0.05


# 플레이어 입력 잠금: 충돌 경직(5프레임)만. 튕겨나가는 이동은 위치 전용이라 즉시 조작·활주가 가능하다
# (실플레이 10차, 2026-09-16: 구슬에 대시 뒤 통제불능 제거). 보스는 옛 규약(이동 전체 잠금) 유지.
func is_input_locked() -> bool:
	if _player_motion:
		return stagger_frames > 0.0
	return is_active()

func start(velocity_value: float, decay_value: float) -> void:
	# Self-induced rope motion never enters hostile knockback resistance/cleanse.
	pending_walk_push = 0.0
	walk_push_frames = 0.0
	velocity = velocity_value
	decay = decay_value

func accept(hit: Dictionary, hits: Object, audio: Object, now_msec: int) -> void:
	cooldown_frames = CONTACT_COOLDOWN
	if str(hit.kind) == "dash":
		pending_walk_push = 0.0
		walk_push_frames = 0.0
		stagger_frames = STAGGER_FRAMES
		pending_direction = int(hit.bounce_dir)
		velocity = 0.0
		_pending_audio = audio
		_pending_hits = hits
		_pending_obstacle_id = str(hit.obstacle_id)
		# 접촉 프레임에 이미 반대키를 누르고 있어도 인정한다(타이밍 창 = 접촉 + 경직 5프레임).
		_counter_seen = _player_motion and pending_direction != 0 and int(signf(_input_direction)) == pending_direction
	elif _player_motion:
		# Position-only travel: never participates in is_active()/input locking.
		pending_walk_push = WALK_PUSH_DISTANCE * int(hit.bounce_dir)
		walk_push_frames = WALK_PUSH_FRAMES
	else:
		start(WALK_SPEED * int(hit.bounce_dir), WALK_DECAY)
	if hits != null:
		hits.register_paddle_hit(str(hit.obstacle_id), str(hit.kind), int(hit.bounce_dir), now_msec)

func tick_cooldown(frames: float) -> void:
	cooldown_frames = maxf(0.0, cooldown_frames - frames)


# 매 프레임의 좌우 입력(−1/0/+1). 경직 중 튕길 방향(반대키)이 들어오면 강한 튕김을 예약한다(피드백28 B4).
func note_input_direction(direction: float) -> void:
	_input_direction = signf(direction)
	if _player_motion and stagger_frames > 0.0 and pending_direction != 0 and int(_input_direction) == pending_direction:
		_counter_seen = true


func _resolve_bounce_scale() -> float:
	if not _player_motion or pending_direction == 0:
		return 1.0
	if _counter_seen:
		return COUNTER_BOUNCE_SCALE
	if int(_input_direction) == -pending_direction:
		return INTO_BOUNCE_SCALE
	return 1.0

func advance_walk_push(frames: float) -> float:
	if walk_push_frames <= 0.0:
		return 0.0
	var elapsed := minf(maxf(frames, 0.0), walk_push_frames)
	var distance := pending_walk_push * elapsed / walk_push_frames
	pending_walk_push -= distance
	walk_push_frames -= elapsed
	return distance

func cancel_walk_push() -> void:
	pending_walk_push = 0.0
	walk_push_frames = 0.0

# 튕김 이동(감쇠 속도)만 버린다. 경직·쿨다운은 그대로. 새 대시가 튕김을 넘겨받을 때 쓴다.
func cancel_bounce() -> void:
	velocity = 0.0

func advance(frames: float) -> float:
	if stagger_frames > 0.0:
		stagger_frames = maxf(0.0, stagger_frames - frames)
		if stagger_frames <= 0.0:
			var speed := DASH_SPEED if _player_motion else BOSS_DASH_SPEED
			last_bounce_scale = _resolve_bounce_scale()
			speed *= last_bounce_scale
			start(speed * pending_direction, DASH_DECAY)
			if _pending_audio != null and _pending_audio.has_method("play_trampoline_bounce"):
				_pending_audio.play_trampoline_bounce(speed)
			_pending_audio = null
			# 피드백28 B5: 구슬 찌그러짐(탱탱볼)은 발사 순간에 튕김 배율을 실어 등록한다.
			if _pending_hits != null and _pending_hits.has_method("register_paddle_wobble"):
				_pending_hits.register_paddle_wobble(_pending_obstacle_id, pending_direction, Time.get_ticks_msec(), last_bounce_scale)
			_pending_hits = null
			_counter_seen = false
		return 0.0
	if absf(velocity) <= 0.05:
		velocity = 0.0
		return 0.0
	# Geometric integration also preserves travel for non-unit frame scales.
	var factor := pow(decay, frames)
	var distance := velocity * (1.0 - factor) / (1.0 - decay)
	velocity *= factor
	return distance
