extends SceneTree

# 피드백29-9(2026-09-18): 근두운비행 중 활주 구슬이 충전되지 않았다. smasher_player_controller 는 비행·바퀴·탑승 중 활주
# 이동 상태기를 건너뛰는데 그 안에 토큰 충전 틱까지 들어 있었다. 이제 그 프레임에는 충전 전용 틱(update_dash_recharge_only)이
# 돈다: 실제 controller.update 경로로 근두운 FLY 상태에서 토큰이 차오르고, 완료 시 HUD 플래시·소리 피드백이 일반 경로와 같다.
const Fixture := preload("res://tests/support/hud_rope_player_fixture.gd")
const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
const DashController := preload("res://scripts/characters/smasher_player_dash_controller.gd")
const SkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const SkillState := preload("res://scripts/characters/smasher_skill_state.gd")

var _failures: Array[String] = []


class FeedbackSpy:
	extends RefCounted
	var flashes := 0

	func trigger_dash_flash() -> void:
		flashes += 1


class AudioSpy:
	extends RefCounted
	var charges := 0

	func play_dash_charge() -> void:
		charges += 1


func _init() -> void:
	_airborne_recharge()
	_ground_parity()
	_recharge_only_helper()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback29_nimbus_dash_recharge_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _spend_one(fixture: Fixture) -> void:
	# 토큰 하나를 실제 소비해 충전 타이머를 건다(기본 충전 프레임).
	fixture.dash.token_state.dash_tokens = fixture.dash.token_state.dash_tokens_max
	fixture.dash.token_state.consume_full_dash_token()


# 비행 픽스처: 근두운을 실제 FLY 상태(장착·잔여 비행 시간·공 활성)로 두면 controller 의 nimbus.update_input 이
# 매 틱 비행을 유지한다. 그래서 controller 안의 nimbus_airborne 게이트가 실제로 켜진 채 충전만 검사된다.
func _fly(fixture: Fixture) -> Object:
	var nimbus := Nimbus.new()
	var skill_config := SkillConfig.new()
	skill_config.equipped_skills = ["nimbus_ride"]
	fixture.deps["skill_config"] = skill_config
	fixture.deps["skill_state"] = SkillState.new()
	fixture.deps["smasher_nimbus_ride_state"] = nimbus
	fixture.config["ball_active"] = true
	fixture.config["special_gauge"] = 500.0
	nimbus.state = Nimbus.Phase.FLY
	nimbus.flight_remaining_seconds = 12.0
	nimbus.offset_y = 120.0
	return nimbus


func _tick_airborne(fixture: Fixture, nimbus: Object) -> void:
	fixture.tick()
	_expect(nimbus.is_airborne() and nimbus.state == Nimbus.Phase.FLY, "nimbus really stays in FLY through the controller tick (%s)" % nimbus.state)


func _airborne_recharge() -> void:
	var fixture := Fixture.new()
	var nimbus: Object = _fly(fixture)
	var feedback := FeedbackSpy.new()
	var audio := AudioSpy.new()
	fixture.deps["feedback"] = feedback
	fixture.deps["audio"] = audio
	fixture.input.direction = 0.0
	_spend_one(fixture)
	var tokens_before: int = fixture.dash.token_state.dash_tokens
	var timer_before: float = fixture.dash.token_state.dash_charge_timer
	_expect(timer_before > 0.0 and tokens_before < fixture.dash.token_state.dash_tokens_max, "fixture starts recharging (timer %.1f tokens %d)" % [timer_before, tokens_before])
	_tick_airborne(fixture, nimbus)
	var timer_after: float = fixture.dash.token_state.dash_charge_timer
	_expect(timer_after > 0.0 and timer_after < fixture.dash.token_state.dash_charge_timer_max, "recharge timer advances while airborne (%.1f of %.1f)" % [timer_after, fixture.dash.token_state.dash_charge_timer_max])
	for _tick in range(600):
		if fixture.dash.token_state.dash_tokens > tokens_before:
			break
		_tick_airborne(fixture, nimbus)
	_expect(fixture.dash.token_state.dash_tokens == tokens_before + 1, "a token completes during flight (%d -> %d)" % [tokens_before, fixture.dash.token_state.dash_tokens])
	_expect(feedback.flashes == 1 and audio.charges == 1, "completion fires the HUD flash and charge sound once (%d/%d)" % [feedback.flashes, audio.charges])
	_expect(not fixture.dash.is_active() and not fixture.dash.is_recovering(), "recharge-only tick never starts dash motion")


func _ground_parity() -> void:
	# 지상(비행 아님)에서도 같은 프레임 수에 완료된다: 충전 속도 자체는 바뀌지 않는다.
	var air := Fixture.new()
	var nimbus: Object = _fly(air)
	air.input.direction = 0.0
	_spend_one(air)
	var ground := Fixture.new()
	ground.input.direction = 0.0
	_spend_one(ground)
	var air_ticks := 0
	var ground_ticks := 0
	for _tick in range(600):
		if air.dash.token_state.dash_charge_timer <= 0.0:
			break
		_tick_airborne(air, nimbus)
		air_ticks += 1
	for _tick in range(600):
		if ground.dash.token_state.dash_charge_timer <= 0.0:
			break
		ground.tick()
		ground_ticks += 1
	_expect(air_ticks == ground_ticks and air_ticks > 0, "airborne recharge takes the same ticks as grounded (%d vs %d)" % [air_ticks, ground_ticks])


func _recharge_only_helper() -> void:
	var controller := DashController.new()
	_expect(not controller.update_dash_recharge_only(1.0 / 60.0, {}), "helper without a dash state is a no-op")
	var fixture := Fixture.new()
	fixture.dash.token_state.dash_tokens = fixture.dash.token_state.dash_tokens_max
	_expect(not controller.update_dash_recharge_only(1.0 / 60.0, {"dash_state": fixture.dash}), "full tokens never report completion")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
