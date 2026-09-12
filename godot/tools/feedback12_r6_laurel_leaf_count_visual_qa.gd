extends SceneTree

const LaurelLeafShieldState := preload(
	"res://scripts/characters/laurel_leaf_shield_state.gd"
)
const BattlePlayfieldEffectsDrawer := preload(
	"res://scripts/core/battle_playfield_effects_drawer.gd"
)

const VIEW_SIZE := Vector2i(2020, 1246)
const SHIELD_CENTER := Vector2(1010.0, 623.0)
const CAPTURE_CASES := [
	{"rank": 1, "logical": 1, "display": 1, "max_fps": 0, "static_hud_lod": false, "suffix": "standard"},
	{"rank": 2, "logical": 2, "display": 2, "max_fps": 0, "static_hud_lod": false, "suffix": "standard"},
	{"rank": 3, "logical": 3, "display": 3, "max_fps": 0, "static_hud_lod": false, "suffix": "standard"},
	{"rank": 3, "logical": 3, "display": 3, "max_fps": 60, "static_hud_lod": true, "suffix": "static_hud_lod"},
	{"rank": 3, "logical": 3, "display": 3, "max_fps": 144, "static_hud_lod": false, "suffix": "high_refresh_lod"},
]
# 팔엽금강(sacred_laurel) 8장은 금색 팔레트를 유지해야 한다 (오엽호신 잎만 초록).
const SACRED_CASE := {"rank": 8, "logical": 8, "sacred": 8, "display": 8, "max_fps": 0, "static_hud_lod": false, "suffix": "sacred_gold"}


class CaptureRegistry:
	extends RefCounted

	var shield_state: Object

	func _init(new_shield_state: Object) -> void:
		shield_state = new_shield_state

	func get_instance(key: String) -> Object:
		if key == "laurel_leaf_shield_state":
			return shield_state
		return null


class CaptureCanvas:
	extends Node2D

	var logical_leaf_count := 1
	var sacred_leaf_count := 0
	var static_hud_lod := false
	var state: Object = null
	var registry: Object = null
	var effects_drawer: Object = BattlePlayfieldEffectsDrawer.new()

	func _ready() -> void:
		seed(0x6A17E1)
		state = LaurelLeafShieldState.new()
		state.activate(logical_leaf_count, sacred_leaf_count)
		state.owner_center = SHIELD_CENTER
		registry = CaptureRegistry.new(state)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.025, 0.035, 0.055), true)
		for y in range(0, VIEW_SIZE.y, 42):
			draw_rect(
				Rect2(0.0, float(y), float(VIEW_SIZE.x), 20.0),
				Color(0.09, 0.12, 0.17, 0.09),
				true
			)
		draw_circle(SHIELD_CENTER, 76.0, Color(0.08, 0.10, 0.14, 0.96))
		effects_drawer.draw_laurel_leaf_shield(
			self,
			registry,
			Vector2.ZERO,
			{"pillar_hud_static_lod": static_hud_lod}
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("feedback12 R6 visual QA requires a windowed Vulkan renderer")
		quit(1)
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		push_error("feedback12 R6 visual QA requires the mobile rendering method")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path(
		"res://.godot/codex_artifacts/feedback12_r6_laurel_leaf_count"
	)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("failed to create feedback12 R6 capture directory: %s" % output_dir)
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var original_max_fps := Engine.max_fps
	var leaf_pixel_counts: Array[int] = []
	for case_value in CAPTURE_CASES:
		var case_data: Dictionary = case_value
		Engine.max_fps = int(case_data.get("max_fps", 0))
		var image := await _capture_case(
			viewport,
			int(case_data.get("logical", 0)),
			bool(case_data.get("static_hud_lod", false))
		)
		if image == null:
			Engine.max_fps = original_max_fps
			viewport.queue_free()
			quit(1)
			return
		var display_count := int(case_data.get("display", 0))
		var capture_path := output_dir.path_join(
			"feedback13_b1_rank_%d_leaves_%d_%s_2020x1246.png" % [
				int(case_data.get("rank", 0)),
				display_count,
				str(case_data.get("suffix", "standard")),
			]
		)
		if image.save_png(capture_path) != OK:
			Engine.max_fps = original_max_fps
			push_error("failed to save feedback12 R6 capture: %s" % capture_path)
			viewport.queue_free()
			quit(1)
			return
		leaf_pixel_counts.append(_count_leaf_pixels(image))
	Engine.max_fps = int(SACRED_CASE.get("max_fps", 0))
	var sacred_image := await _capture_case(
		viewport,
		int(SACRED_CASE.get("logical", 0)),
		bool(SACRED_CASE.get("static_hud_lod", false)),
		int(SACRED_CASE.get("sacred", 0))
	)
	Engine.max_fps = original_max_fps
	if sacred_image == null:
		viewport.queue_free()
		quit(1)
		return
	var sacred_capture_path := output_dir.path_join(
		"feedback13_b1_rank_%d_leaves_%d_%s_2020x1246.png" % [
			int(SACRED_CASE.get("rank", 0)),
			int(SACRED_CASE.get("display", 0)),
			str(SACRED_CASE.get("suffix", "sacred_gold")),
		]
	)
	if sacred_image.save_png(sacred_capture_path) != OK:
		push_error("failed to save feedback12 R6 sacred capture: %s" % sacred_capture_path)
		viewport.queue_free()
		quit(1)
		return
	var sacred_gold_pixels := _count_gold_pixels(sacred_image)
	var sacred_green_pixels := _count_leaf_pixels(sacred_image)
	if sacred_gold_pixels <= leaf_pixel_counts[2] or sacred_green_pixels > 0:
		push_error("Sacred Laurel 8 leaves must render gold, not green: gold=%d green=%d" % [sacred_gold_pixels, sacred_green_pixels])
		viewport.queue_free()
		quit(1)
		return
	if (
		leaf_pixel_counts.size() != 5
		or leaf_pixel_counts[1] <= leaf_pixel_counts[0] * 1.35
		or leaf_pixel_counts[2] <= leaf_pixel_counts[1] * 1.18
		or leaf_pixel_counts[3] <= 0
		or leaf_pixel_counts[4] <= 0
	):
		push_error("Laurel 1/2/3 presentation did not produce increasing leaf silhouettes: %s" % str(leaf_pixel_counts))
		viewport.queue_free()
		quit(1)
		return
	print("feedback12_r6_laurel_leaf_count_visual_qa: leaf_pixels=%s" % str(leaf_pixel_counts))
	print("feedback12_r6_laurel_leaf_count_visual_qa: sacred_gold_pixels=%d sacred_green_pixels=%d" % [sacred_gold_pixels, sacred_green_pixels])
	print("feedback12_r6_laurel_leaf_count_visual_qa: lod=static_hud/high_refresh")
	print("feedback12_r6_laurel_leaf_count_visual_qa: captures=6")
	print("feedback12_r6_laurel_leaf_count_visual_qa: output_dir=%s" % output_dir)
	print("feedback12_r6_laurel_leaf_count_visual_qa: ok")
	viewport.queue_free()
	quit(0)


func _capture_case(
	viewport: SubViewport,
	logical_leaf_count: int,
	static_hud_lod: bool,
	sacred_leaf_count: int = 0
) -> Image:
	var canvas := CaptureCanvas.new()
	canvas.logical_leaf_count = logical_leaf_count
	canvas.sacred_leaf_count = sacred_leaf_count
	canvas.static_hud_lod = static_hud_lod
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	viewport.remove_child(canvas)
	canvas.queue_free()
	await process_frame
	return image


func _count_gold_pixels(image: Image) -> int:
	var count := 0
	for y in range(int(SHIELD_CENTER.y - 95.0), int(SHIELD_CENTER.y + 95.0) + 1):
		for x in range(int(SHIELD_CENTER.x - 245.0), int(SHIELD_CENTER.x + 245.0) + 1):
			var color := image.get_pixel(x, y)
			if (
				color.r >= 0.24
				and color.g >= 0.16
				and color.r >= color.b * 1.45
				and color.g >= color.b * 1.18
			):
				count += 1
	return count


func _count_leaf_pixels(image: Image) -> int:
	var count := 0
	for y in range(int(SHIELD_CENTER.y - 95.0), int(SHIELD_CENTER.y + 95.0) + 1):
		for x in range(int(SHIELD_CENTER.x - 245.0), int(SHIELD_CENTER.x + 245.0) + 1):
			var color := image.get_pixel(x, y)
			if (
				color.g >= 0.30
				and color.g >= color.r * 1.25
				and color.g >= color.b * 1.45
			):
				count += 1
	return count
