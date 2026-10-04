extends SceneTree

## 혼란의 틈(날씨 이벤트) 씰 (2026-10-05).
## 사용자 "맵 가운데에서 차원의 틈같은게 생기고 공을 랜덤한 방향으로 1개씩 발사(원래 공속도에서 -30%), 총 3개 ..
## 가드를 공 1개를 못해서 놓칠때마다 해당 진영에 불씨가 하나 차감 .. 전광판에서 불씨를 총 3개 차감 ..
## 1개 가드실패로 불씨가 차감될때 즉시 상단 점수 hud 바에서 불씨가 1개 차감".
##  1) 틈 상태: 첫 발사 지연 뒤 간격마다 1개씩 3개, 서브 속도 × 0.70, 세로축 ±55° 안. 벽 반사·패들 반사(맞은 자리
##     비례 꺾임·4% 가속·서브 속도 상한)·골라인(위 = 보스가 놓침 = 플레이어 득점). 흩기는 대기·비행 공 모두.
##  2) 생산 서브 경로(battle_scene_update_callbacks._serve_ball): 틈이 열린 라운드는 본 공 대신 틈이 발사하고 본 공은
##     주차(비활성·화면 밖)·서브 대기 닫힘. 반대: 다른 날씨는 볼 드라이버 서브.
##  3) 생산 공 틱 경로(_update_ball): 남은 공이 있는 놓침 = 즉시 차감(점수·런 불씨·상단 투영·live 사건·실점 파단·
##     소멸음, 전광판 없음). 마지막 공 = 실 match_event_driver → 실 흐름 컨트롤러 → 실 점수 컨트롤러로 전광판이 서고
##     쪽별 라운드 요약(from→to)이 실린다.
##  4) 경기를 끝내는 놓침은 남은 공이 있어도 최종 경로로 가고 남은 공은 흩어진다.
##  5) 오딘의 눈 벌칙 중 플레이어 놓침은 최종 경로(사망 연출)로 간다.
##  6) 보스 AI: 실 컨텍스트 빌더가 표적 공(보스 줄에 가장 먼저 닿는 공)으로 공 키를 치환. 반대: 날던 공이 없으면 그대로.
##  7) 예측 상태: 표적 일련번호가 바뀌면 실수 굴림을 새로 한다. 반대: 같은 표적은 유지.
##  8) 상단 미니판: live 사건은 서브 대기가 아니어도 흔들고 끈다. 반대: live 아닌 사건은 서브 대기 밖에서 애니 없음.
##  9) 전광판 시간표: 5→2 는 오른쪽부터 0·간격·간격×2 로 세 불씨를 태우고 두루마리·소멸음 수가 늘어난다. 반대: 평소
##     단일 사건은 맨 끝 하나·지연 0·기존 길이.
## 10) 날씨 굴림: 불씨 규칙 전투에서만 틈이 나오고 7점제는 기존 7종. 1라운드 지속, 이어지는 라운드는 재장전.
##     바알의 장화가 틈을 흡수하지 않는다.
## 11) 디버그 해제가 날던 틈을 닫으면 주차한 본 공이 서브 대기로 돌아온다. 반대: 주차 없으면 손대지 않는다.
## 12) 6개 언어 시작·종료 문구에 한글이 새지 않는다.
## 13) 렌더러: 텍스처 4장 굽기 크기, 열린 틈·날던 공을 CanvasItem._draw 에서 그리고, 틈이 없으면 0.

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

const TICK := 1.0 / 60.0
const HIDDEN := Vector2(-100.0, -100.0)
const FAR_AWAY := Vector2(-4000.0, 0.0)
const EXPECTED_LEG_COUNT := 13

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


class BallDriverFixture:
	extends RefCounted
	var serves := 0
	var resets := 0
	var updates := 0

	func serve_ball(owner: Object, _registry: Object) -> void:
		serves += 1
		owner.set("ball_active", true)

	func reset_ball(owner: Object, _registry: Object) -> void:
		resets += 1
		owner.set("ball_active", false)
		owner.set("ball_pos", Vector2(380.0, 375.0))

	func update_ball(_owner: Object, _registry: Object, _delta: float, _score_callback: Callable, _restart_callback: Callable) -> void:
		updates += 1


class OdinMythicFixture:
	extends RefCounted
	var death_sequences := 0

	func is_odins_eye_penalty_active() -> bool:
		return true

	func begin_odins_eye_death_sequence(_loss_type: String) -> bool:
		death_sequences += 1
		return true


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
	_verify_weather_roll_rounds_and_absorb()
	_verify_debug_release()
	_verify_localization()
	await _verify_renderer()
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
	var serve_speed := 9.68
	_expect(rift.begin_barrage(serve_speed, 1000), "open rift starts on the serve signal")
	_expect(not rift.begin_barrage(serve_speed, 1000), "a running barrage cannot restart")
	_expect(is_equal_approx(rift.base_speed, serve_speed * 0.70), "rift balls fly at 70%% of the serve speed (%.3f)" % rift.base_speed)
	var no_paddle := Rect2()
	var obstacles: Array = []
	var launch_frames: Array[int] = []
	for frame in range(1, 140):
		rift.step(1.0, no_paddle, no_paddle, obstacles, 1000 + frame * 16)
		for event: Dictionary in rift.events:
			if str(event.type) == WeatherRiftState.EVENT_LAUNCH:
				launch_frames.append(frame)
				var vel: Vector2 = event.vel
				var angle_from_vertical := rad_to_deg(absf(atan2(vel.x, absf(vel.y))))
				_expect(absf(vel.length() - serve_speed * 0.70) < 0.001, "launch speed is 70%% serve speed")
				_expect(angle_from_vertical <= WeatherRiftState.LAUNCH_SPREAD_DEG + 0.01, "launch stays within ±55° of vertical")
	_expect(launch_frames == [24, 72, 120], "three launches one at a time at 24/72/120 frames (got %s)" % str(launch_frames))
	var upward_count := 0
	for slot: Dictionary in rift.balls:
		if Vector2(slot.vel).y < 0.0 or str(slot.exit_side) == "top":
			upward_count += 1
	_expect(upward_count == 2, "seeded launch pattern is up/down/up (upward %d)" % upward_count)
	# 패들 반사: 아래로 오는 공이 패들 오른쪽 끝을 맞으면 위로, 오른쪽으로 꺾이고 4% 빨라진다.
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
	_expect(absf(after.length() - 7.0 * WeatherRiftState.PADDLE_HIT_SPEEDUP) < 0.01, "paddle hit speeds the rift ball up by 4%%")
	_expect(_has_event(hit, WeatherRiftState.EVENT_PADDLE), "paddle contact emits a paddle event")
	# 속도 상한: 서브 속도(10)를 넘지 않는다.
	slot0.speed = 9.9
	slot0.pos = Vector2(380.0, 690.0)
	slot0.vel = Vector2(0.0, 9.9)
	slot0.cooldown = 0.0
	hit.step(1.0, player_rect, Rect2(), obstacles, 0)
	_expect(Vector2(slot0.vel).length() <= 10.0 + 0.001, "paddle speed-up never exceeds the serve speed")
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
	# 흩기: 대기·비행 공이 모두 흩어지고 닫힌다.
	var dissolve: Object = rift_state_script.new()
	dissolve.arm(760.0, 3, 0)
	dissolve.begin_barrage(10.0, 0)
	for _frame in 30:
		dissolve.step(1.0, Rect2(), Rect2(), obstacles, 0)
	_expect(dissolve.get_flying_count() == 1 and dissolve.get_unresolved_count() == 3, "one flying + two pending before dissolve")
	_expect(dissolve.dissolve_remaining(0) == 3 and dissolve.get_unresolved_count() == 0, "dissolve removes flying and pending balls")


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
	var misses: Array[String] = []
	# 사건 목록은 다음 틱까지 남는다(다리는 같은 틱에 한 번 읽는다). 공 일련번호로 한 번씩만 센다.
	var seen_serials: Dictionary = {}
	var board_seen_before_final := false
	var first_live_checked := false
	for _frame in 600:
		battle.callbacks._update_ball(TICK, owner, registry)
		for event: Dictionary in rift.events:
			if str(event.type) == WeatherRiftState.EVENT_MISS and not seen_serials.has(int(event.serial)):
				seen_serials[int(event.serial)] = true
				misses.append(str(event.scoring_side))
		if misses.size() == 1 and not first_live_checked:
			first_live_checked = true
			_expect(not board.is_active(), "first miss deducts without the scoreboard")
			_expect(bridge.live_deduction_count == 1 and score.player_score + score.boss_score == 1, "first miss is an immediate score")
			var live_event: Dictionary = ember.last_event
			_expect(bool(live_event.get("live", false)) and str(live_event.get("kind", "")) == "round", "top HUD event is a live round deduction")
			_expect(breach.get_trigger_count() == 1, "immediate deduction places the concede breach")
			_expect(audio.count("burn") == 1, "immediate deduction plays the ember burn-out cue")
		if misses.size() < 3 and board.is_active():
			board_seen_before_final = true
		if board.is_active():
			break
	var player_losses := misses.count("boss")
	var boss_losses := misses.count("player")
	_expect(misses.size() == 3 and player_losses == 1 and boss_losses == 2, "up/down/up launches: boss misses 2, player misses 1 (%s)" % str(misses))
	_expect(not board_seen_before_final, "scoreboard never opens before the last rift ball")
	_expect(bridge.live_deduction_count == 2 and bridge.final_route_count == 1, "two live deductions then one final score path")
	_expect(board.is_active() and str(board.get_last_scoring_side()) == misses.back(), "last miss opens the real scoreboard")
	_expect(run.get_ember() == 4 and int(ember.player_current) == 4, "player ember 5 -> 4 on the run and the top HUD")
	_expect(int(ember.boss_current) == 2 and score.player_score == 2 and score.boss_score == 1, "boss ember 4 -> 2, scores 2:1")
	var burns: Dictionary = board.get_ember_round_burns()
	_expect(burns == {"player": {"from": 5, "to": 4}, "boss": {"from": 4, "to": 2}}, "scoreboard round summary burns 5->4 and 4->2 (%s)" % str(burns))
	_expect(board.has_ember_burn_out() and board.get_ember_burn_count() == 2, "scoreboard burns two flames on the worse side")
	var expected_duration: float = Board.SCOREBOARD_TOTAL_DURATION + Board.EMBER_BURN_OUT_DELAY + EmberPanel.BURN_STAGGER
	_expect(absf(board.get_total_duration() - expected_duration) < 0.0001, "scroll holds one stagger longer (%.3f)" % board.get_total_duration())
	_expect(rift.phase == WeatherRiftState.PHASE_CLOSING and not bridge.parked, "rift closes and releases the park on the final score")
	_expect(not owner.ball_active and owner.ball_pos == HIDDEN, "main ball stays parked under the scoreboard")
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
	var first_miss := ""
	for _frame in 600:
		battle.callbacks._update_ball(TICK, owner, registry)
		var miss := _first_event(rift, WeatherRiftState.EVENT_MISS)
		if not miss.is_empty():
			first_miss = str(miss.scoring_side)
			break
	_expect(first_miss == "boss", "first rift ball is the player's miss")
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
	battle.weather.force_start_weather_event("rift", 1, 0, owner, battle.registry)
	rift.arm(760.0, _find_rift_seed([false, true, true]))
	battle.callbacks._serve_ball(owner, battle.registry)
	_steer_all_misses(owner)
	for _frame in 600:
		battle.callbacks._update_ball(TICK, owner, battle.registry)
		if not _first_event(rift, WeatherRiftState.EVENT_MISS).is_empty():
			break
	var bridge: Object = battle.driver.get_rift_bridge()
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


# --- 10) 날씨 굴림·라운드·흡수 -------------------------------------------------------------------

func _verify_weather_roll_rounds_and_absorb() -> void:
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
	_expect(weather._resolve_duration("rift", 0) == 1, "random rift lasts one round")
	# 이어지는 라운드: 남은 라운드가 있으면 새 라운드의 틈을 다시 장전한다.
	var battle := _make_battle(5, 4)
	var owner: OwnerFixture = battle.owner
	battle.weather.force_start_weather_event("rift", 2, 0, owner, battle.registry)
	battle.callbacks._serve_ball(owner, battle.registry)
	_expect(battle.weather.is_rift_barrage_active(), "first round barrage")
	battle.weather.advance_round_start(owner, battle.registry)
	_expect(battle.weather.is_rift_open() and battle.weather.get_rift_state().launched_count == 0, "next round re-arms a fresh rift")
	battle.weather.advance_round_start(owner, battle.registry)
	_expect(not battle.weather.is_rift_active() and not battle.weather.get_rift_state().is_active(), "rift ends after its rounds")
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
	_expect(host.draws >= open_draws + 4, "a flying rift ball adds its glow layers (%d)" % host.draws)
	battle.weather.force_end_weather_event(battle.owner, battle.registry)
	host.queue_redraw()
	await process_frame
	await process_frame
	_expect(host.draws == 0, "ended rift draws nothing")
	host.queue_free()
	await process_frame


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
