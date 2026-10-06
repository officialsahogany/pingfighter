extends SceneTree

const Stage2ArachneBossState := preload("res://scripts/stages/stage2/stage2_arachne_boss_state.gd")
const Stage2ArachneWebFxHost := preload("res://scripts/stages/stage2/stage2_arachne_web_fx_host.gd")
const Stage2VariantBossRenderer := preload("res://scripts/stages/stage2/stage2_variant_boss_renderer.gd")
const Stage2ArachneWebFxRecipe := preload("res://scripts/stages/stage2/stage2_arachne_web_fx_recipe.gd")
const RECIPE_PATH := "res://scripts/stages/stage2/stage2_arachne_web_fx_recipe.gd"
const PRESENTATION_TRAP_POS := Vector2(260.0, 700.0)
const PRESENTATION_BALL_POS := Vector2(420.0, 140.0)

const RUNTIME_PATH := "res://assets/sprites/stage2/arachne_web_trap_texture.png"
const IMPORT_PATH := RUNTIME_PATH + ".import"
const EXPECTED_SHA256 := "2cd646f10e622eede3388534095b4bf25137cfccd492e95cb8fa861738ee9cc3"
const EXPECTED_SIZE := Vector2i(1254, 1254)
const EXPECTED_ALPHA_BBOX := Rect2i(113, 100, 1028, 1053)


class DrawProbe:
	extends Node2D

	var renderer: Object
	var context: Dictionary

	func _draw() -> void:
		renderer.draw(self, context)


# 그림책을 직접 그리는 탐침(겹 두 개를 한 캔버스에, 그린 호출 수만 기록).
class RecipeProbe:
	extends Node2D

	var recipe: Object
	var view: Object
	var body_count := -1
	var glow_count := -1

	func _draw() -> void:
		body_count = int(recipe.draw_body_layer(self, view))
		glow_count = int(recipe.draw_glow_layer(self, view))


class FakeStatusEffectState:
	extends RefCounted

	var slow_count := 0
	var last_multiplier := 1.0

	func apply_status(target: String, status_id: String, _frames: float, data: Dictionary = {}, _source: String = "") -> void:
		if target == "player" and status_id == "slow":
			slow_count += 1
			last_multiplier = float(data.get("multiplier", 1.0))


var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_approved_runtime_bytes_and_import_policy()
	_verify_stage_entry_prewarm_route()
	_verify_independent_presentation_rotation_rng()
	_verify_warp_model_and_guard_invariance()
	await _verify_production_renderer_route()
	_verify_presentation_recipe_contract()
	await _verify_presentation_recipe_draw_and_lod()
	await _verify_presentation_host_layers_and_rescue()
	await _verify_presentation_fallback_route()
	if _failed:
		quit(1)
		return
	print("feedback20_dd1_arachne_web_wiring_smoke: ok")
	quit(0)


func _verify_approved_runtime_bytes_and_import_policy() -> void:
	_expect(FileAccess.file_exists(RUNTIME_PATH), "approved Arachne web runtime PNG must exist")
	_expect(
		FileAccess.get_sha256(ProjectSettings.globalize_path(RUNTIME_PATH)).to_lower() == EXPECTED_SHA256,
		"runtime Arachne web bytes must match the approved v2 SHA-256"
	)
	var image := Image.load_from_file(ProjectSettings.globalize_path(RUNTIME_PATH))
	_expect(image != null and not image.is_empty(), "runtime Arachne web PNG must decode")
	_expect(image.get_size() == EXPECTED_SIZE, "runtime Arachne web PNG must stay 1254x1254")
	_expect(image.get_format() == Image.FORMAT_RGBA8, "runtime Arachne web PNG must stay RGBA8")
	_expect(_alpha_used_rect(image) == EXPECTED_ALPHA_BBOX, "runtime Arachne web alpha geometry must stay pinned")
	var import_text := FileAccess.get_file_as_string(IMPORT_PATH)
	_expect(import_text.contains("compress/mode=2"), "Arachne web must use sibling VRAM compression")
	_expect(import_text.contains("compress/high_quality=true"), "Arachne web VRAM import must retain high quality")
	_expect(import_text.contains("\"vram_texture\": true"), "Arachne web import metadata must declare VRAM texture")
	_expect(import_text.contains("process/size_limit=0"), "approved 1254px art must not be silently downscaled")
	_expect(import_text.contains("source_file=\"%s\"" % RUNTIME_PATH), "Arachne web import must point at the stable runtime path")


func _verify_stage_entry_prewarm_route() -> void:
	var actor_renderer_source := FileAccess.get_file_as_string(
		"res://scripts/stages/stage2/stage2_actor_renderer.gd"
	)
	var prewarm_owner_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
	)
	var variant_renderer_source := FileAccess.get_file_as_string(
		"res://scripts/stages/stage2/stage2_variant_boss_renderer.gd"
	)
	_expect(
		actor_renderer_source.contains("selected_boss_renderer: Object = variant_boss_renderer")
		and actor_renderer_source.contains("selected_boss_renderer.prewarm_assets_step()"),
		"Stage 2 actor prewarm must delegate to the variant boss renderer"
	)
	_expect(
		prewarm_owner_source.contains("prewarm_stage2_playfield_resources_step"),
		"battle boot must retain the Stage 2 playfield prewarm owner"
	)
	_expect(
		variant_renderer_source.contains("Stage2ArachneWebFxHost.prewarm_assets()"),
		"variant renderer prewarm must load the approved web before the visible battle frame"
	)
	_expect(
		variant_renderer_source.contains("Never allocate or sync-load from draw"),
		"draw route must fail to fallback without performing hot-path initialization"
	)


func _verify_independent_presentation_rotation_rng() -> void:
	var first: Object = Stage2ArachneBossState.new()
	var second: Object = Stage2ArachneBossState.new()
	first.rng.seed = 44321
	second.rng.seed = 44321
	first.web_presentation_rng.seed = 22045
	second.web_presentation_rng.seed = 99117
	var first_presentation_before: int = first.web_presentation_rng.state
	var second_presentation_before: int = second.web_presentation_rng.state
	var projectile := {
		"target": Vector2(380.0, 680.0),
		"rage": false,
		"golden": false,
	}
	first._land_web_projectile(projectile)
	second._land_web_projectile(projectile)
	_expect(first.rng.state == second.rng.state, "web rotation presentation must consume zero additional gameplay RNG")
	_expect(
		is_equal_approx(float(first.web_traps[0].get("phase", -1.0)), float(second.web_traps[0].get("phase", -2.0))),
		"existing authoritative trap phase stream must remain unchanged by presentation seed"
	)
	_expect(first.web_presentation_rng.state != first_presentation_before, "web rotation must use the fixed independent presentation RNG")
	_expect(second.web_presentation_rng.state != second_presentation_before, "alternate presentation seed must advance only its own RNG")
	_expect(
		not is_equal_approx(float(first.web_traps[0].get("visual_rotation", 0.0)), float(second.web_traps[0].get("visual_rotation", 0.0))),
		"independent presentation seeds must control only the web angle"
	)


func _verify_warp_model_and_guard_invariance() -> void:
	var center := Vector2(380.0, 680.0)
	var passing_rect := Rect2(Vector2(320.0, 670.0), Vector2(155.0, 50.0))
	var idle_rect := Rect2(Vector2(30.0, 680.0), Vector2(155.0, 50.0))
	var passing_warp := Stage2ArachneWebFxHost.build_warp_model(center, 50.0, passing_rect)
	var idle_warp := Stage2ArachneWebFxHost.build_warp_model(center, 50.0, idle_rect)
	_expect(bool(passing_warp.get("active", false)), "paddle passage must activate a local web warp")
	_expect(float(passing_warp.get("strength_uv", 0.0)) > 0.0, "paddle passage must produce a non-zero UV displacement")
	_expect(not bool(idle_warp.get("active", true)), "idle separated paddle must leave the web texture unchanged")
	_expect(is_zero_approx(float(idle_warp.get("strength_uv", -1.0))), "idle web displacement must be exactly zero")
	_expect(
		not bool(Stage2ArachneWebFxHost.build_warp_model(center, 50.0, passing_rect, true).get("active", true)),
		"warp-removal RED fixture must remove the contact deformation"
	)
	_verify_web_trap_guard_pair(center, passing_rect, false)
	_verify_web_trap_guard_pair(center, passing_rect, true)
	_verify_web_rescue_guard_pair(center, passing_rect)


func _verify_web_trap_guard_pair(center: Vector2, passing_rect: Rect2, dash_active: bool) -> void:
	var baseline: Object = Stage2ArachneBossState.new()
	var warped: Object = Stage2ArachneBossState.new()
	var trap := {
		"pos": center,
		"radius": 50.0,
		"remaining": 4.0,
		"expand": 0.0,
		"phase": 0.0,
		"visual_rotation": 0.25,
		"rage": false,
		"golden": false,
	}
	baseline.web_traps = [trap.duplicate(true)]
	warped.web_traps = [trap.duplicate(true)]
	var baseline_status := FakeStatusEffectState.new()
	var warped_status := FakeStatusEffectState.new()
	var context := {
		"player_pos": passing_rect.position,
		"player_paddle_size": passing_rect.size,
		"dash_snapshot": {"active": dash_active},
	}
	baseline._update_web_traps(0.0, context, {"status_effect_state": baseline_status})
	Stage2ArachneWebFxHost.build_warp_model(center, 50.0, passing_rect)
	warped._update_web_traps(0.0, context, {"status_effect_state": warped_status})
	_expect(
		baseline.web_traps.size() == warped.web_traps.size(),
		"UV warp must not change Web Trap survival or dash-destroy guard result"
	)
	_expect(
		baseline_status.slow_count == warped_status.slow_count
		and is_equal_approx(baseline_status.last_multiplier, warped_status.last_multiplier),
		"UV warp must not change Web Trap slow guard result"
	)


func _verify_web_rescue_guard_pair(center: Vector2, passing_rect: Rect2) -> void:
	var baseline: Object = Stage2ArachneBossState.new()
	var warped: Object = Stage2ArachneBossState.new()
	baseline.web_rescue_break_rng.seed = 5000
	warped.web_rescue_break_rng.seed = 5000
	baseline.web_rescue_cooldown = 0.0
	warped.web_rescue_cooldown = 0.0
	var context := {
		"current_stage": 2,
		"stage_boss_variant": "arachne",
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(380.0, 0.0),
		"ball_vel": Vector2(0.0, -16.0),
		"boss_pos": Vector2(315.0, 25.0),
	}
	var baseline_result: Dictionary = baseline.update(0.0, context, {})
	Stage2ArachneWebFxHost.build_warp_model(center, 50.0, passing_rect)
	var warped_result: Dictionary = warped.update(0.0, context, {})
	_expect(
		baseline_result == warped_result
		and baseline.web_rescue_active == warped.web_rescue_active
		and baseline.web_rescue_break_rng.state == warped.web_rescue_break_rng.state,
		"UV warp must not change Web Rescue guarded/broken result or authoritative roll"
	)


func _verify_production_renderer_route() -> void:
	var renderer: Object = Stage2VariantBossRenderer.new()
	renderer.prewarm_assets()
	var probe := DrawProbe.new()
	probe.renderer = renderer
	probe.context = {
		"stage_boss_variant": "arachne",
		"boss_pos": Vector2(315.0, 25.0),
		"boss_draw_pos": Vector2(315.0, 25.0),
		"boss_paddle_size": Vector2(130.0, 52.0),
		"boss_hitbox_height": 52.0,
		"game_offset": Vector2(378.6, 0.0),
		"render_scale": 1.6613333,
		"player_pos": Vector2(320.0, 670.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"arachne_web_traps": [{
			"pos": Vector2(380.0, 680.0),
			"radius": 50.0,
			"remaining": 4.0,
			"expand": 0.0,
			"visual_rotation": 0.25,
			"rage": false,
			"golden": false,
		}],
	}
	get_root().add_child(probe)
	probe.queue_redraw()
	await process_frame
	await process_frame
	var status: Dictionary = renderer.get_arachne_web_pipeline_status()
	var texture_size: Variant = status.get("texture_size", Vector2.ZERO)
	var clip_min: Variant = status.get("fragment_clip_min_px", Vector2.ZERO)
	var clip_max: Variant = status.get("fragment_clip_max_px", Vector2.ZERO)
	print("[Feedback20DD1ArachneWebPipeline] %s" % str(status))
	_expect(bool(status.get("texture_route", false)), "approved texture must replace the procedural trap route")
	_expect(not bool(status.get("texture_revert_fixture", true)), "texture-replacement RED fixture must be absent in GREEN")
	_expect(bool(status.get("texture_ready", false)), "stage-entry prewarm must materialize the approved web texture")
	_expect(texture_size is Vector2 and texture_size == Vector2(EXPECTED_SIZE), "prewarmed web texture geometry must match approved bytes")
	_expect(str(status.get("sprite_owner", "")) == "Sprite2D", "scaled and rotated web art must be owned by Sprite2D")
	_expect(str(status.get("blend_mode", "")) == "add", "web highlight must use ADD composition")
	_expect(bool(status.get("control_clip_active", false)), "web Sprite2D pool must remain structurally playfield-clipped")
	_expect(
		clip_min is Vector2 and clip_max is Vector2
		and clip_max.x > clip_min.x and clip_max.y > clip_min.y,
		"fragment clip must upload a non-empty framebuffer-space rectangle"
	)
	_expect(int(status.get("active_count", 0)) == 1, "production renderer must route the live trap into the retained texture pool")
	_expect(int(status.get("warped_count", 0)) == 1, "production renderer must route paddle contact into local UV warp")
	_expect(int(status.get("overflow_count", -1)) == 0, "production fixture must not overflow the prewarmed pool")
	probe.queue_free()


# 2026-10-06 거미줄 발사·실공묶기 연출 재작업(stage2_arachne_web_fx_recipe.gd + 호스트 혼합/가산 겹) 봉인.
func _verify_presentation_recipe_contract() -> void:
	Stage2ArachneWebFxRecipe.prewarm_textures()
	_expect(Stage2ArachneWebFxRecipe.is_prewarmed(), "web recipe prewarm must bake thread/fiber/soft and the shared glow/sparkle")
	for key in Stage2ArachneWebFxRecipe.TEXTURE_KEYS:
		_expect(Stage2ArachneWebFxRecipe.get_texture(key) != null, "web recipe baked texture missing: %s" % key)
	# 착지 펼침: 0 에서 탄성 있게 넘쳤다(1.1~1.25) 제 반지름으로 돌아오고, 잔떨림은 사라진다.
	_expect(is_zero_approx(Stage2ArachneWebFxRecipe.open_scale(0.2, 0.0)), "web landing must open from zero")
	var peak := 0.0
	for index in 21:
		peak = maxf(peak, Stage2ArachneWebFxRecipe.open_scale(0.2 * (1.0 - float(index) / 20.0), 0.0))
	_expect(peak > 1.1 and peak < 1.25, "web landing must overshoot elastically (peak %.3f)" % peak)
	_expect(is_equal_approx(Stage2ArachneWebFxRecipe.open_scale(0.0, 0.0), 1.0), "opened web must sit at the gameplay radius")
	_expect(absf(Stage2ArachneWebFxRecipe.open_scale(0.0, 1.0) - 1.0) < 0.001, "settle tremor must decay to the gameplay radius")
	# 비행 덩이는 판정 비행 위치와 같은 자리를 그린다.
	var state: Object = Stage2ArachneBossState.new()
	for age in [0.0, 0.13, 0.29, 0.5, 0.9]:
		var projectile := {"start": Vector2(380.0, 82.0), "target": Vector2(300.0, 700.0), "age": age, "duration": 35.0 / 60.0}
		_expect(
			Stage2ArachneWebFxRecipe.projectile_head(projectile).distance_to(state._get_projectile_pos(projectile)) < 0.01,
			"web bundle must ride the authoritative projectile easing (age %.2f)" % age
		)
	# 착지 뒤 시간은 덫 phase(물리 틱마다 step × 3)에서 잰다.
	_expect(
		is_equal_approx(Stage2ArachneWebFxRecipe.trap_age({"phase": 2.5}, {"phase0": 1.0}), 0.5),
		"trap age must follow the authoritative phase clock"
	)
	var source := FileAccess.get_file_as_string(RECIPE_PATH)
	for forbidden in [
		"randf(", "randi(", "randf_range(", "RandomNumberGenerator", "draw_set_transform(",
		"draw_arc(", "draw_line(", "draw_polyline(", "draw_circle(", "draw_colored_polygon(",
	]:
		_expect(not source.contains(forbidden), "web recipe must not use %s" % forbidden)


func _presentation_view(quality: float) -> Object:
	var view: Object = Stage2ArachneWebFxRecipe.WebView.new()
	view.projectiles = [
		{"start": Vector2(380.0, 82.0), "target": Vector2(300.0, 700.0), "age": 0.48, "duration": 35.0 / 60.0, "golden": true, "rage": false},
		{"start": Vector2(380.0, 82.0), "target": Vector2(520.0, 700.0), "age": 0.2, "duration": 35.0 / 60.0, "golden": false, "rage": true},
	]
	view.traps = [{"pos": PRESENTATION_TRAP_POS, "radius": 50.0, "expand": 0.0, "phase": 1.0, "visual_rotation": 0.4, "golden": false, "rage": false}]
	view.trap_info[PRESENTATION_TRAP_POS] = {"rotation": 0.4, "radius": 50.0, "golden": false, "rage": false, "phase0": 0.9, "warped": false}
	view.bursts = [{"pos": PRESENTATION_TRAP_POS, "age": 0.12, "golden": false, "rage": false}]
	view.rescue_phase = "pull"
	view.rescue_progress = 0.5
	view.boss_anchor = Vector2(380.0, 82.0)
	view.rescue_ball = PRESENTATION_BALL_POS
	view.web_texture = Stage2ArachneWebFxHost.peek_web_texture()
	view.quality = quality
	return view


func _verify_presentation_recipe_draw_and_lod() -> void:
	var probes: Array[RecipeProbe] = []
	for quality in [1.0, 1.0, 0.58]:
		var probe := RecipeProbe.new()
		probe.recipe = Stage2ArachneWebFxRecipe.new()
		probe.view = _presentation_view(quality)
		get_root().add_child(probe)
		probe.queue_redraw()
		probes.append(probe)
	await process_frame
	await process_frame
	var full := probes[0]
	var repeat := probes[1]
	var reduced := probes[2]
	print("[Feedback20DD1ArachneWebRecipe] full=%d/%d repeat=%d/%d lod=%d/%d" % [
		full.body_count, full.glow_count, repeat.body_count, repeat.glow_count, reduced.body_count, reduced.glow_count,
	])
	_expect(full.body_count > 40 and full.glow_count > 40, "every web beat must draw both the MIX body and the ADD glow")
	_expect(
		full.body_count == repeat.body_count and full.glow_count == repeat.glow_count,
		"web presentation must be deterministic for the same state"
	)
	_expect(
		reduced.body_count > 0 and reduced.glow_count > 0
		and reduced.body_count < full.body_count and reduced.glow_count < full.glow_count,
		"default 72 FPS LOD must thin the web presentation without removing it"
	)
	# 덫 기억이 없는 끊김은 쐐기 대신 실 뭉치가 터진다(쐐기 경로가 기억에 묶여 있다).
	var bare := RecipeProbe.new()
	bare.recipe = Stage2ArachneWebFxRecipe.new()
	var bare_view: Object = Stage2ArachneWebFxRecipe.WebView.new()
	bare_view.bursts = [{"pos": PRESENTATION_TRAP_POS, "age": 0.12, "golden": false, "rage": false}]
	bare_view.web_texture = Stage2ArachneWebFxHost.peek_web_texture()
	var torn := RecipeProbe.new()
	torn.recipe = Stage2ArachneWebFxRecipe.new()
	var torn_view: Object = Stage2ArachneWebFxRecipe.WebView.new()
	torn_view.bursts = bare_view.bursts
	torn_view.trap_info[PRESENTATION_TRAP_POS] = {"rotation": 0.4, "radius": 50.0, "golden": false, "rage": false, "phase0": 0.0, "warped": false}
	torn_view.web_texture = bare_view.web_texture
	bare.view = bare_view
	torn.view = torn_view
	get_root().add_child(bare)
	get_root().add_child(torn)
	bare.queue_redraw()
	torn.queue_redraw()
	await process_frame
	await process_frame
	_expect(
		torn.body_count == bare.body_count - 4 + Stage2ArachneWebFxRecipe.TEAR_WEDGES,
		"remembered trap must tear into %d texture wedges (torn=%d bare=%d)" % [Stage2ArachneWebFxRecipe.TEAR_WEDGES, torn.body_count, bare.body_count]
	)
	# 실공묶기가 끝난 뒤 실 조각만 남은 상태도 두 겹 모두 그리고, 창이 지나면 그리지 않는다.
	var shreds := RecipeProbe.new()
	shreds.recipe = Stage2ArachneWebFxRecipe.new()
	var shreds_view: Object = Stage2ArachneWebFxRecipe.WebView.new()
	shreds_view.rescue_burst_pos = PRESENTATION_BALL_POS
	shreds_view.rescue_burst_age = 0.1
	shreds_view.web_texture = bare_view.web_texture
	shreds.view = shreds_view
	var spent := RecipeProbe.new()
	spent.recipe = Stage2ArachneWebFxRecipe.new()
	var spent_view: Object = Stage2ArachneWebFxRecipe.WebView.new()
	spent_view.rescue_burst_pos = PRESENTATION_BALL_POS
	spent_view.rescue_burst_age = Stage2ArachneWebFxRecipe.RESCUE_BURST_SEC
	spent.view = spent_view
	get_root().add_child(shreds)
	get_root().add_child(spent)
	shreds.queue_redraw()
	spent.queue_redraw()
	await process_frame
	await process_frame
	_expect(shreds.body_count > 0 and shreds.glow_count > 0, "strike shreds must draw after the rescue ends")
	_expect(spent.body_count == 0 and spent.glow_count == 0, "strike shreds must stop at the burst window")
	for probe in probes:
		probe.queue_free()
	for probe in [bare, torn, shreds, spent]:
		probe.queue_free()


func _presentation_context(rescue_phase: String, with_actors: bool) -> Dictionary:
	var context := {
		"stage_boss_variant": "arachne",
		"boss_pos": Vector2(315.0, 25.0),
		"boss_draw_pos": Vector2(315.0, 25.0),
		"boss_paddle_size": Vector2(130.0, 52.0),
		"boss_hitbox_height": 52.0,
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
		"player_pos": Vector2(40.0, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"arachne_web_traps": [],
	}
	if with_actors:
		context["arachne_web_trap_projectile"] = {"start": Vector2(380.0, 82.0), "target": Vector2(300.0, 700.0), "age": 0.3, "duration": 35.0 / 60.0, "golden": false, "rage": false}
		context["arachne_rage_projectiles"] = [{"start": Vector2(380.0, 82.0), "target": Vector2(520.0, 700.0), "age": 0.2, "duration": 35.0 / 60.0, "golden": false, "rage": true}]
		context["arachne_web_traps"] = [{"pos": PRESENTATION_TRAP_POS, "radius": 50.0, "remaining": 4.0, "expand": 0.0, "phase": 1.0, "visual_rotation": 0.4, "golden": false, "rage": false}]
		context["arachne_web_break_bursts"] = [{"pos": Vector2(560.0, 690.0), "age": 0.1, "golden": false, "rage": false}]
	if rescue_phase != "":
		context["arachne_web_rescue_active"] = true
		context["arachne_web_rescue_phase"] = rescue_phase
		context["arachne_web_rescue_ball_pos"] = PRESENTATION_BALL_POS
		context["arachne_web_rescue_progress"] = 0.5
	return context


func _draw_presentation(probe: DrawProbe, context: Dictionary) -> void:
	probe.context = context
	probe.queue_redraw()
	await process_frame
	await process_frame
	await process_frame


func _verify_presentation_host_layers_and_rescue() -> void:
	var renderer: Object = Stage2VariantBossRenderer.new()
	renderer.prewarm_assets()
	var probe := DrawProbe.new()
	probe.renderer = renderer
	get_root().add_child(probe)
	await _draw_presentation(probe, _presentation_context("pull", true))
	var status: Dictionary = renderer.get_arachne_web_pipeline_status()
	print("[Feedback20DD1ArachneWebLayers] %s" % str(status))
	_expect(bool(status.get("layers_built", false)), "web host must build the MIX body and ADD glow layers at prewarm")
	_expect(bool(status.get("glow_layer_add", false)), "web glow layer must use the shared shader-less ADD material")
	_expect(int(status.get("projectile_count", 0)) == 2, "web host must draw the main shot and every rage shot")
	_expect(int(status.get("burst_count", 0)) == 1, "web host must draw live break bursts")
	_expect(int(status.get("trap_info_count", 0)) == 1, "web host must remember the live trap for its tear")
	_expect(str(status.get("rescue_phase", "")) == "pull", "Web Rescue phase must reach the host in the same draw")
	_expect(int(status.get("body_drawn", 0)) > 0 and int(status.get("glow_drawn", 0)) > 0, "web host layers must draw in production")
	var tint: Variant = status.get("web_tint", Color.BLACK)
	_expect(
		tint is Color and (tint as Color).r > 0.9 and (tint as Color).g > 0.9 and (tint as Color).b - (tint as Color).r < 0.1,
		"settled web highlight must stay approved silver-white, not cyan"
	)
	var host: Node = renderer.get("_arachne_web_fx_host")
	# 내리치기에서 터진 실 조각은 실공묶기가 끝난 뒤에도 물리 시계로 0.5 s 남는다.
	await _draw_presentation(probe, _presentation_context("strike", false))
	await physics_frame
	await physics_frame
	await _draw_presentation(probe, _presentation_context("", false))
	status = renderer.get_arachne_web_pipeline_status()
	var burst_age := float(status.get("rescue_burst_age", -1.0))
	_expect(str(status.get("rescue_phase", "x")) == "", "ended Web Rescue must clear the host phase")
	_expect(
		burst_age > 0.0 and burst_age < Stage2ArachneWebFxRecipe.RESCUE_BURST_SEC,
		"strike shreds must outlive the rescue on the physics clock (age %.3f)" % burst_age
	)
	_expect(host.visible, "strike shreds must keep the host visible")
	_expect(int(status.get("trap_info_count", 0)) == 1, "vanished trap must stay remembered long enough to tear")
	var linger_frames := int(ceilf(float(Engine.physics_ticks_per_second) * (Stage2ArachneWebFxRecipe.BURST_SEC + 0.2))) + 6
	for _index in linger_frames:
		await physics_frame
	await _draw_presentation(probe, _presentation_context("", false))
	status = renderer.get_arachne_web_pipeline_status()
	_expect(float(status.get("rescue_burst_age", 0.0)) < 0.0, "strike shreds must expire after the burst window")
	_expect(int(status.get("trap_info_count", -1)) == 0, "trap memory must be pruned after the tear window")
	_expect(bool(host.get_view().is_empty()) and not host.visible, "empty web state must hide the host")
	probe.queue_free()
	await process_frame


func _verify_presentation_fallback_route() -> void:
	var renderer: Object = Stage2VariantBossRenderer.new()
	renderer.prewarm_assets()
	_expect("_arachne_web_texture_revert_fixture" in renderer, "renderer must expose the texture revert fixture flag")
	renderer.set("_arachne_web_texture_revert_fixture", true)
	var probe := DrawProbe.new()
	probe.renderer = renderer
	get_root().add_child(probe)
	await _draw_presentation(probe, _presentation_context("hold", true))
	var fallback_view: Object = renderer.get("_web_fallback_view")
	var fallback_recipe: Object = renderer.get("_web_fallback_recipe")
	var status: Dictionary = renderer.get_arachne_web_pipeline_status()
	_expect(fallback_view != null and str(fallback_view.rescue_phase) == "hold", "host-less route must hand Web Rescue to the immediate recipe")
	_expect(fallback_view != null and fallback_view.projectiles.size() == 2, "host-less route must still draw every web shot")
	_expect(fallback_recipe != null and int(fallback_recipe.last_draw_count) > 0, "host-less route must draw the recipe on the boss canvas")
	_expect(str(status.get("rescue_phase", "x")) == "", "host-less route must not leave Web Rescue on the parked host")
	probe.queue_free()
	await process_frame


func _alpha_used_rect(image: Image) -> Rect2i:
	var min_x := image.get_width()
	var min_y := image.get_height()
	var max_x := -1
	var max_y := -1
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			if image.get_pixel(x, y).a <= 16.0 / 255.0:
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	if max_x < min_x or max_y < min_y:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
	quit(1)
