extends RefCounted

const CARD_COUNT := 3
const CasketLayout := preload("res://scripts/items/pandora_casket_layout.gd")

var pending_choices: Array = []
var active := false
var items: Array = []
var selected_index := 0
var timer_frames := 0.0
var confirming := false
var confirm_timer_frames := 0.0
var confirm_owner: WeakRef
var confirm_registry: WeakRef
var selection_owner: WeakRef
var last_trigger_roll_pct := -1.0
var last_triggered := false


func clear_runtime() -> void:
	clear_selection(true)
	reset_trigger_result()


func reset_trigger_result() -> void:
	last_trigger_roll_pct = -1.0
	last_triggered = false


func set_trigger_roll(roll_pct: float) -> void:
	last_trigger_roll_pct = roll_pct


func queue_choices(choices: Array) -> void:
	pending_choices = _duplicate_choices(choices)
	last_triggered = true


func has_pending() -> bool:
	return not pending_choices.is_empty()


func start_pending() -> bool:
	if pending_choices.size() < CARD_COUNT:
		return false
	return start(pending_choices)


func start(choices: Array) -> bool:
	if choices.size() < CARD_COUNT:
		return false
	items.clear()
	for i in range(CARD_COUNT):
		var choice: Dictionary = _get_dict(choices[i])
		if not choice.is_empty():
			items.append(choice.duplicate(true))
	if items.size() < CARD_COUNT:
		clear_selection(true)
		return false
	pending_choices.clear()
	active = true
	selected_index = 0
	timer_frames = 0.0
	_reset_confirmation()
	return true


func is_active() -> bool:
	return active


func get_selected_item(index: int) -> Dictionary:
	if not active or items.is_empty():
		return {}
	var clamped_index: int = int(clamp(index, 0, items.size() - 1))
	return _get_dict(items[clamped_index]).duplicate(true)


func clear_selection(clear_pending: bool = true) -> void:
	active = false
	items.clear()
	selected_index = 0
	timer_frames = 0.0
	_reset_confirmation()
	selection_owner = null
	if clear_pending:
		pending_choices.clear()


func advance_timer(fps_scale: float) -> void:
	timer_frames += max(0.0, fps_scale)
	if confirming:
		confirm_timer_frames += maxf(0.0, fps_scale)


func is_selectable() -> bool:
	return active and not confirming and CasketLayout.phase(timer_frames / 60.0) == CasketLayout.Phase.SELECTABLE


func skip_intro() -> bool:
	if not active or confirming or timer_frames / 60.0 < CasketLayout.SKIP_START:
		return false
	timer_frames = CasketLayout.SELECTABLE_START * 60.0
	return true


func begin_confirmation(index: int, owner: Object, registry: Object) -> bool:
	if not is_selectable():
		return false
	set_selected_index(index)
	confirming = true
	confirm_timer_frames = 0.0
	confirm_owner = weakref(owner) if owner != null else null
	confirm_registry = weakref(registry) if registry != null else null
	return true


func confirm_progress() -> float:
	return clampf(confirm_timer_frames / (CasketLayout.CONFIRM_DURATION * 60.0), 0.0, 1.0)


func _reset_confirmation() -> void:
	confirming = false
	confirm_timer_frames = 0.0
	confirm_owner = null
	confirm_registry = null


func set_selected_index(index: int) -> void:
	selected_index = int(clamp(index, 0, CARD_COUNT - 1))


func move_selected(delta: int) -> void:
	selected_index = posmod(selected_index + delta, CARD_COUNT)


func get_items() -> Array:
	return _duplicate_choices(items)


func get_snapshot() -> Dictionary:
	return {
		"pending": has_pending(),
		"selection_active": active,
		"selection_items": get_items(),
		"selected_index": selected_index,
		"selection_timer_frames": timer_frames,
		"selection_confirming": confirming,
		"selection_confirm_timer_frames": confirm_timer_frames,
		"last_trigger_roll_pct": last_trigger_roll_pct,
		"last_triggered": last_triggered,
	}


func _duplicate_choices(source: Array) -> Array:
	var result: Array = []
	for value in source:
		var item: Dictionary = _get_dict(value)
		if not item.is_empty():
			result.append(item.duplicate(true))
	return result


func _get_dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}
