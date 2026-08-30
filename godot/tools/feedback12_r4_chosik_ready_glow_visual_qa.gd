extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const Stage1PillarSceneDrawer := preload(
	"res://scripts/stages/stage1/stage1_pillar_scene_drawer.gd"
)
const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const SmasherSkillOrbRenderer := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const ORB_CLUSTER_CENTER := Vector2(1010.0, 550.0)
const ORB_RADIUS := 121.0
const ORB_SCALE := 2.2
const GLOW_COMPARE_RADIUS_MIN := 56.0
const GLOW_COMPARE_RADIUS_MAX := 65.0
const GLOW_LUMINANCE_DELTA := 0.006
const TEST_SKILL_ID := "feedback12_r4_ready_probe"


class FakeRegistry:
	extends RefCounted

	func get_instance(_key: String) -> Object:
		return null

	func get_cached_instance(_key: String) -> Object:
		return null


class ProductionReadyGlowHudDrawer:
	extends RefCounted

	var slot_ready := false
	var static_hud_lod := false
	var slot_center := Vector2.ZERO
	var renderer: Object = SmasherSkillOrbRenderer.new()
	var layout: Object = Stage1PillarUiLayout.new()

	func draw(
		canvas: CanvasItem,
		context: Dictionary,
		_registry: Object,
		_states: Dictionary,
		_view_size: Vector2,
		_game_offset: Vector2,
		_game_size: Vector2,
		time_seconds: float
	) -> void:
		static_hud_lod = bool(context.get("pillar_hud_static_lod", false))
		var orb_context: Dictionary = layout.build_skill_orb_context({
			"selected_character_type": "smasher",
			"pillar_hud_static_lod": static_hud_lod,
			"special_gauge": 100.0,
			"skill_ready_overrides": {TEST_SKILL_ID: slot_ready},
			"skill_cooldown_remaining_ratios": {TEST_SKILL_ID: 0.0},
			"skill_config_snapshot": {
				"max_slots": 1,
				"equipped_skills": [TEST_SKILL_ID],
				"skill_costs": {TEST_SKILL_ID: 20.0},
				"skill_colors": {TEST_SKILL_ID: Color(0.27, 0.84, 0.66)},
				"cooldown_seconds": {TEST_SKILL_ID: 0.0},
			},
		}, null)
		var positions: Array[Vector2] = renderer.get_slot_positions(
			ORB_CLUSTER_CENTER,
			ORB_RADIUS,
			ORB_SCALE,
			orb_context
		)
		if not positions.is_empty():
			slot_center = positions[0]
		renderer.draw_orbs(
			canvas,
			ORB_CLUSTER_CENTER,
			ORB_RADIUS,
			time_seconds,
			ORB_SCALE,
			orb_context
		)


class CaptureCanvas:
	extends Node2D

	var slot_ready := false
	var scene_drawer: Object = Stage1PillarSceneDrawer.new()
	var hud_drawer := ProductionReadyGlowHudDrawer.new()
	var registry := FakeRegistry.new()

	func _init() -> void:
		scene_drawer.hud_scene_drawer = hud_drawer

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.035, 0.045, 0.065), true)
		for y in range(0, VIEW_SIZE.y, 36):
			draw_rect(
				Rect2(0.0, float(y), float(VIEW_SIZE.x), 18.0),
				Color(0.10, 0.14, 0.19, 0.11),
				true
			)
		hud_drawer.slot_ready = slot_ready
		scene_drawer.draw_pillar_hud_overlay(
			self,
			{
				"view_size": Vector2(VIEW_SIZE),
				"game_offset": Vector2(630.0, 248.0),
				"game_size": Vector2(760.0, 750.0),
				"width": 760.0,
				"height": 750.0,
				"selected_character_type": "smasher",
			},
			registry,
			{}
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("feedback12 R4 visual QA requires a windowed Vulkan renderer")
		quit(1)
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		push_error("feedback12 R4 visual QA requires the mobile rendering method")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path(
		"res://.godot/codex_artifacts/feedback12_r4_chosik_ready_glow"
	)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("failed to create feedback12 R4 capture directory: %s" % output_dir)
		quit(1)
		return
	var original_max_fps: int = int(Engine.get("max_fps"))
	Engine.set("max_fps", 144)
	BattleRenderQuality.reset_cache_for_test()
	if not BattleRenderQuality.is_high_refresh_lod_active():
		Engine.set("max_fps", original_max_fps)
		BattleRenderQuality.reset_cache_for_test()
		push_error("feedback12 R4 visual QA failed to force high-refresh HUD LOD")
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var unavailable_result: Dictionary = await _capture_case(viewport, false)
	var ready_result: Dictionary = await _capture_case(viewport, true)
	Engine.set("max_fps", original_max_fps)
	BattleRenderQuality.reset_cache_for_test()
	var unavailable: Image = unavailable_result.get("image", null)
	var ready: Image = ready_result.get("image", null)
	if unavailable == null or ready == null:
		viewport.queue_free()
		quit(1)
		return
	if (
		not bool(unavailable_result.get("static_hud_lod", false))
		or not bool(ready_result.get("static_hud_lod", false))
	):
		push_error("feedback12 R4 captures did not traverse the static-LOD pillar scene path")
		viewport.queue_free()
		quit(1)
		return
	var unavailable_path := output_dir.path_join("feedback12_r4_unavailable_2020x1246.png")
	var ready_path := output_dir.path_join("feedback12_r4_ready_2020x1246.png")
	if unavailable.save_png(unavailable_path) != OK or ready.save_png(ready_path) != OK:
		push_error("failed to save feedback12 R4 captures")
		viewport.queue_free()
		quit(1)
		return
	var slot_center: Vector2 = ready_result.get("slot_center", Vector2.ZERO)
	var glow_pixels := _count_ready_glow_pixels(unavailable, ready, slot_center)
	if glow_pixels < 180:
		push_error(
			"static-LOD ready glow pixels were zero or too weak in the outer fill band: %d"
			% glow_pixels
		)
		viewport.queue_free()
		quit(1)
		return
	print("feedback12_r4_chosik_ready_glow_visual_qa: outer_glow_pixels=%d" % glow_pixels)
	print("feedback12_r4_chosik_ready_glow_visual_qa: captures=2")
	print("feedback12_r4_chosik_ready_glow_visual_qa: production_path=stage1_pillar_scene_drawer")
	print("feedback12_r4_chosik_ready_glow_visual_qa: high_refresh_static_lod=1")
	print("feedback12_r4_chosik_ready_glow_visual_qa: output_dir=%s" % output_dir)
	print("feedback12_r4_chosik_ready_glow_visual_qa: ok")
	viewport.queue_free()
	quit(0)


func _capture_case(viewport: SubViewport, ready: bool) -> Dictionary:
	var canvas := CaptureCanvas.new()
	canvas.slot_ready = ready
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var result := {
		"image": image,
		"slot_center": canvas.hud_drawer.slot_center,
		"static_hud_lod": canvas.hud_drawer.static_hud_lod,
	}
	viewport.remove_child(canvas)
	canvas.queue_free()
	await process_frame
	return result


func _count_ready_glow_pixels(unavailable: Image, ready: Image, slot_center: Vector2) -> int:
	var count := 0
	var min_x := int(slot_center.x - GLOW_COMPARE_RADIUS_MAX)
	var max_x := int(slot_center.x + GLOW_COMPARE_RADIUS_MAX)
	var min_y := int(slot_center.y - GLOW_COMPARE_RADIUS_MAX)
	var max_y := int(slot_center.y + GLOW_COMPARE_RADIUS_MAX)
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var distance := Vector2(float(x), float(y)).distance_to(slot_center)
			if distance < GLOW_COMPARE_RADIUS_MIN or distance > GLOW_COMPARE_RADIUS_MAX:
				continue
			if (
				ready.get_pixel(x, y).get_luminance()
				- unavailable.get_pixel(x, y).get_luminance()
				>= GLOW_LUMINANCE_DELTA
			):
				count += 1
	return count
