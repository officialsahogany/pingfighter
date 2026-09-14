extends RefCounted

# Map-boundary projection of S5's existing owner manifest. No unlock side
# effects, slot recalculation, cooldown clocks, or foreign combat owners.
const Owners := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")
const Context := preload("res://scripts/characters/runtime_perk_character_context.gd")
const KEY := "equipped_skill_snapshot"


static func schema(character: String) -> Dictionary:
	var result := {}
	# The character slice is stage independent. Stage 1 selects an existing S5
	# schema even at a map boundary where there is no current combat stage.
	var manifest := Owners.schema(1, character)
	for path: String in manifest:
		if path.ends_with("_skill_config") or path == "commando_weapon_controller":
			result[path] = manifest[path]
	return result


static func capture(owner: Object, registry: Object) -> Dictionary:
	if owner == null or registry == null or not registry.has_method("get_cached_instance"):
		return {}
	var character := Context.new().get_owner_character_type(owner)
	var fields := schema(character)
	var state := {}
	for path: String in fields:
		var target: Object = registry.get_cached_instance(path)
		if target == null: return {}
		var saved := {}
		for field: String in str(fields[path]).split(" "):
			var value: Variant = target.get(field)
			if value == null: return {}
			saved[field] = Owners._copy_data(value)
		state[path] = saved
	return {"character": character, "state": state}


static func validate(data: Variant, owner: Object, registry: Object) -> bool:
	if not data is Dictionary or data.size() != 2 or owner == null or registry == null:
		return false
	var character := Context.new().get_owner_character_type(owner)
	if data.get("character") != character or not data.get("state") is Dictionary:
		return false
	var fields := schema(character)
	if fields.is_empty() or data.state.size() != fields.size(): return false
	for path: String in fields:
		var target: Object = registry.get_instance(path)
		var saved: Variant = data.state.get(path)
		var names := str(fields[path]).split(" ")
		if target == null or not saved is Dictionary or saved.size() != names.size(): return false
		for field: String in names:
			if not saved.has(field) or not _compatible(target.get(field), saved[field], field): return false
	return true


static func restore(data: Variant, owner: Object, registry: Object) -> bool:
	# Validate the entire slice before writing the first property.
	if not validate(data, owner, registry): return false
	for path: String in data.state:
		var target: Object = registry.get_cached_instance(path)
		for field: String in data.state[path]:
			var current: Variant = target.get(field)
			var saved: Variant = Owners._restore_data(data.state[path][field])
			if current is Array: current.assign(saved)
			elif current is Dictionary:
				current.clear()
				current.merge(saved)
			else: target.set(field, saved)
	return true


static func _compatible(current: Variant, saved: Variant, field: String) -> bool:
	if typeof(current) != typeof(saved): return false
	if saved is float: return is_finite(saved)
	if saved is Array:
		if field in ["equipped_skills", "equipped_permanent"]:
			var seen := {}
			for entry: Variant in saved:
				if not entry is String or entry.is_empty() or seen.has(entry): return false
				seen[entry] = true
		if current.is_typed():
			for entry: Variant in saved:
				if typeof(entry) != current.get_typed_builtin(): return false
		return Owners._valid_data_tags(saved)
	if saved is Dictionary: return Owners._valid_data_tags(saved)
	return typeof(saved) in [TYPE_INT, TYPE_BOOL, TYPE_STRING]
