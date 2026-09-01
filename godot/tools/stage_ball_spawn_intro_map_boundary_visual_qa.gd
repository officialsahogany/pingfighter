extends SceneTree

const BattleSceneMatchFlowDriver := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const StageBallSpawnIntro := preload("res://scripts/core/stage_ball_spawn_intro.gd")

const VIEW_SIZE := Vector2i(760, 750)
const DEFAULT_OUTPUT_DIR := "res://.godot/codex_artifacts/z2r_spawn_intro_map_boundary"
const ACTIVE_PIXEL_MIN := 1000


class MapCanvas:
	extends Node2D

	var map_mode := false

	func _draw() -> void:
		if not map_mode:
			draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.025, 0.02, 0.07, 1.0))
			draw_circle(Vector2(380.0, 375.0), 108.0, Color(0.06, 0.10, 0.20, 1.0))
			return
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.035, 0.075, 0.085, 1.0))
		draw_rect(Rect2(24.0, 24.0, 712.0, 702.0), Color(0.11, 0.18, 0.17, 1.0), false, 4.0)
		var nodes := [
			Vector2(380.0, 132.0),
			Vector2(270.0, 252.0),
			Vector2(490.0, 252.0),
			Vector2(220.0, 396.0),
			Vector2(380.0, 396.0),
			Vector2(540.0, 396.0),
			Vector2(300.0, 548.0),
			Vector2(460.0, 548.0),
		]
		for index: int in range(nodes.size() - 1):
			draw_line(nodes[index], nodes[index + 1], Color(0.38, 0.62, 0.54, 0.78), 5.0, true)
		for node_pos: Vector2 in nodes:
			draw_circle(node_pos, 24.0, Color(0.05, 0.10, 0.10, 1.0))
			draw_circle(node_pos, 17.0, Color(0.58, 0.78, 0.48, 1.0))


class FakeTowerFlowOwner:
	extends RefCounted

	var begin_calls := 0

	func begin_vertical_slice(
		_owner: Object,
		_finish_callback: Callable,
		_context: Dictionary = {}
	) -> bool:
		begin_calls += 1
		return true


class FakeRegistry:
	extends RefCounted

	var flow_owner := FakeTowerFlowOwner.new()

	func get_instance(key: String) -> Object:
		return flow_owner if key == "tower_ascent_flow_owner" else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("stage_ball_spawn_intro_map_boundary_visual_qa requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("stage_ball_spawn_intro_map_boundary_visual_qa requires Vulkan")
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		_fail("stage_ball_spawn_intro_map_boundary_visual_qa requires Vulkan mobile")
		return

	var output_dir := ProjectSettings.globalize_path(DEFAULT_OUTPUT_DIR)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("capture directory creation failed: %s" % output_dir)
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := MapCanvas.new()
	viewport.add_child(canvas)
	await _settle_frames(4)
	var inactive_battle := _capture_viewport(viewport)
	if inactive_battle == null:
		_fail("inactive battle capture failed")
		return

	var registry := FakeRegistry.new()
	var intro: Object = StageBallSpawnIntro.new()
	intro.active = true
	intro.overlay_active = true
	intro.elapsed_sec = 0.35
	intro.start_pos = Vector2(380.0, 375.0)
	intro.target_pos = Vector2(380.0, 672.0)
	intro._begin_fx_host(canvas)
	intro._begin_pillar_overlay_host(canvas, registry)
	intro._sync_fx_host_layout({"game_offset": Vector2.ZERO, "render_scale": 1.0})
	intro._sync_fx_host_state({
		"phase": 1,
		"phase_progress": 0.35,
		"visible": true,
		"pos": intro.start_pos,
		"scale": 0.82,
		"alpha": 0.72,
	})
	await _settle_frames(8)
	var active_battle := _capture_viewport(viewport)
	if active_battle == null:
		_fail("active intro capture failed")
		return
	var active_pixels := _count_changed_pixels(inactive_battle, active_battle)
	if active_pixels < ACTIVE_PIXEL_MIN:
		_fail("spawn intro must visibly render before map entry, changed_pixels=%d" % active_pixels)
		return

	var started := BattleSceneMatchFlowDriver.new()._try_start_tower_ascent_vertical_slice(
		registry,
		Callable(),
		canvas
	)
	if not started or registry.flow_owner.begin_calls != 1:
		_fail("production Tower map transition did not start exactly once")
		return
	canvas.map_mode = true
	canvas.queue_redraw()
	await _settle_frames(5)
	var transition_image := _capture_viewport(viewport)
	if transition_image == null:
		_fail("transition capture failed")
		return

	intro.tear_down(false)
	await _settle_frames(4)
	var clean_reference := _capture_viewport(viewport)
	if clean_reference == null:
		_fail("clean map reference capture failed")
		return
	var residual_pixels := _count_changed_pixels(transition_image, clean_reference)
	if residual_pixels != 0:
		_fail("Tower map transition retained spawn-intro pixels=%d" % residual_pixels)
		return

	var transition_path := output_dir.path_join("candidate_node_map_transition.png")
	var clean_path := output_dir.path_join("candidate_node_map_clean_reference.png")
	if transition_image.save_png(transition_path) != OK:
		_fail("transition capture save failed: %s" % transition_path)
		return
	if clean_reference.save_png(clean_path) != OK:
		_fail("clean reference save failed: %s" % clean_path)
		return

	intro.tear_down(true)
	print("stage_ball_spawn_intro_map_boundary_visual_qa: renderer=%s" % RenderingServer.get_current_rendering_method())
	print("stage_ball_spawn_intro_map_boundary_visual_qa: active_pixels=%d residual_pixels=%d" % [active_pixels, residual_pixels])
	print("stage_ball_spawn_intro_map_boundary_visual_qa: transition=%s" % transition_path)
	print("stage_ball_spawn_intro_map_boundary_visual_qa: clean_reference=%s" % clean_path)
	print("stage_ball_spawn_intro_map_boundary_visual_qa: ok")
	quit(0)


func _settle_frames(count: int) -> void:
	for _index: int in range(count):
		await process_frame
	await RenderingServer.frame_post_draw


func _capture_viewport(viewport: SubViewport) -> Image:
	RenderingServer.force_draw(false)
	var texture := viewport.get_texture()
	var image: Image = texture.get_image() if texture != null else null
	if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image


func _count_changed_pixels(first: Image, second: Image) -> int:
	var first_bytes := first.get_data()
	var second_bytes := second.get_data()
	if first_bytes.size() != second_bytes.size():
		return VIEW_SIZE.x * VIEW_SIZE.y
	var changed := 0
	for byte_index: int in range(0, first_bytes.size(), 4):
		if (
			first_bytes[byte_index] != second_bytes[byte_index]
			or first_bytes[byte_index + 1] != second_bytes[byte_index + 1]
			or first_bytes[byte_index + 2] != second_bytes[byte_index + 2]
			or first_bytes[byte_index + 3] != second_bytes[byte_index + 3]
		):
			changed += 1
	return changed


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
