extends SceneTree

# NR-FX-2 rev1 근두운비행 도약 연출 씰 (2026-09-14,
# docs/smasher_nimbus_ride_playtest2_directives_2026_09_14.md §NR-FX-2 rev1).
# 실 상태(smasher_nimbus_ride_state) 로 LAUNCH 를 일으키고, 실 렌더러의
# _sync_nimbus_launch_fx 관통으로 부트가 만든 host 를 값으로 관측한다.
#  0. 부트 소유자(presentation 모듈) prewarm_assets_step → prewarm_runtime_nodes(canvas)
#     가 host 를 캔버스 스코프에 부착·구성한다(머티리얼 2·클립·보간 OFF). 재호출은 중복 생성 0.
#  1. 흡입 emitting 은 launch_t 0~0.25 에서만. 흡입 앵커 y 는 항상 바닥(cloud_anchor.y
#     + offset_y - 발치 10px). 합류 앵커는 0.25~0.5 lerp, 0.5 뒤 패들 하단. FLY 에서 host 숨김.
#  2. 버스트는 launch 당 1회(0.25 첫 통과 프레임), 같은 컨텍스트 재동기화·잔여 프레임에 restart 0.
#     새 LAUNCH 에서 다시 1회.
#  3. force_land → host 숨김·흡입/버스트 emitting false·버스트 가드 리셋(다음 LAUNCH 재발화).
#     레지스트리 경계 정리(tear_down_from_canvas) 뒤 LAUNCH 재동기화가 process/visible 을 복원.
#  4. 상태 컨텍스트 7키 불변(전후 동일, 렌더러가 새 키를 넣지 않는다).
#  5. 도약+비행 100프레임 동안 전역 RNG 불변(차분 시드).
#  6. 머티리얼 인스턴스 고정: 100프레임 동안 intake/burst process_material id 불변, 생성 횟수 2 유지.
# 반증: (a) 버스트 `_burst_fired` 가드 제거 → 레그 2 RED / (b) 흡입 앵커의 `+ offset_y`
# 바닥 되돌림 제거 → 레그 1 RED / (c) set_active(false) 의 emitting=false 제거 → 레그 3 RED.

const NimbusState := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
const Presentation := preload("res://scripts/characters/smasher_nimbus_launch_fx_presentation.gd")
const LaunchFxHost := preload("res://scripts/characters/smasher_nimbus_launch_fx_host.gd")
const ActorRenderer := preload("res://scripts/stages/stage1/stage1_player_actor_renderer.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")

const PADDLE := Vector2(155.0, 50.0)
const FLOOR_Y := 700.0
const VIEW := {"game_offset": Vector2(20.0, 18.0), "render_scale": 0.9}
# 피드백26-2(2026-09-16): 카드 모드/뒤집기 2키가 더해져 9키.
const EXPECTED_KEYS := ["state", "offset_y", "launch_t", "trail_samples", "smoke_puffs", "cloud_anchor", "airborne", "card_mode", "card_flip_progress"]


class FakeSkillConfig:
	extends RefCounted

	func is_skill_equipped(skill_name: String) -> bool:
		return skill_name == "nimbus_ride"


var _failures := 0
var _canvas: Node2D = null
var _renderer: Object = null
var _state: RefCounted = null
var _host: Node = null
var _msec := 1000
var _pos := Vector2(300.0, FLOOR_Y)
var _gauge := 500.0
var _config := {"paddle_width": 155.0, "paddle_height": 50.0, "player_floor_y": FLOOR_Y, "fps_scale": 1.0, "ball_active": true}
var _deps := {"skill_config": FakeSkillConfig.new()}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# ---- Leg 0: 부트 소유자 경로 ----
	LaunchFxHost.reset_static_cache_for_test()
	var build_count_start: int = LaunchFxHost.get_material_build_count_for_tests()
	_canvas = Node2D.new()
	_canvas.name = "FakeBattleCanvas"
	get_root().add_child(_canvas)
	var presentation: RefCounted = Presentation.new()
	_expect(presentation.prewarm_assets_step(), "NR-FX2-00 presentation prewarm_assets_step completes in one call")
	_expect(LaunchFxHost.is_pipeline_ready(), "NR-FX2-00 host static assets (cloud texture + 2 materials) must be ready after prewarm")
	_expect(LaunchFxHost.get_material_build_count_for_tests() == build_count_start + 2, "NR-FX2-00 prewarm builds exactly two particle materials (intake + burst)")
	presentation.prewarm_runtime_nodes(_canvas)
	_host = Presentation.find_host(_canvas)
	_expect(_host != null, "NR-FX2-00 boot prewarm must attach the launch FX host to the battle canvas")
	if _host == null:
		_finish()
		return
	var status: Dictionary = _host.get_debug_status()
	_expect(bool(status["children_built"]), "NR-FX2-00 host node graph is built at boot")
	_expect(bool(status["playfield_clip_ok"]), "NR-FX2-00 host owns a full 760x750 clip_contents Control (GRT-045)")
	_expect(bool(status["intake_parented_to_clip"]) and bool(status["burst_parented_to_clip"]), "NR-FX2-00 both emitters live under the playfield clip")
	_expect(bool(status["interpolation_off"]), "NR-FX2-00 host and emitters have physics interpolation OFF (GRT-039)")
	_expect(int(status["intake_amount"]) == 16 and int(status["burst_amount"]) == 28, "NR-FX2-00 intake amount 16 / burst amount 28")
	_expect(not _host.visible, "NR-FX2-00 host is hidden after boot")
	_expect(_host.is_inside_tree() and BattleFxRegistry.has_registered_target(_host, _canvas), "NR-FX2-00 host is registered on the canvas through the shared FX registry (GRT-062)")
	presentation.prewarm_runtime_nodes(_canvas)
	_expect(Presentation.find_host(_canvas) == _host, "NR-FX2-00 repeated boot prewarm reuses the same host (no duplicate)")
	_expect(LaunchFxHost.get_material_build_count_for_tests() == build_count_start + 2, "NR-FX2-00 repeated prewarm builds no new materials")
	var intake_material_id: int = int(status["intake_material_id"])
	var burst_material_id: int = int(status["burst_material_id"])
	_expect(intake_material_id != 0 and burst_material_id != 0 and intake_material_id != burst_material_id, "NR-FX2-00 intake and burst use distinct prewarmed materials")

	_renderer = ActorRenderer.new()
	_state = NimbusState.new()
	var keys_before: Array = _state.get_actor_draw_context().keys()

	# ---- Leg 1 + 2: 한 번의 LAUNCH 를 끝까지 ----
	_expect(_launch(), "NR-FX2-01 double tap must enter LAUNCH")
	var samples: Array[Dictionary] = []
	var restart_count_before: int = int(_host.get_debug_status()["burst_restart_count"])
	var replayed := false
	while int(_state.state) == NimbusState.Phase.LAUNCH:
		_tick_and_sync()
		if int(_state.state) != NimbusState.Phase.LAUNCH:
			break
		if not replayed and float(_state.launch_t) >= 0.35:
			# 같은 LAUNCH 의 같은 프레임 컨텍스트를 다시 밀어 넣어도 재발화 0 (시리얼 가드).
			replayed = true
			var count_at_replay: int = int(_host.get_debug_status()["burst_restart_count"])
			for repeat in range(5):
				_sync(_state.get_actor_draw_context())
			_expect(int(_host.get_debug_status()["burst_restart_count"]) == count_at_replay, "NR-FX2-02 re-syncing a fired LAUNCH frame must not restart the burst again")
		var s: Dictionary = _host.get_debug_status()
		samples.append({
			"t": float(_state.launch_t),
			"offset_y": float(_state.offset_y),
			"cloud_anchor_y": float(_state.get_actor_draw_context()["cloud_anchor"].y),
			"intake_emitting": bool(s["intake_emitting"]),
			"intake_anchor_y": float((s["intake_anchor"] as Vector2).y),
			"anchor_y": float(s["anchor_y"]),
			"burst_emitting": bool(s["burst_emitting"]),
			"burst_restart_count": int(s["burst_restart_count"]),
			"visible": _host.visible,
			"position": _host.position,
			"scale": _host.scale,
		})
		if samples.size() > 200:
			break
	_expect(samples.size() >= 40 and samples.size() <= 60, "NR-FX2-01 LAUNCH should last ~48 ticks (got %d)" % samples.size())
	var saw_intake := false
	var saw_join := false
	var saw_settle := false
	var first_burst_index := -1
	for index in range(samples.size()):
		var s: Dictionary = samples[index]
		var t: float = s["t"]
		var floor_expected: float = FLOOR_Y + PADDLE.y
		_expect(s["visible"], "NR-FX2-01 host visible during LAUNCH (t=%.3f)" % t)
		_expect((s["position"] as Vector2).is_equal_approx(VIEW["game_offset"]) and (s["scale"] as Vector2).is_equal_approx(Vector2(0.9, 0.9)), "NR-FX2-01 host follows game_offset / render_scale (t=%.3f)" % t)
		_expect(s["intake_emitting"] == (t < 0.25), "NR-FX2-01 intake emitting only while launch_t < 0.25 (t=%.3f emitting=%s)" % [t, s["intake_emitting"]])
		_expect(absf(float(s["intake_anchor_y"]) - (floor_expected - LaunchFxHost.FLOOR_LIFT_PX)) < 0.01, "NR-FX2-01 intake anchor stays floor-based (t=%.3f y=%.2f expected %.2f)" % [t, s["intake_anchor_y"], floor_expected - LaunchFxHost.FLOOR_LIFT_PX])
		if t < 0.25:
			saw_intake = true
			_expect(absf(float(s["anchor_y"]) - floor_expected) < 0.01, "NR-FX2-01 anchor is the floor before 0.25 (t=%.3f)" % t)
			if t > 0.08:
				_expect(float(s["cloud_anchor_y"]) < floor_expected - 5.0, "NR-FX2-01 the paddle has already risen while the anchor stays on the floor (t=%.3f)" % t)
		elif t < 0.5:
			saw_join = true
			_expect(float(s["anchor_y"]) <= floor_expected + 0.01 and float(s["anchor_y"]) >= float(s["cloud_anchor_y"]) - 0.01, "NR-FX2-01 anchor stays between floor and paddle bottom during 0.25~0.5 (t=%.3f)" % t)
			if t > 0.27 and t < 0.48:
				_expect(float(s["anchor_y"]) < floor_expected - 0.01 and float(s["anchor_y"]) > float(s["cloud_anchor_y"]) + 0.01, "NR-FX2-01 anchor is strictly mid-lerp inside 0.27~0.48 (t=%.3f)" % t)
		else:
			saw_settle = true
			_expect(absf(float(s["anchor_y"]) - float(s["cloud_anchor_y"])) < 0.01, "NR-FX2-01 anchor settles under the paddle from 0.5 (t=%.3f)" % t)
		if first_burst_index < 0 and int(s["burst_restart_count"]) > restart_count_before:
			first_burst_index = index
	_expect(saw_intake and saw_join and saw_settle, "NR-FX2-01 the sweep must cover intake, join and settle windows")
	_expect(first_burst_index > 0, "NR-FX2-02 the burst must fire during LAUNCH")
	if first_burst_index > 0:
		_expect(float(samples[first_burst_index]["t"]) >= 0.25 and float(samples[first_burst_index - 1]["t"]) < 0.25, "NR-FX2-02 the burst fires on the first frame launch_t crosses 0.25 (t=%.3f prev=%.3f)" % [samples[first_burst_index]["t"], samples[first_burst_index - 1]["t"]])
		_expect(bool(samples[first_burst_index]["burst_emitting"]), "NR-FX2-02 burst emitter is emitting on the firing frame")
	var final_count: int = int(samples[-1]["burst_restart_count"])
	_expect(final_count == restart_count_before + 1, "NR-FX2-02 exactly one burst restart per LAUNCH (got %d)" % (final_count - restart_count_before))
	var last_context: Dictionary = _state.get_actor_draw_context()
	_expect(int(_state.state) == NimbusState.Phase.FLY, "NR-FX2-02 LAUNCH ends in FLY")
	_sync(last_context)
	_expect(not _host.visible and not bool(_host.get_debug_status()["intake_emitting"]), "NR-FX2-01 FLY hides the host and stops intake")
	_expect(replayed, "NR-FX2-02 the replay guard check must have run inside the LAUNCH")
	_expect(int(_host.get_debug_status()["burst_restart_count"]) == restart_count_before + 1, "NR-FX2-02 the whole LAUNCH incl. its settle frames keeps the single burst")

	# ---- 두 번째 LAUNCH: 다시 1회 ----
	_state.force_land()
	_sync(_state.get_actor_draw_context())
	_msec += 400
	_expect(_launch(), "NR-FX2-02 second double tap enters LAUNCH again")
	var second_fired := false
	while int(_state.state) == NimbusState.Phase.LAUNCH:
		_tick_and_sync()
		if int(_host.get_debug_status()["burst_restart_count"]) == restart_count_before + 2:
			second_fired = true
	_expect(second_fired and int(_host.get_debug_status()["burst_restart_count"]) == restart_count_before + 2, "NR-FX2-02 a new LAUNCH bursts exactly once more")

	# ---- Leg 3: force_land 정리 ----
	_state.force_land()
	_sync(_state.get_actor_draw_context())
	_msec += 400
	_expect(_launch(), "NR-FX2-03 third LAUNCH for force_land during intake")
	while int(_state.state) == NimbusState.Phase.LAUNCH and float(_state.launch_t) < 0.12:
		_tick_and_sync()
	_expect(bool(_host.get_debug_status()["intake_emitting"]) and _host.visible, "NR-FX2-03 intake is emitting before force_land")
	_state.force_land()
	_sync(_state.get_actor_draw_context())
	var after_land: Dictionary = _host.get_debug_status()
	_expect(not _host.visible, "NR-FX2-03 force_land hides the launch FX host")
	_expect(not bool(after_land["intake_emitting"]), "NR-FX2-03 force_land stops the intake emitter")
	_expect(not bool(after_land["burst_emitting"]), "NR-FX2-03 force_land leaves the burst emitter stopped")
	_expect(not bool(after_land["burst_fired"]), "NR-FX2-03 force_land resets the burst guard")
	_msec += 400
	_expect(_launch(), "NR-FX2-03 fourth LAUNCH for force_land during the burst")
	while int(_state.state) == NimbusState.Phase.LAUNCH and float(_state.launch_t) < 0.32:
		_tick_and_sync()
	_expect(bool(_host.get_debug_status()["burst_emitting"]), "NR-FX2-03 burst is emitting before force_land")
	var count_before_land: int = int(_host.get_debug_status()["burst_restart_count"])
	_state.force_land()
	_sync(_state.get_actor_draw_context())
	after_land = _host.get_debug_status()
	_expect(not bool(after_land["burst_emitting"]) and not _host.visible, "NR-FX2-03 force_land during the burst stops the burst and hides the host")
	_msec += 400
	_expect(_launch(), "NR-FX2-03 fifth LAUNCH after force_land")
	while int(_state.state) == NimbusState.Phase.LAUNCH:
		_tick_and_sync()
	_expect(int(_host.get_debug_status()["burst_restart_count"]) == count_before_land + 1, "NR-FX2-03 the LAUNCH after force_land bursts again exactly once")
	# 레지스트리 경계 정리(득점/서브/리셋/취소가 지나는 길) 뒤 재활성.
	_state.force_land()
	_sync(_state.get_actor_draw_context())
	_msec += 400
	_expect(_launch(), "NR-FX2-03 sixth LAUNCH for registry boundary teardown")
	while float(_state.launch_t) < 0.12:
		_tick_and_sync()
	var torn: int = BattleFxRegistry.tear_down_from_canvas(_canvas, false)
	_expect(torn >= 1, "NR-FX2-03 registry boundary cleanup reaches the launch FX host (torn=%d)" % torn)
	_expect(not _host.visible and _host.process_mode == Node.PROCESS_MODE_DISABLED and not bool(_host.get_debug_status()["intake_emitting"]), "NR-FX2-03 boundary teardown hides, disables and stops the host")
	_tick_and_sync()
	_expect(_host.visible and _host.process_mode == Node.PROCESS_MODE_INHERIT, "NR-FX2-03 the next LAUNCH frame restores visibility and processing after teardown")
	while int(_state.state) == NimbusState.Phase.LAUNCH:
		_tick_and_sync()
	_state.force_land()
	_sync(_state.get_actor_draw_context())

	# ---- Leg 4: 7키 불변 ----
	var keys_after: Array = _state.get_actor_draw_context().keys()
	_expect(keys_before == EXPECTED_KEYS and keys_after == EXPECTED_KEYS, "NR-FX2-04 the actor context keeps exactly the nine keys (before=%s after=%s)" % [keys_before, keys_after])

	# ---- Leg 5 + 6: RNG 차분 · 머티리얼 고정 (도약 + 비행 100프레임) ----
	seed(20260914)
	var expected_roll: int = randi()
	seed(20260914)
	var build_count_mid: int = LaunchFxHost.get_material_build_count_for_tests()
	_msec += 400
	_expect(_launch(), "NR-FX2-05 seeded LAUNCH")
	var frames := 0
	while frames < 100:
		_tick_and_sync()
		frames += 1
		var s: Dictionary = _host.get_debug_status()
		if int(s["intake_material_id"]) != intake_material_id or int(s["burst_material_id"]) != burst_material_id:
			_expect(false, "NR-FX2-06 process material instances changed mid-flight at frame %d" % frames)
			break
	_expect(randi() == expected_roll, "NR-FX2-05 100 launch/flight frames must not advance the global RNG")
	_expect(LaunchFxHost.get_material_build_count_for_tests() == build_count_mid and build_count_mid == build_count_start + 2, "NR-FX2-06 no material is built after boot prewarm (count=%d)" % LaunchFxHost.get_material_build_count_for_tests())
	_expect(int(_state.state) == NimbusState.Phase.FLY, "NR-FX2-05 flight continues after the seeded launch")
	_state.force_land()
	_sync(_state.get_actor_draw_context())

	# ---- 렌더러 clear_transient 이 host 를 내린다 ----
	_msec += 400
	_expect(_launch(), "NR-FX2-03 LAUNCH for clear_transient_canvas_items")
	_tick_and_sync()
	_renderer.clear_transient_canvas_items()
	_expect(not _host.visible and not bool(_host.get_debug_status()["intake_emitting"]), "NR-FX2-03 renderer clear_transient_canvas_items tears the launch FX down")

	_canvas.queue_free()
	_finish()


func _launch() -> bool:
	# Each FX lifecycle case funds a fresh cast; NR8 charges 200 at takeoff.
	_gauge = 500.0
	_step({"down_pressed": true})
	_step({})
	_msec += 100
	_step({"down_pressed": true})
	return int(_state.state) == NimbusState.Phase.LAUNCH


func _step(snapshot: Dictionary) -> void:
	_msec += 16
	var result: Dictionary = _state.update_input(snapshot, _msec, _gauge, _pos, _config, _deps)
	_pos = result["player_pos"]
	_gauge = result["special_gauge"]
	_state.finalize_position(_msec, _pos)


func _tick_and_sync() -> void:
	_step({})
	_sync(_state.get_actor_draw_context())


func _sync(nimbus_context: Dictionary) -> void:
	_renderer._sync_nimbus_launch_fx(_canvas, VIEW, nimbus_context, PADDLE, Vector2.ZERO)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	push_error(message)


func _finish() -> void:
	if _failures > 0:
		print("smasher_nimbus_launch_fx_smoke: FAIL failures=%d" % _failures)
		call_deferred("quit", 1)
		return
	print("smasher_nimbus_launch_fx_smoke: ok")
	call_deferred("quit", 0)
