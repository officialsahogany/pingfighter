extends RefCounted

# Shared menu/boot loadout projection and unlock-time request owner. Texture
# identity stays in BattleSkillCutinPaths; this module never synchronously loads.
const Paths := preload("res://scripts/resources/battle_skill_cutin_paths.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Smasher := preload("res://scripts/characters/smasher_skill_config.gd")
const Viper := preload("res://scripts/characters/viper_skill_config.gd")
const Equipped := preload("res://scripts/tower_ascent/tower_ascent_equipped_skill_snapshot.gd")
const REQUEST_MAX_MSEC := 30000
const REQUEST_MAX_POLLS := 4000

static var _pending: Array[String] = []
static var _failed: Dictionary = {}
static var _entry_projection_ref: WeakRef
static var _entry_projection_character := ""
static var _entry_projection_skills: Array = []


static func default_equipped(character: String) -> Array:
	match character.strip_edges().to_lower():
		"smasher": return Smasher.EQUIPPED_SKILLS.duplicate()
		"viper": return Viper.EQUIPPED_SKILLS.duplicate()
	return []


static func entry_selection() -> Object:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("GameSelectionState") if tree != null else null


static func entry_equipped(character: String, selection: Object = null) -> Array:
	var normalized := character.strip_edges().to_lower()
	if selection == null:
		selection = entry_selection()
	var entry: Object = selection.get("tower_resume_entry") if selection != null else null
	if entry != null and entry.has_method("get_snapshot"):
		if _entry_projection_ref != null and _entry_projection_ref.get_ref() == entry and _entry_projection_character == normalized:
			return _entry_projection_skills.duplicate()
		var projected := default_equipped(normalized)
		var snapshot: Dictionary = entry.get_snapshot()
		var build_state: Dictionary = snapshot.get("build_state", {})
		var equipped: Dictionary = build_state.get(Equipped.KEY, {})
		# Combat checkpoints can be newer than the map-boundary build image.
		var combat: Dictionary = snapshot.get("combat_checkpoint", {})
		var combat_owners: Dictionary = combat.get("owners", {})
		if str(combat_owners.get("character", "")) == normalized:
			equipped = combat_owners
		if str(equipped.get("character", "")) == normalized:
			var state: Dictionary = equipped.get("state", {})
			var config: Dictionary = state.get(normalized + "_skill_config", {})
			var skills: Variant = config.get("equipped_skills")
			if skills is Array:
				projected = skills.duplicate()
		# The installed entry's inspected payload is immutable. Retain only the
		# small projection; never duplicate its full saved graph every menu frame.
		_entry_projection_ref = weakref(entry)
		_entry_projection_character = normalized
		_entry_projection_skills = projected
		return projected.duplicate()
	_entry_projection_ref = null
	return default_equipped(normalized)


static func loading_equipped(character: String, module_getter: Callable) -> Array:
	var selection := entry_selection()
	var entry: Object = selection.get("tower_resume_entry") if selection != null else null
	# Step 17 precedes bootstrap/restore. Read the inspected save, without
	# installing it early or replaying unlock side effects.
	if entry != null and str(entry.get("state")) in ["installed", "preparing"]:
		return entry_equipped(character, selection)
	if module_getter.is_valid() and character in ["smasher", "viper"]:
		var config: Object = module_getter.call(character + "_skill_config")
		if config != null:
			var skills: Variant = config.get("equipped_skills")
			if skills is Array:
				return skills.duplicate()
	return default_equipped(character)


static func loadout_key(character: String, skills: Array) -> String:
	var ids: Array[String] = []
	for value in skills:
		var id := str(value)
		if not ids.has(id): ids.append(id)
	ids.sort()
	return character + ":" + ",".join(ids)


static func request_skill(skill: String) -> void:
	request_paths(Paths.get_skill_sheet_paths(skill))


static func request_paths(paths: Array) -> void:
	if paths.is_empty(): return
	for value in paths:
		var path := str(value)
		if path.is_empty() or Loader.get_cached_texture(path) != null or _pending.has(path):
			continue
		_pending.append(path)
		_failed.erase(path)
	# The loader owns admission count/storage bounds and foreign-slot handling.
	# All identities are queued now; capacity waiters retry on later frames.
	Loader.request_texture_group_threaded(_pending)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not _pending.is_empty() and not tree.process_frame.is_connected(_pump_pending):
		tree.process_frame.connect(_pump_pending)


static func _pump_pending() -> void:
	if not _pending.is_empty():
		var path := _pending[0]
		var result := Loader.prewarm_texture_threaded_step(
			path, "Skill cut-in missing: %s", "Skill cut-in failed: %s",
			REQUEST_MAX_MSEC, REQUEST_MAX_POLLS, false, true, false
		)
		var foreign_wait := str(result.get("phase", "")) == "foreign_slot_wait"
		if bool(result.get("done", false)) and not foreign_wait:
			if result.get("texture") == null:
				_failed[path] = true
			_pending.pop_front()
		Loader.request_texture_group_threaded(_pending)
	if _pending.is_empty():
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.process_frame.is_connected(_pump_pending):
			tree.process_frame.disconnect(_pump_pending)


static func get_request_snapshot() -> Dictionary:
	return {"pending": _pending.duplicate(), "failed": _failed.keys()}
