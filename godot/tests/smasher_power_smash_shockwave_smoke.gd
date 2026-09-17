extends SceneTree

# 천뢰격 충격파(실플레이 10차, 2026-09-16 → 13차 튜닝 2026-09-17) 씰.
# 계약: 비격(포물선) 비행 중 공이 보스 패들 바로 아래 150px 안(접촉 7~11f 전)으로 올라오면, 보스를 경직 없이 짧게
# 미끄러뜨린다(status "slip": 18px/f, 10f, 감쇠 0.85, 최대 ≈ 96px = 보스 한 폭, 미끄러지는 동안 AI 추적 없음, 별·스킬 차단
# 없음). 방향: 공이 옆으로 가면 그 반대쪽(경로 밖), 수직이면 보스가 있는 쪽, 정면 수직이면 벽 먼 쪽. 정면 가드 자세(편차
# 0)에서 접촉까지 밀림은 ≈ 57~78px(코덱스 실전투 72Hz 실측 57.5~68.4): 느린 공은 가드 폭(69.3 = 패들 50 + 공 14.3 + 패딩 5)
# 밖으로 나가고 빠른 공은 대개 막는다 = "살짝 + 운"(실전투 가드 22/24 → 13/24). 보스가 대시·후딜 중이면 충격파를 걸지
# 않는다(비행당 1회 소진, 대시가 닿으면 가드).
# 코덱스 리뷰(b9ca7bdf9): 옛 씰은 boss_vel 을 매 틱 0 으로 넘겨 추적 가속을 지웠다 → 이 씰은 반환 boss_vel 을 이어 준다.
# 코덱스 리뷰(313fb1618): 틱 순서는 운영과 같이 AI → 공(충격파 적용) → effects(status 감쇠). 적용 틱에 이미 한 번 감쇠하므로
# 다음 AI 이동은 18 이 아니라 15.3 부터다. 접촉 판정은 운영 충돌 사각(공 반폭 14.3 + 패딩 5)과 같은 y 에서 한다.
# 가장자리 110px 밖·내려가는 공·보스 위를 지난 공은 밀지 않는다. 공 경로(apply_power_motion)에서 호출된다.

const Controller := preload("res://scripts/characters/smasher_power_smash_motion_controller.gd")
const PowerState := preload("res://scripts/characters/smasher_power_smash_state.gd")
const BossAi := preload("res://scripts/ai/boss_ai_state.gd")
const Status := preload("res://scripts/status/status_effect_state.gd")
const Stage2 := preload("res://scripts/stages/stage2/stage2_boss_skill_state.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const Config := preload("res://scripts/characters/smasher_skill_config.gd")
const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const LanguageData := preload("res://scripts/core/language_settings_data.gd")
const CollisionDetector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const BOSS_POS := Vector2(300.0, 25.0)
const BOSS_WIDTH := 100.0
# 보스 AI 기본 추적 속도(battle_update_boss_ai_context_builder.BASE_BOSS_MAX_SPEED).
const BOSS_TRACK_SPEED := 6.3175
# 실제 가드 폭: 패들 반폭 50 + 공 반폭 14.3 + hitbox 패딩 5 (코덱스 리뷰 b9ca7bdf9).
const GUARD_HALF_SPAN := 69.3
# 운영 충돌 사각(공 반폭 14.3 + hitbox 패딩 5): 공 중심이 이 y 에 오면 보스 패들에 닿는다(보스 아래 65 + 19.3).
const CONTACT_Y := BOSS_POS.y + 40.0 + 14.3 + 5.0

var _failures: Array[String] = []


func _init() -> void:
	_side_push()
	_dash_and_recovery_keep_guard_chance()
	_speed_defense_immunity()
	_contact_boundary()
	_boss_brace()
	_guard_break_under_tracking()
	_gates()
	_once_per_flight_and_replace_rule()
	_production_path()
	_copy()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("smasher_power_smash_shockwave_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _flying_power_state() -> RefCounted:
	var power: RefCounted = PowerState.new()
	power.begin_activation(1, 1.0, 0, 30.0)
	power.update_freeze(1.0, 0.3)
	_expect(bool(power.is_parabola_active()), "fixture: power smash parabola is flying")
	return power


func _context(ball_pos: Vector2, ball_vel: Vector2, boss_pos: Vector2 = BOSS_POS) -> Dictionary:
	return {"scene": {"ball_pos": ball_pos, "ball_vel": ball_vel}, "gravity_effect": 0.0, "boost_duration": 0.0,
		"boss_pos": boss_pos, "boss_paddle_width": BOSS_WIDTH, "width": 760.0, "height": 750.0}


func _deps(power: RefCounted, ai: RefCounted, status: RefCounted) -> Dictionary:
	return {"power_state": power, "ai_state": ai, "status_effect_state": status}


func _slip(status: RefCounted) -> Dictionary:
	return status.get_status("boss", "slip")


func _slip_vel(status: RefCounted) -> float:
	return float(_slip(status).get("knockback_vel", 0.0))


func _ai_context(ball_pos: Vector2, ball_vel: Vector2) -> Dictionary:
	return {"ball_pos": ball_pos, "ball_vel": ball_vel, "ball_active": true, "boss_paddle_width": BOSS_WIDTH, "width": 760.0, "play_left": 0.0, "play_right": 760.0}


# 실제 보스 AI 한 틱: 반환 boss_vel 을 이어 주고(가속 누적), status 의 보스 컨텍스트(미끄러짐)를 실어 준다. status 감쇠는
# 운영 순서(AI → 공 → effects)대로 호출자가 _effects_tick 으로 공 처리 뒤에 돌린다.
func _ai_tick(ai: RefCounted, status: RefCounted, pos: Vector2, vel: float, base_context: Dictionary) -> Dictionary:
	var context := base_context.duplicate()
	context.merge(status.get_boss_ai_context(), true)
	return ai.update(1.0 / 60.0, pos, vel, context)


func _effects_tick(status: RefCounted) -> void:
	status.update(1.0)


# 기존 레그는 브레이스 굴림을 끄고(0) 밀림 물리만 본다. 브레이스 자체는 _boss_brace 레그가 0/1/통계로 봉인한다.
func _controller(brace_chance: float = 0.0) -> RefCounted:
	var controller: RefCounted = Controller.new()
	controller.boss_brace_chance = brace_chance
	return controller


func _side_push() -> void:
	_expect(Controller.SHOCKWAVE_KNOCKBACK_VEL > BOSS_TRACK_SPEED, "slip speed exceeds the boss tracking speed (%.1f vs %.2f)" % [Controller.SHOCKWAVE_KNOCKBACK_VEL, BOSS_TRACK_SPEED])
	_expect(Controller.SHOCKWAVE_REACH_Y <= 150.0 and Controller.SHOCKWAVE_FRAMES <= 12.0, "shockwave only arms right under the boss (<=150px) and stays short (%.0f frames)" % Controller.SHOCKWAVE_FRAMES)
	for side in [1.0, -1.0]:
		var power := _flying_power_state()
		var status: RefCounted = Status.new()
		var ai: RefCounted = BossAi.new()
		var controller: RefCounted = _controller()
		var ball := Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 - side * 90.0, BOSS_POS.y + 40.0 + 60.0)
		var result: Dictionary = controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), _deps(power, ai, status))
		_expect(result.has("ball_vel"), "motion result still carries ball_vel (side %.0f)" % side)
		var slip := _slip(status)
		_expect(not slip.is_empty() and is_equal_approx(float(slip.get("knockback_vel", 0.0)), side * Controller.SHOCKWAVE_KNOCKBACK_VEL), "boss beside the path gets a slip away from the ball (side %.0f, vel %.2f)" % [side, float(slip.get("knockback_vel", 0.0))])
		_expect(is_equal_approx(float(slip.get("remaining_frames", 0.0)), Controller.SHOCKWAVE_FRAMES) and is_equal_approx(float(slip.get("knockback_decay_per_frame", 0.0)), Controller.SHOCKWAVE_DECAY), "slip lasts 10 frames with 0.85 decay")
		# 운영 순서: 적용 틱의 effects 가 먼저 한 번 감쇠한다.
		_effects_tick(status)
		_expect(status.get_status("boss", "stun").is_empty() and not status.get_boss_ai_context().has("status_boss_stun_active"), "no stagger: the boss is never stunned by the shockwave (side %.0f)" % side)
		_expect(is_zero_approx(float(ai.paddle_hit_knockback_vel)), "no plain paddle knockback is queued (tracking would counter it)")
		_expect(controller.get_shockwave_count() == 1, "one shockwave counted")
		_expect(bool(power.effects_state.has_effects()), "shockwave spawns a visible particle cue")
		# 실제 보스 AI(반환 속도 이어 줌): 공을 미끄러짐 반대쪽에 두어 추적이 되미는 최악 조건. 미끄러지는 동안 추적 0.
		var track_ball := Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 - side * 200.0, 400.0)
		var base := _ai_context(track_ball, Vector2(0.0, -5.0))
		var pos := BOSS_POS
		var vel := 0.0
		var total := 0.0
		var first_dx := 0.0
		var reversed := false
		for frame in range(int(Controller.SHOCKWAVE_FRAMES)):
			var step := _ai_tick(ai, status, pos, vel, base)
			_effects_tick(status)
			var next_pos: Vector2 = step.get("boss_pos", pos)
			vel = float(step.get("boss_vel", 0.0))
			var dx: float = next_pos.x - pos.x
			if frame == 0:
				first_dx = dx
			if dx * side < -0.01:
				reversed = true
			total += dx
			pos = next_pos
		_expect(is_equal_approx(first_dx, side * Controller.SHOCKWAVE_KNOCKBACK_VEL * Controller.SHOCKWAVE_DECAY), "first AI frame after the apply tick slides 18*0.85 with no tracking (side %.0f, dx %.2f)" % [side, first_dx])
		_expect(not reversed, "the boss never moves back toward the ball while sliding (side %.0f)" % side)
		_expect(total * side > 70.0 and total * side < 95.0, "boss ends up displaced under one paddle width, 70~95px over the slip (side %.0f, %.1f px)" % [side, total * side])
		_expect(_slip(status).is_empty(), "slip expires with its window (remaining %s)" % str(_slip(status)))
		# 미끄러짐이 끝나면 추적이 재개된다 — 경직처럼 영구 봉인이 아니다.
		var resumed := _ai_tick(ai, status, pos, 0.0, base)
		_effects_tick(status)
		_expect(((resumed.get("boss_pos", pos) as Vector2).x - pos.x) * side < 0.0, "tracking resumes toward the ball after the slip (side %.0f)" % side)


# 실플레이 13차(2026-09-17): 보스가 대시·후딜 중이면 충격파를 걸지 않는다 — 대시가 공에 닿으면 가드("운 좋으면 가드").
# 비행당 1회는 소진되어 대시가 끝난 뒤 뒤늦게 걸리지도 않는다.
func _dash_and_recovery_keep_guard_chance() -> void:
	for mode in ["dash", "recovery"]:
		var power := _flying_power_state()
		var status: RefCounted = Status.new()
		var ai: RefCounted = BossAi.new()
		var ai_context := _ai_context(Vector2(260.0, 120.0), Vector2(0.0, -18.0))
		if mode == "dash":
			ai._start_boss_dash(-1, 160.0, 190.0, ai_context)
			_expect(bool(ai.boss_dash_active), "fixture: boss dash is running")
		else:
			ai.boss_dash_stun_timer_frames = 24.0
			ai.boss_dash_stun_total_frames = 36.0
		var controller: RefCounted = _controller()
		var ball := Vector2(BOSS_POS.x + 140.0, 100.0)
		controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), _deps(power, ai, status))
		_expect(controller.get_shockwave_count() == 0 and _slip(status).is_empty(), "%s: no shockwave while the boss is dashing or recovering" % mode)
		_expect((bool(ai.boss_dash_active) if mode == "dash" else float(ai.boss_dash_stun_timer_frames) > 0.0), "%s: the boss %s is left untouched" % [mode, mode])
		# 같은 비행에서 대시가 끝나도 다시 걸리지 않는다(뒤늦은 미끄러짐 없음).
		ai.boss_dash_active = false
		ai.boss_dash_stun_timer_frames = 0.0
		controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball - Vector2(0.0, 18.0), Vector2(0.0, -18.0)), _deps(power, ai, status))
		_expect(controller.get_shockwave_count() == 0 and _slip(status).is_empty(), "%s: the flight's shockwave is spent, no late slip after the %s ends" % [mode, mode])
	# 실제 대시가 공에 닿으면 가드: 대시 중인 보스를 운영 AI 로 접촉까지 돌려 패들이 공 x 를 덮는지 본다.
	var dash_ai: RefCounted = BossAi.new()
	var dash_status: RefCounted = Status.new()
	var dash_controller: RefCounted = _controller()
	var dash_power := _flying_power_state()
	var dash_ball := Vector2(380.0, 400.0)
	var dash_vel := Vector2(0.0, -14.0)
	var boss_pos := Vector2(dash_ball.x - BOSS_WIDTH * 0.5 - 120.0, BOSS_POS.y)
	dash_ai._start_boss_dash(1, dash_ball.x, 120.0, _ai_context(dash_ball, dash_vel))
	var boss_vel := 0.0
	var frame := 0
	while dash_ball.y > CONTACT_Y and frame < 200:
		var step := _ai_tick(dash_ai, dash_status, boss_pos, boss_vel, _ai_context(dash_ball, dash_vel))
		boss_pos = step.get("boss_pos", boss_pos)
		boss_vel = float(step.get("boss_vel", 0.0))
		dash_controller.apply_motion(dash_vel, 1.0, _context(dash_ball, dash_vel, boss_pos), _deps(dash_power, dash_ai, dash_status))
		_effects_tick(dash_status)
		dash_ball += dash_vel
		frame += 1
	_expect(absf(boss_pos.x + BOSS_WIDTH * 0.5 - dash_ball.x) <= GUARD_HALF_SPAN, "a boss dash that reaches the ball still guards (dx %.1f)" % (boss_pos.x + BOSS_WIDTH * 0.5 - dash_ball.x))


# 코덱스 리뷰 P2(aa17aaa44): 2층 속도방어 면역 중엔 미끄러짐도 대시 취소도 하지 않는다(대시 취소는 면역 처리로 되돌릴 수 없다).
func _speed_defense_immunity() -> void:
	var stage2: RefCounted = Stage2.new()
	stage2._activate_speed_defense(520.0, {}, {"boss_pos": BOSS_POS, "boss_paddle_width": BOSS_WIDTH, "boss_hitbox_height": 40.0})
	_expect(bool(stage2.is_boss_status_immune()), "fixture: real stage 2 speed defense grants status immunity")
	var ai: RefCounted = BossAi.new()
	var status: RefCounted = Status.new()
	var controller: RefCounted = _controller()
	var deps := _deps(_flying_power_state(), ai, status)
	deps["stage2_boss_skill_state"] = stage2
	var context := _context(Vector2(BOSS_POS.x + 140.0, 120.0), Vector2(0.0, -18.0))
	context["current_stage"] = 2
	controller.apply_motion(Vector2(0.0, -18.0), 1.0, context, deps)
	_expect(_slip(status).is_empty() and controller.get_shockwave_count() == 0, "immune boss gets no slip and no shockwave count")
	# 컨텍스트 플래그만으로도 같은 판정(deps 에 stage2 상태가 없을 때).
	var flag_ai: RefCounted = BossAi.new()
	var flag_status: RefCounted = Status.new()
	var flag_context := _context(Vector2(BOSS_POS.x + 140.0, 120.0), Vector2(0.0, -18.0))
	flag_context["stage2_speed_defense_status_immunity_active"] = true
	_controller().apply_motion(Vector2(0.0, -18.0), 1.0, flag_context, _deps(_flying_power_state(), flag_ai, flag_status))
	_expect(_slip(flag_status).is_empty(), "context immunity flag also skips the slip")
	# 면역이 아니면(속도방어 없음, 대시 없음) 같은 픽스처에서 미끄러짐이 걸린다(대조).
	var plain_status: RefCounted = Status.new()
	var plain_deps := _deps(_flying_power_state(), BossAi.new(), plain_status)
	plain_deps["stage2_boss_skill_state"] = Stage2.new()
	_controller().apply_motion(Vector2(0.0, -18.0), 1.0, context, plain_deps)
	_expect(not _slip(plain_status).is_empty(), "control: without speed defense the slip is applied")
	# 면역 중 status 갱신은 남아 있던 미끄러짐도 지운다(경직·혼란과 같은 정리).
	var late_status: RefCounted = Status.new()
	late_status.apply_status("boss", "slip", 24.0, {"knockback_vel": -16.0, "knockback_frames": 24.0, "knockback_active": true, "cleansable": true}, "thunder_shockwave")
	late_status.update(1.0, {"current_stage": 2, "stage2_speed_defense_active": true}, {})
	_expect(_slip(late_status).is_empty(), "speed defense immunity clears an existing slip like stun and confusion")


# 실플레이 13차 "살짝 + 운": 정면 가드 자세(편차 0)에서 접촉까지 밀림은 55~80px. 느린 공(14)은 가드 폭 밖으로 나가고
# 빠른 공(22)은 대개 막는다. 실제 AI 추적(파워스매싱 반응 배율 포함, 반환 boss_vel 이어 줌)을 운영 틱 순서로 돌린다.
func _guard_break_under_tracking() -> void:
	var passes := 0
	var guards := 0
	var cases := 0
	for combo in [0, 3]:
		for ball_speed in [14.0, 22.0]:
			for direction in [0.0, -1.0, 1.0]:
				var centred := _guard_break_case(combo, 0.0, ball_speed, direction)
				cases += 1
				_expect(bool(centred.fired) and float(centred.pushed) > 55.0 and float(centred.pushed) <= 85.0, "centred boss is nudged a little by contact, 55~85px (combo %d, speed %.0f, dir %.0f, pushed %.1f)" % [combo, ball_speed, direction, float(centred.pushed)])
				_expect(int(centred.fired_frame) >= int(centred.contact_frame) - 11, "shockwave arms only within the last eleven frames before contact (combo %d, speed %.0f, dir %.0f, fired %d of %d)" % [combo, ball_speed, direction, int(centred.fired_frame), int(centred.contact_frame)])
				if bool(centred.guarded):
					guards += 1
				else:
					passes += 1
				print("SHOCKWAVE_CONTACT combo=%d speed=%.0f dir=%.0f pushed=%.1f dx=%.1f %s" % [combo, ball_speed, direction, float(centred.pushed), float(centred.dx), "guard" if bool(centred.guarded) else "pass"])
				if direction == 0.0 and ball_speed <= 14.0:
					_expect(not bool(centred.guarded), "a slow straight shot slips the boss just outside the guard span (combo %d, dx %.1f)" % [combo, float(centred.dx)])
	_expect(passes >= 4 and guards >= 2, "the nudge is luck, not a lock: both outcomes occur across 12 postures (%d pass / %d guard)" % [passes, guards])


# 코덱스 리뷰(7873c8308): 접촉 기준 회귀(84.3 → 65)는 AI 난수에 따라 통과/가드 계수만으로는 87/100 seed 에서 빠져나간다.
# 운영 충돌 판정기(check_paddles, 보스 사각 = 패들 + 패딩 5, 공 사각 = 지름 28.6)를 oracle 로 CONTACT_Y ± ε 를 결정적으로 못
# 박는다: 바로 위는 미접촉, 바로 아래는 접촉. 옛 기준 65 는 접촉 안쪽 깊숙이(19.3px 뒤)라 "그 위는 미접촉" 이 깨진다.
func _contact_boundary() -> void:
	var detector: Object = CollisionDetector.new()
	var context := {"boss_pos": BOSS_POS, "boss_paddle_size": Vector2(BOSS_WIDTH, 40.0), "hitbox_padding": 5.0}
	var ball_vel := Vector2(0.0, -14.0)
	var centre_x := BOSS_POS.x + BOSS_WIDTH * 0.5
	var above: Dictionary = detector.check_paddles(Vector2(centre_x, CONTACT_Y + 0.5), ball_vel, 28.6, context)
	var below: Dictionary = detector.check_paddles(Vector2(centre_x, CONTACT_Y - 0.5), ball_vel, 28.6, context)
	_expect(above.is_empty(), "a ball 0.5px above CONTACT_Y does not touch the boss paddle (got %s)" % [str(above.get("event", ""))])
	_expect(str(below.get("event", "")) == CollisionDetector.EVENT_BOSS_PADDLE, "a ball 0.5px below CONTACT_Y touches the boss paddle (got %s)" % [str(below.get("event", ""))])
	var no_padding := {"boss_pos": BOSS_POS, "boss_paddle_size": Vector2(BOSS_WIDTH, 40.0), "hitbox_padding": 0.0}
	var above_no_pad: Dictionary = detector.check_paddles(Vector2(centre_x, CONTACT_Y - 0.5), ball_vel, 28.6, no_padding)
	_expect(above_no_pad.is_empty(), "CONTACT_Y includes the 5px hitbox padding: without padding the same ball is still clear")
	# 접촉 루프의 종료 조건과 oracle 이 같은 프레임을 가리킨다: 루프가 멈춘 위치(<= CONTACT_Y)는 접촉, 그 직전 프레임은 미접촉.
	var ball := Vector2(centre_x, CONTACT_Y + 3.0 * 14.0 - 1.0)
	var frames := 0
	while ball.y > CONTACT_Y and frames < 10:
		_expect(detector.check_paddles(ball, ball_vel, 28.6, context).is_empty(), "loop frame %d (y %.1f) is still clear of the boss" % [frames, ball.y])
		ball += ball_vel
		frames += 1
	_expect(frames == 3 and str(detector.check_paddles(ball, ball_vel, 28.6, context).get("event", "")) == CollisionDetector.EVENT_BOSS_PADDLE, "the loop stops on the first touching frame (frames %d, y %.1f)" % [frames, ball.y])


# 실플레이 15차(2026-09-17): 충격파가 걸리면 100% 득점 → 보스가 확률(기본 40%)로 버틴다. 비행당 한 번만 굴리고, 버티면
# 그 비행은 소진(밀림 없음, 재굴림 없음), 통과하면 평소대로 미끄러진다. 굴림은 전역 RNG.
func _boss_brace() -> void:
	_expect(is_equal_approx(Controller.SHOCKWAVE_BOSS_BRACE_CHANCE, 0.4), "default boss brace chance is 40%% (%.2f)" % Controller.SHOCKWAVE_BOSS_BRACE_CHANCE)
	# 확률 1: 항상 버틴다. 같은 비행에서 사정권 안 프레임이 계속돼도 소진돼 다시 굴리지 않는다.
	var braced_status: RefCounted = Status.new()
	var braced: RefCounted = _controller(1.0)
	var braced_power: RefCounted = _flying_power_state()
	var ball := Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5, BOSS_POS.y + 40.0 + 100.0)
	for _frame in range(6):
		braced.apply_motion(Vector2(0.0, -14.0), 1.0, _context(ball, Vector2(0.0, -14.0)), _deps(braced_power, BossAi.new(), braced_status))
		ball += Vector2(0.0, -14.0)
	_expect(_slip(braced_status).is_empty(), "a braced boss is not pushed at all")
	_expect(braced.get_shockwave_count() == 0 and braced.get_shockwave_brace_count() == 1, "brace consumes the flight: one roll, no re-roll on later in-range frames (fired %d, braced %d)" % [braced.get_shockwave_count(), braced.get_shockwave_brace_count()])
	# 확률 0: 평소대로 민다.
	var pushed_status: RefCounted = Status.new()
	var pushed: RefCounted = _controller(0.0)
	pushed.apply_motion(Vector2(0.0, -14.0), 1.0, _context(Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5, BOSS_POS.y + 40.0 + 100.0), Vector2(0.0, -14.0)), _deps(_flying_power_state(), BossAi.new(), pushed_status))
	_expect(not _slip(pushed_status).is_empty() and pushed.get_shockwave_count() == 1 and pushed.get_shockwave_brace_count() == 0, "zero brace chance always pushes")
	# 기본 확률(전역 RNG): 400 비행에서 버팀 비율이 40%% 근방(±4σ = 28~52%%)이고, 비행마다 정확히 한 결과만 난다.
	var braces := 0
	var pushes := 0
	for flight in range(400):
		var flight_status: RefCounted = Status.new()
		var controller: RefCounted = _controller(Controller.SHOCKWAVE_BOSS_BRACE_CHANCE)
		var flight_ball := Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5, BOSS_POS.y + 40.0 + 100.0)
		var flight_power: RefCounted = _flying_power_state()
		for _frame in range(4):
			controller.apply_motion(Vector2(0.0, -14.0), 1.0, _context(flight_ball, Vector2(0.0, -14.0)), _deps(flight_power, BossAi.new(), flight_status))
			flight_ball += Vector2(0.0, -14.0)
		braces += controller.get_shockwave_brace_count()
		pushes += controller.get_shockwave_count()
	_expect(braces + pushes == 400, "every flight resolves exactly once: push or brace (push %d + brace %d)" % [pushes, braces])
	_expect(braces >= 112 and braces <= 208, "default brace rate lands near 40%% over 400 flights (%d braced)" % braces)
	print("SHOCKWAVE_BRACE braced=%d pushed=%d" % [braces, pushes])


func _guard_break_case(combo: int, start_offset: float, ball_speed: float, direction: float) -> Dictionary:
	var power := _flying_power_state()
	var status: RefCounted = Status.new()
	var ai: RefCounted = BossAi.new()
	var controller: RefCounted = _controller()
	var ball := Vector2(380.0, 400.0)
	# 사선 = 실전투 프로브의 발사 벡터 비율(x 0.34, 코덱스 2026-09-17).
	var ball_vel := Vector2(direction * ball_speed * 0.34, -ball_speed * 0.94) if direction != 0.0 else Vector2(0.0, -ball_speed)
	# 편차: 공이 접촉할 x(직선 예측)에서 start_offset 만큼 밀리는 쪽(공 진행 반대쪽)에 중심을 둔 채 시작.
	var frames_to_contact: float = (ball.y - CONTACT_Y) / maxf(0.001, -ball_vel.y)
	var contact_x: float = ball.x + ball_vel.x * frames_to_contact
	var away: float = -signf(ball_vel.x) if absf(ball_vel.x) > 0.5 else 1.0
	var boss_pos := Vector2(contact_x + away * start_offset - BOSS_WIDTH * 0.5, BOSS_POS.y)
	var boss_vel := 0.0
	var fired_frame := -1
	var frame := 0
	var pushed := 0.0
	var unpushed_center := 0.0
	while ball.y > CONTACT_Y and frame < 200:
		var ai_context := _ai_context(ball, ball_vel)
		ai_context["power_smashing_parabola_active"] = true
		ai_context["power_smashing_combo_consumed"] = combo
		ai_context["waiting_for_serve"] = false
		ai_context["boss_dash_enabled"] = false
		var step := _ai_tick(ai, status, boss_pos, boss_vel, ai_context)
		boss_pos = step.get("boss_pos", boss_pos)
		boss_vel = float(step.get("boss_vel", 0.0))
		controller.apply_motion(ball_vel, 1.0, _context(ball, ball_vel, boss_pos), _deps(power, ai, status))
		_effects_tick(status)
		if fired_frame < 0 and controller.get_shockwave_count() > 0:
			fired_frame = frame
			unpushed_center = boss_pos.x + BOSS_WIDTH * 0.5
		ball += ball_vel
		frame += 1
	var boss_center := boss_pos.x + BOSS_WIDTH * 0.5
	if fired_frame >= 0:
		pushed = absf(boss_center - unpushed_center)
	var dx := boss_center - ball.x
	return {"fired": fired_frame >= 0, "fired_frame": fired_frame, "contact_frame": frame, "dx": dx, "guarded": absf(dx) <= GUARD_HALF_SPAN, "pushed": pushed}


func _gates() -> void:
	var cases := [
		["out of side range", Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 + 50.0 + 111.0, 120.0), Vector2(0.0, -18.0), BOSS_POS],
		["ball descending", Vector2(BOSS_POS.x + 140.0, 120.0), Vector2(0.0, 12.0), BOSS_POS],
		["ball already above the boss", Vector2(BOSS_POS.x + 140.0, 10.0), Vector2(0.0, -18.0), BOSS_POS],
		["ball still far below the reach", Vector2(BOSS_POS.x + 140.0, 65.0 + Controller.SHOCKWAVE_REACH_Y + 1.0), Vector2(0.0, -18.0), BOSS_POS],
	]
	# 정면(보스 중심 = 공 x): 공이 옆으로 가면 그 반대쪽(경로 밖)으로, x 속도 0 이면 벽에서 먼 쪽(왼쪽 보스 → 오른쪽)으로 민다.
	var centred := Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5, 120.0)
	for entry in [[Vector2(3.0, -18.0), -1.0, "ball drifting right: push left, out of its path"], [Vector2(-3.0, -18.0), 1.0, "ball drifting left: push right, out of its path"], [Vector2(0.0, -18.0), 1.0, "no drift: away from the near (left) wall"]]:
		var centred_status: RefCounted = Status.new()
		_controller().apply_motion(entry[0], 1.0, _context(centred, entry[0]), _deps(_flying_power_state(), BossAi.new(), centred_status))
		_expect(is_equal_approx(_slip_vel(centred_status), float(entry[1]) * Controller.SHOCKWAVE_KNOCKBACK_VEL), "centred boss is pushed (%s, vel %.1f)" % [str(entry[2]), _slip_vel(centred_status)])
	var right_status: RefCounted = Status.new()
	var right_boss := Vector2(600.0, 25.0)
	_controller().apply_motion(Vector2(0.0, -18.0), 1.0, _context(Vector2(right_boss.x + BOSS_WIDTH * 0.5, 120.0), Vector2(0.0, -18.0), right_boss), _deps(_flying_power_state(), BossAi.new(), right_status))
	_expect(is_equal_approx(_slip_vel(right_status), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "centred boss near the right wall is pushed left")
	for entry in cases:
		var status: RefCounted = Status.new()
		var controller: RefCounted = _controller()
		controller.apply_motion(entry[2], 1.0, _context(entry[1], entry[2], entry[3]), _deps(_flying_power_state(), BossAi.new(), status))
		_expect(_slip(status).is_empty() and controller.get_shockwave_count() == 0, "no push: %s" % str(entry[0]))
	# 비행이 아니면(포물선 없음) 밀지 않는다.
	var idle_status: RefCounted = Status.new()
	_controller().apply_motion(Vector2(0.0, -18.0), 1.0, _context(Vector2(BOSS_POS.x + 140.0, 120.0), Vector2(0.0, -18.0)), _deps(PowerState.new(), BossAi.new(), idle_status))
	_expect(_slip(idle_status).is_empty(), "no push without a flying power smash")
	# 가장자리 110px 안쪽 경계(109)는 민다.
	var edge_status: RefCounted = Status.new()
	_controller().apply_motion(Vector2(0.0, -18.0), 1.0, _context(Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 + 50.0 + 109.0, 120.0), Vector2(0.0, -18.0)), _deps(_flying_power_state(), BossAi.new(), edge_status))
	_expect(is_equal_approx(_slip_vel(edge_status), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "edge gap 109 still pushes (ball right of the boss pushes it left)")
	# 사선 공(코덱스 실전투 프로브): 보스가 공 왼쪽에 있어도 공이 왼쪽으로 가면 오른쪽(경로 밖)으로 민다 — 벽에 눌려 경로에 남지 않게.
	var angled_status: RefCounted = Status.new()
	_controller().apply_motion(Vector2(-5.6, -15.4), 1.0, _context(Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 + 60.0, 120.0), Vector2(-5.6, -15.4)), _deps(_flying_power_state(), BossAi.new(), angled_status))
	_expect(is_equal_approx(_slip_vel(angled_status), Controller.SHOCKWAVE_KNOCKBACK_VEL), "a ball travelling left pushes the boss right even when the boss sits left of it")
	# 보스 경직(검기파 적중 등)이 진행 중이면 AI 가 미끄러짐 분기 전에 반환하므로 걸지 않는다(얼었다 뒤늦게 재개 방지).
	var stunned_status: RefCounted = Status.new()
	stunned_status.apply_status("boss", "stun", 27.0, {"knockback_vel": -25.2, "knockback_frames": 18.0, "knockback_decay_per_frame": 0.92, "knockback_stop_threshold": 0.3, "knockback_active": true, "cleansable": true}, "ricochet_slash")
	var stunned_controller: RefCounted = _controller()
	stunned_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(Vector2(BOSS_POS.x + 140.0, 120.0), Vector2(0.0, -18.0)), _deps(_flying_power_state(), BossAi.new(), stunned_status))
	_expect(_slip(stunned_status).is_empty() and stunned_controller.get_shockwave_count() == 0, "a stunned boss is not given a slip on top")
	# 경직과 미끄러짐이 함께 있으면 AI 컨텍스트는 경직만 싣는다(분기 순서와 동일).
	var both: RefCounted = Status.new()
	both.apply_status("boss", "slip", 24.0, {"knockback_vel": -16.0, "knockback_frames": 24.0, "knockback_active": true, "cleansable": true}, "thunder_shockwave")
	both.apply_status("boss", "stun", 10.0, {"knockback_vel": 0.0, "cleansable": true}, "test_stun")
	var both_context: Dictionary = both.get_boss_ai_context()
	_expect(bool(both_context.get("active_item_grenade_stun_active", false)) and not both_context.has("viper_emp_slip_active"), "stun wins over slip in the boss AI context")


func _once_per_flight_and_replace_rule() -> void:
	var power := _flying_power_state()
	var status: RefCounted = Status.new()
	var controller: RefCounted = _controller()
	var ball := Vector2(BOSS_POS.x + 140.0, 120.0)
	var deps := _deps(power, BossAi.new(), status)
	for frame in range(6):
		controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball - Vector2(0.0, float(frame) * 10.0), Vector2(0.0, -18.0)), deps)
	_expect(controller.get_shockwave_count() == 1, "one push per flight even while the ball keeps passing (%d)" % controller.get_shockwave_count())
	# 비행 종료 → 새 비행이면 다시 민다.
	power.runtime_state.finish_motion()
	controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), deps)
	_expect(controller.get_shockwave_count() == 1, "no push after the flight ended")
	var again := _flying_power_state()
	deps["power_state"] = again
	status.clear_status("boss", "slip")
	controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), deps)
	_expect(controller.get_shockwave_count() == 2, "a new flight pushes again")
	# 기존 더 센 미끄러짐(예: 25.2, 잔여 1f)은 덮어쓰지도 타이머를 늘리지도 않는다.
	var strong_status: RefCounted = Status.new()
	strong_status.apply_status("boss", "slip", 1.0, {"knockback_vel": -25.2, "knockback_frames": 1.0, "knockback_decay_per_frame": 0.92, "knockback_stop_threshold": 0.3, "knockback_active": true, "cleansable": true}, "other_push")
	var strong_controller: RefCounted = _controller()
	strong_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), _deps(_flying_power_state(), BossAi.new(), strong_status))
	var strong := _slip(strong_status)
	_expect(is_equal_approx(float(strong.get("knockback_vel", 0.0)), -25.2) and is_equal_approx(float(strong.get("remaining_frames", 0.0)), 1.0) and (strong.get("sources", []) as Array).size() == 1 and strong_controller.get_shockwave_count() == 0, "a stronger existing slip keeps its velocity and timer, no shockwave source added")
	# 첫 비행이 1틱으로 끝나는 경계(코덱스 리뷰 7fb088672): 경과 시간이 같아도 세대가 다르면 다시 민다.
	var relaunch_power := _flying_power_state()
	var relaunch_status: RefCounted = Status.new()
	var relaunch_controller: RefCounted = _controller()
	var relaunch_deps := _deps(relaunch_power, BossAi.new(), relaunch_status)
	relaunch_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), relaunch_deps)
	_expect(relaunch_controller.get_shockwave_count() == 1, "first launch pushes once")
	relaunch_status.clear_status("boss", "slip")
	relaunch_power.reset()
	relaunch_power.begin_activation(1, 1.0, 0, 30.0)
	relaunch_power.update_freeze(1.0, 0.3)
	relaunch_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), relaunch_deps)
	_expect(relaunch_controller.get_shockwave_count() == 2 and is_equal_approx(_slip_vel(relaunch_status), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "relaunch without an idle frame pushes again (%d)" % relaunch_controller.get_shockwave_count())


func _production_path() -> void:
	# 공 경로: ball_frame_motion_controller.apply_power_motion → power_motion_controller.apply_motion (실제 deps 키).
	var power := _flying_power_state()
	var status: RefCounted = Status.new()
	var controller: RefCounted = _controller()
	var scene := {"ball_pos": Vector2(BOSS_POS.x + 140.0, 120.0), "ball_vel": Vector2(0.0, -18.0)}
	var context := {"selected_character_type": "smasher", "boss_pos": BOSS_POS, "boss_paddle_width": BOSS_WIDTH, "width": 760.0, "height": 750.0,
		"power_smash_gravity_effect": 0.0, "power_smash_boost_duration": 0.0, "current_msec": 1000}
	Motion.new().apply_power_motion(scene, 1.0, context, {"power_motion_controller": controller, "power_state": power, "ai_state": BossAi.new(), "status_effect_state": status})
	_expect(controller.get_shockwave_count() == 1 and is_equal_approx(_slip_vel(status), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "production ball pass triggers the shockwave (ball right of boss → push left)")
	_expect(scene.has("ball_vel"), "production pass keeps the motion result")
	# 다른 캐릭터면 파워 모션 자체가 돌지 않는다.
	var other_controller: RefCounted = _controller()
	Motion.new().apply_power_motion(scene.duplicate(), 1.0, {"selected_character_type": "viper", "boss_pos": BOSS_POS, "boss_paddle_width": BOSS_WIDTH}, {"power_motion_controller": other_controller, "power_state": _flying_power_state(), "ai_state": BossAi.new(), "status_effect_state": Status.new()})
	_expect(other_controller.get_shockwave_count() == 0, "non-smasher never runs the shockwave")


func _copy() -> void:
	var config: RefCounted = Config.new()
	var data: Dictionary = config.get_skill_data("power_smashing")
	_expect(str(data.get("description", "")).contains("양옆"), "KO description mentions the side push")
	var lines: Array = Tooltip.new()._wrap_text(str(data.get("description", "")), ThemeDB.fallback_font, 12, 276.0, 100)
	_expect(lines.size() <= 8, "KO description wraps within 8 lines (%d)" % lines.size())
	var source := FileAccess.get_file_as_string("res://scripts/characters/smasher_skill_config.gd")
	_expect(source.find("nudges an enemy standing beside its path") >= 0, "EN description mentions the side push")
	var lang := FileAccess.get_file_as_string("res://scripts/core/language_settings_data.gd")
	for needle in ["轻轻推开", "押しのけ", "aparta ligeramente", "empurra levemente", "отталкивает"]:
		_expect(lang.find(needle) >= 0, "localized description carries the side push (%s)" % needle)


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)
