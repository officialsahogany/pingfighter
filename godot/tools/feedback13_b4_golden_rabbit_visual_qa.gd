extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const Stage3ActorRenderer := preload("res://scripts/stages/stage3/stage3_actor_renderer.gd")
const Stage3BossVariantSkillState := preload("res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd")
const Stage3MenheraSkillEffectRenderer := preload("res://scripts/stages/stage3/stage3_menhera_skill_effect_renderer.gd")
const Stage3VariantBossRenderer := preload("res://scripts/stages/stage3/stage3_variant_boss_renderer.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_SIZE := Vector2(760.0, 750.0)
const NORMAL_RABBIT_POS := Vector2(235.0, 320.0)
const GOLDEN_RABBIT_POS := Vector2(525.0, 320.0)
const MUHON_POS := Vector2(380.0, 522.0)
const OUTPUT_DIR := "res://.godot/codex_artifacts/feedback13_b4_golden_rabbit"

var _failed := false


class NoopThreeArgRenderer:
	extends RefCounted

	func draw(_canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2) -> void:
		pass


class NoopPlayfieldRenderer:
	extends RefCounted

	func draw(
		_canvas: CanvasItem,
		_context: Dictionary,
		_shake_offset: Vector2,
		_perf_logger: Object = null
	) -> void:
		pass


class NoopAliceMirrorPresentation:
	extends RefCounted

	func draw_background(_canvas: CanvasItem, _context: Dictionary) -> void:
		pass

	func draw_boss_glow(
		_canvas: CanvasItem,
		_context: Dictionary,
		_shake_offset: Vector2,
		_foreground: bool
	) -> void:
		pass


class RecordingVariantRenderer:
	extends RefCounted

	var delegate: Object = Stage3VariantBossRenderer.new()
	var draw_calls := 0
	var consumed_contexts: Array[Dictionary] = []

	func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
		draw_calls += 1
		consumed_contexts.append(context.duplicate(true))
		delegate.draw(canvas, context, shake_offset)

	func clear_transient_canvas_items() -> void:
		delegate.clear_transient_canvas_items()


class RecordingSkillEffectRenderer:
	extends RefCounted

	var delegate: Object = Stage3MenheraSkillEffectRenderer.new()
	var draw_calls := 0
	var consumed_contexts: Array[Dictionary] = []

	func prewarm_assets() -> void:
		delegate.prewarm_assets()

	func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
		draw_calls += 1
		consumed_contexts.append(context.duplicate(true))
		delegate.draw(canvas, context, shake_offset)

	func clear_transient_canvas_items() -> void:
		delegate.clear_transient_canvas_items()


class CaptureCanvas:
	extends Node2D

	var layout: Dictionary = {}
	var actor_context: Dictionary = {}
	var static_hud_lod := false
	var max_fps := 60
	var actor_renderer: Object = Stage3ActorRenderer.new()
	var variant_recorder: Object = RecordingVariantRenderer.new()
	var skill_recorder: Object = RecordingSkillEffectRenderer.new()

	func _ready() -> void:
		skill_recorder.prewarm_assets()
		actor_renderer.playfield_renderer = NoopPlayfieldRenderer.new()
		actor_renderer.player_renderer = NoopThreeArgRenderer.new()
		actor_renderer.boss_renderer = NoopThreeArgRenderer.new()
		actor_renderer.commando_firearm_renderer = NoopThreeArgRenderer.new()
		actor_renderer.alice_mirror_presentation = NoopAliceMirrorPresentation.new()
		actor_renderer.variant_boss_renderer = variant_recorder
		actor_renderer.skill_effect_renderer = skill_recorder

	func _draw() -> void:
		var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
		var game_size: Vector2 = layout.get("game_size", PLAYFIELD_SIZE)
		var render_scale: float = float(layout.get("render_scale", 1.0))
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("07101d"), true)
		draw_rect(Rect2(game_offset, game_size), Color("111a28"), true)
		draw_rect(Rect2(game_offset, game_size), Color("6f8dab"), false, 3.0)
		_draw_pillar_text(game_offset, game_size)
		draw_set_transform(game_offset, 0.0, Vector2.ONE * render_scale)
		for x in range(0, 761, 95):
			draw_line(Vector2(float(x), 0.0), Vector2(float(x), PLAYFIELD_SIZE.y), Color(0.24, 0.38, 0.52, 0.10), 1.0)
		for y in range(0, 751, 75):
			draw_line(Vector2(0.0, float(y)), Vector2(PLAYFIELD_SIZE.x, float(y)), Color(0.24, 0.38, 0.52, 0.10), 1.0)
		actor_renderer.draw(self, actor_context)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_pillar_text(game_offset: Vector2, game_size: Vector2) -> void:
		var font := ThemeDB.fallback_font
		if font == null:
			return
		var right_x := game_offset.x + game_size.x
		var mode_label := "STATIC HUD LOD / 60 FPS" if static_hud_lod else "HIGH REFRESH LOD / 144 FPS"
		draw_string(font, Vector2(52.0, 135.0), "FEEDBACK13 B4", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 27, Color("f3cf68"))
		draw_string(font, Vector2(52.0, 180.0), mode_label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color("a9d9ff"))
		draw_string(font, Vector2(52.0, 235.0), "PRODUCTION ENTRY", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Color("d8e5f4"))
		draw_string(font, Vector2(52.0, 266.0), "Stage3ActorRenderer.draw", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color("8fb2d4"))
		draw_string(font, Vector2(right_x + 52.0, 135.0), "옥토비탄 황금토끼", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 25, Color("f3cf68"))
		draw_string(font, Vector2(right_x + 52.0, 180.0), "NORMAL / GOLDEN / 무혼", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Color("a9d9ff"))
		draw_string(font, Vector2(right_x + 52.0, 235.0), "Alice state -> shared", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color("d8e5f4"))
		draw_string(font, Vector2(right_x + 52.0, 266.0), "Stage3StarpointState", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color("8fb2d4"))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback13 B4 visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback13 B4 visual QA requires Vulkan")
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		_fail("feedback13 B4 visual QA requires the mobile rendering method")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("failed to create B4 capture directory: %s" % output_dir)
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE), PLAYFIELD_SIZE.x, PLAYFIELD_SIZE.y
	)
	var original_max_fps := Engine.max_fps
	var static_result := await _capture(viewport, layout, true, 60)
	var high_result := await _capture(viewport, layout, false, 144)
	Engine.max_fps = original_max_fps
	BattleRenderQuality.reset_cache_for_test()
	if static_result.is_empty() or high_result.is_empty():
		viewport.queue_free()
		quit(1)
		return

	_verify_result(static_result, true, false)
	_verify_result(high_result, false, true)
	var static_image: Image = static_result.get("image", null)
	var high_image: Image = high_result.get("image", null)
	var static_path := output_dir.path_join("feedback13_b4_golden_rabbit_static_hud_lod_2020x1246.png")
	var high_path := output_dir.path_join("feedback13_b4_golden_rabbit_high_refresh_lod_2020x1246.png")
	if (
		static_image == null
		or high_image == null
		or static_image.save_png(static_path) != OK
		or high_image.save_png(high_path) != OK
	):
		_fail("failed to save B4 golden-rabbit captures")
		viewport.queue_free()
		return
	if _failed:
		viewport.queue_free()
		quit(1)
		return
	print("feedback13_b4_golden_rabbit_visual_qa: production_entry=Stage3ActorRenderer.draw")
	print("feedback13_b4_golden_rabbit_visual_qa: terminal=Stage3VariantBossRenderer+Stage3MenheraSkillEffectRenderer")
	print("feedback13_b4_golden_rabbit_visual_qa: lod=static_hud/high_refresh captures=2")
	print("feedback13_b4_golden_rabbit_visual_qa: output_dir=%s" % output_dir)
	print("feedback13_b4_golden_rabbit_visual_qa: ok")
	viewport.queue_free()
	quit(0)


func _capture(
	viewport: SubViewport,
	layout: Dictionary,
	static_hud_lod: bool,
	max_fps: int
) -> Dictionary:
	Engine.max_fps = max_fps
	BattleRenderQuality.reset_cache_for_test()
	var actor_context := _build_actor_context(layout, static_hud_lod, max_fps)
	if actor_context.is_empty():
		return {}
	var canvas := CaptureCanvas.new()
	canvas.layout = layout
	canvas.actor_context = actor_context
	canvas.static_hud_lod = static_hud_lod
	canvas.max_fps = max_fps
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var result := {
		"image": image,
		"variant_calls": canvas.variant_recorder.draw_calls,
		"skill_calls": canvas.skill_recorder.draw_calls,
		"variant_contexts": canvas.variant_recorder.consumed_contexts.duplicate(true),
		"skill_contexts": canvas.skill_recorder.consumed_contexts.duplicate(true),
		"static_hud_lod": static_hud_lod,
		"high_refresh_lod": BattleRenderQuality.is_high_refresh_lod_active(),
		"normal_pixels": _count_normal_rabbit_pixels(image, layout),
		"golden_pixels": _count_golden_rabbit_pixels(image, layout),
		"muhon_pixels": _count_muhon_pixels(image, layout),
	}
	canvas.actor_renderer.clear_transient_canvas_items()
	viewport.remove_child(canvas)
	canvas.queue_free()
	await process_frame
	return result


func _build_actor_context(layout: Dictionary, static_hud_lod: bool, max_fps: int) -> Dictionary:
	var context := {
		"current_stage": 3,
		"stage_boss_variant": "alice",
		"width": PLAYFIELD_SIZE.x,
		"height": PLAYFIELD_SIZE.y,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_draw_pos": Vector2(330.0, 25.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"boss_paddle_size": Vector2(100.0, 40.0),
		"player_pos": Vector2(302.5, 540.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_pos": Vector2(380.0, 400.0),
		"ball_size": 28.6,
		"dash_snapshot": {"active": true},
		"shake_offset": Vector2.ZERO,
		"game_offset": layout.get("game_offset", Vector2.ZERO),
		"render_scale": float(layout.get("render_scale", 1.0)),
		"pillar_hud_static_lod": static_hud_lod,
		"render_fps": max_fps,
		"selected_character_type": "smasher",
	}
	var proxy := Stage3BossVariantSkillState.new()
	proxy.active_variant = "alice"
	proxy.alice_state.rabbit_active = true
	proxy.alice_state.perched_rabbits = [{
		"offset_x": 0.0,
		"remaining": 1.0,
		"knockback_clock": 1.0,
		"hop_phase": 0.0,
		"taunt_phase": 0.0,
		"size": 18.0,
		"direction": 1,
		"golden": true,
	}]
	proxy.update(1.0 / 60.0, context, {})
	var reward_drops: Array = proxy.get_snapshot().get("stage3_starpoint_drops", [])
	if reward_drops.size() != 1 or str((reward_drops[0] as Dictionary).get("source_type", "")) != "golden_rabbit":
		_fail("B4 capture setup must traverse Alice dash into one golden_rabbit drop")
		return {}

	var alice_state: Object = proxy.alice_state
	var selected_normal: Dictionary = {}
	var selected_golden: Dictionary = {}
	for seed_value in range(1, 65):
		alice_state.rng.seed = seed_value
		alice_state._launch_rabbits(context, {})
		for value in alice_state.rabbit_projectiles:
			var rabbit: Dictionary = value if value is Dictionary else {}
			if bool(rabbit.get("golden", false)) and selected_golden.is_empty():
				selected_golden = rabbit.duplicate(true)
			elif not bool(rabbit.get("golden", false)) and selected_normal.is_empty():
				selected_normal = rabbit.duplicate(true)
		if not selected_normal.is_empty() and not selected_golden.is_empty():
			break
	if selected_normal.is_empty() or selected_golden.is_empty():
		_fail("B4 capture setup must obtain both seeded rabbit outcomes")
		return {}
	selected_normal["pos"] = NORMAL_RABBIT_POS
	selected_normal["vel"] = Vector2.ZERO
	selected_normal["hop_phase"] = 0.0
	selected_normal["size"] = 22.0
	selected_normal["ear_angle"] = -0.12
	selected_golden["pos"] = GOLDEN_RABBIT_POS
	selected_golden["vel"] = Vector2.ZERO
	selected_golden["hop_phase"] = 0.0
	selected_golden["size"] = 22.0
	selected_golden["ear_angle"] = 0.12
	alice_state.rabbit_projectiles = [selected_normal, selected_golden]
	alice_state.rabbit_active = true
	context["dash_snapshot"] = {"active": false}
	context.merge(proxy.get_actor_draw_context(true), true)
	return context


func _verify_result(
	result: Dictionary,
	expected_static_hud_lod: bool,
	expected_high_refresh_lod: bool
) -> void:
	var image: Image = result.get("image", null)
	_expect(image != null and not image.is_empty(), "B4 capture must produce a non-empty image")
	if image == null or image.is_empty():
		return
	_expect(image.get_size() == VIEW_SIZE, "B4 capture must use exact 2020x1246 resolution")
	_expect(bool(result.get("static_hud_lod", false)) == expected_static_hud_lod, "B4 capture must force the requested static HUD LOD state")
	_expect(bool(result.get("high_refresh_lod", false)) == expected_high_refresh_lod, "B4 capture must force the requested high-refresh LOD state")
	_expect(int(result.get("variant_calls", 0)) > 0, "Stage3ActorRenderer must invoke the production variant renderer")
	_expect(int(result.get("skill_calls", 0)) > 0, "Stage3ActorRenderer must invoke the production skill-effect renderer")
	var variant_contexts: Array = result.get("variant_contexts", [])
	var skill_contexts: Array = result.get("skill_contexts", [])
	_expect(not variant_contexts.is_empty() and not skill_contexts.is_empty(), "both production consumers must record the Alice context")
	if not variant_contexts.is_empty():
		var variant_context: Dictionary = variant_contexts.back()
		_expect((variant_context.get("stage3_alice_rabbit_projectiles", []) as Array).size() == 2, "production variant renderer must consume both rabbit branches")
		_expect(bool(variant_context.get("pillar_hud_static_lod", false)) == expected_static_hud_lod, "variant renderer must receive the forced static HUD LOD flag")
	if not skill_contexts.is_empty():
		var skill_context: Dictionary = skill_contexts.back()
		var drops: Array = skill_context.get("stage3_starpoint_drops", [])
		_expect(drops.size() == 1 and str((drops[0] as Dictionary).get("source_type", "")) == "golden_rabbit", "production skill renderer must consume the golden_rabbit Muhon payload")
	var normal_pixels := int(result.get("normal_pixels", 0))
	var golden_pixels := int(result.get("golden_pixels", 0))
	var muhon_pixels := int(result.get("muhon_pixels", 0))
	print("feedback13_b4_golden_rabbit_visual_qa: pixels normal=%d golden=%d muhon=%d static=%s high_refresh=%s" % [normal_pixels, golden_pixels, muhon_pixels, str(expected_static_hud_lod), str(expected_high_refresh_lod)])
	_expect(normal_pixels >= 80, "normal rabbit must retain a visible ivory body")
	_expect(golden_pixels >= 80, "golden rabbit must retain a visibly distinct gold body/halo")
	_expect(muhon_pixels >= 30, "golden-rabbit reward must render as a visible Muhon")


func _count_normal_rabbit_pixels(image: Image, layout: Dictionary) -> int:
	return _count_pixels_near(image, layout, NORMAL_RABBIT_POS, 38.0, "normal")


func _count_golden_rabbit_pixels(image: Image, layout: Dictionary) -> int:
	return _count_pixels_near(image, layout, GOLDEN_RABBIT_POS, 42.0, "golden")


func _count_muhon_pixels(image: Image, layout: Dictionary) -> int:
	return _count_pixels_near(image, layout, MUHON_POS, 52.0, "muhon")


func _count_pixels_near(
	image: Image,
	layout: Dictionary,
	logical_center: Vector2,
	logical_radius: float,
	kind: String
) -> int:
	if image == null or image.is_empty():
		return 0
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var render_scale: float = float(layout.get("render_scale", 1.0))
	var center := game_offset + logical_center * render_scale
	var radius := int(ceil(logical_radius * render_scale))
	var rect := Rect2i(
		Vector2i(int(center.x) - radius, int(center.y) - radius),
		Vector2i(radius * 2 + 1, radius * 2 + 1)
	).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var count := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var color := image.get_pixel(x, y)
			match kind:
				"normal":
					if color.r > 0.82 and color.g > 0.82 and color.b > 0.80:
						count += 1
				"golden":
					if color.r > 0.72 and color.g > 0.52 and color.b < 0.58 and color.r > color.b * 1.35:
						count += 1
				"muhon":
					var pink := color.r > 0.62 and color.b > 0.38 and color.r > color.g * 1.18
					var cyan := color.g > 0.55 and color.b > 0.62 and color.b > color.r * 1.04
					var yellow := color.r > 0.68 and color.g > 0.62 and color.b < 0.48
					if pink or cyan or yellow:
						count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)


func _fail(message: String) -> void:
	_failed = true
	push_error(message)
	quit(1)
