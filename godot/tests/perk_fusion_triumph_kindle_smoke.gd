extends SceneTree

const Policy := preload("res://scripts/characters/perk_fusion_triumph_kindle_policy.gd")
const Fixture := preload("res://tests/perk_fusion_triumph_kindle_fixture.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Catalog := preload("res://scripts/characters/perk_fusion_byproduct_catalog.gd")
const Copy := preload("res://scripts/characters/perk_fusion_localization.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const EmberCopy := preload("res://scripts/tower_ascent/ember_localization.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const CheckpointOwners := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")
const RunProjection := preload("res://scripts/hud/ember_run_hud_projection.gd")
const IconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const SaveStore := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")

var failures: Array[String] = []
var checks := 0
var success_id := ""
var failure_id := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var previous_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	Flags.debug_set_vertical_slice_enabled(true)
	_verify_policy()
	_verify_owner(true)
	_verify_owner(false)
	_verify_full()
	_verify_stable_save()
	_verify_reverse()
	_verify_catalog_and_icon()
	_verify_snapshot_manifest()
	Language.set_test_locale_override("")
	Flags.debug_clear_vertical_slice_override()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous_flag)
	Presentation.clear()
	for failure in failures:
		push_error(failure)
	print("perk_fusion_triumph_kindle_smoke: PASS=%d FAIL=%d TOTAL=%d" % [checks - failures.size(), failures.size(), checks])
	if failures.is_empty():
		print("perk_fusion_triumph_kindle_smoke: ok")
	quit(0 if failures.is_empty() else 1)


func _verify_policy() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91024
	var rng_before := rng.state
	seed(91832)
	var expected_global := randi()
	seed(91832)
	var successes := 0
	var deterministic := true
	for index in range(1000):
		var source_id := "tk1:%d" % index
		var resolution_id := source_id + ":triumph_kindle"
		var receipt := Policy.resolve(true, 731, resolution_id)
		deterministic = deterministic and receipt == Policy.resolve(true, 731, resolution_id)
		successes += 1 if bool(receipt.succeeded) else 0
		# Fixed 50% acceptance oracle: 0/100 mutation cannot choose new passing IDs.
		if int(receipt.roll_bucket) < 500000 and success_id.is_empty():
			success_id = source_id
		if int(receipt.roll_bucket) >= 500000 and failure_id.is_empty():
			failure_id = source_id
	_expect(deterministic, "same seed and resolution must return identical receipts")
	_expect(successes >= 450 and successes <= 550, "1000 opportunities must have 45-55%% successes, got %d" % successes)
	_expect(rng.state == rng_before and randi() == expected_global, "policy must preserve instance and global gameplay RNG")
	_expect(not success_id.is_empty() and not failure_id.is_empty(), "fixed-threshold buckets must cover both legs")
	_expect(not Policy.resolve(false, 731, success_id).rolled, "unowned policy must not roll")
	_expect(not Policy.resolve(true, 731, " ").rolled, "blank opportunity must not roll")
	print("TK1_POLICY successes=%d/1000 success_id=%s failure_id=%s" % [successes, success_id, failure_id])


func _verify_owner(success: bool) -> void:
	var fixture := Fixture.new()
	var opportunity := success_id if success else failure_id
	fixture.setup_kindle(true, opportunity)
	var flow: Object = fixture.flow
	var run: Object = flow.get("_run_state")
	var before := int(run.get_ember())
	var before_rng: Dictionary = flow.get("_gameplay_rng_state").duplicate(true)
	var history_before: int = run.get_ember_history().size()
	# Scores deliberately disagree with victory: the Ember owner decides it.
	var result: Dictionary = flow.apply_victory_margin_reward(0, 99)
	var receipt: Dictionary = result.get("triumph_kindle", {})
	_expect(bool(receipt.get("rolled", false)), "owned Ember victory must roll")
	_expect(bool(receipt.get("succeeded", false)) == success, "owner must honor fixed %s bucket" % ("success" if success else "failure"))
	_expect(run.get_ember() == before + (1 if success else 0), "owner must apply exactly the expected Ember delta")
	_expect(fixture.life.player_current == run.get_ember(), "battle projection must sync after mutation")
	_expect(flow.get("_gameplay_rng_state") == before_rng, "owner must preserve authoritative gameplay RNG")
	_expect(run.get_ember_history().size() == history_before + (1 if success else 0), "failed rolls must not emit Ember events")
	_expect(flow.get_triumph_kindle_history().size() == 1, "one opportunity must create one independent roll history")
	_expect(flow.get("_resolution_ids").has(opportunity + ":triumph_kindle"), "roll resolution must be consumed independently of Muhon")
	_expect(result.get("record", {}).get("triumph_kindle", {}) == receipt, "victory history must carry the same roll receipt")
	if success:
		_expect(run.ember_last_event.reason == "triumph_kindle", "successful event reason must retain its owner")
		Presentation.clear(0)
		Presentation.update_presentation({"ember_run_life_state": fixture.life}, Time.get_ticks_msec())
		_expect(Presentation._pickup_to == before + 1, "production presentation must ingest triumph_kindle relight")
		var map_projection := RunProjection.new()
		map_projection.sync_run(run, "ROUTE_AIM")
		_expect(map_projection.player_current == before + 1, "map HUD must show the post-victory Ember count")
	var history_size: int = run.get_ember_history().size()
	var repeated: Dictionary = flow.apply_victory_margin_reward(0, 99)
	_expect(repeated.get("triumph_kindle", {}) == receipt, "same victory must reuse its roll receipt")
	_expect(run.get_ember_history().size() == history_size and flow.get_triumph_kindle_history().size() == 1, "reentry must neither reroll nor restore again")
	var progress: Dictionary = flow.call("_capture_reentry_progress")
	_expect(progress.get("triumph_kindle_history", []).size() == 1, "combat reentry must export the independent history")
	var restored := Fixture.new()
	restored.setup_kindle(true, opportunity)
	var restored_run: Object = restored.flow.get("_run_state")
	restored_run.restore_ember_state(run.export_economy())
	_expect(restored.flow.call("_restore_reentry_progress", progress), "combat reentry progress must restore")
	restored.life.sync()
	var restored_before := int(restored_run.get_ember())
	var resumed: Dictionary = restored.flow.apply_victory_margin_reward(0, 99)
	_expect(resumed.get("triumph_kindle", {}) == receipt and restored_run.get_ember() == restored_before, "restored resolution must not reroll or heal")
	var snapshot: Dictionary = flow.export_snapshot(false)
	_expect(snapshot.get("triumph_kindle_history", []) == flow.get_triumph_kindle_history(), "autosave/live snapshot must export the roll history")
	restored.release()
	fixture.release()


func _verify_full() -> void:
	var fixture := Fixture.new()
	fixture.setup_kindle(true, success_id, true)
	var run: Object = fixture.flow.get("_run_state")
	var result: Dictionary = fixture.flow.apply_victory_margin_reward(7, 0)
	var receipt: Dictionary = result.get("triumph_kindle", {})
	_expect(bool(receipt.get("rolled", false)) and bool(receipt.get("succeeded", false)) and bool(receipt.get("ember_full", false)), "full Ember success must still consume its roll")
	_expect(run.get_ember() == run.get_ember_max() and receipt.get("from") == receipt.get("to"), "full Ember must clamp to zero delta")
	run.apply_ember_delta(-1, "fixture_after_full")
	fixture.life.sync()
	fixture.flow.apply_victory_margin_reward(7, 0)
	_expect(run.get_ember() == run.get_ember_max() - 1 and fixture.flow.get_triumph_kindle_history().size() == 1, "a full consumed roll must not heal later damage on replay")
	fixture.release()


func _verify_reverse() -> void:
	for leg in ["unowned", "rules_off", "seven_point", "defeat", "unprepared", "disabled"]:
		var fixture := Fixture.new()
		fixture.setup_kindle(leg != "unowned", success_id)
		var run: Object = fixture.flow.get("_run_state")
		var before := int(run.get_ember())
		if leg == "rules_off": OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
		if leg == "seven_point": fixture.score.reset()
		if leg == "defeat": fixture.score.force_score(0, 7)
		if leg == "unprepared": fixture.flow.set("_prepared", false)
		if leg == "disabled": Flags.debug_set_vertical_slice_enabled(false)
		var result: Dictionary = fixture.flow.apply_victory_margin_reward(7, 0)
		_expect(not bool(result.get("triumph_kindle", {}).get("rolled", false)), "%s must not roll" % leg)
		_expect(run.get_ember() == before and fixture.flow.get_triumph_kindle_history().is_empty(), "%s must preserve balance and history" % leg)
		_expect(not fixture.flow.get("_resolution_ids").has(success_id + ":triumph_kindle"), "%s must not consume a roll ID" % leg)
		OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
		Flags.debug_set_vertical_slice_enabled(true)
		fixture.release()


func _verify_catalog_and_icon() -> void:
	var catalog := Catalog.new()
	_expect(catalog.get_contextual_pool([], ["item_luck"], true).size() == 16, "catalog must expose sixteen live byproducts")
	_expect("triumph_kindle" in Catalog.GENERAL_IDS and "triumph_kindle" not in Catalog.RARE_IDS, "TK-1 must use the general pool")
	_expect("triumph_kindle" not in catalog.get_contextual_pool(["triumph_kindle"], ["item_luck"], true), "owned TK-1 must leave the offer pool")
	for locale in ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]:
		Language.set_test_locale_override(locale)
		var detail := Copy.byproduct_detail("triumph_kindle")
		_expect(not Copy.byproduct_name("triumph_kindle").is_empty() and detail.contains("50%") and detail.contains(EmberCopy.text(0, locale)), "%s must localize name, probability and canonical Ember word" % locale)
	var icon_path := "res://assets/sprites/perks/fusion_byproducts/triumph_kindle_orb.png"
	var constants: Dictionary = (IconRenderer as Script).get_script_constant_map()
	var found := false
	for value: Variant in constants.values():
		if value is Dictionary and value.get("triumph_kindle", "") == icon_path: found = true
	_expect(found, "production static icon map must route TK-1 to the approved asset")
	var source := Image.load_from_file(ProjectSettings.globalize_path(icon_path))
	# 5ce1e4f8e: accepted hanji icon promotion, final_manifest.json triumph_kindle.
	_expect(source != null and source.get_size() == Vector2i(256, 256) and source.get_format() == Image.FORMAT_RGBA8, "approved hanji bitmap must be 256x256 RGBA")
	_expect(FileAccess.get_sha256(icon_path) == "2f57d8195789d4912733f3bd4a709a357e17d15f09c39df6358c9e49129706fd", "triumph kindle must match the accepted hanji manifest")


func _verify_stable_save() -> void:
	var fixture := Fixture.new()
	fixture.setup_kindle(true, success_id)
	var flow: Object = fixture.flow
	flow.call("_reset_runtime_state")
	_expect(flow.prepare_vertical_slice_combat(fixture.owner, {
		"registry": fixture.registry, "map_seed": 731, "run_id": "tk1-stable-save",
	}), "stable save leg must prepare the production combat transaction")
	_expect(flow.get("_prepared_battle_registry").get_ref() == fixture.registry, "combat preparation must borrow ownership context for pre-modal settlement")
	var run: Object = flow.get("_run_state")
	run.apply_ember_delta(-2, "fixture")
	fixture.score.configure_ember_goal(run.get_ember(), 7)
	fixture.score.force_score(7, 0)
	fixture.life.begin_battle(run, fixture.score)
	flow.set("_ember_battle_state", fixture.life)
	var receipt: Dictionary = flow.apply_victory_margin_reward(0, 99).get("triumph_kindle", {})
	_expect(bool(receipt.get("rolled", false)), "prepared production victory must journal a roll")
	var expected_ember := int(run.get_ember())
	_expect(flow.begin_vertical_slice(fixture.owner, Callable(), {"registry": fixture.registry}), "settled combat must enter the production route")
	_expect(not flow.get_route_aim_targets().is_empty(), "stable save leg must have a real route target")
	flow.debug_launch_at_target(0)
	for _frame in range(240):
		flow.update_selective(1.0 / 60.0, fixture.owner)
		if flow.get_phase_name() != "ROUTE_AIM": break
	var snapshot: Dictionary = flow.export_snapshot()
	_expect(bool(snapshot.get("stable_boundary", false)), "selected route must export a stable autosave boundary")
	var path := "user://tk1_snapshot_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	var store := SaveStore.new()
	store.set_save_path(path)
	var saved := store.save({"character_id": "ufo_player", "runtime_character_id": "smasher",
		"character_name": "스매셔", "league_mode": "champion", "stage_id": 1,
		"stage1_boss_variant": "dalji", "stage1_boss_variant_explicit": false, "stage_boss_variant": "",
		"tower_map_seed": 731, "tower_map_seed_available": true}, snapshot)
	_expect(bool(saved.get("ok", false)), "production save store must commit the stable snapshot: %s" % saved.get("reason", ""))
	var loaded := store.load()
	var decoded: Dictionary = loaded.get("snapshot", {})
	for suffix in ["", ".last_good"]:
		var absolute := ProjectSettings.globalize_path(path + suffix)
		if FileAccess.file_exists(absolute): DirAccess.remove_absolute(absolute)
	var restored := Fixture.TowerAscentFlowOwner.new()
	# S0a restore is transactional: a runtime payload needs its rollback ports.
	_expect(not restored.restore_snapshot(decoded), "runtime-bearing autosave must reject a missing rollback registry")
	_expect(bool(loaded.get("found", false)) and restored.restore_snapshot(decoded, Callable(), fixture.owner, fixture.registry), "disk autosave must restore through the production snapshot owner")
	_expect(restored.get_triumph_kindle_history().size() == 1, "stable restore must preserve exactly one roll history")
	_expect(int(restored.get_run_state_snapshot().get("ember_current", -1)) == expected_ember, "stable restore must preserve the settled Ember balance")
	_expect(restored.get("_resolution_ids").has(str(receipt.get("resolution_id", ""))), "stable restore must retain the consumed roll ID")
	restored.call("_reset_runtime_state")
	fixture.release()


func _verify_snapshot_manifest() -> void:
	_expect(CheckpointOwners.FLOW_SNAPSHOT_HISTORY_FIELDS.get("_triumph_kindle_history") == "triumph_kindle_history", "checkpoint owner manifest must declare the flow snapshot transport")
	_expect("_prepared_battle_registry" in CheckpointOwners.FLOW_RUNTIME_EXCLUSIONS, "checkpoint manifest must exclude borrowed live registry services")
	_expect(CheckpointOwners.validate_flow_snapshot_histories({}), "older checkpoint snapshots must remain readable")
	_expect(not CheckpointOwners.validate_flow_snapshot_histories({"triumph_kindle_history": "bad"}), "invalid checkpoint history type must fail closed")
	_expect(not CheckpointOwners.validate_flow_snapshot_histories({"triumph_kindle_history": [{}]}), "missing checkpoint resolution must fail closed")


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition: failures.append(message)
