extends SceneTree

## 반전결(foul_whistle) 발동 연출 "먹바람 되감기" 씰 (사용자 2026-10-05 "반전결의 재시작 무효! 이거 연출이 지금 너무 허접하지않냐").
## 1) 박자표: 렌더러 박자 = 런타임 리셋·총 길이, 등급은 빨리 가라앉고 비틀림은 복원 전에 0, 복원 파동은 리셋 뒤, 낙관은 공이
##    가운데 닿을 때, "재시작!" 은 리셋 뒤에만, 끝에서 사라진다.
## 2) 되감기 길: 실점 자리에서 정확히 출발해 가운데에 정확히 닿고, 화면에서 시계 반대로 감기며 전장 밖으로 나가지 않는다.
## 3) 상태 꼬리: 리셋 소비는 한 번, 연출 꼬리는 TOTAL 까지, 라운드 경계(reset_round)는 리셋 전 발동만 지우고 꼬리는 남긴다,
##    실점 자리는 득점 deps 의 owner 공 위치에서 온다, 회차가 오른다.
## 4) 서브 보류(실제 MatchFlowController·RoundFlowState·ServeFlowController·아이템 드라이버): 발동 순간부터 리셋 박자
##    너머까지 서브가 막히고(예전 1.0~1.17초 틈 닫힘), 리셋 박자에 다시 1초 묶이며, 끝나면 발표자가 지워지고 서브된다.
##    대조: 일반 재시작 알림은 발표자가 없다.
## 5) 서브 대기 렌더러: 발표자가 있으면 일반 "재시작!" 을 그리지 않고, 없으면 그린다.
## 6) 호스트 생명주기: 동기화 → 활성·등급·세 겹 그리기, 물리 정지 → 숨김 → 재개, 끝 → 내림, 경계 tear_down → 그 회차 차단·새 회차 재활성.
## 7) 생산 부착 경로: 신화 런타임 부트 프리웜이 호스트를 만들고, 필드 효과 그리기가 레지스트리 스크린 스코프에 붙인다.
##    역방향: 프리웜이 없으면 그리기 경로는 호스트를 만들지 않는다. 레지스트리 경계 정리가 내린다. 캔버스와 함께 호스트가
##    사라지면 실제 부트 컨트롤러의 전투 진입 재확인이 새로 만든다(GRT-063).
## 8) 굽기: 텍스처 6장의 형태(붓 머리/꼬리, 낙관 안/모서리, 구름 몸), 붓 글꼴 폴백. 9) 7개 언어 글자. 10) PSO step35·예열 노드.

const Renderer := preload("res://scripts/items/foul_whistle_reversal_renderer.gd")
const FxHost := preload("res://scripts/items/foul_whistle_reversal_fx_host.gd")
const FoulWhistleState := preload("res://scripts/items/foul_whistle_state.gd")
const FoulWhistleRuntime := preload("res://scripts/items/mythic_item_foul_whistle_runtime.gd")
const MythicItemRuntime := preload("res://scripts/items/mythic_item_runtime.gd")
const MatchFlowController := preload("res://scripts/core/match_flow_controller.gd")
const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const RoundFlowState := preload("res://scripts/core/round_flow_state.gd")
const ServeFlowController := preload("res://scripts/core/serve_flow_controller.gd")
const BattleSceneItemUpdateDriver := preload("res://scripts/core/battle_scene_item_update_driver.gd")
const BattleBootResourcePrewarmController := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const BattlePsoPrewarmer := preload("res://scripts/core/battle_pso_prewarmer.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

const EXPECTED_LEG_COUNT := 10
const TICK := 1.0 / 60.0
const WIDE := 1334.0
const GRADE_SHADER_PATH := "res://shaders/playfield/foul_whistle_reversal_grade.gdshader"

var _failures: Array[String] = []
var _leg_count := 0
var _serves := 0


class FakeOwner:
	var equipment_slots: Dictionary = {}
	var passive_item_inventory: Array = []
	var passive_item_slots: Dictionary = {}
	var equipped_passive_items: Dictionary = {}
	var mythic_item_state: Dictionary = {}
	var accessory_slot_count := 2
	var foul_whistle_equipped := false
	var foul_whistle_active := false
	var foul_whistle_negate_chance_pct := 0.0
	var foul_whistle_negate_chance := 0.0
	var foul_whistle_effect_active := false
	var foul_whistle_pending_round_reset := false
	var ball_pos := Vector2(912.0, 763.0)
	var playfield_width := WIDE

	func queue_redraw() -> void:
		pass


class FakeAudio:
	var foul_whistle_count := 0

	func play_foul_whistle() -> void:
		foul_whistle_count += 1


class FakeBallDriver:
	var reset_calls := 0

	func reset_ball(_owner: Object, _registry: Object) -> void:
		reset_calls += 1


class FakeRegistry:
	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		return instances.get(key, null)


# 부트 컨트롤러의 직접 대역 모듈 게터(스레드 경계 없음).
class ModuleFixture:
	var runtime: Object = null

	func get_module(key: String) -> Object:
		return runtime if key == "mythic_item_runtime" else null


class CountingServeRenderer extends "res://scripts/hud/serve_wait_indicator_renderer.gd":
	var notice_calls := 0

	func _draw_round_restart_notice(
		_canvas: CanvasItem, _width: float, _height: float, _snapshot: Dictionary, _context: Dictionary = {}
	) -> void:
		notice_calls += 1


class ServeDrawCanvas extends Node2D:
	var renderer: Object = null
	var round_state: Object = null
	var passes := 0

	func _draw() -> void:
		if renderer == null or round_state == null:
			return
		passes += 1
		renderer.draw(self, WIDE, 750.0, {"current_stage": 1}, {"round_state": round_state})


class FieldDrawCanvas extends Node2D:
	var runtime: Object = null
	var context: Dictionary = {}
	var passes := 0

	func _draw() -> void:
		if runtime == null:
			return
		passes += 1
		runtime.draw_field_effects(self, null, Vector2.ZERO, null, null, context)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# 빛 겹은 공용 섬광 텍스처 캐시를 peek 만 한다. 그 캐시는 전투 부트(PSO step0)가 소유해 굽는다 — 여기서는 부트를 흉내 낸다.
	ImpactFlareTextureCache.prewarm()
	_verify_timeline_contract()
	_verify_rewind_path()
	_verify_state_tail_and_round_boundary()
	_verify_serve_hold_through_reset()
	await _verify_serve_wait_renderer_presenter_gate()
	await _verify_host_lifecycle()
	await _verify_production_attach_path()
	_verify_baked_textures_and_font()
	_verify_localized_texts()
	await _verify_pso_coverage_and_warm_node()
	_expect(_leg_count == EXPECTED_LEG_COUNT, "all %d legs must execute (ran %d)" % [EXPECTED_LEG_COUNT, _leg_count])
	if _failures.is_empty():
		print("foul_whistle_reversal_presentation_smoke: ok PASS=%d" % _leg_count)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# 1) 박자표.
func _verify_timeline_contract() -> void:
	_leg_count += 1
	_expect(is_equal_approx(Renderer.FRAME_RESET, FoulWhistleRuntime.RESET_FRAME), "renderer reset beat = runtime RESET_FRAME")
	_expect(is_equal_approx(Renderer.FRAME_TOTAL, FoulWhistleRuntime.TOTAL_FRAMES), "renderer total = runtime TOTAL_FRAMES")
	_expect(Renderer.grade_amount(0.0) < 0.05 and Renderer.grade_amount(Renderer.GRADE_IN_FRAMES) > 0.99, "ink grade settles within GRADE_IN_FRAMES")
	_expect(Renderer.grade_amount(Renderer.FRAME_RESET + Renderer.RESTORE_FRAMES) == 0.0, "ink grade is gone once color has flooded back")
	_expect(Renderer.swirl_amount(30.0) > 0.1, "the field is twisted while rewinding")
	_expect(Renderer.swirl_amount(Renderer.FRAME_RESET) == 0.0, "the twist unwinds before the color restore")
	_expect(Renderer.restore_progress(Renderer.FRAME_RESET) == 0.0 and Renderer.restore_progress(Renderer.FRAME_RESET + Renderer.RESTORE_FRAMES) == 1.0,
		"color restore runs from the reset beat for RESTORE_FRAMES")
	_expect(Renderer.seal_alpha(Renderer.STAMP_START - 1.0) == 0.0 and Renderer.seal_alpha(Renderer.STAMP_START + 4.0) > 0.99, "the seal stamps at STAMP_START")
	_expect(Renderer.seal_scale(Renderer.STAMP_START) > 1.4 and absf(Renderer.seal_scale(Renderer.STAMP_SETTLE) - 1.0) < 0.001, "the seal drops from above and settles")
	_expect(Renderer.STAMP_START <= Renderer.BALL_ARRIVE and Renderer.BALL_ARRIVE <= Renderer.STAMP_START + 3.0, "the seal stamps as the ball reaches the center")
	_expect(Renderer.restart_text_alpha(Renderer.FRAME_RESET - 0.5) == 0.0 and Renderer.restart_text_alpha(Renderer.FRAME_RESET + 9.0) > 0.99,
		"restart text appears only from the reset beat")
	_expect(Renderer.seal_alpha(Renderer.FRAME_TOTAL) == 0.0 and Renderer.caption_alpha(Renderer.FRAME_TOTAL) == 0.0, "everything fades out by TOTAL")
	for index in Renderer.STROKE_RADIUS.size():
		_expect(Renderer.stroke_alpha(index, 30.0) > 0.5, "stroke %d is painted while rewinding" % index)
		_expect(Renderer.stroke_alpha(index, Renderer.FRAME_RESET + 14.0) == 0.0, "stroke %d is gone soon after the restart" % index)
		_expect(float(Renderer.STROKE_SPAN[index]) < TAU * 0.7, "stroke %d stays an open brush arc, not a closed ring" % index)
		var head_a := Renderer.stroke_head_angle(index, 10.0)
		var head_b := Renderer.stroke_head_angle(index, 20.0)
		_expect(head_b < head_a, "stroke %d turns counter-clockwise on screen while rewinding" % index)
		var after_a := Renderer.stroke_head_angle(index, Renderer.FRAME_RESET + 2.0)
		var after_b := Renderer.stroke_head_angle(index, Renderer.FRAME_RESET + 8.0)
		_expect(after_b > after_a, "stroke %d unwinds clockwise after the restart" % index)


# 2) 되감기 길.
func _verify_rewind_path() -> void:
	_leg_count += 1
	for width in [760.0, WIDE]:
		var center := Vector2(width * 0.5, 375.0)
		for x_ratio in [0.0, 0.2, 0.5, 0.8, 1.0]:
			var origin := Vector2(width * x_ratio, 750.0)
			_expect(Renderer.ball_position(0.0, origin, center).distance_to(origin) < 0.01, "rewind starts exactly at the concede point (w=%d x=%.1f)" % [width, x_ratio])
			_expect(Renderer.ball_position(Renderer.BALL_ARRIVE, origin, center).distance_to(center) < 0.01, "rewind ends exactly at the center")
			var swept := 0.0
			var previous := Renderer.ball_position(Renderer.BALL_START + 2.0, origin, center) - center
			var inside := true
			for step in range(1, 61):
				var frame := lerpf(Renderer.BALL_START + 2.0, Renderer.BALL_ARRIVE - 1.0, float(step) / 60.0)
				var pos := Renderer.ball_position(frame, origin, center)
				inside = inside and pos.x >= -1.0 and pos.x <= width + 1.0 and pos.y >= 0.0 and pos.y <= 750.0
				var offset := pos - center
				if offset.length() > 2.0 and previous.length() > 2.0:
					swept += previous.angle_to(offset)
				previous = offset
			_expect(inside, "rewind stays inside the field (w=%d x=%.1f)" % [width, x_ratio])
			_expect(swept < -PI * 0.8, "rewind swirls counter-clockwise on screen (swept %.2f rad)" % swept)


# 3) 상태 꼬리·라운드 경계·실점 자리.
func _verify_state_tail_and_round_boundary() -> void:
	_leg_count += 1
	var runtime: Object = MythicItemRuntime.new()
	var owner := FakeOwner.new()
	_expect(runtime.equip_item("foul_whistle", owner, null, {"negate_chance_pct": 100.0}, false), "equip foul whistle at 100%")
	var state: Object = runtime.foul_whistle_state
	var serial_before := int(state.serial)
	_expect(runtime.try_trigger_foul_whistle("round", {"owner": owner, "audio": FakeAudio.new()}), "100% trigger")
	_expect(int(state.serial) == serial_before + 1, "each activation advances the serial")
	_expect(Vector2(state.origin).is_equal_approx(Vector2(912.0, 750.0)), "concede point = owner ball x on the goal line (%s)" % str(state.origin))
	_expect(Time.get_ticks_msec() - int(state.last_update_msec) < 1000, "activation stamps the physics freshness")
	# 리셋 전 라운드 경계는 발동을 지운다(예전 그대로).
	runtime.reset_round(null)
	_expect(not bool(state.animation_active), "a round boundary before the reset clears the activation")
	_expect(runtime.try_trigger_foul_whistle("round", {"owner": owner}), "re-trigger")
	runtime.foul_whistle_runtime.update_runtime(runtime, 70.0)
	_expect(runtime.consume_foul_whistle_reset_ready(), "reset consumed once")
	_expect(not runtime.consume_foul_whistle_reset_ready(), "reset is not consumed twice")
	# 반전결 자신의 리셋이 지나가는 라운드 경계(공 리셋 → reset_round)는 꼬리를 남긴다.
	runtime.reset_round(null)
	_expect(bool(state.animation_active) and float(state.animation_frame) >= 70.0, "the restart tail survives its own round boundary")
	runtime.foul_whistle_runtime.update_runtime(runtime, 70.0)
	_expect(not bool(state.animation_active), "the tail ends at TOTAL_FRAMES")
	_expect(not runtime.consume_foul_whistle_reset_ready(), "the tail never re-arms the reset")
	# 잘 모르는 출처(오디오 객체만)면 실점 자리를 모른다(x < 0 → 가운데 아래에서 시작).
	_expect(runtime.try_trigger_foul_whistle("round", FakeAudio.new()), "trigger with a plain audio source")
	_expect(Vector2(state.origin).x < 0.0, "unknown concede point stays unset")
	runtime.foul_whistle_runtime.clear_runtime(runtime)
	_expect(not bool(state.animation_active), "full clear still stops everything")


# 4) 서브 보류: 실제 흐름.
func _verify_serve_hold_through_reset() -> void:
	_leg_count += 1
	var runtime: Object = MythicItemRuntime.new()
	var owner := FakeOwner.new()
	_expect(runtime.equip_item("foul_whistle", owner, null, {"negate_chance_pct": 100.0}, false), "equip for hold leg")
	var round_state: Object = RoundFlowState.new()
	round_state.begin_serve(Time.get_ticks_msec())
	var score_state: Object = MatchScoreState.new()
	var flow: Object = MatchFlowController.new()
	flow.handle_score_event("boss", {
		"score_state": score_state,
		"round_state": round_state,
		"mythic_item_runtime": runtime,
		"audio": FakeAudio.new(),
		"owner": owner,
	}, {})
	_expect(int(score_state.get_snapshot().get("boss_score", -1)) == 0, "the point is voided")
	var snapshot: Dictionary = round_state.get_snapshot()
	_expect(round_state.is_waiting_for_serve() and round_state.does_player_serve(), "player rematch serve")
	_expect(str(snapshot.get("round_restart_notice_presenter", "")) == FoulWhistleRuntime.RESTART_NOTICE_PRESENTER, "foul whistle presents the restart")
	_expect(is_equal_approx(float(snapshot.get("round_restart_notice_timer", 0.0)), FoulWhistleRuntime.HOLD_UNTIL_RESET_SECONDS), "hold reaches past the reset beat")
	var serve := ServeFlowController.new()
	serve.sync_current_input_state()
	var callbacks := {"serve_ball": Callable(self, "_count_serve")}
	var deps := {"round_state": round_state}
	var context := {"current_stage": 1}
	_serves = 0
	# 예전 틈(1.0~1.17초): 1.05초까지 진행한 뒤 서브를 눌러도 나가지 않는다.
	for _tick in 63:
		serve.update(TICK, context, deps, callbacks)
	Input.action_press("ui_accept")
	serve.update(TICK, context, deps, callbacks)
	Input.action_release("ui_accept")
	serve.update(TICK, context, deps, callbacks)
	_expect(_serves == 0, "no serve inside the old 1.0~1.17 s gap")
	# 리셋 박자(아이템 드라이버 = 생산 경로): 공 리셋 + 다시 1초 보류(발표자 유지).
	var ball := FakeBallDriver.new()
	var registry := FakeRegistry.new()
	registry.instances = {"mythic_item_runtime": runtime, "round_flow_state": round_state, "battle_scene_ball_update_driver": ball}
	BattleSceneItemUpdateDriver.new().update_items(owner, registry, 70.0 / 60.0)
	_expect(ball.reset_calls == 1, "reset beat resets the ball")
	snapshot = round_state.get_snapshot()
	_expect(str(snapshot.get("round_restart_notice_presenter", "")) == FoulWhistleRuntime.RESTART_NOTICE_PRESENTER, "presenter kept through the restart beat")
	_expect(is_equal_approx(float(snapshot.get("round_restart_notice_timer", 0.0)), RoundFlowState.ROUND_RESTART_NOTICE_DURATION), "restart beat re-arms a 1 s hold")
	_expect(bool(runtime.foul_whistle_state.animation_active), "the presentation tail keeps running after the reset beat")
	for _tick in 30:
		serve.update(TICK, context, deps, callbacks)
	Input.action_press("ui_accept")
	serve.update(TICK, context, deps, callbacks)
	Input.action_release("ui_accept")
	serve.update(TICK, context, deps, callbacks)
	_expect(_serves == 0, "no serve during the restart beat hold")
	for _tick in 40:
		serve.update(TICK, context, deps, callbacks)
	_expect(str(round_state.get_snapshot().get("round_restart_notice_presenter", "x")) == "", "presenter clears when the hold ends")
	Input.action_press("ui_accept")
	serve.update(TICK, context, deps, callbacks)
	Input.action_release("ui_accept")
	_expect(_serves == 1, "the player can serve once the presentation hold ends")
	# 대조: 일반 재시작 알림은 발표자가 없다(일반 문구가 그려진다).
	var plain: Object = RoundFlowState.new()
	plain.start_round_restart_notice()
	_expect(str(plain.get_snapshot().get("round_restart_notice_presenter", "x")) == "" and plain.is_round_restart_notice_active(), "generic restart has no presenter")
	plain.hold_round_restart_notice("foul_whistle", 0.5)
	plain.reset_round_wait()
	_expect(str(plain.get_snapshot().get("round_restart_notice_presenter", "x")) == "", "round wait reset clears the presenter")


func _count_serve() -> void:
	_serves += 1


# 5) 서브 대기 렌더러 발표자 게이트.
func _verify_serve_wait_renderer_presenter_gate() -> void:
	_leg_count += 1
	var renderer := CountingServeRenderer.new()
	var round_state: Object = RoundFlowState.new()
	round_state.reset_round_wait()
	round_state.set_player_serves(true)
	round_state.hold_round_restart_notice("foul_whistle", 1.0)
	var canvas := ServeDrawCanvas.new()
	canvas.renderer = renderer
	canvas.round_state = round_state
	root.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(canvas.passes > 0, "serve canvas drew")
	_expect(renderer.notice_calls == 0, "presenter-owned restart skips the generic notice")
	round_state.start_round_restart_notice()
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(renderer.notice_calls > 0, "generic restart still draws the notice")
	canvas.queue_free()


# 6) 호스트 생명주기.
func _verify_host_lifecycle() -> void:
	_leg_count += 1
	var host: Node2D = FxHost.new()
	host.prewarm_node_pipeline()
	var host_canvas := Node2D.new()
	root.add_child(host_canvas)
	host.attach_to_canvas(host_canvas, false)
	_expect(BattleFxRegistry.is_host_on_canvas(host, host_canvas), "host attaches through the shared FX registry (screen scope)")
	var state: Object = FoulWhistleState.new()
	state.start("round", Vector2(900.0, 750.0))
	var layout := {"width": WIDE, "render_scale": 1.0, "game_offset": Vector2.ZERO, "shake_offset": Vector2.ZERO, "quality": 1.0}
	host.sync_state(state, layout)
	var status: Dictionary = host.get_debug_status()
	_expect(bool(status.active) and bool(status.visible), "sync activates the host")
	_expect(bool(status.playfield_clip_active), "overlay layers live inside a field-sized clip (GRT-045)")
	_expect(bool(status.add_layers), "glow and spark layers carry the additive material")
	_expect(bool(status.grade_uses_screen_texture) and bool(status.back_buffer_viewport), "grade reads the screen through a viewport back-buffer copy")
	state.update(24.0, Renderer.FRAME_RESET, Renderer.FRAME_TOTAL)
	await process_frame
	await process_frame
	status = host.get_debug_status()
	_expect(bool(status.grade_visible) and float(status.grade_amount) > 0.99, "ink grade is on while rewinding")
	_expect(float(status.grade_swirl) > 0.0, "grade twists the field while rewinding")
	_expect(int(status.ink_drawn) > 3 and int(status.glow_drawn) > 0 and int(status.spark_drawn) > 0, "three playfield layers draw (%s/%s/%s)" % [status.glow_drawn, status.ink_drawn, status.spark_drawn])
	# 물리 정지(모달): 갱신이 끊기면 숨기고, 다시 흐르면 이어 그린다.
	state.last_update_msec = Time.get_ticks_msec() - 1000
	await process_frame
	status = host.get_debug_status()
	_expect(bool(status.stalled) and not bool(status.visible), "a stalled physics clock hides the presentation")
	state.update(14.0, Renderer.FRAME_RESET, Renderer.FRAME_TOTAL)
	await process_frame
	await process_frame
	status = host.get_debug_status()
	_expect(not bool(status.stalled) and bool(status.visible), "the presentation resumes with the physics clock")
	_expect(int(status.seal_drawn) > 0, "the seal draws once stamped (frame %.1f)" % float(status.frame))
	_expect(str(Dictionary(status.texts).get("void", "")) != "", "texts resolved on activation")
	state.update(36.0, Renderer.FRAME_RESET, Renderer.FRAME_TOTAL)
	_expect(state.consume_reset_ready(), "reset consumed in the lifecycle leg")
	await process_frame
	await process_frame
	status = host.get_debug_status()
	_expect(float(status.grade_restore_radius_px) > 0.0, "color restore wave runs after the reset beat")
	state.update(80.0, Renderer.FRAME_RESET, Renderer.FRAME_TOTAL)
	await process_frame
	status = host.get_debug_status()
	_expect(not bool(status.active) and not bool(status.visible), "host retires when the presentation ends")
	# 경계 tear_down: 그 회차는 다시 붙지 않고, 새 회차는 붙는다.
	state.start("round", Vector2(400.0, 750.0))
	host.sync_state(state, layout)
	_expect(bool(host.get_debug_status().active), "a new activation re-activates the host")
	host.tear_down(false)
	host.sync_state(state, layout)
	_expect(not bool(host.get_debug_status().active), "the torn-down serial cannot resurrect after a serve boundary")
	state.start("round", Vector2(400.0, 750.0))
	host.sync_state(state, layout)
	_expect(bool(host.get_debug_status().active), "the next activation is not suppressed")
	host_canvas.queue_free()
	await process_frame


# 7) 생산 부착 경로(부트 프리웜 → 필드 효과 그리기 → 캔버스 부착 → 레지스트리 경계 정리).
func _verify_production_attach_path() -> void:
	_leg_count += 1
	var bare: Object = MythicItemRuntime.new()
	var bare_owner := FakeOwner.new()
	_expect(bare.equip_item("foul_whistle", bare_owner, null, {"negate_chance_pct": 100.0}, false), "equip without prewarm")
	_expect(bare.try_trigger_foul_whistle("round", {"owner": bare_owner}), "trigger without prewarm")
	var bare_canvas := FieldDrawCanvas.new()
	bare_canvas.runtime = bare
	bare_canvas.context = {"width": WIDE, "game_offset": Vector2.ZERO, "render_scale": 1.0}
	root.add_child(bare_canvas)
	bare_canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(
		bare.field_effect_renderer.get_foul_whistle_fx_host() == null and BattleFxRegistry.find_host(bare_canvas, FxHost.HOST_NAME) == null,
		"the draw path never allocates the host without the boot prewarm (GRT-063)"
	)
	bare_canvas.queue_free()
	var runtime: Object = MythicItemRuntime.new()
	var modules := ModuleFixture.new()
	modules.runtime = runtime
	var boot := BattleBootResourcePrewarmController.new()
	_expect(boot.prewarm_mythic_item_runtime_resources(Callable(modules, "get_module")), "boot mythic prewarm step completes")
	var status: Dictionary = runtime.field_effect_renderer.get_foul_whistle_pipeline_status()
	_expect(bool(status.assets_ready) and bool(status.host_prewarmed) and not bool(status.host_attached), "boot prewarm builds the host before any canvas")
	var owner := FakeOwner.new()
	_expect(runtime.equip_item("foul_whistle", owner, null, {"negate_chance_pct": 100.0}, false), "equip for attach leg")
	_expect(runtime.try_trigger_foul_whistle("round", {"owner": owner}), "trigger for attach leg")
	runtime.foul_whistle_runtime.update_runtime(runtime, 20.0)
	var canvas := FieldDrawCanvas.new()
	canvas.runtime = runtime
	canvas.context = {"width": WIDE, "game_offset": Vector2(30.0, 12.0), "render_scale": 0.8}
	root.add_child(canvas)
	for _frame in 4:
		canvas.queue_redraw()
		await process_frame
	var host: Node = runtime.field_effect_renderer.get_foul_whistle_fx_host()
	_expect(host != null and BattleFxRegistry.is_host_on_canvas(host, canvas) and host.is_inside_tree(), "first draw attaches the prewarmed host to the battle canvas scope")
	_expect(host != null and BattleFxRegistry.has_registered_target(host, canvas), "attached host is registered for boundary cleanup (GRT-062)")
	if host != null:
		var host_status: Dictionary = host.get_debug_status()
		_expect(bool(host_status.active) and bool(host_status.visible), "draw-path sync activates the attached host")
		_expect(Vector2(host_status.overlay_position).is_equal_approx(Vector2(30.0, 12.0)) and is_equal_approx(float(host_status.overlay_scale), 0.8),
			"overlay follows the playfield layout (%s x%.2f)" % [str(host_status.overlay_position), float(host_status.overlay_scale)])
		BattleFxRegistry.tear_down_from_canvas(canvas, false)
		canvas.queue_redraw()
		await process_frame
		await process_frame
		_expect(not bool(host.get_debug_status().active), "registry boundary cleanup retires the presentation and it stays down")
	# 전투 캔버스가 사라지면 호스트도 함께 사라진다 → 다음 전투 진입의 부트 확인이 새 호스트를 만든다.
	var first_host_id := host.get_instance_id() if host != null else 0
	canvas.queue_free()
	await process_frame
	await process_frame
	_expect(not bool(runtime.field_effect_renderer.get_foul_whistle_pipeline_status().host_prewarmed), "the host leaves with its battle canvas")
	_expect(boot.prewarm_mythic_item_runtime_resources(Callable(modules, "get_module")), "battle-entry revalidation step completes")
	var rebuilt: Node = runtime.field_effect_renderer.get_foul_whistle_fx_host()
	_expect(rebuilt != null and rebuilt.get_instance_id() != first_host_id, "battle entry rebuilds a missing host through the boot owner")
	var next_canvas := FieldDrawCanvas.new()
	next_canvas.runtime = runtime
	next_canvas.context = {"width": WIDE, "game_offset": Vector2.ZERO, "render_scale": 1.0}
	root.add_child(next_canvas)
	runtime.foul_whistle_runtime.clear_runtime(runtime)
	_expect(runtime.try_trigger_foul_whistle("round", {"owner": owner}), "trigger in the next battle")
	for _frame in 4:
		next_canvas.queue_redraw()
		await process_frame
	_expect(rebuilt != null and BattleFxRegistry.is_host_on_canvas(rebuilt, next_canvas) and bool(rebuilt.get_debug_status().active),
		"the rebuilt host presents in the next battle")
	next_canvas.queue_free()
	await process_frame


# 8) 굽기·글꼴.
func _verify_baked_textures_and_font() -> void:
	_leg_count += 1
	Renderer.prewarm_textures()
	_expect(Renderer.is_prewarmed(), "all textures and the brush font are ready")
	var sizes := {"brush": Vector2i(Renderer.BRUSH_W, Renderer.BRUSH_H), "band": Vector2i(Renderer.BAND_W, Renderer.BAND_H),
		"cloud": Vector2i(Renderer.CLOUD_SIZE, Renderer.CLOUD_SIZE), "drop": Vector2i(Renderer.DROP_SIZE, Renderer.DROP_SIZE),
		"seal": Vector2i(Renderer.SEAL_W, Renderer.SEAL_H), "arrow": Vector2i(Renderer.ARROW_SIZE, Renderer.ARROW_SIZE)}
	for key: String in sizes:
		var texture := Renderer.get_texture(key)
		_expect(texture != null and Vector2i(texture.get_size()) == Vector2i(sizes[key]), "%s texture size" % key)
	print("FOUL-SMOKE bake_usec=%d" % Renderer.get_last_bake_usec())
	_print_bake_breakdown()
	# 형태는 굽기 함수가 채운 알파로 직접 본다(헤드리스 텍스처 읽기에 기대지 않는다).
	var brush := Renderer._blank(Renderer.BRUSH_W, Renderer.BRUSH_H)
	Renderer._fill_brush(brush, Renderer.BRUSH_W, Renderer.BRUSH_H)
	var head := _mean_alpha(brush, Renderer.BRUSH_W, Rect2i(int(Renderer.BRUSH_W * 0.70), 0, int(Renderer.BRUSH_W * 0.15), Renderer.BRUSH_H))
	var tail := _mean_alpha(brush, Renderer.BRUSH_W, Rect2i(0, 0, int(Renderer.BRUSH_W * 0.15), Renderer.BRUSH_H))
	var core := _alpha_at(brush, Renderer.BRUSH_W, int(Renderer.BRUSH_W * 0.75), Renderer.BRUSH_H >> 1)
	var edge := _alpha_at(brush, Renderer.BRUSH_W, int(Renderer.BRUSH_W * 0.75), 0)
	_expect(head > tail * 2.0, "brush head carries more ink than the dry tail (%.2f vs %.2f)" % [head, tail])
	_expect(core > 0.6 and edge < 0.05, "brush body is solid inside and transparent at the paper edge")
	var seal := Renderer._blank(Renderer.SEAL_W, Renderer.SEAL_H)
	Renderer._fill_seal(seal, Renderer.SEAL_W, Renderer.SEAL_H)
	_expect(_mean_alpha(seal, Renderer.SEAL_W, Rect2i(Renderer.SEAL_W / 3, Renderer.SEAL_H / 3, Renderer.SEAL_W / 3, Renderer.SEAL_H / 3)) > 0.8, "seal center is solidly inked")
	_expect(_alpha_at(seal, Renderer.SEAL_W, 1, 1) < 0.02, "seal corner is paper")
	var cloud := Renderer._blank(Renderer.CLOUD_SIZE, Renderer.CLOUD_SIZE)
	Renderer._fill_cloud(cloud, Renderer.CLOUD_SIZE, Renderer.CLOUD_SIZE)
	_expect(_mean_alpha(cloud, Renderer.CLOUD_SIZE, Rect2i(Renderer.CLOUD_SIZE / 4, Renderer.CLOUD_SIZE / 4, Renderer.CLOUD_SIZE / 2, Renderer.CLOUD_SIZE / 2)) > 0.35,
		"cloud scroll has a body, not just a thin spiral line")
	var font := Renderer.peek_brush_font()
	_expect(font != null and font.fallbacks.has(ThemeDB.fallback_font), "brush font keeps the CJK fallback chain")


# 굽기 비용 내역(부트 한 번이라 부트 단계 하나가 멈추는 길이다).
func _print_bake_breakdown() -> void:
	var parts := []
	for spec in [["brush", Renderer.BRUSH_W, Renderer.BRUSH_H], ["band", Renderer.BAND_W, Renderer.BAND_H],
			["cloud", Renderer.CLOUD_SIZE, Renderer.CLOUD_SIZE], ["drop", Renderer.DROP_SIZE, Renderer.DROP_SIZE],
			["seal", Renderer.SEAL_W, Renderer.SEAL_H], ["arrow", Renderer.ARROW_SIZE, Renderer.ARROW_SIZE]]:
		var started := Time.get_ticks_usec()
		var data := Renderer._blank(int(spec[1]), int(spec[2]))
		match str(spec[0]):
			"brush": Renderer._fill_brush(data, int(spec[1]), int(spec[2]))
			"band": Renderer._fill_band(data, int(spec[1]), int(spec[2]))
			"cloud": Renderer._fill_cloud(data, int(spec[1]), int(spec[2]))
			"drop": Renderer._fill_drop(data, int(spec[1]), int(spec[2]))
			"seal": Renderer._fill_seal(data, int(spec[1]), int(spec[2]))
			"arrow": Renderer._fill_arrow(data, int(spec[1]), int(spec[2]))
		parts.append("%s=%d" % [str(spec[0]), Time.get_ticks_usec() - started])
	print("FOUL-SMOKE bake_breakdown_usec " + " ".join(parts))


func _mean_alpha(data: PackedByteArray, width: int, box: Rect2i) -> float:
	var total := 0.0
	var count := 0
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			total += float(data[(y * width + x) * 4 + 3]) / 255.0
			count += 1
	return total / float(maxi(1, count))


func _alpha_at(data: PackedByteArray, width: int, x: int, y: int) -> float:
	return float(data[(y * width + x) * 4 + 3]) / 255.0


# 9) 7개 언어 글자(저장하지 않는 테스트 로캘).
func _verify_localized_texts() -> void:
	_leg_count += 1
	var hangul := RegEx.new()
	hangul.compile("[\\x{AC00}-\\x{D7A3}]")
	for language in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(language)
		var texts: Dictionary = Renderer.resolve_texts()
		for key in ["void", "caption", "restart"]:
			var text := str(texts.get(key, ""))
			_expect(text != "", "%s %s text resolves" % [language, key])
			if language != LanguageSettings.LANGUAGE_KOREAN:
				_expect(hangul.search(text) == null, "%s %s text is localized (%s)" % [language, key, text])
		if language == LanguageSettings.LANGUAGE_KOREAN:
			_expect(str(texts.caption) == "반전결" and str(texts["void"]) == "무효!" and str(texts.restart) == "재시작!", "Korean texts")
	LanguageSettings.set_test_locale_override("")


# 10) PSO step35 커버리지와 예열 노드.
func _verify_pso_coverage_and_warm_node() -> void:
	_leg_count += 1
	_expect(str(BattlePsoPrewarmer.SHADER_PSO_COVERAGE.get(GRADE_SHADER_PATH, "")) == "battle_pso.step35", "grade shader declares its PSO owner step")
	var source := FileAccess.get_file_as_string("res://scripts/core/battle_pso_prewarmer.gd")
	var dispatch := SourceContractFunctionBody.extract(source, "func _prewarm_draw_step")
	_expect(dispatch.contains("_prewarm_foul_whistle_reversal_shader_state"), "step dispatch warms the foul whistle presentation")
	var warm: Node2D = FxHost.new()
	warm.begin_pso_warm()
	var warm_canvas := Node2D.new()
	root.add_child(warm_canvas)
	warm.attach_to_canvas(warm_canvas, true)
	await process_frame
	await process_frame
	var drawn := 0
	if is_instance_valid(warm):
		var status: Dictionary = warm.get_debug_status()
		drawn = int(status.ink_drawn) + int(status.seal_drawn)
	_expect(drawn > 0, "warm node draws the real layers")
	for _frame in FxHost.PSO_WARM_FRAMES + 3:
		await process_frame
	_expect(not is_instance_valid(warm), "warm node retires itself after PSO_WARM_FRAMES")
	warm_canvas.queue_free()
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
