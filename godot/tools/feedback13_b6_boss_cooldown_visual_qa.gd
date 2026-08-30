extends SceneTree

const BattleEffectsUpdateController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BossSkillCardHudSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const Stage3BossSkillHudRenderer := preload("res://scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd")
const Stage3BossVariantSkillState := preload("res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd")
const Stage3PillarSceneDrawer := preload("res://scripts/stages/stage3/stage3_pillar_scene_drawer.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_RECT := Rect2(Vector2(630.0, 248.0), Vector2(760.0, 750.0))
const NO_CONTACT_FRAMES := 120
const OUTPUT_DIR := "res://.godot/codex_artifacts/feedback13_b6_boss_cooldown"
const STATIC_CAPTURE_NAME := "feedback13_b6_boss_cooldown_static_hud_lod_2020x1246.png"
const HIGH_REFRESH_CAPTURE_NAME := "feedback13_b6_boss_cooldown_high_refresh_lod_2020x1246.png"
const PROGRESS_EPSILON := 0.0001

var _failures: Array[String] = []


class CaptureRegistry:
	extends RefCounted

	var skill_state: Object = null
	var renderer: Object = null

	func get_instance(key: String) -> Object:
		match key:
			"stage3_boss_skill_state":
				return skill_state
			"stage3_boss_skill_hud_renderer":
				return renderer
		return null


class BattleCanvas:
	extends Node2D

	var drawer: Object = null
	var registry: Object = null
	var draw_context: Dictionary = {}
	var rail_rect := Rect2()
	var mode_label := ""
	var progress_label := ""

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("#090d16"))
		draw_rect(Rect2(Vector2.ZERO, Vector2(PLAYFIELD_RECT.position.x, VIEW_SIZE.y)), Color("#121a26"))
		draw_rect(
			Rect2(
				Vector2(PLAYFIELD_RECT.end.x, 0.0),
				Vector2(float(VIEW_SIZE.x) - PLAYFIELD_RECT.end.x, float(VIEW_SIZE.y))
			),
			Color("#121a26")
		)
		draw_rect(PLAYFIELD_RECT, Color("#172233"))
		for line_index in range(1, 4):
			var line_y := PLAYFIELD_RECT.position.y + PLAYFIELD_RECT.size.y * float(line_index) / 4.0
			draw_line(
				Vector2(PLAYFIELD_RECT.position.x, line_y),
				Vector2(PLAYFIELD_RECT.end.x, line_y),
				Color(0.27, 0.42, 0.58, 0.18),
				1.0
			)
		draw_rect(PLAYFIELD_RECT, Color("#6e8cab"), false, 3.0)
		if drawer != null:
			drawer.draw_post_playfield_hud(self, draw_context, registry)
		if rail_rect.has_area():
			draw_rect(rail_rect.grow(6.0), Color(0.96, 0.75, 0.28, 0.76), false, 2.0)
		draw_string(
			ThemeDB.fallback_font,
			Vector2(60.0, 72.0),
			mode_label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			30,
			Color("#e7f0ff")
		)
		draw_string(
			ThemeDB.fallback_font,
			Vector2(60.0, 110.0),
			progress_label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			22,
			Color("#f2cb70")
		)
		draw_string(
			ThemeDB.fallback_font,
			Vector2(60.0, 142.0),
			"PRODUCTION: BattleEffectsUpdateController -> Stage3PillarSceneDrawer",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			18,
			Color("#a9bed8")
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback13 B6 visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback13 B6 visual QA requires Vulkan")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("failed to create B6 capture directory: %s" % output_dir)
		return

	var original_max_fps := Engine.max_fps
	var static_result := await _capture_mode(true, 60)
	var high_result := await _capture_mode(false, 144)
	Engine.max_fps = original_max_fps
	BattleRenderQuality.reset_cache_for_test()
	if static_result.is_empty() or high_result.is_empty():
		quit(1)
		return

	var static_path := output_dir.path_join(STATIC_CAPTURE_NAME)
	var high_path := output_dir.path_join(HIGH_REFRESH_CAPTURE_NAME)
	var static_image: Image = static_result.get("image", null)
	var high_image: Image = high_result.get("image", null)
	_expect(static_image != null and not static_image.is_empty(), "static HUD LOD must produce a Vulkan image")
	_expect(high_image != null and not high_image.is_empty(), "high-refresh LOD must produce a Vulkan image")
	if static_image != null and not static_image.is_empty():
		_expect(static_image.save_png(static_path) == OK, "static HUD LOD capture must save")
	if high_image != null and not high_image.is_empty():
		_expect(high_image.save_png(high_path) == OK, "high-refresh LOD capture must save")

	if _failures.is_empty():
		print(
			"feedback13_b6_boss_cooldown_visual_qa: progress=%s->%s gauge=0 contacts=0 frames=%d changed_pixels=%s/%s"
			% [
				JSON.stringify(static_result.get("before_progress", {})),
				JSON.stringify(static_result.get("after_progress", {})),
				NO_CONTACT_FRAMES,
				static_result.get("changed_pixels", 0),
				high_result.get("changed_pixels", 0),
			]
		)
		print("feedback13_b6_boss_cooldown_visual_qa: production_entry=BattleEffectsUpdateController.update")
		print("feedback13_b6_boss_cooldown_visual_qa: terminal=Stage3PillarSceneDrawer.draw_post_playfield_hud->Stage3BossSkillHudRenderer.draw")
		print("feedback13_b6_boss_cooldown_visual_qa: static_hud_lod=forced high_refresh_lod=forced")
		print("feedback13_b6_boss_cooldown_visual_qa: captures=2")
		print("feedback13_b6_boss_cooldown_visual_qa: output_dir=%s" % output_dir)
		print("feedback13_b6_boss_cooldown_visual_qa: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _capture_mode(static_hud_lod: bool, max_fps: int) -> Dictionary:
	Engine.max_fps = max_fps
	BattleRenderQuality.reset_cache_for_test()
	if static_hud_lod:
		_expect(BattleRenderQuality.is_fps_cap_lod_active(), "60 FPS capture must force the FPS-cap/static HUD LOD")
	else:
		_expect(BattleRenderQuality.is_high_refresh_lod_active(), "144 FPS capture must force high-refresh LOD")

	var controller := BattleEffectsUpdateController.new()
	var state := Stage3BossVariantSkillState.new()
	var renderer := Stage3BossSkillHudRenderer.new()
	var drawer := Stage3PillarSceneDrawer.new()
	state.reset()
	renderer.prewarm_assets()
	var registry := CaptureRegistry.new()
	registry.skill_state = state
	registry.renderer = renderer
	var context := _build_live_context(static_hud_lod, max_fps)
	var deps := {"stage3_boss_skill_state": state}
	controller.update(0.0, context, deps)
	_expect(state.active_variant == "teddy_bear", "production controller must select Teddy through the Stage 3 router")
	var before_hud: Dictionary = state.get_hud_context(null, context)
	var before_progress := _time_progress_map(before_hud)
	var before_remaining := _time_remaining_map(before_hud)
	_expect(float(before_hud.get("stage3_boss_skill_hud_boss_gauge", -1.0)) == 0.0, "no-contact capture must start with zero boss gauge")
	var rail_rect := _build_rail_rect(renderer, before_hud)
	_expect(rail_rect.has_area(), "production Stage 3 card rail must resolve a visible capture rectangle")
	var initial_image := await _render_frame(drawer, registry, context, rail_rect, static_hud_lod, max_fps, before_progress, before_progress, 4)

	for _frame in range(NO_CONTACT_FRAMES):
		controller.update(1.0 / 60.0, context, deps)
	var after_hud: Dictionary = state.get_hud_context(null, context)
	var after_progress := _time_progress_map(after_hud)
	var after_remaining := _time_remaining_map(after_hud)
	_expect(float(after_hud.get("stage3_boss_skill_hud_boss_gauge", -1.0)) == 0.0, "no-contact frames must not synthesize boss gauge")
	for skill_id_value in before_progress.keys():
		var skill_id := str(skill_id_value)
		_expect(
			float(after_progress.get(skill_id, -1.0)) > float(before_progress.get(skill_id, -1.0)) + PROGRESS_EPSILON,
			"%s card progress must advance across no-contact production frames" % skill_id
		)
		_expect(
			float(after_remaining.get(skill_id, -1.0)) < float(before_remaining.get(skill_id, -1.0)) - PROGRESS_EPSILON,
			"%s raw cooldown must decrease across no-contact production frames" % skill_id
		)
	var final_image := await _render_frame(drawer, registry, context, rail_rect, static_hud_lod, max_fps, before_progress, after_progress, 24)
	var changed_pixels := _changed_pixel_count(initial_image, final_image, Rect2i(rail_rect.grow(2.0)))
	_expect(changed_pixels > 8, "production card rail must show visible no-contact cooldown motion under forced LOD")
	return {
		"image": final_image,
		"before_progress": before_progress,
		"after_progress": after_progress,
		"changed_pixels": changed_pixels,
	}


func _build_live_context(static_hud_lod: bool, max_fps: int) -> Dictionary:
	return {
		"current_stage": 3,
		"stage_boss_variant": "teddy_bear",
		"ball_active": true,
		"waiting_for_serve": false,
		"player_score": 0,
		"boss_hit_count": 0,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"player_pos": Vector2(302.5, 680.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_pos": Vector2(380.0, 350.0),
		"ball_vel": Vector2(2.0, 8.0),
		"ball_size": 28.6,
		"dash_snapshot": {"active": false},
		"view_size": Vector2(VIEW_SIZE),
		"game_offset": PLAYFIELD_RECT.position,
		"game_size": PLAYFIELD_RECT.size,
		"width": PLAYFIELD_RECT.size.x,
		"height": PLAYFIELD_RECT.size.y,
		"pillar_hud_static_lod": static_hud_lod,
		"stage3_pillar_hud_static_lod": static_hud_lod,
		"render_fps": max_fps,
		"commando_firearm_panel_rect": Rect2(),
	}


func _build_rail_rect(renderer: Object, hud_context: Dictionary) -> Rect2:
	var entries: Array = hud_context.get("stage3_boss_skill_hud_skills", []).duplicate(false)
	entries.sort_custom(Callable(renderer, "_sort_entries"))
	if entries.is_empty():
		return Rect2()
	var game_offset := PLAYFIELD_RECT.position
	var game_size := PLAYFIELD_RECT.size
	var metrics: Dictionary = renderer.get_debug_card_metrics(game_offset.x)
	var scale_factor := float(metrics.get("scale_factor", 1.0))
	var card_size: Vector2 = metrics.get("card_size", Vector2(38.0, 12.0))
	var card_gap := float(metrics.get("card_gap", 2.0))
	var margin_x := float(metrics.get("margin_x", 3.0))
	var margin_y := float(metrics.get("margin_y", 5.0))
	var total_h := float(entries.size()) * (card_size.y + card_gap) - card_gap
	var card_x := maxf(1.0, game_offset.x - card_size.x - margin_x)
	var start_y := BossSkillCardHudSpec.resolve_stack_start_y(
		game_offset,
		game_size.y,
		total_h,
		margin_y,
		card_x,
		card_size.x,
		scale_factor,
		Rect2()
	)
	return Rect2(Vector2(card_x, start_y), Vector2(card_size.x, total_h))


func _render_frame(
	drawer: Object,
	registry: Object,
	context: Dictionary,
	rail_rect: Rect2,
	static_hud_lod: bool,
	max_fps: int,
	before_progress: Dictionary,
	after_progress: Dictionary,
	wait_frames: int
) -> Image:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := BattleCanvas.new()
	canvas.drawer = drawer
	canvas.registry = registry
	canvas.draw_context = context
	canvas.rail_rect = rail_rect
	canvas.mode_label = (
		"B6 BOSS CARD COOLDOWN / STATIC HUD LOD / 60 FPS"
		if static_hud_lod
		else "B6 BOSS CARD COOLDOWN / HIGH REFRESH LOD / 144 FPS"
	)
	canvas.progress_label = "NO CONTACT %dF / %s -> %s" % [
		NO_CONTACT_FRAMES,
		_compact_progress(before_progress),
		_compact_progress(after_progress),
	]
	viewport.add_child(canvas)
	for _frame in range(wait_frames):
		canvas.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	viewport.remove_child(canvas)
	canvas.queue_free()
	viewport.queue_free()
	await process_frame
	return image


func _time_progress_map(hud_context: Dictionary) -> Dictionary:
	var result := {}
	for value in hud_context.get("stage3_boss_skill_hud_skills", []):
		if value is Dictionary and str((value as Dictionary).get("cooldown_contract", "")) == "time":
			result[str((value as Dictionary).get("id", ""))] = float((value as Dictionary).get("progress", -1.0))
	return result


func _time_remaining_map(hud_context: Dictionary) -> Dictionary:
	var result := {}
	for value in hud_context.get("stage3_boss_skill_hud_skills", []):
		if value is Dictionary and str((value as Dictionary).get("cooldown_contract", "")) == "time":
			result[str((value as Dictionary).get("id", ""))] = float((value as Dictionary).get("cooldown_remaining", -1.0))
	return result


func _compact_progress(progress: Dictionary) -> String:
	var parts: Array[String] = []
	var keys := progress.keys()
	keys.sort()
	for key_value in keys:
		var key := str(key_value)
		parts.append("%s=%.2f" % [key, float(progress.get(key, -1.0))])
	return ", ".join(parts)


func _changed_pixel_count(first: Image, second: Image, region: Rect2i) -> int:
	if first == null or second == null or first.get_size() != second.get_size():
		return 0
	var bounds := Rect2i(Vector2i.ZERO, first.get_size())
	var clipped := region.intersection(bounds)
	var changed := 0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var a := first.get_pixel(x, y)
			var b := second.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.01:
				changed += 1
	return changed


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
