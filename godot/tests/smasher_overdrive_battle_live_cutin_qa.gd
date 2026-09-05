extends SceneTree

const CAPTURE_PATH := "res://.tmp/smasher_overdrive_battle_live_half_cutin_qa.png"


class FakeInputReader:
	extends RefCounted

	func get_snapshot() -> Dictionary:
		return {"secondary_action_pressed": true, "power_smash_direction": 1}


class PresenterProbe:
	extends RefCounted

	var inner: Object = null
	var calls := 0

	func draw_if_active(
		canvas: CanvasItem,
		registry: Object,
		module_getter: Callable,
		view_size: Vector2,
		perf_logger: Object = null
	) -> void:
		calls += 1
		inner.draw_if_active(canvas, registry, module_getter, view_size, perf_logger)


class CutinHostProbe:
	extends RefCounted

	var inner: Object = null
	var draw_calls := 0

	func draw_smasher_overdrive_cutin(canvas: CanvasItem, state: Object, view_size: Vector2) -> void:
		draw_calls += 1
		inner.draw_smasher_overdrive_cutin(canvas, state, view_size)

	func compute_smasher_overdrive_slide_px(progress: float, view_width: float) -> float:
		return float(inner.compute_smasher_overdrive_slide_px(progress, view_width))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var selection_state: Node = get_root().get_node_or_null("GameSelectionState")
	if selection_state != null:
		selection_state.set_stage(1)
		selection_state.set_league_mode("champion")
		selection_state.request_skip_battle_logo_once()
	var scene_error: Error = change_scene_to_file("res://scenes/main.tscn")
	if scene_error != OK:
		push_error("failed to open the live battle scene")
		quit(1)
		return
	var owner: Node = await _wait_for_live_battle()
	if owner == null:
		push_error("live battle did not become ready for the cut-in probe")
		quit(1)
		return
	var registry: Object = owner.get("gameplay_modules")
	var frame_controller: Object = registry.get_instance("battle_scene_frame_controller")
	var presenter_probe := PresenterProbe.new()
	presenter_probe.inner = frame_controller.get("_drive_cutin_presenter")
	frame_controller.set("_drive_cutin_presenter", presenter_probe)
	var skill_config: Object = registry.get_instance("smasher_skill_config")
	if not skill_config.equipped_skills.has("smasher_overdrive"):
		skill_config.equipped_skills.append("smasher_overdrive")
	var overdrive_state: Object = registry.get_instance("smasher_overdrive_state")
	var power_state: Object = registry.get_instance("smasher_power_smash_state")
	power_state.reset()
	var launch_result: Dictionary = overdrive_state.try_launch_on_player_hit(
		Vector2(5.0, -10.0),
		{
			"ball_active": true,
			"special_gauge": 500.0,
			"current_msec": Time.get_ticks_msec(),
			"selected_character_type": "smasher",
		},
		{
			"input_reader": FakeInputReader.new(),
			"skill_config": skill_config,
			"skill_state": registry.get_instance("smasher_skill_state"),
			"power_state": power_state,
			"audio": registry.get_instance("game_audio"),
			"smasher_magnum_grip_state": registry.get_instance("smasher_magnum_grip_state"),
			"smasher_wheel_state": registry.get_instance("smasher_wheel_state"),
		}
	)
	if not bool(launch_result.get("launched", false)):
		push_error("live battle setup failed to launch Smasher Overdrive")
		quit(1)
		return
	var cached_overdrive: Variant = registry.get_cached_instance("smasher_overdrive_state")
	var cached_cutin_host: Variant = registry.get_cached_instance("skill_cutin_overlay_host")
	var cutin_host_probe := CutinHostProbe.new()
	cutin_host_probe.inner = cached_cutin_host
	registry.cache.instance_cache["res://scripts/hud/skill_cutin_overlay_host.gd"] = cutin_host_probe
	var overlay_frame: Object = registry.get_instance("battle_scene_overlay_frame_controller")
	print("live half cut-in diagnostics: same_state=%s freeze=%s cutin=%s host=%s blocking=%s" % [
		is_same(cached_overdrive, overdrive_state),
		power_state.is_freeze_active(),
		overdrive_state.is_partial_cutin_active(),
		cached_cutin_host != null,
		overlay_frame.has_blocking_activity(Callable(owner, "_get_module")),
	])
	owner.queue_redraw()
	await create_timer(0.36).timeout
	await RenderingServer.frame_post_draw
	if not overdrive_state.is_partial_cutin_active():
		push_error("live battle lifecycle cleared the Smasher Overdrive half cut-in before capture")
		quit(1)
		return
	var cutin_progress: float = overdrive_state.cutin_state.get_progress()
	if cutin_progress <= 0.10:
		push_error("live effects dependency path did not advance the Smasher Overdrive half cut-in")
		quit(1)
		return
	print("live half cut-in presenter calls: %d; host draw calls: %d; progress=%.3f" % [
		presenter_probe.calls,
		cutin_host_probe.draw_calls,
		cutin_progress,
	])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tmp"))
	var active_image: Image = get_root().get_texture().get_image()
	var save_error: Error = active_image.save_png(CAPTURE_PATH)
	if save_error != OK:
		push_error("failed to save the live-battle half cut-in capture")
		quit(1)
		return
	overdrive_state.reset_round()
	owner.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var baseline_image: Image = get_root().get_texture().get_image()
	var changed_ratio := _measure_upper_left_change_ratio(active_image, baseline_image)
	print("live half cut-in upper-left changed sample ratio: %.3f" % changed_ratio)
	if changed_ratio < 0.08:
		push_error("live viewport pixels do not prove that the Smasher Overdrive half cut-in rendered")
		quit(1)
		return
	print("smasher_overdrive_battle_live_cutin_qa: ok")
	print(ProjectSettings.globalize_path(CAPTURE_PATH))
	frame_controller.set("_drive_cutin_presenter", presenter_probe.inner)
	registry.cache.instance_cache["res://scripts/hud/skill_cutin_overlay_host.gd"] = cached_cutin_host
	power_state.reset()
	owner.queue_free()
	await process_frame
	presenter_probe.inner = null
	cutin_host_probe.inner = null
	presenter_probe = null
	cutin_host_probe = null
	active_image = null
	baseline_image = null
	call_deferred("_quit_successfully")


func _quit_successfully() -> void:
	for _frame_index in range(4):
		await process_frame
	await create_timer(0.10).timeout
	quit(0)


func _wait_for_live_battle() -> Node:
	var deadline_msec: int = Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < deadline_msec:
		var owner: Node = current_scene
		if (
			owner != null
			and owner.has_method("_is_boot_warmup_finished")
			and bool(owner._is_boot_warmup_finished())
			and owner.has_method("_is_battle_initialized")
			and bool(owner._is_battle_initialized())
			and owner.has_method("_is_mobile_touch_scene_ready")
			and bool(owner._is_mobile_touch_scene_ready())
		):
			return owner
		await process_frame
	return null


func _measure_upper_left_change_ratio(active_image: Image, baseline_image: Image) -> float:
	if active_image == null or baseline_image == null or active_image.get_size() != baseline_image.get_size():
		return 0.0
	var changed_samples := 0
	var sample_count := 0
	var sample_width := maxi(1, int(float(active_image.get_width()) * 0.38))
	var sample_height := maxi(1, int(float(active_image.get_height()) * 0.55))
	for y in range(0, sample_height, 4):
		for x in range(0, sample_width, 4):
			var active_color: Color = active_image.get_pixel(x, y)
			var baseline_color: Color = baseline_image.get_pixel(x, y)
			var color_delta := (
				absf(active_color.r - baseline_color.r)
				+ absf(active_color.g - baseline_color.g)
				+ absf(active_color.b - baseline_color.b)
			)
			if color_delta >= 0.15:
				changed_samples += 1
			sample_count += 1
	return float(changed_samples) / float(maxi(1, sample_count))
