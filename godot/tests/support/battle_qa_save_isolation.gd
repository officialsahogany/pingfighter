extends RefCounted

# QA-only composition of existing production injection points. Install before
# main.tscn enters the tree: _ready applies selection and may reset plaza gold.
# No production script imports this helper or changes either canonical default.
const SelectionLifecycle := preload("res://scripts/core/battle_scene_selection_startup_lifecycle.gd")
const PlazaSaveStore := preload("res://scripts/plaza/plaza_save_store.gd")
const LingpetSaveStore := preload("res://scripts/lingpet/lingpet_save_store.gd")


class IsolatedSelectionLifecycle:
	extends "res://scripts/core/battle_scene_selection_startup_lifecycle.gd"

	var qa_plaza_path := ""

	func _default_plaza_save_path(_owner: Object) -> String:
		return qa_plaza_path


static func install(owner: Node, run_id: String) -> Dictionary:
	if owner == null or owner.is_inside_tree():
		push_error("QA save isolation must be installed before scene entry")
		return {}
	if run_id.is_empty() or not run_id.is_valid_filename() or run_id in [".", ".."]:
		push_error("QA save isolation requires one safe run directory name")
		return {}
	var registry: Object = owner.get("gameplay_modules")
	var startup: Object = registry.get_instance("battle_scene_startup_controller")
	var lingpet_store: Object = registry.get_instance("lingpet_save_store")
	var directory := "user://qa_isolated/%s" % run_id
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory)) != OK:
		push_error("QA save directory creation failed")
		return {}
	var paths := {
		"plaza": directory.path_join("plaza_save.cfg"),
		"lingpet": directory.path_join("lingpet_save.cfg"),
	}
	var lifecycle := IsolatedSelectionLifecycle.new()
	lifecycle.qa_plaza_path = paths.plaza
	startup.selection_startup_lifecycle = lifecycle
	lingpet_store.set_save_path(paths.lingpet)
	return paths


static func canonical_hashes() -> Dictionary:
	return {
		PlazaSaveStore.SAVE_PATH: _hash_or_missing(PlazaSaveStore.SAVE_PATH),
		LingpetSaveStore.SAVE_PATH: _hash_or_missing(LingpetSaveStore.SAVE_PATH),
	}


static func _hash_or_missing(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "MISSING"
