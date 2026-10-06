extends SceneTree

# 3층 환구전이 '환몽' 배경(2026-10-07) 씰: 바닥을 통째로 갈아 끼우는 배경·원본 0.6초 박자·발동 섬광·순간이동 표시·끝난 뒤 걷힘.
# 생산 그리기(stage3_menhera_skill_effect_renderer.draw)를 트리에 붙은 CanvasItem._draw 안에서 부르고, 연출 시계가 판정 난수를
# 건드리지 않는지 같은 씨앗 두 판으로 본다.

const Recipe := preload("res://scripts/stages/stage3/stage3_psychoball_realm_fx_recipe.gd")
const SkillEffectRenderer := preload("res://scripts/stages/stage3/stage3_menhera_skill_effect_renderer.gd")
const PsychoballState := preload("res://scripts/stages/stage3/stage3_psychoball_state.gd")
const RECIPE_PATH := "res://scripts/stages/stage3/stage3_psychoball_realm_fx_recipe.gd"
const RENDERER_PATH := "res://scripts/stages/stage3/stage3_menhera_skill_effect_renderer.gd"
const BOSS_RENDERER_PATH := "res://scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd"
const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")
const WIDTH := 1334.0


class RendererProbe:
	extends Node2D

	var renderer: Object
	var context: Dictionary
	var drawn := -1

	func _draw() -> void:
		renderer.draw(self, context, Vector2(2.0, -1.0))
		drawn = int(renderer.psychoball_realm.last_draw_count)


var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_prewarm_route()
	_verify_beats()
	_verify_state_presentation_clocks()
	_verify_presentation_keeps_gameplay_rng()
	_verify_source_contract()
	await _verify_production_draw()
	if _failed:
		quit(1)
		return
	print("stage3_psychoball_realm_fx_smoke: ok")
	quit(0)


# GRT-063: 조각은 3층 스킬 연출 그리기의 프리웜 단계가 굽는다. 그리기는 굽지 않는다.
func _verify_prewarm_route() -> void:
	Recipe.reset_for_test()
	_expect(not Recipe.is_prewarmed(), "fixture: realm textures start unbaked")
	var renderer: Object = SkillEffectRenderer.new()
	renderer.prewarm_assets()
	_expect(Recipe.is_prewarmed(), "stage 3 skill effect prewarm must bake the realm textures")
	for key in Recipe.TEXTURE_KEYS:
		var texture: Texture2D = Recipe.get_texture(key)
		_expect(texture != null and texture.get_width() > 0, "realm texture baked: %s" % key)
	var source := FileAccess.get_file_as_string(RECIPE_PATH)
	var body := SourceContractFunctionBody.extract(source, "func draw_realm(")
	_expect(body.contains("is_prewarmed()") and not body.contains("prewarm_step(") and not body.contains("prewarm()"), "draw must not bake textures")


# 원본 박자: 35 프레임마다 앞 15 프레임이 밝다(자홍), 나머지는 어둡다(보라). 밝음 시작에 확 번지고 가라앉는다.
func _verify_beats() -> void:
	_expect(Recipe.is_beat_on(0.0) and Recipe.is_beat_on(14.0) and not Recipe.is_beat_on(15.0) and not Recipe.is_beat_on(34.0), "beat keeps the original 15/35-frame rhythm")
	_expect(is_zero_approx(Recipe.beat_pulse(0.0)) and Recipe.beat_pulse(2.5) > 0.7, "beat blooms within a few frames")
	_expect(Recipe.beat_pulse(14.0) < Recipe.beat_pulse(3.0) and Recipe.beat_pulse(34.0) < 0.1, "beat settles before the next one")
	_expect(is_equal_approx(Recipe.beat_pulse(35.0 + 3.0), Recipe.beat_pulse(3.0)), "beat repeats every 35 frames")
	_expect(is_zero_approx(Recipe.realm_alpha(true, 0.0, 0.0)) and is_equal_approx(Recipe.realm_alpha(true, Recipe.REALM_IN_FRAMES, 0.0), 1.0), "realm sweeps in over REALM_IN_FRAMES")
	_expect(is_equal_approx(Recipe.realm_alpha(false, 300.0, 0.5), 0.5) and is_zero_approx(Recipe.realm_alpha(false, 300.0, 0.0)), "realm fades out after the skill ends")


func _new_state(seed_value: int) -> Object:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return PsychoballState.new(rng)


func _context(ball: Vector2) -> Dictionary:
	return {
		"current_stage": 3,
		"width": WIDTH,
		"ball_active": true,
		"ball_pos": ball,
		"ball_vel": Vector2(0.0, -8.0),
		"boss_pos": Vector2(617.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
	}


func _verify_state_presentation_clocks() -> void:
	var state: Object = _new_state(20261007)
	state.activate({"enraged_boss_active": false})
	_expect(is_zero_approx(float(state.realm_clock_frames)) and float(state.teleport_age_frames) < 0.0, "activation restarts the realm clock")
	state.update_presentation(1.0 / 60.0)
	_expect(is_equal_approx(float(state.realm_clock_frames), 1.0), "realm clock advances while active (even during hitstop)")
	var keys: Dictionary = state.get_actor_draw_context()
	for key in ["stage3_psychoball_realm_clock", "stage3_psychoball_realm_fade", "stage3_psychoball_teleport_from", "stage3_psychoball_teleport_to", "stage3_psychoball_teleport_age"]:
		_expect(keys.has(key), "draw context publishes %s" % key)
	# 판정 순간이동이 일어난 틱에 떠난 자리·나타난 자리가 기록된다(씨앗 고정, 매 틱 공을 같은 자리에서 출발).
	state.psychoball_hitstop_timer = 0.0
	var origin := Vector2(400.0, 500.0)
	var recorded := false
	for _tick in 600:
		var result := {}
		state.update(1.0 / 60.0, _context(origin), {}, result)
		var landed: Vector2 = result.get("ball_pos", origin)
		if landed != origin:
			recorded = float(state.teleport_age_frames) == 0.0 and state.teleport_from == origin and state.teleport_to == landed
			break
		if not bool(state.overdrive_active):
			state.activate({"enraged_boss_active": false})
			state.psychoball_hitstop_timer = 0.0
	_expect(recorded, "a gameplay teleport records its from/to spots for the presentation")
	for _tick in 30:
		state.update_presentation(1.0 / 60.0)
	_expect(float(state.teleport_age_frames) < 0.0, "teleport marker expires after TELEPORT_FX_FRAMES")
	# 자연 종료 → 걷힘이 열리고, 걷힘이 끝나면 닫힌다. 판 정리(reset_effects)는 즉시 지운다.
	state.overdrive_timer = 0.001
	state.update(1.0 / 60.0, _context(origin), {}, {})
	_expect(not bool(state.overdrive_active) and float(state.realm_fade_frames) > 0.0, "natural end opens the realm fade-out")
	var fade_before := float(state.realm_fade_frames)
	state.update_presentation(1.0 / 60.0)
	_expect(float(state.realm_fade_frames) < fade_before, "fade-out runs down")
	state.reset_effects()
	_expect(is_zero_approx(float(state.realm_fade_frames)) and is_zero_approx(float(state.realm_clock_frames)), "round reset clears the realm immediately")


# 연출 시계는 판정 난수를 쓰지 않는다: 같은 씨앗 두 판에서 한쪽만 update_presentation 을 불러도 공 결과가 같다.
func _verify_presentation_keeps_gameplay_rng() -> void:
	var plain: Object = _new_state(77)
	var dressed: Object = _new_state(77)
	for state in [plain, dressed]:
		state.activate({"enraged_boss_active": false})
		state.psychoball_hitstop_timer = 0.0
	var same := true
	for _tick in 240:
		var a := {}
		var b := {}
		plain.update(1.0 / 60.0, _context(Vector2(500.0, 400.0)), {}, a)
		dressed.update(1.0 / 60.0, _context(Vector2(500.0, 400.0)), {}, b)
		dressed.update_presentation(1.0 / 60.0)
		# 공 휘어짐(ball_vel)은 원래부터 벽시계(Time.get_ticks_msec)를 쓰므로 두 판 사이에서 미세하게 다르다. 난수가 정하는
		# 순간이동 자리와 난수 상태만 비교한다.
		if a.get("ball_pos") != b.get("ball_pos"):
			same = false
			break
	var plain_rng: RandomNumberGenerator = plain.get("_rng")
	var dressed_rng: RandomNumberGenerator = dressed.get("_rng")
	_expect(same and plain_rng.state == dressed_rng.state, "presentation clocks must not change psychoball gameplay rolls or teleports")


func _verify_source_contract() -> void:
	var source := FileAccess.get_file_as_string(RECIPE_PATH)
	for forbidden in ["randf(", "randi(", "randf_range(", "RandomNumberGenerator", "Time.get_ticks", "draw_set_transform(", "draw_line(", "draw_arc(", "draw_circle(", "draw_polyline(", "draw_colored_polygon(", "draw_rect("]:
		_expect(not source.contains(forbidden), "realm recipe must not use %s" % forbidden)
	var renderer_source := FileAccess.get_file_as_string(RENDERER_PATH)
	var field_body := SourceContractFunctionBody.extract(renderer_source, "func _draw_psychoball_field(")
	_expect(field_body.contains("psychoball_realm.draw_realm(") and not field_body.contains("draw_rect("), "the flat magenta/purple strobe rect must be gone")
	var flash_body := SourceContractFunctionBody.extract(renderer_source, "func _draw_psychoball_hitstop_flash(")
	_expect(flash_body.contains("psychoball_realm.draw_activation_flash(") and not flash_body.contains("draw_arc(") and not flash_body.contains("draw_rect("), "activation flash must not draw rings or a flat field rect")
	var boss_source := FileAccess.get_file_as_string(BOSS_RENDERER_PATH)
	_expect(boss_source.contains("if ready_glow and not overdrive_active:"), "boss stroke ring must yield to the realm during the skill")


func _verify_production_draw() -> void:
	var renderer: Object = SkillEffectRenderer.new()
	renderer.prewarm_assets()
	var base := {
		"current_stage": 3,
		"width": WIDTH,
		"ball_pos": Vector2(820.0, 380.0),
		"boss_pos": Vector2(617.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"stage3_emotional_overdrive_active": true,
		"stage3_psychoball_realm_clock": 40.0,
		"stage3_psychoball_realm_fade": 0.0,
		"stage3_psychoball_teleport_age": -1.0,
	}
	var counts := {}
	var teleport := base.duplicate()
	teleport["stage3_psychoball_teleport_age"] = 2.0
	teleport["stage3_psychoball_teleport_from"] = Vector2(300.0, 300.0)
	teleport["stage3_psychoball_teleport_to"] = Vector2(820.0, 380.0)
	var ink_in := base.duplicate()
	ink_in["stage3_psychoball_realm_clock"] = 6.0
	var fading := base.duplicate()
	fading["stage3_emotional_overdrive_active"] = false
	fading["stage3_psychoball_realm_fade"] = 0.5
	var idle := base.duplicate()
	idle["stage3_emotional_overdrive_active"] = false
	for spec in [["full", base], ["teleport", teleport], ["ink_in", ink_in], ["fading", fading], ["idle", idle]]:
		counts[spec[0]] = await _draw(renderer, spec[1])
	print("[Stage3PsychoballRealm] %s" % str(counts))
	_expect(int(counts.full) >= 30, "the realm replaces the floor with layered night, ink, beat, heart, stars and motes")
	_expect(int(counts.teleport) > int(counts.full), "a teleport adds its departure puff, wisp and arrival flare")
	_expect(int(counts.ink_in) > int(counts.full), "the realm sweeps in with an ink front from the boss")
	_expect(int(counts.fading) > 0, "the realm keeps drawing while it fades out")
	_expect(int(counts.idle) == 0, "nothing draws when the skill is off and the fade is done")


func _draw(renderer: Object, context: Dictionary) -> int:
	var probe := RendererProbe.new()
	probe.renderer = renderer
	probe.context = context
	get_root().add_child(probe)
	probe.queue_redraw()
	await process_frame
	await process_frame
	var drawn := probe.drawn
	probe.queue_free()
	return drawn


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
