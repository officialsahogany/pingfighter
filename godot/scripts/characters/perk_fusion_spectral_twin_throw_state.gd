extends RefCounted

const ActiveItemThrowPolicy := preload("res://scripts/items/active_item_throw_policy.gd")

const BYPRODUCT_ID := "spectral_twin_throw"
const TRIGGER_CHANCE := 0.30
const CLONE_TARGET_OFFSET_X := 90.0
const TARGET_MARGIN_X := 30.0
const FIXED_TARGET_ITEM_NAMES := {
	"dynamite": true,
	"banana": true,
	"soap": true,
}
const CLONE_MARKER_KEY := "spectral_twin_throw_clone"
const FORCED_ROLL_KEY := "spectral_twin_throw_roll_unit"


static func can_attempt(pending_throw: Dictionary) -> bool:
	if bool(pending_throw.get(CLONE_MARKER_KEY, false)):
		return false
	return ActiveItemThrowPolicy.is_throw_windup_item(
		str(pending_throw.get("item_name", ""))
	)


static func build_clone_pending_throw(
	pending_throw: Dictionary,
	roll_unit: float,
	field_width: float = 760.0
) -> Dictionary:
	if not can_attempt(pending_throw):
		return {}
	if clampf(roll_unit, 0.0, 1.0) >= TRIGGER_CHANCE:
		return {}

	var clone: Dictionary = pending_throw.duplicate(true)
	clone[CLONE_MARKER_KEY] = true
	clone["recover_on_return"] = false
	clone.erase(FORCED_ROLL_KEY)
	clone[ActiveItemThrowPolicy.CLONE_RNG_KEY] = ActiveItemThrowPolicy.make_clone_rng(roll_unit, pending_throw)
	var item_name := str(clone.get("item_name", ""))
	if bool(FIXED_TARGET_ITEM_NAMES.get(item_name, false)):
		clone["target_position"] = _separate_fixed_target(
			_get_vector2(clone, "target_position", Vector2(field_width * 0.5, 0.0)),
			field_width
		)
	return clone


static func _separate_fixed_target(target: Vector2, field_width: float) -> Vector2:
	var midpoint := field_width * 0.5
	var direction := 1.0 if target.x <= midpoint else -1.0
	var max_x := maxf(TARGET_MARGIN_X, field_width - TARGET_MARGIN_X)
	return Vector2(
		clampf(target.x + CLONE_TARGET_OFFSET_X * direction, TARGET_MARGIN_X, max_x),
		target.y
	)


static func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback
