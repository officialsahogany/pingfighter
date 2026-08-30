extends SceneTree

const MythicItemRuntime := preload("res://scripts/items/mythic_item_runtime.gd")
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_RECT := Rect2(Vector2(630.0, 248.0), Vector2(760.0, 750.0))
const OUTPUT_DIR := "res://.godot/codex_artifacts/feedback13_b7_yangui_direction"


class CaptureOwner:
	extends RefCounted

	var special_gauge := 100.0
	var player_pos := Vector2(302.5, 690.0)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var ball_active := false
	var ball_pos := Vector2(380.0, 375.0)
	var ball_vel := Vector2.ZERO
	var ball_radius := 14.3
	var ball_size := 28.6


class CaptureRegistry:
	extends RefCounted

	func get_instance(_key: String) -> Object:
		return null


class BattleCanvas:
	extends Node2D

	var runtime: Object = null
	var static_hud_lod := false
	var max_fps := 60

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("#090d16"))
		draw_rect(PLAYFIELD_RECT, Color("#111a28"))
		for line_index in range(1, 4):
			var line_y := PLAYFIELD_RECT.position.y + PLAYFIELD_RECT.size.y * float(line_index) / 4.0
			draw_line(
				Vector2(PLAYFIELD_RECT.position.x, line_y),
				Vector2(PLAYFIELD_RECT.end.x, line_y),
				Color(0.20, 0.30, 0.42, 0.16),
				1.0
			)
		draw_line(
			Vector2(PLAYFIELD_RECT.get_center().x, PLAYFIELD_RECT.position.y),
			Vector2(PLAYFIELD_RECT.get_center().x, PLAYFIELD_RECT.end.y),
			Color(0.58, 0.74, 0.92, 0.24),
			2.0
		)
		draw_rect(PLAYFIELD_RECT, Color("#6e8cab"), false, 3.0)
		var draw_context := {
			"pillar_hud_static_lod": static_hud_lod,
			"hud_lod_scale": 0.55 if static_hud_lod else 1.0,
			"render_fps": max_fps,
		}
		set_meta("pillar_hud_static_lod", static_hud_lod)
		runtime.draw_field_effects(
			self,
			null,
			PLAYFIELD_RECT.position,
			null,
			null,
			draw_context
		)
		var player_center := PLAYFIELD_RECT.position + Vector2(380.0, 715.0)
		draw_rect(
			Rect2(player_center - Vector2(77.5, 25.0), Vector2(155.0, 50.0)),
			Color("#d6e6ff"),
			false,
			4.0
		)
		var mode_label := "STATIC HUD LOD / 60 FPS" if static_hud_lod else "HIGH REFRESH LOD / 144 FPS"
		draw_string(
			ThemeDB.fallback_font,
			Vector2(PLAYFIELD_RECT.position.x, PLAYFIELD_RECT.position.y - 32.0),
			mode_label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			28,
			Color("#d9e8ff")
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback13 B7 visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback13 B7 visual QA requires Vulkan")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("failed to create B7 capture directory: %s" % output_dir)
		return

	PerkConversionFlags.debug_set_enabled(true)
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var original_max_fps := Engine.max_fps
	var static_result := await _capture(viewport, true, 60)
	var high_result := await _capture(viewport, false, 144)
	Engine.max_fps = original_max_fps
	PerkConversionFlags.debug_set_enabled(false)
	if static_result.is_empty() or high_result.is_empty():
		quit(1)
		return

	var static_path := output_dir.path_join(
		"feedback13_b7_yangui_direction_static_hud_lod_2020x1246.png"
	)
	var high_path := output_dir.path_join(
		"feedback13_b7_yangui_direction_high_refresh_lod_2020x1246.png"
	)
	var static_image: Image = static_result.get("image", null)
	var high_image: Image = high_result.get("image", null)
	if (
		static_image == null
		or high_image == null
		or static_image.save_png(static_path) != OK
		or high_image.save_png(high_path) != OK
	):
		_fail("failed to save B7 Yangui direction captures")
		return
	var static_pixels: Vector2i = static_result.get("side_pixels", Vector2i.ZERO)
	var high_pixels: Vector2i = high_result.get("side_pixels", Vector2i.ZERO)
	if min(static_pixels.x, static_pixels.y, high_pixels.x, high_pixels.y) < 100:
		_fail(
			"both outward waves must remain painted under forced LOD modes: %s/%s"
			% [static_pixels, high_pixels]
		)
		return
	print(
		"feedback13_b7_yangui_direction_visual_qa: side_pixels=%s/%s static_hud_lod=forced high_refresh_lod=forced"
		% [static_pixels, high_pixels]
	)
	print("feedback13_b7_yangui_direction_visual_qa: production_entry=MythicItemRuntime.update->draw_field_effects")
	print("feedback13_b7_yangui_direction_visual_qa: terminal=MythicItemFieldEffectRenderer->YanguiHoechunFieldRenderer")
	print("feedback13_b7_yangui_direction_visual_qa: captures=2")
	print("feedback13_b7_yangui_direction_visual_qa: output_dir=%s" % output_dir)
	print("feedback13_b7_yangui_direction_visual_qa: ok")
	quit(0)


func _capture(viewport: SubViewport, static_hud_lod: bool, max_fps: int) -> Dictionary:
	Engine.max_fps = max_fps
	var runtime := MythicItemRuntime.new()
	while not runtime.prewarm_initialization_step(false, false):
		pass
	var perk_state := RuntimePerkState.new()
	var owner := CaptureOwner.new()
	var registry := CaptureRegistry.new()
	runtime.runtime_perk_state_ref = perk_state
	perk_state.runtime_skill_levels["yangui_hoechun"] = 1
	runtime.yangui_hoechun_runtime.set_test_proc_rolls([0.10])
	perk_state.notify_perk_fusion_skill_used()
	runtime.update(owner, registry, 0.0)
	var before: Dictionary = runtime.yangui_hoechun_runtime.get_draw_context()
	runtime.update(owner, registry, 0.75)
	var after: Dictionary = runtime.yangui_hoechun_runtime.get_draw_context()
	var origin: Vector2 = after.get("origin", Vector2.ZERO)
	var left_delta := float(after.get("left_front_x", origin.x)) - float(before.get("left_front_x", origin.x))
	var right_delta := float(after.get("right_front_x", origin.x)) - float(before.get("right_front_x", origin.x))
	if left_delta >= -0.001 or right_delta <= 0.001:
		_fail("production update must move Yangui fronts outward: %.3f/%.3f" % [left_delta, right_delta])
		return {}

	var canvas := BattleCanvas.new()
	canvas.runtime = runtime
	canvas.static_hud_lod = static_hud_lod
	canvas.max_fps = max_fps
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var side_pixels := _count_side_effect_pixels(image)
	viewport.remove_child(canvas)
	canvas.queue_free()
	await process_frame
	return {
		"image": image,
		"side_pixels": side_pixels,
		"left_delta": left_delta,
		"right_delta": right_delta,
	}


func _count_side_effect_pixels(image: Image) -> Vector2i:
	if image == null:
		return Vector2i.ZERO
	var left_count := 0
	var right_count := 0
	var center_x := int(PLAYFIELD_RECT.get_center().x)
	var start_y := int(PLAYFIELD_RECT.position.y + 510.0)
	var end_y := int(PLAYFIELD_RECT.end.y - 8.0)
	for y in range(start_y, end_y):
		for x in range(int(PLAYFIELD_RECT.position.x + 8.0), int(PLAYFIELD_RECT.end.x - 8.0)):
			var color := image.get_pixel(x, y)
			var is_gold := color.r > 0.38 and color.g > 0.28 and color.b < 0.34
			var is_cyan := color.g > 0.48 and color.b > 0.54 and color.b > color.r * 1.05
			if not is_gold and not is_cyan:
				continue
			if x < center_x:
				left_count += 1
			elif x > center_x:
				right_count += 1
	return Vector2i(left_count, right_count)


func _fail(message: String) -> void:
	PerkConversionFlags.debug_set_enabled(false)
	push_error(message)
	quit(1)
