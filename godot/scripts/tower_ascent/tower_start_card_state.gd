extends RefCounted

const UiButtonAudioFeedback := preload("res://scripts/ui/ui_button_audio_feedback.gd")
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)
const TowerStartCardOfferBuilder := preload(
	"res://scripts/tower_ascent/tower_start_card_offer_builder.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerStartCardLocalization := preload(
	"res://scripts/tower_ascent/tower_start_card_localization.gd"
)
const RuntimePerkChoiceLayout := preload(
	"res://scripts/characters/runtime_perk_choice_layout.gd"
)
const TowerCardAbsorptionTargetResolver := preload(
	"res://scripts/tower_ascent/tower_card_absorption_target_resolver.gd"
)

var _offer_builder: Object = TowerStartCardOfferBuilder.new()
var _owner: Object = null
var _registry: Object = null
var _runtime_state: Object = null
var _flow_owner: Object = null
var _catalog: Object = null
var _card_renderer: Object = null
var _icon_renderer: Object = null
var _chosik_tooltip_renderer: Object = null
var _active := false
var _completed := false
var _completed_since_last_idle := false
var _skipped := false
var _elapsed_sec := 0.0
var _physics_ticks_elapsed := 0
var _physics_ticks_per_second := 1
var _absorb_elapsed_sec := -1.0
var _picks_remaining := 0
var _card_choices: Array[Dictionary] = []
var _selection_result: Dictionary = {}
var _cold_build_msec := 0.0
var _prewarm_build_msec := 0.0
var _prepared_offer_key := ""
var _prepared_offer: Dictionary = {}
var _selected_index := 0
var _hover_mouse_pos := Vector2(-1.0, -1.0)
var _status_text := ""
var _stats_band_enabled := false
var _session_id := 0
var _current_perk_slot_status: Dictionary = {}
var _layout: Object = RuntimePerkChoiceLayout.new()
var _stats_owner: Object = null
var _stats_registry: Object = null
var _absorption_target_resolver: Object = TowerCardAbsorptionTargetResolver.new()
var _failsafe_rng := RandomNumberGenerator.new()
var _prewarm_before_begin_step_index := 0


func begin(owner: Object, registry: Object) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return false
	if _active:
		return true
	if not _consume_entry_request(owner):
		return false
	tear_down(true)
	var perf_logger: Object = _get_registry_cached_instance(registry, "battle_perf_logger")
	var sample_start := _perf_begin(perf_logger)
	_owner = owner
	_registry = registry
	_physics_ticks_per_second = maxi(1, Engine.physics_ticks_per_second)
	_runtime_state = _get_registry_cached_instance(registry, "runtime_perk_state")
	_catalog = _get_registry_cached_instance(registry, "runtime_perk_catalog")
	_card_renderer = _get_registry_cached_instance(registry, "runtime_perk_overlay_renderer")
	_icon_renderer = _get_registry_cached_instance(registry, "runtime_perk_icon_renderer")
	_chosik_tooltip_renderer = _get_registry_cached_instance(registry, "smasher_skill_orb_tooltip_renderer")
	_flow_owner = _get_registry_cached_instance(registry, "tower_ascent_flow_owner")
	_perf_end(perf_logger, "process.tower_start_card.begin.resolve_dependencies", sample_start)
	var run_id := ""
	if _flow_owner != null and _flow_owner.has_method("get_run_id"):
		run_id = str(_flow_owner.call("get_run_id"))
	if (
		run_id.is_empty()
		or _flow_owner == null
		or not _flow_owner.has_method("record_start_card_result")
	):
		_completed = true
		_skipped = true
		_selection_result = {
			"accepted": false,
			"reason": "missing_start_card_progress_owner",
			"skipped": true,
		}
		return false
	var started_usec := Time.get_ticks_usec()
	sample_start = _perf_begin(perf_logger)
	var offer_key := _build_prepared_offer_key(run_id, owner, _runtime_state)
	var offer: Dictionary = _consume_prepared_offer(offer_key)
	if offer.is_empty():
		offer = _offer_builder.build_offer(run_id, owner, registry)
	_cold_build_msec = float(Time.get_ticks_usec() - started_usec) / 1000.0
	_perf_end(perf_logger, "process.tower_start_card.begin.offer", sample_start)
	if not bool(offer.get("accepted", false)):
		_completed = true
		_skipped = str(offer.get("reason", "")) == "start_card_skipped"
		_selection_result = {
			"accepted": false,
			"reason": str(offer.get("reason", "start_card_skipped")),
			"skipped": _skipped,
		}
		return false
	var choices_value: Variant = offer.get("choices", [])
	if not (choices_value is Array):
		_completed = true
		_skipped = true
		_selection_result = {
			"accepted": false,
			"reason": "invalid_start_card_offer",
			"skipped": true,
		}
		return false
	sample_start = _perf_begin(perf_logger)
	for value in choices_value as Array:
		if value is Dictionary:
			_card_choices.append((value as Dictionary).duplicate(true))
	if _card_choices.size() != TowerAscentTuning.TEMP_START_CARD_TOTAL_COUNT:
		_completed = true
		_skipped = true
		_selection_result = {
			"accepted": false,
			"reason": "invalid_start_card_offer",
			"skipped": true,
		}
		return false
	_perf_end(perf_logger, "process.tower_start_card.begin.copy_choices", sample_start)
	sample_start = _perf_begin(perf_logger)
	_active = true
	_failsafe_rng.randomize()
	_picks_remaining = TowerAscentTuning.TEMP_START_CARD_PICK_LIMIT
	_selected_index = 0
	_status_text = TowerStartCardLocalization.text("instruction")
	_session_id += 1
	_refresh_perk_slot_status()
	_perf_end(perf_logger, "process.tower_start_card.begin.activate", sample_start)
	sample_start = _perf_begin(perf_logger)
	_prewarm_card_assets()
	_perf_end(perf_logger, "process.tower_start_card.begin.assets_cache_hit", sample_start)
	return true


func prewarm_offer(owner: Object, registry: Object) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return true
	var flow_owner: Object = _get_registry_instance(registry, "tower_ascent_flow_owner")
	if flow_owner == null or not flow_owner.has_method("get_run_id"):
		return true
	var run_id := str(flow_owner.call("get_run_id"))
	if run_id.is_empty():
		return true
	var runtime_state: Object = _get_registry_instance(registry, "runtime_perk_state")
	var offer_key := _build_prepared_offer_key(run_id, owner, runtime_state)
	if _prepared_offer_key == offer_key and not _prepared_offer.is_empty():
		return true
	var started_usec := Time.get_ticks_usec()
	var offer: Dictionary = _offer_builder.build_offer(run_id, owner, registry)
	_prewarm_build_msec = float(Time.get_ticks_usec() - started_usec) / 1000.0
	_prepared_offer_key = offer_key
	_prepared_offer = offer.duplicate(true)
	return true


func prewarm_before_begin(owner: Object, registry: Object) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return true
	match _prewarm_before_begin_step_index:
		0:
			# Populate every begin/draw dependency through the creating path while
			# the boot warmup owns time. begin() uses cached-only lookups.
			_runtime_state = _get_registry_instance(registry, "runtime_perk_state")
			_catalog = _get_registry_instance(registry, "runtime_perk_catalog")
			_card_renderer = _get_registry_instance(registry, "runtime_perk_overlay_renderer")
			_icon_renderer = _get_registry_instance(registry, "runtime_perk_icon_renderer")
			_chosik_tooltip_renderer = _get_registry_instance(registry, "smasher_skill_orb_tooltip_renderer")
			_flow_owner = _get_registry_instance(registry, "tower_ascent_flow_owner")
			_get_registry_instance(registry, "battle_perf_logger")
		1:
			if _card_renderer != null and _card_renderer.has_method("prewarm_assets_step"):
				if not bool(_card_renderer.call("prewarm_assets_step")):
					return false
			elif _card_renderer != null and _card_renderer.has_method("prewarm_traditional_choice_assets"):
				_card_renderer.call("prewarm_traditional_choice_assets")
		2:
			if _icon_renderer != null and _icon_renderer.has_method("prewarm_assets_step"):
				if not bool(_icon_renderer.call("prewarm_assets_step")):
					return false
			elif _icon_renderer != null and _icon_renderer.has_method("prewarm_assets"):
				_icon_renderer.call("prewarm_assets")
		3:
			if not prewarm_offer(owner, registry):
				return false
			_prewarm_before_begin_step_index = 0
			return true
	_prewarm_before_begin_step_index += 1
	return false


func handle_input(event: InputEvent, owner: Object, registry: Object) -> bool:
	if not _active:
		return false
	var view_size := _get_view_size(owner)
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_hover_mouse_pos = motion.position
		var hover_index := get_card_index_at(motion.position, view_size)
		if hover_index >= 0 and _picks_remaining > 0:
			_selected_index = hover_index
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed:
			var mouse_index := get_card_index_at(mouse.position, view_size)
			if mouse_index >= 0:
				_selected_index = mouse_index
				select_slot(mouse_index)
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_hover_mouse_pos = touch.position
			var touch_index := get_card_index_at(touch.position, view_size)
			if touch_index >= 0:
				_selected_index = touch_index
				select_slot(touch_index)
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			var slot_index := -1
			if key_event.keycode in [KEY_LEFT, KEY_A] or key_event.physical_keycode in [KEY_LEFT, KEY_A]:
				_selected_index = wrapi(_selected_index - 1, 0, _card_choices.size())
			elif key_event.keycode in [KEY_RIGHT, KEY_D] or key_event.physical_keycode in [KEY_RIGHT, KEY_D]:
				_selected_index = wrapi(_selected_index + 1, 0, _card_choices.size())
			elif key_event.keycode in [KEY_ENTER, KEY_KP_ENTER] or key_event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
				slot_index = _selected_index
			match key_event.keycode:
				KEY_1:
					slot_index = 0
				KEY_2:
					slot_index = 1
				KEY_3:
					slot_index = 2
			if slot_index >= 0:
				_selected_index = slot_index
				select_slot(slot_index)
	capture_stats_context(owner, registry)
	_request_redraw(owner)
	return true


func update_physics(delta: float) -> void:
	if not _active:
		return
	capture_stats_context(_owner, _registry)
	var step := maxf(0.0, delta)
	_elapsed_sec += step
	_physics_ticks_elapsed += 1
	if _absorb_elapsed_sec >= 0.0:
		_absorb_elapsed_sec += step
		if _absorb_elapsed_sec >= TowerAscentTuning.TEMP_START_CARD_ABSORB_DURATION_SEC:
			_finish_phase()
		return
	if _physics_ticks_elapsed >= _get_failsafe_timeout_ticks():
		if _auto_select_random_enabled_card():
			return
		_selection_result = {
			"accepted": false,
			"reason": "start_card_failsafe_auto_select_failed",
			"skipped": true,
			"auto_selected": false,
		}
		_skipped = true
		_finish_phase()


func select_slot(index: int, play_card_cue: bool = true) -> bool:
	if (
		not _active
		or _picks_remaining <= 0
		or index < 0
		or index >= _card_choices.size()
		or not bool(_card_choices[index].get("enabled", false))
	):
		return false
	# The card is chosen once the gate above passes. The grant paths below can
	# still fail, so the cue sits here rather than on one accepted branch.
	if play_card_cue:
		UiButtonAudioFeedback.play_registry(_registry, "play_ui_card_select")
	_picks_remaining = 0
	for choice_index in range(_card_choices.size()):
		var choice := _card_choices[choice_index]
		choice["enabled"] = false
		choice["start_card_selected"] = choice_index == index
	var selected := _card_choices[index].duplicate(true)
	var accepted := _apply_choice(selected)
	var pending_swap_started := _has_pending_unlock_swap()
	if pending_swap_started:
		if _runtime_state != null and _runtime_state.has_method("cancel_pending_unlock_swap"):
			_runtime_state.call("cancel_pending_unlock_swap", _owner)
		accepted = false
	var offer_ids := _get_offer_ids()
	var progress_result := {
		"consumed": true,
		"picked_perk_id": str(selected.get("id", "")),
		"picked_kind": str(selected.get("start_card_kind", "")),
		"offer_ids": offer_ids,
	}
	var progress_record_failed := false
	if accepted:
		accepted = bool(_flow_owner.call("record_start_card_result", progress_result))
		if not accepted:
			progress_record_failed = true
			push_error("[TowerStartCard] applied choice could not be recorded in run_progress")
	_selection_result = {
		"accepted": accepted,
		"reason": (
			"applied"
			if accepted
			else "start_card_progress_record_failed" if progress_record_failed else "start_card_grant_failed"
		),
		"skipped": not accepted,
		"picked_perk_id": str(selected.get("id", "")) if accepted else "",
		"picked_kind": str(selected.get("start_card_kind", "")) if accepted else "",
		"offer_ids": offer_ids if accepted else PackedStringArray(),
		"pending_swap_started": pending_swap_started,
		"auto_selected": false,
	}
	if accepted:
		_absorb_elapsed_sec = 0.0
		_status_text = TowerStartCardLocalization.text("confirmed")
		_refresh_perk_slot_status()
	else:
		_skipped = true
		_finish_phase()
	return accepted


func draw(
	canvas: CanvasItem,
	_owner_override: Object,
	_registry_override: Object,
	view_size: Vector2
) -> void:
	if not _active or canvas == null:
		return
	if _card_renderer == null or not _card_renderer.has_method("draw_tower_start_card"):
		canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color.BLACK, true)
		return
	var perf_logger: Object = _get_registry_cached_instance(_registry_override, "battle_perf_logger")
	var sample_start := _perf_begin(perf_logger)
	var view_model := build_view_model(view_size)
	_perf_end(perf_logger, "draw.tower_start_card.view_model", sample_start)
	sample_start = _perf_begin(perf_logger)
	_card_renderer.call(
		"draw_tower_start_card",
		canvas,
		view_model,
		_runtime_state,
		_catalog,
		_icon_renderer,
		view_size,
		_build_runtime_snapshot(),
		_hover_mouse_pos,
		perf_logger
	)
	_perf_end(perf_logger, "draw.tower_start_card.renderer", sample_start)


func build_view_model(view_size: Vector2) -> Dictionary:
	var layout := _build_layout(view_size)
	var model_choices := _card_choices.duplicate(true)
	var absorption_effect := _build_absorption_view_model(view_size)
	if not absorption_effect.is_empty() and _selected_index >= 0 and _selected_index < model_choices.size():
		model_choices[_selected_index]["start_card_absorbing"] = true
	return {
		"title": TowerStartCardLocalization.text("title"),
		"status_text": _status_text,
		"random_autoselect_notice_text": (
			TowerStartCardLocalization.text("random_autoselect_notice")
			if _picks_remaining > 0
			else ""
		),
		"countdown_seconds": _get_countdown_seconds(),
		"choices": model_choices,
		"selected_index": _selected_index,
		"animation_time": _elapsed_sec,
		"absorb_elapsed_sec": _absorb_elapsed_sec,
		"absorb_duration_sec": TowerAscentTuning.TEMP_START_CARD_ABSORB_DURATION_SEC,
		"absorption_effect": absorption_effect,
		"layout": layout,
		"card_rects": get_card_rects(view_size),
		"start_card_session_id": _session_id,
		"chosik_tooltip_context": _build_chosik_tooltip_context(),
	}


func _build_absorption_view_model(view_size: Vector2) -> Dictionary:
	if (
		_absorb_elapsed_sec < 0.0
		or _selected_index < 0
		or _selected_index >= _card_choices.size()
		or _absorption_target_resolver == null
		or not _absorption_target_resolver.has_method("resolve_target")
	):
		return {}
	var target_value: Variant = _absorption_target_resolver.call(
		"resolve_target",
		_card_choices[_selected_index],
		_owner,
		_registry,
		view_size
	)
	if not (target_value is Dictionary):
		return {}
	var target := target_value as Dictionary
	if not (target.get("target_pos", null) is Vector2):
		return {}
	var duration := maxf(0.001, TowerAscentTuning.TEMP_START_CARD_ABSORB_DURATION_SEC)
	return {
		"slot_index": _selected_index,
		"progress": clampf(_absorb_elapsed_sec / duration, 0.0, 1.0),
		"target_pos": target.get("target_pos", Vector2.ZERO),
		"target_slot_index": int(target.get("slot_index", -1)),
		"destination_kind": str(target.get("destination_kind", "")),
	}


func get_card_rects(view_size: Vector2) -> Array:
	var layout := _build_layout(view_size)
	var card_size: Vector2 = layout.get("card_size", Vector2.ZERO)
	var cards_start: Vector2 = layout.get("cards_start", Vector2.ZERO)
	var card_gap := float(layout.get("card_gap", 0.0))
	var rects: Array = []
	for index in range(_card_choices.size()):
		rects.append(Rect2(
			cards_start
			+ Vector2(float(index) * (card_size.x + card_gap), 0.0)
			+ _layout.get_card_offset(index, _elapsed_sec),
			card_size
		))
	return rects


func get_card_index_at(position: Vector2, view_size: Vector2) -> int:
	var rects := get_card_rects(view_size)
	for index in range(rects.size()):
		var rect: Rect2 = rects[index]
		if rect.has_point(position):
			return index
	return -1


func is_active() -> bool:
	return _active


func is_completed() -> bool:
	return _completed


func was_skipped() -> bool:
	return _skipped


func get_card_choices() -> Array[Dictionary]:
	return _card_choices.duplicate(true)


func get_selection_result() -> Dictionary:
	return _selection_result.duplicate(true)


func get_cold_build_msec() -> float:
	return _cold_build_msec


func get_prewarm_build_msec() -> float:
	return _prewarm_build_msec


func get_status_for_tests() -> Dictionary:
	return {
		"active": _active,
		"completed": _completed,
		"skipped": _skipped,
		"picks_remaining": _picks_remaining,
		"elapsed_sec": _elapsed_sec,
		"physics_ticks_elapsed": _physics_ticks_elapsed,
		"countdown_seconds": _get_countdown_seconds(),
		"absorb_elapsed_sec": _absorb_elapsed_sec,
		"card_count": _card_choices.size(),
		"selection_result": _selection_result.duplicate(true),
		"owner_attached": _owner != null,
		"registry_attached": _registry != null,
		"stats_owner_attached": _stats_owner != null,
		"stats_registry_attached": _stats_registry != null,
	}


func consume_completed_since_last_idle() -> bool:
	var completed := _completed_since_last_idle
	_completed_since_last_idle = false
	return completed


func capture_stats_context(owner: Object, registry: Object) -> bool:
	_capture_stats_context(owner, registry)
	if _runtime_state == null or not _runtime_state.has_method("capture_stats_context"):
		_stats_band_enabled = false
		return false
	_stats_band_enabled = bool(_runtime_state.call("capture_stats_context", owner, registry))
	return _stats_band_enabled


func tear_down(preserve_prepared_offer: bool = false) -> void:
	capture_stats_context(null, null)
	_owner = null
	_registry = null
	_runtime_state = null
	_flow_owner = null
	_catalog = null
	_card_renderer = null
	_icon_renderer = null
	_chosik_tooltip_renderer = null
	_active = false
	_completed = false
	_completed_since_last_idle = false
	_skipped = false
	_elapsed_sec = 0.0
	_physics_ticks_elapsed = 0
	_physics_ticks_per_second = 1
	_absorb_elapsed_sec = -1.0
	_picks_remaining = 0
	_card_choices.clear()
	_selection_result.clear()
	_cold_build_msec = 0.0
	_selected_index = 0
	_hover_mouse_pos = Vector2(-1.0, -1.0)
	_status_text = ""
	_stats_band_enabled = false
	_current_perk_slot_status.clear()
	if not preserve_prepared_offer:
		_prepared_offer_key = ""
		_prepared_offer.clear()
		_prewarm_build_msec = 0.0


func _apply_choice(choice: Dictionary) -> bool:
	if _runtime_state == null:
		return false
	var previous_context: Dictionary = {}
	var context_value: Variant = _runtime_state.get("current_choice_context")
	if context_value is Dictionary:
		previous_context = (context_value as Dictionary).duplicate(true)
	_runtime_state.set("current_choice_context", {
		"source": "tower_start_card",
		"grant_scope": "tower_run",
	})
	var accepted := false
	if str(choice.get("start_card_kind", "")) == "mugong":
		if _runtime_state.has_method("apply_choice_at_target_level"):
			# 카드 얼굴이 보여준 next_level 그대로 지급한다(일반 2성, 카운트형
			# 활주구슬 1개). 오퍼 빌더와 같은 resolver 가 폴백이라 표시≠지급이 없다.
			var target_level: int = maxi(1, int(choice.get(
				"next_level",
				TowerStartCardOfferBuilder.resolve_mugong_start_level(choice)
			)))
			accepted = bool(_runtime_state.call(
				"apply_choice_at_target_level",
				choice,
				target_level,
				_owner,
				_registry
			))
	else:
		if _runtime_state.has_method("apply_choice"):
			accepted = bool(_runtime_state.call("apply_choice", choice, _owner, _registry))
	_runtime_state.set("current_choice_context", previous_context)
	return accepted


func _has_pending_unlock_swap() -> bool:
	return (
		_runtime_state != null
		and _runtime_state.has_method("has_pending_unlock_swap")
		and bool(_runtime_state.call("has_pending_unlock_swap"))
	)


func _auto_select_random_enabled_card() -> bool:
	var enabled_indices: Array[int] = []
	for index in range(_card_choices.size()):
		if bool(_card_choices[index].get("enabled", false)):
			enabled_indices.append(index)
	if enabled_indices.is_empty():
		return false
	var random_offset := _failsafe_rng.randi_range(0, enabled_indices.size() - 1)
	var selected_index := enabled_indices[random_offset]
	_selected_index = selected_index
	# Nobody clicked a card here, so the failsafe pick stays silent.
	if not select_slot(selected_index, false):
		return false
	_selection_result["reason"] = "start_card_failsafe_auto_selected"
	_selection_result["auto_selected"] = true
	return true


func _get_countdown_seconds() -> int:
	if not _active or _picks_remaining <= 0 or _absorb_elapsed_sec >= 0.0:
		return 0
	var remaining_ticks := _get_failsafe_timeout_ticks() - _physics_ticks_elapsed
	if remaining_ticks <= 0 or remaining_ticks > _get_countdown_window_ticks():
		return 0
	return clampi(
		ceili(float(remaining_ticks) / float(_physics_ticks_per_second)),
		1,
		int(TowerAscentTuning.TEMP_START_CARD_COUNTDOWN_WINDOW_SEC)
	)


func _get_failsafe_timeout_ticks() -> int:
	return roundi(
		TowerAscentTuning.TEMP_START_CARD_FAILSAFE_TIMEOUT_SEC
		* float(_physics_ticks_per_second)
	)


func _get_countdown_window_ticks() -> int:
	return roundi(
		TowerAscentTuning.TEMP_START_CARD_COUNTDOWN_WINDOW_SEC
		* float(_physics_ticks_per_second)
	)


func _finish_phase() -> void:
	_active = false
	_completed = true
	_completed_since_last_idle = true


func _consume_entry_request(owner: Object) -> bool:
	if owner == null or not owner.has_method("get_node_or_null"):
		return false
	var selection_state: Object = owner.call("get_node_or_null", "/root/GameSelectionState")
	return (
		selection_state != null
		and selection_state.has_method("consume_tower_start_card_entry_request")
		and bool(selection_state.call("consume_tower_start_card_entry_request"))
	)


func _capture_stats_context(owner: Object, registry: Object) -> void:
	_stats_owner = owner
	_stats_registry = registry


func _request_redraw(owner: Object) -> void:
	if owner == null:
		return
	if owner.has_method("request_battle_redraw"):
		owner.call("request_battle_redraw")
	elif owner.has_method("queue_redraw"):
		owner.call("queue_redraw")


func _build_layout(view_size: Vector2) -> Dictionary:
	var layout: Dictionary = _layout.build_layout(
		view_size,
		_card_choices.size(),
		false,
		-1.0,
		TowerAscentTuning.TEMP_START_CARD_FOOTER_RESERVE_PX
	)
	var card_size: Vector2 = layout.get("card_size", Vector2.ZERO)
	var cards_start: Vector2 = layout.get("cards_start", Vector2.ZERO)
	var centered_card_y: float = floor((view_size.y - card_size.y) * 0.5)
	var vertical_shift: float = centered_card_y - cards_start.y
	cards_start.y = centered_card_y
	layout["cards_start"] = cards_start
	var desc_rect: Rect2 = layout.get("desc_rect", Rect2())
	desc_rect.position.y += vertical_shift
	layout["desc_rect"] = desc_rect
	var layout_scale := float(layout.get("layout_scale", 1.0))
	var title_gap: float = clampf(view_size.y * 0.145, 105.0, 160.0)
	var hint_gap: float = maxf(28.0, floor(38.0 * layout_scale))
	layout["title_pos"] = Vector2(view_size.x * 0.5, centered_card_y - title_gap)
	layout["hint_pos"] = Vector2(
		view_size.x * 0.5,
		centered_card_y + card_size.y + hint_gap
	)
	# 시작 카드는 런 빌드가 생기기 전 화면이다. 공유 카드 문법만 남기고
	# 보상 픽/일반 퍽 모달이 소유하는 두 하단 패널은 뷰모델에도 싣지 않는다.
	layout.erase("panel_rect")
	layout.erase("stats_rect")
	layout.erase("stats_budget")
	return layout


func _build_runtime_snapshot() -> Dictionary:
	var snapshot: Dictionary = {}
	if _runtime_state != null and _runtime_state.has_method("get_snapshot"):
		var snapshot_value: Variant = _runtime_state.call("get_snapshot")
		if snapshot_value is Dictionary:
			snapshot = (snapshot_value as Dictionary).duplicate(true)
	if not snapshot.has("runtime_skill_levels"):
		snapshot["runtime_skill_levels"] = _get_runtime_skill_levels()
	if not snapshot.has("physique_training"):
		var training_snapshot: Dictionary = {}
		if _runtime_state != null and _runtime_state.has_method("get_physique_training_snapshot"):
			var training_value: Variant = _runtime_state.call("get_physique_training_snapshot")
			if training_value is Dictionary:
				training_snapshot = (training_value as Dictionary).duplicate(true)
		snapshot["physique_training"] = training_snapshot
	snapshot["perk_slot_status"] = _current_perk_slot_status.duplicate(true)
	snapshot["perk_slot_status_cached"] = true
	return snapshot


func _get_runtime_skill_levels() -> Dictionary:
	if _runtime_state == null:
		return {}
	var levels_value: Variant = _runtime_state.get("runtime_skill_levels")
	return (
		(levels_value as Dictionary).duplicate(true)
		if levels_value is Dictionary
		else {}
	)


func _refresh_perk_slot_status() -> void:
	_current_perk_slot_status.clear()
	if _catalog == null or not _catalog.has_method("get_perk_slot_status"):
		return
	var status_value: Variant = _catalog.call(
		"get_perk_slot_status",
		_get_runtime_skill_levels(),
		_registry
	)
	if status_value is Dictionary:
		_current_perk_slot_status = (status_value as Dictionary).duplicate(true)


func _prewarm_card_assets() -> void:
	if _card_renderer != null and _card_renderer.has_method("prewarm_traditional_choice_assets"):
		_card_renderer.call("prewarm_traditional_choice_assets")
	if _icon_renderer != null and _icon_renderer.has_method("prewarm_assets"):
		_icon_renderer.call("prewarm_assets")


func _get_offer_ids() -> PackedStringArray:
	var result := PackedStringArray()
	for choice in _card_choices:
		var perk_id := str(choice.get("id", "")).strip_edges()
		if not perk_id.is_empty() and not result.has(perk_id):
			result.append(perk_id)
	return result


func _get_view_size(owner: Object) -> Vector2:
	if owner != null and owner.has_method("get_viewport_rect"):
		var rect_value: Variant = owner.call("get_viewport_rect")
		if rect_value is Rect2 and (rect_value as Rect2).size.x > 0.0:
			return (rect_value as Rect2).size
	return Vector2(760.0, 750.0)


func _get_registry_instance(registry: Object, key: String) -> Object:
	if registry == null or key.is_empty():
		return null
	for method_name in ["get_cached_instance", "get_instance"]:
		if registry.has_method(method_name):
			var value: Variant = registry.call(method_name, key)
			if value is Object and value != null:
				return value as Object
	return null


func _get_registry_cached_instance(registry: Object, key: String) -> Object:
	if registry == null or key.is_empty():
		return null
	if registry.has_method("get_cached_instance"):
		var cached_value: Variant = registry.call("get_cached_instance", key)
		if cached_value is Object and cached_value != null:
			return cached_value as Object
		return null
	# Compatibility for narrow legacy/test registries without a cache API.
	if registry.has_method("get_instance"):
		var value: Variant = registry.call("get_instance", key)
		if value is Object and value != null:
			return value as Object
	return null


func _build_prepared_offer_key(run_id: String, owner: Object, runtime_state: Object) -> String:
	var levels: Dictionary = {}
	if runtime_state != null:
		var levels_value: Variant = runtime_state.get("runtime_skill_levels")
		if levels_value is Dictionary:
			levels = levels_value as Dictionary
	return "%s:%s:%d" % [
		run_id.strip_edges(),
		str(_get_owner_value(owner, "selected_character_type", "smasher")).strip_edges().to_lower(),
		hash(levels),
	]


func _consume_prepared_offer(offer_key: String) -> Dictionary:
	if offer_key != _prepared_offer_key or _prepared_offer.is_empty():
		return {}
	var offer := _prepared_offer.duplicate(true)
	_prepared_offer_key = ""
	_prepared_offer.clear()
	return offer


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)


func _build_chosik_tooltip_context() -> Dictionary:
	if _chosik_tooltip_renderer == null or _registry == null:
		return {}
	return {
		"renderer": _chosik_tooltip_renderer,
		"registry": _registry,
		"scene_context": {
			"selected_character_type": str(_get_owner_value(_owner, "selected_character_type", "smasher")),
			"special_gauge": float(_get_owner_value(_owner, "special_gauge", 0.0)),
		},
	}


func _get_owner_value(owner: Object, key: String, fallback: Variant) -> Variant:
	if owner == null:
		return fallback
	var value: Variant = owner.get(key)
	return fallback if value == null else value
