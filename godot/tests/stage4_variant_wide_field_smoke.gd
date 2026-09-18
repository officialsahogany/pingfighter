extends SceneTree

# 코덱스 리뷰 P1/P2(2026-09-18, 착지 f9255d5bc): 우레·비연의 가로 판정·FX 가 760 에 묶여 있었다.
# 전폭(1334) 전장에서 오른쪽 차선(x=1080)의 플레이어/공에 대해
#   우레: 낙뢰 세 지점이 플레이어 차선을 겨냥하고(전부 700 으로 몰리지 않음), 진동파를 공으로 끊을 수 있고(감전 없음),
#   비연: 검기 3개가 생성 다음 틱에도 살아 있고, 횡풍이 공을 꺾으며, FX 호스트 클립·바람 폭이 전장 폭과 같다.
# 760 대조군은 옛 동작 그대로. 실제 제품 경로(카탈로그 변형 상태 → 효과 컨트롤러 → 볼 이벤트 프로세서/스테퍼 → 배경 후처리 충돌)를 탄다.
const Catalog := preload("res://scripts/resources/gameplay_stage_module_catalog.gd")
const Effects := preload("res://scripts/effects/battle_effects_update_controller.gd")
const MapState := preload("res://scripts/stages/stage4/stage4_map_state.gd")
const Background := preload("res://scripts/stages/stage4/stage4_pillar_background.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const Stepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const Status := preload("res://scripts/status/status_effect_state.gd")
const UreState := preload("res://scripts/stages/stage4/stage4_ure_state.gd")
const BiyeonState := preload("res://scripts/stages/stage4/stage4_biyeon_state.gd")
const UreHost := preload("res://scripts/stages/stage4/stage4_ure_fx_host.gd")
const BiyeonHost := preload("res://scripts/stages/stage4/stage4_biyeon_fx_host.gd")

const CASES := [{"width": 760.0, "x": 380.0}, {"width": 1334.0, "x": 1080.0}]

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _context(variant: String, width: float, x: float) -> Dictionary:
	return {"current_stage": 4, "stage_boss_variant": variant, "ball_active": true, "waiting_for_serve": false,
		"width": width, "height": 750.0, "playfield_width": width, "game_size": Vector2(width, 750.0), "render_scale": 1.0,
		"ball_pos": Vector2(x, 640.0), "ball_vel": Vector2(0.0, 100.0), "ball_size": 16.0,
		"player_pos": Vector2(x - 50.0, 690.0), "player_paddle_size": Vector2(100.0, 50.0),
		"boss_pos": Vector2(x - 50.0, 49.0), "boss_paddle_size": Vector2(100.0, 40.0)}


func _run() -> void:
	for case: Dictionary in CASES:
		var width: float = case["width"]
		var x: float = case["x"]
		_ure(width, x)
		_biyeon(width, x)
	_clamp_contract()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("stage4_variant_wide_field_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _new_state() -> Object:
	return load(str(Catalog.new().get_spec("stage4_ponk_skill_state")["path"])).new()


func _ure(width: float, x: float) -> void:
	var label := "ure width=%d x=%d" % [int(width), int(x)]
	var state: Object = _new_state()
	var context := _context("ure", width, x)
	var status := Status.new()
	var background := Background.new()
	var deps := {"stage4_ponk_skill_state": state, "stage4_map_state": MapState.new(), "stage_background": background,
		"status_effect_state": status, "motion_stepper": Stepper.new()}
	var effects := Effects.new()
	effects.update(0.0, context, deps)
	_expect(is_equal_approx(float(state.ure.field_width), width), "%s: state tracks the context width (%s)" % [label, state.ure.field_width])
	# 삼박낙뢰: 가운데 지점이 플레이어 차선, 양옆은 ±180 이 전장 안에서 유지된다.
	state.ure.thunder_cooldown = 0.0
	effects.update(0.0, context, deps)
	var xs: Array[float] = []
	for strike: Dictionary in state.ure.strikes:
		xs.append(float(strike["x"]))
	_expect(xs.size() == 3 and is_equal_approx(xs[1], x), "%s: thunder marks the current player lane (%s)" % [label, xs])
	_expect(xs.size() == 3 and is_equal_approx(xs[0], x - 180.0) and is_equal_approx(xs[2], x + 180.0), "%s: side strikes keep the 180px lane spacing inside the field (%s)" % [label, xs])
	for strike_x in xs:
		_expect(strike_x >= UreState.STRIKE_EDGE_MARGIN and strike_x <= width - UreState.STRIKE_EDGE_MARGIN, "%s: strike stays inside the field margin (%s)" % [label, strike_x])
	# 진동파: 같은 차선의 공이 파동을 끊고, 플레이어는 감전되지 않는다.
	state.reset_round()
	state.ure.wave_active = true
	state.ure.wave_y = 665.0
	state.ure.wave_prev_y = 665.0
	effects.update(0.1, context, deps)
	var scene := {"ball_pos": Vector2(x, 640.0), "ball_vel": Vector2(0.0, 100.0)}
	Processor.new().step_motion(scene, 1.0, context, deps, {})
	background.resolve_ball_collision(scene, context, deps)
	_expect(int(state.ure.waves_blocked) == 1, "%s: the ball intercepts the wave in its own lane (%d)" % [label, state.ure.waves_blocked])
	_expect(not status.has_status("player", "stun"), "%s: an intercepted wave does not shock the player" % label)
	# 진동파 가로 판정: 전장 바깥은 제외, 전장 안 오른쪽 끝은 포함.
	state.reset_round()
	effects.update(0.0, context, deps)
	state.ure.wave_active = true
	state.ure.wave_y = 400.0
	state.ure.wave_prev_y = 380.0
	_expect(state.ure.query_wave_collision(Vector2(width + 5.0, 370.0), Vector2(width + 5.0, 410.0), Vector2(0.0, 40.0), 16.0).is_empty(), "%s: wave contact beyond the field edge is rejected" % label)
	_expect(not state.ure.query_wave_collision(Vector2(width - 5.0, 370.0), Vector2(width - 5.0, 410.0), Vector2(0.0, 40.0), 16.0).is_empty(), "%s: wave contact inside the right edge is accepted" % label)
	_fx(UreHost.new(), state, context, width, label)
	state.reset()
	background.reset()


func _biyeon(width: float, x: float) -> void:
	var label := "biyeon width=%d x=%d" % [int(width), int(x)]
	var state: Object = _new_state()
	var context := _context("biyeon", width, x)
	var status := Status.new()
	var background := Background.new()
	var deps := {"stage4_ponk_skill_state": state, "stage4_map_state": MapState.new(), "stage_background": background,
		"status_effect_state": status, "motion_stepper": Stepper.new()}
	var effects := Effects.new()
	effects.update(0.0, context, deps)
	_expect(is_equal_approx(float(state.biyeon.field_width), width), "%s: state tracks the context width (%s)" % [label, state.biyeon.field_width])
	# 낙엽삼섬: 보스 아래에서 생성된 검기 3개가 다음 틱에도 전장 안에 남아 있다.
	state.biyeon.blades_cooldown = 0.0
	effects.update(0.0, context, deps)
	for _tick in range(60):
		if state.biyeon.blades.size() > 0:
			break
		effects.update(1.0 / 60.0, context, deps)
	var spawned: int = state.biyeon.blades.size()
	effects.update(1.0 / 60.0, context, deps)
	_expect(spawned == 3 and state.biyeon.blades.size() == 3, "%s: three blades survive the tick after spawning (%d -> %d)" % [label, spawned, state.biyeon.blades.size()])
	# 검기는 전장 오른쪽 바깥(폭+여백)을 지나야 소멸한다.
	var edge_blade := {"id": 9, "cycle": 99, "pos": Vector2(width - 1.0, 300.0), "velocity": Vector2(0.0, 0.0), "age": 0.0}
	state.biyeon.blades.append(edge_blade)
	effects.update(1.0 / 60.0, context, deps)
	_expect(state.biyeon.blades.size() == 4, "%s: a blade at the right edge is retained (%d)" % [label, state.biyeon.blades.size()])
	state.biyeon.blades[3]["pos"] = Vector2(width + BiyeonState.BLADE_EXIT_MARGIN + 1.0, 300.0)
	effects.update(1.0 / 60.0, context, deps)
	_expect(state.biyeon.blades.size() == 3, "%s: a blade beyond the exit margin is retired (%d)" % [label, state.biyeon.blades.size()])
	# 횡풍: 오른쪽 차선의 공도 꺾인다.
	state.reset_round()
	effects.update(0.0, context, deps)
	state.biyeon.wind_remaining = 2.0
	var wind_scene := {"ball_pos": Vector2(x, 300.0), "ball_vel": Vector2(0.0, 100.0)}
	Processor.new().step_motion(wind_scene, 1.0, context, deps, {})
	_expect(int(state.biyeon.wind_contacts) == 1, "%s: the crosswind redirects the ball in this lane (%d)" % [label, state.biyeon.wind_contacts])
	_expect((wind_scene["ball_vel"] as Vector2).x > 0.0, "%s: the redirected ball leans with the wind (%s)" % [label, wind_scene["ball_vel"]])
	_fx(BiyeonHost.new(), state, context, width, label)
	state.reset()
	background.reset()


func _fx(host: Node2D, state: Object, context: Dictionary, width: float, label: String) -> void:
	var canvas := Node2D.new()
	root.add_child(canvas)
	host.prewarm_node_pipeline()
	host.attach_to_canvas(canvas, false)
	context.merge(state.get_actor_draw_context(), true)
	host.sync_state(context, Vector2.ZERO)
	var debug: Dictionary = host.get_debug_state()
	_expect(debug.get("clip_size", Vector2.ZERO) == Vector2(width, 750.0), "%s: FX clip covers the whole field (%s)" % [label, debug.get("clip_size")])
	_expect(is_equal_approx(float(debug.get("field_width", 0.0)), width), "%s: FX paint layer knows the field width (%s)" % [label, debug.get("field_width")])
	host.free()
	canvas.free()


func _clamp_contract() -> void:
	# 낙뢰 클램프는 전장 폭에서 유도된다: 1334 전장에서 x=1300 은 1274 로, 760 전장에서는 700 으로 붙는다.
	var ure := UreState.new()
	ure.field_width = 1334.0
	_expect(is_equal_approx(ure.clamp_strike_x(1300.0), 1274.0), "wide clamp keeps the strike 60px inside the right edge (%s)" % ure.clamp_strike_x(1300.0))
	ure.field_width = 760.0
	_expect(is_equal_approx(ure.clamp_strike_x(1300.0), 700.0), "760 clamp keeps the legacy 700 ceiling (%s)" % ure.clamp_strike_x(1300.0))
	_expect(is_equal_approx(UreState.width_of({}), 760.0) and is_equal_approx(UreState.width_of({"width": 1334.0}), 1334.0), "width_of reads context.width with the 760 default")
	_expect(is_equal_approx(BiyeonState.width_of({}), 760.0) and is_equal_approx(BiyeonState.width_of({"width": 1334.0}), 1334.0), "biyeon width_of reads context.width with the 760 default")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
