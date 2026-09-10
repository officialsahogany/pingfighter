extends RefCounted

# M3 observation at the existing production update ingress. Scalars only;
# snapshot/JSON work is confined to the existing two-second logger flush.
static var enabled := false
static var expected_pet_id := ""
static var update_calls := 0
static var summoned_calls := 0
static var visible_calls := 0
static var wrong_pet_calls := 0
static var last_active_pet_id := ""


static func arm(pet_id: String) -> void:
	enabled = true
	expected_pet_id = pet_id
	update_calls = 0
	summoned_calls = 0
	visible_calls = 0
	wrong_pet_calls = 0
	last_active_pet_id = ""


static func observe(pet_id: String, summoned: bool, visible: bool) -> void:
	if not enabled:
		return
	update_calls += 1
	last_active_pet_id = pet_id if summoned else ""
	if summoned:
		summoned_calls += 1
		if visible:
			visible_calls += 1
		if pet_id != expected_pet_id:
			wrong_pet_calls += 1


static func snapshot() -> Dictionary:
	return {"enabled": enabled, "active_pet_id": last_active_pet_id,
		"expected_pet_id": expected_pet_id, "update_calls": update_calls,
		"summoned_calls": summoned_calls, "visible_calls": visible_calls,
		"wrong_pet_calls": wrong_pet_calls}
