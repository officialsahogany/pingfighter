extends SceneTree

# 세린 무영발·연환무영각 벽 타기 연출(2026-10-06 재작업) 씰: 금 갈고리 추를 단 꼬인 줄·꽂힘·감겨 듦·벽 붙기·돌진 잔상·연환무영각 기운.
# 생산 그리기 묶음(viper_skill_kick_effect_renderer.draw_marshal_effect_stack)을 트리에 붙은 CanvasItem._draw 안에서 부르고,
# 텍스처는 viper_skill_runtime 프리웜 경로로만 구워지는지 본다.

const Recipe := preload("res://scripts/characters/viper_marshal_rope_fx_recipe.gd")
const KickRenderer := preload("res://scripts/characters/viper_skill_kick_effect_renderer.gd")
const ParticleDrawer := preload("res://scripts/characters/viper_skill_particle_drawer.gd")
const ViperSkillRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")
const RECIPE_PATH := "res://scripts/characters/viper_marshal_rope_fx_recipe.gd"
const KICK_RENDERER_PATH := "res://scripts/characters/viper_skill_kick_effect_renderer.gd"
const FIELD_WIDTH := 1334.0
const PADDLE := Vector2(155.0, 50.0)


# 그리기 묶음이 읽는 런타임 필드만 선언한 가짜(임의 프로퍼티 대입 금지, GRT-040).
class FakeRuntime:
	extends RefCounted

	var marshal_active := true
	var marshal_phase := 0
	var marshal_phase_frames := 0.0
	var marshal_paddle_size := Vector2(155.0, 50.0)
	var marshal_visual_pos := Vector2.ZERO
	var marshal_wall_pos := Vector2.ZERO
	var marshal_charge_start_pos := Vector2.ZERO
	var marshal_web_lines: Array = []
	var marshal_particles: Array = []
	var phantom_hit_particles: Array = []
	var phantom_aura_active := false
	var dmk_freeze_active := false
	var dmk_text_active := false
	var field_width := 1334.0


class StackProbe:
	extends Node2D

	var renderer: Object
	var runtime: Object
	var particles: Object
	var lod := 1.0
	var drawn := -1

	func _draw() -> void:
		renderer.draw_marshal_effect_stack(self, Vector2(3.0, -2.0), runtime, particles, 3.2, 60.0, 80.0, lod, 0.0)
		drawn = int(renderer.marshal_rope_recipe.last_draw_count)


var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_boot_prewarm_route()
	_verify_beats_and_anchor()
	_verify_source_contract()
	await _verify_production_stack_draws()
	if _failed:
		quit(1)
		return
	print("viper_marshal_rope_fx_smoke: ok")
	quit(0)


# GRT-063: 텍스처는 viper_skill_runtime 프리웜이 굽고, 그리기는 굽지 않는다(프리웜 전이면 아무것도 그리지 않는다).
func _verify_boot_prewarm_route() -> void:
	Recipe.reset_for_test()
	_expect(not Recipe.is_prewarmed(), "fixture: recipe textures start unbaked")
	var runtime: Object = ViperSkillRuntime.new()
	runtime.prewarm_assets()
	_expect(Recipe.is_prewarmed(), "viper_skill_runtime.prewarm_assets must bake the rope textures")
	for key in Recipe.TEXTURE_KEYS:
		var texture: Texture2D = Recipe.get_texture(key)
		_expect(texture != null and texture.get_width() > 0, "rope texture baked: %s" % key)
	var source := FileAccess.get_file_as_string(RECIPE_PATH)
	var body := SourceContractFunctionBody.extract(source, "func draw_marshal(")
	_expect(body.contains("not is_prewarmed()") and not body.contains("prewarm_textures("), "draw must return before baking when textures are missing")


func _verify_beats_and_anchor() -> void:
	_expect(is_zero_approx(Recipe.throw_progress(0.0)), "the hook leaves from the hand")
	_expect(is_equal_approx(Recipe.throw_progress(Recipe.THROW_FRAMES), 1.0), "the hook bites the wall at THROW_FRAMES")
	_expect(Recipe.throw_progress(1.0) > Recipe.throw_progress(0.5), "the hook flies forward")
	_expect(is_equal_approx(Recipe.retract_progress(Recipe.RETRACT_FRAMES), 1.0), "the slack rope is fully wound back after RETRACT_FRAMES")
	var left_wall := Vector2(15.0, 513.0)
	var right_wall := Vector2(FIELD_WIDTH - 15.0, 513.0)
	_expect(Recipe.wall_side(left_wall, FIELD_WIDTH) < 0.0 and Recipe.wall_side(right_wall, FIELD_WIDTH) > 0.0, "wall side follows the cling spot")
	var left_anchor := Recipe.anchor_point(left_wall, -1.0)
	var right_anchor := Recipe.anchor_point(right_wall, 1.0)
	_expect(left_anchor.x < left_wall.x and left_anchor.x >= 0.0, "left hook bites the left wall face")
	_expect(right_anchor.x > right_wall.x and right_anchor.x <= FIELD_WIDTH, "right hook bites the right wall face")
	_expect(left_anchor.y < left_wall.y and right_anchor.y < right_wall.y, "the hook bites above the cling spot")
	_expect(Recipe.hand_point(Vector2(400.0, 700.0), -1.0).x < 400.0, "the rope leaves from the hand on the wall side")


func _verify_source_contract() -> void:
	var source := FileAccess.get_file_as_string(RECIPE_PATH)
	for forbidden in [
		"randf(", "randi(", "randf_range(", "RandomNumberGenerator", "Time.get_ticks", "draw_set_transform(",
		"draw_line(", "draw_arc(", "draw_circle(", "draw_polyline(", "draw_colored_polygon(",
	]:
		_expect(not source.contains(forbidden), "rope recipe must not use %s" % forbidden)
	var kick_source := FileAccess.get_file_as_string(KICK_RENDERER_PATH)
	var marshal_body := SourceContractFunctionBody.extract(kick_source, "func draw_marshal_effects(")
	_expect(marshal_body.contains("marshal_rope_recipe.draw_marshal("), "marshal effects must route to the rope recipe")
	for retired in ["draw_line(", "draw_arc(", "draw_circle(", "Time.get_ticks"]:
		_expect(not marshal_body.contains(retired), "marshal effects must not keep the retired %s rope/ring" % retired)


func _verify_production_stack_draws() -> void:
	var runtime := FakeRuntime.new()
	var start := Vector2(400.0, 688.0)
	var wall := Vector2(15.0, 513.0) - PADDLE * 0.5
	runtime.marshal_visual_pos = start
	runtime.marshal_wall_pos = wall
	var counts := {}
	for spec in [
		["throw", 0, 2.0, false, 1.0],
		["bite", 0, 8.0, false, 1.0],
		["bite_lod", 0, 8.0, false, 0.5],
		["pull", 0, 23.0, false, 1.0],
		["retract", 1, 2.0, false, 1.0],
		["retract_done", 1, 20.0, false, 1.0],
		["charge", 2, 6.0, false, 1.0],
		["aura", 6, 2.0, true, 1.0],
		["aura_off", 6, 2.0, false, 1.0],
	]:
		runtime.marshal_phase = int(spec[1])
		runtime.marshal_phase_frames = float(spec[2])
		runtime.phantom_aura_active = bool(spec[3])
		runtime.marshal_web_lines = []
		if runtime.marshal_phase == 0:
			runtime.marshal_web_lines = [{"from": start + PADDLE * 0.5, "to": wall + PADDLE * 0.5}]
		runtime.marshal_charge_start_pos = wall
		runtime.marshal_visual_pos = start if runtime.marshal_phase != 2 else wall.lerp(start, 0.5)
		counts[spec[0]] = await _draw_stack(runtime, float(spec[4]))
	print("[ViperMarshalRope] %s" % str(counts))
	_expect(int(counts.throw) > 0, "thrown rope and hook must draw through the production stack")
	_expect(int(counts.bite) > int(counts.throw), "the bite adds stone chips, dust, smoke and wisps")
	_expect(int(counts.bite) >= int(counts.pull) + 6, "the bite burst (chips, dust, smoke, glint) draws only inside the bite window")
	_expect(int(counts.bite_lod) > 0 and int(counts.bite_lod) < int(counts.bite), "draw LOD thins the bite without removing it")
	_expect(int(counts.retract) > int(counts.retract_done), "the slack rope is drawn only while it winds back")
	_expect(int(counts.retract_done) > 0, "the wall cling keeps its shadow mist after the rope is wound")
	_expect(int(counts.retract_done) == int(counts.aura_off), "no rope or hook remains once it is wound back")
	_expect(int(counts.charge) > 0, "the dash draws its shadow streak")
	_expect(int(counts.aura) > int(counts.aura_off), "the phantom kick draws its flame aura")


func _draw_stack(runtime: Object, lod: float) -> int:
	var probe := StackProbe.new()
	probe.renderer = KickRenderer.new()
	probe.runtime = runtime
	probe.particles = ParticleDrawer.new()
	probe.lod = lod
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
