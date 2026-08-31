extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const Stage1PillarSceneDrawer := preload(
	"res://scripts/stages/stage1/stage1_pillar_scene_drawer.gd"
)
const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const SmasherSkillOrbRenderer := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const ORB_CLUSTER_CENTER := Vector2(1010.0, 550.0)
const ORB_RADIUS := 121.0
const ORB_SCALE := 2.2
const SOUL_ID := CommonSkillCatalog.SOUL_SUMMON_ART_ID
const PIXEL_DELTA_MIN := 0.035


class FakeRegistry:
	extends RefCounted

	func get_instance(_key: String) -> Object:
		return null

	func get_cached_instance(_key: String) -> Object:
		return null


class ProductionSoulDurationHudDrawer:
	extends RefCounted

	var pool_ratio := 0.0
	var slot_ready := false
	var cooldown_ratio := 0.0
	var sample_time := 0.75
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
		_time_seconds: float
	) -> void:
		static_hud_lod = bool(context.get("pillar_hud_static_lod", false))
		var orb_context: Dictionary = layout.build_skill_orb_context({
			"selected_character_type": "smasher",
			"pillar_hud_static_lod": static_hud_lod,
			"special_gauge": 100.0,
			"skill_ready_overrides": {SOUL_ID: slot_ready},
			"skill_cooldown_remaining_ratios": {SOUL_ID: cooldown_ratio},
			"skill_duration_pool_fill_ratios": {SOUL_ID: pool_ratio},
			"skill_config_snapshot": {
				"max_slots": 1,
				"equipped_skills": [SOUL_ID],
				"skill_costs": {SOUL_ID: 0.0},
				"skill_colors": {SOUL_ID: CommonSkillCatalog.SOUL_SUMMON_ART_COLOR},
				"cooldown_seconds": {SOUL_ID: 0.0},
			},
		}, null)
		var positions: Array[Vector2] = renderer.get_slot_positions(
			ORB_CLUSTER_CENTER,
			ORB_RADIUS,
			ORB_SCALE,
			orb_context
		)
		if positions.is_empty():
			return
		slot_center = positions[0]
		renderer.draw_orbs(
			canvas,
			ORB_CLUSTER_CENTER,
			ORB_RADIUS,
			sample_time,
			ORB_SCALE,
			orb_context
		)


class CaptureCanvas:
	extends Node2D

	var pool_ratio := 0.0
	var slot_ready := false
	var cooldown_ratio := 0.0
	var scene_drawer: Object = Stage1PillarSceneDrawer.new()
	var hud_drawer := ProductionSoulDurationHudDrawer.new()
	var registry := FakeRegistry.new()

	func _init() -> void:
		scene_drawer.hud_scene_drawer = hud_drawer

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.025, 0.036, 0.057), true)
		for y in range(0, VIEW_SIZE.y, 36):
			draw_rect(
				Rect2(0.0, float(y), float(VIEW_SIZE.x), 18.0),
				Color(0.08, 0.13, 0.18, 0.10),
				true
			)
		hud_drawer.pool_ratio = pool_ratio
		hud_drawer.slot_ready = slot_ready
		hud_drawer.cooldown_ratio = cooldown_ratio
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
		push_error("feedback15 N5 visual QA requires a windowed Vulkan renderer")
		quit(1)
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		push_error("feedback15 N5 visual QA requires the mobile rendering method")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path(
		"res://.godot/codex_artifacts/feedback15_n5_guardian_duration_icon_fill"
	)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("failed to create feedback15 N5 capture directory: %s" % output_dir)
		quit(1)
		return

	var original_max_fps := int(Engine.get("max_fps"))
	Engine.set("max_fps", 144)
	BattleRenderQuality.reset_cache_for_test()
	if not BattleRenderQuality.is_high_refresh_lod_active():
		Engine.set("max_fps", original_max_fps)
		BattleRenderQuality.reset_cache_for_test()
		push_error("feedback15 N5 visual QA failed to force high-refresh HUD LOD")
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)

	# Player-facing captures retain the established generic Ctrl cooldown ring.
	var zero_result := await _capture_case(viewport, 0.0, false, 1.0)
	var fifteen_result := await _capture_case(viewport, 0.15, false, 0.5)
	var ready_result := await _capture_case(viewport, 0.30, true, 0.0)
	# Ring-free analysis probes isolate the new icon layer so the pixel seal can
	# prove bottom anchoring independently of the unchanged radial ring.
	var probe_zero := await _capture_case(viewport, 0.0, false, 0.0)
	var probe_fifteen := await _capture_case(viewport, 0.15, false, 0.0)
	var probe_thirty := await _capture_case(viewport, 0.30, false, 0.0)

	Engine.set("max_fps", original_max_fps)
	BattleRenderQuality.reset_cache_for_test()
	var zero_image: Image = zero_result.get("image", null)
	var fifteen_image: Image = fifteen_result.get("image", null)
	var ready_image: Image = ready_result.get("image", null)
	var probe_zero_image: Image = probe_zero.get("image", null)
	var probe_fifteen_image: Image = probe_fifteen.get("image", null)
	var probe_thirty_image: Image = probe_thirty.get("image", null)
	if (
		zero_image == null
		or fifteen_image == null
		or ready_image == null
		or probe_zero_image == null
		or probe_fifteen_image == null
		or probe_thirty_image == null
	):
		viewport.queue_free()
		quit(1)
		return
	for result: Dictionary in [zero_result, fifteen_result, ready_result]:
		if not bool(result.get("static_hud_lod", false)):
			push_error("feedback15 N5 capture did not traverse the static-LOD pillar scene path")
			viewport.queue_free()
			quit(1)
			return

	var zero_path := output_dir.path_join("feedback15_n5_guardian_fill_00_2020x1246.png")
	var fifteen_path := output_dir.path_join("feedback15_n5_guardian_fill_15_2020x1246.png")
	var ready_path := output_dir.path_join("feedback15_n5_guardian_fill_30_ready_2020x1246.png")
	if (
		zero_image.save_png(zero_path) != OK
		or fifteen_image.save_png(fifteen_path) != OK
		or ready_image.save_png(ready_path) != OK
	):
		push_error("failed to save feedback15 N5 captures")
		viewport.queue_free()
		quit(1)
		return

	var slot_center: Vector2 = zero_result.get("slot_center", Vector2.ZERO)
	for result: Dictionary in [fifteen_result, ready_result, probe_zero, probe_fifteen, probe_thirty]:
		var next_center: Vector2 = result.get("slot_center", Vector2.ZERO)
		if next_center.distance_to(slot_center) > 0.01:
			push_error("feedback15 N5 slot center drifted between captures")
			viewport.queue_free()
			quit(1)
			return

	var fifteen_bounds := _find_changed_bounds(
		probe_zero_image,
		probe_fifteen_image,
		slot_center,
		64.0,
		PIXEL_DELTA_MIN
	)
	var thirty_bounds := _find_changed_bounds(
		probe_zero_image,
		probe_thirty_image,
		slot_center,
		64.0,
		PIXEL_DELTA_MIN
	)
	var fifteen_delta_pixels := int(fifteen_bounds.get("count", 0))
	var thirty_delta_pixels := int(thirty_bounds.get("count", 0))
	if fifteen_delta_pixels < 60 or thirty_delta_pixels <= fifteen_delta_pixels:
		push_error(
			"duration fill did not grow monotonically: 15=%d 30=%d"
			% [fifteen_delta_pixels, thirty_delta_pixels]
		)
		viewport.queue_free()
		quit(1)
		return
	var fifteen_rect: Rect2i = fifteen_bounds.get("rect", Rect2i())
	var thirty_rect: Rect2i = thirty_bounds.get("rect", Rect2i())
	if (
		fifteen_rect.end.y < int(slot_center.y + 38.0)
		or thirty_rect.end.y < int(slot_center.y + 38.0)
		or fifteen_rect.position.y < int(slot_center.y + 30.0)
		or thirty_rect.position.y >= fifteen_rect.position.y
	):
		push_error(
			"duration fill was not bottom anchored/growing upward: 15=%s 30=%s center=%s"
			% [fifteen_rect, thirty_rect, slot_center]
		)
		viewport.queue_free()
		quit(1)
		return
	var ready_contrast_pixels := _count_color_delta(
		fifteen_image,
		ready_image,
		slot_center,
		70.0,
		0.05
	)
	if ready_contrast_pixels < 500:
		push_error("30-percent ready distinction was too weak: %d" % ready_contrast_pixels)
		viewport.queue_free()
		quit(1)
		return

	print("feedback15_n5_guardian_duration_icon_fill_visual_qa: fill15_pixels=%d" % fifteen_delta_pixels)
	print("feedback15_n5_guardian_duration_icon_fill_visual_qa: fill30_pixels=%d" % thirty_delta_pixels)
	print("feedback15_n5_guardian_duration_icon_fill_visual_qa: fill15_bounds=%s" % fifteen_rect)
	print("feedback15_n5_guardian_duration_icon_fill_visual_qa: fill30_bounds=%s" % thirty_rect)
	print("feedback15_n5_guardian_duration_icon_fill_visual_qa: ready_contrast_pixels=%d" % ready_contrast_pixels)
	print("feedback15_n5_guardian_duration_icon_fill_visual_qa: captures=3")
	print("feedback15_n5_guardian_duration_icon_fill_visual_qa: production_path=stage1_pillar_scene_drawer")
	print("feedback15_n5_guardian_duration_icon_fill_visual_qa: high_refresh_static_lod=1")
	print("feedback15_n5_guardian_duration_icon_fill_visual_qa: output_dir=%s" % output_dir)
	print("feedback15_n5_guardian_duration_icon_fill_visual_qa: ok")
	viewport.queue_free()
	quit(0)


func _capture_case(
	viewport: SubViewport,
	pool_ratio: float,
	ready: bool,
	cooldown_ratio: float
) -> Dictionary:
	var canvas := CaptureCanvas.new()
	canvas.pool_ratio = pool_ratio
	canvas.slot_ready = ready
	canvas.cooldown_ratio = cooldown_ratio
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


func _find_changed_bounds(
	first: Image,
	second: Image,
	center: Vector2,
	radius: float,
	delta: float
) -> Dictionary:
	var count := 0
	var min_x := first.get_width()
	var min_y := first.get_height()
	var max_x := -1
	var max_y := -1
	for y in range(int(center.y - radius), int(center.y + radius) + 1):
		for x in range(int(center.x - radius), int(center.x + radius) + 1):
			if Vector2(float(x), float(y)).distance_to(center) > radius:
				continue
			var first_color := first.get_pixel(x, y)
			var second_color := second.get_pixel(x, y)
			var rgb_delta := (
				absf(first_color.r - second_color.r)
				+ absf(first_color.g - second_color.g)
				+ absf(first_color.b - second_color.b)
			)
			if rgb_delta < delta:
				continue
			count += 1
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	var rect := Rect2i()
	if count > 0:
		rect = Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
	return {"count": count, "rect": rect}


func _count_color_delta(
	first: Image,
	second: Image,
	center: Vector2,
	radius: float,
	delta: float
) -> int:
	var count := 0
	for y in range(int(center.y - radius), int(center.y + radius) + 1):
		for x in range(int(center.x - radius), int(center.x + radius) + 1):
			if Vector2(float(x), float(y)).distance_to(center) > radius:
				continue
			var first_color := first.get_pixel(x, y)
			var second_color := second.get_pixel(x, y)
			var rgb_delta := (
				absf(first_color.r - second_color.r)
				+ absf(first_color.g - second_color.g)
				+ absf(first_color.b - second_color.b)
			)
			if rgb_delta >= delta:
				count += 1
	return count
