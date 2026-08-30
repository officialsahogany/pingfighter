extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const Stage1PillarSceneDrawer := preload(
	"res://scripts/stages/stage1/stage1_pillar_scene_drawer.gd"
)
const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const SmasherSkillOrbRenderer := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")
const SOUL_ICON: Texture2D = preload(
	"res://assets/sprites/skills/soul_summon_art_skill_orb_imagegen_v1.png"
)

const VIEW_SIZE := Vector2i(2020, 1246)
const ORB_CLUSTER_CENTER := Vector2(1010.0, 550.0)
const ORB_RADIUS := 121.0
const ORB_SCALE := 2.2
const COOLDOWN_RADIUS := 55.0
const SOUL_ID := CommonSkillCatalog.SOUL_SUMMON_ART_ID
const SKILL_IDS := [
	SOUL_ID,
	"feedback14_h4_peer_1",
	"feedback14_h4_peer_2",
	"feedback14_h4_peer_3",
	"feedback14_h4_peer_4",
]


class FakeRegistry:
	extends RefCounted

	func get_instance(_key: String) -> Object:
		return null

	func get_cached_instance(_key: String) -> Object:
		return null


class ProductionSoulSlotHudDrawer:
	extends RefCounted

	var slot_ready := false
	var cooldown_ratio := 0.0
	var sample_time := 0.0
	var static_hud_lod := false
	var slot_centers: Array[Vector2] = []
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
		var ready_overrides: Dictionary = {}
		var cooldown_ratios: Dictionary = {}
		var skill_costs: Dictionary = {}
		var skill_colors: Dictionary = {}
		var cooldown_seconds: Dictionary = {}
		var skill_icons: Dictionary = {}
		for skill_id: String in SKILL_IDS:
			ready_overrides[skill_id] = slot_ready
			cooldown_ratios[skill_id] = cooldown_ratio
			skill_costs[skill_id] = 0.0
			skill_colors[skill_id] = CommonSkillCatalog.SOUL_SUMMON_ART_COLOR
			cooldown_seconds[skill_id] = 0.0
			skill_icons[skill_id] = SOUL_ICON
		var orb_context: Dictionary = layout.build_skill_orb_context({
			"selected_character_type": "smasher",
			"pillar_hud_static_lod": static_hud_lod,
			"special_gauge": 100.0,
			"skill_icons": skill_icons,
			"skill_ready_overrides": ready_overrides,
			"skill_cooldown_remaining_ratios": cooldown_ratios,
			"skill_config_snapshot": {
				"max_slots": SKILL_IDS.size(),
				"equipped_skills": SKILL_IDS.duplicate(),
				"skill_costs": skill_costs,
				"skill_colors": skill_colors,
				"cooldown_seconds": cooldown_seconds,
			},
		}, null)
		var positions: Array[Vector2] = renderer.get_slot_positions(
			ORB_CLUSTER_CENTER,
			ORB_RADIUS,
			ORB_SCALE,
			orb_context
		)
		slot_centers = positions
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
	var cooling_result: Dictionary = await _capture_case(viewport, false, 0.72, 0.83)
	Engine.set("max_fps", original_max_fps)
	BattleRenderQuality.reset_cache_for_test()
	var blocked: Image = blocked_result.get("image", null)
	var ready: Image = ready_result.get("image", null)
	var ctrl_cooling: Image = cooling_result.get("image", null)
	if blocked == null or ready == null or ctrl_cooling == null:
		viewport.queue_free()
		quit(1)
		return
	if (
		not bool(blocked_result.get("static_hud_lod", false))
		or not bool(ready_result.get("static_hud_lod", false))
		or not bool(cooling_result.get("static_hud_lod", false))
	):
		push_error("feedback12 R5 captures did not traverse the static-LOD pillar scene path")
		viewport.queue_free()
		quit(1)
		return
	var blocked_path := output_dir.path_join("feedback12_r5_blocked_29_999_2020x1246.png")
	var ready_path := output_dir.path_join("feedback12_r5_ready_30_000_2020x1246.png")
	var cooling_path := output_dir.path_join(
		"feedback14_h4_uniform_cooldown_rings_2020x1246.png"
	)
	if (
		blocked.save_png(blocked_path) != OK
		or ready.save_png(ready_path) != OK
		or ctrl_cooling.save_png(cooling_path) != OK
	):
		push_error("failed to save feedback12 R5 captures")
		viewport.queue_free()
		quit(1)
		return
	var slot_centers: Array = cooling_result.get("slot_centers", [])
	if slot_centers.size() != SKILL_IDS.size():
		push_error(
			"uniform-ring capture expected %d slot centers, got %d"
			% [SKILL_IDS.size(), slot_centers.size()]
		)
		viewport.queue_free()
		quit(1)
		return
	var soul_slot_center: Vector2 = slot_centers[0]
	var ready_contrast_pixels := _count_luminance_advantage(
		blocked,
		ready,
		soul_slot_center,
		52.0,
		0.08
	)
	var cooling_delta_pixels := 0
	var ring_pixel_counts: Array[int] = []
	var min_ring_pixels := 2147483647
	var max_ring_pixels := 0
	for slot_center_value: Variant in slot_centers:
		var slot_center: Vector2 = slot_center_value
		cooling_delta_pixels += _count_color_delta(
			blocked,
			ctrl_cooling,
			slot_center,
			67.0,
			0.045
		)
		var ring_pixels := _count_cooldown_ring_pixels(
			ctrl_cooling,
			slot_center,
			COOLDOWN_RADIUS - 6.0,
			COOLDOWN_RADIUS + 8.0
		)
		ring_pixel_counts.append(ring_pixels)
		min_ring_pixels = mini(min_ring_pixels, ring_pixels)
		max_ring_pixels = maxi(max_ring_pixels, ring_pixels)
	if ready_contrast_pixels < 850:
		push_error("30-percent ready contrast was too weak: %d pixels" % ready_contrast_pixels)
		viewport.queue_free()
		quit(1)
		return
	if cooling_delta_pixels < 1000:
		push_error("Ctrl cooldown rings were not visually distinct: %d pixels" % cooling_delta_pixels)
		viewport.queue_free()
		quit(1)
		return
	var allowed_ring_spread := maxi(24, int(ceil(float(max_ring_pixels) * 0.15)))
	if min_ring_pixels < 500 or max_ring_pixels - min_ring_pixels > allowed_ring_spread:
		push_error(
			"Soul/peer cooldown rings diverged: counts=%s allowed_spread=%d"
			% [ring_pixel_counts, allowed_ring_spread]
		)
		viewport.queue_free()
		quit(1)
		return
	print("feedback12_r5_soul_slot_state_visual_qa: ready_contrast_pixels=%d" % ready_contrast_pixels)
	print("feedback12_r5_soul_slot_state_visual_qa: cooling_delta_pixels=%d" % cooling_delta_pixels)
	print("feedback12_r5_soul_slot_state_visual_qa: uniform_ring_pixel_counts=%s" % [ring_pixel_counts])
	print("feedback12_r5_soul_slot_state_visual_qa: uniform_ring_slots=5")
	print("feedback12_r5_soul_slot_state_visual_qa: captures=3")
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
	sample_time: float
) -> Dictionary:
	var canvas := CaptureCanvas.new()
	canvas.slot_ready = ready
	canvas.cooldown_ratio = cooldown_ratio
	canvas.sample_time = sample_time
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var result := {
		"image": image,
		"slot_centers": canvas.hud_drawer.slot_centers.duplicate(),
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


func _count_cooldown_ring_pixels(
	image: Image,
	slot_center: Vector2,
	inner_radius: float,
	outer_radius: float
) -> int:
	var count := 0
	for y in range(int(slot_center.y - outer_radius), int(slot_center.y + outer_radius) + 1):
		for x in range(int(slot_center.x - outer_radius), int(slot_center.x + outer_radius) + 1):
			var distance := Vector2(float(x), float(y)).distance_to(slot_center)
			if distance < inner_radius or distance > outer_radius:
				continue
			var color := image.get_pixel(x, y)
			if (
				color.b >= 0.72
				and color.g >= 0.68
				and color.r >= 0.42
				and color.b - color.r >= 0.12
				and color.g - color.r >= 0.08
			):
				count += 1
	return count
