extends SceneTree

const BattleFeedbackState := preload("res://scripts/effects/battle_feedback_state.gd")
const ViperSkillCoreFlipRuntime := preload("res://scripts/characters/viper_skill_core_flip_runtime.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const GAME_OFFSET := Vector2(630.0, 248.0)
const GAME_SIZE := Vector2(760.0, 750.0)
const FRAME_DELTA := 1.0 / 60.0
const ORIGINAL_DURATION := 14.0 / 60.0
const ORIGINAL_INTENSITY := 6.0
const REMOVED_DURATION := 0.15
const RESTORED_SAMPLE_SEED := 6


class FakeVisibility:
	extends RefCounted

	func get_runtime_skill_level(_deps: Dictionary, _skill_name: String) -> int:
		return 0

	func get_viper_skill_config(_deps: Dictionary) -> Object:
		return null

	func is_skill_equipped(_skill_config: Object, _skill_name: String) -> bool:
		return false

	func get_mythic_item_runtime(_deps: Dictionary) -> Object:
		return null


class FakeScaling:
	extends RefCounted

	func get_core_flip_hit_speed(current_speed: float, _level: int, multiplier: float, minimum: float) -> float:
		return maxf(current_speed * multiplier, minimum)


class FakeAudio:
	extends RefCounted

	var kicks := 0

	func play_core_flip_kick_sound(_deps: Dictionary) -> void:
		kicks += 1


class FakeActionRouter:
	extends RefCounted

	func trigger_feedback(deps: Dictionary, duration: float, intensity: float) -> void:
		var feedback: Object = deps.get("feedback", null)
		if feedback != null and feedback.has_method("max_screen_shake"):
			feedback.max_screen_shake(duration, intensity)

	func award_skill_gold(_deps: Dictionary, _amount: int, _config: Dictionary) -> Dictionary:
		return {}


class FakeCoreFlipRuntime:
	extends RefCounted

	var core_flip_ball_hit := false
	var core_flip_target_center := Vector2.ZERO
	var core_flip_kick_sound_played := false
	var core_flip_kick_dir := 1
	var shadow_was_airborne := false
	var shadow_marshal_delay_frames := 0.0
	var shadow_marshal_delay_from_shadow_step := false
	var shadow_marshal_delay_from_core_flip := false
	var marshal_phantom_allowed := false
	var dark_blade_window := false
	var shadow_starburst_active := false
	var shadow_starburst_pos := Vector2.ZERO
	var shadow_starburst_frame := 0
	var shadow_starburst_timer := 0.0
	var shadow_starburst_is_double := false
	var audio_router := FakeAudio.new()
	var visibility_query := FakeVisibility.new()
	var skill_scaling := FakeScaling.new()
	var runtime_action_router := FakeActionRouter.new()

	func _release_chaos_blackhole_from_hit_result(_deps: Dictionary, _config: Dictionary) -> bool:
		return false

	func _set_shadow_curve(_frames: float, _force: float, _direction: int) -> void:
		pass

	func _open_dark_blade_start_window() -> void:
		dark_blade_window = true

	func _register_ball_hit_pulse(_ball_pos: Vector2, _velocity: Vector2, _deps: Dictionary, _intensity: float, _kind: String) -> bool:
		return true

	func _spawn_marshal_motion_particle(_pos: Vector2, _kind: String, _chance: float, _life: float) -> void:
		pass

	func _spawn_fallback_hit_impact(_ball_pos: Vector2, _velocity: Vector2, _deps: Dictionary, _color: Color, _particle_intensity: float, _scale: float, _explosion_intensity: float) -> void:
		pass

	func _destroy_marshal_impact_objects(_ball_pos: Vector2, _deps: Dictionary) -> void:
		pass

	func _mark_kick_skill_knockback_pending(_deps: Dictionary) -> void:
		pass

	func _mark_kick_guard_speed_reduction_pending() -> void:
		pass

	func _mark_result_released_chaos_hit(result: Dictionary, _released: bool) -> Dictionary:
		return result


class CaptureCanvas:
	extends Node2D

	func _draw() -> void:
		draw_set_transform(GAME_OFFSET, 0.0, Vector2.ONE)
		_draw_playfield()

	func _draw_playfield() -> void:
		draw_rect(Rect2(Vector2.ZERO, GAME_SIZE), Color(0.018, 0.042, 0.082), true)
		for x in range(0, int(GAME_SIZE.x), 20):
			var color := Color(0.12, 0.48, 0.72, 0.68) if x % 40 == 0 else Color(0.07, 0.24, 0.42, 0.48)
			draw_line(Vector2(float(x), 0.0), Vector2(float(x), GAME_SIZE.y), color, 1.0)
		for y in range(0, int(GAME_SIZE.y), 20):
			var color := Color(0.12, 0.48, 0.72, 0.68) if y % 40 == 0 else Color(0.07, 0.24, 0.42, 0.48)
			draw_line(Vector2(0.0, float(y)), Vector2(GAME_SIZE.x, float(y)), color, 1.0)
		draw_circle(Vector2(380.0, 360.0), 46.0, Color(0.95, 0.34, 0.62))
		draw_circle(Vector2(380.0, 360.0), 20.0, Color(1.0, 0.94, 0.72))
		draw_rect(Rect2(Vector2(302.5, 680.0), Vector2(155.0, 50.0)), Color(0.34, 0.92, 1.0), true)


var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var root_window: Window = get_root()
	root_window.size = VIEW_SIZE
	var feedback := BattleFeedbackState.new()
	var hit_result: Dictionary = {}
	var runtime := FakeCoreFlipRuntime.new()
	ViperSkillCoreFlipRuntime._apply_kick_hit(
		runtime,
		hit_result,
		Vector2(380.0, 360.0),
		{
			"ball_pos": Vector2(380.0, 360.0),
			"ball_vel": Vector2(0.0, -8.0),
			"ball_impact_boost": 1.0,
			"player_collision_cooldown": 0.0,
			"width": 760.0,
		},
		{"feedback": feedback},
		{
			"hit_shake_amount": ORIGINAL_DURATION,
			"hit_shake_intensity": ORIGINAL_INTENSITY,
			"hit_motion_count": 0,
			"hit_gold": 30,
		}
	)
	if not hit_result.has("ball_vel"):
		_failures.append("production core-flip hit did not publish a live ball result")
	if not is_equal_approx(feedback.screen_shake, ORIGINAL_DURATION):
		_failures.append("production core-flip hit did not request 14/60 seconds")
	if not is_equal_approx(feedback.get_shake_amplitude(), ORIGINAL_INTENSITY):
		_failures.append("production core-flip hit did not publish the full 6px amplitude")

	var removed_sample_seed: int = _find_visibility_seed()
	if removed_sample_seed < 0:
		_failures.append("could not find a deterministic subpixel counterproof seed")
		removed_sample_seed = 20260902
	seed(RESTORED_SAMPLE_SEED)
	var viewport_container := SubViewportContainer.new()
	viewport_container.size = Vector2(VIEW_SIZE)
	viewport_container.stretch = true
	root_window.add_child(viewport_container)
	var capture_viewport := SubViewport.new()
	capture_viewport.size = VIEW_SIZE
	capture_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport_container.add_child(capture_viewport)
	var canvas := CaptureCanvas.new()
	capture_viewport.add_child(canvas)
	await process_frame
	var offset_one: Vector2 = feedback.get_shake_offset()
	var frame_one: Image = await _capture(capture_viewport, canvas, offset_one)
	feedback.update(FRAME_DELTA, 1)
	var offset_two: Vector2 = feedback.get_shake_offset()
	var frame_two: Image = await _capture(capture_viewport, canvas, offset_two)
	var restored_diff: int = _count_playfield_difference(frame_one, frame_two)
	var paths := _save_frames(frame_one, frame_two)

	var removed_amplitude := ORIGINAL_INTENSITY * REMOVED_DURATION
	seed(removed_sample_seed)
	var legacy_one := Vector2(
		randf_range(-removed_amplitude, removed_amplitude),
		randf_range(-removed_amplitude, removed_amplitude)
	)
	var legacy_two := Vector2(
		randf_range(-removed_amplitude, removed_amplitude),
		randf_range(-removed_amplitude, removed_amplitude)
	)
	var legacy_frame_one: Image = await _capture(capture_viewport, canvas, legacy_one)
	var legacy_frame_two: Image = await _capture(capture_viewport, canvas, legacy_two)
	var removed_diff: int = _count_playfield_difference(legacy_frame_one, legacy_frame_two)

	if restored_diff <= 0:
		_failures.append("restored consecutive core-flip frames had no playfield pixel difference")
	if removed_diff != 0:
		_failures.append("removed 0.9px expression counterproof unexpectedly changed %d pixels" % removed_diff)
	print(
		"screen_shake_envelope_visual_qa: route=ViperSkillCoreFlipRuntime._apply_kick_hit restored_seed=%d offsets=%s,%s restored_diff=%d removed_seed=%d removed_amplitude=%.3f removed_diff=%d captures=%s"
		% [RESTORED_SAMPLE_SEED, offset_one, offset_two, restored_diff, removed_sample_seed, removed_amplitude, removed_diff, paths]
	)

	viewport_container.queue_free()
	await process_frame
	if _failures.is_empty():
		print("screen_shake_envelope_visual_qa: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _find_visibility_seed() -> int:
	for candidate in range(1, 2000000):
		seed(candidate)
		var unit_one := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
		var unit_two := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
		var legacy_one := unit_one * ORIGINAL_INTENSITY * REMOVED_DURATION
		var legacy_two := unit_two * ORIGINAL_INTENSITY * REMOVED_DURATION
		var restored_one := (unit_one * ORIGINAL_INTENSITY).round()
		var restored_two := (unit_two * ORIGINAL_INTENSITY).round()
		if (
			absf(legacy_one.x - legacy_two.x) < 0.01
			and absf(legacy_one.y - legacy_two.y) < 0.01
			and restored_one != restored_two
		):
			return candidate
	return -1


func _capture(viewport: SubViewport, canvas: CaptureCanvas, offset: Vector2) -> Image:
	canvas.position = offset
	canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var captured: Image = viewport.get_texture().get_image()
	return Image.create_from_data(
		captured.get_width(),
		captured.get_height(),
		captured.has_mipmaps(),
		captured.get_format(),
		captured.get_data()
	)


func _count_playfield_difference(first: Image, second: Image) -> int:
	if first == null or second == null or first.is_empty() or second.is_empty():
		return 0
	var left := int(GAME_OFFSET.x) - 12
	var top := int(GAME_OFFSET.y) - 12
	var right := int(GAME_OFFSET.x + GAME_SIZE.x) + 12
	var bottom := int(GAME_OFFSET.y + GAME_SIZE.y) + 12
	var changed := 0
	for y in range(top, bottom):
		for x in range(left, right):
			var a: Color = first.get_pixel(x, y)
			var b: Color = second.get_pixel(x, y)
			var delta := absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
			if delta > 0.04:
				changed += 1
	return changed


func _save_frames(first: Image, second: Image) -> Array[String]:
	var output_dir := _resolve_output_dir()
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_failures.append("could not create capture directory: %s" % output_dir)
		return []
	var paths: Array[String] = [
		output_dir.path_join("01_serin_core_flip_shake_frame.png"),
		output_dir.path_join("02_serin_core_flip_shake_frame.png"),
	]
	if first.save_png(paths[0]) != OK or second.save_png(paths[1]) != OK:
		_failures.append("could not save consecutive Vulkan capture frames")
	return paths


func _resolve_output_dir() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			return ProjectSettings.globalize_path(argument.trim_prefix("--output-dir="))
	return ProjectSettings.globalize_path("res://.godot/codex_captures/screen_shake_envelope_2020x1246")
