extends RefCounted

const BlacksmithSpritePaths := preload("res://scripts/resources/battle_blacksmith_sprite_paths.gd")

const ANIM_SECONDS := 0.70
const SWING_PREP_SECONDS := 0.50
const SWING_MAIN_SECONDS := 0.50
const RETRACT_HIT_GRACE_SECONDS := 2.0 / 60.0
# Impact flash debounce: original BLACKSMITH_UMBRELLA_GAUGE_HIT_COOLDOWN_FRAMES
# (0.5s). The original spent one durability point per debounced boss ball;
# 환격전 has no shield gauge (user 2026-10-04), so this only paces the flash.
const HIT_COOLDOWN_MSEC := 500
const DAMAGE_FLASH_SECONDS := 0.18
const HIT_PULSE_SECONDS := 0.22
const MOVE_MULTIPLIER := 0.25
# Compatibility only: umbrella_gauge stays pinned here (owner fields, tower checkpoint).
const SHIELD_DURABILITY_MAX := 5
const SHIELD_GAUGE_GAIN := 60.0
const BASE_SHIELD_WIDTH := 220.0
const BASE_SHIELD_HEIGHT := 66.0
const ORIGINAL_RAISE_DONE_RATIO := 0.45
const ORIGINAL_OPEN_START_RATIO := 0.35
const ORIGINAL_OPEN_SPAN_RATIO := 0.65
# The plate unfolds on an ease-in-out of that open amount (user 2026-10-05 "펼칠때 원본처럼
# 접은상태에서 말아올리면서 돌리면서 자연스럽게 실제로 펼치는듯한 연출... 지금은 너무 갑자기 빠르게
# 펼쳐지는 느낌"): it widens, rises off her hands and levels out across the whole open span, as the
# original's width / tilt did linearly, instead of an ease-out-back that spread most of it within
# ~0.1s. It turns solid as the deploy sheet's painted small shield leaves (frame 7, open ratio
# 6.5 / 15 under the round(ratio * 15) frame pick), so the shield never fades in between.
const PLATE_SOLID_OPEN_AMOUNT := (6.5 / 15.0 - ORIGINAL_OPEN_START_RATIO) / ORIGINAL_OPEN_SPAN_RATIO
const VISUAL_REFERENCE_PADDLE_WIDTH := 155.0
const VISUAL_FOLDED_WIDTH := 72.0
const VISUAL_OPEN_WIDTH_BONUS := 238.0
const VISUAL_FOLDED_HEIGHT := 18.0
const VISUAL_OPEN_HEIGHT_BONUS := 42.0
const VISUAL_FORWARD_BASE := 26.0
const VISUAL_FORWARD_OPEN_BONUS := 48.0
const VISUAL_FOLDED_BACK_OFFSET := 5.0
const VISUAL_CLOSED_TILT_DEGREES := 75.0
const INTEGRATED_STRETCH_FOLDED_WIDTH := 96.0
# 2026-10-04 user: shorter and wider open shield with a really larger judged area. Open plate
# 310x122 (visible 310x84) -> 420x100 (visible 420x68.8): +35% wide, -18% tall, +11% area.
# The judged rect comes from these same metrics (_get_shield_rect), so art and hitbox move together.
const INTEGRATED_STRETCH_OPEN_WIDTH := 420.0
const INTEGRATED_STRETCH_FOLDED_HEIGHT := 92.0
const INTEGRATED_STRETCH_OPEN_HEIGHT := 100.0
const INTEGRATED_STRETCH_HAND_CLOSED := Vector2(-58.0, -20.0)
# Open-state hand lift. The player sprite (BLACKSMITH_PLAYER_DRAW_SIZE) is drawn
# with its top at ~player_pos.y - 66 and Kohaku's raised shield/hand sits ~25-30%
# down from that top (~player_pos.y - 34), so the overlay lift is tuned to seat the
# stretched shield ONTO her raised hand instead of floating it ~66px overhead.
# This drives both the picture and the (now unified) collision rect, so it must
# stay aligned with the deploy-sheet hand height.
const INTEGRATED_STRETCH_HAND_OPEN := Vector2(-18.0, -64.0)
const INTEGRATED_STRETCH_CENTER_CLOSED := Vector2(-12.0, -2.0)
const INTEGRATED_STRETCH_CENTER_OPEN := Vector2(12.0, -20.0)
# Stretch-shield PNG alpha bbox: the visible shield fills the full draw width but
# only ~69% of the draw height (centered, with transparent top/bottom margins).
# The ball-collision rect scales its height by this so the hitbox tracks the
# painted shield instead of the padded canvas. Both plates keep the same band:
# blacksmith_thor_shield_stretch_imagegen_v1.png alpha bbox (0,30,512,162) and
# byeori_thor_plate_autosprite_v1_512x192_clean.png (10,30,502,162) on a 512x192
# canvas -> 132/192 = 0.688.
const INTEGRATED_STRETCH_VISIBLE_HEIGHT_RATIO := 0.688
# Plate slices along the long axis, as texture u of the 512x192 plate (per-column detail of
# byeori_thor_plate_autosprite_v1 shows plain teal bands at x144-184 and x328-368, symmetric about
# the emblem). The pointed ends with their ornaments and the centre emblem keep the art's aspect;
# only the two plain bands stretch when the plate is drawn wider than the art, so the triskelion
# stays round on the wide open plate.
const PLATE_TEXTURE_SIZE := Vector2(512.0, 192.0)
const PLATE_SLICE_U := [0.0, 0.28125, 0.359375, 0.640625, 0.71875, 1.0]
const PLATE_STRETCH_SLICES := [1, 3]
# Visible half thickness of the plate PNG (alpha > 128) about its centre row, in texture px,
# every 16 px across the 512 px texture (u = i / 32): a lens, 66 at the centre crest and
# tapering to 0 at both tips. Falling pickups (무혼) meet this silhouette, not the ball's flat
# box (user 2026-10-05). Re-measure when the plate art changes.
const PLATE_HALF_THICKNESS_TEXTURE_PX := [
	0.0, 5.0, 9.0, 17.0, 24.0, 30.0, 35.0, 40.0, 44.0, 48.0, 51.0, 53.0, 56.0, 57.0, 59.0, 60.0, 66.0,
	60.0, 59.0, 57.0, 55.0, 53.0, 51.0, 48.0, 45.0, 41.0, 36.0, 31.0, 25.0, 18.0, 10.0, 5.0, 0.0,
]
const PICKUP_PROFILE_SAMPLES := 41
const SHIELD_OUTLINE_SEGMENTS := 20
# Deploy-sheet pose profiles: where the PAINTED shield sits in each deploy
# frame, in cell pixels. The Thor Shield starts on that painted shield and
# glides to the guard seat as it spreads, so the unfold reads as 벼리's own
# shield growing instead of a second shield appearing beside her. A new deploy
# sheet registers its own measured row under its path; an unregistered sheet
# falls back to the fixed hand seat. Frames follow the actor context's
# round(open_ratio * (count - 1)) so the shield sticks to the visible frame.
# Optional "guard_seat" (cell px) pins where the fully spread plate sits; without
# it the plate settles on the fixed guard seat the hitbox height was tuned for.
# Optional "shield_tilts" (degrees, one per frame) lean the folded plate along
# the painted shield's long axis, right end up = positive like
# VISUAL_CLOSED_TILT_DEGREES; without it the folded plate keeps that fixed lean.
const DEPLOY_SHEET_POSE_PROFILES := {
	"res://assets/sprites/characters/blacksmith/blacksmith_thor_shield_overhead_autosprite_v3_hybrid_4x4_160_clean.png": {
		"cell_size": 160.0,
		"shield_centers": [
			Vector2(47.0, 96.0), Vector2(47.0, 96.0), Vector2(46.0, 94.0), Vector2(44.0, 92.0),
			Vector2(42.0, 54.0), Vector2(43.0, 53.0), Vector2(42.0, 52.0), Vector2(37.0, 57.0),
			Vector2(38.0, 62.0), Vector2(37.0, 64.0), Vector2(37.0, 63.0), Vector2(39.0, 52.0),
			Vector2(40.0, 43.0), Vector2(45.0, 42.0), Vector2(55.0, 36.0), Vector2(58.0, 33.0),
		],
	},
	# Byeori deploy v8 (Codex art_sources/byeori_battle_20260928/v8/shield_measurements_v8.json):
	# centers are gold-outline bbox midpoints; tilts are the measured long-axis angles
	# with the sign flipped to this file's right-end-up sense and kept on one branch
	# (95 -> 1 degrees), so the plate follows the lift without spinning through 180.
	"res://assets/sprites/characters/blacksmith/byeori_deploy_v8_4x4_160_clean.png": {
		"cell_size": 160.0,
		"shield_centers": [
			Vector2(49.5, 114.0), Vector2(49.0, 116.5), Vector2(50.0, 119.0), Vector2(48.0, 97.0),
			Vector2(47.5, 92.0), Vector2(54.0, 64.0), Vector2(63.5, 47.5), Vector2(67.0, 29.5),
			Vector2(67.0, 29.5), Vector2(67.0, 30.0), Vector2(67.0, 32.5), Vector2(67.0, 32.5),
			Vector2(67.0, 32.5), Vector2(67.0, 32.5), Vector2(67.0, 32.5), Vector2(67.0, 32.5),
		],
		"shield_tilts": [
			95.38, 92.92, 89.57, 51.94,
			37.15, 19.77, 12.15, 1.77,
			1.64, 1.28, 1.22, 1.26,
			1.45, 1.32, 1.07, 1.07,
		],
	},
	# Byeori deploy v9 (Codex art_sources/byeori_thor_small_shield_removal_20261004, d55f3f181):
	# frames 0-6 are v8 byte for byte and 7-15 only lose the small shield, so the centers and
	# tilts stay v8's and the plate keeps riding the lift. The big plate IS that shield, so from
	# frame 7 her hands hold the plate itself: guard_seat sits it 7px below the old fixed seat,
	# on her hands (contact_fit/seat_handoff.json; 11px would cover her head).
	"res://assets/sprites/characters/blacksmith/byeori_deploy_v9_4x4_160_clean.png": {
		"cell_size": 160.0,
		"shield_centers": [
			Vector2(49.5, 114.0), Vector2(49.0, 116.5), Vector2(50.0, 119.0), Vector2(48.0, 97.0),
			Vector2(47.5, 92.0), Vector2(54.0, 64.0), Vector2(63.5, 47.5), Vector2(67.0, 29.5),
			Vector2(67.0, 29.5), Vector2(67.0, 30.0), Vector2(67.0, 32.5), Vector2(67.0, 32.5),
			Vector2(67.0, 32.5), Vector2(67.0, 32.5), Vector2(67.0, 32.5), Vector2(67.0, 32.5),
		],
		"shield_tilts": [
			95.38, 92.92, 89.57, 51.94,
			37.15, 19.77, 12.15, 1.77,
			1.64, 1.28, 1.22, 1.26,
			1.45, 1.32, 1.07, 1.07,
		],
		"guard_seat": Vector2(72.5, -3.75),
	},
}
# The actor renderer draws 벼리 at BLACKSMITH_PLAYER_DRAW_SIZE (128 px, times
# the paddle scale) with the sprite bottom 12 px below the paddle bottom.
const SPRITE_DRAW_SIZE := 128.0
const SPRITE_BASELINE_DROP := 12.0

# Original parity (pingfighter.py BLACKSMITH_SWING_DASH_* / _SLIDE_* / _COOLDOWN_*):
# the swing drags 벼리 through a three-beat move measured in 60 fps frames —
# a windup backstep while the shield is pulled back, a burst dash toward the
# swing, then a friction slide — followed by the same 0.5s post-lag as a dash.
const ORIGINAL_FPS := 60.0
const SWING_DASH_DELAY_FRAMES := 30
const SWING_DASH_DURATION_FRAMES := 12
const SWING_DASH_SPEED := 59.0
const SWING_DASH_WINDUP_SPEED := 3.0
const SWING_DASH_WINDUP_SHARE := 0.8
const SWING_DASH_TRANSITION_SPEED_RATIO := 0.3
const SWING_DASH_DECAY := 5.0
const SWING_DASH_MIN_SPEED_RATIO := 0.02
const SWING_SLIDE_START_RATIO := 0.25
const SWING_SLIDE_FRICTION := 0.85
const SWING_SLIDE_STOP_SPEED := 0.5
# 환격전 tuning (user 2026-10-05). First "벼락방패 스윙할때 순간 앞으로 튀어나가는 속도와 거리를
# 30%더" (the whole forward run x1.3, 237.5 -> 319.2 px), then "스윙 순간속도 50%증가, 최종거리
# 20%증가": the burst (transition ramp + dash) runs 1.3 x 1.5 = 1.95x the original per-frame
# speed (peak 38.9 -> 75.8 px/frame), and the slide after it is solved so the whole swing nets
# SWING_TOTAL_TRAVEL (319.2 x 1.2). Every phase keeps the original frame count, so the 1.55s
# timeline and the windup backstep (-34.5 px) are unchanged.
const SWING_BURST_BOOST := 1.95
const SWING_TOTAL_TRAVEL := 383.0
const SWING_COOLDOWN_FRAMES := 30
const SWING_RECOVERY_FRAMES := 30
# Swing pose relaxes back to the guard pose instead of snapping (original
# blacksmith_umbrella_swing_recover_* damp per 60 fps frame).
const SWING_RECOVER_DAMP := 0.72
# Original guard turn rule: while the shield is up, a reversed input brakes the
# paddle with the plain deceleration instead of the snappy turn boost; the new
# direction only accelerates once the old speed has nearly stopped.
const GUARD_TURN_SPEED_EPSILON := 0.3
# Swing pose (px at the 155px reference paddle / degrees): windup pull-back and
# dip against the pressed side, sweep reach and lift toward it.
const SWING_WINDUP_PULL := 20.0
const SWING_WINDUP_DIP := 10.0
const SWING_WINDUP_TILT_DEGREES := 28.0
const SWING_SWEEP_REACH := 70.0
const SWING_SWEEP_LIFT := 18.0
const SWING_SWEEP_TILT_DEGREES := 64.0

# Per-frame swing travel along the swing direction (negative = windup backstep),
# built once from the original frame rules. Index k is original frame k + 1.
static var _swing_motion_frames: PackedFloat32Array = PackedFloat32Array()
static var _swing_motion_cumulative: PackedFloat32Array = PackedFloat32Array()
static var _swing_slide_start_frame: int = 0
static var _swing_slide_end_frame: int = 0
# Reused 4-point buffers for the sliced plate draw (no per-frame allocation, GRT-066).
static var _plate_slice_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
static var _plate_slice_uvs := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
static var _plate_slice_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])

var umbrella_open := false
var umbrella_anim_timer := 0.0
var umbrella_retracting := false
var umbrella_anim_direction := 1
var umbrella_gauge := SHIELD_DURABILITY_MAX
var umbrella_damage_flash_timer := 0.0
var umbrella_hit_pulse_timer := 0.0
var umbrella_swing_active := false
var umbrella_swing_timer := 0.0
var umbrella_swing_direction := 0
var umbrella_recharge_timer := 0.0
var _swing_sound_pending := false
var _audio_ref: Object = null
var _last_hit_msec := -100000
var _last_player_pos := Vector2(302.5, 700.0)
var _last_player_size := Vector2(155.0, 50.0)
var _runtime_perk_modal_pause_started_msec := -1
# Swing sequence clock (seconds since the swing input, -1 when idle). It keeps
# running after the visual swing so the dash, slide, cooldown, and post-lag
# all read one timeline.
var _swing_sequence_elapsed := -1.0
var _swing_sequence_direction := 0
var _swing_motion_step := 0.0
var _swing_recover_pre := 0.0
var _swing_recover_main := 0.0
var _swing_visual_direction := 0


static func _static_init() -> void:
	_build_swing_motion_table()


static func _build_swing_motion_table() -> void:
	var frames := PackedFloat32Array()
	var burst_speed: float = SWING_DASH_SPEED * SWING_BURST_BOOST
	var total_dash_frames: int = SWING_DASH_DELAY_FRAMES + SWING_DASH_DURATION_FRAMES
	for frame in range(1, total_dash_frames + 1):
		var timer_after: int = total_dash_frames - frame
		if timer_after < SWING_DASH_DURATION_FRAMES:
			var elapsed: float = 1.0 - float(timer_after) / float(SWING_DASH_DURATION_FRAMES)
			frames.append(burst_speed * max(SWING_DASH_MIN_SPEED_RATIO, exp(-SWING_DASH_DECAY * elapsed)))
		else:
			var delay_progress: float = float(frame) / float(SWING_DASH_DELAY_FRAMES)
			if delay_progress < SWING_DASH_WINDUP_SHARE:
				frames.append(-SWING_DASH_WINDUP_SPEED * (1.0 - delay_progress / SWING_DASH_WINDUP_SHARE))
			else:
				var transition: float = (delay_progress - SWING_DASH_WINDUP_SHARE) / (1.0 - SWING_DASH_WINDUP_SHARE)
				frames.append(burst_speed * SWING_DASH_TRANSITION_SPEED_RATIO * transition)
	# The frame after the dash ends starts the slide and moves in that same frame. It keeps the
	# original slide's frame count (14.75 px/frame down to the 0.5 stop at 0.85 friction) and
	# starts at whatever speed makes the whole swing net SWING_TOTAL_TRAVEL.
	_swing_slide_start_frame = frames.size() + 1
	var slide_frames := 0
	var original_slide: float = SWING_DASH_SPEED * SWING_SLIDE_START_RATIO
	while abs(original_slide) > SWING_SLIDE_STOP_SPEED:
		slide_frames += 1
		original_slide *= SWING_SLIDE_FRICTION
	var travelled := 0.0
	for speed in frames:
		travelled += speed
	var slide_velocity: float = (SWING_TOTAL_TRAVEL - travelled) * (1.0 - SWING_SLIDE_FRICTION) / (1.0 - pow(SWING_SLIDE_FRICTION, slide_frames))
	for _slide_frame in range(slide_frames):
		frames.append(slide_velocity)
		slide_velocity *= SWING_SLIDE_FRICTION
	_swing_slide_end_frame = frames.size() + 1
	var cumulative := PackedFloat32Array()
	cumulative.append(0.0)
	var running := 0.0
	for speed in frames:
		running += speed
		cumulative.append(running)
	_swing_motion_frames = frames
	_swing_motion_cumulative = cumulative


static func get_swing_motion_offset_at(elapsed_seconds: float) -> float:
	# Cumulative swing travel after `elapsed_seconds`, integrating each original
	# frame's speed linearly across its 1/60 s slot so any physics rate lands on
	# the original total and timeline.
	if elapsed_seconds <= 0.0 or _swing_motion_frames.is_empty():
		return 0.0
	var frame_position: float = elapsed_seconds * ORIGINAL_FPS
	var whole: int = int(floor(frame_position))
	if whole >= _swing_motion_frames.size():
		return _swing_motion_cumulative[_swing_motion_cumulative.size() - 1]
	return _swing_motion_cumulative[whole] + (frame_position - float(whole)) * _swing_motion_frames[whole]


static func get_swing_motion_total() -> float:
	return get_swing_motion_offset_at(9999.0)


static func get_swing_slide_start_seconds() -> float:
	return float(_swing_slide_start_frame - 1) / ORIGINAL_FPS


static func get_swing_recovery_start_seconds() -> float:
	return float(_swing_slide_end_frame - 1) / ORIGINAL_FPS


static func get_swing_sequence_seconds() -> float:
	return get_swing_recovery_start_seconds() + float(SWING_RECOVERY_FRAMES) / ORIGINAL_FPS


func reset() -> void:
	umbrella_open = false
	umbrella_anim_timer = 0.0
	umbrella_retracting = false
	umbrella_anim_direction = 1
	umbrella_gauge = SHIELD_DURABILITY_MAX
	umbrella_damage_flash_timer = 0.0
	umbrella_hit_pulse_timer = 0.0
	umbrella_swing_active = false
	umbrella_swing_timer = 0.0
	umbrella_swing_direction = 0
	umbrella_recharge_timer = 0.0
	_swing_sound_pending = false
	_last_hit_msec = -100000
	_runtime_perk_modal_pause_started_msec = -1
	_clear_swing_sequence()


func force_close_for_character_skill_lock() -> void:
	# Transform locks replace the character kit.
	# Clear every transient shield surface so it cannot reappear after detransform.
	umbrella_open = false
	umbrella_anim_timer = 0.0
	umbrella_retracting = false
	umbrella_anim_direction = 1
	umbrella_damage_flash_timer = 0.0
	umbrella_hit_pulse_timer = 0.0
	umbrella_swing_active = false
	umbrella_swing_timer = 0.0
	umbrella_swing_direction = 0
	umbrella_recharge_timer = 0.0
	_swing_sound_pending = false
	_last_hit_msec = -100000
	_runtime_perk_modal_pause_started_msec = -1
	_clear_swing_sequence()


func _clear_swing_sequence() -> void:
	_swing_sequence_elapsed = -1.0
	_swing_sequence_direction = 0
	_swing_motion_step = 0.0
	_swing_recover_pre = 0.0
	_swing_recover_main = 0.0
	_swing_visual_direction = 0


func reset_round(_deps: Dictionary = {}) -> void:
	reset()


func pause_runtime_perk_modal_time(current_msec: int) -> void:
	if _runtime_perk_modal_pause_started_msec >= 0 or _last_hit_msec <= 0:
		return
	_runtime_perk_modal_pause_started_msec = maxi(0, current_msec)


func resume_runtime_perk_modal_time(current_msec: int) -> void:
	if _runtime_perk_modal_pause_started_msec < 0:
		return
	var pause_started_msec: int = _runtime_perk_modal_pause_started_msec
	_runtime_perk_modal_pause_started_msec = -1
	var paused_duration_msec: int = maxi(0, current_msec - pause_started_msec)
	if paused_duration_msec > 0 and _last_hit_msec > 0:
		_last_hit_msec += paused_duration_msec


func update_input(
	delta: float,
	input_snapshot: Dictionary,
	current_msec: int,
	special_gauge: float,
	player_pos: Vector2,
	config: Dictionary,
	deps: Dictionary
) -> Dictionary:
	_last_player_pos = player_pos
	_last_player_size = Vector2(
		max(1.0, float(config.get("paddle_width", _last_player_size.x))),
		max(1.0, float(config.get("paddle_height", _last_player_size.y)))
	)
	if deps.get("audio", null) != null:
		_audio_ref = deps.get("audio", null)
	var input_locked: bool = bool(config.get("player_skill_input_locked", false))
	if input_locked:
		if bool(config.get("horn_strawberry_skill_input_locked", false)):
			force_close_for_character_skill_lock()
		_tick_timers(delta)
		return _build_owner_snapshot(special_gauge)

	var swing_direction: int = int(input_snapshot.get("blacksmith_swing_direction", 0))
	# Original parity: the swing reads the HELD action (space_pressed_raw) with one
	# exclusive horizontal direction.
	var swing_input_now: bool = swing_direction != 0 and (
		bool(input_snapshot.get("action_pressed", false))
		or bool(input_snapshot.get("action_just_pressed", false))
	)
	var skill_edge_started := false
	if bool(input_snapshot.get("up_just_pressed", false)):
		if umbrella_open or umbrella_retracting:
			# Original parity: manual fold input is ignored until the deploy
			# animation finishes (anim_timer == 0 gate in pingfighter.py).
			# Accepting it mid-open would snap the fold timer to a mismatched
			# ratio and visibly teleport the shield pose.
			# 환격전 (user 2026-10-06 "벼락방패는 스윙하는 동안 혹은 스윙이 끝나고 난 뒤에도
			# 즉시 벼락방패를 접을 수 있게"): the original also refused the fold during a held
			# swing chord, a 10-frame chord buffer, the swing, and its cooldown / post-lag
			# (request_blacksmith_umbrella_close refused during rolling stun). Now ↑ folds
			# through all of them. Only a ↑ on the frame a held chord starts a NEW swing still
			# counts as that swing (a diagonal pad stick reads → and ↑ together).
			if is_guard_ready() and not (swing_input_now and not is_swing_sequence_active()):
				_call_off_swing_before_lunge()
				_start_close(deps)
		else:
			# No shield gauge in 환격전 (user 2026-10-04): the deploy is never
			# refused. The original refused it at 0 durability with a flash.
			_start_open(deps)
			skill_edge_started = true

	_tick_timers(delta)
	if is_guard_ready() and swing_input_now and not is_swing_sequence_active():
		_start_swing(swing_direction, current_msec, deps)
		skill_edge_started = true
	var input_result: Dictionary = _build_owner_snapshot(special_gauge)
	if skill_edge_started:
		# 융합 스킬-사용 에지: 개방 시작·스윙 시작 프레임만 발행한다.
		# 접기(_start_close)와 전개 유지 프레임은 스킬 사용이 아니다.
		input_result["activated"] = true
		input_result["activated_skill"] = "thor_shield"
	return input_result


func update_effects(_fps_scale: float, context: Dictionary = {}, _deps: Dictionary = {}) -> Dictionary:
	# Timers tick ONLY on the player-control path (update_input). The normal
	# frame flow calls BOTH update_player_control and update_effects every
	# physics frame, so ticking here too ran every animation at double speed
	# (nominal 0.70s deploy finished in ~0.35s). Modal pause branches that run
	# update_effects alone intentionally freeze the shield, matching the
	# original game's frozen main loop during modals.
	_last_player_pos = _get_vector2(context, "player_pos", _last_player_pos)
	_last_player_size = _get_vector2(context, "player_paddle_size", _last_player_size)
	return _build_owner_snapshot(float(context.get("special_gauge", 0.0)))


func needs_effect_update() -> bool:
	return has_visible_effects() or umbrella_damage_flash_timer > 0.0 or umbrella_hit_pulse_timer > 0.0


func has_visible_effects() -> bool:
	# damage_flash included so an impact flash that outlives the guard (a
	# block in the fold's last frames) still renders instead of existing only
	# as state.
	return (
		get_open_ratio() > 0.01
		or umbrella_swing_active
		or umbrella_hit_pulse_timer > 0.0
		or umbrella_damage_flash_timer > 0.0
	)


func is_guard_active() -> bool:
	return (
		umbrella_open
		or (umbrella_retracting and umbrella_anim_timer > 0.0)
	)


func is_guard_ready() -> bool:
	return umbrella_open and not umbrella_retracting and umbrella_anim_timer <= 0.0


func blocks_dash() -> bool:
	# Original parity: umbrella_lock_active (deploy / fold animation) and
	# umbrella_action_block (raised guard, swing) clear down_pressed, so 벼리
	# cannot dash (활주) from the deploy press to the fold's last tick.
	# umbrella_open stays true through the whole fold.
	return umbrella_open


func get_player_speed_multiplier() -> float:
	# Original parity: the paddle is fully rooted while the deploy / retract
	# animation runs (umbrella_lock_active zeroed current_speed); the 25%
	# guard crawl applies only once fully deployed.
	if umbrella_anim_timer > 0.0 and (umbrella_open or umbrella_retracting):
		return 0.0
	return MOVE_MULTIPLIER if is_guard_active() else 1.0


## The raised plate for falling pickups: the ball's oriented box ({center, axis_right,
## half_size}) plus "half_thickness_profile", the drawn lens' half thickness at
## PICKUP_PROFILE_SAMPLES even steps along its length; {} while the guard is down. User
## 2026-10-05: 무혼 falling on the raised 벼락방패 bounces off it, so 벼리 has to lower the
## shield to collect it (StarpointDropMotionState.update_drop).
func get_pickup_plate_box(context: Dictionary = {}) -> Dictionary:
	if not is_guard_active():
		return {}
	if not context.is_empty():
		_last_player_pos = _get_vector2(context, "player_pos", _last_player_pos)
		_last_player_size = _get_vector2(context, "player_paddle_size", _last_player_size)
	var box: Dictionary = _get_shield_box()
	var draw_size: Vector2 = box["draw_size"]
	var edges: PackedFloat32Array = get_plate_slice_edges(draw_size.x, draw_size.y)
	var row_scale: float = draw_size.y / PLATE_TEXTURE_SIZE.y
	var profile := PackedFloat32Array()
	profile.resize(PICKUP_PROFILE_SAMPLES)
	var slice := 0
	for i in range(PICKUP_PROFILE_SAMPLES):
		var x: float = draw_size.x * float(i) / float(PICKUP_PROFILE_SAMPLES - 1)
		while slice < PLATE_SLICE_U.size() - 2 and x > edges[slice + 1]:
			slice += 1
		var span: float = maxf(0.0001, edges[slice + 1] - edges[slice])
		var u: float = lerpf(float(PLATE_SLICE_U[slice]), float(PLATE_SLICE_U[slice + 1]), clampf((x - edges[slice]) / span, 0.0, 1.0))
		var t: float = clampf(u, 0.0, 1.0) * float(PLATE_HALF_THICKNESS_TEXTURE_PX.size() - 1)
		var index: int = mini(int(t), PLATE_HALF_THICKNESS_TEXTURE_PX.size() - 2)
		profile[i] = lerpf(float(PLATE_HALF_THICKNESS_TEXTURE_PX[index]), float(PLATE_HALF_THICKNESS_TEXTURE_PX[index + 1]), t - float(index)) * row_scale
	box["half_thickness_profile"] = profile
	return box


func get_ball_collision_context(context: Dictionary = {}) -> Dictionary:
	if not context.is_empty():
		_last_player_pos = _get_vector2(context, "player_pos", _last_player_pos)
		_last_player_size = _get_vector2(context, "player_paddle_size", _last_player_size)
	if not is_guard_active():
		return {}
	var box: Dictionary = _get_shield_box()
	var rect: Rect2 = _get_shield_box_bounds(box)
	var open_ratio: float = get_open_ratio()
	return {
		"blacksmith_thor_shield_active": true,
		# The rect only bounds the drawn plate (broad phase). Tilted it balloons (a 64
		# degree swing makes it ~5x taller than the plate), so the ball detector judges
		# the plate itself: this oriented box (center, unit long axis, half length /
		# half visible thickness). User 2026-10-04: the swing hit range ballooned.
		"blacksmith_thor_shield_rect": rect,
		"blacksmith_thor_shield_box_center": box["center"],
		"blacksmith_thor_shield_box_axis": box["axis_right"],
		"blacksmith_thor_shield_box_half": box["half_size"],
		"blacksmith_thor_shield_paddle_w": rect.size.x,
		# Deploying or folding, the plate is still (or again) the small shield at her side, so
		# her body guards too until it is fully spread (user 2026-10-05, the original guard
		# rect covered her from the activation frame; see ball_motion_collision_detector).
		"blacksmith_thor_shield_body_guard": umbrella_anim_timer > 0.0,
		"blacksmith_umbrella_open": umbrella_open,
		"blacksmith_umbrella_anim_timer": umbrella_anim_timer,
		"blacksmith_umbrella_retracting": umbrella_retracting,
		"blacksmith_umbrella_anim_direction": umbrella_anim_direction,
		"blacksmith_umbrella_open_ratio": open_ratio,
		"blacksmith_thor_shield_open_ratio": open_ratio,
		"blacksmith_umbrella_raise_amount": get_raise_amount(),
		"blacksmith_umbrella_shield_open_amount": get_shield_open_amount(),
		"blacksmith_umbrella_visual_state": get_visual_state(),
		"blacksmith_umbrella_folded": is_folded(),
		"blacksmith_umbrella_deployed": is_deployed(),
		"blacksmith_umbrella_swing_active": umbrella_swing_active,
		"blacksmith_umbrella_gauge": umbrella_gauge,
		"blacksmith_umbrella_gauge_gain": SHIELD_GAUGE_GAIN,
	}


func notify_ball_hit(
	ball_pos: Vector2,
	ball_vel: Vector2,
	gauge_before_player_hit: float,
	gauge_after_player_hit: float,
	context: Dictionary,
	deps: Dictionary
) -> Dictionary:
	var current_msec: int = int(context.get("current_msec", Time.get_ticks_msec()))
	# Original parity (pingfighter.py shield_guarding block): guard FEEDBACK —
	# block sound, impact pulse, knockback suppression, special-gauge gain —
	# runs on EVERY shield contact. Early-returning on a cooldown here dropped
	# suppress_paddle_hit_knockback too, so rapid re-contacts felt a raw paddle
	# knockback through the shield.
	# No shield gauge in 환격전 (user 2026-10-04): the original spent one of 5
	# durability points per debounced boss ball and force-folded at 0. Only the
	# impact flash keeps that debounce: 0.5s, and never for a ball the player
	# hit last (the frame context captures the pre-contact hitter, since
	# register_rally_feedback stamps "player" only after this handler).
	umbrella_hit_pulse_timer = HIT_PULSE_SECONDS
	var last_hit_by: String = str(context.get("last_hit_by", ""))
	if current_msec - _last_hit_msec >= HIT_COOLDOWN_MSEC and last_hit_by != "player":
		_last_hit_msec = current_msec
		umbrella_damage_flash_timer = DAMAGE_FLASH_SECONDS
	var gauge_max: float = max(1.0, float(context.get("gauge_max", context.get("special_gauge_max", 500.0))))
	var next_special_gauge: float = max(
		gauge_after_player_hit,
		min(gauge_max, gauge_before_player_hit + _get_effective_gauge_gain(context))
	)
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_thor_shield_block"):
		audio.play_thor_shield_block()
	elif audio != null and audio.has_method("play_wall_hit"):
		audio.play_wall_hit(max(8.0, abs(ball_vel.y)))
	var feedback: Object = deps.get("feedback", null)
	if feedback != null and feedback.has_method("max_screen_shake"):
		feedback.max_screen_shake(0.018, 0.55)
	var result: Dictionary = _build_owner_snapshot(next_special_gauge)
	result["blacksmith_thor_shield_hit"] = true
	result["blacksmith_thor_shield_hit_pos"] = ball_pos
	result["suppress_paddle_hit_knockback"] = true
	result["paddle_hit_pulse_kind"] = "blacksmith_thor_shield"
	result["paddle_hit_pulse_intensity"] = 0.74
	return result


func draw(canvas: CanvasItem, shake_offset: Vector2, draw_context: Dictionary = {}) -> void:
	if canvas == null or not has_visible_effects():
		return
	var stretch_texture: Texture2D = null
	var stretch_texture_variant: Variant = draw_context.get("blacksmith_thor_shield_stretch_texture", null)
	if stretch_texture_variant is Texture2D:
		stretch_texture = stretch_texture_variant
	var flash: float = clamp(umbrella_damage_flash_timer / DAMAGE_FLASH_SECONDS, 0.0, 1.0)
	var pulse: float = clamp(umbrella_hit_pulse_timer / HIT_PULSE_SECONDS, 0.0, 1.0)
	var raise_amount: float = get_raise_amount()
	var open_amount: float = get_shield_open_amount()
	var visual_scale: float = max(0.72, _last_player_size.x / VISUAL_REFERENCE_PADDLE_WIDTH)
	var pivot: Vector2 = _last_player_pos + Vector2(_last_player_size.x * 0.5, 8.0) + shake_offset
	var direction := Vector2(0.0, -1.0)
	var axis_right := Vector2(1.0, 0.0)
	var axis_down := Vector2(0.0, 1.0)
	var swing_pre_blend: float = _get_swing_pre_blend()
	var swing_main_blend: float = _get_swing_main_blend()
	var swing_dir: float = -1.0 if umbrella_swing_direction < 0 else 1.0
	var close_factor: float = 1.0 - open_amount
	var tilt_angle: float = pow(close_factor, 0.6) * deg_to_rad(VISUAL_CLOSED_TILT_DEGREES)
	if swing_pre_blend > 0.0 and swing_main_blend <= 0.0:
		tilt_angle -= swing_pre_blend * deg_to_rad(35.0) * swing_dir
	if swing_main_blend > 0.0:
		tilt_angle += (swing_pre_blend * 0.5 + swing_main_blend) * deg_to_rad(80.0) * swing_dir
	if abs(tilt_angle) > 0.0001:
		var cos_t: float = cos(tilt_angle)
		var sin_t: float = sin(tilt_angle)
		var rotated_right: Vector2 = axis_right * cos_t - axis_down * sin_t
		var rotated_down: Vector2 = axis_right * sin_t + axis_down * cos_t
		if rotated_right.length_squared() > 0.000001:
			axis_right = rotated_right.normalized()
		if rotated_down.length_squared() > 0.000001:
			axis_down = rotated_down.normalized()

	var forward_offset: float = (
		VISUAL_FORWARD_BASE * (0.25 + raise_amount * 0.75)
		+ open_amount * VISUAL_FORWARD_OPEN_BONUS
		- close_factor * VISUAL_FOLDED_BACK_OFFSET
	) * visual_scale
	var swing_bias: float = close_factor * 14.0 * swing_dir * visual_scale
	var vertical_bias := 0.0
	if swing_main_blend > 0.0:
		swing_bias = (close_factor * 14.0 - (24.0 * swing_pre_blend + 50.0 * swing_main_blend)) * swing_dir * visual_scale
		vertical_bias = (-6.0 * swing_pre_blend + 24.0 * swing_main_blend) * visual_scale
	elif swing_pre_blend > 0.0:
		swing_bias = (close_factor * 14.0 + 18.0 * swing_pre_blend) * swing_dir * visual_scale
		vertical_bias = -10.0 * swing_pre_blend * visual_scale
	var shield_width: float = (
		VISUAL_FOLDED_WIDTH
		+ open_amount * VISUAL_OPEN_WIDTH_BONUS
	) * visual_scale * (1.0 + 0.18 * swing_main_blend)
	var shield_height: float = (
		VISUAL_FOLDED_HEIGHT
		+ open_amount * VISUAL_OPEN_HEIGHT_BONUS
	) * visual_scale * (1.0 + 0.22 * swing_pre_blend + 0.35 * swing_main_blend)
	var shield_center: Vector2 = pivot + direction * forward_offset + axis_right * swing_bias + axis_down * vertical_bias
	# The stretch-shield PNG is the only shield body now (the procedural canopy
	# fallback was intentionally removed after the "회색 캐노피" regression). Gate the
	# draw on the stretch texture itself, NOT on the overhead deploy sheet: the deploy
	# sheet is a separate player-overlay animation, and coupling the body render to it
	# silently hid the shield whenever the stretch texture was absent from the runtime
	# texture cache. If the stretch art is missing there is no body to draw, so bail
	# before the accent arcs to avoid orphaned glints with no shield behind them.
	if stretch_texture == null:
		return
	var integrated_metrics: Dictionary = _get_integrated_thor_shield_overlay_metrics(shake_offset)
	shield_center = _get_vector2(integrated_metrics, "shield_center", shield_center)
	axis_right = _get_vector2(integrated_metrics, "axis_right", axis_right)
	axis_down = _get_vector2(integrated_metrics, "axis_down", axis_down)
	shield_width = max(1.0, float(integrated_metrics.get("shield_width", shield_width)))
	shield_height = max(1.0, float(integrated_metrics.get("shield_height", shield_height)))
	_draw_integrated_thor_shield_stretch_texture(canvas, integrated_metrics, stretch_texture, flash, pulse)
	if pulse > 0.0:
		var pulse_color := Color(1.0, 0.88, 0.42, 0.32 * pulse)
		_draw_ellipse_arc(canvas, shield_center, Vector2(shield_width * (0.44 + 0.10 * pulse), shield_height * (0.90 + 0.18 * pulse)), PI, TAU, pulse_color, 3.0)
	# The slash trail belongs to the sweep only; the windup is a silent pull-back.
	var slash_strength: float = sin(PI * clamp(swing_main_blend, 0.0, 1.0)) if umbrella_swing_active else 0.0
	if slash_strength > 0.01:
		var slash_center := shield_center + axis_right * (swing_dir * shield_width * 0.30) - axis_down * (shield_height * 0.22)
		var slash_radius := Vector2(shield_width * 0.40, shield_height * 0.92)
		_draw_ellipse_arc(canvas, slash_center, slash_radius, PI * 1.05, PI * 1.95, Color(1.0, 0.88, 0.40, 0.58 * slash_strength), 4.0)
		_draw_ellipse_arc(canvas, slash_center, slash_radius * 0.72, PI * 1.08, PI * 1.92, Color(0.58, 0.86, 1.0, 0.28 * slash_strength), 2.0)


func get_open_ratio() -> float:
	if umbrella_retracting:
		return clamp(umbrella_anim_timer / ANIM_SECONDS, 0.0, 1.0)
	if umbrella_open:
		if umbrella_anim_timer <= 0.0:
			return 1.0
		return clamp(1.0 - umbrella_anim_timer / ANIM_SECONDS, 0.0, 1.0)
	return 0.0


func get_raise_amount() -> float:
	return clamp(get_open_ratio() / ORIGINAL_RAISE_DONE_RATIO, 0.0, 1.0)


func get_shield_open_amount() -> float:
	return clamp((get_open_ratio() - ORIGINAL_OPEN_START_RATIO) / ORIGINAL_OPEN_SPAN_RATIO, 0.0, 1.0)


func get_visual_state() -> String:
	if umbrella_swing_active:
		return "swinging"
	if umbrella_retracting:
		return "closing"
	if umbrella_open and umbrella_anim_timer > 0.0:
		return "opening"
	if umbrella_open:
		return "open"
	return "closed"


func is_folded() -> bool:
	return not umbrella_open and not umbrella_retracting and get_open_ratio() <= 0.01


func is_deployed() -> bool:
	return umbrella_open and not umbrella_retracting and get_open_ratio() >= 0.99


func get_swing_ratio() -> float:
	if not umbrella_swing_active:
		return 0.0
	var total: float = SWING_PREP_SECONDS + SWING_MAIN_SECONDS
	return clamp(1.0 - umbrella_swing_timer / total, 0.0, 1.0)


func get_snapshot() -> Dictionary:
	return _build_owner_snapshot(0.0)


func _tick_timers(delta: float) -> void:
	if umbrella_anim_timer > 0.0:
		umbrella_anim_timer = max(0.0, umbrella_anim_timer - delta)
		if umbrella_anim_timer <= 0.0 and umbrella_retracting:
			umbrella_open = false
			umbrella_retracting = false
			umbrella_anim_direction = 1
	if umbrella_swing_active:
		umbrella_swing_timer = max(0.0, umbrella_swing_timer - delta)
		if _swing_sound_pending and get_swing_ratio() >= 0.5:
			# Original parity: swing.wav fires at the main-swing phase after
			# the 0.5s prep, not at input time.
			_swing_sound_pending = false
			_play_audio({}, "play_thor_shield_swing")
		if umbrella_swing_timer <= 0.0:
			umbrella_swing_active = false
			umbrella_swing_direction = 0
			_swing_sound_pending = false
	if umbrella_swing_active:
		_swing_recover_pre = _get_swing_pre_blend()
		_swing_recover_main = _get_swing_main_blend()
	elif _swing_recover_pre > 0.0 or _swing_recover_main > 0.0:
		# Ease the shield from the end of the sweep back to the guard pose.
		var damp: float = pow(SWING_RECOVER_DAMP, delta * ORIGINAL_FPS)
		_swing_recover_pre = 0.0 if _swing_recover_pre * damp < 0.01 else _swing_recover_pre * damp
		_swing_recover_main = 0.0 if _swing_recover_main * damp < 0.01 else _swing_recover_main * damp
	if not umbrella_swing_active and _swing_recover_pre <= 0.0 and _swing_recover_main <= 0.0:
		_swing_visual_direction = 0
	if _swing_sequence_elapsed >= 0.0 and delta > 0.0:
		var previous_elapsed: float = _swing_sequence_elapsed
		_swing_sequence_elapsed += delta
		_swing_motion_step += (
			get_swing_motion_offset_at(_swing_sequence_elapsed)
			- get_swing_motion_offset_at(previous_elapsed)
		) * float(_swing_sequence_direction)
		if _swing_sequence_elapsed >= get_swing_sequence_seconds():
			_swing_sequence_elapsed = -1.0
			_swing_sequence_direction = 0
	if umbrella_damage_flash_timer > 0.0:
		umbrella_damage_flash_timer = max(0.0, umbrella_damage_flash_timer - delta)
	if umbrella_hit_pulse_timer > 0.0:
		umbrella_hit_pulse_timer = max(0.0, umbrella_hit_pulse_timer - delta)
	if umbrella_gauge != SHIELD_DURABILITY_MAX:
		# No shield gauge in 환격전 (user 2026-10-04). A lower value can only
		# come from an older tower checkpoint; pin it so no stale crack is drawn.
		umbrella_gauge = SHIELD_DURABILITY_MAX
		umbrella_recharge_timer = 0.0


func _start_open(deps: Dictionary = {}) -> void:
	umbrella_open = true
	umbrella_retracting = false
	umbrella_anim_direction = 1
	umbrella_anim_timer = ANIM_SECONDS
	umbrella_recharge_timer = 0.0
	_play_audio(deps, "play_thor_shield_open")


func _start_close(deps: Dictionary = {}) -> void:
	if not umbrella_open or umbrella_retracting:
		return
	# Fold from the CURRENT open ratio: while retracting, get_open_ratio() is
	# timer / ANIM_SECONDS, so seeding the timer with ratio * ANIM_SECONDS keeps
	# the pose continuous even on a close that lands before the deploy animation
	# finished (the old durability fold did that). Seeding the full ANIM_SECONDS
	# here snapped a partially-open shield to fully-open before folding.
	var close_ratio: float = get_open_ratio()
	umbrella_swing_active = false
	umbrella_swing_timer = 0.0
	umbrella_swing_direction = 0
	_swing_sound_pending = false
	if close_ratio <= 0.01:
		# Barely open: closing "up" to the grace floor would nudge the pose
		# FORWARD before folding. Just snap shut.
		umbrella_open = false
		umbrella_retracting = false
		umbrella_anim_direction = 1
		umbrella_anim_timer = 0.0
		_play_audio(deps, "play_thor_shield_close")
		return
	umbrella_open = true
	umbrella_retracting = true
	umbrella_anim_direction = -1
	umbrella_anim_timer = ANIM_SECONDS * close_ratio
	_play_audio(deps, "play_thor_shield_close")


func _start_swing(direction: int, _current_msec: int, _deps: Dictionary) -> void:
	umbrella_swing_active = true
	umbrella_swing_timer = SWING_PREP_SECONDS + SWING_MAIN_SECONDS
	umbrella_swing_direction = direction
	_swing_sound_pending = true
	_swing_visual_direction = direction
	# One clock drives the windup backstep, the dash, the slide, the cooldown,
	# and the post-lag, so the body travel stays locked to the shield swing.
	_swing_sequence_elapsed = 0.0
	_swing_sequence_direction = 1 if direction > 0 else -1
	_swing_motion_step = 0.0


func is_swing_sequence_active() -> bool:
	return _swing_sequence_elapsed >= 0.0


# The windup backstep runs until the forward ramp toward the dash begins (original frame
# 24 of the 30-frame delay, SWING_DASH_WINDUP_SHARE).
static func get_swing_lunge_start_seconds() -> float:
	return float(SWING_DASH_DELAY_FRAMES) * SWING_DASH_WINDUP_SHARE / ORIGINAL_FPS


# A fold before the lunge calls the swing off: 벼리 stays where the backstep left her and
# no dash or post-lag follows. Once the lunge has started, the fold leaves the dash, the
# slide, and the post-lag running. The pose blends relax back to the guard pose either way.
func _call_off_swing_before_lunge() -> void:
	if is_swing_sequence_active() and _swing_sequence_elapsed < get_swing_lunge_start_seconds():
		_swing_sequence_elapsed = -1.0
		_swing_sequence_direction = 0
		_swing_motion_step = 0.0


func is_swing_recovery_locked() -> bool:
	# Original parity: after the slide the swing leaves the same 0.5s post-lag as
	# a dash (rolling_stun_timer) — no steering, dashing, or swinging. Folding is
	# allowed (환격전, user 2026-10-06).
	return (
		_swing_sequence_elapsed >= get_swing_recovery_start_seconds()
		and _swing_sequence_elapsed < get_swing_sequence_seconds()
	)


func consume_swing_motion_step() -> float:
	# Horizontal travel the swing sequence produced since the last read. The
	# player controller adds it after normal movement and clamps to the field.
	var step: float = _swing_motion_step
	_swing_motion_step = 0.0
	return step


func should_brake_guard_turn(input_direction: float, player_speed: float) -> bool:
	# Reversing while the shield is up brakes with plain deceleration: no
	# instant turn and no reverse acceleration until the old speed has nearly
	# stopped (original umbrella_turn_blocked path).
	if not is_guard_active() or umbrella_anim_timer > 0.0:
		return false
	if absf(input_direction) < 0.5 or absf(player_speed) <= GUARD_TURN_SPEED_EPSILON:
		return false
	return signf(input_direction) != signf(player_speed)


func _play_audio(deps: Dictionary, method: String) -> void:
	var audio: Object = deps.get("audio", null)
	if audio == null:
		audio = _audio_ref
	if audio != null and audio.has_method(method):
		audio.call(method)


func _get_shield_rect() -> Rect2:
	return _get_shield_box_bounds(_get_shield_box())


func _get_shield_box() -> Dictionary:
	# The visible plate as an oriented box, from the SAME integrated overlay metrics
	# that draw() renders the stretch-shield PNG with, so the judged shape tracks the
	# visible shield (position, length, tilt, swing) exactly. Previously the rect came
	# from an independent paddle-baseline formula (BASE_SHIELD_* at player_pos.y+8)
	# while the art is drawn lifted overhead, so the hitbox sat ~120px below the
	# picture. No shake offset: the hitbox should not jitter with screen shake even
	# though the art does. The plate PNG's visible band (rows 30-162 of 192) is
	# centred, so the box is centred on the drawn quad.
	var metrics: Dictionary = _get_integrated_thor_shield_overlay_metrics()
	var center: Vector2 = _get_vector2(
		metrics,
		"shield_center",
		_last_player_pos + Vector2(_last_player_size.x * 0.5, 8.0)
	)
	var draw_width: float = max(18.0, float(metrics.get("shield_width", BASE_SHIELD_WIDTH)))
	var draw_height: float = max(18.0, float(metrics.get("shield_height", BASE_SHIELD_HEIGHT)))
	var visible_height: float = max(18.0, draw_height * INTEGRATED_STRETCH_VISIBLE_HEIGHT_RATIO)
	return {
		"center": center,
		"axis_right": _get_vector2(metrics, "axis_right", Vector2(1.0, 0.0)).normalized(),
		"half_size": Vector2(draw_width * 0.5, visible_height * 0.5),
		"draw_size": Vector2(draw_width, draw_height),
	}


static func _get_shield_box_bounds(box: Dictionary) -> Rect2:
	# Axis-aligned bound of the oriented plate box (up to ~95 degrees tilted while
	# folding, up to 64 degrees in the swing). At full deploy the tilt is ~0 and this
	# is the plain width x visible-height rect.
	var axis_right: Vector2 = box["axis_right"]
	var axis_down := Vector2(-axis_right.y, axis_right.x)
	var half: Vector2 = box["half_size"]
	var half_extent := Vector2(
		absf(axis_right.x) * half.x + absf(axis_down.x) * half.y,
		absf(axis_right.y) * half.x + absf(axis_down.y) * half.y
	)
	var center: Vector2 = box["center"]
	return Rect2(center - half_extent, half_extent * 2.0)


func _get_effective_gauge_gain(context: Dictionary) -> float:
	return max(0.0, float(context.get("blacksmith_umbrella_gauge_gain", SHIELD_GAUGE_GAIN)))


func _build_owner_snapshot(special_gauge: float) -> Dictionary:
	var open_ratio: float = get_open_ratio()
	return {
		"special_gauge": special_gauge,
		"blacksmith_umbrella_open": umbrella_open,
		"blacksmith_umbrella_anim_timer": umbrella_anim_timer,
		"blacksmith_umbrella_retracting": umbrella_retracting,
		"blacksmith_umbrella_anim_direction": umbrella_anim_direction,
		"blacksmith_umbrella_open_ratio": open_ratio,
		"blacksmith_thor_shield_open_ratio": open_ratio,
		"blacksmith_umbrella_raise_amount": get_raise_amount(),
		"blacksmith_umbrella_shield_open_amount": get_shield_open_amount(),
		"blacksmith_umbrella_visual_state": get_visual_state(),
		"blacksmith_umbrella_folded": is_folded(),
		"blacksmith_umbrella_deployed": is_deployed(),
		"blacksmith_umbrella_swing_active": umbrella_swing_active,
		"blacksmith_umbrella_swing_direction": umbrella_swing_direction,
		"blacksmith_umbrella_swing_timer": umbrella_swing_timer,
		"blacksmith_umbrella_gauge": umbrella_gauge,
		"blacksmith_umbrella_gauge_max": SHIELD_DURABILITY_MAX,
		"blacksmith_umbrella_gauge_gain": SHIELD_GAUGE_GAIN,
		"blacksmith_umbrella_damage_flash_timer": umbrella_damage_flash_timer,
		"blacksmith_umbrella_hit_pulse_timer": umbrella_hit_pulse_timer,
	}


func _draw_original_thor_shield_plate(
	canvas: CanvasItem,
	shield_center: Vector2,
	axis_right: Vector2,
	axis_down: Vector2,
	shield_width: float,
	shield_height: float,
	open_amount: float,
	flash: float,
	pulse: float,
	progress: float
) -> void:
	var outline_local: Array[Vector2] = _build_shield_outline_local(shield_width, shield_height, open_amount)
	var outline_world: PackedVector2Array = _local_points_to_world(outline_local, shield_center, axis_right, axis_down)
	var base_color: Color = _rgb(132.0 + 12.0 * open_amount, 118.0 + 18.0 * open_amount, 102.0 + 20.0 * open_amount, 220.0 + 20.0 * pulse)
	var shadow_color: Color = _rgb(82.0 + 8.0 * open_amount, 68.0 + 10.0 * open_amount, 54.0 + 12.0 * open_amount, 238.0)
	var highlight_color: Color = _rgb(164.0 + 8.0 * open_amount, 150.0 + 12.0 * open_amount, 134.0 + 16.0 * open_amount, 235.0)
	var flash_color := Color(1.0, 0.84, 0.50, 0.95)
	base_color = base_color.lerp(flash_color, flash * 0.55)
	shadow_color = shadow_color.lerp(Color(1.0, 0.78, 0.40, 1.0), flash * 0.45)
	highlight_color = highlight_color.lerp(Color(1.0, 0.95, 0.78, 1.0), flash * 0.65)
	for layer in range(2):
		var layer_ratio: float = float(layer) / 2.0
		var layer_points: PackedVector2Array = _scaled_local_points_to_world(
			outline_local,
			shield_center,
			axis_right,
			axis_down,
			1.0 - float(layer) * 0.018,
			1.0 - float(layer) * 0.035
		)
		canvas.draw_colored_polygon(layer_points, base_color.lerp(highlight_color, layer_ratio))
	_draw_closed_polyline(canvas, outline_world, shadow_color, 4.0)
	var inner_outline: PackedVector2Array = _scaled_local_points_to_world(outline_local, shield_center, axis_right, axis_down, 0.95, 0.90)
	_draw_closed_polyline(canvas, inner_outline, _rgb(188.0, 174.0, 158.0, 220.0), 2.0)
	_draw_shield_bands(canvas, shield_center, axis_right, axis_down, shield_width, shield_height, open_amount, flash)
	_draw_shield_runes(canvas, shield_center, axis_right, axis_down, shield_width, shield_height, open_amount, progress)
	_draw_shield_rivets(canvas, shield_center, axis_right, axis_down, shield_width, shield_height, open_amount)
	_draw_shield_straps(canvas, shield_center, axis_right, axis_down, shield_width, shield_height)
	_draw_shield_hammer_ornament(canvas, shield_center, axis_right, axis_down, shield_width, shield_height, open_amount, flash)
	_draw_shield_damage_cracks(canvas, shield_center, axis_right, axis_down, shield_width, shield_height, flash)


func _get_integrated_thor_shield_overlay_metrics(shake_offset: Vector2 = Vector2.ZERO) -> Dictionary:
	var progress: float = get_open_ratio()
	var raise_amount: float = get_raise_amount()
	var open_amount: float = get_shield_open_amount()
	var lift: float = _ease_out_cubic(raise_amount)
	var spread: float = smoothstep(0.0, 1.0, open_amount)
	var solid: float = clampf(open_amount / PLATE_SOLID_OPEN_AMOUNT, 0.0, 1.0)
	var visual_scale: float = max(0.72, _last_player_size.x / VISUAL_REFERENCE_PADDLE_WIDTH)
	var pivot: Vector2 = _last_player_pos + Vector2(_last_player_size.x * 0.5, 8.0) + shake_offset
	var swing_blends: Vector2 = _get_swing_visual_blends()
	var swing_pre_blend: float = swing_blends.x
	var swing_main_blend: float = swing_blends.y
	var swing_dir: float = _get_swing_visual_sign()
	# Original swing read: the windup cocks the shield back against the pressed
	# side (low end toward it), the sweep carries it through to that side. One
	# continuous curve joins them so the prep -> sweep seam never jumps.
	var sweep: float = smoothstep(0.0, 1.0, swing_main_blend)
	var axis_right := Vector2(1.0, 0.0)
	var axis_down := Vector2(0.0, 1.0)
	var deploy_pose: Dictionary = _get_deploy_sheet_pose(progress, shake_offset)
	# The folded plate leans along the painted shield of the visible deploy frame
	# when the sheet's profile measured it; otherwise it keeps the fixed lean.
	var closed_tilt_degrees: float = float(deploy_pose.get("painted_tilt_degrees", VISUAL_CLOSED_TILT_DEGREES))
	var tilt_angle: float = pow(1.0 - spread, 0.58) * deg_to_rad(closed_tilt_degrees)
	tilt_angle += deg_to_rad(lerp(
		-SWING_WINDUP_TILT_DEGREES * swing_pre_blend,
		SWING_SWEEP_TILT_DEGREES,
		sweep
	)) * swing_dir
	if abs(tilt_angle) > 0.0001:
		var cos_t: float = cos(tilt_angle)
		var sin_t: float = sin(tilt_angle)
		axis_right = (Vector2(1.0, 0.0) * cos_t - Vector2(0.0, 1.0) * sin_t).normalized()
		axis_down = (Vector2(1.0, 0.0) * sin_t + Vector2(0.0, 1.0) * cos_t).normalized()

	var hand_local: Vector2 = INTEGRATED_STRETCH_HAND_CLOSED.lerp(INTEGRATED_STRETCH_HAND_OPEN, lift)
	var hand_anchor: Vector2 = pivot + hand_local * visual_scale
	if not deploy_pose.is_empty():
		# Ride the sheet's painted shield while it is lifted, then glide onto the
		# guard seat as the plate spreads. Without a profile guard_seat this is the
		# same seat the fixed hand path uses.
		var guard_seat: Vector2 = pivot + (INTEGRATED_STRETCH_HAND_OPEN + INTEGRATED_STRETCH_CENTER_OPEN) * visual_scale
		var profile_seat: Variant = deploy_pose.get("guard_seat", null)
		if profile_seat is Vector2:
			guard_seat = profile_seat
		var seat_center: Vector2 = (deploy_pose["painted_center"] as Vector2).lerp(guard_seat, spread)
		hand_anchor = seat_center - INTEGRATED_STRETCH_CENTER_CLOSED.lerp(INTEGRATED_STRETCH_CENTER_OPEN, spread) * visual_scale
	var windup_offset := Vector2(
		-SWING_WINDUP_PULL * swing_pre_blend * swing_dir,
		SWING_WINDUP_DIP * swing_pre_blend
	)
	var sweep_offset := Vector2(SWING_SWEEP_REACH * swing_dir, -SWING_SWEEP_LIFT)
	hand_anchor += windup_offset.lerp(sweep_offset, sweep) * visual_scale
	var shield_width: float = lerp(
		INTEGRATED_STRETCH_FOLDED_WIDTH,
		INTEGRATED_STRETCH_OPEN_WIDTH,
		spread
	) * visual_scale * (1.0 + 0.12 * swing_main_blend)
	var shield_height: float = lerp(
		INTEGRATED_STRETCH_FOLDED_HEIGHT,
		INTEGRATED_STRETCH_OPEN_HEIGHT,
		spread
	) * visual_scale * (1.0 + 0.12 * swing_pre_blend + 0.22 * swing_main_blend)
	# Narrower than the art's own aspect the plate grows as a whole (a small plate, thin like the
	# original's folded shield, never a squeezed one); from there the plain bands stretch it out.
	shield_height = minf(shield_height, shield_width * PLATE_TEXTURE_SIZE.y / PLATE_TEXTURE_SIZE.x)
	var center_offset: Vector2 = INTEGRATED_STRETCH_CENTER_CLOSED.lerp(
		INTEGRATED_STRETCH_CENTER_OPEN,
		spread
	) * visual_scale
	var shield_center: Vector2 = hand_anchor + center_offset
	return {
		"progress": progress,
		"open_amount": open_amount,
		"spread": spread,
		"solid": solid,
		"visual_scale": visual_scale,
		"shield_center": shield_center,
		"axis_right": axis_right,
		"axis_down": axis_down,
		"shield_width": shield_width,
		"shield_height": shield_height,
		"hand_anchor": hand_anchor,
	}


## Edges (from the plate's left end, along its long axis) of the five plate slices for a
## plate drawn w x h. Ends and emblem scale with the height (the art's aspect) and the two
## plain bands absorb any extra width; at or under the art's aspect it is one uniform stretch.
static func get_plate_slice_edges(w: float, h: float) -> PackedFloat32Array:
	var edges := PackedFloat32Array([0.0])
	var native_width: float = PLATE_TEXTURE_SIZE.x * h / PLATE_TEXTURE_SIZE.y
	var band_extra: float = maxf(0.0, w - native_width) * 0.5
	var scale_width: float = minf(w, native_width)
	for i in range(PLATE_SLICE_U.size() - 1):
		var width: float = (float(PLATE_SLICE_U[i + 1]) - float(PLATE_SLICE_U[i])) * scale_width
		if i in PLATE_STRETCH_SLICES:
			width += band_extra
		edges.append(edges[i] + width)
	return edges


func _draw_integrated_thor_shield_stretch_texture(
	canvas: CanvasItem,
	metrics: Dictionary,
	stretch_texture: Texture2D,
	flash: float,
	pulse: float
) -> void:
	var shield_center: Vector2 = _get_vector2(metrics, "shield_center", Vector2.ZERO)
	var shield_width: float = max(1.0, float(metrics.get("shield_width", 1.0)))
	var shield_height: float = max(1.0, float(metrics.get("shield_height", 1.0)))
	var axis_right: Vector2 = _get_vector2(metrics, "axis_right", Vector2(1.0, 0.0))
	var axis_down: Vector2 = _get_vector2(metrics, "axis_down", Vector2(0.0, 1.0))
	var solid: float = clamp(float(metrics.get("solid", 0.0)), 0.0, 1.0)
	# flash boosts alpha so the deploy-refusal / durability flash reads even on
	# the mostly-transparent folded shield.
	var draw_alpha: float = clamp(0.26 + solid * 0.74 + pulse * 0.10 + flash * 0.35, 0.0, 1.0)
	var tint := Color(1.0, 1.0, 1.0, draw_alpha).lerp(Color(1.0, 0.92, 0.62, draw_alpha), flash * 0.32)
	# Draw the shield PNG along the metrics tilt axes so the folded / closing
	# pose actually leans (VISUAL_CLOSED_TILT_DEGREES) instead of staying an
	# axis-aligned rectangle. Five slices along the long axis (PLATE_SLICE_U): the
	# emblem and pointed ends keep the art's aspect, the plain bands take the extra
	# width; neighbouring slices share their edge points and u, so there is no seam.
	var half_right: Vector2 = axis_right * shield_width * 0.5
	var half_down: Vector2 = axis_down * shield_height * 0.5
	# No grip is drawn: 벼리 holds the plate on both hands, so the old umbrella handle
	# (a rod behind the plate, a gold disc and a hand dot on top) is gone (user 2026-10-05).
	var left_end: Vector2 = shield_center - half_right
	var edges: PackedFloat32Array = get_plate_slice_edges(shield_width, shield_height)
	for corner in range(4):
		_plate_slice_colors[corner] = tint
	for i in range(PLATE_SLICE_U.size() - 1):
		var u0: float = float(PLATE_SLICE_U[i])
		var u1: float = float(PLATE_SLICE_U[i + 1])
		_plate_slice_points[0] = left_end + axis_right * edges[i] - half_down
		_plate_slice_points[1] = left_end + axis_right * edges[i + 1] - half_down
		_plate_slice_points[2] = left_end + axis_right * edges[i + 1] + half_down
		_plate_slice_points[3] = left_end + axis_right * edges[i] + half_down
		_plate_slice_uvs[0] = Vector2(u0, 0.0)
		_plate_slice_uvs[1] = Vector2(u1, 0.0)
		_plate_slice_uvs[2] = Vector2(u1, 1.0)
		_plate_slice_uvs[3] = Vector2(u0, 1.0)
		canvas.draw_primitive(_plate_slice_points, _plate_slice_colors, _plate_slice_uvs, stretch_texture)
	_draw_shield_damage_cracks(
		canvas,
		shield_center,
		axis_right,
		axis_down,
		shield_width * 0.82,
		shield_height * INTEGRATED_STRETCH_VISIBLE_HEIGHT_RATIO,
		flash,
		draw_alpha
	)


func _build_shield_outline_local(shield_width: float, shield_height: float, open_amount: float) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for index in range(SHIELD_OUTLINE_SEGMENTS + 1):
		var t: float = float(index) / float(SHIELD_OUTLINE_SEGMENTS)
		var x: float = (t - 0.5) * shield_width
		var outer_curve: float = 0.5 + 0.15 * open_amount
		var y: float = -sin(t * PI) * shield_height * outer_curve - shield_height * 0.08
		points.append(Vector2(x, y))
	for index in range(SHIELD_OUTLINE_SEGMENTS, -1, -1):
		var t: float = float(index) / float(SHIELD_OUTLINE_SEGMENTS)
		var x: float = (t - 0.5) * shield_width
		var inner_wave: float = 0.08 + 0.28 * open_amount
		var thickness: float = 0.18 + 0.42 * (1.0 - sin(t * PI)) * (0.6 + 0.4 * open_amount)
		var y: float = -sin(t * PI) * shield_height * inner_wave + shield_height * thickness
		points.append(Vector2(x, y))
	return points


func _draw_shield_bands(
	canvas: CanvasItem,
	shield_center: Vector2,
	axis_right: Vector2,
	axis_down: Vector2,
	shield_width: float,
	shield_height: float,
	open_amount: float,
	flash: float
) -> void:
	var band_thickness: float = shield_height * (0.24 + 0.18 * open_amount)
	var upper_points: Array[Vector2] = []
	var lower_points: Array[Vector2] = []
	for index in range(12):
		var t: float = float(index) / 11.0
		var x: float = (t - 0.5) * shield_width * 0.90
		var upper_y: float = -sin(t * PI) * shield_height * 0.5 - shield_height * 0.15 - band_thickness * 0.3
		var thickness: float = 0.25 + 0.45 * (1.0 - sin(t * PI))
		var lower_y: float = -sin(t * PI) * shield_height * 0.05 + shield_height * (thickness - 0.1) + band_thickness * 0.2
		upper_points.append(Vector2(x, upper_y))
		lower_points.append(Vector2((t - 0.5) * shield_width * 0.95, lower_y))
	var upper_color: Color = _rgb(194.0, 170.0, 130.0, 232.0).lerp(Color(1.0, 0.90, 0.55, 0.95), flash * 0.45)
	var lower_color: Color = _rgb(164.0, 140.0, 110.0, 226.0).lerp(Color(1.0, 0.84, 0.48, 0.92), flash * 0.40)
	_draw_local_polyline(canvas, upper_points, shield_center, axis_right, axis_down, upper_color, 5.0)
	_draw_local_polyline(canvas, lower_points, shield_center, axis_right, axis_down, lower_color, 5.0)
	_draw_local_polyline(canvas, upper_points, shield_center, axis_right, axis_down, _rgb(80.0, 68.0, 48.0, 235.0), 2.0)
	_draw_local_polyline(canvas, lower_points, shield_center, axis_right, axis_down, _rgb(70.0, 58.0, 40.0, 235.0), 2.0)


func _draw_shield_runes(
	canvas: CanvasItem,
	shield_center: Vector2,
	axis_right: Vector2,
	axis_down: Vector2,
	shield_width: float,
	shield_height: float,
	open_amount: float,
	progress: float
) -> void:
	var detail_alpha: float = clamp(0.20 + open_amount * 0.80 + progress * 0.18, 0.0, 1.0)
	var time_value: float = float(Time.get_ticks_msec()) / 1000.0
	for rune_index in range(-1, 2):
		var phase_offset: float = float(rune_index) * 0.7
		var pulse_intensity: float = (sin(time_value * 2.0 + phase_offset) + 1.0) * 0.5
		var rune_color: Color = _rgb(210.0, 188.0, 130.0, 165.0 + 80.0 * pulse_intensity).lerp(
			_rgb(255.0, 235.0, 180.0, 245.0),
			pulse_intensity * 0.55
		)
		rune_color.a *= detail_alpha
		var rune_x: float = float(rune_index) * shield_width * 0.22
		var t: float = rune_x / shield_width + 0.5
		var curve_y: float = -sin(t * PI) * shield_height * 0.4
		var top: Vector2 = _to_world(Vector2(rune_x, curve_y - shield_height * 0.25), shield_center, axis_right, axis_down)
		var bottom: Vector2 = _to_world(Vector2(rune_x, curve_y + shield_height * 0.25), shield_center, axis_right, axis_down)
		canvas.draw_line(top, bottom, rune_color, 3.5, true)
		var left_tick: Vector2 = _to_world(Vector2(rune_x - shield_width * 0.05, curve_y), shield_center, axis_right, axis_down)
		var right_tick: Vector2 = _to_world(Vector2(rune_x + shield_width * 0.05, curve_y), shield_center, axis_right, axis_down)
		canvas.draw_line(left_tick, right_tick, rune_color, 2.6, true)


func _draw_shield_rivets(
	canvas: CanvasItem,
	shield_center: Vector2,
	axis_right: Vector2,
	axis_down: Vector2,
	shield_width: float,
	shield_height: float,
	open_amount: float
) -> void:
	var rivet_shadow := _rgb(64.0, 50.0, 34.0, 220.0)
	var rivet_highlight := _rgb(182.0 + 22.0 * open_amount, 160.0 + 20.0 * open_amount, 130.0 + 18.0 * open_amount, 238.0)
	for row in range(2):
		for column in range(4):
			var t: float = float(column) / 3.0
			var x: float = (t - 0.5) * shield_width * 0.8
			var base_curve_y: float = -sin(t * PI) * shield_height * 0.5
			var y: float = base_curve_y + (float(row) - 0.5) * shield_height * 0.7
			var pos: Vector2 = _to_world(Vector2(x, y), shield_center, axis_right, axis_down)
			var radius: float = max(2.2, shield_height * 0.065)
			canvas.draw_circle(pos, radius + 1.0, rivet_shadow)
			canvas.draw_circle(pos, radius, rivet_highlight)


func _draw_shield_straps(
	canvas: CanvasItem,
	shield_center: Vector2,
	axis_right: Vector2,
	axis_down: Vector2,
	shield_width: float,
	shield_height: float
) -> void:
	for side in [-1.0, 1.0]:
		var start_t: float = 0.42 * side + 0.5
		var end_t: float = 0.68 * side + 0.5
		var mid_t: float = (start_t + end_t) * 0.5
		var strap_points: Array[Vector2] = [
			Vector2(-shield_width * 0.42 * side, -sin(start_t * PI) * shield_height * 0.5 + shield_height * 0.35),
			Vector2(-shield_width * 0.55 * side, -sin(mid_t * PI) * shield_height * 0.55),
			Vector2(-shield_width * 0.68 * side, -sin(end_t * PI) * shield_height * 0.6 - shield_height * 0.2),
		]
		_draw_local_polyline(canvas, strap_points, shield_center, axis_right, axis_down, _rgb(96.0, 78.0, 60.0, 220.0), 4.0)


func _draw_shield_hammer_ornament(
	canvas: CanvasItem,
	shield_center: Vector2,
	axis_right: Vector2,
	axis_down: Vector2,
	shield_width: float,
	shield_height: float,
	open_amount: float,
	flash: float
) -> void:
	var hammer_length: float = shield_width * 0.45
	var hammer_thickness: float = max(4.0, shield_height * 0.18)
	var hammer_pts: Array[Vector2] = [
		Vector2(-hammer_length * 0.5, -hammer_thickness * 0.5),
		Vector2(-hammer_length * 0.15, -hammer_thickness * 0.5),
		Vector2(hammer_length * 0.15, -hammer_thickness * 0.5),
		Vector2(hammer_length * 0.5, hammer_thickness * 0.1),
		Vector2(hammer_length * 0.15, hammer_thickness * 0.5),
		Vector2(-hammer_length * 0.15, hammer_thickness * 0.5),
	]
	var shadow_pts: Array[Vector2] = []
	for point in hammer_pts:
		shadow_pts.append(point + Vector2(2.0, 2.0))
	canvas.draw_colored_polygon(_local_points_to_world(shadow_pts, shield_center, axis_right, axis_down), _rgb(70.0, 56.0, 36.0, 210.0))
	canvas.draw_colored_polygon(_local_points_to_world(hammer_pts, shield_center, axis_right, axis_down), _rgb(218.0, 200.0, 152.0, 235.0).lerp(Color(1.0, 0.92, 0.62, 0.96), flash * 0.45))
	_draw_closed_polyline(canvas, _local_points_to_world(hammer_pts, shield_center, axis_right, axis_down), _rgb(90.0, 76.0, 56.0, 230.0), 2.0)
	var shine_pts: Array[Vector2] = [
		Vector2(-hammer_length * 0.38, -hammer_thickness * 0.30),
		Vector2(-hammer_length * 0.10, -hammer_thickness * 0.30),
		Vector2(hammer_length * 0.10, -hammer_thickness * 0.28),
		Vector2(hammer_length * 0.30, 0.0),
	]
	_draw_local_polyline(canvas, shine_pts, shield_center, axis_right, axis_down, _rgb(238.0, 220.0, 172.0, 210.0 + 20.0 * open_amount), 2.0)


func _draw_shield_damage_cracks(
	canvas: CanvasItem,
	shield_center: Vector2,
	axis_right: Vector2,
	axis_down: Vector2,
	shield_width: float,
	shield_height: float,
	flash: float,
	alpha_scale: float = 1.0
) -> void:
	var damage_stage: int = clampi(SHIELD_DURABILITY_MAX - umbrella_gauge, 0, 5)
	if damage_stage <= 0:
		return
	var crack_color: Color = _rgb(186.0 + damage_stage * 6.0, 178.0 + damage_stage * 5.0, 168.0 + damage_stage * 5.0, 230.0).lerp(Color(1.0, 0.96, 0.86, 1.0), flash)
	var crack_shadow := _rgb(58.0, 46.0, 38.0, 230.0)
	# Inherit the shield body's fold-fade so cracks never float darker than the
	# mostly-transparent folded PNG under them.
	crack_color.a *= clamp(alpha_scale, 0.0, 1.0)
	crack_shadow.a *= clamp(alpha_scale, 0.0, 1.0)
	var crack_segments: Array[Array] = [
		[Vector2(-0.14, -0.15), Vector2(-0.03, 0.10)],
		[Vector2(0.08, -0.26), Vector2(0.00, 0.05)],
		[Vector2(-0.02, 0.03), Vector2(0.15, 0.26)],
		[Vector2(0.18, -0.04), Vector2(0.29, 0.12)],
		[Vector2(-0.22, 0.12), Vector2(-0.08, 0.24)],
	]
	var crack_count: int = min(damage_stage, crack_segments.size())
	for index in range(crack_count):
		var segment: Array = crack_segments[index]
		var start_norm: Vector2 = segment[0]
		var end_norm: Vector2 = segment[1]
		var start_pos: Vector2 = _to_world(Vector2(start_norm.x * shield_width, start_norm.y * shield_height), shield_center, axis_right, axis_down)
		var end_pos: Vector2 = _to_world(Vector2(end_norm.x * shield_width, end_norm.y * shield_height), shield_center, axis_right, axis_down)
		canvas.draw_line(start_pos, end_pos, crack_shadow, 3.0, true)
		canvas.draw_line(start_pos, end_pos, crack_color, 1.6, true)


func _get_swing_pre_blend() -> float:
	if not umbrella_swing_active:
		return 0.0
	var swing_ratio: float = get_swing_ratio()
	if swing_ratio < 0.5:
		var prep_ratio: float = clamp(swing_ratio / 0.5, 0.0, 1.0)
		return 1.0 - pow(1.0 - prep_ratio, 3.0)
	return 1.0


func _get_swing_main_blend() -> float:
	if not umbrella_swing_active:
		return 0.0
	return clamp((get_swing_ratio() - 0.5) / 0.5, 0.0, 1.0)


func _get_deploy_sheet_pose(progress: float, shake_offset: Vector2) -> Dictionary:
	# World positions for the deploy frame the actor renderer is showing:
	# painted_center (always), guard_seat and painted_tilt_degrees (only when the
	# profile measured them).
	# Empty when the active deploy sheet has no pose profile.
	var profile: Dictionary = DEPLOY_SHEET_POSE_PROFILES.get(
		BlacksmithSpritePaths.BLACKSMITH_PLAYER_THOR_SHIELD_DEPLOY_SHEET_PATH,
		{}
	)
	var centers: Array = profile.get("shield_centers", [])
	if centers.is_empty():
		return {}
	var frame: int = clampi(int(round(clampf(progress, 0.0, 1.0) * float(centers.size() - 1))), 0, centers.size() - 1)
	var draw_size: float = SPRITE_DRAW_SIZE * max(1.0, _last_player_size.x / VISUAL_REFERENCE_PADDLE_WIDTH)
	var cell_scale: float = draw_size / float(profile.get("cell_size", 160.0))
	var sprite_top_left := Vector2(
		_last_player_pos.x + _last_player_size.x * 0.5 - draw_size * 0.5,
		_last_player_pos.y + _last_player_size.y + SPRITE_BASELINE_DROP - draw_size
	) + shake_offset
	var pose := {"painted_center": sprite_top_left + (centers[frame] as Vector2) * cell_scale}
	var guard_seat_cell: Variant = profile.get("guard_seat", null)
	if guard_seat_cell is Vector2:
		pose["guard_seat"] = sprite_top_left + (guard_seat_cell as Vector2) * cell_scale
	var tilts: Array = profile.get("shield_tilts", [])
	if tilts.size() == centers.size():
		pose["painted_tilt_degrees"] = float(tilts[frame])
	return pose


func _get_swing_visual_blends() -> Vector2:
	# Live swing blends while swinging, then the relaxing recover blends so the
	# shield eases back to the guard pose instead of snapping.
	if umbrella_swing_active:
		return Vector2(_get_swing_pre_blend(), _get_swing_main_blend())
	return Vector2(_swing_recover_pre, _swing_recover_main)


func _get_swing_visual_sign() -> float:
	var direction: int = umbrella_swing_direction if umbrella_swing_active else _swing_visual_direction
	return -1.0 if direction < 0 else 1.0


func _ease_out_cubic(value: float) -> float:
	var t: float = clamp(value, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)


func _to_world(local: Vector2, center: Vector2, axis_right: Vector2, axis_down: Vector2) -> Vector2:
	return center + axis_right * local.x + axis_down * local.y


func _local_points_to_world(
	local_points: Array[Vector2],
	center: Vector2,
	axis_right: Vector2,
	axis_down: Vector2
) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in local_points:
		points.append(_to_world(point, center, axis_right, axis_down))
	return points


func _scaled_local_points_to_world(
	local_points: Array[Vector2],
	center: Vector2,
	axis_right: Vector2,
	axis_down: Vector2,
	scale_x: float,
	scale_y: float
) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in local_points:
		points.append(_to_world(Vector2(point.x * scale_x, point.y * scale_y), center, axis_right, axis_down))
	return points


func _draw_local_polyline(
	canvas: CanvasItem,
	local_points: Array[Vector2],
	center: Vector2,
	axis_right: Vector2,
	axis_down: Vector2,
	color: Color,
	width: float
) -> void:
	if local_points.size() < 2:
		return
	canvas.draw_polyline(_local_points_to_world(local_points, center, axis_right, axis_down), color, width, true)


func _draw_closed_polyline(canvas: CanvasItem, points: PackedVector2Array, color: Color, width: float) -> void:
	if points.size() < 2:
		return
	var closed := PackedVector2Array()
	for point in points:
		closed.append(point)
	closed.append(points[0])
	canvas.draw_polyline(closed, color, width, true)


func _rgb(r: float, g: float, b: float, a: float = 255.0) -> Color:
	return Color(
		clamp(r, 0.0, 255.0) / 255.0,
		clamp(g, 0.0, 255.0) / 255.0,
		clamp(b, 0.0, 255.0) / 255.0,
		clamp(a, 0.0, 255.0) / 255.0
	)


func _draw_ellipse_arc(
	canvas: CanvasItem,
	center: Vector2,
	radius: Vector2,
	start_angle: float,
	end_angle: float,
	color: Color,
	width: float
) -> void:
	var points := PackedVector2Array()
	var segments := 36
	for index in range(segments + 1):
		var t: float = float(index) / float(segments)
		var angle: float = lerp(start_angle, end_angle, t)
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	canvas.draw_polyline(points, color, width, true)


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback
