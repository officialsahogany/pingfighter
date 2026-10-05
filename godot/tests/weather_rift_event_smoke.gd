extends SceneTree

## 혼란의 틈(날씨 이벤트) 씰 (2026-10-05).
## 사용자 "맵 가운데에서 차원의 틈같은게 생기고 공을 랜덤한 방향으로 1개씩 발사(원래 공속도에서 -30%), 총 3개 ..
## 가드를 공 1개를 못해서 놓칠때마다 해당 진영에 불씨가 하나 차감 .. 전광판에서 불씨를 총 3개 차감 ..
## 1개 가드실패로 불씨가 차감될때 즉시 상단 점수 hud 바에서 불씨가 1개 차감".
## 후속(사용자 2026-10-05): "1. 혼란의틈 발동시 가운데 차원의 틈이 공만 뱉고 다시 사라져야하는데 계속 남아있음
## 2. 혼란의틈은 라운드 1회만 발동하고 그 이상 이어서 연속으로 발생하지않음 3. 혼란의틈의 공이 일반 공과 동일한
## 물리타격을 가지게해줘 현재 혼란의틈 공은 초식 사용이안됨(한미량의 천뢰격, 벽력타 등이 발동이안됨)".
## 실 전투 프레임·실 입력으로 천뢰격·벽력타가 넘겨받은 틈의 공에 나가는지는 weather_rift_handoff_production_smoke 가 본다.
##  1) 틈 상태: 첫 발사 지연 뒤 간격마다 1개씩 3개, 서브 속도 × 0.70, 세로축 ±55° 안. 벽 반사·틈 물리 패들 반사(맞은 자리
##     비례 꺾임·4% 가속·서브 속도 상한·빠른 공은 늦추지 않음)·골라인(위 = 보스가 놓침 = 플레이어 득점). 흩기는 대기·비행 공 모두.
##     세 번째 발사 직후 입이 닫힌다(마지막 발사 + 280 ms). 서브로 쏘면 fired.
##  2) 생산 서브 경로(battle_scene_update_callbacks._serve_ball): 틈이 열린 라운드는 본 공 대신 틈이 발사하고 본 공은
##     주차(비활성·화면 밖)·서브 대기 닫힘. 반대: 다른 날씨는 볼 드라이버 서브.
##  3) 생산 공 틱 경로(_update_ball): 남은 공이 있는 놓침 = 즉시 차감(점수·런 불씨·상단 투영·live 사건·실점 파단·
##     소멸음, 전광판 없음). 플레이어 쪽 공은 본 공 자리를 넘겨받아 본 공 득점 콜백으로 나간다. 마지막 공 = 실
##     match_event_driver → 실 흐름 컨트롤러 → 실 점수 컨트롤러로 전광판이 서고 쪽별 라운드 요약(from→to)이 실린다.
##  4) 경기를 끝내는 놓침(본 공 자리 공)은 남은 공이 있어도 최종 경로로 가고 남은 공은 흩어진다.
##  5) 오딘의 눈 벌칙 중 플레이어 놓침(본 공 자리 공)은 최종 경로(사망 연출)로 간다.
##  6) 보스 AI: 실 컨텍스트 빌더가 표적 공(보스 줄에 가장 먼저 닿는 공)으로 공 키를 치환하고, 표적이 본 공 자리 공이면
##     실제 본 공 키를 그대로 둔다. 반대: 날던 공이 없으면 그대로.
##  7) 예측 상태: 표적 일련번호가 바뀌면 실수 굴림을 새로 한다. 반대: 같은 표적은 유지.
##  8) 상단 미니판: live 사건은 서브 대기가 아니어도 흔들고 끈다. 반대: live 아닌 사건은 서브 대기 밖에서 애니 없음.
##  9) 전광판 시간표: 5→2 는 오른쪽부터 0·간격·간격×2 로 세 불씨를 태우고 두루마리·소멸음 수가 늘어난다. 반대: 평소
##     단일 사건은 맨 끝 하나·지연 0·기존 길이.
## 10) 날씨 굴림·한 번 발동: 불씨 규칙 전투에서만 틈이 나오고 7점제는 기존 7종. 디버그 3라운드 요청도 1라운드, 아직
##     쏘지 않은 틈은 라운드 시작을 넘겨 열려 있고, 쏜 틈은 다음 라운드 시작에 닫힌다(재장전 없음). 바알의 장화 흡수 없음.
## 11) 디버그 해제가 날던 틈을 닫으면 주차한 본 공이 서브 대기로 돌아온다. 반대: 주차 없으면 손대지 않는다.
## 12) 6개 언어 시작·종료 문구에 한글이 새지 않는다.
## 13) 렌더러: 텍스처 4장 굽기 크기, 열린 틈·날던 공을 CanvasItem._draw 에서 그리고, 틈이 없으면 0. 입이 닫히면 틈 포락은
##     0 이 되고 공은 계속 그려진다. 본 공 자리 공에는 표지만 그린다.
## 14) 본 공 자리 넘김: 플레이어 쪽으로 내려오는 공이 넘겨받고(본 공 필드 갓 서브 값·보간 리셋·꼬리 지움), 본 공이 위로
##     가면 내려놓고 바꾸며(실효 속도 유지), 본 공이 스킬에 소유돼 있거나 플레이어에게 먼저 닿으면 바꾸지 않는다.
## 15) 본 공 자리 공의 득점 이벤트(실 update_callbacks 공 득점 콜백): 남은 공이 있으면 즉시 차감 + 주차 + 그 공에 묶인
##     스킬 상태 정리, 마지막 공이면 평소 득점 경로. 반대: 틈이 없으면 평소 득점 경로.
## 16) 시간 정지(천뢰격 발동 정지·회중시계) 동안 틈 물리 공·발사 시계가 멈춘다. 반대: 풀리면 움직인다.
## 17) 공속 정책: 틈 날씨 동안 랠리 최저속이 70%라 틈의 공이 원래 공속도로 당겨지지 않는다. 반대: 다른 날씨는 원래 최저속.
## 18) 타구 가속(사용자 2026-10-05 "때리면 급격히 빨라지는 문제" · "지금보다 약간만 더 서서히 빨라지게"): 틈 날씨의 타구
##     순간 가속은 1 초과분이 RIFT_IMPACT_BURST_SCALE배(감쇠 시간 그대로, 다른 날씨는 그대로), 틈 물리 타구도 같은 정책이고
##     프레임마다 잦아든다.
##     본 공 자리를 넘기고 받아도 기본 속도·부스트가 그대로 오가서 가속이 기본 속도로 굳어 쌓이지 않는다.

const WeatherEventState := preload("res://scripts/stages/common/weather_event_state.gd")
const WeatherRiftState := preload("res://scripts/stages/common/weather_rift_state.gd")
const WeatherEventRenderer := preload("res://scripts/stages/common/weather_event_renderer.gd")
const WeatherRiftRenderer := preload("res://scripts/stages/common/weather_rift_renderer.gd")
const WeatherDriver := preload("res://scripts/core/battle_scene_weather_update_driver.gd")
const UpdateCallbacks := preload("res://scripts/core/battle_scene_update_callbacks.gd")
const MatchEventDriver := preload("res://scripts/core/battle_scene_match_event_driver.gd")
const MatchFlowController := preload("res://scripts/core/match_flow_controller.gd")
const Score := preload("res://scripts/core/match_score_state.gd")
const Run := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const Ember := preload("res://scripts/core/ember_run_life_state.gd")
const Board := preload("res://scripts/hud/scoreboard_state.gd")
const Round := preload("res://scripts/core/round_flow_state.gd")
const Breach := preload("res://scripts/effects/score_concede_breach_state.gd")
const BallSpeedPolicy := preload("res://scripts/ball/ball_speed_policy.gd")
const BossAiContextBuilder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const PredictionState := preload("res://scripts/ai/boss_ai_prediction_state.gd")
const RowPresentation := preload("res://scripts/hud/ember_round_presentation.gd")
const EmberPanel := preload("res://scripts/hud/scoreboard_overlay_ember_panel_renderer.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const DebugPicker := preload("res://scripts/core/weather_debug_picker.gd")
const EnergyBallRenderer := preload("res://scripts/ball/energy_ball_renderer.gd")
const BallImpactBoostPolicy := preload("res://scripts/ball/ball_impact_boost_policy.gd")

const TICK := 1.0 / 60.0
const HIDDEN := Vector2(-100.0, -100.0)
const FAR_AWAY := Vector2(-4000.0, 0.0)
const EXPECTED_LEG_COUNT := 18

var _failures: Array[String] = []
var _leg_count := 0
var _battle_serial := 0
# 반증 러너(스크래치 변형)가 갈아 끼우는 생산 스크립트 자리. 씰 자체는 실물만 쓴다.
var weather_script: Object = WeatherEventState
var rift_state_script: Object = WeatherRiftState
var bridge_script: Object = null
var driver_script: Object = WeatherDriver
var callbacks_script: Object = UpdateCallbacks
var ai_builder_script: Object = BossAiContextBuilder
var prediction_script: Object = PredictionState
var presentation_script: Object = RowPresentation
var panel_script: Object = EmberPanel
var renderer_script: Object = WeatherEventRenderer
var speed_policy_script: Object = BallSpeedPolicy
var rift_renderer_script: Object = WeatherRiftRenderer
var impact_policy_script: Object = BallImpactBoostPolicy


class OwnerFixture:
	extends RefCounted
	var current_stage := 1
	var ai_mode := "champion"
	var playfield_width := 760.0
	var selected_character_type := "smasher"
	var stage1_boss_variant := "dalji"
	var ball_active := false
	var ball_pos := Vector2(380.0, 375.0)
	var ball_pos_prev := Vector2(380.0, 375.0)
	var ball_vel := Vector2.ZERO
	var ball_impact_boost := 1.0
	var ball_boost_decay_rate := 0.975
	var ball_min_boost := 0.70
	var ball_serve_origin := ""
	var skip_ball_motion_step := false
	var player_collision_cooldown := 0.0
	var boss_collision_cooldown := 0.0
	var vertical_bounce_count := 0
	var ball_spin_strength := 0.0
	var ball_spin_direction := 0
	var drive_ball_active := false
	var drive_hit_boss := false
	var drive_speed_increase := 0.0
	var smasher_wheel_speed_cap := 0.0
	var trampoline_launch_speed_cap := 0.0
	var trampoline_launch_speed_cap_frames := 0.0
	var perk_fusion_overload_speed_cap := 0.0
	var perk_fusion_overload_speed_cap_frames := 0.0
	var rally_speed_cap_bonus := 0.0
	var player_pos := Vector2(302.5, 700.0)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var boss_pos := Vector2(330.0, 25.0)
	var boss_vel := 0.0
	var boss_paddle_width := 100.0
	var boss_hitbox_height := 40.0
	var weather_type := ""
	var weather_event_active := false
	var weather_event_context: Dictionary = {}
	var redraw_requests := 0
	var interpolation_resets := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1

	func reset_ball_interpolation() -> void:
		interpolation_resets += 1


class RegistryFixture:
	extends RefCounted
	var entries: Dictionary = {}

	func get_instance(key: String) -> Object:
		return entries.get(key, null)

	func get_cached_instance(key: String) -> Object:
		return entries.get(key, null)


class AudioFixture:
	extends RefCounted
	var calls: Array[String] = []

	func play_warp_gate_portal_exit() -> void:
		calls.append("launch")

	func play_paddle_hit(_source_x: float = 0.0) -> void:
		calls.append("paddle")

	func play_wall_hit(_impact_speed: float = 0.0, _source_x: float = 0.0) -> void:
		calls.append("wall")

	func play_ember_burn_out() -> void:
		calls.append("burn")

	func play_round_victory() -> void:
		calls.append("round_victory")

	func play_round_defeat() -> void:
		calls.append("round_defeat")

	func play_round_set() -> void:
		calls.append("round_set")

	func play_stage_clear_gong() -> void:
		calls.append("stage_clear")

	func play_match_defeat() -> void:
		calls.append("match_defeat")

	func count(name: String) -> int:
		var total := 0
		for call_name in calls:
			if call_name == name:
				total += 1
		return total


# 본 공 볼 드라이버: 본 공이 활성이면 속도대로 움직이고 골라인을 나가면 생산과 같이 득점 콜백을 부른다(패들 없음).
class BallDriverFixture:
	extends RefCounted
	var serves := 0
	var resets := 0
	var updates := 0
	var main_steps := 0

	func serve_ball(owner: Object, _registry: Object) -> void:
		serves += 1
		owner.set("ball_active", true)

	func reset_ball(owner: Object, _registry: Object) -> void:
		resets += 1
		owner.set("ball_active", false)
		owner.set("ball_pos", Vector2(380.0, 375.0))

	func update_ball(owner: Object, _registry: Object, delta: float, score_callback: Callable, _restart_callback: Callable) -> void:
		updates += 1
		if not bool(owner.get("ball_active")):
			return
		main_steps += 1
		var pos: Vector2 = owner.get("ball_pos")
		var vel: Vector2 = owner.get("ball_vel")
		pos += vel * float(owner.get("ball_impact_boost")) * delta * 60.0
		owner.set("ball_pos", pos)
		if pos.y < 0.0 and score_callback.is_valid():
			score_callback.call("player")
		elif pos.y > 750.0 and score_callback.is_valid():
			score_callback.call("boss")


class OdinMythicFixture:
	extends RefCounted
	var death_sequences := 0

	func is_odins_eye_penalty_active() -> bool:
		return true

	func begin_odins_eye_death_sequence(_loss_type: String) -> bool:
		death_sequences += 1
		return true


# 파워스매싱(천뢰격) 상태: 발동 정지·포물선 술어와 정리 호출 수.
class PowerFixture:
	extends RefCounted
	var freeze := false
	var parabola := false
	var resets := 0

	func is_freeze_active() -> bool:
		return freeze

	func is_parabola_active() -> bool:
		return parabola

	func is_ghost_shot_motion_active() -> bool:
		return false

	func is_ghost_possession_active() -> bool:
		return false

	func reset(_clear_text: bool = true) -> void:
		resets += 1
		freeze = false
		parabola = false


class ActiveItemFixture:
	extends RefCounted
	var stopwatch := false

	func is_stopwatch_active() -> bool:
		return stopwatch


class BallEffectsFixture:
	extends RefCounted
	var clears := 0

	func clear_all() -> void:
		clears += 1


# 실 흐름 드라이버에서 득점 의존 빌더(battle_update_context 전 그래프)만 최소 사전으로 바꾼다. 흐름 컨트롤러·점수
# 이벤트 컨트롤러·전광판은 실물이다.
class MatchFlowDriverFixture:
	extends "res://scripts/core/battle_scene_match_flow_driver.gd"
	var deps_fixture: Dictionary = {}

	func _get_match_flow_deps(
		registry: Object,
		_current_stage: int = 1,
		owner: Object = null,
		_perf_label_prefix: String = "",
		_include_all_stage_deps: bool = true
	) -> Dictionary:
		var deps := deps_fixture.duplicate()
		deps["registry"] = registry
		deps["owner"] = owner
		return deps


class DrawHost:
	extends Node2D
	var renderer: Object = null
	var weather: Object = null
	var draws := -1

	func _draw() -> void:
		if renderer != null and weather != null:
			renderer.draw(weather, self, Vector2.ZERO, 1.0)
			draws = int(renderer.get_rift_draw_count())


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	seed(20261005)
	_verify_rift_state_physics()
	_verify_production_serve_intercept()
	_verify_live_and_final_deductions()
	_verify_finishing_miss_routes_final()
	_verify_odin_penalty_routes_final()
	_verify_boss_ai_context_override()
	_verify_prediction_target_reroll()
	_verify_top_mini_live_animation()
	_verify_scoreboard_multi_burn_schedule()
	_verify_weather_roll_once_and_absorb()
	_verify_debug_release()
	_verify_localization()
	await _verify_renderer()
	_verify_handoff_policy()
	_verify_main_ball_score_routing()
	_verify_time_freeze_pauses_rift()
	_verify_rift_speed_floor()
	_verify_hit_burst_model()
	LanguageSettings.set_test_locale_override("")
	RowPresentation.clear()
	_expect(_leg_count == EXPECTED_LEG_COUNT, "all %d rift legs must execute (ran %d)" % [EXPECTED_LEG_COUNT, _leg_count])
	for failure: String in _failures:
		push_error("WEATHER_RIFT_RED " + failure)
	print("weather_rift_event_smoke: %s failures=%d legs=%d" % [
		"ok" if _failures.is_empty() else "FAILED", _failures.size(), _leg_count])
	quit(0 if _failures.is_empty() else 1)


# --- 1) 틈 상태 물리 ---------------------------------------------------------------------------

func _verify_rift_state_physics() -> void:
	_leg_count += 1
	var rift: Object = rift_state_script.new()
	_expect(not rift.is_active() and not rift.begin_barrage(10.0), "idle rift never starts a barrage")
	rift.arm(760.0, _find_rift_seed([true, false, true]), 1000)
	_expect(rift.is_open() and rift.center == Vector2(380.0, 375.0), "armed rift opens at the field centre")
	_expect(not rift.has_fired(), "an armed rift has not fired yet")
	var serve_speed := 9.68
	_expect(rift.begin_barrage(serve_speed, 1000), "open rift starts on the serve signal")
	_expect(rift.has_fired(), "the serve fires the rift")
	_expect(not rift.begin_barrage(serve_speed, 1000), "a running barrage cannot restart")
	_expect(is_equal_approx(rift.base_speed, serve_speed * 0.70), "rift balls fly at 70%% of the serve speed (%.3f)" % rift.base_speed)
	var no_paddle := Rect2()
	var obstacles: Array = []
	var launch_frames: Array[int] = []
	var mouth_open_before_third := true
	var flying_after_close := 0
	for frame in range(1, 140):
		rift.step(1.0, no_paddle, no_paddle, obstacles, 1000 + frame * 16)
		if frame == 119:
			mouth_open_before_third = int(rift.mouth_closing_msec) == 0
		if frame == 121:
			flying_after_close = int(rift.get_flying_count())
		for event: Dictionary in rift.events:
			if str(event.type) == WeatherRiftState.EVENT_LAUNCH:
				launch_frames.append(frame)
				var vel: Vector2 = event.vel
				var angle_from_vertical := rad_to_deg(absf(atan2(vel.x, absf(vel.y))))
				_expect(absf(vel.length() - serve_speed * 0.70) < 0.001, "launch speed is 70%% serve speed")
				_expect(angle_from_vertical <= WeatherRiftState.LAUNCH_SPREAD_DEG + 0.01, "launch stays within ±55° of vertical")
	_expect(launch_frames == [24, 72, 120], "three launches one at a time at 24/72/120 frames (got %s)" % str(launch_frames))
	_expect(mouth_open_before_third, "the rift mouth stays open until the last ball is out")
	_expect(int(rift.mouth_closing_msec) == 1000 + 120 * 16 + WeatherRiftState.MOUTH_CLOSE_DELAY_MSEC, "the mouth closes right after the third launch (%d)" % int(rift.mouth_closing_msec))
	_expect(flying_after_close >= 2 and rift.is_barrage_active(), "balls keep flying after the mouth closes (%d in flight)" % flying_after_close)
	var upward_count := 0
	for slot: Dictionary in rift.balls:
		if Vector2(slot.vel).y < 0.0 or str(slot.exit_side) == "top":
			upward_count += 1
	_expect(upward_count == 2, "seeded launch pattern is up/down/up (upward %d)" % upward_count)
	# 틈 물리 패들 반사: 아래로 오는 공이 패들 오른쪽 끝을 맞으면 위로, 오른쪽으로 꺾이고 4% 빨라진다.
	var hit: Object = rift_state_script.new()
	hit.arm(760.0, 7, 0)
	hit.begin_barrage(10.0, 0)
	var slot0: Dictionary = hit.balls[0]
	slot0.state = WeatherRiftState.SLOT_FLYING
	slot0.serial = 99
	slot0.pos = Vector2(440.0, 680.0)
	slot0.vel = Vector2(0.0, 7.0)
	slot0.speed = 7.0
	hit.launched_count = WeatherRiftState.BALL_COUNT
	var player_rect := Rect2(297.5, 695.0, 165.0, 60.0)
	hit.step(1.0, player_rect, Rect2(), obstacles, 0)
	var after: Vector2 = slot0.vel
	_expect(after.y < 0.0 and after.x > 0.0, "player paddle sends the ball back up and toward the struck edge (%s)" % str(after))
	_expect(absf(after.length() - 7.0 * WeatherRiftState.PADDLE_HIT_SPEEDUP) < 0.01, "paddle hit speeds the rift ball's base up by 4%%")
	var hit_angle := deg_to_rad(WeatherRiftState.PADDLE_DEFLECT_DEG) * clampf((440.0 - player_rect.get_center().x) / (player_rect.size.x * 0.5), -1.0, 1.0)
	var expected_burst: Dictionary = BallImpactBoostPolicy.new().compute_dynamic_impact_boost(Vector2(0.0, 7.0), 7.0, hit_angle,
		{"ai_mode": "champion", "current_stage": 1, "weather_active": true, "weather_type": "rift"})
	_expect(absf(float(slot0.boost) - float(expected_burst.boost)) < 0.0001 and float(slot0.boost) > 1.2, "a rift paddle hit gives the main-ball launch burst (%.3f vs %.3f)" % [float(slot0.boost), float(expected_burst.boost)])
	_expect(_has_event(hit, WeatherRiftState.EVENT_PADDLE), "paddle contact emits a paddle event")
	# 속도 상한: 서브 속도(10)를 넘지 않고, 이미 빠른 공은 늦추지 않는다.
	slot0.speed = 9.9
	slot0.pos = Vector2(380.0, 690.0)
	slot0.vel = Vector2(0.0, 9.9)
	slot0.cooldown = 0.0
	hit.step(1.0, player_rect, Rect2(), obstacles, 0)
	_expect(Vector2(slot0.vel).length() <= 10.0 + 0.001, "paddle speed-up never exceeds the serve speed")
	slot0.speed = 14.0
	slot0.pos = Vector2(380.0, 685.0)
	slot0.vel = Vector2(0.0, 14.0)
	slot0.cooldown = 0.0
	# 순간 가속이 다 잦아든 빠른 공(앞 타구의 부스트를 지운다).
	slot0.boost = 1.0
	slot0.boost_decay = 1.0
	slot0.boost_min = 1.0
	hit.step(1.0, player_rect, Rect2(), obstacles, 0)
	_expect(absf(Vector2(slot0.vel).length() - 14.0) < 0.01, "a faster ball handed back from the main slot keeps its speed on a rift paddle bounce")
	# 벽 반사 + 골라인.
	var wall: Object = rift_state_script.new()
	wall.arm(760.0, 7, 0)
	wall.begin_barrage(10.0, 0)
	var slot1: Dictionary = wall.balls[0]
	slot1.state = WeatherRiftState.SLOT_FLYING
	slot1.serial = 5
	slot1.pos = Vector2(20.0, 300.0)
	slot1.vel = Vector2(-6.0, -3.0)
	slot1.speed = Vector2(-6.0, -3.0).length()
	wall.launched_count = WeatherRiftState.BALL_COUNT
	wall.step(1.0, Rect2(), Rect2(), obstacles, 0)
	_expect(Vector2(slot1.vel).x > 0.0 and _has_event(wall, WeatherRiftState.EVENT_WALL), "left wall reflects the rift ball")
	slot1.pos = Vector2(300.0, 4.0)
	slot1.vel = Vector2(0.0, -6.0)
	wall.step(1.0, Rect2(), Rect2(), obstacles, 0)
	var miss := _first_event(wall, WeatherRiftState.EVENT_MISS)
	_expect(str(miss.get("scoring_side", "")) == "player", "leaving through the top is the boss's miss (player scores)")
	_expect(int(slot1.state) == WeatherRiftState.SLOT_RESOLVED and wall.phase == WeatherRiftState.PHASE_CLOSING, "last resolved ball closes the rift")
	# 흩기: 대기·비행 공이 모두 흩어지고 닫힌다(입도 닫힌다).
	var dissolve: Object = rift_state_script.new()
	dissolve.arm(760.0, 3, 0)
	dissolve.begin_barrage(10.0, 0)
	for _frame in 30:
		dissolve.step(1.0, Rect2(), Rect2(), obstacles, 0)
	_expect(dissolve.get_flying_count() == 1 and dissolve.get_unresolved_count() == 3, "one flying + two pending before dissolve")
	_expect(dissolve.dissolve_remaining(500) == 3 and dissolve.get_unresolved_count() == 0, "dissolve removes flying and pending balls")
	_expect(int(dissolve.mouth_closing_msec) == 500, "dissolving before the last launch closes the mouth at once")


# --- 2) 생산 서브 가로채기 ----------------------------------------------------------------------

func _verify_production_serve_intercept() -> void:
	_leg_count += 1
	var battle := _make_battle(5, 4)
	var owner: OwnerFixture = battle.owner
	var weather: Object = battle.weather
	var round_state: Object = battle.round_state
	var ball_driver: BallDriverFixture = battle.ball_driver
	var callbacks: Object = battle.callbacks
	weather.force_start_weather_event("rift", 1, 0, owner, battle.registry)
	_expect(weather.is_rift_open() and str(owner.weather_type) == "rift", "rift weather opens the rift and syncs the owner")
	_expect(round_state.is_waiting_for_serve(), "fixture starts in serve wait")
	callbacks._serve_ball(owner, battle.registry)
	_expect(weather.is_rift_barrage_active(), "production serve callback starts the rift barrage")
	_expect(ball_driver.serves == 0, "main ball serve is skipped on a rift round")
	_expect(not owner.ball_active and owner.ball_pos == HIDDEN and owner.ball_pos_prev == HIDDEN, "main ball is parked off-screen")
	_expect(not round_state.is_waiting_for_serve(), "serve wait closes on the rift serve")
	_expect(owner.interpolation_resets > 0, "parking resets ball interpolation")
	_expect(bool(battle.driver.get_rift_bridge().parked), "bridge remembers it parked the ball")
	# 반대: 다른 날씨 라운드의 서브는 본 공으로 간다.
	var other := _make_battle(5, 4)
	other.weather.force_start_weather_event("fire", 1, 0, other.owner, other.registry)
	other.callbacks._serve_ball(other.owner, other.registry)
	_expect(other.ball_driver.serves == 1 and not other.weather.is_rift_barrage_active(), "non-rift weather serves the main ball")


# --- 3) 즉시 차감 2회 + 최종 득점 경로 1회 --------------------------------------------------------

func _verify_live_and_final_deductions() -> void:
	_leg_count += 1
	var battle := _make_battle(5, 4)
	var owner: OwnerFixture = battle.owner
	var registry: Object = battle.registry
	var weather: Object = battle.weather
	var rift: Object = weather.get_rift_state()
	var run: Object = battle.run
	var ember: Object = battle.ember
	var score: Object = battle.score
	var board: Object = battle.board
	var audio: AudioFixture = battle.audio
	var breach: Object = battle.breach
	var bridge: Object = battle.driver.get_rift_bridge()
	weather.force_start_weather_event("rift", 1, 0, owner, registry)
	rift.arm(760.0, _find_rift_seed([true, false, true]))
	battle.callbacks._serve_ball(owner, registry)
	_steer_all_misses(owner)
	var board_seen_before_final := false
	var first_live_checked := false
	for _frame in 600:
		battle.callbacks._update_ball(TICK, owner, registry)
		if bridge.live_deduction_count == 1 and not first_live_checked:
			first_live_checked = true
			_expect(not board.is_active(), "first miss deducts without the scoreboard")
			_expect(score.player_score + score.boss_score == 1, "first miss is an immediate score")
			var live_event: Dictionary = ember.last_event
			_expect(bool(live_event.get("live", false)) and str(live_event.get("kind", "")) == "round", "top HUD event is a live round deduction")
			_expect(breach.get_trigger_count() == 1, "immediate deduction places the concede breach")
			_expect(audio.count("burn") == 1, "immediate deduction plays the ember burn-out cue")
		if bridge.final_route_count == 0 and board.is_active():
			board_seen_before_final = true
		if board.is_active():
			break
	var exits: Array[String] = []
	for slot: Dictionary in rift.balls:
		exits.append(str(slot.exit_side))
	_expect(exits.count("top") == 2 and exits.count("bottom") == 1, "up/down/up launches: boss misses 2, player misses 1 (%s)" % str(exits))
	_expect(not board_seen_before_final, "scoreboard never opens before the last rift ball")
	_expect(bridge.live_deduction_count == 2 and bridge.final_route_count == 1, "two live deductions then one final score path")
	_expect(bridge.promotion_count >= 1 and battle.ball_driver.main_steps > 0, "the player-side ball took the main-ball slot and flew on the main ball path")
	_expect(board.is_active() and str(board.get_last_scoring_side()) != "", "last miss opens the real scoreboard")
	_expect(run.get_ember() == 4 and int(ember.player_current) == 4, "player ember 5 -> 4 on the run and the top HUD")
	_expect(int(ember.boss_current) == 2 and score.player_score == 2 and score.boss_score == 1, "boss ember 4 -> 2, scores 2:1")
	var burns: Dictionary = board.get_ember_round_burns()
	_expect(burns == {"player": {"from": 5, "to": 4}, "boss": {"from": 4, "to": 2}}, "scoreboard round summary burns 5->4 and 4->2 (%s)" % str(burns))
	_expect(board.has_ember_burn_out() and board.get_ember_burn_count() == 2, "scoreboard burns two flames on the worse side")
	var expected_duration: float = Board.SCOREBOARD_TOTAL_DURATION + Board.EMBER_BURN_OUT_DELAY + EmberPanel.BURN_STAGGER
	_expect(absf(board.get_total_duration() - expected_duration) < 0.0001, "scroll holds one stagger longer (%.3f)" % board.get_total_duration())
	_expect(rift.phase == WeatherRiftState.PHASE_CLOSING and not bridge.parked and int(rift.main_index) < 0, "rift closes, releases the park and empties the main slot on the final score")
	_expect(audio.count("launch") == 3, "each launch plays the portal cue once")
	_expect(breach.get_trigger_count() == 3, "every rift miss places a concede breach (2 live + final)")
	# 전광판 소멸음: 두루마리가 흐르면 꺼지는 불씨마다 한 번씩(여기서는 두 번).
	var cues := 0
	for _step in 400:
		board.update_scoreboard(TICK)
		if board.consume_ember_burn_out_cue():
			cues += 1
	_expect(cues == 2, "scoreboard raises one burn-out cue per extinguished flame (%d)" % cues)


# --- 4) 경기를 끝내는 놓침 ----------------------------------------------------------------------

func _verify_finishing_miss_routes_final() -> void:
	_leg_count += 1
	var battle := _make_battle(1, 4)
	var owner: OwnerFixture = battle.owner
	var registry: Object = battle.registry
	var weather: Object = battle.weather
	var rift: Object = weather.get_rift_state()
	var bridge: Object = battle.driver.get_rift_bridge()
	weather.force_start_weather_event("rift", 1, 0, owner, registry)
	rift.arm(760.0, _find_rift_seed([false, true, true]))
	battle.callbacks._serve_ball(owner, registry)
	_steer_all_misses(owner)
	for _frame in 600:
		battle.callbacks._update_ball(TICK, owner, registry)
		if bridge.final_route_count > 0 or bridge.live_deduction_count > 0:
			break
	_expect(str(rift.balls[0].exit_side) == "bottom", "first rift ball is the player's miss")
	_expect(bridge.final_route_count == 1 and bridge.live_deduction_count == 0, "a match-ending miss goes straight to the score path")
	_expect(battle.board.is_active() and battle.board.has_pending_game_reset() and battle.score.is_player_defeated(), "last ember lost ends the battle")
	var dissolved := 0
	for slot: Dictionary in rift.balls:
		if int(slot.state) == WeatherRiftState.SLOT_DISSOLVED:
			dissolved += 1
	_expect(dissolved == 2 and rift.phase == WeatherRiftState.PHASE_CLOSING, "remaining rift balls dissolve without scoring")


# --- 5) 오딘의 눈 벌칙 --------------------------------------------------------------------------

func _verify_odin_penalty_routes_final() -> void:
	_leg_count += 1
	var battle := _make_battle(5, 4)
	var odin := OdinMythicFixture.new()
	battle.registry.entries["mythic_item_runtime"] = odin
	battle.flow_driver.deps_fixture["mythic_item_runtime"] = odin
	var owner: OwnerFixture = battle.owner
	var rift: Object = battle.weather.get_rift_state()
	var bridge: Object = battle.driver.get_rift_bridge()
	battle.weather.force_start_weather_event("rift", 1, 0, owner, battle.registry)
	rift.arm(760.0, _find_rift_seed([false, true, true]))
	battle.callbacks._serve_ball(owner, battle.registry)
	_steer_all_misses(owner)
	for _frame in 600:
		battle.callbacks._update_ball(TICK, owner, battle.registry)
		if bridge.final_route_count > 0 or bridge.live_deduction_count > 0:
			break
	_expect(bridge.final_route_count == 1 and bridge.live_deduction_count == 0, "player miss under the Odin penalty is never a silent deduction")
	_expect(odin.death_sequences == 1 and battle.score.boss_score == 0, "the score path hands the miss to the Odin death sequence")


# --- 6) 보스 AI 컨텍스트 치환 ---------------------------------------------------------------------

func _verify_boss_ai_context_override() -> void:
	_leg_count += 1
	var battle := _make_battle(5, 4)
	var owner: OwnerFixture = battle.owner
	var weather: Object = battle.weather
	var rift: Object = weather.get_rift_state()
	var builder: Object = ai_builder_script.new()
	weather.force_start_weather_event("rift", 1, 0, owner, battle.registry)
	battle.callbacks._serve_ball(owner, battle.registry)
	var idle: Dictionary = builder.build_context(owner, battle.registry)
	_expect(not bool(idle.get("ball_active", true)) and not idle.has("prediction_target_serial"), "no flying rift ball: boss context keeps the parked ball (drift to centre)")
	# 두 공이 올라온다: 보스 줄에 먼저 닿는 쪽(낮은 y)이 표적이다.
	_force_flying(rift, 0, 11, Vector2(200.0, 300.0), Vector2(1.0, -6.0))
	_force_flying(rift, 1, 12, Vector2(600.0, 180.0), Vector2(-2.0, -6.0))
	var context: Dictionary = builder.build_context(owner, battle.registry)
	_expect(context.get("ball_pos", Vector2.ZERO) == Vector2(600.0, 180.0), "boss targets the ascending rift ball closest to its line")
	_expect(bool(context.get("ball_active", false)) and not bool(context.get("waiting_for_serve", true)), "rift target makes the boss play live")
	_expect(bool(context.get("prediction_reflect_velocity", false)) and is_equal_approx(float(context.get("ball_impact_boost", 0.0)), 1.0), "rift target uses exact reflected prediction without boost")
	_expect(int(context.get("prediction_target_serial", 0)) == 12, "context carries the rift target serial")
	# 여유 안의 새 공은 표적을 빼앗지 못하고, 훨씬 급한 공은 빼앗는다.
	_force_flying(rift, 2, 13, Vector2(380.0, 170.0), Vector2(0.0, -6.0))
	var kept: Dictionary = builder.build_context(owner, battle.registry)
	_expect(int(kept.get("prediction_target_serial", 0)) == 12, "a marginally closer ball does not steal the target (hysteresis)")
	_force_flying(rift, 2, 13, Vector2(380.0, 95.0), Vector2(0.0, -6.0))
	var switched: Dictionary = builder.build_context(owner, battle.registry)
	_expect(int(switched.get("prediction_target_serial", 0)) == 13, "a much more urgent ball takes the target")
	# 본 공 자리 공이 표적이면 실제 본 공 키를 그대로 둔다(부스트·기만은 본 공 것이다).
	_expect(rift.promote(2), "the urgent ball takes the main slot for the next check")
	owner.ball_active = true
	owner.ball_pos = Vector2(381.0, 96.0)
	owner.ball_vel = Vector2(0.0, -6.0)
	owner.ball_impact_boost = 1.3
	rift.sync_main(owner.ball_pos, owner.ball_vel * owner.ball_impact_boost)
	var main_target: Dictionary = builder.build_context(owner, battle.registry)
	_expect(int(main_target.get("prediction_target_serial", 0)) == 13, "the main-slot ball keeps the target serial")
	_expect(main_target.get("ball_pos", Vector2.ZERO) == Vector2(381.0, 96.0) and not bool(main_target.get("prediction_reflect_velocity", false)), "a main-slot target keeps the real main ball keys")
	# 반대: 틈이 없는 라운드는 손대지 않는다.
	var plain := _make_battle(5, 4)
	plain.owner.ball_active = true
	plain.owner.ball_pos = Vector2(123.0, 456.0)
	var plain_context: Dictionary = builder.build_context(plain.owner, plain.registry)
	_expect(plain_context.get("ball_pos", Vector2.ZERO) == Vector2(123.0, 456.0) and not plain_context.has("prediction_target_serial"), "no rift: real ball keys untouched")


# --- 7) 예측 상태 표적 재굴림 --------------------------------------------------------------------

func _verify_prediction_target_reroll() -> void:
	_leg_count += 1
	var prediction: Object = prediction_script.new()
	var context := {"boss_mistake_chance": 1.0, "prediction_target_serial": 1, "play_left": 0.0, "play_right": 760.0}
	prediction.predict_future_x(Vector2(380.0, 400.0), Vector2(0.0, -6.0), 1.0, 0.0, 760.0, 100.0, context)
	_expect(prediction.approach_decision_active and prediction.approach_mistake_active, "first approach rolls a mistake at chance 1")
	context["boss_mistake_chance"] = 0.0
	prediction.predict_future_x(Vector2(380.0, 380.0), Vector2(0.0, -6.0), 1.0, 0.0, 760.0, 100.0, context)
	_expect(prediction.approach_mistake_active, "same target keeps its approach decision")
	context["prediction_target_serial"] = 2
	prediction.predict_future_x(Vector2(200.0, 380.0), Vector2(0.0, -6.0), 1.0, 0.0, 760.0, 100.0, context)
	_expect(prediction.approach_decision_active and not prediction.approach_mistake_active, "new rift target re-rolls (chance 0 clears the old mistake)")
	prediction.reset()
	_expect(prediction.get("_prediction_target_serial") == 0, "round reset forgets the target serial")


# --- 8) 상단 미니판 live 애니메이션 ------------------------------------------------------------------

func _verify_top_mini_live_animation() -> void:
	_leg_count += 1
	var battle := _make_battle(5, 4)
	var round_state: Object = battle.round_state
	round_state.begin_serve(Time.get_ticks_msec())
	var deps := {"ember_run_life_state": battle.ember, "round_state": round_state}
	presentation_script.clear()
	battle.score.score_for("boss")
	battle.ember.accept_score("boss", true)
	presentation_script.update_presentation(deps)
	var payload: Dictionary = presentation_script.get_row_payload(battle.ember)
	var envelope: Dictionary = payload.get("envelope", {})
	_expect(bool(envelope.get("animating", false)) and float(envelope.get("elapsed", -1.0)) >= 0.0, "live deduction animates during play")
	_expect(int(payload.get("player_current", -1)) == 4, "top HUD projection already shows the lost ember")
	# 반대: live 아닌 사건은 서브 대기 밖에서 애니 없이 바로 바뀐다(기존 계약).
	var plain := _make_battle(5, 4)
	plain.round_state.begin_serve(Time.get_ticks_msec())
	presentation_script.clear(Time.get_ticks_msec() - 1000)
	plain.score.score_for("boss")
	plain.ember.accept_score("boss")
	presentation_script.update_presentation({"ember_run_life_state": plain.ember, "round_state": plain.round_state})
	var plain_envelope: Dictionary = presentation_script.get_row_payload(plain.ember).get("envelope", {})
	_expect(not bool(plain_envelope.get("animating", true)), "non-live deduction outside serve wait does not animate")
	presentation_script.clear()


# --- 9) 전광판 다중 소멸 시간표 -------------------------------------------------------------------

func _verify_scoreboard_multi_burn_schedule() -> void:
	_leg_count += 1
	var summary := {"player": 2, "boss": 4, "event": {"side": "player", "from": 3, "to": 2, "kind": "round"},
		"burns": {"player": {"from": 5, "to": 2}}}
	_expect(panel_script.resolve_side_burn(summary, "player") == Vector2i(5, 2), "summary burns player 5->2")
	_expect(panel_script.resolve_side_burn(summary, "boss") == Vector2i(-1, -1), "summary without a boss entry leaves the boss lit")
	_expect(panel_script.display_count(summary, "player") == 5, "panel keeps the round-start flames on screen while burning")
	_expect(panel_script.burn_delay(5, 4, 2, true) == 0.0 and is_equal_approx(panel_script.burn_delay(5, 3, 2, true), EmberPanel.BURN_STAGGER)
		and is_equal_approx(panel_script.burn_delay(5, 2, 2, true), EmberPanel.BURN_STAGGER * 2.0), "flames burn right to left at 0/stagger/2x stagger")
	_expect(panel_script.burn_delay(5, 1, 2, true) < 0.0, "flames below the summary target stay lit")
	# 반대: 평소 단일 사건은 맨 끝 하나만, 지연 0.
	var single := {"player": 5, "boss": 3, "event": {"side": "boss", "from": 4, "to": 3, "kind": "round"}, "burns": {}}
	_expect(panel_script.resolve_side_burn(single, "boss") == Vector2i(4, 3) and panel_script.display_count(single, "boss") == 4, "single event keeps its one-flame burn")
	_expect(panel_script.burn_delay(4, 3, 3, true) == 0.0 and panel_script.burn_delay(4, 2, 3, true) < 0.0, "single event burns only the last flame, no delay")
	_expect(panel_script.burns_empty_a_side({"boss": {"from": 2, "to": 0}}) and not panel_script.burns_empty_a_side({"boss": {"from": 3, "to": 1}}), "summary to 0 extends the defeat-emblem hold")
	var board := Board.new()
	board.start(0, 1, false, "boss")
	_expect(board.get_ember_round_burns().is_empty() and board.get_ember_burn_count() == 0, "a fresh scroll carries no summary")
	board.apply_round_burn_summary({"player": {"from": 4, "to": 4}, "boss": {"from": 3, "to": 5}})
	_expect(board.get("_ember_round_burns").is_empty(), "sides that did not lose embers are dropped from the summary")
	board.start(0, 2, false, "boss")
	_expect(board.get("_ember_round_burns").is_empty(), "start() clears the previous summary")


# --- 10) 날씨 굴림·한 번 발동·흡수 ---------------------------------------------------------------

func _verify_weather_roll_once_and_absorb() -> void:
	_leg_count += 1
	_expect(WeatherEventState.WEATHER_TYPES.back() == "rift" and WeatherEventState.WEATHER_TYPES.size() == 8, "rift is the last weather type (7-point roll excludes it by index)")
	var ember_battle := _make_battle(5, 4)
	var seven_point := _make_battle(5, 4, false)
	var weather: Object = weather_script.new()
	seed(77)
	var ember_rifts := 0
	var seven_rifts := 0
	for _roll in 800:
		if str(weather._roll_weather_type(ember_battle.registry)) == "rift":
			ember_rifts += 1
		if str(weather._roll_weather_type(seven_point.registry)) == "rift":
			seven_rifts += 1
	_expect(ember_rifts > 50 and seven_rifts == 0, "rift rolls only in ember-rule battles (ember %d, seven-point %d)" % [ember_rifts, seven_rifts])
	_expect(weather._resolve_duration("rift", 0) == 1 and weather._resolve_duration("rift", 3) == 1, "the rift lasts one round even when the debug force asks for three")
	_expect(weather._resolve_duration("fire", 3) == 3, "other weather keeps the requested debug duration")
	# 디버그로 라운드 도중에 연 틈: 아직 쏘지 않았으면 라운드 시작을 넘겨 열려 있다.
	var battle := _make_battle(5, 4)
	var owner: OwnerFixture = battle.owner
	battle.weather.force_start_weather_event("rift", 3, 0, owner, battle.registry)
	var kept: Dictionary = battle.weather.advance_round_start(owner, battle.registry)
	_expect(not bool(kept.get("ended", true)) and battle.weather.is_rift_open(), "an armed rift that has not fired survives a round start")
	battle.callbacks._serve_ball(owner, battle.registry)
	_expect(battle.weather.is_rift_barrage_active() and battle.weather.get_rift_state().has_fired(), "the serve fires the rift")
	# 쏜 틈은 다음 라운드 시작에 닫힌다(새 틈을 다시 장전하지 않는다).
	var ended: Dictionary = battle.weather.advance_round_start(owner, battle.registry)
	_expect(bool(ended.get("ended", false)) and str(ended.get("type", "")) == "rift", "the round after the barrage closes the rift")
	_expect(not battle.weather.is_rift_active() and not battle.weather.get_rift_state().is_active(), "no fresh rift is armed after firing")
	_expect(str(battle.weather.end_text) == "혼란의 틈이 닫혔습니다", "end message announces the closed rift")
	# 바알의 장화: 틈은 흡수 대상이 아니다.
	battle.weather.force_start_weather_event("rift", 1, 0, owner, battle.registry)
	_expect(not battle.weather.is_weather_absorbable(), "rift is not absorbable weather")
	battle.weather.force_start_weather_event("fire", 1, 0, owner, battle.registry)
	_expect(battle.weather.is_weather_absorbable() and not battle.weather.get_rift_state().is_active(), "fire stays absorbable and clears the rift")
	_expect(DebugPicker.WEATHER_OPTIONS[7].id == "rift" and DebugPicker.WEATHER_OPTIONS[8].id == "", "F6 picker lists the rift before the clear card")


# --- 11) 디버그 해제 복귀 ---------------------------------------------------------------------------

func _verify_debug_release() -> void:
	_leg_count += 1
	var battle := _make_battle(5, 4)
	var owner: OwnerFixture = battle.owner
	battle.weather.force_start_weather_event("rift", 1, 0, owner, battle.registry)
	battle.callbacks._serve_ball(owner, battle.registry)
	_expect(battle.driver.get_rift_bridge().parked, "barrage parked the main ball")
	battle.driver.debug_force_weather_event("", owner, battle.registry)
	_expect(not battle.weather.is_rift_active(), "debug clear ends the rift")
	_expect(battle.ball_driver.resets == 1 and battle.round_state.is_waiting_for_serve() and battle.round_state.does_player_serve(), "debug clear returns the parked ball to serve wait")
	_expect(not battle.driver.get_rift_bridge().parked, "release clears the park flag")
	# 반대: 주차가 없으면 디버그 전환은 공을 건드리지 않는다.
	var idle := _make_battle(5, 4)
	idle.driver.debug_force_weather_event("rift", idle.owner, idle.registry)
	idle.driver.debug_force_weather_event("", idle.owner, idle.registry)
	_expect(idle.ball_driver.resets == 0, "no park, no ball reset")


# --- 12) 다국어 -----------------------------------------------------------------------------------

func _verify_localization() -> void:
	_leg_count += 1
	var weather: Object = weather_script.new()
	weather.force_start_weather_event("rift", 1, 0, null, null)
	_expect(str(weather.warning_text) == "혼란의 틈! 공 3개를 모두 막으세요", "Korean start banner")
	for language: String in [
		LanguageSettings.LANGUAGE_ENGLISH, LanguageSettings.LANGUAGE_CHINESE, LanguageSettings.LANGUAGE_JAPANESE,
		LanguageSettings.LANGUAGE_SPANISH, LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL, LanguageSettings.LANGUAGE_RUSSIAN,
	]:
		LanguageSettings.set_test_locale_override(language)
		weather.force_start_weather_event("rift", 1, 0, null, null)
		var start_text := str(weather.warning_text)
		weather.force_end_weather_event(null, null)
		var end_text := str(weather.end_text)
		_expect(not start_text.is_empty() and not _has_hangul(start_text), "%s start banner is translated (%s)" % [language, start_text])
		_expect(not end_text.is_empty() and not _has_hangul(end_text), "%s end banner is translated (%s)" % [language, end_text])
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)


# --- 13) 렌더러 -----------------------------------------------------------------------------------

func _verify_renderer() -> void:
	_leg_count += 1
	var renderer: Object = renderer_script.new()
	renderer.prewarm_assets()
	if rift_renderer_script != WeatherRiftRenderer:
		var renderer_variant: Object = rift_renderer_script.new()
		renderer.set("_rift_renderer", renderer_variant)
		_expect(renderer.get("_rift_renderer") == renderer_variant, "variant rift renderer injection must land")
	var sizes := {
		"rift_glow": Vector2(WeatherRiftRenderer.GLOW_SIZE, WeatherRiftRenderer.GLOW_SIZE),
		"rift_tear": Vector2(WeatherRiftRenderer.TEAR_WIDTH, WeatherRiftRenderer.TEAR_HEIGHT),
		"rift_rim": Vector2(WeatherRiftRenderer.RIM_WIDTH, WeatherRiftRenderer.RIM_HEIGHT),
		"rift_mist": Vector2(WeatherRiftRenderer.MIST_SIZE, WeatherRiftRenderer.MIST_SIZE),
	}
	for key: String in sizes:
		var texture: Texture2D = renderer._get_texture(key)
		_expect(texture != null and texture.get_size() == sizes[key], "%s bakes at %s" % [key, str(sizes[key])])
	_expect(WeatherEventRenderer.PREWARM_TEXTURE_KEYS.has("rift_tear") and WeatherEventRenderer.PREWARM_TEXTURE_KEYS.has("rift_glow"), "rift textures join the boot prewarm list")
	# 틈의 공 몸통은 본 공과 같은 몸통 값이다(락스텝).
	_expect(is_equal_approx(WeatherRiftRenderer.ENERGY_BALL_RADIUS, EnergyBallRenderer.BALL_RENDER_RADIUS)
		and is_equal_approx(WeatherRiftRenderer.ENERGY_BALL_BRIGHTNESS, EnergyBallRenderer.BALL_BRIGHTNESS)
		and WeatherRiftRenderer.ENERGY_OUTER_COLOR.is_equal_approx(EnergyBallRenderer.BALL_OUTER_COLOR)
		and WeatherRiftRenderer.ENERGY_INNER_COLOR.is_equal_approx(EnergyBallRenderer.BALL_INNER_COLOR)
		and WeatherRiftRenderer.ENERGY_CORE_MAIN.is_equal_approx(EnergyBallRenderer.BALL_DIMENSIONAL_CORE_MAIN), "rift balls share the main energy-ball body values")
	# 입 닫힘 포락: 마지막 발사 직후 닫히기 시작해 CLOSE_MSEC 뒤 0, 공은 계속 난다.
	var mouth: Object = rift_state_script.new()
	mouth.arm(760.0, 9, 0)
	mouth.begin_barrage(10.0, 0)
	for frame in range(1, 122):
		mouth.step(1.0, Rect2(), Rect2(), [], frame * 16)
	var close_msec := int(mouth.mouth_closing_msec)
	_expect(close_msec > 0 and float(rift_renderer_script.get_rift_envelope(mouth, close_msec - 1)) > 0.9, "the rift is fully open right before the mouth closes")
	_expect(float(rift_renderer_script.get_rift_envelope(mouth, close_msec + int(WeatherRiftRenderer.CLOSE_MSEC))) == 0.0 and mouth.is_barrage_active() and mouth.get_flying_count() >= 1, "the rift vanishes after spitting all balls while they keep flying")
	var battle := _make_battle(5, 4)
	var host := DrawHost.new()
	host.renderer = renderer
	host.weather = battle.weather
	root.add_child(host)
	host.queue_redraw()
	await process_frame
	await process_frame
	_expect(host.draws == 0, "no rift: renderer draws nothing for the rift")
	battle.weather.force_start_weather_event("rift", 1, 0, battle.owner, battle.registry)
	await create_timer(0.6).timeout
	host.queue_redraw()
	await process_frame
	await process_frame
	var open_draws := host.draws
	_expect(open_draws >= 12, "open rift draws its layered tear, mist and wisps (%d)" % open_draws)
	battle.callbacks._serve_ball(battle.owner, battle.registry)
	var rift: Object = battle.weather.get_rift_state()
	_force_flying(rift, 0, 21, Vector2(380.0, 300.0), Vector2(2.0, -6.0))
	host.queue_redraw()
	await process_frame
	await process_frame
	var ball_draws := host.draws
	_expect(ball_draws >= open_draws + 8, "a flying rift ball adds its energy body and rift mark (%d)" % ball_draws)
	# 입이 닫힌 뒤: 틈은 그리지 않고 공은 그린다.
	rift.mouth_closing_msec = Time.get_ticks_msec() - int(WeatherRiftRenderer.CLOSE_MSEC) - 50
	host.queue_redraw()
	await process_frame
	await process_frame
	var closed_draws := host.draws
	_expect(closed_draws >= 8 and closed_draws < open_draws, "a closed rift draws only its balls (%d)" % closed_draws)
	# 본 공 자리 공: 몸통은 본 공 렌더러 몫이고 여기서는 표지만.
	_expect(rift.promote(0), "flying ball takes the main slot")
	rift.set_main_render_pos(Vector2(390.0, 290.0))
	host.queue_redraw()
	await process_frame
	await process_frame
	_expect(host.draws >= 3 and host.draws < closed_draws, "a main-slot rift ball draws only its rift mark (%d)" % host.draws)
	battle.weather.force_end_weather_event(battle.owner, battle.registry)
	host.queue_redraw()
	await process_frame
	await process_frame
	_expect(host.draws == 0, "ended rift draws nothing")
	host.queue_free()
	await process_frame


# --- 14) 본 공 자리 넘김 규칙 ------------------------------------------------------------------------

func _verify_handoff_policy() -> void:
	_leg_count += 1
	var battle := _make_battle(5, 4)
	var owner: OwnerFixture = battle.owner
	var registry: Object = battle.registry
	var power := PowerFixture.new()
	var effects := BallEffectsFixture.new()
	registry.entries["smasher_power_smash_state"] = power
	registry.entries["ball_effects"] = effects
	battle.weather.force_start_weather_event("rift", 1, 0, owner, registry)
	battle.callbacks._serve_ball(owner, registry)
	var rift: Object = battle.weather.get_rift_state()
	var bridge: Object = battle.driver.get_rift_bridge()
	rift.set("_launch_timer_frames", 1.0e9)
	rift.launched_count = WeatherRiftState.BALL_COUNT
	rift.balls[2].state = WeatherRiftState.SLOT_RESOLVED
	# 0: 패들 위로 내려오는 공(ETA 약 20틱), 1: 위로 가는 공.
	_force_flying(rift, 0, 31, Vector2(380.0, 560.0), Vector2(0.0, 6.0))
	_force_flying(rift, 1, 32, Vector2(200.0, 300.0), Vector2(1.0, -6.0))
	owner.ball_impact_boost = 1.7
	owner.drive_ball_active = true
	owner.ball_spin_strength = 3.0
	var resets_before := owner.interpolation_resets
	var clears_before := effects.clears
	battle.driver.update_rift_balls(owner, registry, TICK)
	_expect(int(rift.main_index) == 0 and bridge.promotion_count == 1, "the descending ball takes the main slot")
	_expect(owner.ball_active and owner.ball_pos == Vector2(rift.balls[0].pos) and owner.ball_vel == Vector2(0.0, 6.0), "the main ball becomes that rift ball (position and velocity)")
	_expect(not owner.drive_ball_active and owner.ball_spin_strength == 0.0, "per-ball fields restart as a freshly served ball")
	_expect(is_equal_approx(owner.ball_impact_boost, float(rift.balls[0].boost)) and not is_equal_approx(owner.ball_impact_boost, 1.7), "the main ball takes the rift ball's own boost, not the previous main ball's (%.3f)" % owner.ball_impact_boost)
	_expect(owner.interpolation_resets > resets_before and effects.clears > clears_before and not bridge.parked, "handoff resets interpolation, clears trails and lifts the park")
	_expect(int(rift.balls[1].state) == WeatherRiftState.SLOT_FLYING, "an ascending ball stays on rift physics")
	# 본 공이 위로 간다(플레이어가 쳐냈다): 내려오는 다음 공이 오면 본 공을 실효 속도 그대로 내려놓고 바꾼다.
	owner.ball_pos = Vector2(380.0, 600.0)
	owner.ball_vel = Vector2(1.0, -6.0)
	owner.ball_impact_boost = 1.5
	_force_flying(rift, 1, 32, Vector2(300.0, 600.0), Vector2(0.0, 6.0))
	battle.driver.update_rift_balls(owner, registry, TICK)
	_expect(int(rift.main_index) == 1 and bridge.promotion_count == 2, "a plain ascending main ball hands the slot to the descending ball")
	var demoted: Dictionary = rift.balls[0]
	_expect(int(demoted.state) == WeatherRiftState.SLOT_FLYING, "the demoted ball flies on rift physics")
	_expect(Vector2(demoted.vel).is_equal_approx(Vector2(1.0, -6.0)) and is_equal_approx(float(demoted.boost), 1.5), "the demoted ball keeps its base velocity and its boost separately (no baked burst)")
	_expect(owner.ball_pos == Vector2(rift.balls[1].pos), "the main ball is now the second rift ball")
	# 본 공이 천뢰격 비행(소유) 중이면 바꾸지 않는다.
	owner.ball_vel = Vector2(0.0, -6.0)
	owner.ball_pos = Vector2(300.0, 500.0)
	power.parabola = true
	_force_flying(rift, 0, 31, Vector2(380.0, 600.0), Vector2(0.0, 6.0))
	var held_before := int(bridge.held_handoff_count)
	battle.driver.update_rift_balls(owner, registry, TICK)
	_expect(int(rift.main_index) == 1 and int(bridge.held_handoff_count) > held_before, "an owned main ball (천뢰격 flight) keeps the slot")
	_expect(int(rift.balls[0].state) == WeatherRiftState.SLOT_FLYING, "the waiting ball stays on rift physics while the main ball is owned")
	power.parabola = false
	owner.skip_ball_motion_step = true
	battle.driver.update_rift_balls(owner, registry, TICK)
	_expect(int(rift.main_index) == 1, "a held main ball (skip_ball_motion_step) keeps the slot")
	owner.skip_ball_motion_step = false
	# 본 공도 플레이어에게 먼저 내려오면 바꾸지 않는다.
	owner.ball_pos = Vector2(380.0, 660.0)
	owner.ball_vel = Vector2(0.0, 6.0)
	owner.ball_impact_boost = 1.0
	_force_flying(rift, 0, 31, Vector2(200.0, 560.0), Vector2(0.0, 6.0))
	battle.driver.update_rift_balls(owner, registry, TICK)
	_expect(int(rift.main_index) == 1, "a main ball reaching the player first keeps the slot")
	# 반대: 본 공이 위로 가고 소유도 없으면 바꾼다(위 두 막음이 공허하지 않다).
	owner.ball_vel = Vector2(0.0, -6.0)
	battle.driver.update_rift_balls(owner, registry, TICK)
	_expect(int(rift.main_index) == 0, "the same candidate takes the slot once the main ball is plain and ascending")


# --- 15) 본 공 자리 공의 득점 이벤트 -------------------------------------------------------------------

func _verify_main_ball_score_routing() -> void:
	_leg_count += 1
	var battle := _make_battle(5, 4)
	var owner: OwnerFixture = battle.owner
	var registry: Object = battle.registry
	var power := PowerFixture.new()
	registry.entries["smasher_power_smash_state"] = power
	battle.weather.force_start_weather_event("rift", 1, 0, owner, registry)
	battle.callbacks._serve_ball(owner, registry)
	var rift: Object = battle.weather.get_rift_state()
	var bridge: Object = battle.driver.get_rift_bridge()
	rift.set("_launch_timer_frames", 1.0e9)
	rift.launched_count = 2
	_force_flying(rift, 0, 41, Vector2(380.0, 600.0), Vector2(0.0, 6.0))
	_force_flying(rift, 1, 42, Vector2(200.0, 200.0), Vector2(0.0, -1.0))
	_expect(rift.promote(0), "test ball takes the main slot")
	owner.ball_active = true
	owner.ball_pos = Vector2(380.0, 760.0)
	owner.ball_vel = Vector2(0.0, 6.0)
	power.parabola = true
	var score_callback: Callable = battle.callbacks._get_score_event_callback(owner, registry)
	score_callback.call("boss")
	_expect(bridge.main_live_deduction_count == 1 and bridge.live_deduction_count == 1, "the main-slot ball's goal is an immediate deduction")
	_expect(battle.score.boss_score == 1 and not battle.board.is_active(), "the boss scores at once without the scoreboard")
	_expect(bool(battle.ember.last_event.get("live", false)), "the top HUD takes the live deduction")
	_expect(not owner.ball_active and owner.ball_pos == HIDDEN and int(rift.main_index) < 0, "the main ball is parked and the slot is free")
	_expect(str(rift.balls[0].exit_side) == "bottom" and int(rift.balls[0].state) == WeatherRiftState.SLOT_RESOLVED, "the slot records the player's miss")
	_expect(power.resets == 1 and not power.parabola, "the scored ball's 천뢰격 flight is released")
	# 마지막 공이 본 공 자리에서 나가면 평소 득점 경로(전광판)다.
	rift.launched_count = WeatherRiftState.BALL_COUNT
	rift.balls[2].state = WeatherRiftState.SLOT_RESOLVED
	_expect(rift.promote(1), "the last ball takes the main slot")
	owner.ball_active = true
	owner.ball_pos = Vector2(200.0, -10.0)
	owner.ball_vel = Vector2(0.0, -6.0)
	score_callback.call("player")
	_expect(bridge.final_route_count == 1 and battle.board.is_active(), "the last ball's goal opens the real scoreboard")
	var burns: Dictionary = battle.board.get_ember_round_burns()
	_expect(burns == {"player": {"from": 5, "to": 4}, "boss": {"from": 4, "to": 3}}, "the scoreboard summary covers both rift goals (%s)" % str(burns))
	# 반대: 틈이 없으면 본 공 득점은 평소 경로다.
	var plain := _make_battle(5, 4)
	plain.owner.ball_active = true
	plain.callbacks._get_score_event_callback(plain.owner, plain.registry).call("boss")
	_expect(plain.board.is_active() and plain.driver.get_rift_bridge().main_live_deduction_count == 0, "no rift: the ball goal takes the normal score path")


# --- 16) 시간 정지 동안 틈 물리 정지 ------------------------------------------------------------------

func _verify_time_freeze_pauses_rift() -> void:
	_leg_count += 1
	var battle := _make_battle(5, 4)
	var owner: OwnerFixture = battle.owner
	var registry: Object = battle.registry
	var power := PowerFixture.new()
	var item := ActiveItemFixture.new()
	registry.entries["smasher_power_smash_state"] = power
	registry.entries["active_item_runtime"] = item
	battle.weather.force_start_weather_event("rift", 1, 0, owner, registry)
	battle.callbacks._serve_ball(owner, registry)
	var rift: Object = battle.weather.get_rift_state()
	_force_flying(rift, 0, 51, Vector2(200.0, 300.0), Vector2(2.0, -5.0))
	var timer_before := float(rift.get("_launch_timer_frames"))
	power.freeze = true
	battle.driver.update_rift_balls(owner, registry, TICK)
	_expect(Vector2(rift.balls[0].pos) == Vector2(200.0, 300.0) and is_equal_approx(float(rift.get("_launch_timer_frames")), timer_before), "천뢰격 freeze holds rift balls and the launch clock")
	power.freeze = false
	item.stopwatch = true
	battle.driver.update_rift_balls(owner, registry, TICK)
	_expect(Vector2(rift.balls[0].pos) == Vector2(200.0, 300.0), "the stopwatch item holds rift balls too")
	item.stopwatch = false
	battle.driver.update_rift_balls(owner, registry, TICK)
	_expect(Vector2(rift.balls[0].pos) != Vector2(200.0, 300.0) and float(rift.get("_launch_timer_frames")) < timer_before, "rift balls move again once time runs")


# --- 17) 틈 동안 랠리 최저속 -----------------------------------------------------------------------

func _verify_rift_speed_floor() -> void:
	_leg_count += 1
	var policy: Object = speed_policy_script.new()
	var plain := {"current_stage": 1, "ai_mode": "champion"}
	var rift_context := {"current_stage": 1, "ai_mode": "champion", "weather_active": true, "weather_type": "rift"}
	var base := float(policy.get_minimum_rally_speed(plain))
	var floor_speed := float(policy.get_minimum_rally_speed(rift_context))
	_expect(absf(floor_speed - base * WeatherRiftState.SPEED_RATIO) < 0.0001, "rift weather lowers the rally floor to 70%% (%.3f of %.3f)" % [floor_speed, base])
	_expect(is_equal_approx(BallSpeedPolicy.RIFT_MINIMUM_SPEED_MULT, WeatherRiftState.SPEED_RATIO), "speed policy rift floor matches the rift launch ratio")
	var slow := Vector2(0.0, base * WeatherRiftState.SPEED_RATIO)
	_expect(policy.enforce_minimum_rally_speed(slow, rift_context).is_equal_approx(slow), "a 70%% rift ball is not pulled up during the rift")
	_expect(absf(policy.enforce_minimum_rally_speed(slow, plain).length() - base) < 0.0001, "without the rift the same ball is pulled to the normal floor")
	var fire := {"current_stage": 1, "ai_mode": "champion", "weather_active": true, "weather_type": "fire"}
	_expect(float(policy.get_minimum_rally_speed(fire)) > base, "fire weather keeps its own raised floor")


# --- 18) 타구 가속 모델 -------------------------------------------------------------------------------

func _verify_hit_burst_model() -> void:
	_leg_count += 1
	var policy: Object = impact_policy_script.new()
	var plain_context := {"ai_mode": "champion", "current_stage": 1}
	var rift_context := {"ai_mode": "champion", "current_stage": 1, "weather_active": true, "weather_type": "rift"}
	var plain: Dictionary = policy.compute_dynamic_impact_boost(Vector2(0.0, 7.0), 7.0, 0.2, plain_context)
	var softened: Dictionary = policy.compute_dynamic_impact_boost(Vector2(0.0, 7.0), 7.0, 0.2, rift_context)
	var expected := 1.0 + (float(plain.boost) - 1.0) * BallImpactBoostPolicy.RIFT_IMPACT_BURST_SCALE
	_expect(absf(float(softened.boost) - expected) < 0.0001 and float(softened.boost) < float(plain.boost), "rift weather scales the burst above 1 by RIFT_IMPACT_BURST_SCALE (%.3f -> %.3f)" % [float(plain.boost), float(softened.boost)])
	var plain_frames := log(float(plain.min_boost) / float(plain.boost)) / log(float(plain.decay_rate))
	var softened_frames := log(float(softened.min_boost) / float(softened.boost)) / log(float(softened.decay_rate))
	_expect(absf(plain_frames - softened_frames) < 0.01, "the trimmed burst settles over the same frames (%.2f vs %.2f)" % [plain_frames, softened_frames])
	var fire: Dictionary = policy.compute_dynamic_impact_boost(Vector2(0.0, 7.0), 7.0, 0.2,
		{"ai_mode": "champion", "current_stage": 1, "weather_active": true, "weather_type": "fire"})
	_expect(is_equal_approx(float(fire.boost), float(plain.boost)), "other weather keeps the normal burst")
	# 틈 물리 공의 순간 가속은 프레임마다 잦아들어 기본 속도로 돌아온다.
	var rift: Object = rift_state_script.new()
	rift.arm(760.0, 5, 0)
	rift.begin_barrage(9.68, 0)
	rift.launched_count = WeatherRiftState.BALL_COUNT
	var slot: Dictionary = rift.balls[0]
	slot.state = WeatherRiftState.SLOT_FLYING
	slot.serial = 81
	slot.pos = Vector2(380.0, 600.0)
	slot.vel = Vector2(0.0, -7.2)
	slot.speed = 7.2
	slot.boost = 2.6
	slot.boost_decay = 0.95
	slot.boost_min = 0.58
	var y_before: float = Vector2(slot.pos).y
	rift.step(1.0, Rect2(), Rect2(), [], 0)
	var first_move: float = y_before - Vector2(slot.pos).y
	_expect(absf(first_move - 7.2 * 2.6 * 0.95) < 0.05, "a bursting rift ball moves base x boost (%.2f px)" % first_move)
	for _frame in 40:
		rift.step(1.0, Rect2(), Rect2(), [], 0)
	_expect(is_equal_approx(float(slot.boost), 1.0) and is_equal_approx(Vector2(slot.vel).length(), 7.2), "the burst settles back to the base speed (boost %.3f)" % float(slot.boost))
	# 넘기고 받기를 거듭해도 가속이 기본 속도로 굳지 않는다.
	var battle := _make_battle(5, 4)
	var owner: OwnerFixture = battle.owner
	var registry: Object = battle.registry
	battle.weather.force_start_weather_event("rift", 1, 0, owner, registry)
	battle.callbacks._serve_ball(owner, registry)
	var live: Object = battle.weather.get_rift_state()
	live.set("_launch_timer_frames", 1.0e9)
	live.launched_count = WeatherRiftState.BALL_COUNT
	live.balls[2].state = WeatherRiftState.SLOT_RESOLVED
	_force_flying(live, 0, 91, Vector2(380.0, 600.0), Vector2(0.0, 6.0))
	_force_flying(live, 1, 92, Vector2(200.0, 200.0), Vector2(0.0, -2.0))
	battle.driver.update_rift_balls(owner, registry, TICK)
	_expect(int(live.main_index) == 0, "first ball takes the main slot")
	for round_trip in 3:
		# 본 공 파이프라인의 타구를 흉내: 기본 속도는 그대로 위로, 순간 가속 2.6.
		owner.ball_vel = Vector2(0.0, -6.0)
		owner.ball_impact_boost = 2.6
		owner.ball_boost_decay_rate = 0.95
		owner.ball_min_boost = 0.58
		owner.ball_pos = Vector2(380.0, 600.0)
		var other := 1 - int(live.main_index)
		_force_flying(live, other, 93 + round_trip, Vector2(380.0, 620.0), Vector2(0.0, 6.0))
		battle.driver.update_rift_balls(owner, registry, TICK)
		var demoted_index := 1 - int(live.main_index)
		var demoted: Dictionary = live.balls[demoted_index]
		_expect(is_equal_approx(Vector2(demoted.vel).length(), 6.0), "round trip %d: the swapped-out ball keeps base 6.0 (%.2f)" % [round_trip, Vector2(demoted.vel).length()])
	# 돌아오는 공은 자기 기본 속도·아직 잦아드는 부스트·자기 랠리 상한 보너스를 그대로 가져온다.
	var incoming := 1 - int(live.main_index)
	owner.ball_vel = Vector2(0.0, -6.0)
	owner.rally_speed_cap_bonus = 4.0
	_force_flying(live, incoming, 99, Vector2(380.0, 620.0), Vector2(0.0, 6.0))
	live.balls[incoming].boost = 1.7
	live.balls[incoming].boost_decay = 0.95
	live.balls[incoming].boost_min = 0.58
	live.balls[incoming].rally_bonus = 1.5
	battle.driver.update_rift_balls(owner, registry, TICK)
	var returned: Dictionary = live.balls[incoming]
	_expect(int(live.main_index) == incoming and is_equal_approx(owner.ball_vel.length(), 6.0), "a returning ball brings its base speed back")
	_expect(owner.ball_impact_boost > 1.0 and is_equal_approx(owner.ball_impact_boost, float(returned.boost)), "a returning ball keeps its decaying boost (%.3f)" % owner.ball_impact_boost)
	_expect(is_equal_approx(owner.rally_speed_cap_bonus, 1.5), "a returning ball brings its own rally cap bonus, not the previous ball's (%.2f)" % owner.rally_speed_cap_bonus)


# --- 고정물 ----------------------------------------------------------------------------------------

func _make_battle(player_ember: int, boss_ember: int, ember_mode: bool = true) -> Dictionary:
	_battle_serial += 1
	var owner := OwnerFixture.new()
	var registry := RegistryFixture.new()
	var score := Score.new()
	var run := Run.new()
	run.begin("rift-seal-%d" % _battle_serial, {}, [{"floor_start": 1, "floor_end": 12}])
	run.ember_max = maxi(run.ember_max, player_ember)
	run.ember_current = player_ember
	var ember := Ember.new()
	if ember_mode:
		score.configure_ember_goal(player_ember, boss_ember)
		ember.begin_battle(run, score)
	var board := Board.new()
	var round_state := Round.new()
	var audio := AudioFixture.new()
	var ball_driver := BallDriverFixture.new()
	var breach := Breach.new()
	var weather: Object = weather_script.new()
	if rift_state_script != WeatherRiftState:
		# 반증 주입은 실제로 들어갔는지 확인한다(타입이 막아 조용히 무시되면 공허 반증이다).
		var rift_variant: Object = rift_state_script.new()
		weather.set("_rift_state", rift_variant)
		_expect(weather.call("get_rift_state") == rift_variant, "variant rift state injection must land")
	var driver: Object = driver_script.new()
	if bridge_script != null:
		# 반증 주입은 실제로 들어갔는지 확인한다(타입이 막아 조용히 무시되면 공허 반증이다).
		var bridge: Object = bridge_script.new()
		driver.set("_rift_bridge", bridge)
		_expect(driver.call("get_rift_bridge") == bridge, "variant bridge injection must land")
	var flow_driver := MatchFlowDriverFixture.new()
	flow_driver.deps_fixture = {
		"score_state": score, "scoreboard_state": board, "round_state": round_state, "audio": audio, "current_stage": 1,
	}
	registry.entries = {
		"weather_event_state": weather,
		"battle_scene_weather_update_driver": driver,
		"match_score_state": score,
		"ember_run_life_state": ember,
		"scoreboard_state": board,
		"round_flow_state": round_state,
		"score_concede_breach_state": breach,
		"game_audio": audio,
		"battle_scene_ball_update_driver": ball_driver,
		"battle_scene_match_event_driver": MatchEventDriver.new(),
		"battle_scene_match_flow_driver": flow_driver,
		"match_flow_controller": MatchFlowController.new(),
	}
	return {
		"owner": owner, "registry": registry, "score": score, "run": run, "ember": ember, "board": board,
		"round_state": round_state, "audio": audio, "ball_driver": ball_driver, "breach": breach,
		"weather": weather, "driver": driver, "flow_driver": flow_driver, "callbacks": callbacks_script.new(),
	}


# 틈의 발사 굴림(위/아래 50%, 세로축 ±55°)을 그대로 따라 원하는 위/아래 순서를 내는 시드를 찾는다.
func _find_rift_seed(pattern: Array) -> int:
	for candidate in range(1, 20000):
		var rng := RandomNumberGenerator.new()
		rng.seed = candidate
		var matched := true
		for upward: bool in pattern:
			var rolled_up := rng.randf() < 0.5
			rng.randf_range(-WeatherRiftState.LAUNCH_SPREAD_DEG, WeatherRiftState.LAUNCH_SPREAD_DEG)
			if rolled_up != upward:
				matched = false
				break
		if matched:
			return candidate
	_failures.append("no rift seed for pattern %s" % str(pattern))
	return 1


func _steer_all_misses(owner: OwnerFixture) -> void:
	owner.player_pos = FAR_AWAY + Vector2(0.0, 700.0)
	owner.boss_pos = FAR_AWAY + Vector2(0.0, 25.0)


func _force_flying(rift: Object, index: int, serial: int, pos: Vector2, vel: Vector2) -> void:
	var slot: Dictionary = rift.balls[index]
	slot.state = WeatherRiftState.SLOT_FLYING
	slot.serial = serial
	slot.pos = pos
	slot.vel = vel
	slot.speed = vel.length()
	slot.cooldown = 0.0
	slot.launched_msec = Time.get_ticks_msec() - 1000


func _has_event(rift: Object, event_type: String) -> bool:
	return not _first_event(rift, event_type).is_empty()


func _first_event(rift: Object, event_type: String) -> Dictionary:
	for event: Dictionary in rift.events:
		if str(event.type) == event_type:
			return event
	return {}


func _has_hangul(text: String) -> bool:
	for index in text.length():
		var code := text.unicode_at(index)
		if (code >= 0xAC00 and code <= 0xD7A3) or (code >= 0x1100 and code <= 0x11FF) or (code >= 0x3130 and code <= 0x318F):
			return true
	return false


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
