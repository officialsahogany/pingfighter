extends SceneTree

# 천뢰격 충격파(실플레이 10차, 2026-09-16) 씰.
# 계약: 비격(포물선) 비행 중 공이 보스 패들 아래 150px 안으로 올라오면, 공 x 에서 보스 중심 쪽(양옆)으로 보스를
# 살짝 밀친다(넉백 6/f, 14f, 감쇠 0.85, 기존 더 센 넉백은 유지). 정면(중심 편차 < 4)·가장자리 110px 밖·내려가는 공·
# 보스 위를 지난 공은 밀지 않는다. 비행당 1회. 공 경로(apply_power_motion → 모션 컨트롤러)에서 실제로 호출된다.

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

var _failures: Array[String] = []


func _init() -> void:
	_side_push()
	_dash_and_recovery_interrupt()
	_speed_defense_immunity()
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


func _deps(power: RefCounted, status: RefCounted, ai: RefCounted = null) -> Dictionary:
	var deps := {"power_state": power, "status_effect_state": status}
	if ai != null:
		deps["ai_state"] = ai
	return deps


func _stun(status: RefCounted) -> Dictionary:
	return status.get_status("boss", "stun")


func _side_push() -> void:
	for side in [1.0, -1.0]:
		var power := _flying_power_state()
		var status: RefCounted = Status.new()
		var ai: RefCounted = BossAi.new()
		var controller: RefCounted = Controller.new()
		var ball := Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 - side * 90.0, BOSS_POS.y + 40.0 + 100.0)
		var result: Dictionary = controller.apply_motion(Vector2(2.0, -18.0), 1.0, _context(ball, Vector2(2.0, -18.0)), _deps(power, status, ai))
		_expect(result.has("ball_vel"), "motion result still carries ball_vel (side %.0f)" % side)
		var stun := _stun(status)
		_expect(not stun.is_empty() and is_equal_approx(float(stun.get("knockback_vel", 0.0)), side * Controller.SHOCKWAVE_KNOCKBACK_VEL), "boss beside the path gets a stun+knockback away from the ball (side %.0f, vel %.2f)" % [side, float(stun.get("knockback_vel", 0.0))])
		_expect(is_equal_approx(float(stun.get("remaining_frames", 0.0)), Controller.SHOCKWAVE_STUN_FRAMES) and is_equal_approx(float(stun.get("knockback_decay_per_frame", 0.0)), Controller.SHOCKWAVE_DECAY), "stagger lasts 12 frames with 0.85 knockback decay")
		_expect(controller.get_shockwave_count() == 1, "one shockwave counted")
		_expect(bool(power.effects_state.has_effects()), "shockwave spawns a visible particle cue")
		# 실제 보스 AI: 경직 컨텍스트가 실리면 AI 추적 이동을 끊고 넉백만 적용된다(실플레이 11차: 추적이 되밀던 문제).
		var context := {"ball_pos": Vector2(380.0, 400.0), "ball_vel": Vector2(0.0, 5.0), "ball_active": true, "boss_paddle_width": BOSS_WIDTH, "width": 760.0}
		context.merge(status.get_boss_ai_context(), true)
		var moved: Dictionary = ai.update(1.0 / 60.0, BOSS_POS, 0.0, context)
		var moved_pos: Vector2 = moved.get("boss_pos", BOSS_POS)
		_expect(is_equal_approx(moved_pos.x - BOSS_POS.x, side * Controller.SHOCKWAVE_KNOCKBACK_VEL), "boss AI update applies exactly the knockback and no tracking while staggered (side %.0f, dx %.2f)" % [side, moved_pos.x - BOSS_POS.x])
		_expect(is_zero_approx(float(moved.get("boss_vel", 1.0))) or is_equal_approx(float(moved.get("boss_vel", 0.0)), side * Controller.SHOCKWAVE_KNOCKBACK_VEL), "staggered boss reports the knockback velocity, not tracking speed")


# 코덱스 리뷰 P2(8f30ed87a): 보스 대시·후딜은 AI update 에서 경직 분기보다 먼저 반환한다. 충격파 수락이 둘을 정리해야 실제로 밀린다.
func _dash_and_recovery_interrupt() -> void:
	for mode in ["dash", "recovery"]:
		var power := _flying_power_state()
		var status: RefCounted = Status.new()
		var ai: RefCounted = BossAi.new()
		var ai_context := {"ball_pos": Vector2(260.0, 165.0), "ball_vel": Vector2(0.0, -18.0), "ball_active": true, "boss_paddle_width": BOSS_WIDTH, "width": 760.0, "play_left": 0.0, "play_right": 760.0}
		if mode == "dash":
			ai._start_boss_dash(-1, 160.0, 190.0, ai_context)
			_expect(bool(ai.boss_dash_active), "fixture: boss dash is running")
		else:
			ai.boss_dash_stun_timer_frames = 24.0
			ai.boss_dash_stun_total_frames = 36.0
		var controller: RefCounted = Controller.new()
		var ball := Vector2(BOSS_POS.x + 140.0, 165.0)
		controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), _deps(power, status, ai))
		_expect(controller.get_shockwave_count() == 1, "%s: shockwave still fires" % mode)
		_expect(not bool(ai.boss_dash_active) and is_zero_approx(float(ai.boss_dash_stun_timer_frames)) and is_zero_approx(float(ai.boss_dash_stun_total_frames)), "%s: shockwave clears the boss dash and its recovery" % mode)
		var context := ai_context.duplicate()
		context.merge(status.get_boss_ai_context(), true)
		var moved: Dictionary = ai.update(1.0 / 60.0, BOSS_POS, 0.0, context)
		var dx: float = (moved.get("boss_pos", BOSS_POS) as Vector2).x - BOSS_POS.x
		_expect(is_equal_approx(dx, -Controller.SHOCKWAVE_KNOCKBACK_VEL), "%s: next boss AI update applies the shockwave knockback instead of the %s (dx %.2f)" % [mode, mode, dx])
		# 12프레임 동안 계속 밀린다(status 감쇠 틱 포함).
		var pos := BOSS_POS
		var total := 0.0
		for frame in range(int(Controller.SHOCKWAVE_STUN_FRAMES)):
			var tick_context := ai_context.duplicate()
			tick_context.merge(status.get_boss_ai_context(), true)
			var step: Dictionary = ai.update(1.0 / 60.0, pos, 0.0, tick_context)
			var next_pos: Vector2 = step.get("boss_pos", pos)
			total += next_pos.x - pos.x
			pos = next_pos
			status.update(1.0)
		_expect(total < -20.0, "%s: boss is displaced over the stagger (%.1f px)" % [mode, total])


# 코덱스 리뷰 P2(aa17aaa44): 2층 속도방어 면역 중엔 경직도 대시 취소도 하지 않는다(대시 취소는 면역 처리로 되돌릴 수 없다).
func _speed_defense_immunity() -> void:
	var stage2: RefCounted = Stage2.new()
	stage2._activate_speed_defense(520.0, {}, {"boss_pos": BOSS_POS, "boss_paddle_width": BOSS_WIDTH, "boss_hitbox_height": 40.0})
	_expect(bool(stage2.is_boss_status_immune()), "fixture: real stage 2 speed defense grants status immunity")
	var status: RefCounted = Status.new()
	var ai: RefCounted = BossAi.new()
	var ai_context := {"ball_pos": Vector2(260.0, 165.0), "ball_vel": Vector2(0.0, -18.0), "ball_active": true, "boss_paddle_width": BOSS_WIDTH, "width": 760.0, "play_left": 0.0, "play_right": 760.0}
	ai._start_boss_dash(-1, 160.0, 190.0, ai_context)
	var controller: RefCounted = Controller.new()
	var deps := _deps(_flying_power_state(), status, ai)
	deps["stage2_boss_skill_state"] = stage2
	var context := _context(Vector2(BOSS_POS.x + 140.0, 165.0), Vector2(0.0, -18.0))
	context["current_stage"] = 2
	controller.apply_motion(Vector2(0.0, -18.0), 1.0, context, deps)
	_expect(bool(ai.boss_dash_active), "immune boss keeps its dash")
	_expect(_stun(status).is_empty() and controller.get_shockwave_count() == 0, "immune boss gets no stagger and no shockwave count")
	# 컨텍스트 플래그만으로도 같은 판정(deps 에 stage2 상태가 없을 때).
	var flag_status: RefCounted = Status.new()
	var flag_ai: RefCounted = BossAi.new()
	flag_ai._start_boss_dash(-1, 160.0, 190.0, ai_context)
	var flag_context := _context(Vector2(BOSS_POS.x + 140.0, 165.0), Vector2(0.0, -18.0))
	flag_context["stage2_speed_defense_status_immunity_active"] = true
	Controller.new().apply_motion(Vector2(0.0, -18.0), 1.0, flag_context, _deps(_flying_power_state(), flag_status, flag_ai))
	_expect(bool(flag_ai.boss_dash_active) and _stun(flag_status).is_empty(), "context immunity flag also skips stagger and dash cancel")
	# 면역이 아니면(속도방어 없음) 같은 픽스처에서 대시가 정리된다(대조).
	var plain_ai: RefCounted = BossAi.new()
	plain_ai._start_boss_dash(-1, 160.0, 190.0, ai_context)
	var plain_deps := _deps(_flying_power_state(), Status.new(), plain_ai)
	plain_deps["stage2_boss_skill_state"] = Stage2.new()
	Controller.new().apply_motion(Vector2(0.0, -18.0), 1.0, context, plain_deps)
	_expect(not bool(plain_ai.boss_dash_active), "control: without speed defense the dash is cancelled")


func _gates() -> void:
	var cases := [
		["deadzone (boss centred on the ball)", Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5, 165.0), Vector2(0.0, -18.0), BOSS_POS],
		["out of side range", Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 + 50.0 + 111.0, 165.0), Vector2(0.0, -18.0), BOSS_POS],
		["ball descending", Vector2(BOSS_POS.x + 140.0, 165.0), Vector2(0.0, 12.0), BOSS_POS],
		["ball already above the boss", Vector2(BOSS_POS.x + 140.0, 10.0), Vector2(0.0, -18.0), BOSS_POS],
		["ball still far below the reach", Vector2(BOSS_POS.x + 140.0, 65.0 + 151.0), Vector2(0.0, -18.0), BOSS_POS],
	]
	for entry in cases:
		var power := _flying_power_state()
		var status: RefCounted = Status.new()
		var controller: RefCounted = Controller.new()
		controller.apply_motion(entry[2], 1.0, _context(entry[1], entry[2], entry[3]), _deps(power, status))
		_expect(_stun(status).is_empty() and controller.get_shockwave_count() == 0, "no push: %s" % str(entry[0]))
	# 비행이 아니면(포물선 없음) 밀지 않는다.
	var idle: RefCounted = PowerState.new()
	var idle_status: RefCounted = Status.new()
	Controller.new().apply_motion(Vector2(0.0, -18.0), 1.0, _context(Vector2(BOSS_POS.x + 140.0, 165.0), Vector2(0.0, -18.0)), _deps(idle, idle_status))
	_expect(_stun(idle_status).is_empty(), "no push without a flying power smash")
	# 가장자리 110px 안쪽 경계(109)는 민다.
	var edge_status: RefCounted = Status.new()
	Controller.new().apply_motion(Vector2(0.0, -18.0), 1.0, _context(Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 + 50.0 + 109.0, 165.0), Vector2(0.0, -18.0)), _deps(_flying_power_state(), edge_status))
	_expect(is_equal_approx(float(_stun(edge_status).get("knockback_vel", 0.0)), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "edge gap 109 still pushes (ball right of the boss pushes it left)")


func _once_per_flight_and_replace_rule() -> void:
	var power := _flying_power_state()
	var status: RefCounted = Status.new()
	var controller: RefCounted = Controller.new()
	var ball := Vector2(BOSS_POS.x + 140.0, 165.0)
	var deps := _deps(power, status)
	for frame in range(6):
		controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball - Vector2(0.0, float(frame) * 10.0), Vector2(0.0, -18.0)), deps)
	_expect(controller.get_shockwave_count() == 1, "one push per flight even while the ball keeps passing (%d)" % controller.get_shockwave_count())
	# 비행 종료 → 새 비행이면 다시 민다.
	power.runtime_state.finish_motion()
	controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), deps)
	_expect(controller.get_shockwave_count() == 1, "no push after the flight ended")
	var again := _flying_power_state()
	deps["power_state"] = again
	controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), deps)
	_expect(controller.get_shockwave_count() == 2, "a new flight pushes again")
	# 기존 더 센 넉백 경직(예: 검기파 25.2)은 덮어쓰지 않는다.
	var strong_status: RefCounted = Status.new()
	strong_status.apply_status("boss", "stun", 27.0, {"knockback_vel": -25.2, "knockback_frames": 18.0, "knockback_decay_per_frame": 0.92, "knockback_stop_threshold": 0.3, "knockback_active": true, "cleansable": true}, "ricochet_slash")
	Controller.new().apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), _deps(_flying_power_state(), strong_status))
	var strong := _stun(strong_status)
	_expect(is_equal_approx(float(strong.get("knockback_vel", 0.0)), -25.2) and is_equal_approx(float(strong.get("remaining_frames", 0.0)), 27.0) and (strong.get("sources", []) as Array).size() == 1, "a stronger existing stagger keeps its velocity and timer, no shockwave source added")
	# 첫 비행이 1틱으로 끝나는 경계(코덱스 리뷰 7fb088672): 경과 시간이 같아도 세대가 다르면 다시 민다.
	var relaunch_power := _flying_power_state()
	var relaunch_status: RefCounted = Status.new()
	var relaunch_controller: RefCounted = Controller.new()
	var relaunch_deps := _deps(relaunch_power, relaunch_status)
	relaunch_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), relaunch_deps)
	_expect(relaunch_controller.get_shockwave_count() == 1, "first launch pushes once")
	relaunch_status.clear_status("boss", "stun", Controller.SHOCKWAVE_SOURCE)
	relaunch_power.reset()
	relaunch_power.begin_activation(1, 1.0, 0, 30.0)
	relaunch_power.update_freeze(1.0, 0.3)
	relaunch_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), relaunch_deps)
	_expect(relaunch_controller.get_shockwave_count() == 2 and is_equal_approx(float(_stun(relaunch_status).get("knockback_vel", 0.0)), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "relaunch without an idle frame pushes again (%d)" % relaunch_controller.get_shockwave_count())


func _production_path() -> void:
	# 공 경로: ball_frame_motion_controller.apply_power_motion → power_motion_controller.apply_motion (실제 deps 키).
	var power := _flying_power_state()
	var status: RefCounted = Status.new()
	var controller: RefCounted = Controller.new()
	var scene := {"ball_pos": Vector2(BOSS_POS.x + 140.0, 165.0), "ball_vel": Vector2(0.0, -18.0)}
	var context := {"selected_character_type": "smasher", "boss_pos": BOSS_POS, "boss_paddle_width": BOSS_WIDTH, "width": 760.0, "height": 750.0,
		"power_smash_gravity_effect": 0.0, "power_smash_boost_duration": 0.0, "current_msec": 1000}
	Motion.new().apply_power_motion(scene, 1.0, context, {"power_motion_controller": controller, "power_state": power, "status_effect_state": status})
	_expect(controller.get_shockwave_count() == 1 and is_equal_approx(float(_stun(status).get("knockback_vel", 0.0)), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "production ball pass triggers the shockwave (ball right of boss → push left)")
	_expect(scene.has("ball_vel"), "production pass keeps the motion result")
	# 다른 캐릭터면 파워 모션 자체가 돌지 않는다.
	var other_status: RefCounted = Status.new()
	var other_controller: RefCounted = Controller.new()
	Motion.new().apply_power_motion(scene.duplicate(), 1.0, {"selected_character_type": "viper", "boss_pos": BOSS_POS, "boss_paddle_width": BOSS_WIDTH}, {"power_motion_controller": other_controller, "power_state": _flying_power_state(), "status_effect_state": other_status})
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
