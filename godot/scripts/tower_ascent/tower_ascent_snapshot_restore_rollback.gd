extends RefCounted

# Compensation for live runtime installation, not a staged snapshot validator.
# Flow owns modal/audio/FX teardown; these snapshots own the external run build.
const CharacterContext := preload("res://scripts/characters/runtime_perk_character_context.gd")
const UnlockSwapFlow := preload("res://scripts/characters/runtime_perk_unlock_swap_flow.gd")
const EquippedSkillSnapshot := preload("res://scripts/tower_ascent/tower_ascent_equipped_skill_snapshot.gd")

var _perk: Dictionary = {}
var _pet: Dictionary = {}
var _items: Dictionary = {}
var _skills: Dictionary = {}
var _projection: Dictionary = {}
var _owner_values: Dictionary = {}
var _character_type := ""
var _skill_config: Object
var _prayer_count := -1
var _equipped: Dictionary = {}

func capture(owner: Object, registry: Object, incoming: Dictionary) -> bool:
	var context := CharacterContext.new()
	_character_type = context.get_owner_character_type(owner)
	_skill_config = _instance(registry, context.get_skill_config_key(_character_type))
	var perks := _instance(registry, "runtime_perk_state")
	var pet := _instance(registry, "lingpet_egg_runtime")
	var items := _instance(registry, "active_item_runtime")
	_perk = _snapshot(perks, "build_unlock_save_snapshot")
	_pet = _snapshot(pet, "build_tower_spring_replace_rollback_snapshot")
	if _pet.is_empty():
		var saved_pet := _snapshot(pet, "build_save_snapshot")
		if not saved_pet.is_empty(): _pet = {"save_snapshot": saved_pet, "save_only": true}
	if items != null and items.has_method("build_tower_inventory_snapshot"):
		_items = _dictionary(items.call("build_tower_inventory_snapshot", owner, registry))
	if _skill_config != null:
		for method in ["build_save_snapshot", "get_save_snapshot"]:
			var saved := _snapshot(_skill_config, method)
			if not saved.is_empty() and _skill_config.has_method("apply_save_snapshot"):
				_skills = {"save_snapshot": saved}
				break
		if _skills.is_empty():
			_skills = {"equipped_skills": _equipped_skills()}
	if perks != null and perks.has_method("get_tower_spring_prayer_count"):
		_prayer_count = int(perks.call("get_tower_spring_prayer_count"))
	if owner != null and owner.has_method("set_tower_ascent_guardian_projection"):
		_projection["sealed"] = owner.get("tower_ascent_sealed_guardians").duplicate(true)
		_projection["soul"] = owner.get("tower_ascent_soul_summoning_owned")
	if owner != null and owner.has_method("set_tower_ascent_prayer_projection"):
		_projection["prayer"] = owner.get("tower_ascent_prayer_count")
		_projection["locked"] = owner.get("tower_ascent_prayer_locked")
	# A recorded-event defeat can sync these before its settlement call fails.
	if owner != null:
		for key in ["chance_gems_count", "chance_gems_max"]:
			var value: Variant = owner.get(key)
			if value != null: _owner_values[key] = value
	# Do not install a runtime payload when its port cannot preserve the old build.
	var build := _dictionary(incoming.get("build_state", {}))
	if build.has(EquippedSkillSnapshot.KEY):
		# Include the controller and multipliers in compensation, too. This also
		# avoids the legacy commando unlock replay on a rejected/cancelled resume.
		for path: String in EquippedSkillSnapshot.schema(_character_type):
			_instance(registry, path)
		_equipped = EquippedSkillSnapshot.capture(owner, registry)
		if _equipped.is_empty(): return false
	var guardian := _dictionary(incoming.get("guardian_state", {}))
	var needs_perk := not _dictionary(incoming.get("fallen_monk_runtime_snapshot", {})).is_empty() or not _dictionary(build.get("runtime_perk_snapshot", {})).is_empty() or bool(guardian.get("soul_summoning_owned", false))
	var needs_pet := not _dictionary(guardian.get("runtime_snapshot", {})).is_empty()
	var needs_items := not _dictionary(build.get("active_item_inventory_snapshot", {})).is_empty()
	return (not needs_perk or not _perk.is_empty()) and (not needs_pet or not _pet.is_empty()) and (not needs_items or not _items.is_empty())

func restore(owner: Object, registry: Object) -> bool:
	var ok := true
	var perks := _instance(registry, "runtime_perk_state")
	if not _perk.is_empty() and perks != null and perks.has_method("cancel_pending_unlock_swap"):
		perks.call("cancel_pending_unlock_swap", owner)
	if _equipped.is_empty() and not _skills.is_empty():
		ok = _restore_skills() and ok
	if not _perk.is_empty():
		ok = _apply(perks, "apply_unlock_save_snapshot", _perk, owner, registry, "restored") and ok
		if perks != null and perks.has_method("_sync_owner") and owner != null:
			perks.call("_sync_owner", owner)
	if _equipped.is_empty() and _skill_config != null:
		UnlockSwapFlow.new().sync_commando_weapon_controller("", _skill_config, registry, _character_type, Callable(self, "_instance"))
	if not _pet.is_empty():
		var pet := _instance(registry, "lingpet_egg_runtime")
		if bool(_pet.get("save_only", false)):
			ok = _apply(pet, "apply_save_snapshot", _pet.save_snapshot, owner, registry, "restored") and ok
		elif pet != null and pet.has_method("restore_tower_spring_replace_rollback_snapshot"):
			ok = bool(pet.call("restore_tower_spring_replace_rollback_snapshot", _pet, owner, registry)) and ok
		else:
			ok = false
	if not _items.is_empty():
		ok = _apply(_instance(registry, "active_item_runtime"), "restore_tower_inventory_snapshot", _items, owner, registry, "restored") and ok
	if _prayer_count >= 0 and perks != null and perks.has_method("set_tower_spring_prayer_count"):
		perks.call("set_tower_spring_prayer_count", _prayer_count, owner, registry)
	if _projection.has("sealed"):
		owner.call("set_tower_ascent_guardian_projection", _projection.sealed, _projection.soul)
	if _projection.has("prayer"):
		owner.call("set_tower_ascent_prayer_projection", _projection.prayer, _projection.locked)
	for key in _owner_values:
		owner.set(key, _owner_values[key])
	if not _equipped.is_empty():
		ok = EquippedSkillSnapshot.restore(_equipped, owner, registry) and ok
	return ok

func _restore_skills() -> bool:
	if _skill_config == null: return false
	if _skills.has("save_snapshot"):
		var result: Variant = _skill_config.call("apply_save_snapshot", _skills.save_snapshot)
		return not (result is Dictionary) or bool(result.get("restored", false))
	var original: Array = _skills.get("equipped_skills", [])
	# Preserve order where the existing monk owner also supports this property.
	for property in _skill_config.get_property_list():
		if str(property.name) == "equipped_skills":
			var typed: Array[String] = []
			typed.assign(original)
			_skill_config.set("equipped_skills", typed)
			return _equipped_skills() == original
	for skill in _equipped_skills():
		if not original.has(skill):
			if not _skill_config.has_method("unequip_skill") or not bool(_skill_config.call("unequip_skill", str(skill))): return false
	for skill in original:
		if not _equipped_skills().has(skill):
			if not _skill_config.has_method("unlock_and_equip_skill") or not bool(_skill_config.call("unlock_and_equip_skill", str(skill))): return false
	return _equipped_skills() == original

func _equipped_skills() -> Array:
	var snapshot := _snapshot(_skill_config, "get_snapshot")
	if snapshot.get("equipped_skills") is Array: return snapshot.equipped_skills.duplicate()
	if _skill_config != null and _skill_config.has_method("get_equipped_skills"):
		var value: Variant = _skill_config.call("get_equipped_skills")
		if value is Array: return value.duplicate()
	return []

func _apply(runtime: Object, method: String, snapshot: Dictionary, owner: Object, registry: Object, result_key: String) -> bool:
	if runtime == null or not runtime.has_method(method): return false
	var result: Variant = runtime.call(method, snapshot, owner, registry)
	return result is Dictionary and bool(result.get(result_key, false))

func _snapshot(runtime: Object, method: String) -> Dictionary:
	return _dictionary(runtime.call(method)) if runtime != null and runtime.has_method(method) else {}

func _dictionary(value: Variant) -> Dictionary:
	return value.duplicate(true) if value is Dictionary else {}

func _instance(registry: Object, key: String) -> Object:
	if registry == null: return null
	for method in ["get_instance", "get_cached_instance"]:
		if registry.has_method(method):
			var value: Variant = registry.call(method, key)
			if value is Object: return value
	return null
