extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
var _failures: Array[String] = []

func _init() -> void:
	var registry := Fixture.Registry.new()
	var owner := Fixture.SelectionOwner.new()
	var selection := Fixture.SelectionState.new()
	owner.selection_state = selection
	var lifecycle := preload("res://scripts/core/battle_scene_selection_startup_lifecycle.gd").new()
	for stage in [1, 2]:
		var expected := Policy.STAGE1_PLAYFIELD_WIDTH if stage == 1 else 760.0
		selection.selection = {"stage_id": stage, "runtime_character_id": "smasher", "tower_map_seed": 1234}
		lifecycle.apply_selection_state(owner)
		_expect(owner.get("playfield_width") == expected, "selection entry %d" % stage)
		_expect(preload("res://scripts/core/battle_scene_config.gd").new().build_startup_context(owner).width == expected, "startup after selection")
		for method in ["_begin_stage_transition_loading", "_apply_demo_stage_transition", "_run_stage_transition_loading_work_step"]:
			owner.set("playfield_width", -1.0)
			var driver := preload("res://scripts/core/battle_scene_match_event_driver.gd").new()
			driver.call(method, owner, registry, stage)
			_expect(owner.get("playfield_width") == expected, method + " stage %d" % stage)
		var driver := preload("res://scripts/core/battle_scene_match_event_driver.gd").new()
		for variant in (["dalji", "gaksi", "podo"] if stage == 1 else ["molewang"]):
			owner.set("playfield_width", -1.0)
			driver.apply_tower_encounter_identity(owner, {"stage": stage, "variant": variant})
			_expect(owner.get("playfield_width") == expected, "encounter " + variant)
	var encounter: Dictionary = preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd").resolve("sanjeok")
	var driver := preload("res://scripts/core/battle_scene_match_event_driver.gd").new()
	driver.apply_tower_encounter_identity(owner, encounter)
	_expect(owner.get("playfield_width") == Policy.STAGE1_PLAYFIELD_WIDTH and owner.get("stage1_boss_variant") == "podo" and encounter.encounter_id == "sanjeok", "sanjeok encounter")
	owner.selection_state = null
	selection.free()
	if _failures.is_empty():
		print("stage1_playfield_width_stage_entry_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
