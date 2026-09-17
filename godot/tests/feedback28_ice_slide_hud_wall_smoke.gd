extends SceneTree

# 피드백28 A5(2026-09-17): 빙판 활주(대시 → 미끄러짐)와 바람 밀림이 활주구슬·기력구슬(HUD 로프)을 넘어가 구슬과 벽
# 사이에 갇히지 않는다. 날씨 이동은 드라이버가 넘긴 로프 가장자리 경계 [왼쪽 가장자리 최소, 오른쪽 가장자리 최대]
# 안에서 벽처럼 멈춘다(플레이어·보스). 경계가 없으면(760/비풀블리드) 전장 경계만 쓴다.
const WeatherEventState := preload("res://scripts/stages/common/weather_event_state.gd")
const Driver := preload("res://scripts/core/battle_scene_actor_update_driver.gd")

const WIDTH := 1334.0
const PADDLE := 155.0
const BOSS := 100.0
# 와이드 전장의 로프 경계(가장자리 좌표): 왼쪽 기력구슬 오른쪽 접선 190, 오른쪽 활주구슬 왼쪽 접선 1144.
const EDGE_LEFT := 190.0
const EDGE_RIGHT := 1144.0

var _failures: Array[String] = []


class FakeOwner:
	var current_stage := 1
	var playfield_width := WIDTH
	var weather_type := ""
	var weather_event_active := false
	var weather_event_context: Dictionary = {}
	var selected_character_type := "smasher"
	var special_gauge := 120.0
	var special_gauge_max := 500.0
	var player_pos := Vector2(900.0, 700.0)
	var boss_pos := Vector2(300.0, 25.0)
	var boss_vel := 0.0
	var boss_pos_prev := Vector2.ZERO
	var boss_interp_last_physics_usec := 0
	var player_paddle_width := PADDLE
	var player_paddle_height := 50.0
	var boss_paddle_width := BOSS


class FakeDashState:
	var snapshot := {"active": false, "direction": 0}
	func get_snapshot() -> Dictionary:
		return snapshot
	func cancel_active_without_recovery() -> bool:
		snapshot["active"] = false
		return true


class FakeBossAi:
	var snapshot := {"active": false, "direction": 0}
	var next_result: Dictionary = {}
	func get_dash_token_snapshot() -> Dictionary:
		return snapshot
	func update(_delta: float, boss_pos: Vector2, boss_vel: float, _context: Dictionary) -> Dictionary:
		if next_result.is_empty():
			return {"boss_pos": boss_pos, "boss_vel": boss_vel}
		return next_result


class FakeContextBuilder:
	var context: Dictionary = {}
	func build_boss_ai_context(_owner: Object, _registry: Object) -> Dictionary:
		return context


class RecorderWeather:
	var bounds: Array[Vector2] = []
	func apply_boss_motion_effects_to_result(_result: Dictionary, _owner: Object, _registry: Object, _fps_scale: float, x_bounds: Vector2 = Vector2(-INF, INF)) -> void:
		bounds.append(x_bounds)


class FakeRegistry:
	var dash_state := FakeDashState.new()
	var boss_ai := FakeBossAi.new()
	var context_builder := FakeContextBuilder.new()
	var weather: Object = null
	func get_instance(key: String) -> Object:
		match key:
			"smasher_dash_state":
				return dash_state
			"boss_ai_state":
				return boss_ai
			"battle_update_context":
				return context_builder
			"weather_event_state":
				return weather
		return null


func _init() -> void:
	_player_slide_stops_at_rope()
	_player_slide_without_rope_reaches_wall()
	_boss_slide_stops_at_rope()
	_boss_momentum_clamps_to_rope()
	_wind_clamps_to_rope()
	_driver_forwards_rope_edges()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_ice_slide_hud_wall_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _ice(owner: FakeOwner, registry: FakeRegistry) -> Object:
	var weather: Object = WeatherEventState.new()
	weather.force_start_weather_event("ice", 1, 1, owner, null)
	registry.dash_state.snapshot = {"active": true, "direction": 1, "timer": 15.0}
	return weather


func _run_player_slide(weather: Object, owner: FakeOwner, registry: FakeRegistry, bounds: Vector2, frames: int) -> Array:
	# 대시 프레임 → 활주 시작. 이어서 활주가 끝날 때까지 프레임을 돌리며 최대 x 를 기록한다.
	var pos := owner.player_pos
	var max_x := pos.x
	var result := {"player_pos": pos + Vector2(28.0, 0.0), "player_paddle_width": PADDLE, "player_speed": 0.0}
	weather.apply_player_motion_effects_to_result(result, owner, registry, 1.0, bounds)
	pos = result["player_pos"]
	registry.dash_state.snapshot = {"active": false, "direction": 1, "timer": 0.0}
	for frame in range(frames):
		max_x = maxf(max_x, pos.x)
		result = {"player_pos": pos, "player_paddle_width": PADDLE, "player_speed": 0.0}
		weather.apply_player_motion_effects_to_result(result, owner, registry, 1.0, bounds)
		pos = result["player_pos"]
		owner.player_pos = pos
		if not bool(weather.get_weather_context().get("ice_player_slide_active", false)):
			break
	return [pos, maxf(max_x, pos.x), bool(weather.get_weather_context().get("ice_player_slide_active", false))]


func _player_slide_stops_at_rope() -> void:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var weather := _ice(owner, registry)
	var run := _run_player_slide(weather, owner, registry, Vector2(EDGE_LEFT, EDGE_RIGHT), 120)
	var pos: Vector2 = run[0]
	var stop_x := EDGE_RIGHT - PADDLE
	_expect(is_equal_approx(pos.x, stop_x), "player ice slide stops with its right edge on the dash-orb rope (x=%s, want %s)" % [pos.x, stop_x])
	_expect(float(run[1]) <= stop_x + 0.001, "player ice slide never crosses the rope (max x=%s)" % run[1])
	_expect(not bool(run[2]), "the slide ends on rope contact like a wall")


func _player_slide_without_rope_reaches_wall() -> void:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var weather := _ice(owner, registry)
	var run := _run_player_slide(weather, owner, registry, Vector2(-INF, INF), 120)
	var pos: Vector2 = run[0]
	_expect(is_equal_approx(pos.x, WIDTH - PADDLE), "without rope bounds the slide still stops at the field wall (x=%s)" % pos.x)
	var default_owner := FakeOwner.new()
	var default_registry := FakeRegistry.new()
	var default_weather := _ice(default_owner, default_registry)
	var result := {"player_pos": default_owner.player_pos + Vector2(28.0, 0.0), "player_paddle_width": PADDLE, "player_speed": 0.0}
	default_weather.apply_player_motion_effects_to_result(result, default_owner, default_registry, 1.0)
	_expect(is_equal_approx(Vector2(result["player_pos"]).x, default_owner.player_pos.x + 25.0), "the bounds argument defaults to unbounded for existing callers")


func _boss_slide_stops_at_rope() -> void:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var weather: Object = WeatherEventState.new()
	weather.force_start_weather_event("ice", 1, 1, owner, null)
	var bounds := Vector2(EDGE_LEFT, EDGE_RIGHT)
	# 대시 활성 프레임 → 다음 프레임 대시 종료 = 활주 시작(왼쪽으로).
	registry.boss_ai.snapshot = {"active": true, "direction": -1}
	var result := {"boss_pos": owner.boss_pos, "boss_vel": 0.0, "boss_paddle_width": BOSS}
	weather.apply_boss_motion_effects_to_result(result, owner, registry, 1.0, bounds)
	registry.boss_ai.snapshot = {"active": false, "direction": -1}
	var pos := owner.boss_pos
	var min_x := pos.x
	for frame in range(120):
		result = {"boss_pos": pos, "boss_vel": 0.0, "boss_paddle_width": BOSS}
		weather.apply_boss_motion_effects_to_result(result, owner, registry, 1.0, bounds)
		pos = result["boss_pos"]
		owner.boss_pos = pos
		min_x = minf(min_x, pos.x)
		if not bool(weather.get_weather_context().get("ice_boss_slide_active", false)):
			break
	_expect(is_equal_approx(pos.x, EDGE_LEFT), "boss ice slide stops with its left edge on the gauge-orb rope (x=%s, want %s)" % [pos.x, EDGE_LEFT])
	_expect(min_x >= EDGE_LEFT - 0.001, "boss ice slide never crosses the rope (min x=%s)" % min_x)
	_expect(not bool(weather.get_weather_context().get("ice_boss_slide_active", false)), "the boss slide ends on rope contact")


func _boss_momentum_clamps_to_rope() -> void:
	# 활주가 아닌 빙판 관성 경로(AI 결과 블렌드)도 로프 밖으로 나가지 않는다.
	var owner := FakeOwner.new()
	owner.boss_pos = Vector2(EDGE_RIGHT - BOSS - 5.0, 25.0)
	owner.boss_vel = 12.0
	var registry := FakeRegistry.new()
	var weather: Object = WeatherEventState.new()
	weather.force_start_weather_event("ice", 1, 1, owner, null)
	var bounds := Vector2(EDGE_LEFT, EDGE_RIGHT)
	var result := {"boss_pos": Vector2(EDGE_RIGHT + 40.0, 25.0), "boss_vel": 12.0, "boss_paddle_width": BOSS}
	weather.apply_boss_motion_effects_to_result(result, owner, registry, 1.0, bounds)
	var pos: Vector2 = result["boss_pos"]
	_expect(pos.x <= EDGE_RIGHT - BOSS + 0.001, "boss ice momentum is clamped inside the rope (x=%s)" % pos.x)
	_expect(float(result["boss_vel"]) <= 0.0, "hitting the rope reflects the boss momentum like the wall does (vel=%s)" % result["boss_vel"])


func _wind_clamps_to_rope() -> void:
	var owner := FakeOwner.new()
	owner.player_pos = Vector2(EDGE_RIGHT - PADDLE - 1.0, 700.0)
	owner.boss_pos = Vector2(EDGE_LEFT + 1.0, 25.0)
	var registry := FakeRegistry.new()
	var weather: Object = WeatherEventState.new()
	weather.force_start_weather_event("gust", 1, 1, owner, null)
	var bounds := Vector2(EDGE_LEFT, EDGE_RIGHT)
	var player_result := {"player_pos": owner.player_pos, "player_paddle_width": PADDLE, "player_speed": 0.0}
	for frame in range(60):
		weather.apply_player_motion_effects_to_result(player_result, owner, registry, 1.0, bounds)
	_expect(Vector2(player_result["player_pos"]).x <= EDGE_RIGHT - PADDLE + 0.001, "gust cannot push the player past the rope (x=%s)" % Vector2(player_result["player_pos"]).x)
	weather.force_start_weather_event("gust", 1, -1, owner, null)
	var boss_result := {"boss_pos": owner.boss_pos, "boss_vel": 0.0, "boss_paddle_width": BOSS}
	for frame in range(60):
		weather.apply_boss_motion_effects_to_result(boss_result, owner, registry, 1.0, bounds)
	_expect(Vector2(boss_result["boss_pos"]).x >= EDGE_LEFT - 0.001, "gust cannot push the boss past the rope (x=%s)" % Vector2(boss_result["boss_pos"]).x)


func _driver_forwards_rope_edges() -> void:
	# 호출자 경로(GRT-048): 드라이버가 보스 AI 컨텍스트의 중심 좌표 로프 경계를 가장자리 좌표로 바꿔 날씨에 넘긴다.
	var owner := FakeOwner.new()
	owner.weather_event_active = true
	var registry := FakeRegistry.new()
	var recorder := RecorderWeather.new()
	registry.weather = recorder
	registry.context_builder.context = {"boss_rope_left": EDGE_LEFT + BOSS * 0.5, "boss_rope_right": EDGE_RIGHT - BOSS * 0.5, "boss_paddle_width": BOSS}
	var driver: Object = Driver.new()
	driver.update_boss_ai(owner, registry, 1.0 / 60.0)
	_expect(recorder.bounds.size() == 1 and recorder.bounds[0].is_equal_approx(Vector2(EDGE_LEFT, EDGE_RIGHT)), "update_boss_ai passes boss rope edges (%s)" % [recorder.bounds])
	registry.context_builder.context = {"boss_paddle_width": BOSS}
	driver.update_boss_ai(owner, registry, 1.0 / 60.0)
	_expect(recorder.bounds.size() == 2 and recorder.bounds[1] == Vector2(-INF, INF), "without rope keys the driver passes unbounded edges (%s)" % [recorder.bounds])
	var player_edges: Vector2 = Driver._rope_edge_bounds({"player_rope_left": EDGE_LEFT, "player_rope_right": EDGE_RIGHT}, "player_rope_left", "player_rope_right", 0.0)
	_expect(player_edges.is_equal_approx(Vector2(EDGE_LEFT, EDGE_RIGHT)), "player rope keys are already edge coordinates (%s)" % player_edges)
	var source: String = FileAccess.get_file_as_string("res://scripts/core/battle_scene_actor_update_driver.gd")
	_expect(source.contains('_apply_player_weather_motion(result, owner, registry, fps_scale, character_type, _rope_edge_bounds(config, "player_rope_left", "player_rope_right", 0.0))'), "update_player_control forwards the player config rope edges to the weather motion")
