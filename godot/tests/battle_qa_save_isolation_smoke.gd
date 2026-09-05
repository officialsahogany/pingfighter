extends SceneTree

# expect-zero-object-leaks
const Isolation := preload("res://tests/support/battle_qa_save_isolation.gd")
const Registry := preload("res://scripts/resources/gameplay_module_registry.gd")
const TowerFixture := preload("res://tests/support/tower_ascent_vertical_slice_fixture.gd")
const UpdateCallbacks := preload("res://scripts/core/battle_scene_update_callbacks.gd")

var failures: Array[String] = []


class BattleOwner:
	extends Node
	var gameplay_modules := Registry.new()
	var values: Dictionary = {}

	func _set(key: StringName, value: Variant) -> bool:
		values[key] = value
		return true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var before := Isolation.canonical_hashes()
	var owner := BattleOwner.new()
	var startup: Object = owner.gameplay_modules.get_instance("battle_scene_startup_controller")
	var lingpet: Object = owner.gameplay_modules.get_instance("lingpet_save_store")
	_expect(startup.selection_startup_lifecycle._default_plaza_save_path(owner) == Isolation.PlazaSaveStore.SAVE_PATH, "uninjected Node plaza default must remain canonical")
	_expect(lingpet.save_path == Isolation.LingpetSaveStore.SAVE_PATH, "uninjected lingpet default must remain canonical")
	var unit_owner := RefCounted.new()
	_expect(startup.selection_startup_lifecycle._default_plaza_save_path(unit_owner) == "", "RefCounted selection tests must retain their no-write default")
	print("save isolation: uninjected Node=PlazaSaveStore.SAVE_PATH lingpet=LingpetSaveStore.SAVE_PATH RefCounted=empty")
	var paths := Isolation.install(owner, "seam_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_expect(not paths.is_empty(), "both save paths must be injected")
	var plaza := Isolation.PlazaSaveStore.new()
	plaza.set_save_path(paths.plaza)
	plaza.add_plaza_gold(321)
	_expect(FileAccess.file_exists(paths.plaza), "plaza fixture must be written to isolated path")
	_expect(lingpet.save_snapshot({"state": "qa_archive"}), "lingpet ConfigFile must write an isolated snapshot")
	_expect(FileAccess.file_exists(paths.lingpet), "lingpet isolated file must exist")
	TowerFixture.begin_legacy_campaign()
	root.get_node("GameSelectionState").set_stage(1)
	root.add_child(owner)
	startup._apply_selection_state(owner)
	plaza.load()
	_expect(plaza.get_plaza_gold() == 0, "real selection startup must reset isolated plaza gold")
	_expect(lingpet.load_snapshot().get("state") == "qa_archive", "injected lingpet store must read the file it wrote")
	var runtime: Object = owner.gameplay_modules.get_instance("lingpet_egg_runtime")
	runtime.set("_state", "egg")
	UpdateCallbacks.new()._save_lingpet_runtime(owner, owner.gameplay_modules)
	_expect(lingpet.last_save_summary == "cleared_run_state", "production callback must invoke save_runtime on the injected store")
	_expect(not FileAccess.file_exists(paths.lingpet), "volatile lingpet save must clear only its isolated file")
	TowerFixture.end_feature_flag_scope()
	print("save isolation: actual selection reset/read/write/clear paths=%s" % paths)
	owner.gameplay_modules.clear_all()
	owner.free()
	var after := Isolation.canonical_hashes()
	_expect(before == after, "canonical plaza and lingpet SHA256 must remain unchanged")
	print("save isolation SHA256: before=%s after=%s unchanged=%s" % [before, after, before == after])
	if failures.is_empty():
		print("battle_qa_save_isolation_smoke: ok")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
