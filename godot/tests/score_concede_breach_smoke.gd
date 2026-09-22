extends SceneTree

# 실점 파단 봉인 (연출 조사 2026-09-23 P1 / W1).
#
# 계약:
#  1. 공이 골라인을 넘으면 "불씨를 잃는 쪽" 골라인에 파단이 선다(득점한 쪽이 아니다).
#  2. 파단 색 = 상단 미니 불씨 줄이 같은 프레임에 끄는 그 불씨의 색. 인과가 색으로 읽힌다.
#  3. 전역 RNG 를 소비하지 않는다(AGENTS: 표시 난수는 게임플레이 RNG 를 전진시키지 않는다).
#  4. 셰이크는 결정적 push_fixed_shake_offset 채널이고 SHAKE_SEC 에 멎는다.
#  5. 빛으로만 그린다(선 금지) — 베이크된 ImpactFlareTextureCache 텍스처.
#  6. 수명이 다하면 스스로 내려가고, 리셋·취소·스테이지 전환에서 내려가며,
#     득점 직후의 서브 리셋(ball_round_cleanup)에서는 내려가지 않는다(역 레그).
#  7. 모든 득점 경로가 지나는 단일 초크 포인트에서 발동한다.

const Breach := preload("res://scripts/effects/score_concede_breach_state.gd")
const Feedback := preload("res://scripts/effects/battle_feedback_state.gd")
const EmberRow := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const Catalog := preload("res://scripts/resources/gameplay_effect_audio_module_catalog.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const FIELD := Vector2(1334.0, 750.0)
const DELTA := 1.0 / 60.0

var _failures: Array[String] = []


class ProbeCanvas extends Node2D:
	var state: Object = null
	var shake := Vector2.ZERO
	var last_drawn := 0
	var draw_calls := 0

	func _draw() -> void:
		draw_calls += 1
		last_drawn = 0
		if state != null and state.has_method("draw"):
			last_drawn = int(state.draw(self, shake))


func _init() -> void:
	_side_and_goal_line_contract()
	_ember_color_causality_contract()
	_global_rng_contract()
	_determinism_contract()
	_shake_contract()
	_lifetime_and_cleanup_contract()
	_light_not_stroke_contract()
	_wiring_contract()
	call_deferred("_finish")


func _finish() -> void:
	await _draw_path_contract()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("score_concede_breach_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


# 1. 지는 쪽 골라인. 플레이어가 실점하면 아래(y=height), 보스가 실점하면 위(y=0).
func _side_and_goal_line_contract() -> void:
	var breach: Object = Breach.new()
	breach.trigger("player", Vector2(420.0, 812.0), Vector2(3.0, 21.0), FIELD)
	var player_state: Dictionary = breach.get_debug_state()
	_expect(bool(player_state.get("active", false)), "trigger activates the breach")
	_expect(
		is_equal_approx(float((player_state.get("breach_pos") as Vector2).y), FIELD.y),
		"player concede pins the breach to the bottom goal line, not the ball's out-of-bounds y"
	)
	_expect(
		is_equal_approx(float((player_state.get("breach_pos") as Vector2).x), 420.0),
		"the breach keeps the crossing x"
	)
	_expect(
		(player_state.get("normal") as Vector2).y > 0.0,
		"player concede normal points out through the bottom"
	)

	breach.clear()
	breach.trigger("boss", Vector2(-40.0, -9.0), Vector2(-3.0, -21.0), FIELD)
	var boss_state: Dictionary = breach.get_debug_state()
	_expect(
		is_zero_approx(float((boss_state.get("breach_pos") as Vector2).y)),
		"boss concede pins the breach to the top goal line"
	)
	_expect(
		is_zero_approx(float((boss_state.get("breach_pos") as Vector2).x)),
		"the crossing x is clamped into the field"
	)
	_expect(
		(boss_state.get("normal") as Vector2).y < 0.0,
		"boss concede normal points out through the top"
	)
	# 넓은 전장에서도 오른쪽 끝이 잘리지 않는다(풀블리드 1334).
	breach.clear()
	breach.trigger("player", Vector2(2000.0, 900.0), Vector2(9.0, 22.0), FIELD)
	_expect(
		is_equal_approx(float((breach.get_debug_state().get("breach_pos") as Vector2).x), FIELD.x),
		"the crossing x clamps to the wide playfield width, not 760"
	)


# 2. 인과: 파단 색은 같은 프레임에 꺼지는 그 불씨의 색이어야 한다.
func _ember_color_causality_contract() -> void:
	_expect(
		Breach.PLAYER_EMBER_CORE == EmberRow.PLAYER_CORE_COLOR
		and Breach.PLAYER_EMBER_HALO == EmberRow.PLAYER_HALO_COLOR,
		"player breach colors match the top mini row's player ember"
	)
	_expect(
		Breach.BOSS_EMBER_CORE == EmberRow.BOSS_CORE_COLOR
		and Breach.BOSS_EMBER_HALO == EmberRow.BOSS_HALO_COLOR,
		"boss breach colors match the top mini row's boss ember"
	)


# 3. 핵심 씰: 전역 RNG 스트림이 밀리지 않는다.
# 득점은 라운드 경계라 여기서 전역 RNG 를 전진시키면 이후 굴림(링펫 알 등)이 통째로 어긋난다.
func _global_rng_contract() -> void:
	seed(90210)
	var control: Array[int] = [randi(), randi(), randi()]

	seed(90210)
	var breach: Object = Breach.new()
	var feedback: Object = Feedback.new()
	breach.trigger("player", Vector2(311.0, 806.0), Vector2(-4.0, 19.0), FIELD)
	for _frame in range(24):
		feedback.update(DELTA, 1)
		breach.update(DELTA, feedback)
	var observed: Array[int] = [randi(), randi(), randi()]
	_expect(observed == control, "trigger + update never consume the global RNG stream")

	# 반증: 같은 자리에서 전역 RNG 를 한 번만 써도 이 단언은 깨진다(공허 GREEN 아님).
	seed(90210)
	randf()
	var shifted: Array[int] = [randi(), randi(), randi()]
	_expect(shifted != control, "negative control: a single global randf() does shift the stream")

	# 베이크 텍스처 캐시도 전역 RNG 를 쓰지 않는다(드로우 경로 보강).
	var flare_source: String = FileAccess.get_file_as_string(
		"res://scripts/effects/impact_flare_texture_cache.gd"
	)
	_expect(
		not flare_source.contains("randf") and not flare_source.contains("randi"),
		"the baked flare cache the breach draws with is RNG-free"
	)


# 4. 자체 RNG 는 결정적이다: 같은 발동 입력이면 같은 그림.
func _determinism_contract() -> void:
	var first: Array[Vector2] = _shard_velocities("player", 300.0, Vector2(2.0, 20.0))
	var second: Array[Vector2] = _shard_velocities("player", 300.0, Vector2(2.0, 20.0))
	_expect(first == second, "the same trigger input reproduces the same shard fan")
	var other: Array[Vector2] = _shard_velocities("player", 700.0, Vector2(2.0, 20.0))
	_expect(first != other, "negative control: a different crossing point changes the fan")
	_expect(not first.is_empty(), "the trigger actually fills shards")


func _shard_velocities(side: String, x: float, ball_vel: Vector2) -> Array[Vector2]:
	var breach: Object = Breach.new()
	breach.trigger(side, Vector2(x, 900.0), ball_vel, FIELD)
	var result: Array[Vector2] = []
	for shard: Dictionary in breach.get("_shards"):
		result.append(shard["vel"])
	return result


# 5. 셰이크: 결정적 채널, 올바른 방향, SHAKE_SEC 에 멎는다.
func _shake_contract() -> void:
	var breach: Object = Breach.new()
	var feedback: Object = Feedback.new()
	breach.trigger("player", Vector2(400.0, 800.0), Vector2(0.0, 24.0), FIELD)

	var pushed_any := false
	var peak := 0.0
	var early_sign := 0.0
	var frames_to_silence := 0
	for frame in range(60):
		feedback.update(DELTA, 1)
		breach.update(DELTA, feedback)
		var offset: Vector2 = feedback.fixed_shake_offset
		if offset != Vector2.ZERO:
			pushed_any = true
			peak = maxf(peak, offset.length())
			if frame == 0:
				early_sign = signf(offset.y)
		elif pushed_any and frames_to_silence == 0:
			frames_to_silence = frame
	_expect(pushed_any, "the breach pushes a deterministic fixed shake offset")
	_expect(peak > 0.5 and peak <= Breach.SHAKE_PEAK_PX * 1.5, "shake peak stays in the restrained band")
	_expect(
		frames_to_silence > 0 and float(frames_to_silence) * DELTA <= Breach.SHAKE_SEC + DELTA * 2.0,
		"shake stops by SHAKE_SEC instead of lingering into the serve"
	)

	# 보스 실점은 반대 방향으로 민다.
	var boss_breach: Object = Breach.new()
	var boss_feedback: Object = Feedback.new()
	boss_breach.trigger("boss", Vector2(400.0, -10.0), Vector2(0.0, -24.0), FIELD)
	boss_feedback.update(DELTA, 1)
	boss_breach.update(DELTA, boss_feedback)
	var boss_sign: float = signf(boss_feedback.fixed_shake_offset.y)
	_expect(
		early_sign != 0.0 and boss_sign != 0.0 and early_sign != boss_sign,
		"the two goal lines kick in opposite directions"
	)

	# 난수 셰이크 채널(get_shake_offset 의 randf_range)은 건드리지 않는다.
	var quiet: Object = Breach.new()
	var quiet_feedback: Object = Feedback.new()
	quiet.trigger("player", Vector2(400.0, 800.0), Vector2(0.0, 24.0), FIELD)
	quiet_feedback.update(DELTA, 1)
	quiet.update(DELTA, quiet_feedback)
	_expect(
		quiet_feedback.get_shake_amplitude_axes() == Vector2.ZERO,
		"the breach never opens the random shake channel"
	)


# 6. 수명과 정리 경계.
func _lifetime_and_cleanup_contract() -> void:
	var breach: Object = Breach.new()
	breach.trigger("player", Vector2(400.0, 800.0), Vector2(0.0, 20.0), FIELD)
	_expect(bool(breach.has_visible_work()), "the breach is visible on the trigger frame")
	var elapsed := 0.0
	while elapsed < Breach.TOTAL_SEC + DELTA * 2.0 and bool(breach.has_visible_work()):
		breach.update(DELTA, null)
		elapsed += DELTA
	_expect(not bool(breach.has_visible_work()), "the breach retires itself after TOTAL_SEC")
	_expect(
		elapsed <= Breach.TOTAL_SEC + DELTA * 2.0,
		"the breach fits inside the existing serve-wait dead time"
	)

	# feedback 이 없어도 시계는 돈다(공백 프레임 금지).
	var headless: Object = Breach.new()
	headless.trigger("boss", Vector2(400.0, 0.0), Vector2(0.0, -20.0), FIELD)
	headless.update(DELTA, null)
	_expect(float(headless.get_elapsed()) > 0.0, "the clock advances without a feedback owner")

	# 리셋·취소·스테이지 전환 경계는 내린다.
	var reset_source: String = FileAccess.get_file_as_string(
		"res://scripts/core/match_reset_controller.gd"
	)
	_expect(
		reset_source.contains("score_concede_breach_state")
		and reset_source.contains("concede_breach.clear()"),
		"reset / cancel / stage transition clears the breach (GRT-062)"
	)
	# 역 레그: 득점 직후의 서브 리셋은 절대 지우면 안 된다 — 그 프레임이 재생 시작이다.
	var round_cleanup_source: String = FileAccess.get_file_as_string(
		"res://scripts/ball/ball_round_cleanup.gd"
	)
	_expect(
		not round_cleanup_source.contains("score_concede_breach_state"),
		"the serve/reset cleanup does NOT clear the breach it would kill on frame one"
	)


# 7. 빛으로만. 선을 쓰지 않는다.
func _light_not_stroke_contract() -> void:
	var source: String = FileAccess.get_file_as_string(
		"res://scripts/effects/score_concede_breach_state.gd"
	)
	_expect(
		not source.contains("draw_line(")
		and not source.contains("draw_arc(")
		and not source.contains("draw_polyline(")
		and not source.contains("draw_rect("),
		"the breach draws no strokes or boxes"
	)
	_expect(
		source.contains("ImpactFlareTextureCache.draw_glow")
		and source.contains("ImpactFlareTextureCache.draw_sparkle")
		and source.contains("ImpactFlareTextureCache.draw_burst"),
		"the breach draws with the prewarmed baked flare textures"
	)
	# 새 셰이더가 없어야 PSO 프리웜 단계가 늘지 않는다.
	_expect(
		not source.contains(".gdshader") and not source.contains("ShaderMaterial"),
		"the breach adds no shader, so no PSO prewarm step is needed"
	)
	# 드로우 경로 무할당: 파편은 발동 시 한 번 채운다.
	var draw_body: String = source.substr(source.find("func _draw_shards("))
	_expect(
		not draw_body.contains(".append(") and not draw_body.contains(".new("),
		"the draw path allocates nothing"
	)
	# 그을음 겹은 밝은 한지 바닥에서 대비를 만드는 유일한 성분이다. 실창 실측:
	# 그을음 도입으로 player_bright 1046 → 2573, boss_bright 592 → 1895.
	# 빠지면 밝은 바닥에서 파단이 다시 묻히므로 존재와 순서를 함께 고정한다.
	_expect(
		source.contains("func _soot_color()") and source.contains("SOOT_TINT"),
		"the breach keeps a soot layer for bright-floor contrast"
	)
	for section: String in ["func _draw_band(", "func _draw_shards("]:
		var body: String = source.substr(source.find(section), 2400)
		var soot_at: int = body.find("soot, node_alpha")
		if soot_at < 0:
			soot_at = body.find("soot, alpha")
		var light_at: int = body.find("halo, node_alpha")
		if light_at < 0:
			light_at = body.find("halo, alpha")
		_expect(
			soot_at > 0 and light_at > soot_at,
			"%s draws soot beneath the light, not over it" % section
		)
	# 두 불씨의 휘도 차를 보정하지 않으면 보스 쪽 파단이 눈에 띄게 얇아진다
	# (보정 전 실측 lit 630 vs 플레이어 1129).
	_expect(
		source.contains("HALO_TARGET_LUMINANCE"),
		"the breach normalizes the two ember halos to a shared legibility luminance"
	)


# 8. 배선: 단일 초크 포인트 발동 + 틱 + 드로우 + 레지스트리 등록.
func _wiring_contract() -> void:
	_expect(
		Catalog.MODULES.has("score_concede_breach_state"),
		"the breach state is registered in the gameplay effect module catalog"
	)
	var driver_source: String = FileAccess.get_file_as_string(
		"res://scripts/core/battle_scene_match_event_driver.gd"
	)
	_expect(
		driver_source.contains("_trigger_score_concede_breach(scoring_side, owner, registry)"),
		"every score path triggers through the single match-event choke point"
	)
	var trigger_index: int = driver_source.find("_trigger_score_concede_breach(scoring_side")
	var flow_index: int = driver_source.find("match_flow_driver.handle_score_event(")
	_expect(
		trigger_index > 0 and flow_index > trigger_index,
		"the breach fires before the flow driver can run the reset_ball callback"
	)
	_expect(
		driver_source.contains('"boss" if scoring_side == "player" else "player"'),
		"the conceding side is the opposite of the scoring side"
	)
	var controller_source: String = FileAccess.get_file_as_string(
		"res://scripts/effects/battle_effects_update_controller.gd"
	)
	var tick_index: int = controller_source.find("_update_score_concede_breach(delta, feedback, deps)")
	var gate_index: int = controller_source.find('context.get("short_hitstop_active"')
	_expect(
		tick_index > 0 and gate_index > tick_index,
		"the breach ticks above the hitstop gate, exactly once per frame"
	)
	var drawer_source: String = FileAccess.get_file_as_string(
		"res://scripts/core/battle_playfield_effects_drawer.gd"
	)
	_expect(
		drawer_source.contains("draw_score_concede_breach(canvas, registry, shake_offset)"),
		"the impact pass draws the breach"
	)
	_expect(
		WidthPolicy.PLAYFIELD_HEIGHT == 750.0,
		"the goal line uses the shared playfield height constant"
	)


# 9. 실제 _draw 경로가 오류 없이 명령을 낸다(첫 프레임 공백 금지).
func _draw_path_contract() -> void:
	var canvas := ProbeCanvas.new()
	canvas.name = "ScoreConcedeBreachProbe"
	root.add_child(canvas)
	var breach: Object = Breach.new()
	canvas.state = breach

	breach.trigger("player", Vector2(500.0, 790.0), Vector2(5.0, 22.0), FIELD)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var first_frame: int = canvas.last_drawn
	_expect(first_frame > 0, "the trigger frame already draws (no blank first frame)")

	for _frame in range(10):
		breach.update(DELTA, null)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(canvas.last_drawn > 0, "the breach keeps drawing through its life")

	breach.clear()
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(canvas.last_drawn == 0, "a cleared breach draws nothing")
	canvas.queue_free()


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("score_concede_breach_smoke: " + label)
