extends SceneTree

# 세린 옆차기 접촉 타이밍 씰 (2026-09-20 사용자 지적: 빠른 공은 맞고 난 뒤에 늦게 찬다).
# 계약: 타격 시트에 임팩트 프레임(세린 16f = 8)이 선언되면
#   1) 선행 재생이 접촉 예상 프레임에 임팩트 프레임을 맞춘다 (느린/보통/빠른 공),
#   2) 선행 창을 건너뛴 아주 빠른 공은 접촉 트리거가 임팩트 프레임부터 시작한다,
#   3) 선행 재생이 뒤처진 채 접촉하면 임팩트 프레임으로 스냅한다,
#   4) 임팩트 프레임 미선언(다른 캐릭터)은 옛 동작(접촉 시 0 프레임부터) 그대로다.
# 공 속도는 px/frame(60fps), 컨텍스트 키는 battle_effects_update_controller._update_actor_animation 과 동일.

const PlayerActorAnimationState := preload("res://scripts/characters/player_actor_animation_state.gd")
const ActorAnimationState := preload("res://scripts/characters/actor_animation_state.gd")

const DELTA := 1.0 / 60.0
const PLAYER_POS := Vector2(500.0, 700.0)
const PADDLE := Vector2(155.0, 50.0)
const BALL_SIZE := 28.6
const FRAME_COUNT := 16
const IMPACT_FRAME := 8
const DURATION := 0.40

var _failures: Array[String] = []


func _init() -> void:
	for speed in [4.0, 10.0, 20.0, 40.0]:
		_verify_aligned_contact(speed)
	_verify_skipped_window_fast_ball()
	_verify_lagging_anticipation_snaps()
	_verify_undeclared_impact_keeps_legacy()
	_verify_facade_routes_contact_trigger()
	if _failures.is_empty():
		print("viper_kick_contact_timing_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _context(ball_pos: Vector2, ball_vel: Vector2, impact_frame: int = IMPACT_FRAME) -> Dictionary:
	return {
		"player_speed": 0.0,
		"dash_active": false,
		"player_has_sprite": false,
		"player_has_idle_sprite": false,
		"player_has_hit_sprite": true,
		"player_hit_frame_count": FRAME_COUNT,
		"player_hit_linear_frames": true,
		"player_hit_anim_duration": DURATION,
		"player_hit_impact_frame": impact_frame,
		"ball_pos": ball_pos,
		"ball_vel": ball_vel,
		"ball_active": true,
		"ball_impact_boost": 1.0,
		"ball_size": BALL_SIZE,
		"player_pos": PLAYER_POS,
		"player_paddle_size": PADDLE,
		"player_collision_cooldown": 0.0,
	}


## 공을 위에서 아래로 떨어뜨리며 접촉 직전 프레임까지 update 를 돌린다.
## 반환: {"frame_before_contact": 접촉 직전 update 뒤 hit_frame, "started_before": 선행 재생 여부}
func _drop_ball(state: Object, speed: float, start_gap: float, impact_frame: int = IMPACT_FRAME) -> Dictionary:
	var ball_center_x: float = PLAYER_POS.x + PADDLE.x * 0.5
	var ball_y: float = PLAYER_POS.y - BALL_SIZE * 0.5 - start_gap
	var started_before := false
	var frame_before := -1
	var guard := 0
	while guard < 2000:
		guard += 1
		var ball_pos := Vector2(ball_center_x, ball_y)
		state.update(DELTA, _context(ball_pos, Vector2(0.0, speed), impact_frame))
		if state.hit_active:
			started_before = true
		var next_y: float = ball_y + speed
		if PLAYER_POS.y - (next_y + BALL_SIZE * 0.5) <= 0.0:
			frame_before = state.hit_frame if state.hit_active else -1
			break
		ball_y = next_y
	return {"frame_before_contact": frame_before, "started_before": started_before, "steps": guard}


func _verify_aligned_contact(speed: float) -> void:
	var state: Object = PlayerActorAnimationState.new()
	var drop: Dictionary = _drop_ball(state, speed, 400.0)
	_expect(bool(drop["started_before"]), "speed %.0f: the kick must start BEFORE contact (anticipation)" % speed)
	var frame_before: int = int(drop["frame_before_contact"])
	_expect(frame_before >= IMPACT_FRAME - 2 and frame_before <= IMPACT_FRAME,
		"speed %.0f: the frame shown just before contact must be within 2 of the impact frame %d (got %d)" % [speed, IMPACT_FRAME, frame_before])
	# 실제 접촉 트리거(라우터 경로)는 임팩트 프레임을 보장한다.
	state.trigger_contact_hit(0.0, true, DURATION, 1.0)
	_expect(state.hit_active and state.hit_frame >= IMPACT_FRAME - 1 and state.hit_frame <= IMPACT_FRAME,
		"speed %.0f: at contact the impact frame must be showing (got %d)" % [speed, state.hit_frame])
	# 접촉 뒤 follow-through 가 이어지고 끝난다.
	for index in range(40):
		state.update(DELTA, _context(Vector2(PLAYER_POS.x, 0.0), Vector2(0.0, -speed)))
	_expect(not state.hit_active, "speed %.0f: the kick must finish its follow-through after contact" % speed)


func _verify_skipped_window_fast_ball() -> void:
	# 한 프레임에 선행 창(220px)을 통째로 건너뛰는 공: 선행 없이 접촉 → 임팩트 프레임부터.
	var state: Object = PlayerActorAnimationState.new()
	state.update(DELTA, _context(Vector2(PLAYER_POS.x + PADDLE.x * 0.5, PLAYER_POS.y - 300.0), Vector2(0.0, 320.0)))
	_expect(not state.hit_active, "픽스처 무효: 320px/f 공이 선행 창에 걸렸다")
	state.trigger_contact_hit(0.0, true, DURATION, 1.0)
	_expect(state.hit_active and state.hit_frame == IMPACT_FRAME,
		"a ball that skips the anticipation window must start the kick at the impact frame (got %d)" % state.hit_frame)


func _verify_lagging_anticipation_snaps() -> void:
	# 선행 재생이 4 프레임에서 예상보다 이르게 접촉(공이 갑자기 가속) → 임팩트로 스냅.
	var state: Object = PlayerActorAnimationState.new()
	state.trigger_hit(0.0, true, DURATION, 1.0, 4, FRAME_COUNT)
	state.update(DELTA, _context(Vector2(PLAYER_POS.x, 0.0), Vector2(0.0, 0.0)))
	_expect(state.hit_frame < IMPACT_FRAME, "픽스처 무효: 선행 재생이 이미 임팩트를 지났다")
	state.trigger_contact_hit(0.0, true, DURATION, 1.0)
	_expect(state.hit_frame == IMPACT_FRAME, "a lagging anticipation must snap to the impact frame on contact (got %d)" % state.hit_frame)
	# 반대로 이미 임팩트를 지난 follow-through 는 되감지 않는다.
	var ahead: Object = PlayerActorAnimationState.new()
	ahead.trigger_hit(0.0, true, DURATION, 1.0, 12, FRAME_COUNT)
	ahead.update(DELTA, _context(Vector2(PLAYER_POS.x, 0.0), Vector2(0.0, 0.0)))
	var before: int = ahead.hit_frame
	ahead.trigger_contact_hit(0.0, true, DURATION, 1.0)
	_expect(ahead.hit_frame >= before, "a follow-through past the impact must not rewind on contact (%d -> %d)" % [before, ahead.hit_frame])


func _verify_undeclared_impact_keeps_legacy() -> void:
	var state: Object = PlayerActorAnimationState.new()
	state.update(DELTA, _context(Vector2(PLAYER_POS.x, 0.0), Vector2(0.0, 0.0), 0))
	state.trigger_contact_hit(0.0, true, DURATION, 1.0)
	_expect(state.hit_active and state.hit_frame == 0, "without a declared impact frame the contact trigger must keep starting at frame 0 (got %d)" % state.hit_frame)


func _verify_facade_routes_contact_trigger() -> void:
	# 라우터가 쓰는 파사드 trigger_player_hit 가 접촉 트리거로 간다(직접 trigger_hit 이면 0 프레임).
	var facade: Object = ActorAnimationState.new()
	facade.player_state.update(DELTA, _context(Vector2(PLAYER_POS.x, 0.0), Vector2(0.0, 0.0)))
	facade.trigger_player_hit(0.0, true, DURATION, 1.0)
	_expect(facade.player_state.hit_frame == IMPACT_FRAME,
		"trigger_player_hit must route through the contact trigger (impact frame, got %d)" % facade.player_state.hit_frame)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
