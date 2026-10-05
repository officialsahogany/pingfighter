extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const RuntimePerkActivationNotifier := preload(
	"res://scripts/characters/runtime_perk_activation_notifier.gd"
)

const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const PerkConversionValues := preload("res://scripts/characters/perk_conversion_values.gd")
const GamepadInput := preload("res://scripts/core/gamepad_input.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const ITEM_PANDORA_LEGACY := "pandora_legacy"
const CARD_COUNT := 3
# Choice icons are queued at the round-win score event and collected by worker
# reads before the next serve opens the casket, which otherwise decoded them in
# that physics frame (10/05 live: pandora_selection 70-130 ms).
const ICON_PREFETCH_MAX_MSEC := 30000
const ICON_PREFETCH_MAX_POLLS := 4000

var _icon_prefetch_pending: Array[String] = []
const ACTIVE_ITEM_KOREAN_NAMES := {
	"gauge_charge": "탕약",
	"life_elixir": "오색약수",
	"vitamin_pill": "경신단",
	"aipill": "신령환",
	"pandora_box": "도깨비 보따리",
	"grenade": "폭화탄",
	"flare": "환광탄",
	"tear_gas": "매운연기통",
	"dynamite": "폭렬화통",
	"molotov": "열화병",
	"stopwatch": "요술 회중시계",
	"magnet_field": "흡인진",
	"long_boost": "거신단",
	"regeneration_potion": "원기탕",
	"holy_barrier": "금강결계",
	"dash_boost": "축지부",
	"wall": "토벽패",
	"boomerang": "회선표",
	"banana": "바나나",
	"soap": "비누",
	"spider_mine": "귀주뢰",
}


func is_equipped(runtime: Object) -> bool:
	return runtime.is_equipped(ITEM_PANDORA_LEGACY)


func is_active(runtime: Object) -> bool:
	if PerkConversionFlags.is_enabled():
		return _get_converted_perk_level(runtime) > 0
	return is_equipped(runtime)


func get_selection_quality(runtime: Object) -> float:
	if PerkConversionFlags.is_enabled():
		return _get_converted_mythic_value(runtime, "selection_quality")
	if not is_equipped(runtime):
		return 0.0
	return clamp(runtime.roll_query.get_equipped_roll_value(runtime, ITEM_PANDORA_LEGACY, "selection_quality"), 0.0, 100.0)


func get_trigger_chance(runtime: Object) -> float:
	if PerkConversionFlags.is_enabled():
		return _get_converted_mythic_value(runtime, "trigger_chance")
	if not is_equipped(runtime):
		return 0.0
	return clamp(runtime.roll_query.get_equipped_roll_value(runtime, ITEM_PANDORA_LEGACY, "trigger_chance"), 0.0, 100.0)


func is_selection_active(runtime: Object) -> bool:
	return runtime.pandora_legacy_selection_state.is_active()


func update_selection_overlay(runtime: Object, delta: float) -> void:
	update_selection_frames(runtime, maxf(0.0, delta * 60.0))


func update_selection_frames(runtime: Object, fps_scale: float) -> void:
	var state: Object = runtime.pandora_legacy_selection_state
	if not state.is_active():
		return
	var owner: Object = state.selection_owner.get_ref() if state.selection_owner != null else null
	var renderer: Object = runtime.pandora_legacy_selection_renderer
	if renderer.chrome._prewarm_pending or renderer.is_open_fx_prewarm_pending(is_active(runtime)):
		prewarm_chrome_step(runtime, owner)
	state.advance_timer(fps_scale)
	renderer.chrome.prepare_view(_selection_view(owner), PlayfieldWidthPolicy.get_width(owner))
	if state.confirming and state.confirm_progress() >= 1.0:
		_finish_confirmation(runtime)


# Chrome textures and the E2 open-FX host share one active-only lane. Without an owner
# Node (no canvas yet) only the textures step; the host joins at boot / selection entry.
# "Active" = converted 금기개함 perk level > 0 (production perk conversion) or the legacy
# equipped item; the trigger predicate (try_queue_round_win) uses the same is_active().
# Gating on is_equipped() alone left every converted-perk run on the chromeless fallback
# (user report 2026-09-13: 금기개함 발동 시 함 그림이 안 보임).
func prewarm_chrome_step(runtime: Object, owner: Object = null) -> bool:
	var equipped: bool = is_active(runtime)
	var renderer: Object = runtime.pandora_legacy_selection_renderer
	var chrome_ready: bool = renderer.chrome.prewarm_step(equipped)
	var fx_ready: bool = renderer.prewarm_open_fx_step(equipped, owner)
	return chrome_ready and fx_ready


func has_pending_selection(runtime: Object) -> bool:
	return runtime.pandora_legacy_selection_state.has_pending()


func try_queue_round_win(
	runtime: Object,
	deps: Dictionary = {}
) -> bool:
	runtime.pandora_legacy_selection_state.reset_trigger_result()
	if not is_active(runtime):
		return false
	var trigger_chance: float = get_trigger_chance(runtime)
	if trigger_chance <= 0.0:
		return false
	var roll: float = randf() * 100.0
	runtime.pandora_legacy_selection_state.set_trigger_roll(roll)
	if roll >= trigger_chance:
		return false
	var owner: Object = deps.get("owner", null)
	var registry: Object = deps.get("registry", null)
	var choices: Array = generate_selection_choices(runtime, owner, registry)
	if choices.size() < CARD_COUNT:
		return false
	runtime.pandora_legacy_selection_state.queue_choices(choices)
	if owner is Node:
		_prefetch_choice_icons(choices)
	RuntimePerkActivationNotifier.notify_from_deps(
		deps,
		"pandora_legacy",
		"round_win_selection_queued",
		{"choice_count": choices.size()}
	)
	return true


func start_pending_selection(runtime: Object, owner: Object = null, registry: Object = null) -> bool:
	if not runtime.pandora_legacy_selection_state.start_pending():
		return false
	_prepare_selection(runtime, owner)
	runtime._sync_owner(owner, registry)
	_queue_owner_redraw(owner)
	return true


func start_selection(runtime: Object, choices: Array, owner: Object = null, registry: Object = null) -> bool:
	if not runtime.pandora_legacy_selection_state.start(choices):
		return false
	_prepare_selection(runtime, owner)
	runtime._sync_owner(owner, registry)
	_queue_owner_redraw(owner)
	return true


func confirm_selection(runtime: Object, index: int, owner: Object, registry: Object = null) -> bool:
	var state: Object = runtime.pandora_legacy_selection_state
	if not state.is_active() or state.confirming:
		return false
	# All confirmation routes share this gate. Skipping never grants a reward.
	if not state.is_selectable():
		var skipped: bool = state.skip_intro()
		_queue_owner_redraw(owner)
		return skipped
	var started: bool = state.begin_confirmation(index, owner, registry)
	runtime._sync_owner(owner, registry)
	_queue_owner_redraw(owner)
	return started


func _finish_confirmation(runtime: Object) -> void:
	var state: Object = runtime.pandora_legacy_selection_state
	var owner: Object = state.confirm_owner.get_ref() if state.confirm_owner != null else null
	var registry: Object = state.confirm_registry.get_ref() if state.confirm_registry != null else null
	var selected_item: Dictionary = state.get_selected_item(state.selected_index)
	if selected_item.is_empty():
		clear_selection(runtime, false)
		return
	# Clear before grant: acquisition can synchronously re-enter modal routing.
	clear_selection(runtime, false)
	var granted: bool = grant_selected_item(runtime, selected_item, owner, registry)
	if granted:
		runtime.audio_router.play_pickup_audio(runtime, registry)
	runtime._sync_owner(owner, registry)
	_queue_owner_redraw(owner)


func _prefetch_choice_icons(choices: Array) -> void:
	for choice: Variant in choices:
		var path := str((choice as Dictionary).get("icon_path", "")) if choice is Dictionary else ""
		if path.is_empty() or _icon_prefetch_pending.has(path) or ProjectResourceLoader.get_cached_texture(path) != null:
			continue
		_icon_prefetch_pending.append(path)
	if _icon_prefetch_pending.is_empty():
		return
	ProjectResourceLoader.request_texture_group_threaded(_icon_prefetch_pending)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not tree.process_frame.is_connected(_pump_icon_prefetch):
		tree.process_frame.connect(_pump_icon_prefetch)


func _pump_icon_prefetch() -> void:
	# Same bounded worker lane as the equipped skill cut-ins: one collection per
	# frame, no synchronous fallback here; the casket keeps its own load path.
	if not _icon_prefetch_pending.is_empty():
		var result := ProjectResourceLoader.prewarm_texture_threaded_step(
			_icon_prefetch_pending[0], "", "", ICON_PREFETCH_MAX_MSEC, ICON_PREFETCH_MAX_POLLS, false, true, false
		)
		if bool(result.get("done", false)) and str(result.get("phase", "")) != "foreign_slot_wait":
			_icon_prefetch_pending.pop_front()
		ProjectResourceLoader.request_texture_group_threaded(_icon_prefetch_pending)
	if _icon_prefetch_pending.is_empty():
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.process_frame.is_connected(_pump_icon_prefetch):
			tree.process_frame.disconnect(_pump_icon_prefetch)


func _prepare_selection(runtime: Object, owner: Object) -> void:
	var state: Object = runtime.pandora_legacy_selection_state
	# Re-enter the same equipped-only threaded prewarm lane for a late acquisition.
	# Its bounded polling ends when ready; steady draw/update never loads resources.
	prewarm_chrome_step(runtime, owner)
	# A fresh selection restarts C's clock; the E2 host re-begins on the next draw.
	runtime.pandora_legacy_selection_renderer.retire_open_fx()
	state.selection_owner = weakref(owner) if owner != null else null
	var renderer: Object = runtime.pandora_legacy_selection_renderer
	renderer.chrome.prepare_selection(renderer, state.items, runtime.pandora_legacy_icon_texture_cache,
		ACTIVE_ITEM_KOREAN_NAMES, _selection_view(owner), PlayfieldWidthPolicy.get_width(owner))


func _selection_view(owner: Object) -> Vector2:
	if owner != null and owner.has_method("get_viewport_rect"):
		return owner.get_viewport_rect().size
	return Vector2(760, 750)


func cancel_selection(runtime: Object, owner: Object, registry: Object = null) -> bool:
	return confirm_selection(runtime, 0, owner, registry)


func generate_selection_choices(
	runtime: Object,
	owner: Object = null,
	registry: Object = null
) -> Array:
	var quality_bonus: float = get_selection_quality(runtime) / 100.0
	return runtime.pandora_legacy_choice_builder.generate_choices(
		runtime.pandora_legacy_pool_builder.build_active_pool(owner, registry),
		runtime.pandora_legacy_pool_builder.build_passive_pool(runtime.catalog, owner),
		runtime.pandora_legacy_pool_builder.build_mythic_pool(runtime.catalog),
		quality_bonus,
		ACTIVE_ITEM_KOREAN_NAMES,
		CARD_COUNT
	)


func get_card_rect(runtime: Object, index: int, view_size: Vector2) -> Rect2:
	return runtime.pandora_legacy_selection_renderer.get_card_rect(index, view_size, CARD_COUNT)


func get_card_index_at(runtime: Object, position: Vector2, view_size: Vector2) -> int:
	return runtime.pandora_legacy_selection_renderer.get_card_index_at(position, view_size, CARD_COUNT)


func draw_selection(runtime: Object, canvas: CanvasItem, view_size: Vector2) -> void:
	runtime.pandora_legacy_selection_renderer.draw_selection_overlay(
		canvas,
		runtime.pandora_legacy_selection_state,
		runtime.pandora_legacy_icon_texture_cache,
		view_size,
		ACTIVE_ITEM_KOREAN_NAMES,
		CARD_COUNT
	)


func handle_selection_input(
	runtime: Object,
	event: InputEvent,
	owner: Object,
	registry: Object,
	view_size: Vector2
) -> bool:
	if not runtime.pandora_legacy_selection_state.is_active():
		return false
	var state: Object = runtime.pandora_legacy_selection_state
	if state.confirming:
		return true
	if not state.is_selectable():
		if _is_confirmation_input(event):
			confirm_selection(runtime, state.selected_index, owner, registry)
		return true
	if event is InputEventMouseMotion:
		var hover_index: int = get_card_index_at(runtime, event.position, view_size)
		if hover_index >= 0 and hover_index != int(runtime.pandora_legacy_selection_state.selected_index):
			runtime.pandora_legacy_selection_state.set_selected_index(hover_index)
			_queue_owner_redraw(owner)
		return true
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			var clicked_index: int = get_card_index_at(runtime, mouse_event.position, view_size)
			if clicked_index >= 0:
				confirm_selection(runtime, clicked_index, owner, registry)
		return true
	if GamepadInput.is_gamepad_event(event):
		var horizontal_direction: int = GamepadInput.get_menu_horizontal_event(event)
		if horizontal_direction != 0:
			runtime.pandora_legacy_selection_state.move_selected(horizontal_direction)
			_queue_owner_redraw(owner)
			return true
		if GamepadInput.is_confirm_event(event):
			confirm_selection(runtime, int(runtime.pandora_legacy_selection_state.selected_index), owner, registry)
			return true
		if GamepadInput.is_cancel_event(event):
			cancel_selection(runtime, owner, registry)
			return true
		return true
	if event is InputEventKey:
		var key_event: InputEventKey = event
		if not key_event.pressed or key_event.echo:
			return true
		var keycode: int = key_event.keycode if key_event.keycode != 0 else key_event.physical_keycode
		match keycode:
			KEY_LEFT, KEY_A:
				runtime.pandora_legacy_selection_state.move_selected(-1)
				_queue_owner_redraw(owner)
				return true
			KEY_RIGHT, KEY_D:
				runtime.pandora_legacy_selection_state.move_selected(1)
				_queue_owner_redraw(owner)
				return true
			KEY_SPACE, KEY_ENTER:
				confirm_selection(runtime, int(runtime.pandora_legacy_selection_state.selected_index), owner, registry)
				return true
			KEY_ESCAPE:
				cancel_selection(runtime, owner, registry)
				return true
	return true


func _is_confirmation_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if GamepadInput.is_gamepad_event(event):
		return GamepadInput.is_confirm_event(event) or GamepadInput.is_cancel_event(event)
	if event is InputEventKey and event.pressed and not event.echo:
		var keycode: int = event.keycode if event.keycode != 0 else event.physical_keycode
		return keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]
	return false


func grant_selected_item(
	runtime: Object,
	selected_item: Dictionary,
	owner: Object,
	registry: Object = null
) -> bool:
	return runtime.pandora_legacy_grant_router.grant_selected_item(
		selected_item,
		runtime,
		owner,
		registry,
		runtime.catalog
	)


func clear_selection(runtime: Object, clear_pending: bool = true) -> void:
	runtime.pandora_legacy_selection_state.clear_selection(clear_pending)
	runtime.pandora_legacy_selection_renderer.retire_open_fx()


func clear_runtime(runtime: Object) -> void:
	runtime.pandora_legacy_selection_state.clear_runtime()
	runtime.pandora_legacy_icon_texture_cache.clear()
	runtime.pandora_legacy_selection_renderer.retire_open_fx()


# Match-boundary normalize layer. A queued selection is a NEXT-ROUND reward window
# that lives inside ONE match: it is queued on a won round and consumed at the
# following serve. No pending may survive a match / stage boundary — the serve that
# would have consumed it never comes, so it opens at the next stage's first serve
# regardless of who won that round (the "금기개함 fires on a lost round" report).
#
# Deliberately NOT wired into reset_round(): an ordinary round win legitimately
# queues here and must survive that round boundary to be consumed. Only the match
# end and the stage transition may normalize. Keeps the icon texture cache warm —
# only selection state is boundary-scoped.
func normalize_selection_for_boundary(runtime: Object) -> bool:
	var selection_state: Object = runtime.pandora_legacy_selection_state
	if selection_state == null:
		return false
	if not selection_state.has_pending() and not selection_state.is_active():
		return false
	selection_state.clear_selection(true)
	selection_state.reset_trigger_result()
	runtime.pandora_legacy_selection_renderer.retire_open_fx()
	return true


func _queue_owner_redraw(owner: Object) -> void:
	if owner != null and owner.has_method("request_battle_redraw"):
		owner.request_battle_redraw()
	elif owner != null and owner.has_method("queue_redraw"):
		owner.queue_redraw()


func _get_converted_mythic_value(runtime: Object, key: String) -> float:
	if _get_converted_perk_level(runtime) <= 0:
		return 0.0
	return PerkConversionValues.get_mythic_value(ITEM_PANDORA_LEGACY, key)


func _get_converted_perk_level(runtime: Object) -> int:
	if runtime != null and runtime.has_method("get_converted_perk_effect_level"):
		return max(0, int(runtime.get_converted_perk_effect_level(ITEM_PANDORA_LEGACY)))
	return 0
