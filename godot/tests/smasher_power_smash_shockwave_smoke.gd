extends SceneTree

# 천뢰격 충격파(실플레이 10차, 2026-09-16) 씰.
# 계약: 비격(포물선) 비행 중 공이 보스 패들 아래 150px 안으로 올라오면, 공 x 에서 보스 중심 쪽(양옆)으로 보스를
# 경직 없이 넉백만으로 밀친다(사용자 결정 2026-09-17: 16px/f, 24f, 감쇠 0.85, 기존 더 센 넉백·경직은 유지).
# 정면(중심 편차 < 4)도 민다(실플레이 12차, 2026-09-17: 보스가 공에 맞춰 선 뒤라 정면 제외 = 100% 가드) —
# 공 x 속도 방향, 0 이면 벽에서 먼 쪽. 가장자리 110px 밖·내려가는 공·보스 위를 지난 공은 밀지 않는다. 비행당 1회.
# 공 경로(apply_power_motion → 모션 컨트롤러)에서 실제로 호출된다.

const Controller := preload("res://scripts/characters/smasher_power_smash_motion_controller.gd")
const PowerState := preload("res://scripts/characters/smasher_power_smash_state.gd")
const BossAi := preload("res://scripts/ai/boss_ai_state.gd")
const Status := preload("res://scripts/status/status_effect_state.gd")
const Stage2 := preload("res://scripts/stages/stage2/stage2_boss_skill_state.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const Config := preload("res://scripts/characters/smasher_skill_config.gd")
const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const LanguageData := preload("res://scripts/core/language_settings_data.gd")
const BOSS_POS := Vector2(300.0, 25.0)
const BOSS_WIDTH := 100.0
# 보스 AI 기본 추적 속도(battle_update_boss_ai_context_builder.BASE_BOSS_MAX_SPEED). 넉백은 이보다 커야 추적을 뚫는다.
const BOSS_TRACK_SPEED := 6.3175

var _failures: Array[String] = []


func _init() -> void:
	_side_push()
	_dash_and_recovery_interrupt()
	_speed_defense_immunity()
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


func _deps(power: RefCounted, ai: RefCounted, status: RefCounted = null) -> Dictionary:
	var deps := {"power_state": power, "ai_state": ai}
	deps["status_effect_state"] = status if status != null else Status.new()
	return deps


func _kb_vel(ai: RefCounted) -> float:
	return float(ai.paddle_hit_knockback_vel)


func _ai_context(ball_pos: Vector2, ball_vel: Vector2) -> Dictionary:
	return {"ball_pos": ball_pos, "ball_vel": ball_vel, "ball_active": true, "boss_paddle_width": BOSS_WIDTH, "width": 760.0, "play_left": 0.0, "play_right": 760.0}


func _side_push() -> void:
	_expect(Controller.SHOCKWAVE_KNOCKBACK_VEL > BOSS_TRACK_SPEED * 2.0, "knockback speed clearly exceeds the boss tracking speed (%.1f vs %.2f)" % [Controller.SHOCKWAVE_KNOCKBACK_VEL, BOSS_TRACK_SPEED])
	for side in [1.0, -1.0]:
		var power := _flying_power_state()
		var status: RefCounted = Status.new()
		var ai: RefCounted = BossAi.new()
		var controller: RefCounted = Controller.new()
		var ball := Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 - side * 90.0, BOSS_POS.y + 40.0 + 100.0)
		var result: Dictionary = controller.apply_motion(Vector2(2.0, -18.0), 1.0, _context(ball, Vector2(2.0, -18.0)), _deps(power, ai, status))
		_expect(result.has("ball_vel"), "motion result still carries ball_vel (side %.0f)" % side)
		_expect(is_equal_approx(_kb_vel(ai), side * Controller.SHOCKWAVE_KNOCKBACK_VEL), "boss beside the path gets a knockback away from the ball (side %.0f, vel %.2f)" % [side, _kb_vel(ai)])
		_expect(is_equal_approx(float(ai.paddle_hit_knockback_timer), Controller.SHOCKWAVE_FRAMES) and is_equal_approx(float(ai.paddle_hit_knockback_decay_per_frame), Controller.SHOCKWAVE_DECAY), "knockback lasts 24 frames with 0.85 decay")
		_expect(status.get_status("boss", "stun").is_empty(), "no stagger: the boss is never stunned by the shockwave (side %.0f)" % side)
		_expect(controller.get_shockwave_count() == 1, "one shockwave counted")
		_expect(bool(power.effects_state.has_effects()), "shockwave spawns a visible particle cue")
		# 실제 보스 AI: 경직 없이도 추적을 뚫고 밀린다. 공을 넉백 반대쪽에 두어 추적이 되미는 최악 조건으로 잰다.
		var track_ball := Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 - side * 200.0, 400.0)
		var pos := BOSS_POS
		var total := 0.0
		var first_dx := 0.0
		for frame in range(int(Controller.SHOCKWAVE_FRAMES)):
			var step: Dictionary = ai.update(1.0 / 60.0, pos, 0.0, _ai_context(track_ball, Vector2(0.0, -5.0)))
			var next_pos: Vector2 = step.get("boss_pos", pos)
			if frame == 0:
				first_dx = next_pos.x - pos.x
			total += next_pos.x - pos.x
			pos = next_pos
		_expect(first_dx * side >= Controller.SHOCKWAVE_KNOCKBACK_VEL - BOSS_TRACK_SPEED - 0.01, "first frame still moves away from the ball against tracking (side %.0f, dx %.2f)" % [side, first_dx])
		_expect(total * side > 40.0, "boss ends up displaced at least 40px against tracking over the knockback (side %.0f, %.1f px)" % [side, total * side])
		_expect(is_zero_approx(_kb_vel(ai)) and is_zero_approx(float(ai.paddle_hit_knockback_timer)), "knockback fully decays inside its window (vel %.2f, timer %.1f)" % [_kb_vel(ai), float(ai.paddle_hit_knockback_timer)])


# 코덱스 리뷰 P2(8f30ed87a): 보스 대시·후딜은 AI update 에서 넉백 적용보다 먼저 반환한다. 충격파 수락이 둘을 정리해야 실제로 밀린다.
func _dash_and_recovery_interrupt() -> void:
	for mode in ["dash", "recovery"]:
		var power := _flying_power_state()
		var ai: RefCounted = BossAi.new()
		var ai_context := _ai_context(Vector2(260.0, 165.0), Vector2(0.0, -18.0))
		if mode == "dash":
			ai._start_boss_dash(-1, 160.0, 190.0, ai_context)
			_expect(bool(ai.boss_dash_active), "fixture: boss dash is running")
		else:
			ai.boss_dash_stun_timer_frames = 24.0
			ai.boss_dash_stun_total_frames = 36.0
		var controller: RefCounted = Controller.new()
		var ball := Vector2(BOSS_POS.x + 140.0, 165.0)
		controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), _deps(power, ai))
		_expect(controller.get_shockwave_count() == 1, "%s: shockwave still fires" % mode)
		_expect(not bool(ai.boss_dash_active) and is_zero_approx(float(ai.boss_dash_stun_timer_frames)) and is_zero_approx(float(ai.boss_dash_stun_total_frames)), "%s: shockwave clears the boss dash and its recovery" % mode)
		var moved: Dictionary = ai.update(1.0 / 60.0, BOSS_POS, 0.0, ai_context)
		var dx: float = (moved.get("boss_pos", BOSS_POS) as Vector2).x - BOSS_POS.x
		_expect(dx <= -Controller.SHOCKWAVE_KNOCKBACK_VEL + BOSS_TRACK_SPEED + 0.01, "%s: next boss AI update applies the shockwave knockback instead of the %s (dx %.2f)" % [mode, mode, dx])
		var pos := BOSS_POS
		var total := 0.0
		for frame in range(int(Controller.SHOCKWAVE_FRAMES)):
			var step: Dictionary = ai.update(1.0 / 60.0, pos, 0.0, ai_context)
			var next_pos: Vector2 = step.get("boss_pos", pos)
			total += next_pos.x - pos.x
			pos = next_pos
		_expect(total < -40.0, "%s: boss is displaced over the knockback (%.1f px)" % [mode, total])


# 코덱스 리뷰 P2(aa17aaa44): 2층 속도방어 면역 중엔 넉백도 대시 취소도 하지 않는다(대시 취소는 면역 처리로 되돌릴 수 없다).
func _speed_defense_immunity() -> void:
	var stage2: RefCounted = Stage2.new()
	stage2._activate_speed_defense(520.0, {}, {"boss_pos": BOSS_POS, "boss_paddle_width": BOSS_WIDTH, "boss_hitbox_height": 40.0})
	_expect(bool(stage2.is_boss_status_immune()), "fixture: real stage 2 speed defense grants status immunity")
	var ai: RefCounted = BossAi.new()
	var ai_context := _ai_context(Vector2(260.0, 165.0), Vector2(0.0, -18.0))
	ai._start_boss_dash(-1, 160.0, 190.0, ai_context)
	var controller: RefCounted = Controller.new()
	var deps := _deps(_flying_power_state(), ai)
	deps["stage2_boss_skill_state"] = stage2
	var context := _context(Vector2(BOSS_POS.x + 140.0, 165.0), Vector2(0.0, -18.0))
	context["current_stage"] = 2
	controller.apply_motion(Vector2(0.0, -18.0), 1.0, context, deps)
	_expect(bool(ai.boss_dash_active), "immune boss keeps its dash")
	_expect(is_zero_approx(_kb_vel(ai)) and controller.get_shockwave_count() == 0, "immune boss gets no knockback and no shockwave count")
	# 컨텍스트 플래그만으로도 같은 판정(deps 에 stage2 상태가 없을 때).
	var flag_ai: RefCounted = BossAi.new()
	flag_ai._start_boss_dash(-1, 160.0, 190.0, ai_context)
	var flag_context := _context(Vector2(BOSS_POS.x + 140.0, 165.0), Vector2(0.0, -18.0))
	flag_context["stage2_speed_defense_status_immunity_active"] = true
	Controller.new().apply_motion(Vector2(0.0, -18.0), 1.0, flag_context, _deps(_flying_power_state(), flag_ai))
	_expect(bool(flag_ai.boss_dash_active) and is_zero_approx(_kb_vel(flag_ai)), "context immunity flag also skips knockback and dash cancel")
	# 면역이 아니면(속도방어 없음) 같은 픽스처에서 대시가 정리된다(대조).
	var plain_ai: RefCounted = BossAi.new()
	plain_ai._start_boss_dash(-1, 160.0, 190.0, ai_context)
	var plain_deps := _deps(_flying_power_state(), plain_ai)
	plain_deps["stage2_boss_skill_state"] = Stage2.new()
	Controller.new().apply_motion(Vector2(0.0, -18.0), 1.0, context, plain_deps)
	_expect(not bool(plain_ai.boss_dash_active), "control: without speed defense the dash is cancelled")


# 실플레이 12차(2026-09-17) 재현: 보스가 공에 맞춰 선 정면 가드 자세에서 실제 AI 추적(파워스매싱 반응 배율 포함)이 돌아도
# 접촉 시점에 패들이 공 x 를 덮지 못해야 한다(옛 정면 제외는 fired 조차 안 됐다).
func _guard_break_under_tracking() -> void:
	for combo in [0, 3]:
		for start_offset in [0.0, 20.0]:
			for ball_speed in [14.0, 22.0]:
				var power := _flying_power_state()
				var ai: RefCounted = BossAi.new()
				var controller: RefCounted = Controller.new()
				var ball := Vector2(380.0, 400.0)
				var ball_vel := Vector2(0.0, -ball_speed)
				var boss_pos := Vector2(ball.x + start_offset - BOSS_WIDTH * 0.5, BOSS_POS.y)
				var fired_frame := -1
				var frame := 0
				while ball.y > BOSS_POS.y + 40.0 and frame < 200:
					var ai_context := _ai_context(ball, ball_vel)
					ai_context["power_smashing_parabola_active"] = true
					ai_context["power_smashing_combo_consumed"] = combo
					ai_context["waiting_for_serve"] = false
					ai_context["boss_dash_enabled"] = false
					boss_pos = (ai.update(1.0 / 60.0, boss_pos, 0.0, ai_context) as Dictionary).get("boss_pos", boss_pos)
					controller.apply_motion(ball_vel, 1.0, _context(ball, ball_vel, boss_pos), _deps(power, ai))
					if fired_frame < 0 and controller.get_shockwave_count() > 0:
						fired_frame = frame
					ball += ball_vel
					frame += 1
				var boss_center := boss_pos.x + BOSS_WIDTH * 0.5
				_expect(fired_frame >= 0, "shockwave fires before contact (combo %d, offset %.0f, speed %.0f)" % [combo, start_offset, ball_speed])
				_expect(absf(boss_center - ball.x) > BOSS_WIDTH * 0.5 + 8.0, "boss no longer covers the ball at contact (combo %d, offset %.0f, speed %.0f, dx %.1f)" % [combo, start_offset, ball_speed, boss_center - ball.x])


func _gates() -> void:
	var cases := [
		["out of side range", Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 + 50.0 + 111.0, 165.0), Vector2(0.0, -18.0), BOSS_POS],
		["ball descending", Vector2(BOSS_POS.x + 140.0, 165.0), Vector2(0.0, 12.0), BOSS_POS],
		["ball already above the boss", Vector2(BOSS_POS.x + 140.0, 10.0), Vector2(0.0, -18.0), BOSS_POS],
		["ball still far below the reach", Vector2(BOSS_POS.x + 140.0, 65.0 + Controller.SHOCKWAVE_REACH_Y + 1.0), Vector2(0.0, -18.0), BOSS_POS],
	]
	# 정면(보스 중심 = 공 x): 공의 x 속도 방향으로, x 속도 0 이면 벽에서 먼 쪽(왼쪽 보스 → 오른쪽)으로 민다.
	var centred := Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5, 165.0)
	for entry in [[Vector2(3.0, -18.0), 1.0, "ball drifting right"], [Vector2(-3.0, -18.0), -1.0, "ball drifting left"], [Vector2(0.0, -18.0), 1.0, "no drift: away from the near (left) wall"]]:
		var centred_ai: RefCounted = BossAi.new()
		Controller.new().apply_motion(entry[0], 1.0, _context(centred, entry[0]), _deps(_flying_power_state(), centred_ai))
		_expect(is_equal_approx(_kb_vel(centred_ai), float(entry[1]) * Controller.SHOCKWAVE_KNOCKBACK_VEL), "centred boss is pushed (%s, vel %.1f)" % [str(entry[2]), _kb_vel(centred_ai)])
	var right_ai: RefCounted = BossAi.new()
	var right_boss := Vector2(600.0, 25.0)
	Controller.new().apply_motion(Vector2(0.0, -18.0), 1.0, _context(Vector2(right_boss.x + BOSS_WIDTH * 0.5, 165.0), Vector2(0.0, -18.0), right_boss), _deps(_flying_power_state(), right_ai))
	_expect(is_equal_approx(_kb_vel(right_ai), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "centred boss near the right wall is pushed left")
	for entry in cases:
		var ai: RefCounted = BossAi.new()
		var controller: RefCounted = Controller.new()
		controller.apply_motion(entry[2], 1.0, _context(entry[1], entry[2], entry[3]), _deps(_flying_power_state(), ai))
		_expect(is_zero_approx(_kb_vel(ai)) and controller.get_shockwave_count() == 0, "no push: %s" % str(entry[0]))
	# 비행이 아니면(포물선 없음) 밀지 않는다.
	var idle_ai: RefCounted = BossAi.new()
	Controller.new().apply_motion(Vector2(0.0, -18.0), 1.0, _context(Vector2(BOSS_POS.x + 140.0, 165.0), Vector2(0.0, -18.0)), _deps(PowerState.new(), idle_ai))
	_expect(is_zero_approx(_kb_vel(idle_ai)), "no push without a flying power smash")
	# 가장자리 110px 안쪽 경계(109)는 민다.
	var edge_ai: RefCounted = BossAi.new()
	Controller.new().apply_motion(Vector2(0.0, -18.0), 1.0, _context(Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 + 50.0 + 109.0, 165.0), Vector2(0.0, -18.0)), _deps(_flying_power_state(), edge_ai))
	_expect(is_equal_approx(_kb_vel(edge_ai), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "edge gap 109 still pushes (ball right of the boss pushes it left)")
	# 보스 경직(검기파 적중 등)이 진행 중이면 AI 가 넉백 적용 전에 반환하므로 걸지 않는다(얼었다 뒤늦게 재개 방지).
	var stunned_ai: RefCounted = BossAi.new()
	var stunned_status: RefCounted = Status.new()
	stunned_status.apply_status("boss", "stun", 27.0, {"knockback_vel": -25.2, "knockback_frames": 18.0, "knockback_decay_per_frame": 0.92, "knockback_stop_threshold": 0.3, "knockback_active": true, "cleansable": true}, "ricochet_slash")
	var stunned_controller: RefCounted = Controller.new()
	stunned_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(Vector2(BOSS_POS.x + 140.0, 165.0), Vector2(0.0, -18.0)), _deps(_flying_power_state(), stunned_ai, stunned_status))
	_expect(is_zero_approx(_kb_vel(stunned_ai)) and stunned_controller.get_shockwave_count() == 0, "a stunned boss is not given a second knockback")


func _once_per_flight_and_replace_rule() -> void:
	var power := _flying_power_state()
	var ai: RefCounted = BossAi.new()
	var controller: RefCounted = Controller.new()
	var ball := Vector2(BOSS_POS.x + 140.0, 165.0)
	var deps := _deps(power, ai)
	for frame in range(6):
		controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball - Vector2(0.0, float(frame) * 10.0), Vector2(0.0, -18.0)), deps)
	_expect(controller.get_shockwave_count() == 1, "one push per flight even while the ball keeps passing (%d)" % controller.get_shockwave_count())
	# 비행 종료 → 새 비행이면 다시 민다.
	power.runtime_state.finish_motion()
	controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), deps)
	_expect(controller.get_shockwave_count() == 1, "no push after the flight ended")
	var again := _flying_power_state()
	deps["power_state"] = again
	ai.clear_paddle_hit_knockback()
	controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), deps)
	_expect(controller.get_shockwave_count() == 2, "a new flight pushes again")
	# 기존 더 센 넉백(예: 25.2, 잔여 1f)은 덮어쓰지도 타이머를 늘리지도 않는다.
	var strong_ai: RefCounted = BossAi.new()
	strong_ai.start_paddle_hit_knockback(-25.2, 1.0, 0.92, true)
	var strong_controller: RefCounted = Controller.new()
	strong_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), _deps(_flying_power_state(), strong_ai))
	_expect(is_equal_approx(_kb_vel(strong_ai), -25.2) and is_equal_approx(float(strong_ai.paddle_hit_knockback_timer), 1.0) and strong_controller.get_shockwave_count() == 0, "a stronger existing knockback keeps its velocity and timer")
	# 첫 비행이 1틱으로 끝나는 경계(코덱스 리뷰 7fb088672): 경과 시간이 같아도 세대가 다르면 다시 민다.
	var relaunch_power := _flying_power_state()
	var relaunch_ai: RefCounted = BossAi.new()
	var relaunch_controller: RefCounted = Controller.new()
	var relaunch_deps := _deps(relaunch_power, relaunch_ai)
	relaunch_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), relaunch_deps)
	_expect(relaunch_controller.get_shockwave_count() == 1, "first launch pushes once")
	relaunch_ai.clear_paddle_hit_knockback()
	relaunch_power.reset()
	relaunch_power.begin_activation(1, 1.0, 0, 30.0)
	relaunch_power.update_freeze(1.0, 0.3)
	relaunch_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), relaunch_deps)
	_expect(relaunch_controller.get_shockwave_count() == 2 and is_equal_approx(_kb_vel(relaunch_ai), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "relaunch without an idle frame pushes again (%d)" % relaunch_controller.get_shockwave_count())


func _production_path() -> void:
	# 공 경로: ball_frame_motion_controller.apply_power_motion → power_motion_controller.apply_motion (실제 deps 키).
	var power := _flying_power_state()
	var ai: RefCounted = BossAi.new()
	var controller: RefCounted = Controller.new()
	var scene := {"ball_pos": Vector2(BOSS_POS.x + 140.0, 165.0), "ball_vel": Vector2(0.0, -18.0)}
	var context := {"selected_character_type": "smasher", "boss_pos": BOSS_POS, "boss_paddle_width": BOSS_WIDTH, "width": 760.0, "height": 750.0,
		"power_smash_gravity_effect": 0.0, "power_smash_boost_duration": 0.0, "current_msec": 1000}
	Motion.new().apply_power_motion(scene, 1.0, context, {"power_motion_controller": controller, "power_state": power, "ai_state": ai, "status_effect_state": Status.new()})
	_expect(controller.get_shockwave_count() == 1 and is_equal_approx(_kb_vel(ai), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "production ball pass triggers the shockwave (ball right of boss → push left)")
	_expect(scene.has("ball_vel"), "production pass keeps the motion result")
	# 다른 캐릭터면 파워 모션 자체가 돌지 않는다.
	var other_controller: RefCounted = Controller.new()
	Motion.new().apply_power_motion(scene.duplicate(), 1.0, {"selected_character_type": "viper", "boss_pos": BOSS_POS, "boss_paddle_width": BOSS_WIDTH}, {"power_motion_controller": other_controller, "power_state": _flying_power_state(), "ai_state": BossAi.new()})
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
