extends SceneTree

# 탑 분노 전투 시작 변신(사용자 2026-10-07 "공생성애니메이션 후 보스가 나타나고 처음부터 분노보스가 아니라 처음에는
# 일반보스였다가 몸을 부들부들거리다가 어둠의 기운이 팍 하고 터지면서 분노 보스가 되는거지") 씰.
# 1) round_flow_state 계약: 인트로 무장 -> 핸드오프 때 변신 보류(서브 막기) -> 진행도 -> 보류가 끝나면 해제. 한 번만
#    시작하고 서브·리셋·다른 발표자가 지운다. 분노가 아니면 무장도 변신도 없다.
# 2) 실제 공 생성 인트로(begin/update/finish)가 무장과 시작을 부르고, 실제 서브 흐름 컨트롤러가 변신 동안 서브를 막았다가
#    끝난 뒤 평소 자동 서브 대기(3초)를 처음부터 센다.
# 3) 그리기: 무장·평상 대기·떨림 동안 분노 모습이 꺼지고, 떨림은 검보라 물듦·덧칠과 그리기 위치 떨림, 터지는 프레임부터
#    분노 모습과 폭발 연출. 평상 전투·숨김·스냅샷은 그리지 않고 같은 진행도면 같은 쿼드다.
# 4) 실제 장면·액터 그리기 컨텍스트가 무장·진행도를 싣고, 액터 컨텍스트가 보스 그리기 위치에 떨림을 더한다.
# 5) 효과 경로: 실제 효과 갱신 컨트롤러가 서브 대기 문맥에서도 떨림 시작·폭발 소리와 흔들림을 한 번씩 낸다(따라잡기 틱에도).
# 6) 보스 AI: 실제 AI 컨텍스트 빌더가 변신 여부를 싣고, 실제 보스 AI 가 변신 동안 제자리에 선다.

const RoundFlowState := preload("res://scripts/core/round_flow_state.gd")
const ServeFlowController := preload("res://scripts/core/serve_flow_controller.gd")
const StageBallSpawnIntro := preload("res://scripts/core/stage_ball_spawn_intro.gd")
const BossEnragedVisual := preload("res://scripts/status/boss_enraged_visual.gd")
const Transformation := preload("res://scripts/status/boss_enraged_transformation_visual.gd")
const Cues := preload("res://scripts/status/boss_enraged_transformation_cues.gd")
const ElectricStunVisual := preload("res://scripts/status/boss_electric_stun_visual.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const BattleDrawPlayfieldSceneContext := preload("res://scripts/core/battle_draw_playfield_scene_context.gd")
const BattleDrawActorContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const EffectsController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const BossAiContextBuilder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const BossAiState := preload("res://scripts/ai/boss_ai_state.gd")

const BOSS_POS := Vector2(330.0, 25.0)
const BOSS_PADDLE := Vector2(100.0, 40.0)
const BOSS_HITBOX := 40.0
const FRAME := 1.0 / 60.0
const EXPECTED_LEGS := 6

var _failures: Array[String] = []
var _legs := 0
var _serve_calls := 0


class FakeCanvas:
	extends RefCounted

	var quads := 0
	var points: Array = []

	func draw_primitive(p: PackedVector2Array, _c: PackedColorArray, _u: PackedVector2Array, _t: Texture2D) -> void:
		quads += 1
		points.append(p.duplicate())


class FakeRegistry:
	extends RefCounted

	var round_state: Object = null

	func _init(state: Object) -> void:
		round_state = state

	func get_instance(key: String) -> Object:
		return round_state if key == "round_flow_state" else null

	func get_cached_instance(key: String) -> Object:
		return round_state if key == "round_flow_state" else null


class DictOwner:
	extends RefCounted

	var data: Dictionary = {}

	func _init(initial: Dictionary) -> void:
		data = initial.duplicate(true)

	func _get(property: StringName) -> Variant:
		return data.get(str(property), null)


class IntroOwner:
	extends RefCounted

	var current_stage := 3
	var enraged_boss_active := false
	var playfield_width := 760.0
	var player_pos := Vector2(300.0, 680.0)
	var boss_pos := Vector2(330.0, 25.0)
	var player_paddle_width := 155.0
	var ball_pos := Vector2.ZERO
	var ball_pos_prev := Vector2.ZERO
	var ball_interp_reset_requested := false
	var ball_vel := Vector2.ZERO
	var ball_active := false


class FakeFeedback:
	extends RefCounted

	var fixed_offset := Vector2.ZERO
	var shakes: Array = []

	func update(_delta: float, _dash_token_max: int) -> void:
		fixed_offset = Vector2.ZERO

	func push_fixed_shake_offset(offset: Vector2) -> void:
		fixed_offset += offset

	func max_decaying_screen_shake(duration_sec: float, peak_x_px: float, peak_y_px: float) -> void:
		shakes.append([duration_sec, peak_x_px, peak_y_px])


class FakeAudio:
	extends RefCounted

	var calls: Array = []

	func update(_delta: float) -> void:
		pass

	func play_boss_enraged_transformation_charge() -> void:
		calls.append("charge")

	func play_boss_enraged_transformation_burst() -> void:
		calls.append("burst")


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	Pieces.prewarm()
	_verify_round_flow_contract()
	_verify_intro_and_serve_production_path()
	_verify_visual_gating()
	_verify_draw_contexts()
	_verify_effects_cues()
	_verify_ai_freeze()
	_expect(_legs == EXPECTED_LEGS, "Every leg must run to its end (%d of %d legs finished)" % [_legs, EXPECTED_LEGS])
	if _failures.is_empty():
		print("boss_enraged_transformation_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_round_flow_contract() -> void:
	var state: Object = RoundFlowState.new()
	state.reset_game()
	state.arm_enraged_transformation(false)
	_expect(not state.is_enraged_transformation_armed(), "A calm battle must not arm the transformation")
	_expect(not state.begin_enraged_transformation(), "A calm battle must not start the transformation")
	_expect(not state.is_round_restart_notice_active(), "A calm battle must not hold the serve")

	state.arm_enraged_transformation(true)
	_expect(state.is_enraged_transformation_armed(), "The intro should arm an enraged battle")
	_expect(is_equal_approx(state.get_enraged_transformation_progress(), -1.0), "Progress must stay -1 while only armed")
	state.prepare_serve_after_intro()
	_expect(state.begin_enraged_transformation(), "The intro handoff should start the armed transformation")
	_expect(not state.is_enraged_transformation_armed(), "Starting the transformation clears the arm")
	_expect(state.is_enraged_transformation_active(), "The transformation should hold the serve once started")
	_expect(state.get_round_restart_notice_presenter() == RoundFlowState.ENRAGED_TRANSFORMATION_PRESENTER, "The hold should name the transformation presenter (not the plain restart notice)")
	_expect(is_equal_approx(state.get_enraged_transformation_progress(), 0.0), "Progress should start at 0")
	_expect(state.is_waiting_for_serve(), "The transformation holds inside the ordinary serve wait")
	_expect(not state.begin_enraged_transformation(), "The transformation starts only once")

	var frames := 0
	var last := -1.0
	var monotonic := true
	while state.is_enraged_transformation_active() and frames < 1000:
		state.update_round_restart_notice(FRAME)
		frames += 1
		if state.is_enraged_transformation_active():
			var progress: float = state.get_enraged_transformation_progress()
			if progress <= last:
				monotonic = false
			last = progress
	var expected_frames := int(ceil(RoundFlowState.ENRAGED_TRANSFORMATION_DURATION * 60.0))
	_expect(absi(frames - expected_frames) <= 1, "The transformation should hold %.2fs (%d frames, expected %d)" % [RoundFlowState.ENRAGED_TRANSFORMATION_DURATION, frames, expected_frames])
	_expect(monotonic and last > 0.98, "Progress should rise every frame to the end (last %.3f)" % last)
	_expect(not state.is_round_restart_notice_active() and state.get_round_restart_notice_presenter() == "", "The hold should release with the presenter cleared")
	_expect(is_equal_approx(state.get_enraged_transformation_progress(), -1.0), "Progress returns to -1 after the transformation")

	state.arm_enraged_transformation(true)
	state.reset_game()
	_expect(not state.is_enraged_transformation_armed(), "A game reset clears the arm")
	state.arm_enraged_transformation(true)
	state.begin_serve(0)
	_expect(not state.is_enraged_transformation_armed(), "The first serve clears a stale arm")
	state.arm_enraged_transformation(true)
	state.begin_enraged_transformation()
	state.reset_round_wait()
	_expect(not state.is_enraged_transformation_active(), "A round reset cancels the transformation hold")
	state.arm_enraged_transformation(true)
	state.begin_enraged_transformation()
	state.hold_round_restart_notice("foul_whistle", 1.0)
	_expect(not state.is_enraged_transformation_active() and is_equal_approx(state.get_enraged_transformation_progress(), -1.0), "Another presenter's hold ends the transformation")
	_legs += 1


func _verify_intro_and_serve_production_path() -> void:
	for enraged: bool in [true, false]:
		var state: Object = RoundFlowState.new()
		state.reset_game()
		var registry := FakeRegistry.new(state)
		var owner := IntroOwner.new()
		owner.enraged_boss_active = enraged
		var intro: Object = StageBallSpawnIntro.new()
		_expect(intro.begin(owner, registry), "The ball-spawn intro should begin (enraged=%s)" % str(enraged))
		_expect(state.is_enraged_transformation_armed() == enraged, "The intro begin should arm only an enraged battle (enraged=%s)" % str(enraged))
		_expect(not state.is_waiting_for_serve(), "The intro pauses the serve (enraged=%s)" % str(enraged))
		var guard := 0
		while not bool(intro.serve_handoff_done) and guard < 600:
			intro.update(FRAME, owner, registry)
			guard += 1
		_expect(bool(intro.serve_handoff_done) and state.is_waiting_for_serve(), "The intro should hand the serve back (enraged=%s)" % str(enraged))
		_expect(state.is_enraged_transformation_active() == enraged, "The handoff should start the transformation only in an enraged battle (enraged=%s)" % str(enraged))
		_expect(not state.is_enraged_transformation_armed(), "The handoff consumes the arm (enraged=%s)" % str(enraged))
		guard = 0
		while intro.is_overlay_active() and guard < 600:
			intro.update(FRAME, owner, registry)
			guard += 1
		_expect(not intro.is_overlay_active(), "The intro overlay should finish (enraged=%s)" % str(enraged))
		_expect(state.is_enraged_transformation_active() == enraged, "The intro outro/finish must not cancel the transformation (enraged=%s)" % str(enraged))

		var serve_flow: Object = ServeFlowController.new()
		_serve_calls = 0
		var hold_frames := 0
		var serve_frame := -1
		for frame in range(60 * 12):
			if state.is_enraged_transformation_active():
				hold_frames += 1
			serve_flow.update(FRAME, {"current_stage": 3}, {"round_state": state}, {"serve_ball": Callable(self, "_on_serve")})
			if _serve_calls > 0:
				serve_frame = frame + 1
				break
		var expected_hold := int(ceil(RoundFlowState.ENRAGED_TRANSFORMATION_DURATION * 60.0)) if enraged else 0
		var auto_frames := int(ServeFlowController.PLAYER_AUTO_SERVE_DELAY * 60.0)
		_expect(absi(hold_frames - expected_hold) <= 1, "The serve flow should count the transformation hold (%d frames, expected %d, enraged=%s)" % [hold_frames, expected_hold, str(enraged)])
		_expect(serve_frame >= hold_frames + auto_frames - 2 and serve_frame <= hold_frames + auto_frames + 2, "The auto serve should wait the full %.1fs after the hold (served at frame %d, hold %d, enraged=%s)" % [ServeFlowController.PLAYER_AUTO_SERVE_DELAY, serve_frame, hold_frames, str(enraged)])

	# 핸드오프 없이 끝나는 인트로(대체 경로)도 무장해 둔 변신을 시작한다.
	var skip_state: Object = RoundFlowState.new()
	skip_state.reset_game()
	var skip_registry := FakeRegistry.new(skip_state)
	var skip_owner := IntroOwner.new()
	skip_owner.enraged_boss_active = true
	var skip_intro: Object = StageBallSpawnIntro.new()
	_expect(skip_intro.begin(skip_owner, skip_registry) and skip_state.is_enraged_transformation_armed(), "The skipped-intro case should arm first")
	skip_intro._finish(skip_owner, skip_registry)
	_expect(skip_state.is_enraged_transformation_active() and skip_state.is_waiting_for_serve(), "An intro that finishes without the handoff still starts the armed transformation")

	# 서브 안내: 변신 동안에는 그리지 않는다(렌더러 계약 줄).
	var serve_hud_source := FileAccess.get_file_as_string("res://scripts/hud/serve_wait_indicator_renderer.gd")
	_expect(serve_hud_source.contains("if bool(round_state.is_enraged_transformation_active() if round_state.has_method(\"is_enraged_transformation_active\") else false):\n\t\treturn\n\tvar player_serves: bool = round_state.does_player_serve()"), "The serve prompt must hide while the transformation holds the serve")

	var boss_state: Object = RoundFlowState.new()
	boss_state.reset_game()
	boss_state.set_player_serves(false)
	boss_state.arm_enraged_transformation(true)
	boss_state.prepare_serve_after_intro()
	boss_state.begin_enraged_transformation()
	var boss_serve_flow: Object = ServeFlowController.new()
	_serve_calls = 0
	var boss_hold_frames := 0
	while boss_state.is_enraged_transformation_active() and boss_hold_frames < 600:
		boss_serve_flow.update(FRAME, {"current_stage": 3}, {"round_state": boss_state}, {"serve_ball": Callable(self, "_on_serve")})
		boss_hold_frames += 1
	_expect(boss_hold_frames > 100 and _serve_calls == 0, "The boss must not serve during the transformation (%d serves in %d frames)" % [_serve_calls, boss_hold_frames])
	_legs += 1


func _on_serve() -> void:
	_serve_calls += 1


func _verify_visual_gating() -> void:
	_expect(BossEnragedVisual.is_active({"enraged_boss_active": true}), "Without transformation keys an enraged battle keeps the enraged look")

	var armed := _context(true, {"boss_enraged_transformation_armed": true})
	_expect(not BossEnragedVisual.is_active(armed), "The armed intro must draw the calm boss look")
	_expect(BossEnragedVisual.body_modulate(armed, 1.0) == Color.WHITE and BossEnragedVisual.glow_modulate(armed, 1.0).a == 0.0, "The armed intro keeps the calm body colour")
	var armed_canvas := FakeCanvas.new()
	BossEnragedVisual.draw_aura(armed_canvas, armed, BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO, {"time_sec": 3.0})
	_expect(armed_canvas.quads == 0, "The armed intro draws neither the aura nor the transformation (%d quads)" % armed_canvas.quads)

	var calm_hold := _context(true, {"boss_enraged_transformation_progress": 0.08})
	_expect(not BossEnragedVisual.is_active(calm_hold), "The opening calm hold keeps the calm look")
	_expect(BossEnragedVisual.body_modulate(calm_hold, 1.0) == Color.WHITE and BossEnragedVisual.glow_modulate(calm_hold, 1.0).a == 0.0, "The calm hold has no charge tint yet")
	_expect(Transformation.tremble_offset(0.08) == Vector2.ZERO, "The calm hold does not tremble")
	var calm_canvas := FakeCanvas.new()
	BossEnragedVisual.draw_aura(calm_canvas, calm_hold, BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO, {"time_sec": 3.0})
	_expect(calm_canvas.quads == 0 and Transformation.debug_last_phase == "calm", "The calm hold draws nothing (%d quads, phase %s)" % [calm_canvas.quads, Transformation.debug_last_phase])

	var charge := _context(true, {"boss_enraged_transformation_progress": 0.55})
	_expect(not BossEnragedVisual.is_active(charge), "The tremble still shows the calm look (enraged only after the burst)")
	var tint: Color = BossEnragedVisual.body_modulate(charge, 1.0)
	_expect(tint.r < 0.9 and tint.g < tint.r and tint.b > tint.r, "The tremble should darken the body toward violet (%s)" % str(tint))
	var shared: Color = ElectricStunVisual.body_modulate(charge)
	_expect(shared.is_equal_approx(tint), "The shared boss body modulate should carry the charge tint (%s vs %s)" % [str(shared), str(tint)])
	var glow: Color = BossEnragedVisual.glow_modulate(charge, 1.0)
	_expect(glow.a > 0.1 and glow.b > glow.r and glow.r > glow.g, "The tremble should seep a violet glow into the body (%s)" % str(glow))
	var charge_canvas := FakeCanvas.new()
	var charge_aura := BossEnragedVisual.draw_aura(charge_canvas, charge, BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO, {"time_sec": 3.0})
	_expect(charge_aura == 0 and BossEnragedVisual.debug_last_quad_count == 0, "The enraged aura waits for the burst (%d aura quads)" % charge_aura)
	_expect(Transformation.debug_last_phase == "charge" and Transformation.debug_last_quad_count >= 20, "The tremble should draw gathering dark energy (%d quads, phase %s)" % [Transformation.debug_last_quad_count, Transformation.debug_last_phase])
	_expect(charge_canvas.quads == Transformation.debug_last_quad_count, "Every charge quad reaches the canvas (%d vs %d)" % [charge_canvas.quads, Transformation.debug_last_quad_count])

	var early := _max_tremble(0.19, 0.30)
	var late := _max_tremble(0.52, 0.64)
	_expect(early > 0.2 and late > early * 2.5 and late <= Transformation.TREMBLE_MAX_PX + 0.01, "The tremble should grow toward the burst (early %.2fpx, late %.2fpx)" % [early, late])
	_expect(Transformation.tremble_offset(Transformation.BURST_AT + 0.01) == Vector2.ZERO, "The tremble stops at the burst")

	var burst := _context(true, {"boss_enraged_transformation_progress": Transformation.BURST_AT + 0.004})
	_expect(BossEnragedVisual.is_active(burst), "The burst frame switches to the enraged look")
	_expect(BossEnragedVisual.body_modulate(burst, 1.0).r > 1.2, "The burst frame takes the enraged flush")
	var burst_canvas := FakeCanvas.new()
	var burst_aura := BossEnragedVisual.draw_aura(burst_canvas, burst, BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO, {"time_sec": 3.0})
	_expect(burst_aura > 0, "The enraged aura starts at the burst")
	_expect(Transformation.debug_last_phase == "burst" and Transformation.debug_last_quad_count >= 40, "The burst should draw the dark explosion (%d quads)" % Transformation.debug_last_quad_count)
	_expect(burst_canvas.quads == burst_aura + Transformation.debug_last_quad_count, "Aura and burst quads both reach the canvas")

	var done := _context(true, {"boss_enraged_transformation_progress": -1.0})
	_expect(BossEnragedVisual.is_active(done), "After the transformation the boss stays enraged")
	_expect(Transformation.draw(FakeCanvas.new(), done, BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO) == 0, "No transformation draw after it ends")

	for progress: float in [0.08, 0.55, 0.7]:
		var calm := _context(false, {"boss_enraged_transformation_progress": progress, "boss_enraged_transformation_armed": true})
		_expect(not BossEnragedVisual.is_active(calm), "A calm battle never looks enraged (p=%.2f)" % progress)
		_expect(BossEnragedVisual.body_modulate(calm, 1.0) == Color.WHITE and BossEnragedVisual.glow_modulate(calm, 1.0).a == 0.0, "A calm battle never takes the charge tint (p=%.2f)" % progress)
		_expect(Transformation.draw(FakeCanvas.new(), calm, BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO) == 0, "A calm battle never draws the transformation (p=%.2f)" % progress)
	for hidden_key: String in ["boss_soul_snapshot", "boss_soul_ascension_hidden"]:
		var hidden := _context(true, {"boss_enraged_transformation_progress": 0.55, hidden_key: true})
		_expect(Transformation.draw(FakeCanvas.new(), hidden, BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO) == 0, "%s hides the transformation" % hidden_key)
		_expect(BossEnragedVisual.body_modulate(hidden, 1.0) == Color.WHITE, "%s keeps the body colour" % hidden_key)

	var first := FakeCanvas.new()
	var second := FakeCanvas.new()
	var later := FakeCanvas.new()
	Transformation.draw(first, charge, BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO)
	Transformation.draw(second, charge, BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO)
	Transformation.draw(later, _context(true, {"boss_enraged_transformation_progress": 0.58}), BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO)
	_expect(first.points == second.points, "The same progress must give the same transformation quads (no hidden state or RNG)")
	_expect(first.points != later.points, "The transformation must move as progress advances")
	_legs += 1


func _verify_draw_contexts() -> void:
	var state: Object = RoundFlowState.new()
	state.reset_game()
	state.arm_enraged_transformation(true)
	var registry := FakeRegistry.new(state)
	var owner := DictOwner.new({"enraged_boss_active": true, "current_stage": 3})
	var scene: Dictionary = BattleDrawPlayfieldSceneContext.new().build(owner, Vector2.ZERO, registry)
	_expect(bool(scene.get("boss_enraged_transformation_armed", false)), "The playfield scene context should carry the intro arm")
	_expect(is_equal_approx(float(scene.get("boss_enraged_transformation_progress", 0.0)), -1.0), "The scene context progress is -1 while armed")
	state.prepare_serve_after_intro()
	state.begin_enraged_transformation()
	for _frame in range(90):
		state.update_round_restart_notice(FRAME)
	var live_progress: float = state.get_enraged_transformation_progress()
	scene = BattleDrawPlayfieldSceneContext.new().build(owner, Vector2.ZERO, registry)
	_expect(not bool(scene.get("boss_enraged_transformation_armed", true)), "The scene context drops the arm once the transformation runs")
	_expect(live_progress > 0.5 and is_equal_approx(float(scene.get("boss_enraged_transformation_progress", -1.0)), live_progress), "The scene context should carry the live progress (%.3f)" % live_progress)
	var bare: Dictionary = BattleDrawPlayfieldSceneContext.new().build(owner, Vector2.ZERO, null)
	_expect(not bool(bare.get("boss_enraged_transformation_armed", true)) and is_equal_approx(float(bare.get("boss_enraged_transformation_progress", 0.0)), -1.0), "Without a registry the scene context defaults to no transformation")

	var base := {
		"current_stage": 3,
		"enraged_boss_active": true,
		"boss_pos": BOSS_POS,
		"boss_paddle_size": BOSS_PADDLE,
	}
	var still: Dictionary = BattleDrawActorContext.new().build(base.merged({"boss_enraged_transformation_progress": -1.0}), {})
	var shaking: Dictionary = BattleDrawActorContext.new().build(base.merged({"boss_enraged_transformation_progress": 0.55, "boss_enraged_transformation_armed": false}), {})
	_expect(is_equal_approx(float(shaking.get("boss_enraged_transformation_progress", -1.0)), 0.55) and shaking.has("boss_enraged_transformation_armed"), "The actor context should forward the transformation keys to the boss renderers")
	var moved: Vector2 = (shaking.get("boss_pos", Vector2.ZERO) as Vector2) - (still.get("boss_pos", Vector2.ZERO) as Vector2)
	_expect(moved.length() > 0.1 and moved.distance_to(Transformation.tremble_offset(0.55)) < 0.001, "The actor context should tremble the boss draw position (moved %s)" % str(moved))
	var armed_actor: Dictionary = BattleDrawActorContext.new().build(base.merged({"boss_enraged_transformation_armed": true}), {})
	_expect(bool(armed_actor.get("boss_enraged_transformation_armed", false)), "The actor context should forward the intro arm")
	_legs += 1


func _verify_effects_cues() -> void:
	var cues: Object = Cues.new()
	var feedback := FakeFeedback.new()
	var audio := FakeAudio.new()
	cues.update(-1.0, feedback, audio)
	_expect(audio.calls.is_empty() and feedback.shakes.is_empty(), "No cue without a transformation")
	var steps := int(ceil(RoundFlowState.ENRAGED_TRANSFORMATION_DURATION * 60.0))
	var rumble_frames := 0
	var rumble_after_burst := 0
	for step in range(steps + 1):
		var progress := clampf(float(step) / float(steps), 0.0, 1.0)
		# 따라잡기 틱: 같은 진행도로 효과 갱신이 두 번 돈다(매번 feedback 리셋 뒤).
		for _tick in range(2):
			feedback.update(FRAME, 1)
			cues.update(progress, feedback, audio)
		if feedback.fixed_offset.length() > 0.0:
			rumble_frames += 1
			if progress >= Transformation.BURST_AT:
				rumble_after_burst += 1
	_expect(audio.calls == ["charge", "burst"], "One charge sound then one burst sound (%s)" % str(audio.calls))
	_expect(feedback.shakes.size() == 1 and feedback.shakes[0] == [Cues.BURST_SHAKE_SEC, Cues.BURST_SHAKE_X_PX, Cues.BURST_SHAKE_Y_PX], "One decaying burst shake (%s)" % str(feedback.shakes))
	_expect(cues.debug_charge_cues == 1 and cues.debug_burst_cues == 1, "Catch-up ticks must not repeat the cues")
	_expect(rumble_frames > 5 and rumble_after_burst == 0, "The late tremble rumbles the screen, the burst ends it (%d frames, %d after)" % [rumble_frames, rumble_after_burst])
	cues.update(-1.0, feedback, audio)
	cues.update(0.2, feedback, audio)
	_expect(audio.calls.size() == 3 and str(audio.calls[2]) == "charge", "A new transformation cues again (%s)" % str(audio.calls))

	var controller: Object = EffectsController.new()
	var live_feedback := FakeFeedback.new()
	var live_audio := FakeAudio.new()
	for step in range(steps + 1):
		var progress := clampf(float(step) / float(steps), 0.0, 1.0)
		controller.update(FRAME, _serve_wait_effects_context(progress), {"feedback": live_feedback, "audio": live_audio})
	_expect(live_audio.calls == ["charge", "burst"], "The production effects update should play both sounds during the serve wait (%s)" % str(live_audio.calls))
	_expect(live_feedback.shakes.size() == 1, "The production effects update should push one burst shake (%d)" % live_feedback.shakes.size())
	_legs += 1


func _verify_ai_freeze() -> void:
	var state: Object = RoundFlowState.new()
	state.reset_game()
	state.arm_enraged_transformation(true)
	state.prepare_serve_after_intro()
	state.begin_enraged_transformation()
	var owner := DictOwner.new({"current_stage": 3, "enraged_boss_active": true, "ai_mode": "champion"})
	var builder: Object = BossAiContextBuilder.new()
	var context: Dictionary = builder.build_context(owner, FakeRegistry.new(state))
	_expect(bool(context.get("boss_enraged_transformation_active", false)), "The boss-AI context should carry the running transformation")
	state.reset_round_wait()
	context = builder.build_context(owner, FakeRegistry.new(state))
	_expect(not bool(context.get("boss_enraged_transformation_active", true)), "The boss-AI context drops the flag once the transformation ends")

	var start := Vector2(200.0, 25.0)
	var free: Dictionary = BossAiState.new().update(FRAME, start, 0.0, _moving_ai_context())
	_expect(absf(float(free.get("boss_vel", 0.0))) > 0.1, "Baseline: without the transformation this boss starts moving (vel %.3f)" % float(free.get("boss_vel", 0.0)))
	var ai: Object = BossAiState.new()
	var frozen_context := _moving_ai_context()
	frozen_context["boss_enraged_transformation_active"] = true
	var pos := start
	var vel := 0.0
	for _frame in range(30):
		var result: Dictionary = ai.update(FRAME, pos, vel, frozen_context)
		pos = result.get("boss_pos", pos)
		vel = float(result.get("boss_vel", vel))
	_expect(pos == start and is_zero_approx(vel), "The boss should stand still through the transformation (pos %s, vel %.3f)" % [str(pos), vel])
	_legs += 1


func _context(enraged: bool, extra: Dictionary) -> Dictionary:
	var context := {
		"enraged_boss_active": enraged,
		"boss_sprite_draw_size": Vector2(160.0, 160.0),
		"boss_visual_center_y_offset": 30.0,
	}
	context.merge(extra, true)
	return context


func _max_tremble(from_progress: float, to_progress: float) -> float:
	var peak := 0.0
	var steps := 40
	for step in range(steps + 1):
		var progress := lerpf(from_progress, to_progress, float(step) / float(steps))
		peak = maxf(peak, Transformation.tremble_offset(progress).length())
	return peak


func _serve_wait_effects_context(progress: float) -> Dictionary:
	return {
		"current_stage": 3,
		"ball_active": false,
		"waiting_for_serve": true,
		"selected_character_type": "smasher",
		"ai_mode": "champion",
		"player_score": 0,
		"boss_score": 0,
		"player_pos": Vector2(300.0, 680.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"boss_pos": BOSS_POS,
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"ball_pos": Vector2(380.0, 360.0),
		"ball_vel": Vector2.ZERO,
		"dash_snapshot": {},
		"enraged_boss_active": true,
		"boss_enraged_transformation_progress": progress,
	}


func _moving_ai_context() -> Dictionary:
	return {
		"current_stage": 3,
		"width": 760.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"boss_paddle_width": 100.0,
		"boss_max_speed": 6.3175,
		"boss_movement_accel": 0.798 * 1.5,
		"boss_movement_decel": 0.798 * 1.5,
		"boss_movement_max_speed": 6.3175 * 1.5,
		"boss_dash_enabled": false,
		"boss_mistake_chance": 0.0,
		"ball_active": false,
		"waiting_for_serve": false,
		"player_serves": true,
		"ball_pos": Vector2.ZERO,
		"ball_vel": Vector2.ZERO,
		"ball_impact_boost": 1.0,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
