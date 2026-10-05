extends SceneTree

## 혼란의 틈 본 공 자리 넘김 생산 씰 (2026-10-05).
## 사용자 "혼란의틈의 공이 일반 공과 동일한 물리타격을 가지게해줘 현재 혼란의틈 공은 초식 사용이안됨
## ( 한미량의 천뢰격 , 벽력타 등이 발동이안됨)".
## 제품 부트(한미량, 1층)에서 실제 전투 물리 프레임(battle_scene_shell._physics_process → 프레임 흐름 → 입력 리더 →
## 플레이어 조작 → 보스 AI → update_ball → 틈 다리)을 한 틱씩 돌리고 실제 Input 액션을 누른다.
##  1) 천뢰격: 플레이어 쪽으로 내려오는 틈의 공이 접촉 전에 본 공 자리를 넘겨받고(본 공 활성·같은 위치), ui_accept 를
##     누른 채 받아치면 실 파워스매싱이 발동 정지에 들어간다. 정지 동안 다른 틈의 공도 멈춘다.
##  2) 반대: 천뢰격 비행(소유) 중에는 플레이어에게 내려오는 두 번째 공이 본 공 자리를 넘겨받지 않고 틈 물리로 튕긴다.
##  3) 본 공 자리 공이 보스 쪽 골라인을 나가면 실 update_ball 득점 콜백이 다리로 가서 즉시 차감되고(전광판 없음,
##     본 공 주차) 천뢰격 비행 상태가 정리된다.
##  4) 벽력타: 비운 본 공 자리를 다음 공이 넘겨받고 ui_right + ui_accept 를 접촉 직전에 누르면 실 드라이브가 발동한다.
##  5) 최저속: 틈 날씨 동안 실 공 물리의 랠리 최저속이 원래의 70%라 넘겨받은 공이 원래 속도로 당겨지지 않는다.
##     반대: 틈이 닫히면 원래 최저속이다.
##  6) 타구 가속이 쌓이지 않는다(사용자 2026-10-05 "혼란의틈 공이 플레이어나 보스가 때리면 급격히 빨라지는 문제"):
##     실제 타구의 순간 가속(임팩트 부스트)이 남은 공을 틈 물리로 내려놓아도 기본 속도는 그대로이고 부스트는 본 공처럼
##     잦아들며, 다시 본 공 자리를 넘겨받을 때 기본 속도·부스트가 그대로 돌아간다(가속이 기본 속도로 굳어 쌓이지 않음).

const MainScene := preload("res://scenes/main.tscn")
const WeatherRiftState := preload("res://scripts/stages/common/weather_rift_state.gd")
const BallSpeedPolicy := preload("res://scripts/ball/ball_speed_policy.gd")
const TICK := 1.0 / 60.0
const EXPECTED_LEG_COUNT := 6

var _main: Node
var _registry: Object
var _failures: Array[String] = []
var _leg_count := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_main = MainScene.instantiate()
	root.add_child(_main)
	current_scene = _main
	var ready := false
	for _frame in range(7200):
		await process_frame
		var warm: Object = _module("battle_boot_warmup_controller")
		if warm != null and warm.is_finished():
			ready = true
			break
	if not ready:
		_fail("production prewarm did not finish")
		_finish()
		return
	print("RIFT-HANDOFF production boot ready")
	_main.set_process(false)
	_main.set_physics_process(false)
	_registry = _main.get("gameplay_modules")
	_open_battle()
	var weather: Object = _module("weather_event_state")
	var driver: Object = _module("battle_scene_weather_update_driver")
	var started: Dictionary = driver.debug_force_weather_event("rift", _main, _registry)
	_expect(bool(started.get("started", false)) and weather.is_rift_open(), "rift opens through the production debug driver")
	_expect(bool(driver.try_begin_rift_serve(_main, _registry)), "serve hands the round to the rift")
	var rift: Object = weather.get_rift_state()
	var bridge: Object = driver.get_rift_bridge()
	# 자동 발사는 멈추고(남은 두 공은 대기) 첫 공 하나로 시작한다. 남은 공이 있어 본 공 놓침은 즉시 차감이다.
	rift.set("_launch_timer_frames", 1.0e9)
	_place_flying(rift, 0, 501, _paddle_center() + Vector2(0.0, -150.0), Vector2(0.0, rift.base_speed))
	rift.launched_count = 1
	await _verify_power_smash_on_handed_ball(rift, bridge)
	await _verify_owned_main_keeps_slot(rift, bridge)
	await _verify_main_miss_live_deduction(rift, bridge)
	await _verify_drive_on_handed_ball(rift, bridge)
	await _verify_hit_burst_does_not_ratchet(driver, weather)
	_verify_rift_minimum_speed(weather)
	Input.action_release("ui_accept")
	Input.action_release("ui_right")
	_finish()


func _open_battle() -> void:
	for key in ["penguin_logo_intro", "stage_landing_intro", "stage_ball_spawn_intro"]:
		var intro: Object = _module(key)
		if intro != null:
			if intro.has_method("reset"):
				intro.reset()
			intro.set("active", false)
	var flow: Object = _module("battle_scene_flow_controller")
	flow.set("_battle_initialized", true)
	flow.set("_stage_landing_intro_started", true)
	flow.set("_ball_spawn_intro_started", true)
	var tower: Object = _module("tower_ascent_flow_owner")
	if tower != null:
		tower.set("_map_overlay_active", false)
		tower.set("_map_overlay_closing", false)
		tower.set("_active", false)
		tower.set("_phase", 0)
	_module("round_flow_state").prepare_serve_after_intro()
	_module("battle_scene_ball_update_driver").reset_ball(_main, _registry)


# --- 1) 천뢰격 ------------------------------------------------------------------------------------

func _verify_power_smash_on_handed_ball(rift: Object, bridge: Object) -> void:
	_leg_count += 1
	var power: Object = _module("smasher_power_smash_state")
	_main.set("special_gauge", 500.0)
	_module("smasher_drive_input_state").reset_cooldowns()
	Input.action_press("ui_accept")
	await _step(1)
	_expect(int(rift.main_index) == 0 and bridge.promotion_count == 1, "descending rift ball takes the main-ball slot before contact")
	_expect(bool(_main.get("ball_active")), "the handed-over rift ball is the live main ball")
	var activated := false
	for _frame in 90:
		await _step(1)
		if power.is_freeze_active() or power.is_parabola_active():
			activated = true
			break
	print("RIFT-HANDOFF power frames gauge=%.0f main=%d" % [float(_main.get("special_gauge")), int(rift.main_index)])
	_expect(activated, "천뢰격 fires on the handed-over rift ball through the real paddle bounce")
	_expect(int(rift.main_index) == 0, "the rift ball stays in the main slot through the skill")
	# 발동 정지 동안 다른 틈의 공도 멈춘다.
	_place_flying(rift, 1, 502, Vector2(_field_width() * 0.25, 300.0), Vector2(3.0, -4.0))
	var frozen_pos: Vector2 = rift.balls[1].pos
	await _step(2)
	_expect(power.is_freeze_active(), "power smash freeze is still running (test window)")
	_expect(Vector2(rift.balls[1].pos) == frozen_pos, "other rift balls hold still during the 천뢰격 freeze")
	Input.action_release("ui_accept")


# --- 2) 소유된 본 공은 자리를 내주지 않는다 --------------------------------------------------------------

func _verify_owned_main_keeps_slot(rift: Object, bridge: Object) -> void:
	_leg_count += 1
	var power: Object = _module("smasher_power_smash_state")
	for _frame in 200:
		if not power.is_freeze_active():
			break
		await _step(1)
	_expect(power.is_parabola_active(), "천뢰격 flight follows the freeze")
	# 두 번째 공을 플레이어 패들 위로 내려보낸다(천뢰격 비행 중).
	_place_flying(rift, 1, 502, _paddle_center() + Vector2(0.0, -90.0), Vector2(0.0, rift.base_speed))
	var held_before := int(bridge.held_handoff_count)
	var deflected := false
	for _frame in 40:
		await _step(1)
		if int(rift.balls[1].state) == WeatherRiftState.SLOT_FLYING and Vector2(rift.balls[1].vel).y < 0.0:
			deflected = true
			break
	_expect(int(rift.main_index) == 0, "an owned main ball (천뢰격 flight) keeps the main slot")
	_expect(int(bridge.held_handoff_count) > held_before, "the waiting candidate is held while the main ball is owned")
	_expect(deflected, "the second ball bounces off the paddle through rift physics")
	_expect(power.is_parabola_active(), "the 천뢰격 flight was not cut by the second ball")


# --- 3) 본 공 자리 공의 놓침 = 즉시 차감 -----------------------------------------------------------------

func _verify_main_miss_live_deduction(rift: Object, bridge: Object) -> void:
	_leg_count += 1
	var board: Object = _module("scoreboard_state")
	var score: Object = _module("match_score_state")
	var before := int(score.get("player_score"))
	# 천뢰격 공을 보스 줄 위로 보내 골라인을 나가게 한다(보스는 비켜 둔다).
	_main.set("ball_pos", Vector2(_field_width() * 0.5, 30.0))
	_main.set("ball_pos_prev", Vector2(_field_width() * 0.5, 30.0))
	_main.set("ball_vel", Vector2(0.0, -14.0))
	var routed := false
	for _frame in 20:
		_main.set("boss_pos", Vector2(-4000.0, 25.0))
		await _step(1)
		if int(bridge.main_live_deduction_count) > 0:
			routed = true
			break
	_expect(routed, "the main-slot ball's goal goes through the rift bridge")
	_expect(int(score.get("player_score")) == before + 1, "the boss miss scores immediately for the player")
	_expect(not board.is_active(), "an immediate deduction opens no scoreboard")
	_expect(not bool(_main.get("ball_active")) and int(rift.main_index) < 0, "the main ball is parked and the slot is free")
	var power: Object = _module("smasher_power_smash_state")
	_expect(not power.is_parabola_active() and not power.is_freeze_active(), "the scored ball's 천뢰격 flight is released")


# --- 4) 벽력타 ------------------------------------------------------------------------------------

func _verify_drive_on_handed_ball(rift: Object, bridge: Object) -> void:
	_leg_count += 1
	# 기력 200: 벽력타(150)는 되고 천뢰격(300)은 안 된다. 쿨타임은 비운다.
	_main.set("special_gauge", 200.0)
	_module("smasher_drive_input_state").reset_cooldowns()
	_place_flying(rift, 1, 503, _paddle_center() + Vector2(0.0, -110.0), Vector2(0.0, rift.base_speed))
	await _step(1)
	_expect(int(rift.main_index) == 1, "the next descending ball takes the free main slot")
	var line_y: float = float(Vector2(_main.get("player_pos")).y) - WeatherRiftState.HITBOX_PADDING - WeatherRiftState.BALL_HALF
	var drive_seen := false
	var pressed := false
	for _frame in 60:
		var ball_pos: Vector2 = _main.get("ball_pos")
		var ball_vel: Vector2 = _main.get("ball_vel")
		if not pressed and ball_vel.y > 0.0 and (line_y - ball_pos.y) / maxf(0.1, ball_vel.y * float(_main.get("ball_impact_boost"))) <= 3.0:
			# 방향키와 버튼을 같은 프레임에 눌러 접촉 직전에 벽력타 명령을 넣는다(입력 간격 4프레임 안).
			Input.action_press("ui_right")
			Input.action_press("ui_accept")
			pressed = true
		await _step(1)
		if bool(_main.get("drive_ball_active")):
			drive_seen = true
			break
	Input.action_release("ui_right")
	Input.action_release("ui_accept")
	print("RIFT-HANDOFF drive pressed=%s gauge=%.0f" % [str(pressed), float(_main.get("special_gauge"))])
	_expect(pressed and drive_seen, "벽력타 fires on the handed-over rift ball through the real paddle bounce")
	_expect(int(rift.main_index) == 1 and int(bridge.promotion_count) >= 2, "벽력타 ball is the rift ball in the main slot")


# --- 6) 타구 가속이 쌓이지 않는다 -------------------------------------------------------------------

func _verify_hit_burst_does_not_ratchet(driver: Object, weather: Object) -> void:
	_leg_count += 1
	# 새 틈(초식 없이 평타만): 기력 0, 입력 없음.
	driver.debug_force_weather_event("rift", _main, _registry)
	_expect(bool(driver.try_begin_rift_serve(_main, _registry)), "a fresh rift barrage starts")
	var rift: Object = weather.get_rift_state()
	var bridge: Object = driver.get_rift_bridge()
	rift.set("_launch_timer_frames", 1.0e9)
	rift.launched_count = 1
	_main.set("special_gauge", 0.0)
	_place_flying(rift, 0, 601, _paddle_center() + Vector2(0.0, -150.0), Vector2(0.0, rift.base_speed))
	var base_after_hit := 0.0
	var boost_after_hit := 0.0
	for _frame in 60:
		await _step(1)
		var vel: Vector2 = _main.get("ball_vel")
		if int(rift.main_index) == 0 and vel.y < 0.0:
			base_after_hit = vel.length()
			boost_after_hit = float(_main.get("ball_impact_boost"))
			break
	print("RIFT-HANDOFF burst base=%.3f boost=%.3f" % [base_after_hit, boost_after_hit])
	_expect(base_after_hit > 0.0 and boost_after_hit > 1.2, "the real paddle hit gives the handed-over ball its launch burst (boost %.2f)" % boost_after_hit)
	var peak := base_after_hit * boost_after_hit
	# 부스트가 높을 때 다음 공이 내려와 본 공 자리를 바꾼다.
	_place_flying(rift, 1, 602, _paddle_center() + Vector2(0.0, -60.0), Vector2(0.0, rift.base_speed))
	await _step(1)
	_expect(int(rift.main_index) == 1, "the next ball takes the slot while the first one is still bursting")
	var slot0: Dictionary = rift.balls[0]
	var demoted_base := Vector2(slot0.vel).length()
	print("RIFT-HANDOFF demoted base=%.3f boost=%.3f" % [demoted_base, float(slot0.get("boost", 1.0))])
	_expect(absf(demoted_base - base_after_hit) <= base_after_hit * 0.02, "the demoted ball keeps its base speed (%.2f vs %.2f), not the burst peak" % [demoted_base, base_after_hit])
	for _frame in 30:
		_main.set("boss_pos", Vector2(-4000.0, 25.0))
		await _step(1)
	var effective := Vector2(slot0.vel).length() * float(slot0.get("boost", 1.0))
	print("RIFT-HANDOFF after 30 frames effective=%.3f peak=%.3f" % [effective, peak])
	_expect(int(slot0.state) == WeatherRiftState.SLOT_FLYING and effective < peak * 0.75, "the burst settles on rift physics like on the main ball (%.2f of peak %.2f)" % [effective, peak])
	# 다시 넘겨받을 때 기본 속도·부스트가 그대로 돌아간다.
	_main.set("ball_vel", Vector2(0.0, -float(Vector2(_main.get("ball_vel")).length())))
	var base_before_return := Vector2(slot0.vel).length()
	var boost_before_return := float(slot0.get("boost", 1.0))
	slot0.pos = _paddle_center() + Vector2(0.0, -60.0)
	slot0.vel = Vector2(0.0, base_before_return)
	await _step(1)
	var returned := int(rift.main_index) == 0
	var main_base := Vector2(_main.get("ball_vel")).length()
	print("RIFT-HANDOFF returned=%s main_base=%.3f slot_base=%.3f boost=%.3f/%.3f" % [str(returned), main_base, base_before_return, float(_main.get("ball_impact_boost")), boost_before_return])
	_expect(returned and absf(main_base - base_before_return) <= base_before_return * 0.02, "a returning ball brings its base speed back, not a baked burst")
	_expect(returned and absf(float(_main.get("ball_impact_boost")) - boost_before_return) <= 0.05, "a returning ball keeps its decayed boost")
	_expect(bridge.promotion_count >= 3, "the leg went through real handoffs")


# --- 5) 틈 동안 랠리 최저속 70% ----------------------------------------------------------------------

func _verify_rift_minimum_speed(weather: Object) -> void:
	_leg_count += 1
	var physics: Object = _module("ball_physics")
	var base_policy := BallSpeedPolicy.new()
	var base_min: float = base_policy.get_minimum_rally_speed({"current_stage": 1, "ai_mode": "champion"})
	var rift_min: float = physics.get_minimum_rally_speed()
	_expect(absf(rift_min - base_min * WeatherRiftState.SPEED_RATIO) < 0.001, "rift weather lowers the rally floor to 70%% (%.3f vs %.3f)" % [rift_min, base_min])
	_expect(is_equal_approx(BallSpeedPolicy.RIFT_MINIMUM_SPEED_MULT, WeatherRiftState.SPEED_RATIO), "speed policy rift floor matches the rift launch ratio")
	var slow := Vector2(0.0, base_min * WeatherRiftState.SPEED_RATIO)
	_expect(physics.enforce_minimum_rally_speed(slow).is_equal_approx(slow), "a 70%% rift ball is not pulled back to the serve speed")
	weather.force_end_weather_event(_main, _registry)
	_expect(absf(float(physics.get_minimum_rally_speed()) - base_min) < 0.001, "closing the rift restores the normal rally floor")


# --- 고정물 ----------------------------------------------------------------------------------------

# 한 틱 = 실제 전투 물리 프레임 한 번 + 엔진 물리 프레임 한 번. 입력 리더는 엔진 물리 프레임 번호로 같은 프레임
# 스냅숏을 묶으므로(GRT-019) 엔진 프레임을 넘기지 않으면 누른 키가 다음 틱에 보이지 않는다.
func _step(frames: int) -> void:
	for _i in frames:
		_main._physics_process(TICK)
		await physics_frame


func _place_flying(rift: Object, index: int, serial: int, pos: Vector2, vel: Vector2) -> void:
	var slot: Dictionary = rift.balls[index]
	slot.state = WeatherRiftState.SLOT_FLYING
	slot.serial = serial
	slot.pos = pos
	slot.vel = vel
	slot.speed = vel.length()
	slot.cooldown = 0.0
	slot.launched_msec = Time.get_ticks_msec() - 1000


func _paddle_center() -> Vector2:
	var pos: Vector2 = _main.get("player_pos")
	return Vector2(pos.x + float(_main.get("player_paddle_width")) * 0.5, pos.y)


func _field_width() -> float:
	return float(_main.get("playfield_width"))


func _module(key: String) -> Object:
	if _registry == null:
		_registry = _main.get("gameplay_modules") if _main != null else null
	if _registry == null:
		return null
	return _registry.get_instance(key)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _fail(message: String) -> void:
	_failures.append(message)


func _finish() -> void:
	_expect(_leg_count == EXPECTED_LEG_COUNT, "all %d handoff legs must execute (ran %d)" % [EXPECTED_LEG_COUNT, _leg_count])
	for failure: String in _failures:
		push_error("RIFT_HANDOFF_RED " + failure)
	print("weather_rift_handoff_production_smoke: %s failures=%d legs=%d" % [
		"ok" if _failures.is_empty() else "FAILED", _failures.size(), _leg_count])
	quit(0 if _failures.is_empty() else 1)
