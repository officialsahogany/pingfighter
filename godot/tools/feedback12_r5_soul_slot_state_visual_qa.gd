extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const Stage1PillarSceneDrawer := preload(
	"res://scripts/stages/stage1/stage1_pillar_scene_drawer.gd"
)
const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const SmasherSkillOrbRenderer := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")
const SmasherSkillOrbCooldownRenderer := preload(
	"res://scripts/hud/smasher_skill_orb_cooldown_renderer.gd"
)

const VIEW_SIZE := Vector2i(2020, 1246)
const ORB_CLUSTER_CENTER := Vector2(1010.0, 550.0)
const ORB_RADIUS := 121.0
const ORB_SCALE := 2.2
const COOLDOWN_RADIUS := 55.0
const SOUL_ID := CommonSkillCatalog.SOUL_SUMMON_ART_ID
const FILL_ONLY_STYLE := "filled_recovery"


class FakeRegistry:
	extends RefCounted

	func get_instance(_key: String) -> Object:
		return null

	func get_cached_instance(_key: String) -> Object:
		return null


class FillOnlyCooldownRenderer:
	extends SmasherSkillOrbCooldownRenderer

	func _draw_filled_recovery_halo(
		_canvas: CanvasItem,
		_center: Vector2,
		_radius: float,
		_end_angle: float,
		_time_seconds: float,
		_phase_offset: float,
		_skill_color: Color,
		_static_hud_lod: bool
	) -> void:
		pass


class ProductionSoulSlotHudDrawer:
	extends RefCounted

	var slot_ready := false
	var cooldown_ratio := 0.0
	var sample_time := 0.0
	var suppress_cooling_halo := false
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
			"skill_cooldown_visual_styles": {SOUL_ID: FILL_ONLY_STYLE},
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
		if not positions.is_empty():
			slot_center = positions[0]
		if suppress_cooling_halo:
			renderer.slot_renderer.cooldown_renderer = FillOnlyCooldownRenderer.new()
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

	var slot_ready := false
	var cooldown_ratio := 0.0
	var sample_time := 0.0
	var suppress_cooling_halo := false
	var scene_drawer: Object = Stage1PillarSceneDrawer.new()
	var hud_drawer := ProductionSoulSlotHudDrawer.new()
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
		hud_drawer.slot_ready = slot_ready
		hud_drawer.cooldown_ratio = cooldown_ratio
		hud_drawer.sample_time = sample_time
		hud_drawer.suppress_cooling_halo = suppress_cooling_halo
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
		push_error("feedback12 R5 visual QA requires a windowed Vulkan renderer")
		quit(1)
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		push_error("feedback12 R5 visual QA requires the mobile rendering method")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path(
		"res://.godot/codex_artifacts/feedback12_r5_soul_slot_state"
	)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("failed to create feedback12 R5 capture directory: %s" % output_dir)
		quit(1)
		return
	var original_max_fps: int = int(Engine.get("max_fps"))
	Engine.set("max_fps", 144)
	BattleRenderQuality.reset_cache_for_test()
	if not BattleRenderQuality.is_high_refresh_lod_active():
		Engine.set("max_fps", original_max_fps)
		BattleRenderQuality.reset_cache_for_test()
		push_error("feedback12 R5 visual QA failed to force high-refresh HUD LOD")
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var blocked_result: Dictionary = await _capture_case(viewport, false, 0.000033, 0.25)
	var ready_result: Dictionary = await _capture_case(viewport, true, 0.0, 1.37)
	var cooling_fill_only_result: Dictionary = await _capture_case(
		viewport,
		false,
		0.72,
		0.83,
		true
	)
	var cooling_result: Dictionary = await _capture_case(viewport, false, 0.72, 0.83)
	Engine.set("max_fps", original_max_fps)
	BattleRenderQuality.reset_cache_for_test()
	var blocked: Image = blocked_result.get("image", null)
	var ready: Image = ready_result.get("image", null)
	var cooling_fill_only: Image = cooling_fill_only_result.get("image", null)
	var ctrl_cooling: Image = cooling_result.get("image", null)
	if blocked == null or ready == null or cooling_fill_only == null or ctrl_cooling == null:
		viewport.queue_free()
		quit(1)
		return
	if (
		not bool(blocked_result.get("static_hud_lod", false))
		or not bool(ready_result.get("static_hud_lod", false))
		or not bool(cooling_fill_only_result.get("static_hud_lod", false))
		or not bool(cooling_result.get("static_hud_lod", false))
	):
		push_error("feedback12 R5 captures did not traverse the static-LOD pillar scene path")
		viewport.queue_free()
		quit(1)
		return
	var blocked_path := output_dir.path_join("feedback12_r5_blocked_29_999_2020x1246.png")
	var ready_path := output_dir.path_join("feedback12_r5_ready_30_000_2020x1246.png")
	var cooling_fill_only_path := output_dir.path_join(
		"feedback12_r5_ctrl_cooling_fill_only_2020x1246.png"
	)
	var cooling_path := output_dir.path_join("feedback12_r5_ctrl_cooling_2020x1246.png")
	if (
		blocked.save_png(blocked_path) != OK
		or ready.save_png(ready_path) != OK
		or cooling_fill_only.save_png(cooling_fill_only_path) != OK
		or ctrl_cooling.save_png(cooling_path) != OK
	):
		push_error("failed to save feedback12 R5 captures")
		viewport.queue_free()
		quit(1)
		return
	var slot_center: Vector2 = cooling_result.get("slot_center", Vector2.ZERO)
	var ready_contrast_pixels := _count_luminance_advantage(
		blocked,
		ready,
		slot_center,
		52.0,
		0.08
	)
	var cooling_delta_pixels := _count_color_delta(
		blocked,
		ctrl_cooling,
		slot_center,
		67.0,
		0.045
	)
	var cooling_halo_pixels := _count_ctrl_cooling_halo_pixels(
		cooling_fill_only,
		ctrl_cooling,
		slot_center,
		COOLDOWN_RADIUS,
		0.72
	)
	if ready_contrast_pixels < 850:
		push_error("30-percent ready contrast was too weak: %d pixels" % ready_contrast_pixels)
		viewport.queue_free()
		quit(1)
		return
	if cooling_delta_pixels < 260:
		push_error("Ctrl filled-recovery state was not visually distinct: %d pixels" % cooling_delta_pixels)
		viewport.queue_free()
		quit(1)
		return
	if cooling_halo_pixels < 3:
		push_error(
			"static-LOD Ctrl cooling halo pixels were zero or too weak: %d"
			% cooling_halo_pixels
		)
		viewport.queue_free()
		quit(1)
		return
	print("feedback12_r5_soul_slot_state_visual_qa: ready_contrast_pixels=%d" % ready_contrast_pixels)
	print("feedback12_r5_soul_slot_state_visual_qa: cooling_delta_pixels=%d" % cooling_delta_pixels)
	print("feedback12_r5_soul_slot_state_visual_qa: cooling_halo_pixels=%d" % cooling_halo_pixels)
	print("feedback12_r5_soul_slot_state_visual_qa: captures=4")
	print("feedback12_r5_soul_slot_state_visual_qa: production_path=stage1_pillar_scene_drawer")
	print("feedback12_r5_soul_slot_state_visual_qa: high_refresh_static_lod=1")
	print("feedback12_r5_soul_slot_state_visual_qa: output_dir=%s" % output_dir)
	print("feedback12_r5_soul_slot_state_visual_qa: ok")
	viewport.queue_free()
	quit(0)


func _capture_case(
	viewport: SubViewport,
	ready: bool,
	cooldown_ratio: float,
	sample_time: float,
	suppress_cooling_halo: bool = false
) -> Dictionary:
	var canvas := CaptureCanvas.new()
	canvas.slot_ready = ready
	canvas.cooldown_ratio = cooldown_ratio
	canvas.sample_time = sample_time
	canvas.suppress_cooling_halo = suppress_cooling_halo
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


func _count_luminance_advantage(
	darker: Image,
	brighter: Image,
	center: Vector2,
	radius: float,
	delta: float
) -> int:
	var count := 0
	for y in range(int(center.y - radius), int(center.y + radius) + 1):
		for x in range(int(center.x - radius), int(center.x + radius) + 1):
			if Vector2(float(x), float(y)).distance_to(center) > radius:
				continue
			if brighter.get_pixel(x, y).get_luminance() - darker.get_pixel(x, y).get_luminance() >= delta:
				count += 1
	return count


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


func _count_ctrl_cooling_halo_pixels(
	fill_only: Image,
	cooling: Image,
	slot_center: Vector2,
	radius: float,
	cooldown_ratio: float
) -> int:
	var end_angle := -PI * 0.5 + TAU * clampf(cooldown_ratio, 0.0, 1.0)
	var light_center := slot_center + Vector2.from_angle(end_angle - 0.08) * radius * 0.62
	var sample_radius := 5.0
	var count := 0
	for y in range(int(light_center.y - sample_radius), int(light_center.y + sample_radius) + 1):
		for x in range(int(light_center.x - sample_radius), int(light_center.x + sample_radius) + 1):
			if Vector2(float(x), float(y)).distance_to(light_center) > sample_radius:
				continue
			var fill_only_color := fill_only.get_pixel(x, y)
			var cooling_color := cooling.get_pixel(x, y)
			if (
				cooling_color.get_luminance() >= 0.45
				and cooling_color.get_luminance() - fill_only_color.get_luminance() >= 0.08
			):
				count += 1
	return count
