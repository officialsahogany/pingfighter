extends SceneTree

const BattleSceneSelectionStartupLifecycle := preload(
	"res://scripts/core/battle_scene_selection_startup_lifecycle.gd"
)
const GameSelectionState := preload(
	"res://scripts/core/game_selection_state.gd"
)
const TowerAscentBossRegistry := preload(
	"res://scripts/tower_ascent/tower_ascent_boss_registry.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)
const TowerAuditionBuildConfig := preload(
	"res://scripts/tower_ascent/tower_audition_build_config.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentMapGenerator := preload(
	"res://scripts/tower_ascent/tower_ascent_map_generator.gd"
)

var _failures: Array[String] = []


class FakeBattleOwner:
	extends RefCounted
	var selection_state: Object
	var current_stage := 1
	var stage1_boss_variant := "dalji"
	var stage_boss_variant := ""
	var boss_paddle_width := 100.0
	var boss_hitbox_height := 40.0
	var selected_character_id := ""
	var selected_runtime_character_id := ""
	var selected_character_type := ""
	var selected_character_name := ""
	var ai_mode := ""
	var chance_gems_count := 0
	var chance_gems_max := 3

	func _init(value: Object) -> void:
		selection_state = value

	func get_node_or_null(path: NodePath) -> Object:
		return selection_state if str(path) == "/root/GameSelectionState" else null


func _init() -> void:
	# Preserve this seven-point/gem economy fixture; ember rules have a separate seal.
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	_verify_canonical_floor_pools_and_standins()
	_verify_ported_slots_route_into_battle_selection()
	_verify_generated_boss_nodes_are_registry_driven()
	_verify_seeded_gatekeeper_identity_is_run_fixed()
	_verify_four_kings_are_locked_metadata_only()
	_verify_flag_off_preserves_legacy()
	TowerAuditionBuildConfig.debug_clear_enabled_override()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_ascent_boss_registry_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_canonical_floor_pools_and_standins() -> void:
	var registry := TowerAscentBossRegistry.new()
	var roster: Dictionary = TowerAscentBossRegistry.FLOOR_BOSS_SLOTS.duplicate(true)
	if OS.get_environment("FB6_9_INJECT_DUPLICATE_BOSS_ID") == "1":
		var duplicate_slot: Dictionary = (roster[4][0] as Dictionary).duplicate(true)
		duplicate_slot["slot_id"] = "floor_04_duplicate_identity_fixture"
		roster[4][1] = duplicate_slot
	var roster_report := registry.analyze_playable_floor_roster(roster)
	_expect(
		bool(roster_report.get("valid", false)),
		"playable floor boss roster contract invalid: %s"
		% str(roster_report.get("issues", []))
	)
	for floor_number in range(1, 9):
		var raw_slots: Array = TowerAscentBossRegistry.FLOOR_BOSS_SLOTS[floor_number]
		var slots := registry.get_floor_slots(floor_number)
		_expect(
			raw_slots.size() == TowerAscentBossRegistry.MAX_BOSS_SLOTS_PER_FLOOR,
			"floor %d must retain exactly three explicit roster positions"
			% floor_number
		)
		_expect(
			slots.size() >= 1 and slots.size() <= TowerAscentBossRegistry.MAX_BOSS_SLOTS_PER_FLOOR,
			"floor %d must select from one to three shipped bosses"
			% floor_number
		)
		for slot in slots:
			var slot_id := str(slot.get("slot_id", ""))
			var standin := registry.get_standin(slot_id)
			_expect(not slot_id.is_empty(), "every boss registry entry must own a stable slot id")
			_expect(
				registry.get_slot(slot_id) == slot,
				"every filled playable roster id must resolve through the registry"
			)
			_expect(
				int(standin.get("stage", 0)) in range(1, 9),
				"every filled playable slot must resolve to an existing Godot stage"
			)
			_expect(
				str(standin.get("boss_id", "")) == str(slot.get("boss_id", "")),
				"playable roster boss ids must not collapse through a hidden stand-in"
			)
			_expect(
				not TowerAscentTuning.TEMP_BOSS_STANDIN_BY_SLOT.has(slot_id),
				"playable roster slots must not depend on TEMP_BOSS_STANDIN_BY_SLOT"
			)
	print(
		"[TowerFloorBossRoster] filled=%s max_slots=%d valid=%s issues=%s"
		% [
			str(roster_report.get("filled_counts", {})),
			TowerAscentBossRegistry.MAX_BOSS_SLOTS_PER_FLOOR,
			str(roster_report.get("valid", false)),
			str(roster_report.get("issues", [])),
		]
	)
	var unknown_roster := TowerAscentBossRegistry.FLOOR_BOSS_SLOTS.duplicate(true)
	unknown_roster[2][1]["variant"] = "unregistered_boss"
	_expect(
		not bool(registry.analyze_playable_floor_roster(unknown_roster).get("valid", true)),
		"unknown battle variants must fail roster validation"
	)


func _verify_ported_slots_route_into_battle_selection() -> void:
	var expected_routes := {
		"floor_02_molewang": {"stage": 2, "boss_id": "molewang", "variant": "molewang"},
		"floor_02_arachne": {"stage": 2, "boss_id": "arachne", "variant": "arachne"},
		"floor_03_teddy_bear": {"stage": 3, "boss_id": "teddy_bear", "variant": "teddy_bear"},
		"floor_03_alice": {"stage": 3, "boss_id": "alice", "variant": "alice"},
	}
	var registry := TowerAscentBossRegistry.new()
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	for slot_id in expected_routes:
		var expected: Dictionary = expected_routes[slot_id]
		var slot := registry.get_slot(slot_id)
		var route := registry.get_standin(slot_id)
		_expect(str(slot.get("slot_id", "")) == slot_id, "%s must preserve its stable snapshot slot id" % slot_id)
		_expect(str(slot.get("status", "")) == TowerAscentBossRegistry.STATUS_PORTED, "%s must be marked ported" % slot_id)
		_expect(route == expected, "%s must resolve to its shipped battle variant" % slot_id)
		var selection_state: Object = GameSelectionState.new()
		selection_state.set_stage(
			int(route.get("stage", 0)),
			"dalji",
			false,
			str(route.get("variant", ""))
		)
		var owner := FakeBattleOwner.new(selection_state)
		BattleSceneSelectionStartupLifecycle.new().apply_selection_state(owner)
		_expect(owner.current_stage == int(expected.get("stage", 0)), "%s must enter the mapped battle stage with the tower flag ON" % slot_id)
		_expect(owner.stage_boss_variant == str(expected.get("variant", "")), "%s must enter the mapped boss variant with the tower flag ON" % slot_id)
		owner.selection_state = null
		selection_state.free()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()


func _verify_generated_boss_nodes_are_registry_driven() -> void:
	var generator := TowerAscentMapGenerator.new()
	var first: Dictionary = generator.generate_tower(45190)
	var second: Dictionary = generator.generate_tower(45190)
	_expect(var_to_bytes(first) == var_to_bytes(second), "boss slot assignment must remain seed deterministic")
	for phase_variant in first.phases:
		for node_variant in (phase_variant as Dictionary).nodes:
			if not (node_variant is Dictionary):
				continue
			var node := node_variant as Dictionary
			if str(node.get("kind", "")) not in ["boss", "combat", "enraged"]:
				continue
			_expect(not str(node.get("boss_slot_id", "")).is_empty(), "every generated combat node must reference a registry slot")
			if int(node.get("floor", 0)) != 11:
				_expect(not (node.get("standin", {}) as Dictionary).is_empty(), "every generated boss slot must carry its stand-in mapping")


func _verify_seeded_gatekeeper_identity_is_run_fixed() -> void:
	TowerAuditionBuildConfig.debug_set_enabled(false)
	var registry := TowerAscentBossRegistry.new()
	var generator := TowerAscentMapGenerator.new()
	var seen_by_floor := {1: {}, 2: {}, 3: {}}
	var sample_assignments: Dictionary = {}
	for map_seed in range(1, 97):
		var graph := generator.generate_tower(map_seed)
		_expect(not graph.is_empty(), "seed %d must generate a roster-backed map" % map_seed)
		if graph.is_empty():
			continue
		var gate_boss_ids: Dictionary = {}
		for floor_number in range(1, 9):
			var selected := registry.select_floor_gatekeeper_slot(floor_number, map_seed)
			var repeated := registry.select_floor_gatekeeper_slot(floor_number, map_seed)
			var gate_node := _find_gatekeeper_node(graph, floor_number)
			var slot_id := str(selected.get("slot_id", ""))
			var boss_id := str(selected.get("boss_id", ""))
			_expect(selected == repeated, "seeded floor selection must be repeatable in one run")
			_expect(not gate_node.is_empty(), "seed %d floor %d must expose one gate node" % [map_seed, floor_number])
			_expect(
				str(gate_node.get("boss_slot_id", "")) == slot_id,
				"seed %d floor %d map gate must use the authoritative selected slot"
				% [map_seed, floor_number]
			)
			_expect(
				str(gate_node.get("label", "")) == str(selected.get("display_name", "")),
				"seed %d floor %d gate label must match the selected boss"
				% [map_seed, floor_number]
			)
			var encounter := registry.resolve_battle_encounter_for_node(gate_node)
			_expect(
				str(encounter.get("boss_slot_id", "")) == slot_id
				and str(encounter.get("boss_id", "")) == boss_id,
				"seed %d floor %d battle encounter must match its visible gate"
				% [map_seed, floor_number]
			)
			_expect(
				registry.resolve_boss_icon_id_for_node(gate_node)
				== registry.resolve_boss_icon_id_for_route(encounter),
				"seed %d floor %d gate icon must match its battle encounter"
				% [map_seed, floor_number]
			)
			_expect(
				not gate_boss_ids.has(boss_id),
				"seed %d playable floor gates must expose different boss ids"
				% map_seed
			)
			gate_boss_ids[boss_id] = true
			if floor_number <= 3:
				var seen_floor: Dictionary = seen_by_floor[floor_number]
				seen_floor[slot_id] = true
			if map_seed == 1:
				sample_assignments[floor_number] = slot_id
	for floor_number in range(1, 4):
		_expect(
			(seen_by_floor[floor_number] as Dictionary).size() == 3,
			"seed sweep must select all three shipped bosses on floor %d"
			% floor_number
		)
	print(
		"[TowerFloorBossRoster] seed=1 gate_assignments=%s map_equals_battle=true"
		% str(sample_assignments)
	)
	TowerAuditionBuildConfig.debug_clear_enabled_override()


func _find_gatekeeper_node(graph: Dictionary, floor_number: int) -> Dictionary:
	for phase_variant in graph.get("phases", []):
		if not (phase_variant is Dictionary):
			continue
		for node_variant in (phase_variant as Dictionary).get("nodes", []):
			if not (node_variant is Dictionary):
				continue
			var node := node_variant as Dictionary
			if (
				int(node.get("segment_floor", node.get("floor", 0))) == floor_number
				and bool(node.get("gatekeeper", false))
				and str(node.get("kind", "")) in ["boss", "combat", "enraged"]
			):
				return node
	return {}


func _verify_four_kings_are_locked_metadata_only() -> void:
	var graph: Dictionary = TowerAscentMapGenerator.new().generate_tower(72)
	var floor_11_node: Dictionary = {}
	for node_variant in graph.phases[1].nodes:
		if node_variant is Dictionary and int((node_variant as Dictionary).get("floor", 0)) == 11 and str((node_variant as Dictionary).get("kind", "")) == "boss":
			floor_11_node = node_variant as Dictionary
			break
	_expect(floor_11_node.get("boss_sequence_slot_ids", []).size() == 4, "11th floor must register four sequential boss slots")
	_expect(floor_11_node.get("standin_sequence", []).size() == 4, "four-kings slots must each carry an existing stand-in")
	_expect(bool(floor_11_node.get("encounter_locked", false)), "11th-floor encounter execution must remain locked until its internal boundary contract exists")
	var source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
	_expect(source.find("func update") < 0 and source.find("func advance") < 0, "boss registry must not implement a hidden four-fight runtime")


func _verify_flag_off_preserves_legacy() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(false)
	_expect(not TowerAscentFlowOwner.new().begin_vertical_slice(null, Callable(), {"run_id": "boss-registry-off"}), "flag OFF must not consume boss registry data")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
