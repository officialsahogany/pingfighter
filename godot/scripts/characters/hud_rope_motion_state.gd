extends RefCounted

const WALK_SPEED := 4.0
const WALK_DECAY := 0.80
const DASH_SPEED := 14.0
const DASH_DECAY := 0.86
const STAGGER_FRAMES := 5.0
const CONTACT_COOLDOWN := 10.0
var cooldown_frames := 0.0
var stagger_frames := 0.0
var velocity := 0.0
var decay := WALK_DECAY
var pending_direction := 0
var _pending_audio: Object = null

func reset() -> void:
	cooldown_frames = 0.0
	stagger_frames = 0.0
	velocity = 0.0
	pending_direction = 0
	_pending_audio = null

func is_active() -> bool:
	return stagger_frames > 0.0 or absf(velocity) > 0.05

func start(velocity_value: float, decay_value: float) -> void:
	# Self-induced rope motion never enters hostile knockback resistance/cleanse.
	velocity = velocity_value
	decay = decay_value

func accept(hit: Dictionary, hits: Object, audio: Object, now_msec: int) -> void:
	cooldown_frames = CONTACT_COOLDOWN
	if str(hit.kind) == "dash":
		stagger_frames = STAGGER_FRAMES
		pending_direction = int(hit.bounce_dir)
		velocity = 0.0
		_pending_audio = audio
	else:
		start(WALK_SPEED * int(hit.bounce_dir), WALK_DECAY)
	if hits != null:
		hits.register_paddle_hit(str(hit.obstacle_id), str(hit.kind), int(hit.bounce_dir), now_msec)

func tick_cooldown(frames: float) -> void:
	cooldown_frames = maxf(0.0, cooldown_frames - frames)

func advance(frames: float) -> float:
	if stagger_frames > 0.0:
		stagger_frames = maxf(0.0, stagger_frames - frames)
		if stagger_frames <= 0.0:
			start(DASH_SPEED * pending_direction, DASH_DECAY)
			if _pending_audio != null and _pending_audio.has_method("play_trampoline_bounce"):
				_pending_audio.play_trampoline_bounce(DASH_SPEED)
			_pending_audio = null
		return 0.0
	if absf(velocity) <= 0.05:
		velocity = 0.0
		return 0.0
	# Geometric integration also preserves travel for non-unit frame scales.
	var factor := pow(decay, frames)
	var distance := velocity * (1.0 - factor) / (1.0 - decay)
	velocity *= factor
	return distance
