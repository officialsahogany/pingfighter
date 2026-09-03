extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const DefeatContinueAmbientRenderer := preload("res://scripts/core/defeat_continue_ambient_renderer.gd")
const DefeatContinueSceneRenderer := preload("res://scripts/core/defeat_continue_scene_renderer.gd")
const DefeatContinueGemRenderer := preload("res://scripts/core/defeat_continue_gem_renderer.gd")
const DefeatContinueVisualProjection := preload("res://scripts/core/defeat_continue_visual_projection.gd")
const DefeatContinueUiRenderer := preload("res://scripts/core/defeat_continue_ui_renderer.gd")
const DefeatContinueTransitionController := preload("res://scripts/core/defeat_continue_transition_controller.gd")
const DefeatContinueCinematicState := preload("res://scripts/core/defeat_continue_cinematic_state.gd")

const BUTTON_SIZE := DefeatContinueVisualProjection.BUTTON_SIZE
const GEM_COUNT := 3
const GEM_SHATTER_DURATION_SEC := DefeatContinueGemRenderer.GEM_SHATTER_DURATION_SEC
const REVEAL_DURATION_SEC := 1.05
const CONFIRM_SHAKE_DURATION_SEC := DefeatContinueVisualProjection.CONFIRM_SHAKE_DURATION_SEC
const CONFIRM_SHATTER_START_SEC := DefeatContinueVisualProjection.CONFIRM_SHATTER_START_SEC
const CONFIRM_SHATTER_DURATION_SEC := DefeatContinueVisualProjection.CONFIRM_SHATTER_DURATION_SEC
const CONFIRM_WHITEOUT_START_SEC := DefeatContinueVisualProjection.CONFIRM_WHITEOUT_START_SEC
const CONFIRM_RESET_TIME_SEC := DefeatContinueVisualProjection.CONFIRM_RESET_TIME_SEC
const CONFIRM_FADEBACK_END_SEC := DefeatContinueVisualProjection.CONFIRM_FADEBACK_END_SEC
const REVIVAL_FALLBACK_VIEW_SIZE := Vector2(1280.0, 720.0)
const IMPACT_FLASH_DURATION_SEC := DefeatContinueVisualProjection.IMPACT_FLASH_DURATION_SEC
const IMPACT_RING_DURATION_SEC := DefeatContinueVisualProjection.IMPACT_RING_DURATION_SEC
const IMPACT_SHAKE_DURATION_SEC := DefeatContinueVisualProjection.IMPACT_SHAKE_DURATION_SEC
const IMPACT_BEAM_DURATION_SEC := DefeatContinueVisualProjection.IMPACT_BEAM_DURATION_SEC
const IMPACT_CHROMA_DURATION_SEC := DefeatContinueVisualProjection.IMPACT_CHROMA_DURATION_SEC
const CHANCE_GEM_FULL_TEXTURE_PATH := BattleCoreTexturePaths.CHANCE_GEM_FULL_TEXTURE_PATH
const CHANCE_GEM_BROKEN_TEXTURE_PATH := BattleCoreTexturePaths.CHANCE_GEM_BROKEN_TEXTURE_PATH
const CHANCE_GEM_SHATTER_SHEET_TEXTURE_PATH := BattleCoreTexturePaths.CHANCE_GEM_SHATTER_SHEET_TEXTURE_PATH
const DEFEAT_CONTINUE_BACKDROP_TEXTURE_PATH := DefeatContinueSceneRenderer.DEFEAT_CONTINUE_BACKDROP_TEXTURE_PATH

var active: bool = false
var remaining_gems: int = 0
var max_gems: int = GEM_COUNT
var elapsed_sec: float = 0.0
var reveal_elapsed: float = 0.0
var _pending_continue_callback: Callable = Callable()
var _pending_consume_callback: Callable = Callable()
var _pending_owner: Object = null
var _pending_registry: Object = null
var _prewarm_assets_step_index: int = 0
var _gem_renderer := DefeatContinueGemRenderer.new()
var _transition_controller := DefeatContinueTransitionController.new()
var _cinematic_state := DefeatContinueCinematicState.new()


func show(owner: Object, registry: Object, continue_callback: Callable) -> bool:
	return _show_internal(owner, registry, continue_callback, Callable())


func show_with_consume(owner: Object, registry: Object, continue_callback: Callable, consume_callback: Callable) -> bool:
	return _show_internal(owner, registry, continue_callback, consume_callback)


func _show_internal(owner: Object, registry: Object, continue_callback: Callable, consume_callback: Callable) -> bool:
	prewarm_assets()
	_pending_owner = owner
	_pending_registry = registry
	_pending_continue_callback = continue_callback
	_pending_consume_callback = consume_callback
	max_gems = _read_int(owner, "chance_gems_max", GEM_COUNT)
	max_gems = clampi(max_gems, 1, GEM_COUNT)
	remaining_gems = clampi(_read_int(owner, "chance_gems_count", max_gems), 0, max_gems)
	elapsed_sec = 0.0
	reveal_elapsed = 0.0
	_cinematic_state.reset(remaining_gems)
	active = true
	_transition_controller.bind(owner, registry)
	_queue_redraw(owner)
	return true


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass
	_prewarm_liveliness_effects()
	DefeatContinueTransitionController.prewarm_assets()


func prewarm_assets_step() -> bool:
	var paths := _get_texture_paths()
	if _prewarm_assets_step_index >= paths.size():
		_prewarm_assets_step_index = 0
		_prewarm_liveliness_effects()
		DefeatContinueTransitionController.prewarm_assets()
		return true
	var path := str(paths[_prewarm_assets_step_index])
	ProjectResourceLoader.load_imported_texture(
		path,
		"Missing defeat continue texture at %s",
		"Failed to load defeat continue texture at %s"
	)
	_prewarm_assets_step_index += 1
	if _prewarm_assets_step_index >= paths.size():
		_prewarm_assets_step_index = 0
		_prewarm_liveliness_effects()
		DefeatContinueTransitionController.prewarm_assets()
		return true
	return false


func prewarm_assets_threaded_step() -> bool:
	var paths := _get_texture_paths()
	if _prewarm_assets_step_index >= paths.size():
		_prewarm_assets_step_index = 0
		_prewarm_liveliness_effects()
		DefeatContinueTransitionController.prewarm_assets()
		return true
	var path := str(paths[_prewarm_assets_step_index])
	var result := ProjectResourceLoader.prewarm_texture_threaded_step(
		path,
		"Missing defeat continue texture at %s",
		"Failed to load defeat continue texture at %s",
		ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_MSEC,
		ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_POLLS,
		false,
		true
	)
	if not bool(result.get("done", true)):
		return false
	_prewarm_assets_step_index += 1
	if _prewarm_assets_step_index >= paths.size():
		_prewarm_assets_step_index = 0
		_prewarm_liveliness_effects()
		DefeatContinueTransitionController.prewarm_assets()
		return true
	return false


func are_assets_ready() -> bool:
	return (
		DefeatContinueSceneRenderer.get_cached_backdrop_texture() != null
		and _gem_renderer.get_cached_gem_texture(false) != null
		and _gem_renderer.get_cached_gem_texture(true) != null
		and _gem_renderer.get_cached_gem_shatter_texture() != null
		and ProjectResourceLoader.get_cached_texture(DefeatContinueUiRenderer.HANJI_BAND_TEXTURE_PATH) != null
		and ProjectResourceLoader.get_cached_texture(DefeatContinueUiRenderer.SELECT_BUTTON_TEXTURE_PATH) != null
	)


func is_active() -> bool:
	return active


func reset() -> void:
	_transition_controller.reset()
	active = false
	remaining_gems = 0
	max_gems = GEM_COUNT
	elapsed_sec = 0.0
	reveal_elapsed = 0.0
	_pending_continue_callback = Callable()
	_pending_consume_callback = Callable()
	_pending_owner = null
	_pending_registry = null
	_cinematic_state.reset()


func update(delta: float) -> void:
	if not active:
		return
	var safe_delta: float = maxf(0.0, delta)
	elapsed_sec += safe_delta
	reveal_elapsed = minf(REVEAL_DURATION_SEC, reveal_elapsed + safe_delta)
	if _cinematic_state.is_consuming():
		var events := _cinematic_state.advance(safe_delta)
		_handle_cinematic_events(events)
		if _cinematic_state.should_update_revival():
			_transition_controller.update_revival(safe_delta, _get_revival_view_size(_pending_owner))
		if _cinematic_state.should_close(_transition_controller.is_revival_active()):
			reset()
			return
	_sync_transition_fx(_get_owner_view_size(_pending_owner))
	_transition_controller.sync_color_restore(_get_revival_view_size(_pending_owner))


func get_reveal_progress() -> float:
	return _ease_out_cubic(clampf(reveal_elapsed / REVEAL_DURATION_SEC, 0.0, 1.0))


func get_confirm_elapsed() -> float:
	return _cinematic_state.confirm_elapsed


func get_whiteout_alpha() -> float:
	return _cinematic_state.get_whiteout_alpha()


func get_impact_flash_alpha() -> float:
	return _cinematic_state.get_impact_flash_alpha()


func get_impact_shake_offset() -> Vector2:
	return _cinematic_state.get_impact_shake_offset()


func get_chroma_split_strength() -> float:
	return _cinematic_state.get_chroma_split_strength()


func get_impact_light_beam_alpha() -> float:
	return _cinematic_state.get_light_beam_alpha()


func get_pre_shatter_charge_strength() -> float:
	return _cinematic_state.get_pre_shatter_charge()


func get_pre_shatter_crack_strength() -> float:
	return _cinematic_state.get_pre_shatter_crack()


func is_consuming_continue() -> bool:
	return active and _cinematic_state.is_consuming()


func is_revival_beat_active() -> bool:
	return _transition_controller.is_revival_active()


func get_revival_beat_status() -> Dictionary:
	return _transition_controller.get_revival_status()


func get_ambient_divine_status(view_size: Vector2) -> Dictionary:
	return DefeatContinueAmbientRenderer.get_status(
		active,
		_cinematic_state.has_reset_fired(),
		elapsed_sec,
		_get_ambient_consume_boost(),
		view_size
	)


func blocks_battle_physics() -> bool:
	return active and (not _cinematic_state.has_reset_fired() or _transition_controller.is_revival_active())


func handle_input(event: InputEvent, owner: Object, _registry: Object, view_size: Vector2) -> bool:
	if not active:
		return false
	if not blocks_battle_physics():
		return false
	if _is_confirm_event(event, view_size):
		_begin_continue_cinematic(owner)
		return true
	return true


func draw(canvas: CanvasItem, owner: Object, registry: Object, view_size: Vector2) -> void:
	if canvas == null or not active:
		return
	if _cinematic_state.has_reset_fired():
		_transition_controller.draw_revival(canvas, view_size)
		DefeatContinueSceneRenderer.draw_whiteout(
			canvas,
			view_size,
			_cinematic_state.get_whiteout_alpha(),
			_cinematic_state.confirm_elapsed,
			CONFIRM_WHITEOUT_START_SEC,
			CONFIRM_RESET_TIME_SEC
		)
		return
	var pulse: float = 0.5 + 0.5 * sin(elapsed_sec * TAU * 1.35)
	var reveal := get_reveal_progress()
	# Hwangyeokjeon presentation: jade ghost-light is the only cool accent;
	# aged brass and ink replace the previous cyan portal/HUD language.
	var accent := Color(0.30, 0.66, 0.56, 0.92)
	var gold := Color(0.76, 0.61, 0.34, 0.94)

	DefeatContinueSceneRenderer.draw_scene_backdrop(canvas, view_size)
	DefeatContinueSceneRenderer.draw_entry_reveal_glow(
		canvas,
		view_size,
		reveal,
		reveal_elapsed,
		REVEAL_DURATION_SEC,
		accent
	)
	DefeatContinueSceneRenderer.draw_boss_portal_figure(
		canvas,
		owner,
		registry,
		view_size,
		pulse,
		elapsed_sec
	)
	DefeatContinueAmbientRenderer.draw_ambient_divine_motion(
		canvas,
		view_size,
		elapsed_sec,
		get_ambient_divine_status(view_size)
	)
	var is_present := _cinematic_state.is_present()
	var status_mode := DefeatContinueUiRenderer.resolve_status_mode(
		is_present,
		_cinematic_state.is_shatter_window_active(),
		_cinematic_state.has_shatter_completed()
	)
	DefeatContinueUiRenderer.draw_header_and_status(
		canvas,
		view_size,
		pulse,
		accent,
		status_mode
	)

	_sync_transition_fx(view_size)
	var visual_remaining := _cinematic_state.get_visual_remaining_gems(remaining_gems)
	var breaking_index := _cinematic_state.get_breaking_gem_index(max_gems, remaining_gems)
	_gem_renderer.sync_gauge_state(
		max_gems,
		visual_remaining,
		breaking_index,
		_cinematic_state.is_shatter_window_active(),
		pulse,
		_cinematic_state.confirm_elapsed,
		_cinematic_state.get_confirm_shake_offset(breaking_index, breaking_index),
		_cinematic_state.get_shatter_progress()
	)
	_gem_renderer.sync_impact_state(
		_cinematic_state.get_pre_shatter_charge(),
		_cinematic_state.get_pre_shatter_crack(),
		_cinematic_state.get_chroma_split_strength(),
		_cinematic_state.get_impact_flash_alpha(),
		_cinematic_state.get_impact_ring_progress(),
		_cinematic_state.get_impact_ring_alpha(),
		_cinematic_state.get_light_beam_alpha(),
		_cinematic_state.get_impact_shake_offset()
	)
	_gem_renderer.draw_gem_sequence(canvas, view_size, accent)

	DefeatContinueUiRenderer.draw_footer(
		canvas,
		view_size,
		visual_remaining,
		is_present,
		pulse,
		accent,
		gold
	)
	DefeatContinueSceneRenderer.draw_reveal_veil(canvas, view_size, reveal)
	DefeatContinueSceneRenderer.draw_whiteout(
		canvas,
		view_size,
		_cinematic_state.get_whiteout_alpha(),
		_cinematic_state.confirm_elapsed,
		CONFIRM_WHITEOUT_START_SEC,
		CONFIRM_RESET_TIME_SEC
	)


func _get_ambient_consume_boost() -> float:
	if not _cinematic_state.is_consuming():
		return 0.0
	var build := clampf(_cinematic_state.confirm_elapsed / maxf(CONFIRM_SHATTER_START_SEC, 0.001), 0.0, 1.0)
	var whiteout_damp := 1.0 - clampf(_cinematic_state.get_whiteout_alpha(), 0.0, 1.0)
	return 0.22 * _ease_in_out_cubic(build) * whiteout_damp


func _get_boss_victory_source_rect(texture: Texture2D, stage_id: int, frame_index: int) -> Rect2:
	return DefeatContinueSceneRenderer.get_boss_victory_source_rect(texture, stage_id, frame_index)


func _get_texture_paths() -> Array:
	return [
		DEFEAT_CONTINUE_BACKDROP_TEXTURE_PATH,
		CHANCE_GEM_FULL_TEXTURE_PATH,
		CHANCE_GEM_BROKEN_TEXTURE_PATH,
		CHANCE_GEM_SHATTER_SHEET_TEXTURE_PATH,
		DefeatContinueUiRenderer.HANJI_BAND_TEXTURE_PATH,
		DefeatContinueUiRenderer.SELECT_BUTTON_TEXTURE_PATH,
	]


func _prewarm_liveliness_effects() -> void:
	DefeatContinueSceneRenderer.prewarm_liveliness_effects()


func _sync_transition_fx(view_size: Vector2) -> void:
	var consumed: int = max_gems - _cinematic_state.get_visual_remaining_gems(remaining_gems)
	var is_breaking := active and consumed > 0 and _cinematic_state.is_shatter_window_active()
	_transition_controller.sync_shatter(
		view_size,
		is_breaking,
		_get_consumed_gem_center(view_size, consumed),
		_cinematic_state.get_shatter_progress(),
		GEM_SHATTER_DURATION_SEC
	)


func _get_consumed_gem_center(view_size: Vector2, consumed: int) -> Vector2:
	return DefeatContinueVisualProjection.get_consumed_gem_center(view_size, consumed, max_gems)


func _get_owner_view_size(owner: Object) -> Vector2:
	if owner is CanvasItem:
		var canvas_item := owner as CanvasItem
		if canvas_item.is_inside_tree() and canvas_item.get_viewport() != null:
			return canvas_item.get_viewport_rect().size
	if owner is Node:
		var node := owner as Node
		if node.is_inside_tree() and node.get_viewport() != null:
			return node.get_viewport().get_visible_rect().size
	return Vector2.ZERO


func _get_revival_view_size(owner: Object) -> Vector2:
	var view_size := _get_owner_view_size(owner)
	if view_size.x > 1.0 and view_size.y > 1.0:
		return view_size
	return REVIVAL_FALLBACK_VIEW_SIZE


func _is_confirm_event(event: InputEvent, view_size: Vector2) -> bool:
	if event == null:
		return false
	if event.is_action_pressed("ui_accept"):
		return true
	if event is InputEventKey:
		var key_event: InputEventKey = event
		return key_event.pressed and not key_event.echo and key_event.keycode in [KEY_ENTER, KEY_SPACE]
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		return (
			mouse_event.pressed
			and mouse_event.button_index == MOUSE_BUTTON_LEFT
			and _get_button_rect(view_size).has_point(mouse_event.position)
		)
	return false


func _begin_continue_cinematic(owner: Object) -> void:
	var events := _cinematic_state.begin_consuming()
	if events == DefeatContinueCinematicState.EVENT_NONE:
		return
	_play_defeat_jewel_sfx()
	_handle_cinematic_events(events)
	_transition_controller.deactivate_shatter()
	_queue_redraw(owner)


func _handle_cinematic_events(events: int) -> void:
	if (events & DefeatContinueCinematicState.EVENT_CONSUME_REQUEST) != 0:
		_execute_consume_request()
	if (events & DefeatContinueCinematicState.EVENT_SHATTER_SFX) != 0:
		_play_defeat_gem_shatter_sfx()
	if (events & DefeatContinueCinematicState.EVENT_CONTINUE_RESET) != 0:
		_execute_continue_reset()


func _execute_consume_request() -> void:
	if _pending_consume_callback.is_valid():
		var result: Variant = _pending_consume_callback.call()
		if result != null:
			_cinematic_state.set_post_consume_remaining(int(result), max_gems)


func _play_defeat_jewel_sfx() -> void:
	var audio := _get_registry_instance(_pending_registry, "game_audio")
	if audio != null and audio.has_method("play_defeat_jewel"):
		audio.play_defeat_jewel()


func _play_defeat_gem_shatter_sfx() -> void:
	var audio := _get_registry_instance(_pending_registry, "game_audio")
	if audio != null and audio.has_method("play_defeat_gem_shatter"):
		audio.play_defeat_gem_shatter()


func _execute_continue_reset() -> void:
	var callback := _pending_continue_callback
	var view_size := _get_revival_view_size(_pending_owner)
	var consumed_after_reset := clampi(max_gems - _cinematic_state.post_consume_remaining_gems, 1, max_gems)
	var source_screen_pos := _get_consumed_gem_center(view_size, consumed_after_reset)
	remaining_gems = _cinematic_state.post_consume_remaining_gems
	_pending_continue_callback = Callable()
	_pending_consume_callback = Callable()
	_transition_controller.deactivate_shatter()
	if callback.is_valid():
		callback.call()
	_transition_controller.start_revival(source_screen_pos, view_size)


func _get_button_rect(view_size: Vector2) -> Rect2:
	return DefeatContinueUiRenderer.get_button_rect(view_size)


func _ease_out_cubic(value: float) -> float:
	return DefeatContinueVisualProjection.ease_out_cubic(value)


func _ease_in_out_cubic(value: float) -> float:
	return DefeatContinueVisualProjection.ease_in_out_cubic(value)


func _read_int(owner: Object, key: String, fallback: int) -> int:
	if owner == null:
		return fallback
	var value: Variant = owner.get(key)
	if value == null:
		return fallback
	return int(value)


func _get_registry_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)


func _queue_redraw(owner: Object) -> void:
	if owner != null and owner.has_method("queue_redraw"):
		owner.queue_redraw()
