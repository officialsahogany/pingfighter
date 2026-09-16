extends SceneTree

# 천뢰격 충격파(실플레이 10차, 2026-09-16) 씰.
# 계약: 비격(포물선) 비행 중 공이 보스 패들 아래 150px 안으로 올라오면, 공 x 에서 보스 중심 쪽(양옆)으로 보스를
# 살짝 밀친다(넉백 6/f, 14f, 감쇠 0.85, 기존 더 센 넉백은 유지). 정면(중심 편차 < 4)·가장자리 110px 밖·내려가는 공·
# 보스 위를 지난 공은 밀지 않는다. 비행당 1회. 공 경로(apply_power_motion → 모션 컨트롤러)에서 실제로 호출된다.

const Controller := preload("res://scripts/characters/smasher_power_smash_motion_controller.gd")
const PowerState := preload("res://scripts/characters/smasher_power_smash_state.gd")
const BossAi := preload("res://scripts/ai/boss_ai_state.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const Config := preload("res://scripts/characters/smasher_skill_config.gd")
const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const LanguageData := preload("res://scripts/core/language_settings_data.gd")
const BOSS_POS := Vector2(300.0, 25.0)
const BOSS_WIDTH := 100.0

var _failures: Array[String] = []


func _init() -> void:
	_side_push()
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


func _side_push() -> void:
	for side in [1.0, -1.0]:
		var power := _flying_power_state()
		var ai: RefCounted = BossAi.new()
		var controller: RefCounted = Controller.new()
		var ball := Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 - side * 90.0, BOSS_POS.y + 40.0 + 100.0)
		var result: Dictionary = controller.apply_motion(Vector2(2.0, -18.0), 1.0, _context(ball, Vector2(2.0, -18.0)), {"power_state": power, "ai_state": ai})
		_expect(result.has("ball_vel"), "motion result still carries ball_vel (side %.0f)" % side)
		_expect(is_equal_approx(float(ai.paddle_hit_knockback_vel), side * Controller.SHOCKWAVE_KNOCKBACK_VEL), "boss beside the path is pushed away from the ball (side %.0f, vel %.2f)" % [side, float(ai.paddle_hit_knockback_vel)])
		_expect(is_equal_approx(float(ai.paddle_hit_knockback_timer), Controller.SHOCKWAVE_FRAMES) and is_equal_approx(float(ai.paddle_hit_knockback_decay_per_frame), Controller.SHOCKWAVE_DECAY), "push lasts 14 frames with 0.85 decay")
		_expect(controller.get_shockwave_count() == 1, "one shockwave counted")
		_expect(bool(power.effects_state.has_effects()), "shockwave spawns a visible particle cue")
		# 실제 보스 이동: 넉백은 boss_ai_state.update 가 x 를 민다(양의 넉백 = 오른쪽).
		var moved: Dictionary = ai.update(1.0 / 60.0, BOSS_POS, 0.0, {"ball_pos": Vector2(380.0, 400.0), "ball_vel": Vector2(0.0, 5.0), "ball_active": true, "boss_paddle_width": BOSS_WIDTH, "width": 760.0})
		var moved_pos: Vector2 = moved.get("boss_pos", BOSS_POS)
		_expect(signf(moved_pos.x - BOSS_POS.x) == side or moved_pos == BOSS_POS, "boss AI update moves the paddle in the push direction (side %.0f, dx %.2f)" % [side, moved_pos.x - BOSS_POS.x])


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
		var ai: RefCounted = BossAi.new()
		var controller: RefCounted = Controller.new()
		controller.apply_motion(entry[2], 1.0, _context(entry[1], entry[2], entry[3]), {"power_state": power, "ai_state": ai})
		_expect(is_zero_approx(float(ai.paddle_hit_knockback_vel)) and controller.get_shockwave_count() == 0, "no push: %s" % str(entry[0]))
	# 비행이 아니면(포물선 없음) 밀지 않는다.
	var idle: RefCounted = PowerState.new()
	var idle_ai: RefCounted = BossAi.new()
	var idle_controller: RefCounted = Controller.new()
	idle_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(Vector2(BOSS_POS.x + 140.0, 165.0), Vector2(0.0, -18.0)), {"power_state": idle, "ai_state": idle_ai})
	_expect(is_zero_approx(float(idle_ai.paddle_hit_knockback_vel)), "no push without a flying power smash")
	# 가장자리 110px 안쪽 경계(109)는 민다.
	var edge_power := _flying_power_state()
	var edge_ai: RefCounted = BossAi.new()
	var edge_controller: RefCounted = Controller.new()
	edge_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(Vector2(BOSS_POS.x + BOSS_WIDTH * 0.5 + 50.0 + 109.0, 165.0), Vector2(0.0, -18.0)), {"power_state": edge_power, "ai_state": edge_ai})
	_expect(is_equal_approx(float(edge_ai.paddle_hit_knockback_vel), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "edge gap 109 still pushes (ball right of the boss pushes it left)")


func _once_per_flight_and_replace_rule() -> void:
	var power := _flying_power_state()
	var ai: RefCounted = BossAi.new()
	var controller: RefCounted = Controller.new()
	var ball := Vector2(BOSS_POS.x + 140.0, 165.0)
	var deps := {"power_state": power, "ai_state": ai}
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
	# 기존 더 센 넉백(예: 검기파 25.2)은 덮어쓰지 않는다.
	var strong_power := _flying_power_state()
	var strong_ai: RefCounted = BossAi.new()
	strong_ai.start_paddle_hit_knockback(-12.0, 18.0, 0.92, true)
	Controller.new().apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), {"power_state": strong_power, "ai_state": strong_ai})
	_expect(is_equal_approx(float(strong_ai.paddle_hit_knockback_vel), -12.0) and is_equal_approx(float(strong_ai.paddle_hit_knockback_timer), 18.0) and is_equal_approx(float(strong_ai.paddle_hit_knockback_decay_per_frame), 0.92), "a stronger existing knockback keeps its velocity, timer and decay untouched")
	# 잔여 1프레임짜리 강한 넉백도 연장되지 않는다(코덱스 리뷰 b7408d260 P2).
	var tail_power := _flying_power_state()
	var tail_ai: RefCounted = BossAi.new()
	tail_ai.start_paddle_hit_knockback(-12.0, 1.0, 0.92, true)
	Controller.new().apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), {"power_state": tail_power, "ai_state": tail_ai})
	_expect(is_equal_approx(float(tail_ai.paddle_hit_knockback_timer), 1.0) and is_equal_approx(float(tail_ai.paddle_hit_knockback_vel), -12.0), "a strong knockback with 1 frame left is not extended to 14")
	# 서브 정리 뒤 비포물선 프레임 없이 바로 새 발사: 경과가 되감기면 플래그가 풀린다(코덱스 리뷰 b7408d260 P2).
	var relaunch_power := _flying_power_state()
	var relaunch_ai: RefCounted = BossAi.new()
	var relaunch_controller: RefCounted = Controller.new()
	var relaunch_deps := {"power_state": relaunch_power, "ai_state": relaunch_ai}
	# 첫 비행이 1틱으로 끝나는 경계(코덱스 리뷰 7fb088672): 경과 시간이 같아도 세대가 다르면 다시 민다.
	relaunch_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), relaunch_deps)
	_expect(relaunch_controller.get_shockwave_count() == 1, "first launch pushes once")
	relaunch_ai.clear_paddle_hit_knockback()
	relaunch_power.reset()
	relaunch_power.begin_activation(1, 1.0, 0, 30.0)
	relaunch_power.update_freeze(1.0, 0.3)
	relaunch_controller.apply_motion(Vector2(0.0, -18.0), 1.0, _context(ball, Vector2(0.0, -18.0)), relaunch_deps)
	_expect(relaunch_controller.get_shockwave_count() == 2 and is_equal_approx(float(relaunch_ai.paddle_hit_knockback_vel), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "relaunch without an idle frame pushes again (%d)" % relaunch_controller.get_shockwave_count())


func _production_path() -> void:
	# 공 경로: ball_frame_motion_controller.apply_power_motion → power_motion_controller.apply_motion (실제 deps 키).
	var power := _flying_power_state()
	var ai: RefCounted = BossAi.new()
	var controller: RefCounted = Controller.new()
	var scene := {"ball_pos": Vector2(BOSS_POS.x + 140.0, 165.0), "ball_vel": Vector2(0.0, -18.0)}
	var context := {"selected_character_type": "smasher", "boss_pos": BOSS_POS, "boss_paddle_width": BOSS_WIDTH, "width": 760.0, "height": 750.0,
		"power_smash_gravity_effect": 0.0, "power_smash_boost_duration": 0.0, "current_msec": 1000}
	Motion.new().apply_power_motion(scene, 1.0, context, {"power_motion_controller": controller, "power_state": power, "ai_state": ai})
	_expect(controller.get_shockwave_count() == 1 and is_equal_approx(float(ai.paddle_hit_knockback_vel), -Controller.SHOCKWAVE_KNOCKBACK_VEL), "production ball pass triggers the shockwave (ball right of boss → push left)")
	_expect(scene.has("ball_vel"), "production pass keeps the motion result")
	# 다른 캐릭터면 파워 모션 자체가 돌지 않는다.
	var other_ai: RefCounted = BossAi.new()
	var other_controller: RefCounted = Controller.new()
	Motion.new().apply_power_motion(scene.duplicate(), 1.0, {"selected_character_type": "viper", "boss_pos": BOSS_POS, "boss_paddle_width": BOSS_WIDTH}, {"power_motion_controller": other_controller, "power_state": _flying_power_state(), "ai_state": other_ai})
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
