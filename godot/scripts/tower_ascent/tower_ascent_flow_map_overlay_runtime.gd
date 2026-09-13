extends "res://scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd"


func _prepare_floor_ember_charge() -> void:
	var preview := get_pending_floor_ember_preview()
	var target := _get_node(_selected_target_id)
	if preview.is_empty() or target.is_empty() or TowerAscentTuning.ember_floor(target) != int(preview.floor):
		_floor_ember_charge.clear()
		return
	var origin := preload("res://scripts/tower_ascent/tower_floor_plaque_ember_badge_drawer.gd").resolve_origin(_renderer, int(preview.floor))
	_floor_ember_charge.prepare(int(preview.floor), int(preview.amount), _run_state.get_ember(), _run_state.get_ember_max(), origin)
	_transition_fade_state.set_ember_charge_count(int(_floor_ember_charge.model.count), _floor_ember_charge.amount)


func _grant_floor_ember_charge() -> void:
	if _floor_ember_charge.floor_number <= 0:
		return
	if not _run_state.try_grant_floor_transition_ember(_floor_ember_charge.floor_number, _floor_ember_charge.amount):
		_floor_ember_charge.clear()
		_transition_fade_state.set_ember_charge_count(0)
		return
	var projection: Object = _active_registry.get_cached_instance("ember_run_hud_projection") if _active_registry != null else null
	_floor_ember_charge.from_value = int(_run_state.ember_last_event.get("from", _run_state.get_ember()))
	var viewport: Rect2 = _renderer.get("_last_fullscreen_model").get("viewport_rect", Rect2(0, 0, 760, 750))
	_floor_ember_charge.begin(_run_state.get_ember(), projection, _tower_node_game_audio(), Vector2(viewport.get_center().x, viewport.position.y + 20.0))
	_transition_fade_state.set_ember_charge_count(int(_floor_ember_charge.model.count), _floor_ember_charge.amount)
	_floor_ember_preview.clear()


func get_floor_ember_charge_visual_model() -> Dictionary:
	return _floor_ember_charge.get_visual_model()


func _skip_floor_ember_charge() -> bool:
	if not _transition_fade_state.skip_ember_charge():
		return false
	_floor_ember_charge.skip()
	_map_transition_progress = _transition_fade_state.get_map_transition_progress()
	_request_redraw(_active_owner)
	return true


func open_map_overlay(
	owner: Object,
	registry: Object,
	context: Dictionary = {}
) -> bool:
	return _open_map_overlay(owner, registry, context, false)


func open_runtime_perk_choice_map_preview(
	owner: Object,
	registry: Object,
	context: Dictionary = {}
) -> bool:
	if not _is_runtime_perk_choice_active(registry):
		return false
	return open_read_only_map_preview(owner, registry, context)


func open_read_only_map_preview(
	owner: Object,
	registry: Object,
	context: Dictionary = {}
) -> bool:
	if (
		not _is_read_only_preview_modal_active(registry)
		and not can_open_node_modal_side_overlay()
	):
		return false
	# GRT-058: the underlying choice/reward/result retains its freeze. A preview
	# borrows it: enter/leave are both skipped, so none of the four runtime-perk
	# capture/pause/resume/arm hooks can overwrite or release the owning modal.
	# NODE_MODAL 위 미리보기도 같은 계약: 탑 흐름이 이미 물리를 막고 있으므로
	# 모달 라이프사이클을 새로 잡지 않고, 닫히면 노드 모달이 그대로 복귀한다.
	return _open_map_overlay(owner, registry, context, true)


func _open_map_overlay(
	owner: Object,
	registry: Object,
	context: Dictionary,
	read_only: bool
) -> bool:
	if (
		not TowerAscentFeatureFlags.is_vertical_slice_enabled()
		or _map_overlay_active
		or (not read_only and _floor_reveal_state.is_pending())
		or _route_arrival_flash_state.is_active()
	):
		return false
	if _map_overlay_closing:
		_finish_map_overlay_close()
	if (
		_active
		and _phase not in [PHASE_ROUTE_AIM, PHASE_MAP_TRANSITION]
		and not (read_only and _phase == PHASE_NODE_MODAL)
	):
		return false
	if _graph_nodes.is_empty():
		var prepare_context := context.duplicate(true)
		prepare_context["registry"] = registry
		if not prepare_vertical_slice_combat(owner, prepare_context):
			return false
	var lifecycle_result := {"accepted": true, "changed": false}
	if not read_only:
		lifecycle_result = _modal_lifecycle.enter(owner, registry)
		if not bool(lifecycle_result.get("accepted", false)):
			return false
	_map_drag_state.reset_surface()
	_map_overlay_active = true
	_map_overlay_closing = false
	_map_overlay_read_only = read_only
	_map_overlay_lifecycle_owned = bool(lifecycle_result.get("changed", false))
	_map_overlay_owner = weakref(owner) if owner != null else null
	_map_overlay_registry = weakref(registry) if registry != null else null
	_transition_fade_state.begin_map_overlay_open()
	_request_redraw(owner)
	return true


func close_map_overlay() -> bool:
	if not _map_overlay_active:
		return false
	_map_drag_state.reset_surface()
	_map_overlay_active = false
	_map_overlay_closing = true
	_transition_fade_state.begin_map_overlay_close()
	if _map_overlay_lifecycle_owned:
		_modal_lifecycle.leave()
	_map_overlay_lifecycle_owned = false
	_request_redraw(_map_overlay_owner_value())
	return true


func _finish_map_overlay_close() -> void:
	if not _map_overlay_closing:
		return
	var owner := _map_overlay_owner_value()
	_map_overlay_closing = false
	_map_overlay_read_only = false
	_map_overlay_owner = null
	_map_overlay_registry = null
	_request_redraw(owner)


func is_map_overlay_active() -> bool:
	return _map_overlay_active


func is_map_overlay_read_only() -> bool:
	return _map_overlay_active and _map_overlay_read_only


func is_read_only_map_preview_visible() -> bool:
	return _map_overlay_read_only and (_map_overlay_active or _map_overlay_closing)


func get_phase_name() -> String:
	# Keep the first map visible through its closing fade. The stored phase is
	# already MAP_TRANSITION, but its ordinary travel timeline has not started.
	if _map_overlay_active or (_map_overlay_closing and _new_run_map_intro_active):
		return "MAP_OVERLAY"
	match _phase:
		PHASE_NODE_MODAL:
			return "NODE_MODAL"
		PHASE_ROUTE_AIM:
			return "ROUTE_AIM"
		PHASE_MAP_TRANSITION:
			return "MAP_TRANSITION"
		PHASE_FAKE_ENDING_TEASER:
			return "FAKE_ENDING_TEASER"
		PHASE_ENDING_CHOICE:
			return "ENDING_CHOICE"
		PHASE_RUN_SETTLEMENT:
			return "RUN_SETTLEMENT"
		PHASE_GAUNTLET_TRANSITION:
			return "GAUNTLET_TRANSITION"
	return "COMBAT"


func can_open_map_overlay() -> bool:
	return (
		TowerAscentFeatureFlags.is_vertical_slice_enabled()
		and not _map_overlay_active
		and not _floor_reveal_state.is_pending()
		and not _route_arrival_flash_state.is_active()
		and (not _active or _phase in [PHASE_ROUTE_AIM, PHASE_MAP_TRANSITION])
	)


func _is_map_toggle_event(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var key_event := event as InputEventKey
	return (
		key_event.pressed
		and not key_event.echo
		and (key_event.keycode == KEY_M or key_event.physical_keycode == KEY_M)
	)


func _is_map_close_event(event: InputEvent) -> bool:
	if _is_map_toggle_event(event):
		return true
	if not (event is InputEventKey):
		return false
	var key_event := event as InputEventKey
	return (
		key_event.pressed
		and not key_event.echo
		and (key_event.keycode == KEY_ESCAPE or key_event.physical_keycode == KEY_ESCAPE)
	)


func _handle_fullscreen_map_pointer_input(
	event: InputEvent,
	allow_node_selection: bool
) -> bool:
	if event is InputEventMouseMotion:
		if _map_drag_state.is_press_active():
			_map_drag_state.update_pointer((event as InputEventMouseMotion).position)
		return true
	if not (event is InputEventMouseButton):
		return false
	var mouse_event := event as InputEventMouseButton
	if (
		_floor_reveal_state.has_visible_animation_started()
		and mouse_event.button_index == MOUSE_BUTTON_LEFT
		and mouse_event.pressed
	):
		# The reveal repeats every newly reached floor, so a single click skips its
		# remaining presentation. It is consumed here and cannot also begin a drag.
		_floor_reveal_state.skip()
		_complete_pending_floor_reveal()
		return true
	if (
		mouse_event.pressed
		and mouse_event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	):
		return _apply_fullscreen_map_wheel_zoom(mouse_event)
	if mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return false
	if mouse_event.pressed:
		_map_drag_state.begin_press(
			mouse_event.position,
			_renderer.get_last_fullscreen_camera_offset()
		)
		return true
	var release_kind := int(_map_drag_state.release(mouse_event.position))
	if (
		allow_node_selection
		and release_kind == TowerAscentMapDragState.RELEASE_CLICK
	):
		# Pointer selection is presentation-only focus. Route commitment remains
		# owned by the selector-ball collision path, so an M-key inspection click
		# cannot advance authoritative run state.
		_map_drag_state.select_node(
			_renderer.resolve_fullscreen_node_id_at_screen_position(
				mouse_event.position
			)
		)
	return release_kind != TowerAscentMapDragState.RELEASE_NONE


func _apply_fullscreen_map_wheel_zoom(mouse_event: InputEventMouseButton) -> bool:
	var camera_model: Dictionary = _renderer.get_last_fullscreen_camera_model()
	if camera_model.is_empty():
		return true
	var current_zoom := float(camera_model.get(
		"render_zoom_multiplier",
		camera_model.get("zoom_multiplier", 1.0)
	))
	var wheel_notches := maxf(0.01, absf(mouse_event.factor))
	var zoom_step := pow(
		TowerAscentTuning.TEMP_MAP_WHEEL_ZOOM_STEP_MULTIPLIER,
		wheel_notches
	)
	var requested_zoom := (
		current_zoom * zoom_step
		if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP
		else current_zoom / zoom_step
	)
	var minimum_zoom := float(camera_model.get(
		"minimum_fit_all_zoom",
		TowerAscentMapCameraModel.minimum_fit_all_zoom(
			camera_model.get("view_rect", Rect2()),
			camera_model.get("world_rect", Rect2())
		)
	))
	var zoom_override := TowerAscentMapCameraModel.build_cursor_zoom_override(
		camera_model,
		mouse_event.position,
		requested_zoom,
		minimum_zoom,
		float(camera_model.get(
			"maximum_zoom",
			TowerAscentTuning.TEMP_MAP_WHEEL_ZOOM_MAX
		))
	)
	if not zoom_override.is_empty():
		_map_drag_state.apply_zoom_override(
			float(zoom_override.get("render_zoom_multiplier", current_zoom)),
			zoom_override.get("offset", Vector2.ZERO)
		)
		_request_redraw(
			_map_overlay_owner_value() if _map_overlay_active else _active_owner
		)
	return true


func get_map_drag_threshold_screen_px() -> float:
	return float(_map_drag_state.get_threshold_screen_px())


func is_map_camera_dragging() -> bool:
	return bool(_map_drag_state.is_dragging())


func has_map_camera_manual_override() -> bool:
	return bool(_map_drag_state.has_manual_camera_override())


func get_map_camera_manual_offset() -> Vector2:
	return _map_drag_state.get_manual_camera_offset()


func reanchor_map_camera_manual_offset(
	anchor_screen_position: Vector2,
	previous_camera_offset: Vector2,
	previous_manual_camera_offset: Vector2,
	previous_zoom_multiplier: float,
	next_zoom_multiplier: float
) -> Vector2:
	if (
		not _map_drag_state.has_manual_camera_override()
		or _map_drag_state.has_manual_zoom_override()
	):
		return _map_drag_state.get_manual_camera_offset()
	var manual_camera_offset: Vector2 = _map_drag_state.get_manual_camera_offset()
	var safe_previous_zoom := maxf(0.001, previous_zoom_multiplier)
	var safe_next_zoom := maxf(0.001, next_zoom_multiplier)
	var reanchored_offset := TowerAscentMapCameraModel.cursor_anchored_offset(
		anchor_screen_position,
		previous_camera_offset,
		safe_previous_zoom,
		safe_next_zoom
	)
	# Start from the previously applied (and therefore clamped) camera. Carry
	# only pointer movement received since that frame through the zoom ratio;
	# fitted-axis overflow from an older drag must never reopen as latent pan.
	reanchored_offset += (
		(manual_camera_offset - previous_manual_camera_offset)
		* (safe_next_zoom / safe_previous_zoom)
	)
	_map_drag_state.reanchor_manual_camera_offset(reanchored_offset)
	return reanchored_offset


func has_map_camera_manual_zoom_override() -> bool:
	return bool(_map_drag_state.has_manual_zoom_override())


func get_map_camera_manual_zoom_multiplier() -> float:
	return float(_map_drag_state.get_manual_zoom_multiplier())


func get_map_pointer_selected_node_id() -> String:
	return str(_map_drag_state.get_selected_node_id())


func _update_map_transition_with_floor_reveal(delta: float) -> void:
	if _floor_reveal_state.is_pending():
		if not _floor_reveal_state.has_visible_animation_started():
			var transition_finished := bool(
				_transition_fade_state.update_map_transition(delta, true)
			)
			_map_transition_progress = _transition_fade_state.get_map_transition_progress()
			if transition_finished:
				# Defensive only: the map becomes visible near the start of the timeline,
				# so a pending reveal must normally take ownership before completion.
				_floor_reveal_state.cancel()
				_complete_map_transition()
				return
			var visual := get_map_transition_visual_model()
			if (
				bool(visual.get("map_visible", false))
				and is_zero_approx(float(visual.get("blackout_alpha", 1.0)))
			):
				_start_floor_reveal_visible_animation()
			return
		if _floor_reveal_state.update(delta):
			_complete_pending_floor_reveal()
		return
	var transition_finished := bool(
		_transition_fade_state.update_map_transition(delta)
	)
	_floor_ember_charge.sample(_transition_fade_state.get_ember_charge_elapsed_sec())
	_map_transition_progress = _transition_fade_state.get_map_transition_progress()
	if transition_finished:
		_complete_map_transition()


func _start_floor_reveal_visible_animation() -> void:
	# 층 소개 연출이 실제로 보이기 시작하는 프레임에서만 한 번 울린다. 대기(pending)
	# 상태나 이미 시작된 연출에는 begin_visible_animation() 이 false 를 돌려주므로 중복 재생이 없다.
	if not _floor_reveal_state.begin_visible_animation():
		return
	var game_audio := _tower_node_game_audio()
	if game_audio != null and game_audio.has_method("play_tower_floor_reveal"):
		game_audio.call("play_tower_floor_reveal")


func _complete_pending_floor_reveal() -> void:
	var revealed_floor: int = int(_floor_reveal_state.finish())
	if revealed_floor <= 0:
		return
	_run_state.reveal_floor(revealed_floor)


func get_floor_reveal_visual_model() -> Dictionary:
	var model: Dictionary = _floor_reveal_state.get_visual_model(
		_run_state.get_revealed_floor()
	)
	# The reveal-owned clock ran 0 -> 2s and reset, so clouds froze at idle and
	# snapped around each reveal. The ambient clock is monotone across both.
	model["drift_time_sec"] = _map_ambient_drift_sec
	return model


func is_floor_reveal_pending() -> bool:
	return bool(_floor_reveal_state.is_pending())


func should_draw_fullscreen_map() -> bool:
	if get_phase_name() != "MAP_TRANSITION":
		return true
	return bool(_transition_fade_state.get_map_transition_visual_model().get("map_visible", false))


func get_map_transition_visual_model() -> Dictionary:
	return _transition_fade_state.get_map_transition_visual_model()


func get_fullscreen_fade_alpha() -> float:
	if _map_overlay_closing:
		return 1.0 - _transition_fade_state.get_map_overlay_fade_progress()
	var phase_name := get_phase_name()
	if phase_name == "MAP_TRANSITION":
		return float(get_map_transition_visual_model().get("blackout_alpha", 0.0))
	if phase_name == "NODE_MODAL":
		return 1.0 - _transition_fade_state.get_node_modal_fade_progress()
	if phase_name == "MAP_OVERLAY":
		return 1.0 - _transition_fade_state.get_map_overlay_fade_progress()
	return 0.0


func is_map_overlay_closing() -> bool:
	return _map_overlay_closing


func _map_overlay_owner_value() -> Object:
	if _map_overlay_owner is WeakRef:
		return (_map_overlay_owner as WeakRef).get_ref()
	return null


func _map_overlay_registry_value() -> Object:
	if _map_overlay_registry is WeakRef:
		return (_map_overlay_registry as WeakRef).get_ref()
	return null


func _is_read_only_preview_modal_active(registry: Object) -> bool:
	if _is_runtime_perk_choice_active(registry):
		return true
	var loot := _get_preview_module(registry, "victory_loot_phase_state")
	if loot != null and loot.has_method("is_reward_pick_active") and bool(loot.is_reward_pick_active()):
		return not (
			loot.has_method("is_reward_pick_external_modal_active")
			and bool(loot.is_reward_pick_external_modal_active())
		)
	var result_screen := _get_preview_module(registry, "stage_clear_result_screen")
	return result_screen != null and result_screen.has_method("is_active") and bool(result_screen.is_active())


func _get_preview_module(registry: Object, key: String) -> Object:
	if registry == null:
		return null
	for method_name in ["get_instance", "get_cached_instance"]:
		if not registry.has_method(method_name):
			continue
		var instance: Variant = registry.call(method_name, key)
		if instance is Object and instance != null:
			return instance as Object
	return null


func _is_runtime_perk_choice_active(registry: Object) -> bool:
	var runtime_state := _get_preview_module(registry, "runtime_perk_state")
	return runtime_state != null and runtime_state.has_method("is_choice_active") and bool(runtime_state.is_choice_active())


func set_transition_progress_for_qa(progress: float) -> void:
	_transition_fade_state.set_map_transition_progress_for_qa(progress)
	_map_transition_progress = _transition_fade_state.get_map_transition_progress()


func set_node_modal_fade_progress_for_qa(progress: float) -> void:
	_transition_fade_state.set_node_modal_fade_progress_for_qa(progress)


func set_map_overlay_fade_progress_for_qa(progress: float) -> void:
	_transition_fade_state.set_map_overlay_fade_progress_for_qa(progress)
