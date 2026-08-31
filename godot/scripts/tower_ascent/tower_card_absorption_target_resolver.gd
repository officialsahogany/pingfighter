extends RefCounted

const RuntimePerkActiveUnlockFlight := preload(
	"res://scripts/characters/runtime_perk_active_unlock_flight.gd"
)

const DESTINATION_CHOSIK_SLOT := "chosik_slot"
const DESTINATION_MUGONG_SLOT := "mugong_slot"
const DESTINATION_BOTTOM_CENTER := "bottom_center"
const BOTTOM_CENTER_HEIGHT_RATIO := 0.91

var _chosik_target_resolver: Object = RuntimePerkActiveUnlockFlight.new()


func resolve_target(
	choice: Dictionary,
	owner: Object,
	registry: Object,
	view_size: Vector2,
	ledger_interaction_model: Dictionary = {}
) -> Dictionary:
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return {}
	if is_chosik_choice(choice):
		if _chosik_target_resolver == null or not _chosik_target_resolver.has_method("resolve_target"):
			return {}
		var target_value: Variant = _chosik_target_resolver.call(
			"resolve_target",
			choice,
			owner,
			registry,
			view_size
		)
		if not (target_value is Dictionary):
			return {}
		var target := (target_value as Dictionary).duplicate(true)
		if not (target.get("target_pos", null) is Vector2) or (target.get("target_pos", Vector2.ZERO) as Vector2) == Vector2.ZERO:
			return {}
		target["destination_kind"] = DESTINATION_CHOSIK_SLOT
		return target
	if is_reward_mugong_acquisition(choice):
		var mugong_target := _resolve_reward_mugong_target(
			choice,
			ledger_interaction_model
		)
		if not mugong_target.is_empty():
			return mugong_target
	return {
		"destination_kind": DESTINATION_BOTTOM_CENTER,
		"target_pos": Vector2(view_size.x * 0.5, view_size.y * BOTTOM_CENTER_HEIGHT_RATIO),
		"slot_index": -1,
	}


static func is_reward_mugong_acquisition(choice: Dictionary) -> bool:
	if not bool(choice.get("reward_pick_mugong_acquisition", false)):
		return false
	return str(choice.get("reward_pick_kind", "")).strip_edges().to_lower() in [
		"mugong",
		"supreme",
	]


func _resolve_reward_mugong_target(
	choice: Dictionary,
	ledger_interaction_model: Dictionary
) -> Dictionary:
	var choice_id := str(choice.get("id", "")).strip_edges()
	if choice_id.is_empty():
		return {}
	var cells_value: Variant = ledger_interaction_model.get("cells", [])
	if not (cells_value is Array):
		return {}
	var resolved_cell: Dictionary = {}
	for cell_value: Variant in cells_value as Array:
		if not (cell_value is Dictionary):
			continue
		var cell := cell_value as Dictionary
		if (
			bool(cell.get("is_empty", false))
			or str(cell.get("canonical_id", "")) != choice_id
		):
			continue
		var cell_rect_value: Variant = cell.get("rect", Rect2())
		if not (cell_rect_value is Rect2) or not (cell_rect_value as Rect2).has_area():
			continue
		if (
			resolved_cell.is_empty()
			or int(cell.get("slot_cell_index", 0))
			< int(resolved_cell.get("slot_cell_index", 0))
		):
			resolved_cell = cell
	if resolved_cell.is_empty():
		return {}
	var target_rect := resolved_cell.get("rect", Rect2()) as Rect2
	return {
		"destination_kind": DESTINATION_MUGONG_SLOT,
		"target_pos": target_rect.get_center(),
		"slot_index": int(resolved_cell.get("index", -1)),
		"target_cell_index": int(resolved_cell.get("index", -1)),
		"slot_cell_index": int(resolved_cell.get("slot_cell_index", 0)),
		"target_key": str(resolved_cell.get("target_key", "")),
		"target_rect": target_rect,
		"choice_id": choice_id,
	}


static func is_chosik_choice(choice: Dictionary) -> bool:
	var start_kind := str(choice.get("start_card_kind", "")).strip_edges().to_lower()
	if start_kind != "":
		return start_kind == "chosik"
	var reward_kind := str(choice.get("reward_pick_kind", "")).strip_edges().to_lower()
	if reward_kind != "":
		return reward_kind in ["chosik", "vision"]
	return (
		bool(choice.get("is_skill_manual", false))
		or str(choice.get("unlocks_skill", "")).strip_edges() != ""
	)
