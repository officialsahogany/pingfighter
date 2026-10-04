extends "res://scripts/tower_ascent/tower_ascent_flow_economy_progress.gd"

const BattleRenderQuality := preload(
	"res://scripts/core/battle_render_quality.gd"
)

func has_soul_summoning() -> bool:
	return (
		TowerAscentFeatureFlags.is_vertical_slice_enabled()
		and _run_state.has_started()
		and _guardian_spring_node.has_soul_summoning()
	)

func record_guardian_identity_reveal(pet_id: String, registry: Object = null) -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled() or not _run_state.has_started():
		return {
			"accepted": true,
			"handled": false,
			"tower_sealed": false,
			"reason": "tower_run_inactive",
		}
	var save_before := [_guardian_spring_node.export_state(), _run_state.export_economy(), _codex_discoveries.size()]
	var result: Dictionary = _guardian_spring_node.record_identity_reveal(pet_id, registry)
	# Prayer becomes unavailable on the acquisition event itself. Codex storage
	# is a separate best-effort side effect and must not keep prayer unlocked.
	if not str(result.get("pet_id", "")).strip_edges().is_empty():
		_run_state.lock_guardian_prayer()
	var codex_result: Dictionary = _dictionary_copy(result.get("codex_result", {}))
	if bool(codex_result.get("accepted", false)) and bool(codex_result.get("changed", false)):
		var discovery_id := str(codex_result.get("discovery_id", ""))
		var already_recorded := false
		for discovery in _codex_discoveries:
			if str(discovery.get("discovery_id", "")) == discovery_id:
				already_recorded = true
				break
		if not already_recorded:
			_codex_discoveries.append({
				"pet_id": str(codex_result.get("pet_id", pet_id)),
				"display_name": str(result.get("display_name", pet_id)),
				"discovery_id": discovery_id,
			})
	_guardian_state = _guardian_spring_node.export_state()
	_guardian_spring_node.sync_owner_projection(_active_owner, _run_state, _active_registry)
	if _active and _phase == PHASE_NODE_MODAL and _node_modal_kind == "guardian_spring":
		_refresh_guardian_spring_modal("")
	_request_run_autosave(save_before != [_guardian_spring_node.export_state(), _run_state.export_economy(), _codex_discoveries.size()], result)
	return result

func get_node_modal_view_model(
	view_size: Vector2 = TowerAscentNodeModalState.BASE_VIEW_SIZE
) -> Dictionary:
	if _node_modal_state == null or not _node_modal_state.has_method("build_view_model"):
		return {}
	return _node_modal_state.build_view_model(view_size)

func get_node_modal_kind() -> String:
	return _node_modal_kind

func get_training_stage_presentation_debug_state() -> Dictionary:
	if _node_modal_state == null:
		return {}
	return _node_modal_state.get_training_stage_debug_state()


func get_guardian_spring_presentation_debug_state() -> Dictionary:
	if _node_modal_state == null:
		return {}
	return _node_modal_state.get_guardian_spring_presentation_debug_state()


func get_campfire_presentation_debug_state() -> Dictionary:
	if _node_modal_state == null:
		return {}
	return _node_modal_state.get_campfire_presentation_debug_state()


func get_taiji_elder_presentation_debug_state() -> Dictionary:
	if _node_modal_state == null:
		return {}
	return _node_modal_state.get_taiji_elder_presentation_debug_state()


func set_training_stage_clock_msec_for_tests(value: int) -> void:
	if _node_modal_state != null:
		_node_modal_state.set_training_stage_clock_msec_for_tests(value)


func set_node_modal_clock_msec_for_tests(value: int) -> void:
	if _node_modal_state != null:
		_node_modal_state.set_clock_msec_for_tests(value)


func get_training_stage_visual_model_for_tests() -> Dictionary:
	if _node_modal_state == null:
		return {}
	return _node_modal_state.get_training_stage_visual_model_for_tests()


func get_training_timing_debug_state() -> Dictionary:
	if _node_modal_state == null:
		return {}
	return _node_modal_state.get_training_timing_debug_state()


func get_training_timing_visual_model_for_tests() -> Dictionary:
	if _node_modal_state == null:
		return {}
	return _node_modal_state.get_training_timing_visual_model_for_tests()


func get_node_modal_render_context() -> Dictionary:
	var high_refresh_lod := BattleRenderQuality.is_high_refresh_lod_active()
	var context := {
		"card_renderer": _get_cached_node_modal_render_module(
			"runtime_perk_overlay_renderer"
		),
		"icon_renderer": _get_cached_node_modal_render_module(
			"runtime_perk_icon_renderer"
		),
		"active_item_hud_visuals": _get_cached_node_modal_render_module(
			"active_item_hud_visuals"
		),
		"node_modal_high_refresh_lod": high_refresh_lod,
		"node_modal_static_hud_lod": (
			BattleRenderQuality.is_fps_cap_lod_active()
			or high_refresh_lod
		),
	}
	if (
		_node_modal_kind == "training"
		and _node_modal_state != null
		and _node_modal_state.has_training_stats_hover()
	):
		# The canonical character-info tooltip host is requested only while a
		# retained stats row can actually consume it (GRT-043).
		context["training_stats_tooltip_overlay"] = (
			_get_cached_node_modal_render_module("character_info_overlay")
		)
	if (
		_node_modal_kind == "shop"
		and _node_modal_state != null
		and _node_modal_state.has_shop_item_hover()
	):
		# GRT-043: the canonical dual-tooltip host is injected only for a
		# retained occupied cell hover. An idle shop frame performs no tooltip
		# registry lookup and allocates no tooltip data.
		context["shop_item_tooltip_overlay"] = (
			_get_cached_node_modal_render_module("character_info_overlay")
		)
	if _node_modal_kind == "training" and _node_modal_state != null:
		var training_stage_presentation: Object = (
			_node_modal_state.get_training_stage_presentation()
		)
		if training_stage_presentation != null:
			# GRT-043: the retained RefCounted was configured once on modal
			# entry. This adds no registry lookup, layout build, or Node layer to
			# an unhovered frame.
			context["training_stage_presentation"] = training_stage_presentation
		var training_timing_presentation: Object = (
			_node_modal_state.get_training_timing_presentation()
		)
		if training_timing_presentation != null:
			# GRT-028/GRT-043: this RefCounted and its draw model exist only from
			# a valid card release until the owned strike presentation completes.
			context["training_timing_presentation"] = training_timing_presentation
	if (
		_node_modal_kind == "guardian_spring"
		and _node_modal_state != null
		and _node_modal_state.has_guardian_spring_presentation()
	):
		# Draw consumes only this already-warmed bundle. No ResourceLoader or
		# filesystem probe is reachable from the first visible node frame.
		context["guardian_spring_presentation_assets"] = (
			get_guardian_spring_presentation_asset_bundle()
		)
	if (
		_node_modal_kind == "rest"
		and _node_modal_state != null
		and _node_modal_state.has_campfire_presentation()
	):
		# Draw receives only the stage-entry cached six-texture bundle. Missing one
		# member keeps both the background and fire on their complete procedural
		# fallback; the draw frame never probes or decodes resources.
		context["campfire_presentation_assets"] = (
			get_campfire_presentation_asset_bundle()
		)
	var dialogue_chrome_bundle := get_rpg_dialogue_chrome_asset_bundle()
	if not dialogue_chrome_bundle.is_empty():
		# UI-006: every current and future shared RPG-dialogue consumer receives
		# the same stage-entry, all-or-nothing bundle without a node-kind allowlist.
		context["rpg_dialogue_chrome_assets"] = (
			dialogue_chrome_bundle
		)
	return context


func _get_cached_node_modal_render_module(key: String) -> Object:
	# This context is read from the fullscreen draw pass. Production registries
	# must therefore expose only already-warmed modules here; fixture registries
	# without a cached API retain their small compatibility path.
	if _active_registry == null:
		return null
	if _active_registry.has_method("get_cached_instance"):
		var cached_value: Variant = _active_registry.call("get_cached_instance", key)
		return cached_value as Object if cached_value is Object else null
	return _get_registry_instance(_active_registry, key)


func begin_node_modal_render_module_prewarm(registry: Object) -> bool:
	_node_modal_render_prewarm_registry = registry
	_node_modal_render_prewarm_modules.clear()
	_node_modal_render_prewarm_step_index = 0
	_node_modal_render_prewarm_complete = false
	if registry == null:
		# Legacy fixtures can run the flow without a module registry. Production
		# always supplies one, so preserve the fixture compatibility contract.
		_node_modal_render_prewarm_complete = true
		return true
	# Small fixture registries intentionally create on lookup. Only production's
	# cache-only draw contract needs this paired entry owner.
	if not _uses_production_node_modal_render_cache(registry):
		_node_modal_render_prewarm_complete = true
		return true
	# Populate the whole family through the creating entry path. Selective update
	# may advance asset warming, but it never creates a module.
	for key in NODE_MODAL_RENDER_MODULE_KEYS:
		var module := _get_registry_instance(registry, key)
		if module == null:
			push_error("[TowerAscent] node-modal render prewarm missing module: %s" % key)
			return false
		_node_modal_render_prewarm_modules[key] = module
	_node_modal_render_prewarm_step_index = 1
	return false


func prewarm_node_modal_render_modules_step() -> bool:
	var registry := _active_registry
	if registry == null or registry != _node_modal_render_prewarm_registry:
		return false
	if _node_modal_render_prewarm_complete:
		return true
	match _node_modal_render_prewarm_step_index:
		1:
			var icon_renderer: Object = _node_modal_render_prewarm_modules.get(
				"runtime_perk_icon_renderer",
				null
			)
			if icon_renderer != null and icon_renderer.has_method("prewarm_assets_step"):
				if not bool(icon_renderer.call("prewarm_assets_step")):
					return false
		_:
			_node_modal_render_prewarm_complete = true
			return true
	_node_modal_render_prewarm_step_index += 1
	return false


func is_node_modal_render_context_ready() -> bool:
	return (
		_active_registry == null
		or not _uses_production_node_modal_render_cache(_active_registry)
		or _node_modal_render_prewarm_complete
	)


# NODE_MODAL 위 보조 오버레이(지도 M 읽기전용 미리보기 · 정보창 TAB) 허용 게이트.
# 입력을 독점 소유하는 구간(수호의 샘터 의식, 수련 타이밍/타격 진행, 렌더 컨텍스트
# 프리웜 전, 지도 오버레이 열림/닫힘 중)은 거부한다. 열림·닫힘은 각 오버레이
# 소유자가 맡고 노드 모달 상태(선택·페이지·포인터 press)는 건드리지 않는다.
func can_open_node_modal_side_overlay() -> bool:
	if not _active or _phase != PHASE_NODE_MODAL:
		return false
	if _map_overlay_active or _map_overlay_closing:
		return false
	if not is_node_modal_render_context_ready():
		return false
	if _node_modal_state == null:
		return true
	if (
		_node_modal_kind == "guardian_spring"
		and _node_modal_state.has_active_guardian_spring_ritual()
	):
		return false
	if (
		_node_modal_kind == "training"
		and (
			_node_modal_state.has_training_timing_interaction()
			or _node_modal_state.has_active_training_strike()
			or _node_modal_state.has_running_training_timing()
		)
	):
		return false
	return true


func _uses_production_node_modal_render_cache(registry: Object) -> bool:
	return (
		registry != null
		and registry.has_method("get_cached_instance")
		and registry.has_method("create_ref_counted")
		and registry.has_method("clear_instances")
	)

func get_generated_fallen_monk_offers() -> Array[Dictionary]:
	return _fallen_monk_node.get_generated_offers()

func get_fallen_monk_history() -> Array[Dictionary]:
	return _fallen_monk_node.get_history()

func get_guardian_spring_history() -> Array[Dictionary]:
	return _guardian_spring_node.get_history()

func get_guardian_state() -> Dictionary:
	return _guardian_spring_node.export_state()

func get_rest_history() -> Array[Dictionary]:
	return _rest_node.get_history()


func get_rest_state() -> Dictionary:
	return _rest_node.export_state()


func has_next_battle_full_gauge() -> bool:
	return _rest_node.has_next_battle_full_gauge()


func consume_next_battle_full_gauge(
	owner: Object,
	registry: Object = null
) -> Dictionary:
	return _rest_node.consume_next_battle_full_gauge(owner, registry)

func execute_node_action(action_id: String, requested_resolution_id: String = "") -> Dictionary:
	return _run_save_action(Callable(self, "execute_node_action_scoped").bind(action_id, requested_resolution_id)) as Dictionary


func execute_node_action_scoped(action_id: String, requested_resolution_id: String = "") -> Dictionary:
	if not _active or _phase != PHASE_NODE_MODAL:
		return {"accepted": false, "reason": "node_modal_inactive"}
	if _node_modal_kind == "shop" and action_id.begins_with("shop_purchase:"):
		return _execute_shop_purchase(
			action_id.trim_prefix("shop_purchase:"),
			requested_resolution_id
		)
	if _node_modal_kind == "shop" and action_id.begins_with("shop_sell:"):
		return _execute_shop_sale(
			int(action_id.trim_prefix("shop_sell:")),
			requested_resolution_id
		)
	if _node_modal_kind == "training" and action_id.begins_with("training_"):
		return _execute_training_action(action_id, requested_resolution_id)
	if _node_modal_kind == "fallen_monk" and action_id.begins_with("fallen_monk:"):
		return _execute_fallen_monk_action(action_id, requested_resolution_id)
	if _node_modal_kind == "guardian_spring" and action_id.begins_with("guardian_spring:"):
		return _execute_guardian_spring_action(action_id, requested_resolution_id)
	if _node_modal_kind == "rest" and action_id.begins_with("rest:"):
		if (
			_node_modal_state == null
			or not _node_modal_state.is_campfire_choice_ready()
		):
			return {
				"accepted": false,
				"applied": false,
				"reason": "campfire_sequence_incomplete",
				"message": TowerAscentNodeModalLocalization.text(
					TowerAscentNodeModalLocalization.KEY_CAMPFIRE_CHOICE_REQUIRED
				),
			}
		return _execute_rest_action(action_id, requested_resolution_id)
	if _node_modal_kind == "taiji_elder" and action_id.begins_with("taiji_elder:"):
		var offer: Dictionary = _taiji_elder_node.get_modal_snapshot(_current_node_id)
		if (
			not bool(offer.get("choice_committed", false))
			and (
				_node_modal_state == null
				or not _node_modal_state.is_taiji_elder_decision_phase()
			)
		):
			return {
				"accepted": false,
				"applied": false,
				"reason": "taiji_elder_sequence_incomplete",
			}
		return _execute_taiji_elder_action(action_id, requested_resolution_id)
	if (
		_node_modal_kind == "scripted_event"
		and action_id.begins_with("scripted_event:")
	):
		if (
			_node_modal_state == null
			or not _node_modal_state.is_scripted_event_decision_phase()
		):
			return {
				"accepted": false,
				"applied": false,
				"reason": "scripted_event_sequence_incomplete",
			}
		return _execute_scripted_event_action(action_id, requested_resolution_id)
	return {"accepted": false, "reason": "unknown_node_action"}

func _open_node_modal() -> void:
	# A node modal is a new opaque input owner. No reveal timer may survive into
	# it even if a future transition path opens the card early (GRT-019/GRT-058).
	_floor_reveal_state.cancel()
	_prepare_taiji_elder_visit()
	_prepare_scripted_event_visit()
	_node_modal_state.open(
		_current_node_id,
		_node_modal_kind,
		_run_state.export_economy(),
		_build_node_modal_actions()
	)
	if _node_modal_kind == "shop":
		_node_modal_state.set_shop_owned_items(_build_shop_owned_items())
		_prewarm_shop_trade_cells()
	_configure_training_stage_presentation()
	_node_modal_state.configure_button_audio(_get_cached_node_modal_render_module("game_audio"))
	_configure_guardian_spring_presentation()
	_configure_campfire_presentation()
	_configure_taiji_elder_presentation()
	_configure_scripted_event_presentation()
	_prepare_training_stats_panel()
	var shop_inventory := _get_shop_inventory_entry()
	if _node_modal_kind == "shop" and (
		shop_inventory.is_empty()
		or not bool(shop_inventory.get("accepted", false))
	):
		_node_modal_state.set_status_text(TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_SHOP_INVENTORY_UNAVAILABLE
		))
	elif _node_modal_kind == "training" and _get_training_offer_entry().is_empty():
		_node_modal_state.set_status_text(TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_TRAINING_OFFER_UNAVAILABLE
		))
	elif _node_modal_kind == "fallen_monk" and _build_fallen_monk_actions().is_empty():
		_node_modal_state.set_status_text(TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_MONK_OFFER_UNAVAILABLE
		))
	elif _node_modal_kind == "guardian_spring" and _build_guardian_spring_actions().is_empty():
		_node_modal_state.set_status_text(TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_SPRING_ACTION_UNAVAILABLE
		))


func _prewarm_shop_trade_cells() -> void:
	var card_renderer := _get_cached_node_modal_render_module(
		"runtime_perk_overlay_renderer"
	)
	if (
		card_renderer == null
		or not card_renderer.has_method("prewarm_tower_shop_cells")
	):
		return
	var model: Dictionary = _node_modal_state.build_view_model(
		TowerAscentNodeModalState.BASE_VIEW_SIZE
	)
	card_renderer.call(
		"prewarm_tower_shop_cells",
		model.get("actions", []),
		model.get("shop_owned_items", []),
		model,
		_get_cached_node_modal_render_module("active_item_hud_visuals")
	)

func _handle_node_modal_input(event: InputEvent) -> void:
	var view_size := _get_node_modal_view_size()
	if _handle_guardian_spring_prayer_result_owned_input(event, view_size):
		return
	if (
		_node_modal_kind == "scripted_event"
		and _handle_scripted_event_owned_input(event, view_size)
	):
		return
	if (
		_node_modal_kind == "taiji_elder"
		and _handle_taiji_elder_owned_input(event, view_size)
	):
		return
	if (
		_node_modal_kind == "rest"
		and _handle_campfire_owned_input(event, view_size)
	):
		return
	if (
		_node_modal_kind == "guardian_spring"
		and _node_modal_state.has_active_guardian_spring_ritual()
	):
		# GRT-050 policy: the full two-second ritual is unskippable. Every key,
		# pointer, wheel, and touch event is consumed and discarded, never deferred.
		return
	if (
		_node_modal_kind == "training"
		and _node_modal_state.has_training_timing_interaction()
	):
		_handle_training_timing_owned_input(event)
		return
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		_node_modal_state.cancel_pointer_press()
		if key_event.keycode in [KEY_UP, KEY_W]:
			_node_modal_state.move_selection(-1)
			return
		if key_event.keycode in [KEY_DOWN, KEY_S]:
			_node_modal_state.move_selection(1)
			return
		if key_event.keycode == KEY_PAGEUP:
			_node_modal_state.change_visible_page(-1)
			return
		if key_event.keycode == KEY_PAGEDOWN:
			_node_modal_state.change_visible_page(1)
			return
		if key_event.keycode == KEY_ESCAPE:
			if (
				_node_modal_kind == "rest"
				and not _rest_node.has_committed_choice(_current_node_id)
			):
				_node_modal_state.set_status_text(
					TowerAscentNodeModalLocalization.text(
						TowerAscentNodeModalLocalization.KEY_CAMPFIRE_CHOICE_REQUIRED
					)
				)
				return
			if (
				_node_modal_kind == "guardian_spring"
				and _guardian_spring_node.is_first_pick_pending()
			):
				_node_modal_state.set_status_text(TowerAscentNodeModalLocalization.text(
					TowerAscentNodeModalLocalization.KEY_SPRING_FIRST_PICK_REQUIRED
				))
				return
			if return_guardian_spring_browse():
				return
			_try_enter_route_aim_from_node_modal()
			return
		if key_event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			if _reveal_guardian_spring_menu():
				return
			_confirm_node_modal_action()
		return
	if event is InputEventMouseMotion:
		var motion_event := event as InputEventMouseMotion
		_node_modal_state.update_hover_at_position(motion_event.position, view_size)
		_node_modal_state.handle_button_hover_audio(event, view_size)
		return
	if event is InputEventScreenDrag:
		var drag_event := event as InputEventScreenDrag
		_node_modal_state.update_hover_at_position(drag_event.position, view_size)
		return
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_node_modal_state.change_visible_page(-1)
			return
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_node_modal_state.change_visible_page(1)
			return
		if mouse_event.button_index == MOUSE_BUTTON_RIGHT:
			if mouse_event.pressed and _node_modal_kind == "shop":
				_node_modal_state.cancel_pointer_press()
				var sale_action: Dictionary = _node_modal_state.get_shop_sale_action_at(
					mouse_event.position,
					view_size
				)
				if not sale_action.is_empty():
					_confirm_node_modal_action(sale_action)
			return
		if mouse_event.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse_event.pressed:
			_node_modal_state.begin_pointer_press(mouse_event.position, view_size)
		else:
			var released_action: Dictionary = _node_modal_state.release_pointer_at_position(
				mouse_event.position,
				view_size
			)
			if str(released_action.get("_modal_control", "")) == "guardian_statue":
				_reveal_guardian_spring_menu()
				return
			if str(released_action.get("_modal_control", "")) == "page":
				return
			if not released_action.is_empty():
				_confirm_node_modal_action(released_action)
		return
	if event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if touch_event.pressed:
			_node_modal_state.begin_pointer_press(touch_event.position, view_size)
		else:
			var released_action: Dictionary = _node_modal_state.release_pointer_at_position(
				touch_event.position,
				view_size
			)
			if str(released_action.get("_modal_control", "")) == "guardian_statue":
				_reveal_guardian_spring_menu()
				return
			if str(released_action.get("_modal_control", "")) == "page":
				return
			if not released_action.is_empty():
				_confirm_node_modal_action(released_action)


func _handle_guardian_spring_prayer_result_owned_input(event: InputEvent, view_size: Vector2) -> bool:
	return _node_modal_kind == "guardian_spring" and _node_modal_state.handle_guardian_spring_prayer_result_input(event, view_size)


func _handle_campfire_owned_input(event: InputEvent, view_size: Vector2) -> bool:
	if _node_modal_state.is_campfire_dialogue_phase():
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if (
				key_event.pressed
				and not key_event.echo
				and key_event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
			):
				_advance_node_dialogue("rest")
		elif event is InputEventMouseButton:
			var mouse_event := event as InputEventMouseButton
			if mouse_event.button_index == MOUSE_BUTTON_LEFT:
				if mouse_event.pressed:
					_node_modal_state.begin_campfire_dialogue_press(
						mouse_event.position,
						view_size
					)
				elif _node_modal_state.release_campfire_dialogue_press(
					mouse_event.position,
					view_size
				):
					_advance_node_dialogue("rest")
		elif event is InputEventScreenTouch:
			var touch_event := event as InputEventScreenTouch
			if touch_event.pressed:
				_node_modal_state.begin_campfire_dialogue_press(
					touch_event.position,
					view_size
				)
			elif _node_modal_state.release_campfire_dialogue_press(
				touch_event.position,
				view_size
			):
				_advance_node_dialogue("rest")
		return true
	if _node_modal_state.has_campfire_sequence_input_lock():
		# A defensive lock remains for transition-only sequence phases without copy.
		return true
	if not _node_modal_state.has_campfire_ignition_interaction():
		return false
	if event is InputEventMouseMotion:
		_node_modal_state.update_hover_at_position(
			(event as InputEventMouseMotion).position,
			view_size
		)
		return true
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			if mouse_event.pressed:
				_node_modal_state.begin_pointer_press(mouse_event.position, view_size)
			else:
				var control: Dictionary = _node_modal_state.release_pointer_at_position(
					mouse_event.position,
					view_size
				)
				if str(control.get("_modal_control", "")) == "campfire_ignite":
					_ignite_campfire_with_autosave()
		return true
	if event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if touch_event.pressed:
			_node_modal_state.begin_pointer_press(touch_event.position, view_size)
		else:
			var control: Dictionary = _node_modal_state.release_pointer_at_position(
				touch_event.position,
				view_size
			)
			if str(control.get("_modal_control", "")) == "campfire_ignite":
				_ignite_campfire_with_autosave()
		return true
	return true


func _handle_taiji_elder_owned_input(event: InputEvent, view_size: Vector2) -> bool:
	if _node_modal_state == null or not _node_modal_state.has_taiji_elder_presentation():
		return false
	if (
		_node_modal_state.is_taiji_elder_dialogue_phase()
		or _node_modal_state.is_taiji_elder_result_phase()
	):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if (
				key_event.pressed
				and not key_event.echo
				and key_event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
			):
				_advance_node_dialogue("taiji_elder")
		elif event is InputEventMouseButton:
			var mouse_event := event as InputEventMouseButton
			if mouse_event.button_index == MOUSE_BUTTON_LEFT:
				if mouse_event.pressed:
					_node_modal_state.begin_taiji_elder_dialogue_press(
						mouse_event.position,
						view_size
					)
				elif _node_modal_state.release_taiji_elder_dialogue_press(
					mouse_event.position,
					view_size
				):
					_advance_node_dialogue("taiji_elder")
		elif event is InputEventScreenTouch:
			var touch_event := event as InputEventScreenTouch
			if touch_event.pressed:
				_node_modal_state.begin_taiji_elder_dialogue_press(
					touch_event.position,
					view_size
				)
			elif _node_modal_state.release_taiji_elder_dialogue_press(
				touch_event.position,
				view_size
			):
				_advance_node_dialogue("taiji_elder")
		return true
	if not _node_modal_state.is_taiji_elder_decision_phase():
		return true
	_node_modal_state.handle_button_hover_audio(event, view_size)
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return true
		if key_event.keycode in [KEY_LEFT, KEY_A, KEY_UP, KEY_W]:
			_node_modal_state.move_taiji_elder_selection(-1)
			return true
		if key_event.keycode in [KEY_RIGHT, KEY_D, KEY_DOWN, KEY_S]:
			_node_modal_state.move_taiji_elder_selection(1)
			return true
		if key_event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_confirm_node_modal_action()
		return true
	if event is InputEventMouseMotion:
		_node_modal_state.update_hover_at_position(
			(event as InputEventMouseMotion).position,
			view_size
		)
		return true
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index != MOUSE_BUTTON_LEFT:
			return true
		if mouse_event.pressed:
			_node_modal_state.begin_pointer_press(mouse_event.position, view_size)
		else:
			var action: Dictionary = _node_modal_state.release_pointer_at_position(
				mouse_event.position,
				view_size
			)
			if not action.is_empty():
				_confirm_node_modal_action(action)
		return true
	if event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if touch_event.pressed:
			_node_modal_state.begin_pointer_press(touch_event.position, view_size)
		else:
			var action: Dictionary = _node_modal_state.release_pointer_at_position(
				touch_event.position,
				view_size
			)
			if not action.is_empty():
				_confirm_node_modal_action(action)
		return true
	return true


func _handle_scripted_event_owned_input(event: InputEvent, view_size: Vector2) -> bool:
	if (
		_node_modal_state == null
		or not _node_modal_state.has_scripted_event_presentation()
	):
		return false
	if _node_modal_state.is_scripted_event_dialogue_phase():
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if (
				key_event.pressed
				and not key_event.echo
				and key_event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
			):
				_advance_node_dialogue("scripted_event")
		elif event is InputEventMouseButton:
			var mouse_event := event as InputEventMouseButton
			if mouse_event.button_index == MOUSE_BUTTON_LEFT:
				if mouse_event.pressed:
					_node_modal_state.begin_scripted_event_dialogue_press(
						mouse_event.position,
						view_size
					)
				elif _node_modal_state.release_scripted_event_dialogue_press(
					mouse_event.position,
					view_size
				):
					_advance_node_dialogue("scripted_event")
		elif event is InputEventScreenTouch:
			var touch_event := event as InputEventScreenTouch
			if touch_event.pressed:
				_node_modal_state.begin_scripted_event_dialogue_press(
					touch_event.position,
					view_size
				)
			elif _node_modal_state.release_scripted_event_dialogue_press(
				touch_event.position,
				view_size
			):
				_advance_node_dialogue("scripted_event")
		return true
	return not _node_modal_state.is_scripted_event_decision_phase()


func _advance_node_dialogue(kind: String) -> void:
	_run_save_action(Callable(self, "_advance_node_dialogue_scoped").bind(kind))


func _advance_node_dialogue_scoped(kind: String) -> void:
	var before := _node_dialogue_save_progress(kind)
	match kind:
		"rest":
			_node_modal_state.advance_campfire_dialogue()
		"taiji_elder":
			_node_modal_state.advance_taiji_elder_interactive_dialogue()
			_mark_taiji_elder_confirmation_ready_if_requested()
		"scripted_event":
			_node_modal_state.advance_scripted_event_dialogue()
	_request_run_autosave(_node_dialogue_save_progress(kind) != before, {"accepted": true})


func _node_dialogue_save_progress(kind: String) -> Array:
	var state: Dictionary = {}
	match kind:
		"rest": state = _node_modal_state.export_campfire_presentation_state()
		"taiji_elder": state = _node_modal_state.export_taiji_elder_presentation_state()
		"scripted_event": state = _node_modal_state.export_scripted_event_presentation_state()
	var dialogue: Dictionary = state.get("rpg_dialogue_state", {})
	# Ignore typing, pointer, selection and effect clocks. Only a completed line
	# or presentation phase is a semantic dialogue checkpoint.
	return [state.get("phase"), state.get("dialogue_scope", state.get("rpg_dialogue_scope")),
		state.get("dialogue_index"), state.get("route_ready"),
		dialogue.get("line_index"), dialogue.get("completed")]


func _ignite_campfire_with_autosave() -> void:
	var changed: bool = _node_modal_state.ignite_campfire()
	_request_run_autosave(changed, {"accepted": changed})


func _handle_training_timing_owned_input(event: InputEvent) -> void:
	# GRT-019/GRT-022: while the gauge owns input, no press can arm another card,
	# page control, or the end-work footer. The stop happens on the new press, so
	# the release cannot be reinterpreted after the timing state becomes resolved.
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		if key_event.keycode == KEY_ESCAPE:
			if _node_modal_state.has_running_training_timing():
				_cancel_training_timing()
			else:
				_enter_route_aim(true)
			return
		if (
			_node_modal_state.has_running_training_timing()
			and key_event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
		):
			_resolve_training_timing()
		return
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if (
			_node_modal_state.has_running_training_timing()
			and mouse_event.button_index == MOUSE_BUTTON_LEFT
			and mouse_event.pressed
		):
			_resolve_training_timing()
		return
	if event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if _node_modal_state.has_running_training_timing() and touch_event.pressed:
			_resolve_training_timing()


func _get_node_modal_view_size() -> Vector2:
	if (
		_active_owner != null
		and _active_owner.has_method("is_inside_tree")
		and bool(_active_owner.is_inside_tree())
		and _active_owner.has_method("get_viewport_rect")
	):
		var viewport_rect_value: Variant = _active_owner.get_viewport_rect()
		if viewport_rect_value is Rect2:
			var viewport_size := (viewport_rect_value as Rect2).size
			if viewport_size.x > 0.0 and viewport_size.y > 0.0:
				return viewport_size
	return TowerAscentNodeModalState.BASE_VIEW_SIZE

func _confirm_node_modal_action(pointer_action: Dictionary = {}) -> void:
	_run_save_action(Callable(self, "_confirm_node_modal_action_scoped").bind(pointer_action))


func _confirm_node_modal_action_scoped(pointer_action: Dictionary) -> void:
	var action: Dictionary = (
		pointer_action.duplicate(true)
		if not pointer_action.is_empty()
		else _node_modal_state.get_selected_action()
	)
	if action.is_empty():
		return
	action["_feedback_index"] = _node_modal_state.get_action_index_by_id(
		str(action.get("id", ""))
	)
	if not bool(action.get("enabled", true)):
		var unavailable_reason := str(action.get("unavailable_reason", ""))
		if unavailable_reason.strip_edges().is_empty():
			unavailable_reason = TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_STATUS_DISABLED
			)
		_node_modal_state.set_status_text(unavailable_reason)
		_node_modal_state.record_action_feedback(action, {
			"accepted": false,
			"applied": false,
			"reason": str(action.get("disabled_reason", "disabled")),
			"message": unavailable_reason,
		}, _get_node_modal_view_size())
		return
	_node_modal_state.play_action_audio(action)
	if str(action.get("id", "")) == TowerAscentNodeModalState.ACTION_END_WORK:
		if return_guardian_spring_browse():
			return
		_try_enter_route_aim_from_node_modal()
		return
	if (
		_node_modal_kind == "training"
		and str(action.get("id", "")).begins_with("training_")
	):
		var timing_result := _begin_training_timing_action(action)
		if not bool(timing_result.get("prepared", false)):
			_node_modal_state.record_action_feedback(
				action,
				timing_result,
				_get_node_modal_view_size()
			)
			_node_modal_state.set_status_text(_player_facing_node_status(timing_result))
		return
	var payload_value: Variant = action.get("payload", {})
	var payload: Dictionary = payload_value as Dictionary if payload_value is Dictionary else {}
	if (
		_node_modal_kind == "guardian_spring"
		and str(payload.get("operation", "")) in ["palm", "prayer"]
		and _node_modal_state.begin_guardian_spring_ritual(action)
	):
		return
	var action_result := execute_node_action(str(action.get("id", "")))
	_node_modal_state.record_action_feedback(
		action,
		action_result,
		_get_node_modal_view_size()
	)
	if not bool(action_result.get("accepted", false)):
		_node_modal_state.set_status_text(_player_facing_node_status(action_result))


func _try_enter_route_aim_from_node_modal() -> bool:
	# A comparison overlay is part of the Spring node transaction. Never close
	# the backing NODE_MODAL while that transaction is pending: the public input
	# route gives ESC to the overlay, which cancels it and clears runtime state.
	if (
		_node_modal_kind == "guardian_spring"
		and (
			_guardian_spring_node.has_pending_browse_compare()
			or _guardian_spring_node.has_pending_chosik_swap()
			or _guardian_spring_node.is_first_pick_pending()
		)
	):
		_node_modal_state.set_status_text(TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_SPRING_ACTION_UNAVAILABLE
		))
		return false
	if (
		_node_modal_kind == "fallen_monk"
		and _fallen_monk_node.has_pending_chosik_swap()
	):
		_node_modal_state.set_status_text(TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_MONK_OFFER_UNAVAILABLE
		))
		return false
	if (
		_node_modal_kind == "rest"
		and not _rest_node.has_committed_choice(_current_node_id)
	):
		_node_modal_state.set_status_text(TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_CAMPFIRE_CHOICE_REQUIRED
		))
		return false
	if (
		_node_modal_kind == "taiji_elder"
		and not bool(_taiji_elder_node.get_modal_snapshot(
			_current_node_id
		).get("choice_committed", false))
	):
		_node_modal_state.set_status_text(
			TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_STATUS_DISABLED
			)
		)
		return false
	if (
		_node_modal_kind == "scripted_event"
		and (not _scripted_event_node.has_committed_choice(_current_node_id)
			or _scripted_event_node.has_unresolved_combat(_current_node_id))
	):
		_node_modal_state.set_status_text(
			TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_STATUS_DISABLED
			)
		)
		return false
	_guardian_spring_auto_route_pending = false
	_guardian_spring_auto_route_elapsed_sec = 0.0
	_guardian_spring_auto_route_update_count = 0
	return _enter_route_aim(true)


func _configure_training_stage_presentation() -> void:
	if _node_modal_kind != "training" or _node_modal_state == null:
		return
	var texture_cache: Dictionary = {}
	var resources := _get_cached_node_modal_render_module("battle_resources")
	if resources != null and resources.has_method("get_resource_cache"):
		var cache_value: Variant = resources.get_resource_cache()
		if cache_value is Dictionary:
			texture_cache = cache_value as Dictionary
	var selected_character_type := "smasher"
	if _active_owner != null:
		var character_value: Variant = _active_owner.get("selected_character_type")
		if character_value != null:
			selected_character_type = str(character_value)
	var audio := _get_cached_node_modal_render_module("game_audio")
	_node_modal_state.configure_training_stage_presentation(
		selected_character_type,
		texture_cache,
		audio
	)


func _configure_guardian_spring_presentation() -> void:
	if _node_modal_kind != "guardian_spring" or _node_modal_state == null:
		return
	var bundle := get_guardian_spring_presentation_asset_bundle()
	var acquisition_target_pos := TowerAscentTuning.route_acquisition_target(PlayfieldWidthPolicy.get_width(_active_owner))
	var view_size := _get_node_modal_view_size()
	if (
		bool(bundle.get("ready", false))
		and _guardian_spring_absorption_target_resolver != null
		and _guardian_spring_absorption_target_resolver.has_method("resolve_target")
	):
		var target_value: Variant = _guardian_spring_absorption_target_resolver.call(
			"resolve_target",
			{
				"id": "unlock_soul_summon_art",
				"unlocks_skill": "soul_summon_art",
				"is_skill_manual": true,
				"start_card_kind": "chosik",
			},
			_active_owner,
			_active_registry,
			view_size
		)
		if target_value is Dictionary:
			var target: Dictionary = target_value as Dictionary
			if target.get("target_pos", null) is Vector2:
				var screen_target: Vector2 = target.get("target_pos", acquisition_target_pos)
				var content_scale := minf(
					maxf(1.0, view_size.x) / TowerAscentNodeModalState.BASE_VIEW_SIZE.x,
					maxf(1.0, view_size.y) / TowerAscentNodeModalState.BASE_VIEW_SIZE.y
				)
				var content_offset := (
					view_size - TowerAscentNodeModalState.BASE_VIEW_SIZE * content_scale
				) * 0.5
				acquisition_target_pos = (
					(screen_target - content_offset) / maxf(0.001, content_scale)
				)
	_node_modal_state.configure_guardian_spring_presentation(
		bool(bundle.get("ready", false)),
		acquisition_target_pos,
		_get_cached_node_modal_render_module("game_audio")
	)


func _configure_campfire_presentation() -> void:
	if _node_modal_kind != "rest" or _node_modal_state == null:
		return
	var committed_action_id: String = _rest_node.get_committed_action_id(
		_current_node_id
	)
	_node_modal_state.configure_campfire_presentation(
		committed_action_id,
		_rest_node.build_presentation_lines(committed_action_id),
		_get_cached_node_modal_render_module("game_audio")
	)


func _prepare_taiji_elder_visit() -> void:
	if _node_modal_kind != "taiji_elder":
		return
	var offer: Dictionary = _taiji_elder_node.begin_visit(
		_current_node_id,
		_map_seed,
		_active_owner,
		_active_registry
	)
	if not bool(offer.get("accepted", false)) or not bool(
		offer.get("auto_resolve", false)
	):
		return
	_taiji_elder_node.resolve_exchange(
		false,
		_make_resolution_id(_current_node_id, "taiji_elder:auto_decline"),
		_current_node_id,
		_resolution_ids,
		_active_owner,
		_active_registry
	)


func _configure_taiji_elder_presentation() -> void:
	if _node_modal_kind != "taiji_elder" or _node_modal_state == null:
		return
	_node_modal_state.configure_taiji_elder_presentation(
		_taiji_elder_node.get_modal_snapshot(_current_node_id)
	)


func _current_scripted_event_id() -> String:
	var resolution: Dictionary = _question_node_pool.get_resolved_node(_current_node_id)
	return str(resolution.get("event_id", ""))


func _prepare_scripted_event_visit() -> void:
	if _node_modal_kind != "scripted_event":
		return
	_scripted_event_node.begin_visit(
		_current_scripted_event_id(),
		_current_node_id,
		_map_seed,
		_active_owner,
		_active_registry,
		_guardian_spring_node.export_state()
	)


func _configure_scripted_event_presentation() -> void:
	if _node_modal_kind != "scripted_event" or _node_modal_state == null:
		return
	_node_modal_state.configure_scripted_event_presentation(
		_scripted_event_node.get_modal_snapshot(_current_node_id)
	)


func _mark_taiji_elder_confirmation_ready_if_requested() -> bool:
	if (
		_node_modal_kind != "taiji_elder"
		or _node_modal_state == null
		or not _node_modal_state.take_taiji_elder_confirmation_ready()
	):
		return false
	var result: Dictionary = _taiji_elder_node.mark_confirmation_ready(
		_current_node_id
	)
	_node_modal_state.set_actions(_build_taiji_elder_actions())
	# The dialogue action publishes after this readiness and its presentation.
	return bool(result.get("accepted", false))


func _reveal_guardian_spring_menu() -> bool:
	if (
		_node_modal_kind != "guardian_spring"
		or _node_modal_state == null
		or not _node_modal_state.reveal_guardian_spring_menu()
	):
		return false
	_node_modal_state.set_status_text(TowerAscentNodeModalLocalization.text(
		TowerAscentNodeModalLocalization.KEY_SPRING_STATUE_DIALOGUE
	))
	return true

func _build_node_modal_actions() -> Array[Dictionary]:
	if _node_modal_kind == "shop":
		return _build_shop_actions()
	if _node_modal_kind == "training":
		return _build_training_actions()
	if _node_modal_kind == "fallen_monk":
		return _build_fallen_monk_actions()
	if _node_modal_kind == "guardian_spring":
		return _build_guardian_spring_actions()
	if _node_modal_kind == "rest":
		return _build_rest_actions()
	if _node_modal_kind == "taiji_elder":
		return _build_taiji_elder_actions()
	if _node_modal_kind == "scripted_event":
		return _scripted_event_node.build_actions(_current_node_id, {}, self, _run_state)
	return []


func _execute_scripted_event_action(
	action_id: String,
	requested_resolution_id: String = ""
) -> Dictionary:
	var save_before: Dictionary = _scripted_event_node.export_state()
	var resolution_id := requested_resolution_id.strip_edges()
	if resolution_id.is_empty():
		resolution_id = _make_resolution_id(_current_node_id, action_id)
	var result: Dictionary = _scripted_event_node.execute_action(
		action_id,
		resolution_id,
		_current_node_id,
		_run_state,
		_resolution_ids,
		{},
		self,
		_active_owner,
		_active_registry
	)
	_node_modal_state.set_actions(_build_node_modal_actions())
	_node_modal_state.set_balances(_run_state.export_economy())
	if bool(result.get("accepted", false)):
		_play_scripted_event_currency_fx(result)
	if bool(result.get("accepted", false)) or not (result.get("presentation_lines", []) as Array).is_empty():
		_node_modal_state.begin_scripted_event_action_result(
			result,
			_scripted_event_node.get_modal_snapshot(_current_node_id)
		)
	_node_modal_state.set_status_text(_player_facing_node_status(result))
	_request_scripted_event_autosave(save_before, result)
	return result


func _request_scripted_event_autosave(before: Dictionary, result: Dictionary) -> void:
	_request_run_autosave(_scripted_event_node.export_state() != before, result)


func _build_taiji_elder_actions() -> Array[Dictionary]:
	return _taiji_elder_node.build_actions(_current_node_id)


func _execute_taiji_elder_action(
	action_id: String,
	requested_resolution_id: String = ""
) -> Dictionary:
	if action_id not in [
		TowerAscentTaijiElderNode.ACTION_ACCEPT,
		TowerAscentTaijiElderNode.ACTION_DECLINE,
	]:
		return {"accepted": false, "applied": false, "reason": "unknown_taiji_elder_action"}
	var save_before: Dictionary = _taiji_elder_node.build_save_snapshot()
	var resolution_id := requested_resolution_id.strip_edges()
	if resolution_id.is_empty():
		resolution_id = _make_resolution_id(_current_node_id, action_id)
	var result: Dictionary = _taiji_elder_node.resolve_exchange(
		action_id == TowerAscentTaijiElderNode.ACTION_ACCEPT,
		resolution_id,
		_current_node_id,
		_resolution_ids,
		_active_owner,
		_active_registry
	)
	_node_modal_state.set_actions(_build_taiji_elder_actions())
	if bool(result.get("choice_committed", false)) and bool(
		result.get("applied", false)
	):
		if bool(result.get("accepted_exchange", false)):
			_capture_runtime_perk_build_state()
		_node_modal_state.begin_taiji_elder_result(
			bool(result.get("accepted_exchange", false))
		)
	_node_modal_state.set_status_text(_player_facing_node_status(result))
	_request_run_autosave(_taiji_elder_node.build_save_snapshot() != save_before, result)
	return result

func _build_fallen_monk_actions() -> Array[Dictionary]:
	return _fallen_monk_node.build_actions(
		_current_node_id,
		_map_seed,
		_run_state,
		_active_owner,
		_active_registry,
		self
	)

func _execute_fallen_monk_action(
	action_id: String,
	requested_resolution_id: String = ""
) -> Dictionary:
	return _run_save_action(Callable(self, "_execute_fallen_monk_action_scoped").bind(action_id, requested_resolution_id)) as Dictionary


func _execute_fallen_monk_action_scoped(
	action_id: String,
	requested_resolution_id: String = ""
) -> Dictionary:
	var save_before: Array = _fallen_monk_node.get_history()
	var resolution_id := requested_resolution_id.strip_edges()
	if resolution_id.is_empty():
		resolution_id = _make_resolution_id(_current_node_id, action_id)
	var result: Dictionary = _fallen_monk_node.execute_action(
		action_id,
		resolution_id,
		_current_node_id,
		_map_seed,
		_run_state,
		_resolution_ids,
		_node_action_transaction,
		_active_owner,
		_active_registry,
		self
	)
	if bool(result.get("accepted", false)) and bool(result.get("applied", false)):
		_build_state["chosik"] = _fallen_monk_node.get_history()
		_build_state["runtime_perk_snapshot"] = _fallen_monk_node.get_runtime_snapshot()
	_refresh_fallen_monk_modal(_player_facing_node_status(result))
	_request_run_autosave(_fallen_monk_node.get_history() != save_before, result)
	return result

func _refresh_fallen_monk_modal(status_text: String) -> void:
	_node_modal_state.set_actions(_build_fallen_monk_actions())
	_node_modal_state.set_balances(_run_state.export_economy())
	_node_modal_state.set_status_text(status_text)

func _build_guardian_spring_actions() -> Array[Dictionary]:
	return _guardian_spring_node.build_actions(
		_current_node_id,
		_map_seed,
		_run_state,
		_active_owner,
		_active_registry,
		self
	)

func _execute_guardian_spring_action(
	action_id: String,
	requested_resolution_id: String = ""
) -> Dictionary:
	return _run_save_action(Callable(self, "_execute_guardian_spring_action_scoped").bind(action_id, requested_resolution_id)) as Dictionary


func _execute_guardian_spring_action_scoped(
	action_id: String,
	requested_resolution_id: String = ""
) -> Dictionary:
	var save_before: Dictionary = _guardian_spring_node.export_state()
	var resolution_id := requested_resolution_id.strip_edges()
	if resolution_id.is_empty():
		resolution_id = _make_resolution_id(_current_node_id, action_id)
	var result: Dictionary = _guardian_spring_node.execute_action(
		action_id,
		resolution_id,
		_current_node_id,
		_map_seed,
		_run_state,
		_resolution_ids,
		_node_action_transaction,
		_active_owner,
		_active_registry,
		self
	)
	_guardian_state = _guardian_spring_node.export_state()
	_guardian_spring_node.sync_owner_projection(_active_owner, _run_state, _active_registry)
	_refresh_guardian_spring_modal(_player_facing_node_status(result))
	_arm_guardian_spring_auto_route(result)
	_request_run_autosave(_guardian_state != save_before and not has_pending_guardian_spring_chosik_swap(), result)
	return result

func _refresh_guardian_spring_modal(status_text: String) -> void:
	_node_modal_state.set_actions(_build_guardian_spring_actions())
	_node_modal_state.set_balances(_run_state.export_economy())
	_node_modal_state.set_status_text(status_text)


func _complete_guardian_spring_ritual_if_ready() -> bool:
	if _node_modal_kind != "guardian_spring" or _node_modal_state == null:
		return false
	var action: Dictionary = _node_modal_state.take_completed_guardian_spring_action()
	if action.is_empty():
		return false
	return bool(_run_save_action(Callable(self, "_complete_guardian_spring_ritual_action").bind(action)))


func _complete_guardian_spring_ritual_action(action: Dictionary) -> bool:
	action["_feedback_index"] = _node_modal_state.get_action_index_by_id(
		str(action.get("id", ""))
	)
	var action_result := execute_node_action(str(action.get("id", "")))
	_node_modal_state.record_action_feedback(action, action_result)
	var payload: Dictionary = action.get("payload", {})
	if bool(action_result.get("accepted", false)) and bool(action_result.get("applied", false)) and str(payload.get("operation", "")) == "prayer":
		var line := TowerAscentNodeModalLocalization.text(TowerAscentNodeModalLocalization.KEY_SPRING_PRAYER_RESULT_LINE, {
			"bonus": TowerAscentNodeModalLocalization.format_bonus_pct(TowerAscentTuning.TEMP_SPRING_PRAYER_STAT_BONUS_PCT),
		})
		_node_modal_state.begin_guardian_spring_prayer_result(line, _node_modal_state.get_guardian_spring_prayer_portrait(), "")
	return true


func has_pending_guardian_spring_confirmation() -> bool:
	return (
		_node_modal_kind == "guardian_spring"
		and _node_modal_state != null
		and _node_modal_state.has_guardian_spring_confirmation()
	)


func handle_guardian_spring_confirmation_input(
	event: InputEvent,
	view_size: Vector2
) -> bool:
	if not has_pending_guardian_spring_confirmation():
		return false
	return _node_modal_state.handle_guardian_spring_confirmation_input(event, view_size)


func has_pending_guardian_spring_chosik_swap() -> bool:
	if _node_modal_kind == "fallen_monk":
		return _fallen_monk_node.has_pending_chosik_swap()
	if _node_modal_kind == "guardian_spring":
		return _guardian_spring_node.has_pending_chosik_swap()
	return false


func cancel_guardian_spring_chosik_swap() -> Dictionary:
	var had_pending := has_pending_guardian_spring_chosik_swap()
	if _node_modal_kind == "fallen_monk":
		var monk_result: Dictionary = _fallen_monk_node.cancel_chosik_swap(
			_active_owner,
			_active_registry
		)
		if bool(monk_result.get("handled", false)):
			_refresh_fallen_monk_modal("")
		_request_run_autosave(had_pending, monk_result)
		return monk_result
	var result: Dictionary = _guardian_spring_node.cancel_chosik_swap(
		_active_owner,
		_active_registry,
		_run_state
	)
	if bool(result.get("handled", false)):
		_guardian_state = _guardian_spring_node.export_state()
		_refresh_guardian_spring_modal("")
	_request_run_autosave(had_pending, result)
	return result


func commit_guardian_spring_chosik_swap() -> Dictionary:
	return _run_save_action(Callable(self, "commit_guardian_spring_chosik_swap_scoped")) as Dictionary


func commit_guardian_spring_chosik_swap_scoped() -> Dictionary:
	var save_before: Dictionary = _guardian_spring_node.export_state()
	var monk_before: Array = _fallen_monk_node.get_history()
	if _node_modal_kind == "fallen_monk":
		var monk_result: Dictionary = _fallen_monk_node.commit_chosik_swap(
			_run_state,
			_resolution_ids,
			_node_action_transaction,
			_active_owner,
			_active_registry,
			self
		)
		if not bool(monk_result.get("handled", false)):
			return monk_result
		if bool(monk_result.get("accepted", false)) and bool(monk_result.get("applied", false)):
			_build_state["chosik"] = _fallen_monk_node.get_history()
			_build_state["runtime_perk_snapshot"] = _fallen_monk_node.get_runtime_snapshot()
		_refresh_fallen_monk_modal(_player_facing_node_status(monk_result))
		_request_run_autosave(_fallen_monk_node.get_history() != monk_before, monk_result)
		return monk_result
	var pending_action_id := "guardian_spring:palm"
	var result: Dictionary = _guardian_spring_node.commit_chosik_swap(
		_run_state,
		_resolution_ids,
		_node_action_transaction,
		_active_owner,
		_active_registry
	)
	if not bool(result.get("handled", false)):
		return result
	_guardian_state = _guardian_spring_node.export_state()
	_guardian_spring_node.sync_owner_projection(_active_owner, _run_state, _active_registry)
	_refresh_guardian_spring_modal(_player_facing_node_status(result))
	if bool(result.get("accepted", false)) and bool(result.get("applied", false)):
		var feedback_action := {
			"id": pending_action_id,
			"_feedback_index": _node_modal_state.get_action_index_by_id(pending_action_id),
		}
		_node_modal_state.record_action_feedback(feedback_action, result)
	_arm_guardian_spring_auto_route(result)
	_request_run_autosave(_guardian_state != save_before, result)
	return result


func _resolve_guardian_spring_chosik_swap_if_ready() -> bool:
	if not has_pending_guardian_spring_chosik_swap():
		return false
	var runtime_state := _get_registry_instance(_active_registry, "runtime_perk_state")
	if (
		runtime_state != null
		and runtime_state.has_method("has_pending_unlock_swap")
		and bool(runtime_state.call("has_pending_unlock_swap"))
	):
		return false
	var result := commit_guardian_spring_chosik_swap()
	return bool(result.get("handled", false))


func _arm_guardian_spring_auto_route(result: Dictionary) -> void:
	if not bool(result.get("accepted", false)) or not bool(result.get("applied", false)):
		return
	var record := _dictionary_copy(result.get("record", {}))
	if str(record.get("operation", "")) not in ["palm", "prayer", "first_pick", "browse_candidate"]:
		return
	if _guardian_spring_node.is_first_pick_pending():
		return
	_guardian_spring_auto_route_pending = true
	_guardian_spring_auto_route_elapsed_sec = 0.0
	_guardian_spring_auto_route_update_count = 0


func _rearm_guardian_spring_auto_route_after_restore() -> void:
	# The pending flag is transient and not persisted. A save taken right after
	# a Gold purchase (autosave fires on commit) must still leave the visit on
	# restore instead of parking the player on a modal with every card disabled.
	if _guardian_spring_node.has_pending_browse_compare() or _guardian_spring_node.is_first_pick_pending():
		return
	for record in _guardian_spring_node.get_history():
		if str(record.get("node_id", "")) == _current_node_id and str(record.get("operation", "")) == "prayer":
			# Prayer results are transient. A committed prayer restores the menu,
			# never its animation, typewriter, audio or transaction dispatch.
			_node_modal_state.reveal_guardian_spring_menu()
			return
		if (
			str(record.get("node_id", "")) == _current_node_id
			and str(record.get("operation", "")) == "browse_candidate"
		):
			_guardian_spring_auto_route_pending = true
			_guardian_spring_auto_route_elapsed_sec = 0.0
			_guardian_spring_auto_route_update_count = 0
			return


func _advance_guardian_spring_auto_route(delta: float) -> bool:
	if not _guardian_spring_auto_route_pending:
		return false
	if (
		_phase != PHASE_NODE_MODAL
		or _node_modal_kind != "guardian_spring"
		or _is_lingpet_acquire_cutin_active()
		or _node_modal_state.has_active_guardian_spring_ritual()
		or has_pending_guardian_spring_chosik_swap()
		or _guardian_spring_node.is_first_pick_pending()
	):
		return false
	_guardian_spring_auto_route_update_count += 1
	_guardian_spring_auto_route_elapsed_sec += maxf(0.0, delta)
	# Two selective updates guarantee at least one drawable receipt frame even if
	# the first update carries a large wall-time delta from the completed ritual.
	if (
		_guardian_spring_auto_route_update_count < 2
		or _guardian_spring_auto_route_elapsed_sec < GUARDIAN_SPRING_AUTO_ROUTE_HOLD_SEC
	):
		return false
	_guardian_spring_auto_route_pending = false
	_guardian_spring_auto_route_elapsed_sec = 0.0
	_guardian_spring_auto_route_update_count = 0
	return _try_enter_route_aim_from_node_modal()


# NODE_MODAL 위에 열린 정보창(TAB). 입력만 막고 탑 갱신을 계속 돌리면 수호의 샘터 기도 뒤
# 자동 경로 진행이 정보창 뒤에서 ROUTE_AIM 으로 넘어가 저장 스냅샷까지 바뀐다(리뷰
# d62eb8eb6 P2). 선택 갱신 레인은 이 술어가 참인 동안 노드 모달 프레젠테이션·의식 완료·
# 자동 경로 타이머를 모두 얼린다. 셀렉티브 핫패스에서 샘플되므로 캐시 조회만 한다.
func _is_node_modal_side_overlay_active() -> bool:
	var info := _get_cached_registry_instance(_active_registry, "character_info_overlay")
	return (
		info != null
		and info.has_method("is_active")
		and bool(info.call("is_active"))
	)


func _is_lingpet_acquire_cutin_active() -> bool:
	# This predicate is sampled by the selective hot path. An active cut-in can
	# only belong to an already-instantiated runtime, so never sync-create one.
	var runtime := _get_cached_registry_instance(_active_registry, "lingpet_egg_runtime")
	return (
		runtime != null
		and runtime.has_method("is_acquire_cutin_active")
		and bool(runtime.call("is_acquire_cutin_active"))
	)


func has_pending_guardian_spring_browse_compare(pet_id: String = "") -> bool:
	return _guardian_spring_node.has_pending_browse_compare(pet_id)


func return_guardian_spring_browse() -> bool:
	if (
		_node_modal_kind != "guardian_spring"
		or not _guardian_spring_node.is_browse_view_active(_current_node_id, _map_seed)
	):
		return false
	var save_before: Dictionary = _guardian_spring_node.export_state()
	var result: Dictionary = _guardian_spring_node.return_from_browse(
		_current_node_id,
		_map_seed
	)
	if not bool(result.get("handled", false)):
		return false
	if bool(result.get("accepted", false)):
		_guardian_state = _guardian_spring_node.export_state()
		_refresh_guardian_spring_modal("")
	else:
		_node_modal_state.set_status_text(_player_facing_node_status(result))
	_request_run_autosave(_guardian_spring_node.export_state() != save_before, result)
	return true


func cancel_guardian_spring_browse_compare() -> Dictionary:
	var save_before: Dictionary = _guardian_spring_node.export_state()
	var result: Dictionary = _guardian_spring_node.cancel_browse_compare()
	if bool(result.get("handled", false)):
		_guardian_state = _guardian_spring_node.export_state()
		_refresh_guardian_spring_modal("")
	_request_run_autosave(_guardian_spring_node.export_state() != save_before, result)
	return result


func commit_guardian_spring_browse_purchase(
	slot_index: int,
	owner: Object = null,
	registry: Object = null
) -> Dictionary:
	return _run_save_action(Callable(self, "commit_guardian_spring_browse_purchase_scoped").bind(slot_index, owner, registry)) as Dictionary


func commit_guardian_spring_browse_purchase_scoped(
	slot_index: int,
	owner: Object = null,
	registry: Object = null
) -> Dictionary:
	var save_before: Dictionary = _guardian_spring_node.export_state()
	var commit_owner: Object = owner if owner != null else _active_owner
	var commit_registry: Object = registry if registry != null else _active_registry
	var result: Dictionary = _guardian_spring_node.commit_browse_purchase(
		slot_index,
		_run_state,
		_resolution_ids,
		_node_action_transaction,
		commit_owner,
		commit_registry
	)
	if bool(result.get("handled", false)):
		_guardian_state = _guardian_spring_node.export_state()
		_guardian_spring_node.sync_owner_projection(commit_owner, _run_state, commit_registry)
		_refresh_guardian_spring_modal(_player_facing_node_status(result))
		_arm_guardian_spring_auto_route(result)
	_request_run_autosave(_guardian_spring_node.export_state() != save_before, result)
	return result

func _build_rest_actions() -> Array[Dictionary]:
	return _rest_node.build_actions(
		_current_node_id,
		_run_state,
		_active_owner,
		_active_registry
	)

func _execute_rest_action(
	action_id: String,
	requested_resolution_id: String = ""
) -> Dictionary:
	var save_before: Array = _rest_node.get_history()
	var resolution_id := requested_resolution_id.strip_edges()
	if resolution_id.is_empty():
		resolution_id = _make_resolution_id(_current_node_id, action_id)
	var result: Dictionary = _rest_node.execute_action(
		action_id,
		resolution_id,
		_current_node_id,
		_run_state,
		_resolution_ids,
		_node_action_transaction,
		_active_owner,
		_active_registry
	)
	_refresh_rest_modal(_player_facing_node_status(result))
	if bool(result.get("accepted", false)) and bool(result.get("applied", false)):
		if action_id == TowerAscentRestNode.ACTION_COOK_BANANA:
			_capture_runtime_perk_build_state()
		if action_id in [
			TowerAscentRestNode.ACTION_COOK_BANANA,
			TowerAscentRestNode.ACTION_TAKE_CAMPFIRE,
		]:
			_capture_active_item_build_state()
		_node_modal_state.begin_campfire_result(
			action_id,
			result.get("presentation_lines", [])
		)
	_request_run_autosave(_rest_node.get_history() != save_before, result)
	return result


func _player_facing_node_status(result: Dictionary, fallback: String = "") -> String:
	var message := str(result.get("message", "")).strip_edges()
	if not message.is_empty():
		return message
	var normalized_fallback := fallback.strip_edges()
	if not normalized_fallback.is_empty():
		return normalized_fallback
	if bool(result.get("accepted", false)):
		return ""
	return TowerAscentNodeModalLocalization.text(
		TowerAscentNodeModalLocalization.KEY_STATUS_DISABLED
	)

func _refresh_rest_modal(status_text: String) -> void:
	_node_modal_state.set_actions(_build_rest_actions())
	_node_modal_state.set_balances(_run_state.export_economy())
	_node_modal_state.set_status_text(status_text)


func _complete_campfire_presentation_if_ready() -> bool:
	if (
		_node_modal_kind != "rest"
		or _node_modal_state == null
		or not _node_modal_state.take_completed_campfire_route()
	):
		return false
	return _try_enter_route_aim_from_node_modal()


func _complete_taiji_elder_presentation_if_ready() -> bool:
	if (
		_node_modal_kind != "taiji_elder"
		or _node_modal_state == null
		or not _node_modal_state.take_completed_taiji_elder_route()
	):
		return false
	return _try_enter_route_aim_from_node_modal()


func _complete_scripted_event_presentation_if_ready() -> bool:
	if (
		_node_modal_kind != "scripted_event"
		or _node_modal_state == null
		or not _node_modal_state.take_completed_scripted_event_route()
	):
		return false
	if _scripted_event_node.has_unresolved_combat(_current_node_id):
		return bool(call("_start_scripted_event_combat"))
	return _try_enter_route_aim_from_node_modal()
