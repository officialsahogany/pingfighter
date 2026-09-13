extends "res://scripts/tower_ascent/tower_ascent_flow_map_overlay_runtime.gd"

var _new_run_asset_prewarm_jobs: Array[Dictionary] = []
var _new_run_asset_prewarm_index := 0
var _new_run_asset_prewarm_key: Array = []
var _new_run_icon_prewarm_index := 0
var _new_run_floor_text_prewarm_index := 1
var _new_run_prewarm_detail := ""
var _resume_prepare_failure := ""


func get_new_run_map_prewarm_detail() -> String:
	return _new_run_prewarm_detail


func _reset_runtime_state(preserve_static_assets: bool = false) -> void:
	_resume_prepare_failure = ""
	if not preserve_static_assets:
		_new_run_asset_prewarm_jobs.clear()
		_new_run_asset_prewarm_key.clear()
		_new_run_asset_prewarm_index = 0
		_new_run_icon_prewarm_index = 0
		_new_run_floor_text_prewarm_index = 1
		_new_run_prewarm_detail = ""
	super._reset_runtime_state(preserve_static_assets)


func prepare_new_run_map_step(owner: Object, context: Dictionary = {}) -> bool:
	if _new_run_map_pending:
		return true
	if _active or _prepared or not _graph_nodes.is_empty():
		return false
	var seed_status := _resolve_prepare_map_seed(owner, context, _run_state.has_started())
	if not bool(seed_status.get("accepted", false)):
		_last_prepare_status = seed_status
		return false
	var map_seed := int(seed_status.map_seed)
	var skipped: Array = _run_state.get_skipped_boss_ids()
	_new_run_prewarm_detail = "graph"
	if not _map_generator.prewarm_tower_step(map_seed, skipped):
		return false
	var key := [map_seed, skipped, TowerAuditionBuildConfig.is_enabled()]
	if key != _new_run_asset_prewarm_key:
		_new_run_asset_prewarm_key = key.duplicate(true)
		_new_run_asset_prewarm_jobs.clear()
		_new_run_asset_prewarm_index = 0
		_new_run_icon_prewarm_index = 0
		_new_run_floor_text_prewarm_index = 1
	if not prewarm_entry_map_assets_step():
		return false
	_new_run_prewarm_detail = "publish_graph"
	return prepare_new_run_map(owner, context)


func prewarm_resume_render_step(owner: Object, registry: Object) -> bool:
	# Same catalogs, ritual owner and graph render caches as new-run entry. Only
	# graph generation/publication is omitted: prepare_resume_snapshot installed it.
	if _resume_activation.is_empty(): return false
	if not prewarm_entry_map_assets_step(): return false
	if not prewarm_new_run_map_render_step(owner, registry): return false
	if not bool(get_tower_node_bgm_debug_state().get("prepared", false)):
		var bgm: Dictionary = _prepare_tower_node_bgm(registry)
		if not bool(bgm.get("accepted", false)):
			_resume_prepare_failure = "resume_bgm_unavailable"
			return true
	prewarm_rpg_dialogue_chrome_assets()
	prewarm_scripted_event_currency_fx(owner)
	if str(get_event_combat_state().get("status", "")) == "victory_pending":
		var loot: Object = registry.get_instance("victory_loot_phase_state") if registry != null else null
		if loot == null or not loot.prepare_restored_event_victory(owner, registry):
			_resume_prepare_failure = "resume_victory_cards_unavailable"
			return true
	return true


func get_resume_prepare_failure() -> String:
	return _resume_prepare_failure


func prewarm_entry_map_assets_step() -> bool:
	if _new_run_asset_prewarm_jobs.is_empty():
		for catalog: Object in [_map_scroll_asset_catalog, _guardian_spring_presentation_asset_catalog,
			_campfire_presentation_asset_catalog, _rpg_dialogue_chrome_asset_catalog]:
			for asset_key: String in catalog.ASSET_SPECS:
				_new_run_asset_prewarm_jobs.append({"catalog": catalog, "key": asset_key})
	if _new_run_asset_prewarm_index < _new_run_asset_prewarm_jobs.size():
		var job := _new_run_asset_prewarm_jobs[_new_run_asset_prewarm_index]
		_new_run_prewarm_detail = "asset:" + str(job.key)
		job.catalog.prewarm_asset(job.key)
		_new_run_asset_prewarm_index += 1
		return false
	_new_run_prewarm_detail = "guardian_spring.ritual_fx"
	return _node_modal_state.prewarm_guardian_spring_ritual_fx_step()


func prepare_new_run_map(owner: Object, context: Dictionary = {}) -> bool:
	if _new_run_map_pending:
		return true
	if _active or _prepared or not _graph_nodes.is_empty():
		return false
	var entry_context := context.duplicate()
	entry_context["new_run_map"] = true
	return prepare_vertical_slice_combat(owner, entry_context)


func has_pending_new_run_map() -> bool:
	return _new_run_map_pending


func prewarm_new_run_map_render_step(owner: Object, registry: Object) -> bool:
	_new_run_prewarm_detail = "node_modal_modules"
	_active_registry = registry
	if _node_modal_render_prewarm_registry != registry:
		begin_node_modal_render_module_prewarm(registry)
	if not prewarm_node_modal_render_modules_step():
		return false
	var nodes: Array = _graph_nodes
	if _new_run_icon_prewarm_index < nodes.size():
		_new_run_prewarm_detail = "map_icon:%d" % _new_run_icon_prewarm_index
		_renderer.build_map_icon_presentation(nodes[_new_run_icon_prewarm_index])
		_new_run_icon_prewarm_index += 1
		return false
	if owner is CanvasItem and (owner as CanvasItem).is_inside_tree():
		if _new_run_floor_text_prewarm_index <= TowerAscentMapGenerator.TOWER_FLOOR_COUNT:
			_new_run_prewarm_detail = "floor_text:%d" % _new_run_floor_text_prewarm_index
			_renderer.prewarm_floor_title_text((owner as CanvasItem).get_viewport_rect(), _new_run_floor_text_prewarm_index)
			_new_run_floor_text_prewarm_index += 1
			return false
		if _new_run_floor_text_prewarm_index == TowerAscentMapGenerator.TOWER_FLOOR_COUNT + 1:
			_new_run_prewarm_detail = "map_chrome_text"
			_renderer.prewarm_map_chrome_text(self)
			_new_run_floor_text_prewarm_index += 1
			return false
		# Bake graph paths and the fullscreen overview under loading. These
		# caches are keyed by graph revision and viewport, unchanged at begin.
		_new_run_prewarm_detail = "map_geometry"
		return not _renderer.build_fullscreen_map_model(self, (owner as CanvasItem).get_viewport_rect(), true).is_empty()
	return true


func begin_new_run_map(owner: Object, finish_callback: Callable, context: Dictionary = {}) -> bool:
	if not _new_run_map_pending or _active or not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return false
	var registry: Object = context.get("registry", null)
	var entered: Dictionary = _modal_lifecycle.enter(owner, registry)
	if not bool(entered.get("accepted", false)):
		return false
	_finish_callback = finish_callback
	_active_owner = owner
	_active_registry = registry
	if _node_modal_render_prewarm_registry != registry:
		begin_node_modal_render_module_prewarm(registry)
	_guardian_spring_node.sync_owner_projection(owner, _run_state, registry)
	_active = true
	# Commit only the deterministic arrival target. Keeping the authored node
	# as the source preserves the regular post-victory routes and save schema.
	_phase = PHASE_MAP_TRANSITION
	_selected_target_id = _current_node_id
	_map_transition_progress = 0.0
	if not open_map_overlay(owner, registry):
		_modal_lifecycle.leave()
		_finish_callback = Callable()
		_active_owner = null
		_active_registry = null
		_active = false
		_phase = PHASE_COMBAT
		_selected_target_id = ""
		return false
	_new_run_map_pending = false
	_new_run_map_intro_active = true
	# Floor 1 is already graph-visible. Its title still owns a full visible
	# reveal window, armed here and started only by the fullscreen draw below.
	_floor_reveal_state.begin_if_needed(1, 0)
	_start_tower_node_bgm(registry)
	_request_redraw(owner)
	_request_run_autosave(true, {"accepted": true})
	return true


func _mark_new_run_map_visible() -> void:
	if (
		_active and _map_overlay_active and _new_run_map_intro_active
		and is_zero_approx(get_fullscreen_fade_alpha())
	):
		_start_floor_reveal_visible_animation()


func begin_vertical_slice(
	owner: Object,
	finish_callback: Callable,
	context: Dictionary = {}
) -> bool:
	return bool(_run_save_action(Callable(self, "begin_vertical_slice_scoped").bind(owner, finish_callback, context), owner as Node))


func begin_vertical_slice_scoped(
	owner: Object,
	finish_callback: Callable,
	context: Dictionary = {}
) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		push_warning("[TowerAscent] begin rejected: feature_disabled")
		return false
	if _active:
		push_warning("[TowerAscent] begin rejected: flow_active")
		return false
	if not _prepared and not prepare_vertical_slice_combat(owner, context):
		push_warning("[TowerAscent] begin rejected: prepare_vertical_slice_combat_failed")
		return false
	if str(get_event_combat_state().get("status", "")) == "victory_pending":
		return _begin_event_combat_victory(owner, finish_callback, context)
	var lifecycle_result: Dictionary = _modal_lifecycle.enter(
		owner,
		context.get("registry", null)
	)
	if not bool(lifecycle_result.get("accepted", false)):
		push_warning("[TowerAscent] begin rejected: modal_%s" % str(lifecycle_result.get("reason", "enter_failed")))
		return false
	_finish_callback = finish_callback
	if not _complete_prepared_combat_resolution():
		_modal_lifecycle.leave()
		push_warning("[TowerAscent] begin rejected: prepared_combat_resolution_failed")
		return false
	end_guest_guardian_battle(owner, context.get("registry", null))
	_prepared = false
	_prepared_resolution_id = ""
	_active_owner = owner
	_active_registry = context.get("registry", null)
	begin_node_modal_render_module_prewarm(_active_registry)
	_guardian_spring_node.sync_owner_projection(owner, _run_state, _active_registry)
	_active = true
	_current_node_id = _route_source_node_id
	if _is_audition_terminal_node(_get_node(_current_node_id)):
		var terminal_callback := finish_callback
		var callback_variant: Variant = context.get("run_finish_callback", Callable())
		if callback_variant is Callable and (callback_variant as Callable).is_valid():
			terminal_callback = callback_variant as Callable
		var clear_result := begin_floor_nine_resolution(
			"",
			terminal_callback,
			owner,
			_active_registry
		)
		if bool(clear_result.get("accepted", false)):
			return true
		_modal_lifecycle.leave()
		_reset_runtime_state()
		push_warning("[TowerAscent] begin rejected: audition_clear_resolution_failed")
		return false
	if not _enter_route_aim():
		_reset_runtime_state()
		push_warning("[TowerAscent] begin rejected: route_aim_failed")
		return false
	_request_redraw(owner)
	return true


func _is_audition_terminal_node(node: Dictionary) -> bool:
	return (
		bool(node.get("gatekeeper", false))
		and TowerAuditionBuildConfig.is_terminal_floor(int(node.get("floor", 0)))
	)


func rearm_route_aim_after_failed_combat_arrival(
	owner: Object,
	registry: Object,
	finish_callback: Callable
) -> bool:
	if _scripted_event_node.has_unresolved_combat(_current_node_id):
		return _recover_event_combat_arrival(owner, registry, finish_callback)
	if (
		_active
		or owner == null
		or registry == null
		or not finish_callback.is_valid()
		or _graph_nodes.is_empty()
		or _get_node(_current_node_id).is_empty()
		or _route_source_node_id != _current_node_id
	):
		return false
	_selected_target_id = ""
	_map_transition_progress = 0.0
	_refresh_route_target_cache()
	if _available_route_target_ids.is_empty():
		return false
	var lifecycle_result: Dictionary = _modal_lifecycle.enter(owner, registry)
	if not bool(lifecycle_result.get("accepted", false)):
		return false
	_finish_callback = finish_callback
	_active_owner = owner
	_active_registry = registry
	begin_node_modal_render_module_prewarm(_active_registry)
	_active = true
	_map_overlay_active = false
	_map_overlay_closing = false
	_map_overlay_lifecycle_owned = false
	_map_overlay_owner = null
	_map_overlay_registry = null
	_transition_fade_state.reset()
	_resume_tower_node_bgm_after_failed_combat_arrival()
	if not _enter_route_aim():
		_route_serve_runtime.cancel()
		_route_pickup_state.reset()
		_modal_lifecycle.leave()
		_finish_callback = Callable()
		_active_owner = null
		_active_registry = null
		_active = false
		_phase = PHASE_COMBAT
		return false
	_request_redraw(owner)
	return true
















func is_active() -> bool:
	return _active or _map_overlay_active or _map_overlay_closing


func blocks_battle_physics() -> bool:
	return _active or _map_overlay_active or _map_overlay_closing


func get_phase() -> int:
	return _phase


func handle_input(event: InputEvent) -> bool:
	if _map_overlay_active:
		if _new_run_map_intro_active:
			# Before visibility, even a click is inert. During the title only its
			# shared skip path runs: no wheel zoom, dragging, selection or serve.
			if (
				_floor_reveal_state.has_visible_animation_started()
				and event is InputEventMouseButton
				and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
				and (event as InputEventMouseButton).pressed
			):
				_handle_fullscreen_map_pointer_input(event, false)
			return true
		if _is_map_close_event(event):
			close_map_overlay()
		else:
			_handle_fullscreen_map_pointer_input(event, not _map_overlay_read_only)
		return true
	if _map_overlay_closing:
		if _new_run_map_intro_active:
			return true
		if _is_map_toggle_event(event):
			var owner := _map_overlay_owner_value()
			var registry := _map_overlay_registry_value()
			_finish_map_overlay_close()
			return open_map_overlay(owner, registry)
		return true
	if not _active:
		return false
	if _is_map_toggle_event(event) and can_open_map_overlay():
		return open_map_overlay(_active_owner, _active_registry)
	if _phase == PHASE_MAP_TRANSITION:
		if not event.is_pressed():
			_floor_ember_charge.refresh_skip_armed()
		var charge_confirm: bool = _is_confirm_event(event) or event.is_action_pressed("ui_accept") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A)
		if charge_confirm and _floor_ember_charge.consume_skip_press(event) and _skip_floor_ember_charge():
			return true
		_handle_fullscreen_map_pointer_input(event, false)
		return true
	if _phase == PHASE_FAKE_ENDING_TEASER:
		if _is_confirm_event(event):
			_dismiss_fake_ending_teaser()
		return true
	if _phase == PHASE_ENDING_CHOICE:
		_handle_ending_choice_input(event)
		return true
	if _phase == PHASE_RUN_SETTLEMENT:
		if _renderer.handle_settlement_pointer(event):
			return true # A record-icon touch owns its press/drag/release sequence.
		if _is_confirm_event(event):
			_confirm_run_settlement()
		return true
	if _phase == PHASE_GAUNTLET_TRANSITION:
		if _is_confirm_event(event):
			_confirm_gauntlet_transition()
		return true
	if _phase == PHASE_NODE_MODAL:
		if not is_node_modal_render_context_ready():
			return true
		# NPC 노드 진행 중에도 지도 M 은 읽기전용 미리보기로 연다(ROUTE_AIM 의 M 과
		# 같은 토글 판정). 노드 모달 입력(선택·페이지·포인터)에는 흘리지 않는다.
		if _is_map_toggle_event(event) and can_open_node_modal_side_overlay():
			open_read_only_map_preview(_active_owner, _active_registry)
			return true
		_handle_node_modal_input(event)
		return true
	if _phase != PHASE_ROUTE_AIM:
		return true
	return true


func update_selective(delta: float, owner: Object = null) -> void:
	if (not _active or _phase != PHASE_MAP_TRANSITION) and _floor_ember_charge.granted:
		_floor_ember_charge.clear()
	# 피드백2 5항: 구름 상시 드리프트용 단조증가 앰비언트 클록. 걷힘 타이머와
	# 합류해 하나의 시간원만 소비되므로 걷힘 시작/종료에 구름이 스냅하지 않는다.
	_map_ambient_drift_sec += maxf(0.0, delta)
	if _map_overlay_active or _map_overlay_closing:
		var overlay_finished: bool = bool(
			_transition_fade_state.update_map_overlay(maxf(0.0, delta))
		)
		if overlay_finished and _map_overlay_closing:
			_finish_map_overlay_close()
			if _new_run_map_intro_active:
				_new_run_map_intro_active = false
				# Reuse the MAP_TRANSITION arrival owner under the closing blackout.
				# No selector flight, route ledger entry or gameplay RNG draw occurs.
				_complete_map_transition()
		if _new_run_map_intro_active and _map_overlay_active:
			if _floor_reveal_state.update(delta):
				_complete_pending_floor_reveal()
			if not _floor_reveal_state.is_pending():
				close_map_overlay()
		_request_redraw(owner)
		return
	if not _active:
		return
	prewarm_node_modal_render_modules_step()
	# Tower's selective lane runs before the shared modal gate. Respect the
	# acquisition cut-in here as a nested physical blocker so neither the
	# guardian-spring auto-route timer nor an already-restored ROUTE_AIM can tick
	# behind the reveal/click-dismiss overlay (GRT-058). The single active flag
	# covers animated completion and immediate skip/teardown alike.
	if _is_lingpet_acquire_cutin_active():
		_request_redraw(owner)
		return
	if _phase == PHASE_ROUTE_AIM:
		_update_route_serve(maxf(0.0, delta))
	elif _phase == PHASE_RUN_SETTLEMENT:
		_renderer.update_settlement(delta, get_settlement_view_model())
	elif _phase == PHASE_MAP_TRANSITION:
		_update_map_transition_with_floor_reveal(maxf(0.0, delta))
	elif _phase == PHASE_NODE_MODAL:
		_transition_fade_state.update_node_modal_fade(maxf(0.0, delta))
		# 정보창(TAB)이 위에 열려 있으면 여기서 멈춘다: 프레젠테이션·의식 완료·수호의 샘터
		# 자동 경로 타이머가 정보창 뒤에서 국면을 바꾸지 못한다(리뷰 d62eb8eb6 P2).
		if _is_node_modal_side_overlay_active():
			_request_redraw(owner)
			return
		# GRT-016 / GRT-043: modal physics is blocked, so the training gauge and strike
		# advances from wall time in the existing selective-idle gate. The state
		# update is never entered before a card click or after cleanup.
		if (
			_node_modal_kind == "training"
			and (
				_node_modal_state.has_active_training_strike()
				or _node_modal_state.has_running_training_timing()
			)
		):
			_node_modal_state.update_training_presentations_wall_clock()
		elif (
			_node_modal_kind == "guardian_spring"
			and _node_modal_state.has_guardian_spring_presentation()
		):
			# Presentation-only time advances in the existing modal selective-idle
			# lane. It never touches gameplay RNG or authoritative physics state.
			_node_modal_state.advance_guardian_spring_presentation(maxf(0.0, delta))
			_complete_guardian_spring_ritual_if_ready()
		elif (
			_node_modal_kind == "rest"
			and _node_modal_state.has_campfire_presentation()
		):
			# Only the shared typewriter and flame presentation advance here. Line
			# and route transitions remain input-owned.
			_node_modal_state.advance_campfire_presentation(maxf(0.0, delta))
			_complete_campfire_presentation_if_ready()
		elif (
			_node_modal_kind == "taiji_elder"
			and _node_modal_state.has_taiji_elder_presentation()
		):
			_node_modal_state.advance_taiji_elder_dialogue_typing(maxf(0.0, delta))
			_node_modal_state.advance_taiji_elder_result_typing(maxf(0.0, delta))
			_complete_taiji_elder_presentation_if_ready()
		elif (
			_node_modal_kind == "scripted_event"
			and _node_modal_state.has_scripted_event_presentation()
		):
			_node_modal_state.advance_scripted_event_typing(maxf(0.0, delta))
			_complete_scripted_event_presentation_if_ready()
		if _node_modal_kind in ["guardian_spring", "fallen_monk"]:
			_resolve_guardian_spring_chosik_swap_if_ready()
		if _node_modal_kind == "guardian_spring":
			_advance_guardian_spring_auto_route(maxf(0.0, delta))
	_request_redraw(owner)




func get_run_intro_title_visual_model() -> Dictionary:
	# Compatibility hook for the renderer; floor_reveal_state owns every title.
	return {}


func draw(canvas: CanvasItem) -> void:
	if _renderer != null and _renderer.has_method("draw"):
		_renderer.draw(canvas, self)


func draw_fullscreen_map(
	canvas: CanvasItem,
	fallback_rect: Rect2 = Rect2(),
	walker_model: Dictionary = {}
) -> void:
	if _renderer != null and _renderer.has_method("draw_fullscreen_map"):
		_renderer.draw_fullscreen_map(canvas, self, fallback_rect, walker_model)


func draw_fullscreen_surface(
	canvas: CanvasItem,
	fallback_rect: Rect2 = Rect2(),
	walker_model: Dictionary = {}
) -> void:
	if _renderer != null and _renderer.has_method("draw_fullscreen_surface"):
		_renderer.draw_fullscreen_surface(canvas, self, fallback_rect, walker_model)


func draw_retained_noncombat_node_background(
	canvas: CanvasItem,
	fallback_rect: Rect2 = Rect2()
) -> void:
	if _renderer != null and _renderer.has_method("draw_retained_noncombat_node_background"):
		_renderer.draw_retained_noncombat_node_background(canvas, self, fallback_rect)


func draw_fullscreen_fade(canvas: CanvasItem, fallback_rect: Rect2 = Rect2()) -> void:
	if canvas == null:
		return
	var rect := fallback_rect
	if canvas.is_inside_tree():
		rect = canvas.get_viewport_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var alpha := get_fullscreen_fade_alpha()
	if alpha > 0.0:
		canvas.draw_rect(rect, Color(0.0, 0.0, 0.0, alpha), true)










































func get_header_subtitle() -> String:
	return _header_subtitle
