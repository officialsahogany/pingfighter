extends RefCounted

const UiButtonAudioFeedback := preload("res://scripts/ui/ui_button_audio_feedback.gd")
const TowerRewardPickOfferBuilder := preload(
	"res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd"
)
const TowerRewardPickLocalization := preload(
	"res://scripts/tower_ascent/tower_reward_pick_localization.gd"
)
const TowerAscentBossRewardCatalog := preload(
	"res://scripts/tower_ascent/tower_ascent_boss_reward_catalog.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)
const RuntimePerkChoiceLayout := preload(
	"res://scripts/characters/runtime_perk_choice_layout.gd"
)
const RuntimePerkCatalog := preload(
	"res://scripts/characters/runtime_perk_catalog.gd"
)
const TowerCardAbsorptionTargetResolver := preload(
	"res://scripts/tower_ascent/tower_card_absorption_target_resolver.gd"
)
const RuntimePerkOverflowDescriptions := preload(
	"res://scripts/characters/runtime_perk_overflow_descriptions.gd"
)
const BattleRenderQuality := preload(
	"res://scripts/core/battle_render_quality.gd"
)
const ChosikSocketCatalog := preload("res://scripts/characters/chosik_socket_catalog.gd")
const ChosikSocketLocalization := preload("res://scripts/characters/chosik_socket_localization.gd")
const ChosikSocketModel := preload("res://scripts/tower_ascent/tower_reward_pick_chosik_socket_model.gd")
const ChosikSocketForgeLayout := preload("res://scripts/hud/chosik_socket_forge_layout.gd")
const ChosikSocketForgeRenderer := preload("res://scripts/hud/chosik_socket_forge_renderer.gd")
const ChosikSocketBranchPickRenderer := preload("res://scripts/hud/chosik_socket_branch_pick_renderer.gd")
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const MAX_CARD_COUNT := TowerRewardPickOfferBuilder.CARD_COUNT + 1
const VIEW_SIZE := Vector2(760.0, 750.0)
const CONTINUE_SIZE := Vector2(300.0, 58.0)
const CONTINUE_HINT_TO_BOTTOM := 47.0
const CONTINUE_BOTTOM_MARGIN := 34.0
const TEMP_REWARD_PICK_ABSORB_DURATION_SEC := 0.78
const TEMP_REWARD_PICK_PANEL_GAP_PX := 32.0
const DISABLED_REASON_INSUFFICIENT_MUHON := "insufficient_muhon"
const DISABLED_REASON_PERK_SLOT_LIMIT := "perk_slot_limit"
# 교체 계획이 이 사유로 막힌 칸은 모달에서 빠지지 않고 잠금 칸으로 남는다.
const MUGONG_REPLACE_LOCKED_REASONS: Array[String] = ["replacement_drops_slot_limit"]
const UPGRADE_BASE_COST := 3
const UPGRADE_COST_STEP := 1
# The burn runs to the card swap at WREATH_END; the rest holds the upgraded card
# on screen long enough to read that it climbed a stage.
const UPGRADE_SUCCESS_DURATION_SEC := 2.0
const UPGRADE_SUCCESS_IGNITION_END_SEC := 0.30
const UPGRADE_SUCCESS_WREATH_END_SEC := 0.88
# The held card's first rising stat lands (rises in and flares) at the upgrade
# renderer's DELTA_REVEAL_START + DELTA_REVEAL; each next line lands one stagger
# later. A delta ping rings on each landing, a step higher per line.
const UPGRADE_SUCCESS_DELTA_PING_START_SEC := 1.29
const UPGRADE_SUCCESS_DELTA_PING_STEP_SEC := 0.07
const UPGRADE_SUCCESS_DELTA_PING_MAX := 4
const MODE_BOARD := "board"
const MODE_UPGRADE := "upgrade"
const MODE_MUGONG_REPLACE := "mugong_replace"
# 초식 소켓 강화 모달(docs/chosik_socket_upgrade_design.md §3.3). 보상 화면 왼쪽 아래 초식구슬로 연다.
const MODE_CHOSIK := "chosik_socket"
const PURCHASE_ABSORPTION_CONCURRENCY_POLICY := "overlap"
const PURCHASE_ABSORPTION_SKIP_POLICY := "no_manual_skip"
const PURCHASE_ABSORPTION_FINISH_BLOCK_REASON := "purchase_absorption_active"

var active := false
var _resume_prepared := false
var animation_time := 0.0
var selected_index := 0
var choices: Array[Dictionary] = []
var spent_flags: Array[bool] = []
var purchase_absorption_effects: Array[Dictionary] = []
var stats_band_enabled := false
var reward_hover_mouse_pos := Vector2(-1.0, -1.0)

var _owner: Object = null
var _registry: Object = null
var _top_bar_absorption_model: Dictionary = {}
var _flow_owner: Object = null
var _runtime_state: Object = null
var _catalog: Object = null
var _card_renderer: Object = null
var _icon_renderer: Object = null
var _chosik_tooltip_renderer: Object = null
var _finish_callback: Callable = Callable()
var _offer: Dictionary = {}
var _status_text := ""
var _layout: Object = RuntimePerkChoiceLayout.new()
var _offer_builder: Object = TowerRewardPickOfferBuilder.new()
var _pending_external_kind := ""
var _pending_slot_index := -1
var _pending_runtime_snapshot: Dictionary = {}
var _auto_finish_hold_elapsed := 0.0
var _auto_finish_pending := false
var _auto_finish_attempted := false
var _current_perk_slot_status: Dictionary = {}
var _perk_slot_status_dirty := false
var _reward_session_id := 0
var _absorption_target_resolver: Object = TowerCardAbsorptionTargetResolver.new()
var _roll_overrides: Dictionary = {}
var _reroll_counter := 0
var _offered_vision_boss_slot_id := ""
var _upgrade_purchase_count := 0
var _mode := MODE_BOARD
var _upgrade_perk_id := ""
var _upgrade_show_all_levels := false
var _upgrade_hover_action := ""
var _upgrade_pressed_action := ""
var _upgrade_success_active := false
var _upgrade_success_elapsed := 0.0
var _upgrade_success_serial := 0
var _upgrade_success_target_rect := Rect2()
var _upgrade_success_target_level := 0
var _upgrade_success_source_level := 0
var _upgrade_success_before_card: Dictionary = {}
var _upgrade_success_after_card: Dictionary = {}
var _upgrade_success_muhon_waiver_text := ""
var _upgrade_success_delta_ping_count := 0
var _upgrade_success_delta_pings_rung := 0
var _upgrade_success_reveal_rung := false
var _replacement_slot_index := -1
var _replacement_choice: Dictionary = {}
var _replacement_candidates: Array[Dictionary] = []
var _replacement_selected_index := 0
var _chosik_skill_id := ""
var _chosik_selected_index := -1
var _chosik_hover_bead := -1
# 구슬 채우기 연출(2~5단, chosik_socket_forge_renderer 시간표). 단은 결제 때 이미 올라 있고 이 값은 보여 주기만 한다.
var _chosik_fill_active := false
var _chosik_fill_elapsed := 0.0
var _chosik_fill_from_tier := 0
var _chosik_fill_target_tier := 0
var _chosik_fill_waiver_text := ""
var _chosik_fill_ping_count := 0
var _chosik_fill_pings_rung := 0
var _chosik_fill_reveal_rung := false
var _chosik_hover_card_index := -1
# 고르는 카드(종파 선택·5단 완성)의 hover 0..1. update 에서 이 시간에 걸쳐 오르내린다(종파 선택 그림이 부드럽게 커짐,
# 사용자 2026-10-06 "그림에 마우스 호버를 하면 그림이 약간 커지는 느낌").
const CHOSIK_CARD_HOVER_EASE_SEC := 0.16
var _chosik_card_hover_ease: Array[float] = []
var _chosik_orb_slots: Array[Dictionary] = []
var _chosik_orb_slots_frame := -1
# 장착 초식구슬 전체(강화 못 하는 구슬 포함)를 감싸는 사각형. 표지 "◆ 초식 강화하기" 자리.
var _chosik_cluster_bounds := Rect2()
var _chosik_orb_hover_skill := ""
var _chosik_orb_pressed_skill := ""
var _chosik_skill_names: Dictionary = {}
var _character_runtime: Object = PlayerCharacterRuntime.new()


func start(
	owner: Object,
	registry: Object,
	finish_callback: Callable,
	roll_overrides: Dictionary = {}
) -> bool:
	if active:
		return false
	var flow_owner := _get_registry_instance(registry, "tower_ascent_flow_owner")
	if flow_owner == null or not flow_owner.has_method("get_reward_pick_context"):
		return false
	var context_value: Variant = flow_owner.call("get_reward_pick_context")
	var context: Dictionary = context_value if context_value is Dictionary else {}
	if context.is_empty():
		return false
	var offer: Dictionary = _offer_builder.build_offer(context, owner, registry, roll_overrides, 0)
	if not bool(offer.get("accepted", false)):
		return false
	_owner = owner
	_registry = registry
	_flow_owner = flow_owner
	_runtime_state = _get_registry_instance(registry, "runtime_perk_state")
	_catalog = _get_registry_instance(registry, "runtime_perk_catalog")
	_card_renderer = _get_registry_instance(registry, "runtime_perk_overlay_renderer")
	_icon_renderer = _get_registry_instance(registry, "runtime_perk_icon_renderer")
	_chosik_tooltip_renderer = _get_registry_instance(registry, "smasher_skill_orb_tooltip_renderer")
	if _runtime_state == null or _card_renderer == null:
		reset()
		return false
	_offer = offer.duplicate(true)
	_roll_overrides = roll_overrides.duplicate(true)
	_reroll_counter = maxi(0, int(offer.get("offer_generation", 0)))
	_offered_vision_boss_slot_id = ""
	_track_offered_vision(offer)
	_upgrade_purchase_count = 0
	_clear_inline_modal()
	choices.assign(_dictionary_array(offer.get("choices", [])))
	if choices.is_empty() or choices.size() > MAX_CARD_COUNT:
		reset()
		return false
	spent_flags.clear()
	for _index in range(choices.size()):
		spent_flags.append(false)
	selected_index = 0
	animation_time = 0.0
	_status_text = TowerRewardPickLocalization.text("hint")
	_finish_callback = finish_callback
	_pending_external_kind = ""
	_pending_slot_index = -1
	_pending_runtime_snapshot.clear()
	_auto_finish_hold_elapsed = 0.0
	_auto_finish_pending = false
	_auto_finish_attempted = false
	stats_band_enabled = false
	reward_hover_mouse_pos = Vector2(-1.0, -1.0)
	_reward_session_id += 1
	_perk_slot_status_dirty = true
	_refresh_perk_slot_status_if_needed()
	purchase_absorption_effects.clear()
	_prewarm_card_assets()
	active = true
	return true


func prepare_for_resume(owner: Object, registry: Object, roll_overrides: Dictionary = {}) -> bool:
	if _resume_prepared: return true
	if not start(owner, registry, Callable(), roll_overrides): return false
	# All offer construction and asset preparation stay under the boot gate.
	active = false
	_resume_prepared = true
	return true


func activate_prepared_resume(finish_callback: Callable) -> bool:
	if not _resume_prepared or active or not finish_callback.is_valid(): return false
	_resume_prepared = false
	_finish_callback = finish_callback
	active = true
	return true


func reset() -> void:
	_top_bar_absorption_model.clear()
	_resume_prepared = false
	if _runtime_state != null and _runtime_state.has_method("capture_stats_context"):
		_runtime_state.call("capture_stats_context", null, null)
	active = false
	animation_time = 0.0
	selected_index = 0
	choices.clear()
	spent_flags.clear()
	purchase_absorption_effects.clear()
	_offer.clear()
	_status_text = ""
	_finish_callback = Callable()
	_pending_external_kind = ""
	_pending_slot_index = -1
	_pending_runtime_snapshot.clear()
	_auto_finish_hold_elapsed = 0.0
	_auto_finish_pending = false
	_auto_finish_attempted = false
	stats_band_enabled = false
	reward_hover_mouse_pos = Vector2(-1.0, -1.0)
	_current_perk_slot_status.clear()
	_perk_slot_status_dirty = false
	_reset_upgrade_success_presentation()
	_finish_chosik_fill()
	_owner = null
	_registry = null
	_flow_owner = null
	_runtime_state = null
	_catalog = null
	_card_renderer = null
	_icon_renderer = null
	_chosik_tooltip_renderer = null
	_roll_overrides.clear()
	_reroll_counter = 0
	_offered_vision_boss_slot_id = ""
	_upgrade_purchase_count = 0
	_chosik_orb_slots.clear()
	_chosik_orb_slots_frame = -1
	_chosik_cluster_bounds = Rect2()
	_chosik_orb_hover_skill = ""
	_chosik_orb_pressed_skill = ""
	_chosik_skill_names.clear()
	_clear_inline_modal()


func _clear_inline_modal() -> void:
	_mode = MODE_BOARD
	_upgrade_perk_id = ""
	_upgrade_show_all_levels = false
	_upgrade_hover_action = ""
	_upgrade_pressed_action = ""
	_reset_upgrade_success_presentation()
	_replacement_slot_index = -1
	_replacement_choice.clear()
	_replacement_candidates.clear()
	_replacement_selected_index = 0
	_chosik_skill_id = ""
	_chosik_selected_index = -1
	_chosik_hover_card_index = -1
	_chosik_card_hover_ease.clear()
	_chosik_hover_bead = -1
	_finish_chosik_fill()


func _track_offered_vision(offer: Dictionary) -> void:
	if not str(offer.get("vision_unlock_id", "")).strip_edges().is_empty():
		_offered_vision_boss_slot_id = str(offer.get("boss_slot_id", "")).strip_edges()


func update(delta: float) -> void:
	if not active:
		return
	stats_band_enabled = _capture_stats_context()
	if _auto_finish_pending:
		_auto_finish_pending = false
		if _can_auto_finish():
			_auto_finish_attempted = true
			_finish()
			if not active:
				return
	animation_time = minf(1.0, animation_time + maxf(0.0, delta))
	_update_external_modal_return()
	if _mode == MODE_BOARD and not is_external_modal_active():
		_refresh_perk_slot_status_if_needed()
		var had_absorption_effects := not purchase_absorption_effects.is_empty()
		_update_purchase_absorption_effects(delta)
		_update_auto_finish_hold(delta, had_absorption_effects)
	else:
		_reset_auto_finish_hold()
	_update_upgrade_success_presentation(delta)
	_update_chosik_fill(delta)
	_update_chosik_card_hover(delta)


func handle_input(event: InputEvent, view_size: Vector2 = VIEW_SIZE) -> bool:
	if not active or is_external_modal_active():
		return false
	if _mode == MODE_UPGRADE:
		return _handle_upgrade_input(event, view_size)
	if _mode == MODE_MUGONG_REPLACE:
		return _handle_mugong_replace_input(event, view_size)
	if _mode == MODE_CHOSIK:
		return _handle_chosik_input(event, view_size)
	if _handle_chosik_orb_input(event):
		return true
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		reward_hover_mouse_pos = motion.position
		var hover_index := get_card_index_at(motion.position, view_size)
		if hover_index >= 0:
			selected_index = hover_index
		return hover_index >= 0 or not _get_status_cell_at(motion.position, view_size).is_empty()
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return false
		if key.keycode in [KEY_LEFT, KEY_A] or key.physical_keycode in [KEY_LEFT, KEY_A]:
			_move_selection(-1)
			return true
		if key.keycode in [KEY_RIGHT, KEY_D] or key.physical_keycode in [KEY_RIGHT, KEY_D]:
			_move_selection(1)
			return true
		if key.keycode in [KEY_ENTER, KEY_KP_ENTER] or key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
			_purchase(selected_index, view_size)
			return true
		if key.keycode in [KEY_SPACE, KEY_ESCAPE] or key.physical_keycode in [KEY_SPACE, KEY_ESCAPE]:
			_finish()
			return true
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT or not mouse.pressed:
			return false
		var index := get_card_index_at(mouse.position, view_size)
		if index >= 0:
			selected_index = index
			_purchase(index, view_size)
			return true
		var status_cell := _get_status_cell_at(mouse.position, view_size)
		if not status_cell.is_empty():
			_open_upgrade_modal(status_cell)
			return true
		if get_continue_rect(view_size).has_point(mouse.position):
			_finish()
			return true
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if not touch.pressed:
			return false
		var index := get_card_index_at(touch.position, view_size)
		if index >= 0:
			selected_index = index
			_purchase(index, view_size)
			return true
		var status_cell := _get_status_cell_at(touch.position, view_size)
		if not status_cell.is_empty():
			_open_upgrade_modal(status_cell)
			return true
		if get_continue_rect(view_size).has_point(touch.position):
			_finish()
			return true
	return false


func draw(canvas: CanvasItem, view_size: Vector2 = VIEW_SIZE) -> void:
	_top_bar_absorption_model = {}
	if not active or _card_renderer == null:
		return
	if _card_renderer.has_method("draw_tower_reward_pick"):
		var model_start := preload("res://scripts/core/meta_screen_perf.gd").begin()
		var snapshot := _build_reward_runtime_snapshot()
		var view_model := build_view_model(view_size, snapshot)
		_top_bar_absorption_model = view_model
		preload("res://scripts/core/meta_screen_perf.gd").finish("model_snapshot", model_start)
		_card_renderer.call(
			"draw_tower_reward_pick",
			canvas,
			view_model,
			_runtime_state,
			_catalog,
			_icon_renderer,
			view_size,
			snapshot,
			reward_hover_mouse_pos
		)


func draw_top_bar_absorption(canvas: CanvasItem) -> void:
	if active and _card_renderer != null and not _top_bar_absorption_model.is_empty():
		_card_renderer.draw_tower_reward_top_bar_absorptions(canvas, _top_bar_absorption_model, _icon_renderer)


func build_view_model(
	view_size: Vector2 = VIEW_SIZE,
	runtime_snapshot: Dictionary = {}
) -> Dictionary:
	var balances := _get_balances()
	var layout := _build_reward_layout(view_size)
	var status_interaction_model: Dictionary = {}
	if not purchase_absorption_effects.is_empty():
		# A purchase mutates the ledger before its flight starts. Refresh here as
		# well as in update() so an input-triggered draw cannot use the previous
		# slot order for the destination.
		_refresh_perk_slot_status_if_needed()
		status_interaction_model = _get_status_interaction_model(
			view_size,
			runtime_snapshot
		)
	var purchase_absorption_models := _build_purchase_absorption_view_models(
		view_size,
		status_interaction_model
	)
	var continue_enabled := not _is_finish_blocked_by_purchase_absorption()
	var continue_blocked_reason := (
		""
		if continue_enabled
		else PURCHASE_ABSORPTION_FINISH_BLOCK_REASON
	)
	var model_choices: Array[Dictionary] = []
	for index in range(choices.size()):
		var choice := choices[index].duplicate(true)
		var live_cost := _get_effective_reward_pick_cost(choice)
		var absorption: Dictionary = _get_purchase_absorption_for_slot(index)
		var disabled_reason := _get_purchase_disabled_reason(index, choice, balances)
		choice["reward_pick_cost"] = live_cost
		choice["reward_pick_price_text"] = TowerRewardPickLocalization.text(
			"price",
			{"amount": live_cost}
		)
		choice["reward_pick_spent"] = spent_flags[index]
		choice["reward_pick_absorbing"] = not absorption.is_empty()
		choice["reward_pick_empty"] = spent_flags[index] and absorption.is_empty()
		choice["reward_pick_enabled"] = disabled_reason.is_empty()
		choice["reward_pick_disabled_reason"] = disabled_reason
		model_choices.append(choice)
	return {
		"title": TowerRewardPickLocalization.text("title"),
		"top_bar_layout": _get_top_bar_layout(),
		"continue_text": TowerRewardPickLocalization.text("continue"),
		"balance_text": str(int(balances.get("muhon", 0))),
		"spent_text": TowerRewardPickLocalization.text("spent"),
		"status_text": _status_text,
		"choices": model_choices,
		"spent_flags": spent_flags.duplicate(),
		"selected_index": selected_index,
		"animation_time": animation_time,
		"purchase_absorption_effects": purchase_absorption_models,
		"purchase_absorption_policy": {
			"concurrency": PURCHASE_ABSORPTION_CONCURRENCY_POLICY,
			"skip": PURCHASE_ABSORPTION_SKIP_POLICY,
		},
		"continue_enabled": continue_enabled,
		"continue_blocked_reason": continue_blocked_reason,
		"continue_button_receipt": {
			"enabled": continue_enabled,
			"blocked": not continue_enabled,
			"blocked_reason": continue_blocked_reason,
			"active_flight_count": purchase_absorption_effects.size(),
		},
		"status_interaction_model": status_interaction_model,
		"layout": layout,
		"card_rects": get_card_rects(view_size),
		"continue_rect": get_continue_rect(view_size),
		"stats_band_enabled": (
			stats_band_enabled
			and (layout.get("stats_rect", Rect2()) as Rect2).size.y > 0.0
		),
		"reward_session_id": _reward_session_id,
		"chosik_tooltip_context": _build_chosik_tooltip_context(),
		"status_title": TowerRewardPickLocalization.text("owned_upgrade_title"),
		"status_upgrade_cta": TowerRewardPickLocalization.text("owned_upgrade_cta"),
		"status_max_rank_text": TowerRewardPickLocalization.text("upgrade_max_rank"),
		"inline_modal": _build_inline_modal_model(view_size),
	}


func _build_inline_modal_model(view_size: Vector2) -> Dictionary:
	if _mode == MODE_UPGRADE:
		return _build_upgrade_modal_model(view_size)
	if _mode == MODE_MUGONG_REPLACE:
		return _build_mugong_replace_modal_model(view_size)
	if _mode == MODE_CHOSIK:
		return _build_chosik_modal_model(view_size)
	return {}


func get_card_rects(view_size: Vector2 = VIEW_SIZE) -> Array:
	return _layout.get_card_rects(
		view_size,
		choices.size(),
		animation_time,
		stats_band_enabled,
		TEMP_REWARD_PICK_PANEL_GAP_PX,
		_get_reward_footer_reserve()
	)


func get_card_index_at(position: Vector2, view_size: Vector2 = VIEW_SIZE) -> int:
	return _layout.get_card_index_at(
		position,
		view_size,
		choices.size(),
		animation_time,
		stats_band_enabled,
		TEMP_REWARD_PICK_PANEL_GAP_PX,
		_get_reward_footer_reserve()
	)


func get_continue_rect(view_size: Vector2 = VIEW_SIZE) -> Rect2:
	var layout := _build_reward_layout(view_size)
	var hint_pos: Vector2 = layout.get(
		"hint_pos",
		Vector2(view_size.x * 0.5, view_size.y - CONTINUE_BOTTOM_MARGIN)
	)
	var bottom_bound := view_size.y - CONTINUE_BOTTOM_MARGIN - CONTINUE_SIZE.y
	# Preserve the footer's bottom anchor as the button grows upward. Growing
	# downward increases overlap with the production active-item tray at LIVE size.
	var top := minf(hint_pos.y + CONTINUE_HINT_TO_BOTTOM - CONTINUE_SIZE.y, bottom_bound)
	return Rect2(
		Vector2((view_size.x - CONTINUE_SIZE.x) * 0.5, maxf(0.0, top)),
		CONTINUE_SIZE
	)


func _get_status_interaction_model(
	view_size: Vector2,
	runtime_snapshot: Dictionary = {}
) -> Dictionary:
	if (
		_card_renderer == null
		or not _card_renderer.has_method("build_tower_reward_status_interaction_model")
	):
		return {}
	var reward_layout := _build_reward_layout(view_size)
	var panel_rect_value: Variant = reward_layout.get("panel_rect", Rect2())
	var panel_rect: Rect2 = panel_rect_value if panel_rect_value is Rect2 else Rect2()
	if not panel_rect.has_area():
		return {}
	var model_value: Variant = _card_renderer.call(
		"build_tower_reward_status_interaction_model",
		_runtime_state,
		_catalog,
		(
			runtime_snapshot
			if not runtime_snapshot.is_empty()
			else _build_reward_runtime_snapshot()
		),
		panel_rect,
		{},
		true
	)
	return (
		(model_value as Dictionary).duplicate(true)
		if model_value is Dictionary
		else {}
	)


func _get_status_cell_at(position: Vector2, view_size: Vector2) -> Dictionary:
	if _card_renderer == null or not _card_renderer.has_method("get_tower_reward_status_cell_at"):
		return {}
	var cell_value: Variant = _card_renderer.call(
		"get_tower_reward_status_cell_at",
		_get_status_interaction_model(view_size),
		position,
		true
	)
	return (cell_value as Dictionary).duplicate(true) if cell_value is Dictionary else {}


func _open_upgrade_modal(status_cell: Dictionary) -> void:
	var perk_id := str(status_cell.get("canonical_id", "")).strip_edges()
	if perk_id.is_empty() or _catalog == null or not _catalog.has_method("get_perk_data"):
		return
	var data_value: Variant = _catalog.call("get_perk_data", perk_id)
	if not (data_value is Dictionary) or (data_value as Dictionary).is_empty():
		return
	_upgrade_perk_id = perk_id
	_upgrade_show_all_levels = false
	_upgrade_hover_action = ""
	_upgrade_pressed_action = ""
	_mode = MODE_UPGRADE
	_reset_auto_finish_hold()
	reward_hover_mouse_pos = Vector2(-1.0, -1.0)


func _handle_upgrade_input(event: InputEvent, view_size: Vector2) -> bool:
	var modal_model := _build_upgrade_modal_model(view_size)
	if modal_model.is_empty():
		_clear_inline_modal()
		return true
	if _upgrade_success_active:
		if _is_upgrade_success_skip_event(event):
			_finish_upgrade_success_presentation()
		return true
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE:
				_clear_inline_modal()
			elif key.keycode in [KEY_ENTER, KEY_KP_ENTER] or key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
				_try_purchase_upgrade(view_size)
		return true
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		reward_hover_mouse_pos = motion.position
		_upgrade_hover_action = _get_upgrade_action_at(
			motion.position,
			view_size,
			modal_model
		)
		return true
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return true
		reward_hover_mouse_pos = mouse.position
		var mouse_action := _get_upgrade_action_at(mouse.position, view_size, modal_model)
		_upgrade_hover_action = mouse_action
		if mouse.pressed:
			_upgrade_pressed_action = mouse_action
			return true
		var armed_mouse_action := _upgrade_pressed_action
		_upgrade_pressed_action = ""
		if not mouse_action.is_empty() and mouse_action == armed_mouse_action:
			_handle_upgrade_action(mouse_action, view_size)
		return true
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var touch_action := _get_upgrade_action_at(touch.position, view_size, modal_model)
		_upgrade_hover_action = touch_action
		if touch.pressed:
			_upgrade_pressed_action = touch_action
			return true
		var armed_touch_action := _upgrade_pressed_action
		_upgrade_pressed_action = ""
		if not touch_action.is_empty() and touch_action == armed_touch_action:
			_handle_upgrade_action(touch_action, view_size)
		return true
	return true


func _handle_upgrade_action_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> void:
	_handle_upgrade_action(
		_get_upgrade_action_at(position, view_size, modal_model),
		view_size
	)


func _get_upgrade_action_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> String:
	if _card_renderer == null or not _card_renderer.has_method("get_tower_reward_upgrade_action_at"):
		return ""
	return str(_card_renderer.call(
		"get_tower_reward_upgrade_action_at",
		position,
		view_size,
		modal_model
	))


func _handle_upgrade_action(action: String, view_size: Vector2 = VIEW_SIZE) -> void:
	match action:
		"back_arrow", "back":
			_clear_inline_modal()
		"checkbox":
			_upgrade_show_all_levels = not _upgrade_show_all_levels
		"confirm":
			_try_purchase_upgrade(view_size)


func _build_upgrade_modal_model(view_size: Vector2 = VIEW_SIZE) -> Dictionary:
	if (
		_upgrade_perk_id.is_empty()
		or _catalog == null
		or not _catalog.has_method("get_perk_data")
	):
		return {}
	var data_value: Variant = _catalog.call("get_perk_data", _upgrade_perk_id)
	if not (data_value is Dictionary):
		return {}
	var perk_data := (data_value as Dictionary).duplicate(true)
	if perk_data.is_empty():
		return {}
	perk_data["id"] = _upgrade_perk_id
	var current_level := maxi(0, int(_get_runtime_skill_levels().get(_upgrade_perk_id, 0)))
	var max_level := maxi(1, int(perk_data.get("max_level", 1)))
	if current_level <= 0:
		return {}
	# owner_raw_projection: unlike battle/TAB display (GRT-041), this mutation
	# surface must compare and paint the same raw invested rank that eligibility,
	# price, and the committed target level use.
	var effective_level := current_level
	var effective_bonus := 0
	var upgrade_read_only_reason := RuntimePerkCatalog.get_tower_upgrade_read_only_reason(
		perk_data
	)
	var upgrade_read_only_reason_text := ""
	if not upgrade_read_only_reason.is_empty():
		upgrade_read_only_reason_text = TowerRewardPickLocalization.text(
			"upgrade_%s_read_only" % upgrade_read_only_reason
		)
	var has_next_level := (
		upgrade_read_only_reason.is_empty()
		and current_level < max_level
	)
	var target_level := mini(current_level + 1, max_level) if has_next_level else current_level
	var slot_status := _get_choice_slot_status(perk_data, target_level)
	var slot_accepted := bool(slot_status.get("accepted", false))
	var cost := _get_current_upgrade_cost()
	var affordable := int(_get_balances().get("muhon", 0)) >= cost
	var show_all_levels := (
		_upgrade_show_all_levels
		and upgrade_read_only_reason.is_empty()
		and has_next_level
	)
	var cards := _build_upgrade_cards(
		perk_data,
		current_level,
		max_level if upgrade_read_only_reason.is_empty() else current_level,
		effective_bonus,
		show_all_levels
	)
	var chrome_status: Dictionary = {}
	if (
		_card_renderer != null
		and _card_renderer.has_method("get_tower_reward_upgrade_chrome_status")
	):
		var chrome_status_value: Variant = _card_renderer.call(
			"get_tower_reward_upgrade_chrome_status"
		)
		if chrome_status_value is Dictionary:
			chrome_status = (chrome_status_value as Dictionary).duplicate(true)
	var approved_chrome_promoted := bool(
		chrome_status.get("approved_chrome_promoted", false)
	)
	var model := {
		"kind": "upgrade",
		"perk_id": _upgrade_perk_id,
		"title": str(perk_data.get("name", _upgrade_perk_id)),
		"base_level": current_level,
		"effective_level": effective_level,
		"max_level": max_level,
		"target_level": target_level,
		"has_next_level": has_next_level,
		"can_upgrade": has_next_level,
		"confirm_enabled": has_next_level and slot_accepted and affordable,
		"upgrade_read_only_reason": upgrade_read_only_reason,
		"upgrade_read_only_reason_text": upgrade_read_only_reason_text,
		"show_all_levels": show_all_levels,
		"hover_action": _upgrade_hover_action,
		"pressed_action": _upgrade_pressed_action,
		"static_hud_lod": BattleRenderQuality.is_fps_cap_lod_active(),
		"high_refresh_lod": BattleRenderQuality.is_high_refresh_lod_active(),
		"chrome_asset_status": str(chrome_status.get(
			"source",
			"procedural_resource_load_fallback"
		)),
		"approved_chrome_promoted": approved_chrome_promoted,
		"upgrade_success": _build_upgrade_success_model(),
		"cost": cost,
		"cards": cards,
		"slot_status": slot_status,
		"affordable": affordable,
		"show_all_text": TowerRewardPickLocalization.text("upgrade_show_all"),
		"back_text": TowerRewardPickLocalization.text("upgrade_back"),
		"confirm_text": TowerRewardPickLocalization.text("upgrade_confirm"),
		"cost_text": TowerRewardPickLocalization.text("upgrade_cost", {"amount": cost}),
		"max_rank_text": (
			upgrade_read_only_reason_text
			if not upgrade_read_only_reason_text.is_empty()
			else TowerRewardPickLocalization.text("upgrade_max_rank")
		),
	}
	if _card_renderer != null and _card_renderer.has_method("build_tower_reward_upgrade_layout"):
		var layout_value: Variant = _card_renderer.call(
			"build_tower_reward_upgrade_layout",
			view_size,
			model
		)
		if layout_value is Dictionary:
			model["layout"] = (layout_value as Dictionary).duplicate(true)
	return model


func _build_upgrade_cards(
	perk_data: Dictionary,
	current_level: int,
	max_level: int,
	effective_bonus: int,
	show_all_levels: bool
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if show_all_levels:
		for level in range(1, max_level + 1):
			var level_card := _build_upgrade_card(
				perk_data,
				level,
				effective_bonus,
				"level",
				level > current_level
			)
			level_card["is_current_level"] = level == current_level
			result.append(level_card)
		return result
	var current_card := _build_upgrade_card(
		perk_data,
		current_level,
		effective_bonus,
		"current",
		false
	)
	current_card["is_current_level"] = true
	result.append(current_card)
	if current_level < max_level:
		var next_card := _build_upgrade_card(
			perk_data,
			current_level + 1,
			effective_bonus,
			"next",
			true
		)
		next_card["is_current_level"] = false
		result.append(next_card)
	return result


func _build_upgrade_card(
	perk_data: Dictionary,
	base_level: int,
	effective_bonus: int,
	role: String,
	cool_tone: bool
) -> Dictionary:
	var choice := perk_data.duplicate(true)
	var descriptions_value: Variant = choice.get("descriptions", {})
	var descriptions: Dictionary = descriptions_value if descriptions_value is Dictionary else {}
	var display_level := base_level + effective_bonus
	var perk_id := str(choice.get("id", _upgrade_perk_id))
	var description := RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
		perk_id,
		descriptions,
		display_level,
		_runtime_state
	)
	if description.is_empty():
		description = str(descriptions.get(base_level, choice.get("description", "")))
	var previous_description := ""
	if base_level > 1 and role != "current":
		previous_description = RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
			perk_id,
			descriptions,
			display_level - 1,
			_runtime_state
		)
	choice["current_level"] = maxi(0, base_level - 1)
	choice["next_level"] = base_level
	choice["description"] = description
	return {
		"choice": choice,
		"role": role,
		"base_level": base_level,
		"display_level": display_level,
		"description": description,
		"previous_description": previous_description,
		"cool_tone": cool_tone,
	}


func _get_current_upgrade_cost() -> int:
	var base_cost := _get_current_upgrade_base_cost()
	if _flow_owner != null and _flow_owner.has_method("_get_effective_muhon_cost"):
		return int(_flow_owner.call("_get_effective_muhon_cost", base_cost))
	return base_cost


func _get_current_upgrade_base_cost() -> int:
	return UPGRADE_BASE_COST + _upgrade_purchase_count * UPGRADE_COST_STEP


func _try_purchase_upgrade(view_size: Vector2 = VIEW_SIZE) -> void:
	if _upgrade_success_active:
		return
	var model := _build_upgrade_modal_model(view_size)
	if model.is_empty() or not bool(model.get("has_next_level", false)):
		return
	if not bool(model.get("affordable", false)):
		_status_text = TowerRewardPickLocalization.text("insufficient")
		return
	var slot_status_value: Variant = model.get("slot_status", {})
	var slot_status: Dictionary = slot_status_value if slot_status_value is Dictionary else {}
	if not bool(slot_status.get("accepted", false)):
		_status_text = TowerRewardPickLocalization.text(DISABLED_REASON_PERK_SLOT_LIMIT)
		return
	var cards_value: Variant = model.get("cards", [])
	var cards: Array = cards_value if cards_value is Array else []
	var choice: Dictionary = {}
	if _catalog != null and _catalog.has_method("get_perk_data"):
		var choice_value: Variant = _catalog.call("get_perk_data", _upgrade_perk_id)
		if choice_value is Dictionary:
			choice = (choice_value as Dictionary).duplicate(true)
	if choice.is_empty() or cards.is_empty():
		return
	choice["id"] = _upgrade_perk_id
	var target_level := int(model.get("target_level", 0))
	var source_level := int(model.get("base_level", maxi(1, target_level - 1)))
	var before_card := _find_upgrade_card_for_level(cards, source_level)
	var after_card := _find_upgrade_card_for_level(cards, target_level)
	if before_card.is_empty() or after_card.is_empty():
		return
	before_card["role"] = "current"
	before_card["cool_tone"] = false
	before_card["is_current_level"] = true
	after_card["role"] = "current"
	after_card["cool_tone"] = false
	after_card["is_current_level"] = true
	var success_target_rect := _resolve_upgrade_success_target_rect(model)
	var cost := _get_current_upgrade_base_cost()
	var result: Dictionary = _flow_owner.call(
		"apply_reward_pick_upgrade",
		_upgrade_purchase_count,
		choice,
		target_level,
		cost,
		Callable(self, "_grant_upgrade_choice").bind(choice, target_level),
		Callable(self, "_rollback_choice")
	)
	if not bool(result.get("accepted", false)) or not bool(result.get("applied", false)):
		_set_transaction_failure_status(result, "reward_pick_upgrade_failed")
		return
	_upgrade_purchase_count += 1
	_pending_runtime_snapshot.clear()
	_perk_slot_status_dirty = true
	_refresh_perk_slot_status_if_needed()
	_reward_session_id += 1
	_status_text = (
		_get_muhon_waiver_feedback_text(result)
		if bool(result.get("muhon_waived", false))
		else TowerRewardPickLocalization.text("upgrade_confirm")
	)
	var presentation_started := _start_upgrade_success_presentation(
		success_target_rect,
		source_level,
		target_level,
		before_card,
		after_card,
		_get_muhon_waiver_feedback_text(result)
		if bool(result.get("muhon_waived", false))
		else ""
	)
	# The press cue is the purchase sound; a committed upgrade whose presentation
	# could not start still answers the click.
	if not presentation_started:
		UiButtonAudioFeedback.play_registry(_registry, "play_ui_card_select")


func _find_upgrade_card_for_level(cards: Array, base_level: int) -> Dictionary:
	for card_value: Variant in cards:
		if not (card_value is Dictionary):
			continue
		var card := card_value as Dictionary
		if int(card.get("base_level", 0)) == base_level:
			return card.duplicate(true)
	return {}


func _resolve_upgrade_success_target_rect(model: Dictionary) -> Rect2:
	var layout_value: Variant = model.get("layout", {})
	var layout: Dictionary = layout_value if layout_value is Dictionary else {}
	var transition_value: Variant = layout.get("transition_card_rect", Rect2())
	if transition_value is Rect2 and (transition_value as Rect2).has_area():
		return transition_value as Rect2
	var rects_value: Variant = layout.get("card_rects", [])
	var rects: Array = rects_value if rects_value is Array else []
	if rects.is_empty():
		return Rect2()
	var rect_value: Variant = rects[0]
	return rect_value as Rect2 if rect_value is Rect2 else Rect2()


func _start_upgrade_success_presentation(
	target_rect: Rect2,
	source_level: int,
	target_level: int,
	before_card: Dictionary,
	after_card: Dictionary,
	muhon_waiver_text: String = ""
) -> bool:
	if (
		not target_rect.has_area()
		or _upgrade_success_active
		or before_card.is_empty()
		or after_card.is_empty()
	):
		return false
	_upgrade_success_active = true
	_upgrade_success_elapsed = 0.0
	_upgrade_success_serial += 1
	_upgrade_success_target_rect = target_rect
	_upgrade_success_target_level = target_level
	_upgrade_success_source_level = source_level
	_upgrade_success_before_card = before_card.duplicate(true)
	_upgrade_success_after_card = after_card.duplicate(true)
	_upgrade_success_muhon_waiver_text = muhon_waiver_text
	_upgrade_success_delta_ping_count = _count_upgrade_success_delta_pings(
		before_card,
		after_card,
		source_level,
		target_level
	)
	_upgrade_success_delta_pings_rung = 0
	_upgrade_hover_action = ""
	_upgrade_pressed_action = ""
	_upgrade_success_reveal_rung = false
	UiButtonAudioFeedback.play_registry(_registry, "play_tower_reward_upgrade_press")
	return true


func _update_upgrade_success_presentation(delta: float) -> void:
	if not _upgrade_success_active:
		return
	_upgrade_success_elapsed = minf(
		UPGRADE_SUCCESS_DURATION_SEC,
		_upgrade_success_elapsed + maxf(0.0, delta)
	)
	_ring_upgrade_reveal_if_due()
	_ring_due_upgrade_delta_pings()
	if _upgrade_success_elapsed >= UPGRADE_SUCCESS_DURATION_SEC:
		_finish_upgrade_success_presentation(false)


# The upgraded card replaces the burning one under the flash at WREATH_END (the
# same tick the success model switches display_stage to "upgraded").
func _ring_upgrade_reveal_if_due() -> void:
	if _upgrade_success_reveal_rung or _upgrade_success_elapsed < UPGRADE_SUCCESS_WREATH_END_SEC:
		return
	_upgrade_success_reveal_rung = true
	UiButtonAudioFeedback.play_registry(_registry, "play_tower_reward_upgrade_reveal")


# One ping per stat line whose number rose, counted from the rows the held card
# draws. The lines only rise in (and so only land) when the rank line climbs.
func _count_upgrade_success_delta_pings(
	before_card: Dictionary,
	after_card: Dictionary,
	source_level: int,
	target_level: int
) -> int:
	if (
		int(before_card.get("display_level", source_level))
		== int(after_card.get("display_level", target_level))
	):
		return 0
	if (
		_card_renderer == null
		or not _card_renderer.has_method("count_tower_reward_upgrade_card_deltas")
	):
		return 0
	return clampi(
		int(_card_renderer.call("count_tower_reward_upgrade_card_deltas", after_card)),
		0,
		UPGRADE_SUCCESS_DELTA_PING_MAX
	)


func _ring_due_upgrade_delta_pings() -> void:
	while (
		_upgrade_success_delta_pings_rung < _upgrade_success_delta_ping_count
		and _upgrade_success_elapsed >= (
			UPGRADE_SUCCESS_DELTA_PING_START_SEC
			+ UPGRADE_SUCCESS_DELTA_PING_STEP_SEC * float(_upgrade_success_delta_pings_rung)
		)
	):
		_upgrade_success_delta_pings_rung += 1
		var audio: Object = UiButtonAudioFeedback.registry_audio(_registry)
		if audio != null and audio.has_method("play_tower_reward_upgrade_delta_ping"):
			audio.call("play_tower_reward_upgrade_delta_ping", _upgrade_success_delta_pings_rung)


# A key skip or a reset cuts the press and reveal cues short with a fade; the
# natural end at UPGRADE_SUCCESS_DURATION_SEC leaves the reveal chime to ring out.
func _finish_upgrade_success_presentation(interrupted: bool = true) -> void:
	if interrupted and _upgrade_success_active:
		UiButtonAudioFeedback.play_registry(_registry, "stop_tower_reward_upgrade_sounds")
	_upgrade_success_delta_ping_count = 0
	_upgrade_success_delta_pings_rung = 0
	_upgrade_success_reveal_rung = false
	_upgrade_success_active = false
	_upgrade_success_elapsed = 0.0
	_upgrade_success_target_rect = Rect2()
	_upgrade_success_target_level = 0
	_upgrade_success_source_level = 0
	_upgrade_success_before_card.clear()
	_upgrade_success_after_card.clear()
	_upgrade_success_muhon_waiver_text = ""
	_upgrade_pressed_action = ""
	if (
		_card_renderer != null
		and _card_renderer.has_method("reset_tower_reward_upgrade_success_fx")
	):
		_card_renderer.call("reset_tower_reward_upgrade_success_fx")


func _reset_upgrade_success_presentation() -> void:
	_finish_upgrade_success_presentation()
	_upgrade_success_serial = 0


func _build_upgrade_success_model() -> Dictionary:
	if (
		not _upgrade_success_active
		or not _upgrade_success_target_rect.has_area()
		or _upgrade_success_before_card.is_empty()
		or _upgrade_success_after_card.is_empty()
	):
		return {}
	var flame_status: Dictionary = {}
	if (
		_card_renderer != null
		and _card_renderer.has_method("get_tower_reward_upgrade_success_fx_status")
	):
		var flame_status_value: Variant = _card_renderer.call(
			"get_tower_reward_upgrade_success_fx_status"
		)
		if flame_status_value is Dictionary:
			flame_status = (flame_status_value as Dictionary).duplicate(true)
	var cut := "ignition"
	if _upgrade_success_elapsed >= UPGRADE_SUCCESS_WREATH_END_SEC:
		cut = "burst"
	elif _upgrade_success_elapsed >= UPGRADE_SUCCESS_IGNITION_END_SEC:
		cut = "wreath"
	var reveal_upgraded := _upgrade_success_elapsed >= UPGRADE_SUCCESS_WREATH_END_SEC
	return {
		"active": true,
		"elapsed": _upgrade_success_elapsed,
		"duration": UPGRADE_SUCCESS_DURATION_SEC,
		"progress": _upgrade_success_elapsed / UPGRADE_SUCCESS_DURATION_SEC,
		"cut": cut,
		"serial": _upgrade_success_serial,
		"target_rect": _upgrade_success_target_rect,
		"source_level": _upgrade_success_source_level,
		"target_level": _upgrade_success_target_level,
		# Card-display ranks on either side of the swap (what the two cards show),
		# for the "N ▶ N+1" rank line on the upgraded card.
		"display_level_from": int(_upgrade_success_before_card.get("display_level", _upgrade_success_source_level)),
		"display_level_to": int(_upgrade_success_after_card.get("display_level", _upgrade_success_target_level)),
		"cards_hidden": true,
		"display_stage": "upgraded" if reveal_upgraded else "current",
		"display_card": (
			_upgrade_success_after_card.duplicate(true)
			if reveal_upgraded
			else _upgrade_success_before_card.duplicate(true)
		),
		"muhon_waiver_text": _upgrade_success_muhon_waiver_text,
		"static_hud_lod": BattleRenderQuality.is_fps_cap_lod_active(),
		"high_refresh_lod": BattleRenderQuality.is_high_refresh_lod_active(),
		# The read-only map preview paints over the board while this clock is frozen;
		# the detached FX host above it hides without resetting.
		"fx_suppressed_by_map_preview": _is_read_only_map_preview_visible(),
		"approved_flame_texture_promoted": bool(
			flame_status.get("approved_flame_texture_promoted", false)
		),
		"texture_piece_source": str(flame_status.get(
			"texture_piece_source",
			"procedural_resource_load_fallback"
		)),
	}


func _is_read_only_map_preview_visible() -> bool:
	return (
		_flow_owner != null
		and _flow_owner.has_method("is_read_only_map_preview_visible")
		and bool(_flow_owner.call("is_read_only_map_preview_visible"))
	)


# Only a deliberate key press skips the presentation. Clicks and taps are
# swallowed: players often keep clicking Upgrade, and that must not cut the
# presentation (or the upgraded-card hold) short.
func _is_upgrade_success_skip_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key := event as InputEventKey
		return key.pressed and not key.echo
	return false


func _grant_upgrade_choice(choice: Dictionary, target_level: int) -> bool:
	if _runtime_state == null or not _runtime_state.has_method("apply_choice_at_target_level"):
		return false
	_capture_runtime_snapshot()
	var previous_context: Dictionary = {}
	var context_value: Variant = _runtime_state.get("current_choice_context")
	if context_value is Dictionary:
		previous_context = (context_value as Dictionary).duplicate(true)
	_runtime_state.set("current_choice_context", {
		"source": "tower_reward_pick_upgrade",
		"grant_scope": "tower_run",
	})
	var accepted := bool(_runtime_state.call(
		"apply_choice_at_target_level",
		choice,
		target_level,
		_owner,
		_registry
	))
	_runtime_state.set("current_choice_context", previous_context)
	# The upgrade's purchase sound is the press cue its presentation starts with.
	return accepted


func _begin_mugong_replacement(
	index: int,
	choice: Dictionary,
	view_size: Vector2
) -> void:
	var interaction_model := _get_status_interaction_model(view_size)
	var cells_value: Variant = interaction_model.get("cells", [])
	var cells: Array = cells_value if cells_value is Array else []
	var candidates: Array[Dictionary] = []
	var locked_count := 0
	for cell_value: Variant in cells:
		if not (cell_value is Dictionary):
			continue
		var cell := (cell_value as Dictionary).duplicate(true)
		if not bool(cell.get("replacement_eligible", false)):
			continue
		var entry_value: Variant = cell.get("entry", {})
		var entry: Dictionary = entry_value if entry_value is Dictionary else {}
		var target_kind := "fusion" if str(entry.get("tree", "")).to_lower() == "fusion" else "perk"
		var target_token := {
			"target_kind": target_kind,
			"target_id": str(cell.get("canonical_id", "")),
			"slot_cell_index": int(cell.get("slot_cell_index", 0)),
		}
		var plan_value: Variant = _runtime_state.call(
			"build_tower_reward_mugong_replacement_plan",
			target_token,
			choice,
			_catalog,
			_registry
		)
		var plan: Dictionary = plan_value if plan_value is Dictionary else {}
		var plan_accepted := bool(plan.get("accepted", false))
		var locked_reason := str(plan.get("blocked_reason", ""))
		# 슬롯 한도를 떠받치는 유일한 기맥 확장 합일은 빼면 한도가 줄어
		# 교체할 수 없다. 그 칸을 조용히 빼면 7/7 스트립이 6칸으로 보이는
		# "칸이 사라진" 버그로 읽히므로, 잠금 칸으로 남겨 이유를 보여 준다.
		if not plan_accepted and locked_reason not in MUGONG_REPLACE_LOCKED_REASONS:
			continue
		cell["target_token"] = target_token
		cell["replacement_plan"] = plan.duplicate(true)
		cell["name"] = str(entry.get("name", cell.get("canonical_id", "")))
		cell["rank_text"] = str(entry.get("rank", entry.get("tier", "")))
		cell["locked"] = not plan_accepted
		if not plan_accepted:
			cell["locked_reason"] = locked_reason
			cell["locked_reason_text"] = TowerRewardPickLocalization.text(
				"mugong_swap_locked_%s" % locked_reason
			)
			# 태그는 이름과 한 문자열로 합치지 않는다. 긴 합일 이름이 말줄임될 때
			# 태그까지 같이 잘리므로 렌더러가 태그 폭을 따로 확보해 그린다.
			cell["locked_tag_text"] = TowerRewardPickLocalization.text("mugong_swap_locked_tag")
			locked_count += 1
		candidates.append(cell)
	if candidates.is_empty() or locked_count >= candidates.size():
		_status_text = TowerRewardPickLocalization.text(DISABLED_REASON_PERK_SLOT_LIMIT)
		return
	_replacement_slot_index = index
	_replacement_choice = choice.duplicate(true)
	_replacement_candidates = candidates
	_replacement_selected_index = _first_unlocked_replacement_index()
	_mode = MODE_MUGONG_REPLACE
	_reset_auto_finish_hold()
	reward_hover_mouse_pos = Vector2(-1.0, -1.0)


func _handle_mugong_replace_input(event: InputEvent, view_size: Vector2) -> bool:
	var modal_model := _build_mugong_replace_modal_model(view_size)
	if modal_model.is_empty():
		_clear_inline_modal()
		return true
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var hover_index := _get_mugong_swap_option_index_at(
			motion.position,
			view_size,
			modal_model
		)
		if hover_index >= 0:
			_replacement_selected_index = hover_index
		return true
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE:
				_clear_inline_modal()
			elif key.keycode in [KEY_LEFT, KEY_A] or key.physical_keycode in [KEY_LEFT, KEY_A]:
				_move_replacement_selection(-1, 0, modal_model)
			elif key.keycode in [KEY_RIGHT, KEY_D] or key.physical_keycode in [KEY_RIGHT, KEY_D]:
				_move_replacement_selection(1, 0, modal_model)
			elif key.keycode in [KEY_UP, KEY_W] or key.physical_keycode in [KEY_UP, KEY_W]:
				_move_replacement_selection(0, -1, modal_model)
			elif key.keycode in [KEY_DOWN, KEY_S] or key.physical_keycode in [KEY_DOWN, KEY_S]:
				_move_replacement_selection(0, 1, modal_model)
			elif key.keycode in [KEY_ENTER, KEY_KP_ENTER] or key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
				_confirm_mugong_replacement()
		return true
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed:
			_handle_mugong_replace_click(mouse.position, view_size, modal_model)
		return true
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_handle_mugong_replace_click(touch.position, view_size, modal_model)
		return true
	return true


func _handle_mugong_replace_click(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> void:
	if (
		_card_renderer != null
		and _card_renderer.has_method("is_tower_reward_mugong_swap_cancel_at")
		and bool(_card_renderer.call(
			"is_tower_reward_mugong_swap_cancel_at",
			position,
			view_size,
			modal_model
		))
	):
		_clear_inline_modal()
		return
	var option_index := _get_mugong_swap_option_index_at(position, view_size, modal_model)
	if option_index < 0:
		return
	_replacement_selected_index = option_index
	_confirm_mugong_replacement()


func _get_mugong_swap_option_index_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> int:
	if (
		_card_renderer == null
		or not _card_renderer.has_method("get_tower_reward_mugong_swap_option_index_at")
	):
		return -1
	return int(_card_renderer.call(
		"get_tower_reward_mugong_swap_option_index_at",
		position,
		view_size,
		modal_model
	))


func _move_replacement_selection(
	horizontal: int,
	vertical: int,
	modal_model: Dictionary
) -> void:
	var count := _replacement_candidates.size()
	if count <= 0:
		return
	if horizontal != 0:
		_replacement_selected_index = posmod(
			_replacement_selected_index + signi(horizontal),
			count
		)
		return
	var layout_value: Variant = modal_model.get("layout", {})
	var layout: Dictionary = layout_value if layout_value is Dictionary else {}
	var columns := maxi(1, int(layout.get("columns", 1)))
	var candidate := _replacement_selected_index + signi(vertical) * columns
	if candidate >= 0 and candidate < count:
		_replacement_selected_index = candidate


func _first_unlocked_replacement_index() -> int:
	for index in range(_replacement_candidates.size()):
		if not bool(_replacement_candidates[index].get("locked", false)):
			return index
	return 0


func _confirm_mugong_replacement() -> void:
	if (
		_replacement_slot_index < 0
		or _replacement_slot_index >= choices.size()
		or _replacement_selected_index < 0
		or _replacement_selected_index >= _replacement_candidates.size()
	):
		return
	var index := _replacement_slot_index
	var choice := _replacement_choice.duplicate(true)
	var candidate := _replacement_candidates[_replacement_selected_index]
	if bool(candidate.get("locked", false)):
		return
	var token_value: Variant = candidate.get("target_token", {})
	var target_token: Dictionary = (
		(token_value as Dictionary).duplicate(true)
		if token_value is Dictionary
		else {}
	)
	if target_token.is_empty():
		return
	var cost := _get_effective_reward_pick_cost(choice)
	if int(_get_balances().get("muhon", 0)) < cost:
		_status_text = TowerRewardPickLocalization.text("insufficient")
		return
	_pending_slot_index = index
	var result: Dictionary = _flow_owner.call(
		"apply_reward_pick_purchase",
		index,
		choice,
		maxi(0, int(choice.get("reward_pick_cost", 0))),
		Callable(self, "_grant_mugong_replacement").bind(target_token, choice),
		Callable(self, "_rollback_choice"),
		_reroll_counter
	)
	if not bool(result.get("accepted", false)) or not bool(result.get("applied", false)):
		_restore_runtime_snapshot()
		_pending_runtime_snapshot.clear()
		_set_transaction_failure_status(result, "reward_pick_replacement_failed")
		return
	_commit_purchased_slot(index, choice, result)
	_clear_inline_modal()


func _grant_mugong_replacement(
	target_token: Dictionary,
	choice: Dictionary
) -> bool:
	if _runtime_state == null or not _runtime_state.has_method(
		"apply_tower_reward_mugong_replacement"
	):
		return false
	_capture_runtime_snapshot()
	var previous_context: Dictionary = {}
	var context_value: Variant = _runtime_state.get("current_choice_context")
	if context_value is Dictionary:
		previous_context = (context_value as Dictionary).duplicate(true)
	_runtime_state.set("current_choice_context", {
		"source": "tower_reward_pick_replacement",
		"grant_scope": "tower_run",
	})
	var replacement_value: Variant = _runtime_state.call(
		"apply_tower_reward_mugong_replacement",
		target_token,
		choice,
		_owner,
		_registry,
		_catalog
	)
	_runtime_state.set("current_choice_context", previous_context)
	return (
		replacement_value is Dictionary
		and bool((replacement_value as Dictionary).get("accepted", false))
		and bool((replacement_value as Dictionary).get("applied", false))
	)


func _build_mugong_replace_modal_model(view_size: Vector2 = VIEW_SIZE) -> Dictionary:
	if _replacement_candidates.is_empty():
		return {}
	var hint_text := TowerRewardPickLocalization.text("mugong_swap_hint")
	if (
		_replacement_selected_index >= 0
		and _replacement_selected_index < _replacement_candidates.size()
		and bool(_replacement_candidates[_replacement_selected_index].get("locked", false))
	):
		hint_text = str(_replacement_candidates[_replacement_selected_index].get(
			"locked_reason_text",
			hint_text
		))
	var model := {
		"kind": MODE_MUGONG_REPLACE,
		"candidates": _replacement_candidates.duplicate(true),
		"selected_index": _replacement_selected_index,
		"new_name": str(_replacement_choice.get("name", _replacement_choice.get("id", ""))),
		"title": TowerRewardPickLocalization.text("mugong_swap_title"),
		"new_label": TowerRewardPickLocalization.text(
			"mugong_swap_new_label",
			{"name": str(_replacement_choice.get("name", _replacement_choice.get("id", "")))}
		),
		"hint_text": hint_text,
		"cancel_text": TowerRewardPickLocalization.text("upgrade_back"),
	}
	if _card_renderer != null and _card_renderer.has_method("build_tower_reward_mugong_swap_layout"):
		var layout_value: Variant = _card_renderer.call(
			"build_tower_reward_mugong_swap_layout",
			view_size,
			model
		)
		if layout_value is Dictionary:
			model["layout"] = (layout_value as Dictionary).duplicate(true)
	return model


# ─── 초식 소켓 강화(초식 모드) ───────────────────────────────────────────────
# docs/chosik_socket_upgrade_design.md §3.3: 보상 화면 왼쪽 아래 초식구슬을 어둠막 위에 다시 그리고
# (battle_scene_drawer), 강화할 수 있는 구슬을 누르면 이 모드가 열린다. 카드·버튼·연출은 무공 강화
# 모달을 그대로 쓴다. 구슬 자리는 초식구슬 hover 판정과 같은 계산 한 곳에서 받는다(GRT-022).


func is_chosik_entry_visible() -> bool:
	return (
		active
		and _mode == MODE_BOARD
		and not is_external_modal_active()
		and not _is_read_only_map_preview_visible()
		and not _get_chosik_orb_slots().is_empty()
	)


func build_chosik_orb_overlay_model() -> Dictionary:
	if not is_chosik_entry_visible():
		return {}
	var state := _get_chosik_state()
	var balance := int(_get_balances().get("muhon", 0))
	var orbs: Array[Dictionary] = []
	for slot: Dictionary in _get_chosik_orb_slots():
		var skill_id := str(slot.get("skill_name", ""))
		var tier := int(state.call("get_tier", skill_id))
		var branch := str(state.call("get_branch", skill_id))
		var needs_completion := bool(state.call("needs_completion_choice", skill_id))
		var base_cost := int(state.call("get_next_cost", skill_id))
		var cost := _get_effective_chosik_cost(base_cost) if base_cost > 0 else -1
		var skill_name := _get_chosik_skill_name(skill_id)
		var title := ChosikSocketLocalization.text("tier_label", {"skill": skill_name, "tier": tier})
		if tier > ChosikSocketCatalog.MIN_TIER and not branch.is_empty():
			title = ChosikSocketLocalization.text("tier_branch_label", {
				"skill": skill_name,
				"branch": ChosikSocketLocalization.branch_name(branch),
				"tier": tier,
			})
		var body := ChosikSocketLocalization.text("entry_cta")
		if needs_completion:
			body = ChosikSocketLocalization.text("completion_pending")
		elif base_cost <= 0:
			body = ChosikSocketLocalization.text("max_tier")
		# 지금 단의 종파 효과와 완성 보상(전투 초식구슬 툴팁과 같은 줄). 완성 보상 대기 안내는 본문이 이미 적는다.
		var tooltip_rows: Array[Dictionary] = []
		for row_value: Variant in ChosikSocketModel.build_tooltip_summary(state, skill_id, skill_name).get("rows", []):
			if row_value is Dictionary and str((row_value as Dictionary).get("kind", "")) != ChosikSocketModel.TOOLTIP_ROW_PENDING:
				tooltip_rows.append(row_value as Dictionary)
		orbs.append({
			"skill_id": skill_id,
			"center": slot.get("center", Vector2.ZERO),
			"radius": float(slot.get("radius", 0.0)),
			"tier": tier,
			"branch": branch,
			"cost": cost,
			"affordable": cost >= 0 and balance >= cost,
			"actionable": needs_completion or cost >= 0,
			"hovered": skill_id == _chosik_orb_hover_skill,
			"pressed": skill_id == _chosik_orb_pressed_skill,
			"glow": ChosikSocketCatalog.get_socket_glow_color(branch),
			"tooltip_title": title,
			"tooltip_body": body,
			"tooltip_rows": tooltip_rows,
		})
	return {
		"title": ChosikSocketLocalization.text("entry_title"),
		"orbs": orbs,
		"cluster_bounds": _chosik_cluster_bounds,
		"static_lod": (
			BattleRenderQuality.is_fps_cap_lod_active()
			or BattleRenderQuality.is_high_refresh_lod_active()
		),
		"time_sec": float(Time.get_ticks_msec()) / 1000.0,
	}


# layer "under" 는 다시 그리는 구슬 무리보다 먼저(구슬 뒤 빛), "over" 는 그 뒤(표지·비용·툴팁).
func draw_chosik_orb_layer(canvas: CanvasItem, layer: String, cluster: Dictionary = {}) -> void:
	if (
		canvas == null
		or _card_renderer == null
		or not _card_renderer.has_method("draw_tower_reward_chosik_orb_layer")
	):
		return
	var model := build_chosik_orb_overlay_model()
	if model.is_empty():
		return
	_card_renderer.call("draw_tower_reward_chosik_orb_layer", canvas, model, layer, cluster)


func _get_chosik_state() -> Object:
	if (
		not ChosikSocketCatalog.is_enabled()
		or _runtime_state == null
		or not _runtime_state.has_method("get_chosik_socket_state")
	):
		return null
	var value: Variant = _runtime_state.call("get_chosik_socket_state")
	return value as Object if value is Object else null


# 강화할 수 있는 초식의 구슬 자리(화면 좌표). 한 프레임에 한 번만 계산한다.
func _get_chosik_orb_slots() -> Array[Dictionary]:
	var frame := Engine.get_process_frames()
	if frame == _chosik_orb_slots_frame:
		return _chosik_orb_slots
	_chosik_orb_slots_frame = frame
	_chosik_orb_slots.clear()
	_chosik_cluster_bounds = Rect2()
	if _get_chosik_state() == null:
		return _chosik_orb_slots
	var hover_state := _get_registry_instance(_registry, "skill_orb_tooltip_hover_state")
	if hover_state == null or not hover_state.has_method("get_skill_orb_slots"):
		return _chosik_orb_slots
	var slots_value: Variant = hover_state.call("get_skill_orb_slots", _owner, _registry)
	if not (slots_value is Array):
		return _chosik_orb_slots
	var bounds := Rect2()
	for slot_value: Variant in slots_value as Array:
		if not (slot_value is Dictionary):
			continue
		var slot := slot_value as Dictionary
		var center: Vector2 = slot.get("center", Vector2.ZERO)
		var radius := float(slot.get("radius", 0.0))
		var circle := Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
		bounds = circle if not bounds.has_area() else bounds.merge(circle)
		if ChosikSocketCatalog.is_supported_skill(str(slot.get("skill_name", ""))):
			_chosik_orb_slots.append(slot)
	if not _chosik_orb_slots.is_empty():
		_chosik_cluster_bounds = bounds
	return _chosik_orb_slots


func _get_chosik_orb_skill_at(position: Vector2) -> String:
	for slot: Dictionary in _get_chosik_orb_slots():
		var center: Vector2 = slot.get("center", Vector2.ZERO)
		var radius := float(slot.get("radius", 0.0))
		if radius > 0.0 and center.distance_to(position) <= radius:
			return str(slot.get("skill_name", ""))
	return ""


# 보드의 초식구슬 입력. 누른 구슬에서 떼야 열린다(누름 상태가 보이도록, UI-001).
func _handle_chosik_orb_input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_chosik_orb_hover_skill = _get_chosik_orb_skill_at(motion.position)
		if _chosik_orb_hover_skill.is_empty():
			return false
		reward_hover_mouse_pos = motion.position
		return true
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return false
		return _press_chosik_orb(mouse.position, mouse.pressed)
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		return _press_chosik_orb(touch.position, touch.pressed)
	return false


func _press_chosik_orb(position: Vector2, pressed: bool) -> bool:
	var skill_id := _get_chosik_orb_skill_at(position)
	if pressed:
		_chosik_orb_pressed_skill = skill_id
		return not skill_id.is_empty()
	var armed := _chosik_orb_pressed_skill
	_chosik_orb_pressed_skill = ""
	if armed.is_empty():
		return false
	if armed == skill_id:
		_open_chosik_modal(skill_id)
	return true


func _open_chosik_modal(skill_id: String) -> void:
	if not ChosikSocketCatalog.is_supported_skill(skill_id) or _get_chosik_state() == null:
		return
	_clear_inline_modal()
	_chosik_skill_id = skill_id
	_chosik_orb_hover_skill = ""
	_chosik_orb_pressed_skill = ""
	_ensure_chosik_completion_offer(skill_id)
	_mode = MODE_CHOSIK
	_reset_auto_finish_hold()
	reward_hover_mouse_pos = Vector2(-1.0, -1.0)
	UiButtonAudioFeedback.play_registry(_registry, "play_ui_card_select")


func _handle_chosik_input(event: InputEvent, view_size: Vector2) -> bool:
	var modal_model := _build_chosik_modal_model(view_size)
	if modal_model.is_empty():
		_clear_inline_modal()
		return true
	if _chosik_fill_active:
		# 채우는 동안은 키 하나로 연출만 건너뛴다(클릭으로 다시 사지 않게 다른 입력은 막는다).
		if _is_upgrade_success_skip_event(event):
			_finish_chosik_fill()
		return true
	if _upgrade_success_active:
		if _is_upgrade_success_skip_event(event):
			_finish_upgrade_success_presentation()
		return true
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE:
				_clear_inline_modal()
			elif key.keycode in [KEY_ENTER, KEY_KP_ENTER] or key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
				_handle_chosik_action("confirm", view_size)
			elif key.keycode in [KEY_LEFT, KEY_A] or key.physical_keycode in [KEY_LEFT, KEY_A]:
				_move_chosik_selection(-1, modal_model)
			elif key.keycode in [KEY_RIGHT, KEY_D] or key.physical_keycode in [KEY_RIGHT, KEY_D]:
				_move_chosik_selection(1, modal_model)
		return true
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		reward_hover_mouse_pos = motion.position
		_set_chosik_hover(_get_chosik_action_at(motion.position, view_size, modal_model))
		return true
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return true
		reward_hover_mouse_pos = mouse.position
		_press_chosik_action(
			_get_chosik_action_at(mouse.position, view_size, modal_model),
			mouse.pressed,
			view_size
		)
		return true
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		_press_chosik_action(
			_get_chosik_action_at(touch.position, view_size, modal_model),
			touch.pressed,
			view_size
		)
		return true
	return true


# 버튼 동작("back_arrow"·"back"·"confirm"), 고르는 카드("card:N"), 구슬 채우기 화면의 구슬("bead:N").
# 초식 모달에는 체크박스가 없다(그 자리는 안내 문구).
func _get_chosik_action_at(position: Vector2, view_size: Vector2, modal_model: Dictionary) -> String:
	var chosik_value: Variant = modal_model.get("chosik_socket", {})
	var chosik: Dictionary = chosik_value if chosik_value is Dictionary else {}
	var phase := str(chosik.get("phase", ""))
	var action := _get_upgrade_action_at(position, view_size, modal_model)
	if action == "checkbox":
		action = ""
	if not action.is_empty():
		return action
	if str(chosik.get("view", "")) == "forge":
		var bead := ChosikSocketForgeLayout.bead_index_at(_get_chosik_forge_layout(modal_model), position)
		return "bead:%d" % bead if bead >= 0 else ""
	if phase != ChosikSocketModel.PHASE_BRANCH_PICK and phase != ChosikSocketModel.PHASE_COMPLETION:
		return ""
	if _card_renderer == null or not _card_renderer.has_method("get_tower_reward_upgrade_card_index_at"):
		return ""
	var index := int(_card_renderer.call(
		"get_tower_reward_upgrade_card_index_at",
		position,
		view_size,
		modal_model
	))
	return "card:%d" % index if index >= 0 else ""


func _set_chosik_hover(action: String) -> void:
	_chosik_hover_bead = int(action.substr(5)) if action.begins_with("bead:") else -1
	if action.begins_with("card:"):
		_upgrade_hover_action = ""
		_chosik_hover_card_index = int(action.substr(5))
		return
	_upgrade_hover_action = "" if action.begins_with("bead:") else action
	_chosik_hover_card_index = -1


func _press_chosik_action(action: String, pressed: bool, view_size: Vector2) -> void:
	_set_chosik_hover(action)
	if pressed:
		_upgrade_pressed_action = action
		return
	var armed := _upgrade_pressed_action
	_upgrade_pressed_action = ""
	if not action.is_empty() and action == armed:
		_handle_chosik_action(action, view_size)


func _handle_chosik_action(action: String, view_size: Vector2 = VIEW_SIZE) -> void:
	var state := _get_chosik_state()
	var phase := ChosikSocketModel.resolve_phase(state, _chosik_skill_id)
	if action.begins_with("bead:"):
		# 다음 빈 구슬을 누르면 채운다(확인 버튼과 같은 결제). 다른 구슬은 올려 두면 그 단의 효과만 보여 준다.
		if (
			phase == ChosikSocketModel.PHASE_COMPARE
			and int(action.substr(5)) == ChosikSocketCatalog.get_filled_socket_count(int(state.call("get_tier", _chosik_skill_id)))
		):
			_try_purchase_chosik(view_size)
		return
	if action.begins_with("card:"):
		if phase == ChosikSocketModel.PHASE_BRANCH_PICK or phase == ChosikSocketModel.PHASE_COMPLETION:
			var index := int(action.substr(5))
			if index >= 0 and index != _chosik_selected_index:
				_chosik_selected_index = index
				UiButtonAudioFeedback.play_registry(_registry, "play_ui_card_select")
		return
	match action:
		"back_arrow", "back":
			_clear_inline_modal()
		"confirm":
			if phase == ChosikSocketModel.PHASE_COMPLETION:
				_choose_chosik_completion()
			elif phase == ChosikSocketModel.PHASE_BRANCH_PICK or phase == ChosikSocketModel.PHASE_COMPARE:
				_try_purchase_chosik(view_size)


func _move_chosik_selection(direction: int, modal_model: Dictionary) -> void:
	var chosik_value: Variant = modal_model.get("chosik_socket", {})
	var chosik: Dictionary = chosik_value if chosik_value is Dictionary else {}
	var phase := str(chosik.get("phase", ""))
	if str(chosik.get("view", "")) == "forge":
		# 방향키로 구슬을 하나씩 짚어 그 단의 효과를 본다.
		if direction != 0:
			var start := _chosik_hover_bead
			if start < 0:
				start = ChosikSocketCatalog.SOCKET_COUNT - 1 if direction > 0 else 0
			_chosik_hover_bead = posmod(start + signi(direction), ChosikSocketCatalog.SOCKET_COUNT)
			UiButtonAudioFeedback.play_registry(_registry, "play_ui_button_hover")
		return
	if phase != ChosikSocketModel.PHASE_BRANCH_PICK and phase != ChosikSocketModel.PHASE_COMPLETION:
		return
	var cards_value: Variant = modal_model.get("cards", [])
	var count := (cards_value as Array).size() if cards_value is Array else 0
	if count <= 0 or direction == 0:
		return
	if _chosik_selected_index < 0:
		_chosik_selected_index = 0 if direction > 0 else count - 1
	else:
		_chosik_selected_index = posmod(_chosik_selected_index + signi(direction), count)
	UiButtonAudioFeedback.play_registry(_registry, "play_ui_button_hover")


func _build_chosik_modal_model(view_size: Vector2 = VIEW_SIZE) -> Dictionary:
	var state := _get_chosik_state()
	var phase := ChosikSocketModel.resolve_phase(state, _chosik_skill_id)
	if phase.is_empty():
		return {}
	var tier := int(state.call("get_tier", _chosik_skill_id))
	var branch := str(state.call("get_branch", _chosik_skill_id))
	var completion_value: Variant = state.call("get_completion", _chosik_skill_id)
	var completion: Dictionary = completion_value if completion_value is Dictionary else {}
	var skill_name := _get_chosik_skill_name(_chosik_skill_id)
	# 2단부터의 강화는 "구슬 채우기" 화면이다(사용자 2026-10-05 "빈구슬이 하나씩 채워지면서 강화되는 느낌").
	# 넷째 구슬을 채우는 동안(단은 이미 5단·완성 보상 대기)에도 연출이 끝날 때까지 이 화면을 유지한다.
	var forge_view := (
		_chosik_fill_active
		or phase == ChosikSocketModel.PHASE_COMPARE
		or phase == ChosikSocketModel.PHASE_MAXED
	)
	var cards: Array[Dictionary] = []
	if forge_view:
		cards.append(ChosikSocketModel.build_skill_card(
			_chosik_skill_id,
			skill_name,
			tier,
			branch,
			completion,
			_get_chosik_icon_path(_chosik_skill_id),
			"current"
		))
	else:
		cards = _build_chosik_cards(phase, tier, branch, completion, skill_name)
	if cards.is_empty():
		return {}
	var title := skill_name
	var notice := ""
	var confirm_text := TowerRewardPickLocalization.text("upgrade_confirm")
	var base_cost := -1
	var has_next_level := true
	var needs_selection := false
	var show_all_levels := false
	if forge_view:
		confirm_text = ChosikSocketLocalization.text("forge_confirm")
		notice = ChosikSocketLocalization.text("forge_hint")
		if not _chosik_fill_active and phase == ChosikSocketModel.PHASE_COMPARE:
			base_cost = int(state.call("get_next_cost", _chosik_skill_id))
		elif not _chosik_fill_active and phase == ChosikSocketModel.PHASE_MAXED:
			has_next_level = false
			notice = ChosikSocketLocalization.text("completion_owned", {
				"reward": ChosikSocketModel.get_completion_reward_name(completion, skill_name, branch),
			})
	else:
		match phase:
			ChosikSocketModel.PHASE_BRANCH_PICK:
				title = "%s · %s" % [skill_name, ChosikSocketLocalization.text("branch_select_title")]
				notice = ChosikSocketLocalization.text("branch_select_lock_notice")
				confirm_text = ChosikSocketLocalization.text("branch_select_confirm")
				base_cost = int(state.call("get_next_cost", _chosik_skill_id))
				needs_selection = true
				show_all_levels = true
			ChosikSocketModel.PHASE_COMPLETION:
				title = "%s · %s" % [skill_name, ChosikSocketLocalization.text("completion_title")]
				notice = ChosikSocketLocalization.text("completion_notice")
				confirm_text = ChosikSocketLocalization.text("branch_select_confirm")
				needs_selection = true
				show_all_levels = true
	var cost := _get_effective_chosik_cost(base_cost) if base_cost > 0 else 0
	var affordable := int(_get_balances().get("muhon", 0)) >= cost
	var selection_ready := (
		not needs_selection
		or (_chosik_selected_index >= 0 and _chosik_selected_index < cards.size())
	)
	var chrome_status: Dictionary = {}
	if (
		_card_renderer != null
		and _card_renderer.has_method("get_tower_reward_upgrade_chrome_status")
	):
		var chrome_status_value: Variant = _card_renderer.call(
			"get_tower_reward_upgrade_chrome_status"
		)
		if chrome_status_value is Dictionary:
			chrome_status = (chrome_status_value as Dictionary).duplicate(true)
	var chosik := {
		"phase": phase,
		# 종파 선택은 무공 카드 틀이 아니라 큰 초식 그림 + 아래 설명 화면(사용자 2026-10-06, chosik_socket_branch_pick_renderer).
		"view": "forge" if forge_view else ("branch" if phase == ChosikSocketModel.PHASE_BRANCH_PICK else "cards"),
		"time_sec": float(Time.get_ticks_msec()) / 1000.0,
		"notice": notice,
		"skill_id": _chosik_skill_id,
		"tier": tier,
		"branch": branch,
		"selected_index": _chosik_selected_index,
		"hover_card_index": _chosik_hover_card_index,
	}
	if forge_view:
		chosik["forge"] = _build_chosik_forge_model(
			phase,
			tier,
			branch,
			completion,
			skill_name,
			base_cost > 0 and affordable
		)
	var model := {
		"kind": MODE_CHOSIK,
		"perk_id": _chosik_skill_id,
		"title": title,
		"base_level": tier,
		"effective_level": tier,
		"max_level": cards.size() if show_all_levels else ChosikSocketCatalog.MAX_TIER,
		"target_level": mini(tier + 1, ChosikSocketCatalog.MAX_TIER) if base_cost > 0 else tier,
		"has_next_level": has_next_level,
		"can_upgrade": has_next_level,
		"confirm_enabled": (
			has_next_level
			and affordable
			and selection_ready
			and not (forge_view and base_cost <= 0)
		),
		"show_all_levels": show_all_levels,
		"hover_action": _upgrade_hover_action,
		"pressed_action": _upgrade_pressed_action,
		"static_hud_lod": BattleRenderQuality.is_fps_cap_lod_active(),
		"high_refresh_lod": BattleRenderQuality.is_high_refresh_lod_active(),
		"chrome_asset_status": str(chrome_status.get(
			"source",
			"procedural_resource_load_fallback"
		)),
		"approved_chrome_promoted": bool(chrome_status.get("approved_chrome_promoted", false)),
		"upgrade_success": _build_upgrade_success_model(),
		"cost": cost,
		"cards": cards,
		"affordable": affordable,
		"show_all_text": ChosikSocketLocalization.text("show_all_tiers"),
		"back_text": TowerRewardPickLocalization.text("upgrade_back"),
		"confirm_text": confirm_text,
		"cost_text": (
			TowerRewardPickLocalization.text("upgrade_cost", {"amount": cost})
			if base_cost > 0
			else ""
		),
		"max_rank_text": ChosikSocketLocalization.text("max_tier"),
		"chosik_socket": chosik,
	}
	if _card_renderer != null and _card_renderer.has_method("build_tower_reward_upgrade_layout"):
		var layout_value: Variant = _card_renderer.call(
			"build_tower_reward_upgrade_layout",
			view_size,
			model
		)
		if layout_value is Dictionary:
			model["layout"] = (layout_value as Dictionary).duplicate(true)
	return model


# 구슬 채우기 화면 모델(chosik_socket_forge_renderer). 채우는 동안에는 결제로 이미 오른 단을 "이전 단 → 오른 단"으로 보여 준다.
# 미리 보기 칸은 올려 둔 구슬의 단(없으면 다음 구슬)이고, 늘어난 값은 지금 단과 비교해 적는다.
func _build_chosik_forge_model(
	phase: String,
	tier: int,
	branch: String,
	completion: Dictionary,
	skill_name: String,
	can_fill: bool
) -> Dictionary:
	var skill_id := _chosik_skill_id
	var filling := _chosik_fill_active
	var from_tier := clampi(_chosik_fill_from_tier, ChosikSocketCatalog.MIN_TIER, tier) if filling else tier
	var effect_mult := ChosikSocketCatalog.get_branch_effect_mult(completion)
	var branch_name := ChosikSocketLocalization.branch_name(branch)
	var next_index := -1
	if phase == ChosikSocketModel.PHASE_COMPARE and not filling:
		next_index = ChosikSocketCatalog.get_filled_socket_count(tier)
	var preview_title := ""
	var preview_rows: Array[Dictionary] = []
	if not filling:
		var preview_tier := -1
		if _chosik_hover_bead >= 0 and _chosik_hover_bead < ChosikSocketCatalog.SOCKET_COUNT:
			preview_tier = _chosik_hover_bead + ChosikSocketCatalog.MIN_TIER + 1
			preview_title = ChosikSocketLocalization.text("forge_bead", {"index": _chosik_hover_bead + 1, "tier": preview_tier})
		elif next_index >= 0:
			preview_tier = tier + 1
			preview_title = ChosikSocketLocalization.text("forge_next", {"tier": preview_tier})
		if preview_tier > ChosikSocketCatalog.MIN_TIER:
			preview_rows = ChosikSocketModel.build_tier_stat_rows(
				branch,
				preview_tier,
				effect_mult,
				tier if preview_tier > tier else -1,
				preview_tier >= ChosikSocketCatalog.MAX_TIER and completion.is_empty()
			)
	var tint := ChosikSocketCatalog.get_icon_tint(branch, ChosikSocketCatalog.MAX_TIER)
	var reward_name := ChosikSocketModel.get_completion_reward_name(completion, skill_name, branch)
	var fill: Dictionary = {}
	if filling:
		fill = {
			"active": true,
			"elapsed": _chosik_fill_elapsed,
			"bead_index": from_tier - ChosikSocketCatalog.MIN_TIER,
			"from_tier": from_tier,
			"target_tier": tier,
			"final": tier >= ChosikSocketCatalog.MAX_TIER,
			"muhon_waiver_text": _chosik_fill_waiver_text,
		}
	return {
		"skill_id": skill_id,
		"icon_id": skill_id,
		"tier": tier,
		"branch": branch,
		"header": ChosikSocketLocalization.text("branch_tier_label", {"branch": branch_name, "tier": tier}),
		"header_from": ChosikSocketLocalization.text("branch_tier_label", {"branch": branch_name, "tier": from_tier}),
		"accent": ChosikSocketCatalog.get_socket_glow_color(branch),
		"tint_rgb": Color(tint.r, tint.g, tint.b),
		"tint_from": ChosikSocketCatalog.get_tint_strength(from_tier),
		"tint_to": ChosikSocketCatalog.get_tint_strength(tier),
		"uvs": ChosikSocketCatalog.get_socket_uvs(skill_id, _get_chosik_icon_path(skill_id)),
		"filled": ChosikSocketCatalog.get_filled_socket_count(from_tier),
		"next_index": next_index,
		"can_fill": can_fill,
		"affordable": can_fill,
		"hover_bead": _chosik_hover_bead,
		"pressed_bead": int(_upgrade_pressed_action.substr(5)) if _upgrade_pressed_action.begins_with("bead:") else -1,
		"current_title": ChosikSocketLocalization.text("forge_current"),
		"current_rows": ChosikSocketModel.build_tier_stat_rows(branch, tier, effect_mult, from_tier if filling else -1, false),
		"completion_text": (
			ChosikSocketLocalization.text("completion_owned", {"reward": reward_name})
			if not reward_name.is_empty()
			else ""
		),
		"preview_title": preview_title,
		"preview_rows": preview_rows,
		"fill": fill,
		"static_lod": BattleRenderQuality.is_fps_cap_lod_active() or BattleRenderQuality.is_high_refresh_lod_active(),
		"time_sec": float(Time.get_ticks_msec()) / 1000.0,
	}


func _build_chosik_cards(
	phase: String,
	tier: int,
	branch: String,
	completion: Dictionary,
	skill_name: String
) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	var skill_id := _chosik_skill_id
	var icon_path := _get_chosik_icon_path(skill_id)
	match phase:
		ChosikSocketModel.PHASE_BRANCH_PICK:
			for branch_id: String in ChosikSocketCatalog.get_branches_for_skill(skill_id):
				cards.append(ChosikSocketModel.build_branch_card(skill_id, branch_id, icon_path))
		ChosikSocketModel.PHASE_COMPARE:
			# 2단 이후의 강화는 구슬 채우기 화면이 그린다(카드 비교 없음). 남은 소비자용 현재 단 카드 한 장.
			cards.append(ChosikSocketModel.build_skill_card(
				skill_id, skill_name, tier, branch, {}, icon_path, "current"
			))
		ChosikSocketModel.PHASE_COMPLETION:
			var state := _get_chosik_state()
			var offer_value: Variant = state.call("get_completion_offer", skill_id) if state != null else []
			if offer_value is Array:
				for reward_value: Variant in offer_value as Array:
					if reward_value is Dictionary:
						cards.append(ChosikSocketModel.build_completion_card(
							reward_value as Dictionary,
							skill_id,
							skill_name,
							branch,
							icon_path
						))
		ChosikSocketModel.PHASE_MAXED:
			cards.append(ChosikSocketModel.build_skill_card(
				skill_id, skill_name, tier, branch, completion, icon_path, "current"
			))
	var selectable := (
		phase == ChosikSocketModel.PHASE_BRANCH_PICK
		or phase == ChosikSocketModel.PHASE_COMPLETION
	)
	for index in range(cards.size()):
		var card := cards[index]
		var pressed := _upgrade_pressed_action == "card:%d" % index
		card["selected"] = selectable and index == _chosik_selected_index
		card["pressed"] = selectable and pressed
		# hover 는 update 가 CHOSIK_CARD_HOVER_EASE_SEC 에 걸쳐 올리고 내린 값(_update_chosik_card_hover).
		card["hover_blend"] = (
			_chosik_card_hover_ease[index]
			if selectable and index < _chosik_card_hover_ease.size()
			else 0.0
		)
	return cards


func _update_chosik_card_hover(delta: float) -> void:
	if _mode != MODE_CHOSIK:
		_chosik_card_hover_ease.clear()
		return
	var pressed_index := int(_upgrade_pressed_action.substr(5)) if _upgrade_pressed_action.begins_with("card:") else -1
	var count := maxi(_chosik_card_hover_ease.size(), maxi(_chosik_hover_card_index, pressed_index) + 1)
	if _chosik_card_hover_ease.size() < count:
		_chosik_card_hover_ease.resize(count)
	var step := clampf(maxf(0.0, delta) / CHOSIK_CARD_HOVER_EASE_SEC, 0.0, 1.0)
	for index in range(count):
		var target := 1.0 if index == _chosik_hover_card_index or index == pressed_index else 0.0
		_chosik_card_hover_ease[index] = move_toward(_chosik_card_hover_ease[index], target, step)


func _get_chosik_skill_name(skill_id: String) -> String:
	var cache_key := "%s:%s" % [LanguageSettings.get_language(), skill_id]
	if _chosik_skill_names.has(cache_key):
		return str(_chosik_skill_names[cache_key])
	var skill_name := skill_id
	var config_key := str(_character_runtime.call(
		"get_skill_config_key",
		ChosikSocketCatalog.get_character_for_skill(skill_id)
	))
	var config := _get_registry_instance(_registry, config_key)
	if config != null and config.has_method("get_skill_data"):
		var data_value: Variant = config.call("get_skill_data", skill_id)
		if data_value is Dictionary:
			skill_name = str((data_value as Dictionary).get("korean", skill_id))
	_chosik_skill_names[cache_key] = skill_name
	return skill_name


func _get_chosik_icon_path(skill_id: String) -> String:
	if _icon_renderer != null and _icon_renderer.has_method("get_icon_path"):
		return str(_icon_renderer.call("get_icon_path", skill_id))
	return ""


func _get_effective_chosik_cost(base_cost: int) -> int:
	if base_cost <= 0:
		return 0
	if _flow_owner != null and _flow_owner.has_method("_get_effective_muhon_cost"):
		return int(_flow_owner.call("_get_effective_muhon_cost", base_cost))
	return base_cost


# 무혼을 내고 한 단 올린다. 결제·기록은 흐름 소유자(apply_reward_pick_chosik_socket)가 하고,
# 단을 올리는 일은 거래 안에서 _grant_chosik_advance 가 한다(잔액 차감 실패면 되돌림).
func _try_purchase_chosik(view_size: Vector2 = VIEW_SIZE) -> void:
	if (
		_upgrade_success_active
		or _chosik_fill_active
		or _flow_owner == null
		or not _flow_owner.has_method("apply_reward_pick_chosik_socket")
	):
		return
	var state := _get_chosik_state()
	var model := _build_chosik_modal_model(view_size)
	if state == null or model.is_empty():
		return
	var skill_id := _chosik_skill_id
	var phase := ChosikSocketModel.resolve_phase(state, skill_id)
	var chosen_branch := ""
	if phase == ChosikSocketModel.PHASE_BRANCH_PICK:
		var cards_value: Variant = model.get("cards", [])
		var cards: Array = cards_value if cards_value is Array else []
		if _chosik_selected_index < 0 or _chosik_selected_index >= cards.size():
			_status_text = ChosikSocketLocalization.text("branch_select_prompt")
			return
		chosen_branch = str((cards[_chosik_selected_index] as Dictionary).get("chosik_branch", ""))
	elif phase != ChosikSocketModel.PHASE_COMPARE:
		return
	var check_value: Variant = state.call("check_advance", skill_id, chosen_branch)
	var check: Dictionary = check_value if check_value is Dictionary else {}
	if not bool(check.get("accepted", false)):
		_status_text = str(check.get("reason", "chosik_socket_rejected"))
		return
	if not bool(model.get("affordable", false)):
		_status_text = TowerRewardPickLocalization.text("insufficient")
		return
	var from_tier := int(check.get("from_tier", ChosikSocketCatalog.MIN_TIER))
	var target_tier := int(check.get("target_tier", from_tier + 1))
	var target_branch := str(check.get("branch", ""))
	var from_branch := str(state.call("get_branch", skill_id))
	var skill_name := _get_chosik_skill_name(skill_id)
	var result_value: Variant = _flow_owner.call(
		"apply_reward_pick_chosik_socket",
		skill_id,
		target_tier,
		target_branch,
		ChosikSocketCatalog.get_cost_for_target_tier(target_tier),
		Callable(self, "_grant_chosik_advance").bind(skill_id, chosen_branch, target_tier),
		Callable(self, "_rollback_chosik_advance").bind(skill_id, from_tier, from_branch)
	)
	var result: Dictionary = result_value if result_value is Dictionary else {}
	if not bool(result.get("accepted", false)) or not bool(result.get("applied", false)):
		_set_transaction_failure_status(result, "reward_pick_chosik_socket_failed")
		return
	_chosik_selected_index = -1
	_chosik_hover_card_index = -1
	_reward_session_id += 1
	var waiver_text := (
		_get_muhon_waiver_feedback_text(result)
		if bool(result.get("muhon_waived", false))
		else ""
	)
	_status_text = (
		waiver_text
		if not waiver_text.is_empty()
		else ChosikSocketLocalization.text("tier_branch_label", {
			"skill": skill_name,
			"branch": ChosikSocketLocalization.branch_name(target_branch),
			"tier": target_tier,
		})
	)
	# 무공 강화의 카드 연소 대신 구슬 채우기 연출(chosik_socket_forge_renderer). 늘어난 효과 줄마다 핑을 울린다.
	var ping_count := 0
	for row: Dictionary in ChosikSocketModel.build_tier_stat_rows(target_branch, target_tier, 1.0, from_tier, false):
		if not str(row.get("delta", "")).is_empty():
			ping_count += 1
	_start_chosik_fill(from_tier, target_tier, waiver_text, mini(ping_count, UPGRADE_SUCCESS_DELTA_PING_MAX))


func _grant_chosik_advance(skill_id: String, branch: String, target_tier: int) -> bool:
	var state := _get_chosik_state()
	if state == null:
		return false
	var result_value: Variant = state.call("advance", skill_id, branch)
	var result: Dictionary = result_value if result_value is Dictionary else {}
	if not bool(result.get("accepted", false)):
		return false
	if int(result.get("target_tier", 0)) != target_tier:
		state.call(
			"revert_advance",
			skill_id,
			int(result.get("from_tier", ChosikSocketCatalog.MIN_TIER)),
			str(result.get("branch", ""))
		)
		return false
	_ensure_chosik_completion_offer(skill_id)
	_notify_chosik_changed()
	return true


func _rollback_chosik_advance(skill_id: String, from_tier: int, from_branch: String) -> void:
	var state := _get_chosik_state()
	if state == null:
		return
	state.call("revert_advance", skill_id, from_tier, from_branch)
	_notify_chosik_changed()


# 5단에 닿으면 완성 보상 세 장을 한 번 굴려 상태에 남긴다(다시 열어도, 이어해도 같은 세 장).
func _ensure_chosik_completion_offer(skill_id: String) -> void:
	var state := _get_chosik_state()
	if state == null or not bool(state.call("needs_completion_choice", skill_id)):
		return
	var existing_value: Variant = state.call("get_completion_offer", skill_id)
	if existing_value is Array and not (existing_value as Array).is_empty():
		return
	var owned: Array = []
	if _runtime_state != null and _runtime_state.has_method("get_perk_fusion_owned_byproduct_ids"):
		var owned_value: Variant = _runtime_state.call("get_perk_fusion_owned_byproduct_ids")
		if owned_value is Array:
			owned = owned_value as Array
	state.call(
		"set_completion_offer",
		skill_id,
		ChosikSocketModel.roll_completion_offer(
			owned,
			PerkConversionFlags.is_enabled(),
			_get_chosik_completion_seed_key(skill_id)
		)
	)


func _get_chosik_completion_seed_key(skill_id: String) -> String:
	var resolution_id := ""
	if _flow_owner != null and _flow_owner.has_method("get_reward_pick_context"):
		var context_value: Variant = _flow_owner.call("get_reward_pick_context")
		if context_value is Dictionary:
			resolution_id = str((context_value as Dictionary).get("node_resolution_id", ""))
	return "%s:%s" % [resolution_id, skill_id]


func _choose_chosik_completion() -> void:
	var state := _get_chosik_state()
	if state == null:
		return
	var offer_value: Variant = state.call("get_completion_offer", _chosik_skill_id)
	var offer: Array = offer_value if offer_value is Array else []
	if _chosik_selected_index < 0 or _chosik_selected_index >= offer.size():
		_status_text = ChosikSocketLocalization.text("completion_pending")
		return
	var reward: Dictionary = offer[_chosik_selected_index]
	if not bool(state.call("choose_completion", _chosik_skill_id, reward)):
		return
	_chosik_selected_index = -1
	_chosik_hover_card_index = -1
	_reward_session_id += 1
	var branch := str(state.call("get_branch", _chosik_skill_id))
	_status_text = ChosikSocketLocalization.text("completion_owned", {
		"reward": ChosikSocketModel.get_completion_reward_name(
			reward,
			_get_chosik_skill_name(_chosik_skill_id),
			branch
		),
	})
	_notify_chosik_changed()
	UiButtonAudioFeedback.play_registry(_registry, "play_ui_card_select")


# 상태가 바뀐 뒤 스킬 설정 보정(완성 옵션의 쿨타임·기력)과 전투 HUD 색을 바로 맞춘다.
func _notify_chosik_changed() -> void:
	if _runtime_state != null and _runtime_state.has_method("notify_chosik_socket_changed"):
		_runtime_state.call("notify_chosik_socket_changed", _owner, _registry)


func _start_chosik_fill(from_tier: int, target_tier: int, waiver_text: String, ping_count: int) -> void:
	_chosik_fill_active = true
	_chosik_fill_elapsed = 0.0
	_chosik_fill_from_tier = from_tier
	_chosik_fill_target_tier = target_tier
	_chosik_fill_waiver_text = waiver_text
	_chosik_fill_ping_count = ping_count
	_chosik_fill_pings_rung = 0
	_chosik_fill_reveal_rung = false
	_upgrade_hover_action = ""
	_upgrade_pressed_action = ""
	_chosik_hover_bead = -1
	UiButtonAudioFeedback.play_registry(_registry, "play_tower_reward_upgrade_press")


# 무공 강화 연출과 같은 소리 박자: 구매음 → 섬광 때 등장음 → 늘어난 효과 줄마다 핑.
func _update_chosik_fill(delta: float) -> void:
	if not _chosik_fill_active:
		return
	var duration := ChosikSocketForgeRenderer.fill_duration(_chosik_fill_target_tier >= ChosikSocketCatalog.MAX_TIER)
	_chosik_fill_elapsed = minf(duration, _chosik_fill_elapsed + maxf(0.0, delta))
	if not _chosik_fill_reveal_rung and _chosik_fill_elapsed >= ChosikSocketForgeRenderer.FILL_FLASH_SEC:
		_chosik_fill_reveal_rung = true
		UiButtonAudioFeedback.play_registry(_registry, "play_tower_reward_upgrade_reveal")
	while (
		_chosik_fill_pings_rung < _chosik_fill_ping_count
		and _chosik_fill_elapsed >= (
			ChosikSocketForgeRenderer.FILL_ROWS_START_SEC
			+ ChosikSocketForgeRenderer.FILL_ROWS_STEP_SEC * float(_chosik_fill_pings_rung)
		)
	):
		_chosik_fill_pings_rung += 1
		var audio: Object = UiButtonAudioFeedback.registry_audio(_registry)
		if audio != null and audio.has_method("play_tower_reward_upgrade_delta_ping"):
			audio.call("play_tower_reward_upgrade_delta_ping", _chosik_fill_pings_rung)
	if _chosik_fill_elapsed >= duration:
		_finish_chosik_fill(false)


# 키로 건너뛰거나 모달을 닫으면 아직 울리는 소리를 줄여 끈다. 끝까지 보면 등장음이 그대로 울려 끝난다.
func _finish_chosik_fill(interrupted: bool = true) -> void:
	if interrupted and _chosik_fill_active:
		UiButtonAudioFeedback.play_registry(_registry, "stop_tower_reward_upgrade_sounds")
	_chosik_fill_active = false
	_chosik_fill_elapsed = 0.0
	_chosik_fill_from_tier = 0
	_chosik_fill_target_tier = 0
	_chosik_fill_waiver_text = ""
	_chosik_fill_ping_count = 0
	_chosik_fill_pings_rung = 0
	_chosik_fill_reveal_rung = false


# 구슬 자리: 그리는 쪽과 같은 배치 함수에 같은 카드 띠·소켓 좌표를 넘긴다(GRT-022).
func _get_chosik_forge_layout(modal_model: Dictionary) -> Dictionary:
	var layout_value: Variant = modal_model.get("layout", {})
	var chosik_value: Variant = modal_model.get("chosik_socket", {})
	var layout: Dictionary = layout_value if layout_value is Dictionary else {}
	var forge_value: Variant = (chosik_value as Dictionary).get("forge", {}) if chosik_value is Dictionary else {}
	var forge: Dictionary = forge_value if forge_value is Dictionary else {}
	var band_value: Variant = layout.get("card_band_rect", Rect2())
	var uvs_value: Variant = forge.get("uvs", [])
	return ChosikSocketForgeLayout.build(
		band_value if band_value is Rect2 else Rect2(),
		uvs_value if uvs_value is Array else []
	)


func _has_actionable_chosik_upgrade() -> bool:
	var state := _get_chosik_state()
	if state == null:
		return false
	var balance := int(_get_balances().get("muhon", 0))
	for slot: Dictionary in _get_chosik_orb_slots():
		var skill_id := str(slot.get("skill_name", ""))
		if bool(state.call("needs_completion_choice", skill_id)):
			return true
		var base_cost := int(state.call("get_next_cost", skill_id))
		if base_cost > 0 and balance >= _get_effective_chosik_cost(base_cost):
			return true
	return false


func is_external_modal_active() -> bool:
	var mythic_item_runtime := _get_registry_instance(_registry, "mythic_item_runtime")
	if (
		mythic_item_runtime != null
		and mythic_item_runtime.has_method("is_acquisition_cinematic_active")
		and bool(mythic_item_runtime.call("is_acquisition_cinematic_active"))
	):
		return true
	if _pending_external_kind == "fusion":
		return (
			_runtime_state != null
			and _runtime_state.has_method("is_perk_fusion_modal_active")
			and bool(_runtime_state.call("is_perk_fusion_modal_active"))
		)
	if _pending_external_kind == "vision_swap":
		return (
			_runtime_state != null
			and _runtime_state.has_method("has_pending_unlock_swap")
			and bool(_runtime_state.call("has_pending_unlock_swap"))
		)
	return false


func _move_selection(direction: int) -> void:
	if choices.is_empty() or direction == 0:
		return
	selected_index = posmod(selected_index + signi(direction), choices.size())


func _purchase(index: int, view_size: Vector2 = VIEW_SIZE) -> void:
	if index < 0 or index >= choices.size() or spent_flags[index]:
		return
	var choice := choices[index]
	var cost := _get_effective_reward_pick_cost(choice)
	var balances := _get_balances()
	var slot_status := _get_choice_slot_status(choice)
	var replacement_required := _is_mugong_replacement_required(choice, slot_status)
	if not bool(slot_status.get("accepted", false)) and not replacement_required:
		_status_text = TowerRewardPickLocalization.text(DISABLED_REASON_PERK_SLOT_LIMIT)
		return
	if int(balances.get("muhon", 0)) < cost:
		_status_text = TowerRewardPickLocalization.text("insufficient")
		return
	# The pick is affordable and the slot accepts it, so the card is chosen.
	# Every reward kind branches below, so the cue belongs here rather than
	# inside one grant path.
	UiButtonAudioFeedback.play_registry(_registry, "play_ui_card_select")
	var kind := str(choice.get("reward_pick_kind", ""))
	if replacement_required:
		_begin_mugong_replacement(index, choice, view_size)
		return
	if kind == "refresh":
		_purchase_refresh(index, choice, cost)
		return
	if kind == "vision" and bool(choice.get("vision_swap_required", false)):
		_begin_vision_swap(index, choice)
		return
	_pending_slot_index = index
	var result: Dictionary = _flow_owner.call(
		"apply_reward_pick_purchase",
		index,
		choice,
		maxi(0, int(choice.get("reward_pick_cost", 0))),
		Callable(self, "_grant_choice").bind(choice),
		Callable(self, "_rollback_choice"),
		_reroll_counter
	)
	if not bool(result.get("accepted", false)) or not bool(result.get("applied", false)):
		_set_transaction_failure_status(result, "reward_pick_purchase_failed")
		_pending_slot_index = -1
		return
	_commit_purchased_slot(index, choice, result)


func _grant_choice(choice: Dictionary) -> bool:
	_capture_runtime_snapshot()
	var kind := str(choice.get("reward_pick_kind", ""))
	if kind == "bag_expansion":
		return (
			_runtime_state.has_method("grant_tower_bag_expansion")
			and bool(_runtime_state.call("grant_tower_bag_expansion"))
		)
	if kind == "fusion":
		if not _runtime_state.has_method("begin_tower_reward_fusion_modal"):
			return false
		var started := bool(_runtime_state.call(
			"begin_tower_reward_fusion_modal",
			choice,
			_registry
		))
		if started:
			_pending_external_kind = "fusion"
		return started
	var previous_context: Dictionary = {}
	var context_value: Variant = _runtime_state.get("current_choice_context")
	if context_value is Dictionary:
		previous_context = (context_value as Dictionary).duplicate(true)
	_runtime_state.set("current_choice_context", {
		"source": "tower_reward_pick",
		"grant_scope": "tower_run",
	})
	var accepted := bool(_runtime_state.call("apply_choice", choice, _owner, _registry))
	_runtime_state.set("current_choice_context", previous_context)
	return accepted


func _purchase_refresh(index: int, choice: Dictionary, _cost: int) -> void:
	var next_generation := _reroll_counter + 1
	var next_offer := _build_offer_for_generation(next_generation)
	if not bool(next_offer.get("accepted", false)):
		_status_text = str(next_offer.get("reason", "reward_pick_refresh_failed"))
		return
	var next_choices := _dictionary_array(next_offer.get("choices", []))
	if next_choices.is_empty() or next_choices.size() > MAX_CARD_COUNT:
		_status_text = "reward_pick_refresh_invalid_offer"
		return
	_pending_slot_index = index
	var result: Dictionary = _flow_owner.call(
		"apply_reward_pick_purchase",
		index,
		choice,
		maxi(0, int(choice.get("reward_pick_cost", 0))),
		Callable(self, "_accept_existing_external_effect"),
		Callable(),
		_reroll_counter
	)
	if not bool(result.get("accepted", false)) or not bool(result.get("applied", false)):
		_set_transaction_failure_status(result, "reward_pick_refresh_failed")
		_pending_slot_index = -1
		return
	_install_refreshed_offer(next_offer, next_generation)
	_apply_muhon_waiver_status(result)


func _build_offer_for_generation(generation: int) -> Dictionary:
	if _flow_owner == null or not _flow_owner.has_method("get_reward_pick_context"):
		return {"accepted": false, "reason": "reward_pick_context_unavailable"}
	var context_value: Variant = _flow_owner.call("get_reward_pick_context")
	if not (context_value is Dictionary):
		return {"accepted": false, "reason": "reward_pick_context_unavailable"}
	return _offer_builder.build_offer(
		context_value as Dictionary,
		_owner,
		_registry,
		_roll_overrides,
		generation
	)


func _install_refreshed_offer(offer: Dictionary, generation: int) -> void:
	var refreshed_choices := _dictionary_array(offer.get("choices", []))
	if refreshed_choices.is_empty() or refreshed_choices.size() > MAX_CARD_COUNT:
		return
	_offer = offer.duplicate(true)
	choices.assign(refreshed_choices)
	spent_flags.clear()
	for _index in range(choices.size()):
		spent_flags.append(false)
	_reroll_counter = maxi(0, generation)
	_track_offered_vision(offer)
	selected_index = 0
	animation_time = 0.0
	reward_hover_mouse_pos = Vector2(-1.0, -1.0)
	purchase_absorption_effects.clear()
	_pending_slot_index = -1
	_pending_runtime_snapshot.clear()
	_status_text = TowerRewardPickLocalization.text("hint")
	_reset_auto_finish_hold()
	_auto_finish_attempted = false
	_perk_slot_status_dirty = true
	_refresh_perk_slot_status_if_needed()
	_reward_session_id += 1
	_prewarm_card_assets()


func _rollback_choice() -> void:
	if _runtime_state != null and _runtime_state.has_method("cancel_pending_unlock_swap"):
		_runtime_state.call("cancel_pending_unlock_swap", _owner)
	_restore_runtime_snapshot()
	_cleanup_external_runtime_modal()


func _begin_vision_swap(index: int, choice: Dictionary) -> void:
	if _runtime_state == null or not _runtime_state.has_method("begin_tower_reward_unlock_swap"):
		return
	_capture_runtime_snapshot()
	_pending_slot_index = index
	if bool(_runtime_state.call(
		"begin_tower_reward_unlock_swap",
		choice,
		_owner,
		_registry
	)):
		_pending_external_kind = "vision_swap"
		return
	_pending_slot_index = -1
	_pending_runtime_snapshot.clear()


func _update_external_modal_return() -> void:
	if _pending_external_kind.is_empty() or is_external_modal_active():
		return
	if _pending_external_kind == "fusion":
		_cleanup_external_runtime_modal()
		_pending_external_kind = ""
		_pending_slot_index = -1
		_pending_runtime_snapshot.clear()
		return
	if _pending_external_kind != "vision_swap":
		return
	var index := _pending_slot_index
	var choice := choices[index] if index >= 0 and index < choices.size() else {}
	var boss_slot_id := str(choice.get("boss_slot_id", ""))
	var runtime_levels_value: Variant = _runtime_state.get("runtime_skill_levels")
	var runtime_levels: Dictionary = runtime_levels_value if runtime_levels_value is Dictionary else {}
	var confirmed := TowerAscentBossRewardCatalog.is_owned(runtime_levels, boss_slot_id)
	_cleanup_external_runtime_modal()
	_pending_external_kind = ""
	if not confirmed:
		_pending_slot_index = -1
		_pending_runtime_snapshot.clear()
		return
	var result: Dictionary = _flow_owner.call(
		"apply_reward_pick_purchase",
		index,
		choice,
		int(choice.get("reward_pick_cost", 0)),
		Callable(self, "_accept_existing_external_effect"),
		Callable(self, "_restore_runtime_snapshot"),
		_reroll_counter
	)
	if bool(result.get("accepted", false)) and bool(result.get("applied", false)):
		_commit_purchased_slot(index, choice, result)
	else:
		_restore_runtime_snapshot()
		_set_transaction_failure_status(result, "vision_swap_purchase_failed")
	_pending_slot_index = -1
	_pending_runtime_snapshot.clear()


func _accept_existing_external_effect() -> bool:
	return true


func _commit_purchased_slot(
	index: int,
	choice: Dictionary,
	transaction_result: Dictionary = {}
) -> void:
	spent_flags[index] = true
	_perk_slot_status_dirty = true
	_start_purchase_absorption(index)
	if str(choice.get("reward_pick_kind", "")) == "vision":
		_flow_owner.call("mark_reward_pick_vision_burned", str(choice.get("boss_slot_id", "")))
	_status_text = TowerRewardPickLocalization.text("spent")
	_apply_muhon_waiver_status(transaction_result)
	_pending_runtime_snapshot.clear()
	if str(choice.get("reward_pick_kind", "")) != "fusion":
		_pending_slot_index = -1
	_select_next_available_slot(index)


func _start_purchase_absorption(index: int) -> void:
	if index < 0 or index >= choices.size():
		return
	purchase_absorption_effects.append({
		"slot_index": index,
		"elapsed": 0.0,
		"duration": TEMP_REWARD_PICK_ABSORB_DURATION_SEC,
	})


func _update_purchase_absorption_effects(delta: float) -> void:
	var safe_delta: float = maxf(0.0, delta)
	for effect_index in range(purchase_absorption_effects.size() - 1, -1, -1):
		var effect: Dictionary = purchase_absorption_effects[effect_index]
		var duration: float = maxf(0.001, float(effect.get("duration", TEMP_REWARD_PICK_ABSORB_DURATION_SEC)))
		effect["elapsed"] = float(effect.get("elapsed", 0.0)) + safe_delta
		if float(effect.get("elapsed", 0.0)) >= duration:
			purchase_absorption_effects.remove_at(effect_index)
		else:
			purchase_absorption_effects[effect_index] = effect


func _update_auto_finish_hold(delta: float, had_absorption_effects: bool) -> void:
	if _auto_finish_attempted or not _has_no_affordable_unspent_card():
		_reset_auto_finish_hold()
		return
	if not purchase_absorption_effects.is_empty():
		_reset_auto_finish_hold()
		return
	if had_absorption_effects:
		_auto_finish_hold_elapsed = 0.0
		_auto_finish_pending = false
		return
	_auto_finish_hold_elapsed += maxf(0.0, delta)
	if (
		_auto_finish_hold_elapsed
		>= TowerAscentTuning.TEMP_REWARD_PICK_EMPTY_BOARD_HOLD_SEC
	):
		_auto_finish_pending = true


func _can_auto_finish() -> bool:
	return (
		active
		and _mode == MODE_BOARD
		and not is_external_modal_active()
		and purchase_absorption_effects.is_empty()
		and _has_no_affordable_unspent_card()
		and not _auto_finish_attempted
	)


func _has_no_affordable_unspent_card() -> bool:
	if spent_flags.is_empty():
		return false
	# 초식 강화가 남아 있으면(살 수 있거나 5단 완성 보상이 대기 중) 빈 보드로 보고 저절로 닫지 않는다.
	if _has_actionable_chosik_upgrade():
		return false
	var balances := _get_balances()
	for index in range(choices.size()):
		if index < spent_flags.size() and not spent_flags[index]:
			if _get_purchase_disabled_reason(index, choices[index], balances).is_empty():
				return false
	return true


func _get_purchase_disabled_reason(
	index: int,
	choice: Dictionary,
	balances: Dictionary
) -> String:
	if index < 0 or index >= spent_flags.size() or spent_flags[index]:
		return "spent"
	var slot_status := _get_choice_slot_status(choice)
	if (
		not bool(slot_status.get("accepted", false))
		and not _is_mugong_replacement_required(choice, slot_status)
	):
		return DISABLED_REASON_PERK_SLOT_LIMIT
	if int(balances.get("muhon", 0)) < _get_effective_reward_pick_cost(choice):
		return DISABLED_REASON_INSUFFICIENT_MUHON
	return ""


func _apply_muhon_waiver_status(result: Dictionary) -> void:
	if bool(result.get("muhon_waived", false)):
		_status_text = _get_muhon_waiver_feedback_text(result)


func _get_muhon_waiver_feedback_text(result: Dictionary) -> String:
	var provided := str(result.get("muhon_waiver_text", "")).strip_edges()
	if not provided.is_empty():
		return provided
	return TowerRewardPickLocalization.text("samjaegaemun_waiver_receipt")


func _set_transaction_failure_status(result: Dictionary, fallback_reason: String) -> void:
	if str(result.get("reason", "")) == DISABLED_REASON_INSUFFICIENT_MUHON:
		_status_text = TowerRewardPickLocalization.text("insufficient")
		return
	_status_text = str(result.get("reason", fallback_reason))


func _is_mugong_replacement_required(
	choice: Dictionary,
	slot_status: Dictionary
) -> bool:
	if bool(slot_status.get("accepted", false)):
		return false
	if str(slot_status.get("blocked_reason", "")) != DISABLED_REASON_PERK_SLOT_LIMIT:
		return false
	if str(choice.get("reward_pick_kind", "")) not in ["mugong", "supreme"]:
		return false
	# 보유 중인 카운트형(활주구슬 추가 구슬)은 교체 계획이 거부하므로
	# (replacement_choice_owned) 교체 모달을 열지 않고 슬롯 한도로 잠근다.
	var choice_id := str(choice.get("id", choice.get("perk_id", ""))).strip_edges()
	if int(_get_runtime_skill_levels().get(choice_id, 0)) > 0:
		return false
	return (
		_runtime_state != null
		and _runtime_state.has_method("build_tower_reward_mugong_replacement_plan")
		and _runtime_state.has_method("apply_tower_reward_mugong_replacement")
	)


func _get_effective_reward_pick_cost(choice: Dictionary) -> int:
	var base_cost := maxi(0, int(choice.get("reward_pick_cost", 0)))
	if _flow_owner != null and _flow_owner.has_method("_get_effective_reward_pick_cost"):
		return int(_flow_owner.call("_get_effective_reward_pick_cost", choice, base_cost))
	if str(choice.get("reward_pick_kind", "")) != "fusion":
		return base_cost
	if (
		_runtime_state == null
		or not _runtime_state.has_method("get_downtown_treasure_map_fusion_muhon_cost")
	):
		return base_cost
	return maxi(0, int(_runtime_state.call(
		"get_downtown_treasure_map_fusion_muhon_cost",
		base_cost
	)))


func _get_choice_slot_status(choice: Dictionary, target_level: int = -1) -> Dictionary:
	if str(choice.get("reward_pick_kind", "")) == "ember_capacity":
		return {"accepted": true, "blocked_reason": ""}
	if _catalog == null or not _catalog.has_method("get_perk_slot_apply_status"):
		return {"accepted": true, "blocked_reason": ""}
	var status_value: Variant = _catalog.call(
		"get_perk_slot_apply_status",
		choice,
		_get_runtime_skill_levels(),
		_registry,
		target_level
	)
	return (
		(status_value as Dictionary).duplicate(true)
		if status_value is Dictionary
		else {"accepted": false, "blocked_reason": DISABLED_REASON_PERK_SLOT_LIMIT}
	)


func _reset_auto_finish_hold() -> void:
	_auto_finish_hold_elapsed = 0.0
	_auto_finish_pending = false


func _get_purchase_absorption_for_slot(index: int) -> Dictionary:
	for effect in purchase_absorption_effects:
		if int(effect.get("slot_index", -1)) == index:
			return effect
	return {}


func _build_purchase_absorption_view_models(
	view_size: Vector2,
	ledger_interaction_model: Dictionary = {}
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var static_hud_lod := BattleRenderQuality.is_fps_cap_lod_active()
	var high_refresh_lod := BattleRenderQuality.is_high_refresh_lod_active()
	var trail_count := 1 if static_hud_lod or high_refresh_lod else 3
	for effect in purchase_absorption_effects:
		var slot_index := int(effect.get("slot_index", -1))
		if (
			slot_index < 0
			or slot_index >= choices.size()
			or _absorption_target_resolver == null
			or not _absorption_target_resolver.has_method("resolve_target")
		):
			continue
		var target_value: Variant = _absorption_target_resolver.call(
			"resolve_target",
			choices[slot_index],
			_owner,
			_registry,
			view_size,
			ledger_interaction_model
		)
		if not (target_value is Dictionary):
			continue
		var target := target_value as Dictionary
		# Generic purchase absorption follows the visible currency plaque. Skill
		# and mugong acquisitions retain their explicit equipped-slot destination.
		if str(target.get("destination_kind", "")) == TowerCardAbsorptionTargetResolver.DESTINATION_BOTTOM_CENTER:
			var muhon_rect: Rect2 = _get_top_bar_layout().get("muhon_rect", Rect2())
			if muhon_rect.has_area():
				target = target.duplicate()
				target["target_pos"] = muhon_rect.get_center()
				target["target_rect"] = muhon_rect
				target["destination_kind"] = "top_bar_muhon"
		if not (target.get("target_pos", null) is Vector2):
			continue
		var duration: float = maxf(0.001, float(effect.get("duration", TEMP_REWARD_PICK_ABSORB_DURATION_SEC)))
		result.append({
			"slot_index": slot_index,
			"choice_id": str(choices[slot_index].get("id", "")),
			"progress": clampf(float(effect.get("elapsed", 0.0)) / duration, 0.0, 1.0),
			"target_pos": target.get("target_pos", Vector2.ZERO),
			"target_slot_index": int(target.get("slot_index", -1)),
			"target_cell_index": int(target.get("target_cell_index", -1)),
			"target_key": str(target.get("target_key", "")),
			"target_rect": target.get("target_rect", Rect2()),
			"destination_kind": str(target.get("destination_kind", "")),
			"blank_destination_cell": (
				str(target.get("destination_kind", ""))
				== TowerCardAbsorptionTargetResolver.DESTINATION_MUGONG_SLOT
			),
			"static_hud_lod": static_hud_lod,
			"high_refresh_lod": high_refresh_lod,
			"trail_count": trail_count,
		})
	return result


func _get_top_bar_layout() -> Dictionary:
	if _registry == null or not _registry.has_method("get_cached_instance"):
		return {}
	var board: Object = _registry.get_cached_instance("scoreboard_renderer")
	return board.get_top_bar_layout() if board != null and board.has_method("get_top_bar_layout") else {}


func _select_next_available_slot(purchased_index: int) -> void:
	if spent_flags.is_empty():
		return
	for offset in range(1, spent_flags.size() + 1):
		var candidate: int = posmod(purchased_index + offset, spent_flags.size())
		if not spent_flags[candidate]:
			selected_index = candidate
			return


func _finish() -> void:
	if not active or _mode != MODE_BOARD or is_external_modal_active():
		return
	if _is_finish_blocked_by_purchase_absorption():
		return
	var result: Dictionary = _flow_owner.call(
		"finalize_reward_pick",
		_offered_vision_boss_slot_id
	)
	if not bool(result.get("accepted", false)):
		_status_text = str(result.get("reason", "reward_pick_finish_failed"))
		return
	var callback := _finish_callback
	reset()
	if callback.is_valid():
		callback.call()


func _is_finish_blocked_by_purchase_absorption() -> bool:
	return not purchase_absorption_effects.is_empty()


func _capture_runtime_snapshot() -> void:
	_pending_runtime_snapshot.clear()
	if _runtime_state != null and _runtime_state.has_method("build_tower_reward_mutation_snapshot"):
		var mutation_value: Variant = _runtime_state.call("build_tower_reward_mutation_snapshot")
		if mutation_value is Dictionary:
			_pending_runtime_snapshot = (mutation_value as Dictionary).duplicate(true)
			return
	if _runtime_state != null and _runtime_state.has_method("build_unlock_save_snapshot"):
		var value: Variant = _runtime_state.call("build_unlock_save_snapshot")
		if value is Dictionary:
			_pending_runtime_snapshot = (value as Dictionary).duplicate(true)


func _restore_runtime_snapshot() -> void:
	if (
		_pending_runtime_snapshot.is_empty()
		or _runtime_state == null
	):
		return
	if _runtime_state.has_method("restore_tower_reward_mutation_snapshot"):
		_runtime_state.call(
			"restore_tower_reward_mutation_snapshot",
			_pending_runtime_snapshot,
			_owner,
			_registry,
			_catalog
		)
		return
	if not _runtime_state.has_method("apply_unlock_save_snapshot"):
		return
	_runtime_state.call(
		"apply_unlock_save_snapshot",
		_pending_runtime_snapshot,
		_owner,
		_registry
	)


func _cleanup_external_runtime_modal() -> void:
	if _runtime_state != null and _runtime_state.has_method("end_tower_reward_external_modal"):
		_runtime_state.call("end_tower_reward_external_modal", _owner)


func _get_balances() -> Dictionary:
	if _flow_owner != null and _flow_owner.has_method("get_run_state_snapshot"):
		var value: Variant = _flow_owner.call("get_run_state_snapshot")
		if value is Dictionary:
			return (value as Dictionary).duplicate(true)
	return {}


func _build_reward_layout(view_size: Vector2) -> Dictionary:
	return _layout.build_layout(
		view_size,
		choices.size(),
		stats_band_enabled,
		TEMP_REWARD_PICK_PANEL_GAP_PX,
		_get_reward_footer_reserve()
	)


func _get_reward_footer_reserve() -> float:
	return CONTINUE_SIZE.y + CONTINUE_BOTTOM_MARGIN


func _capture_stats_context() -> bool:
	if _runtime_state == null or not _runtime_state.has_method("capture_stats_context"):
		return false
	return bool(_runtime_state.call("capture_stats_context", _owner, _registry))


func _refresh_perk_slot_status_if_needed() -> void:
	if not _perk_slot_status_dirty:
		return
	_perk_slot_status_dirty = false
	_current_perk_slot_status.clear()
	if _catalog == null or not _catalog.has_method("get_perk_slot_status"):
		return
	var levels := _get_runtime_skill_levels()
	var status_value: Variant = _catalog.call(
		"get_perk_slot_status",
		levels,
		_registry
	)
	if status_value is Dictionary:
		_current_perk_slot_status = (status_value as Dictionary).duplicate(true)


func _build_reward_runtime_snapshot() -> Dictionary:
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
	snapshot["reward_pick_spent_flags"] = spent_flags.duplicate()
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


func _prewarm_card_assets() -> void:
	if _card_renderer != null and _card_renderer.has_method("prewarm_traditional_choice_assets"):
		_card_renderer.call("prewarm_traditional_choice_assets")
	if (
		_card_renderer != null
		and _card_renderer.has_method("prewarm_tower_reward_upgrade_success_fx")
	):
		_card_renderer.call("prewarm_tower_reward_upgrade_success_fx")
	if _icon_renderer != null and _icon_renderer.has_method("prewarm_assets"):
		_icon_renderer.call("prewarm_assets")
	if _icon_renderer != null and _icon_renderer.has_method("prewarm_chosik_colorize"):
		_icon_renderer.call("prewarm_chosik_colorize")
	# 구슬 채우기 화면의 유리알·채움·금테 텍스처(그리기에서는 굽지 않는다, 한 번 구우면 다시 굽지 않음).
	if ChosikSocketCatalog.is_enabled():
		ChosikSocketForgeRenderer.prewarm()
		ChosikSocketBranchPickRenderer.prewarm(_icon_renderer)
	if _card_renderer != null and _card_renderer.has_method("prewarm_tower_reward_chosik_orb_overlay"):
		_card_renderer.call("prewarm_tower_reward_chosik_orb_overlay")


func _dictionary_array(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if value is Array:
		for entry in value as Array:
			if entry is Dictionary:
				result.append((entry as Dictionary).duplicate(true))
	return result


func _get_registry_instance(registry: Object, key: String) -> Object:
	if registry == null:
		return null
	for method_name in ["get_cached_instance", "get_instance"]:
		if registry.has_method(method_name):
			var value: Variant = registry.call(method_name, key)
			if value is Object and value != null:
				return value as Object
	return null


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
