extends SceneTree

const Mythic := preload("res://scripts/items/mythic_item_runtime.gd")
const Syncer := preload("res://scripts/items/mythic_item_owner_syncer.gd")
const Policy := preload("res://scripts/items/mythic_item_sync_cost_policy.gd")
const Conversion := preload("res://scripts/characters/perk_conversion_flags.gd")
const Perks := preload("res://scripts/characters/runtime_perk_state.gd")
const ExistingSeal := preload("res://tests/mythic_transient_sync_slimming_smoke.gd")

var _failures: Array[String] = []
var _runtime: Object
var _reference: Object
var _candidate: Object
var _before: Object
var _after: Object


func _init() -> void:
	Conversion.debug_set_enabled(false)
	_runtime = Mythic.new()
	_runtime.reset()
	_reference = Syncer.new()
	_candidate = _runtime.owner_syncer
	_before = ExistingSeal.CountingOwner.new()
	_after = ExistingSeal.CountingOwner.new()
	_reference.sync_owner(_runtime, _before, null, _runtime.CONTEXT_CONSTANTS)
	_candidate.sync_owner(_runtime, _after, null, _runtime.CONTEXT_CONSTANTS)
	_runtime.smartphone_cooldown_frames = 10.0
	_compare("initial transient")
	var builds: int = _candidate._sync_projection.build_count
	var gets: int = _after.get_attempts
	var sets: int = _after.set_attempts
	_compare("unchanged transient")
	_expect(_candidate._sync_projection.build_count == builds, "clean revision must skip all family builders")
	_expect(_after.get_attempts == gets and _after.set_attempts == sets, "clean revision must touch no owner field")
	_runtime.smartphone_cooldown_frames = 9.0
	if OS.get_environment("STUTTER_M5_REVERSE_SYNC") == "1":
		# Simulate the broken reverse leg: mark a changed input as already synced.
		# The production gate then skips it; the output differential must go RED.
		_candidate._sync_projection._inputs["simple"] = _candidate._sync_projection._family_inputs(_runtime, "simple")
	_compare("dirty timer")
	_expect(_candidate._sync_projection.build_count == builds + 1, "one changed family rebuilds exactly once")
	_expect(_after.set_attempts - sets <= 2, "timer update publishes only snapshot and timer field")
	_runtime.sensor_enabled = false
	_runtime.sensor_last_dash_direction = -1.0
	_compare("sensor direct event outside activity predicate")
	_runtime.adversity_armor_pending_invincible = true
	_runtime.adversity_armor_last_trigger_roll_pct = 19.0
	_runtime.adversity_armor_last_reflect_center = Vector2(320, 220)
	_compare("adversity pending and event payload")
	_runtime.shrapnel_armor_last_proc_shard_count = 7
	_runtime.shrapnel_armor_boss_stun_timer_frames = 3.0
	_compare("shrapnel last proc and stun")
	_runtime.celestial_armor_state.last_blocked_source = "m5"
	_runtime.celestial_armor_state.last_blocked_effect_type = "slow"
	_compare("celestial event while wave inactive")
	_runtime.hermes_shoes_state.player_center = Vector2(44, 55)
	_runtime.hermes_shoes_state.player_size = Vector2(110, 30)
	_compare("hermes geometry")
	_runtime.baal_boots_weather_state.pending_weather_type = "rain"
	_runtime.baal_boots_combat_state.ball_mark_type = "rain"
	_compare("baal pending and combat state")
	_runtime.poseidon_capture_active = true
	_runtime.poseidon_capture_timer_frames = 5.0
	_runtime.poseidon_capture_duration_frames = 20.0
	_compare("poseidon capture")
	_runtime.venom_mist_field_active = true
	_runtime.venom_mist_center = Vector2(100, 200)
	_runtime.venom_mist_timer_frames = 8.0
	_compare("venom field")
	_runtime.rainbow_fur_glove_aura_timer_frames = 6.0
	_runtime.rainbow_fur_glove_last_reduction_pct = 21.0
	_compare("rainbow aura")
	_runtime.horn_strawberry_mask_state.command_listener.feed_buttons(true, false, 0.0)
	_compare("horn command without transformation")
	_runtime.odins_eye_afterimage_state.afterimages.append({"position": Vector2(1, 2)})
	_compare("nested array appears")
	_runtime.odins_eye_afterimage_state.afterimages[0]["position"] = Vector2(9, 8)
	_compare("same-size nested array mutation")
	_runtime.odins_eye_afterimage_state.afterimages.clear()
	_compare("last nested array removal")
	_verify_configuration()
	_verify_rebase_and_owner_switch()
	_verify_activation_and_modal_exit()
	_verify_modal_selection()
	_verify_modal_ragnarok_priority()
	_verify_ragnarok_only()
	Conversion.debug_set_enabled(false)
	Policy.optimized = true
	_runtime.owner_syncer = _candidate
	if _failures.is_empty():
		print("stutter_m5_mythic_sync_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _compare(label: String, scope_override: Dictionary = {}) -> void:
	var scope: Dictionary = scope_override if not scope_override.is_empty() else _runtime.update_gate.build_update_scope(_runtime)
	Policy.optimized = false
	_runtime.owner_syncer = _reference
	_runtime.update_gate.sync_after_update(_runtime, _before, null, scope)
	Policy.optimized = true
	_runtime.owner_syncer = _candidate
	_runtime.update_gate.sync_after_update(_runtime, _after, null, scope)
	_expect_state_equal(label)
	for key in _candidate._transient_owner_cache:
		_expect(_before.scene_state.get_value(key) == _after.scene_state.get_value(key), "owner field differential: %s / %s" % [label, key])


func _verify_configuration() -> void:
	var perks := Perks.new()
	_runtime.runtime_perk_state_ref = perks
	Conversion.debug_set_enabled(true)
	perks.runtime_skill_levels["danger_sensor"] = 1
	perks.runtime_skill_levels["sensor"] = 1
	perks.runtime_skill_levels["rainbow_fur_glove"] = 1
	_compare("conversion and perk identity")
	perks.runtime_skill_levels["sensor"] = 4
	perks.runtime_skill_levels["item_polish"] = 3
	perks.item_perk_level_bonus = 2
	_compare("same dictionary level and polish mutation")
	perks.viper_ignition_aura_active = true
	_compare("ignition changes effective level")
	perks.runtime_skill_levels.clear()
	_compare("perk removal")
	Conversion.debug_set_enabled(false)
	_compare("conversion flag off")
	_runtime.runtime_perk_state_ref = null
	_compare("perk source removed")


func _verify_rebase_and_owner_switch() -> void:
	_before.scene_state.set_value("mythic_item_state", {"external_m5": {"kept": 17}})
	_after.scene_state.set_value("mythic_item_state", {"external_m5": {"kept": 17}})
	_reference.invalidate_transient_sync_cache()
	_candidate.invalidate_transient_sync_cache()
	_compare("explicit overwrite invalidation")
	_expect(_after.get_mythic_state().get("external_m5") == {"kept": 17}, "unknown field survives rebase")
	_after = ExistingSeal.CountingOwner.new()
	_before = ExistingSeal.CountingOwner.new()
	_reference.invalidate_transient_sync_cache()
	_compare("owner identity change without explicit candidate invalidation")
	_expect(not _after.get_mythic_state().is_empty(), "new owner receives the current projection")
	_runtime.reset()
	_reference.invalidate_transient_sync_cache()
	_runtime.smartphone_cooldown_frames = 2.0
	_compare("runtime reset clears cached inputs")


func _verify_activation_and_modal_exit() -> void:
	_reference.sync_owner(_runtime, _before, null, _runtime.CONTEXT_CONSTANTS)
	_candidate.sync_owner(_runtime, _after, null, _runtime.CONTEXT_CONSTANTS)
	_runtime.smartphone_cooldown_frames = 0.0
	_runtime.activation_started_msec = Time.get_ticks_msec()
	_compare("activation-only no full sync")
	var sets: int = _after.set_attempts
	_compare("activation-only stable frame")
	_expect(_after.set_attempts == sets, "activation-only clean frame must not republish inventory")
	var perks := Perks.new()
	_runtime.runtime_perk_state_ref = perks
	Conversion.debug_set_enabled(true)
	perks.runtime_skill_levels["speedboots"] = 3
	_compare("full-update static configuration change")
	_expect(_before.scene_state.get_value("player_speed_multiplier") == _after.scene_state.get_value("player_speed_multiplier"), "static stat consumer refreshed after full-mode configuration change")
	_before.scene_state.set_value("mythic_item_state", {"external_m5": 17})
	_after.scene_state.set_value("mythic_item_state", {"external_m5": 17})
	_candidate.invalidate_transient_sync_cache()
	_compare("full-mode explicit invalidation keeps replacement semantics")
	_expect(not _after.get_mythic_state().has("external_m5"), "full boundary discards unknown fields as before")
	var scope := {"had_modal_runtime_work": true}
	_runtime.activation_started_msec = -1000000
	Policy.optimized = false
	_runtime.owner_syncer = _reference
	_runtime.update_gate.sync_after_update(_runtime, _before, null, scope)
	Policy.optimized = true
	_runtime.owner_syncer = _candidate
	_runtime.update_gate.sync_after_update(_runtime, _after, null, scope)
	_expect(_before.get_mythic_state() == _after.get_mythic_state(), "final modal/activation exit matches full snapshot")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _verify_modal_selection() -> void:
	_runtime.reset()
	_reference.sync_owner(_runtime, _before, null, _runtime.CONTEXT_CONSTANTS)
	_candidate.sync_owner(_runtime, _after, null, _runtime.CONTEXT_CONSTANTS)
	var selection: Object = _runtime.pandora_legacy_selection_state
	_expect(selection.start([{"item_id": "m5_a"}, {"item_id": "m5_b"}, {"item_id": "m5_c"}]), "modal fixture starts real selection state")
	_compare("modal selection starts")
	selection.advance_timer(2.0)
	selection.move_selected(1)
	_compare("modal timer and selection move")
	selection.items[1]["item_id"] = "m5_changed"
	_compare("modal same-size item mutation")
	var scope: Dictionary = _runtime.update_gate.build_update_scope(_runtime)
	selection.clear_selection()
	_compare("modal last frame clears selection", scope)


func _verify_ragnarok_only() -> void:
	_runtime.reset()
	_reference.sync_owner(_runtime, _before, null, _runtime.CONTEXT_CONSTANTS)
	_candidate.sync_owner(_runtime, _after, null, _runtime.CONTEXT_CONSTANTS)
	_runtime.ragnarok_boss_stun_timer_frames = 3.0
	_compare("ragnarok-only start")
	var builds: int = _candidate._sync_projection.build_count
	var gets: int = _after.get_attempts
	var sets: int = _after.set_attempts
	_compare("ragnarok-only stable")
	_expect(_candidate._sync_projection.build_count == builds, "ragnarok-only path never scans all families")
	_expect(_after.get_attempts == gets and _after.set_attempts == sets, "ragnarok-only clean frame is zero-touch")
	var scope: Dictionary = _runtime.update_gate.build_update_scope(_runtime)
	_runtime.ragnarok_boss_stun_timer_frames = 0.0
	_compare("ragnarok-only last-frame cleanup", scope)


func _verify_modal_ragnarok_priority() -> void:
	_runtime.reset()
	_reference.sync_owner(_runtime, _before, null, _runtime.CONTEXT_CONSTANTS)
	_candidate.sync_owner(_runtime, _after, null, _runtime.CONTEXT_CONSTANTS)
	_runtime.ragnarok_boss_stun_timer_frames = 3.0
	var selection: Object = _runtime.pandora_legacy_selection_state
	_expect(selection.start([{"item_id": "m5_a"}, {"item_id": "m5_b"}, {"item_id": "m5_c"}]), "mixed modal/ragnarok fixture starts")
	_compare("legacy ragnarok-only priority with a concurrent modal")
	selection.advance_timer(2.0)
	_compare("legacy ragnarok-only priority while modal timer changes")
	var scope: Dictionary = _runtime.update_gate.build_update_scope(_runtime)
	_runtime.ragnarok_boss_stun_timer_frames = 0.0
	_compare("legacy ragnarok-only priority on its final modal frame", scope)
	_compare("modal full update after the ragnarok-only scope ends")


func _expect_state_equal(label: String) -> void:
	var left: Dictionary = _before.get_mythic_state()
	var right: Dictionary = _after.get_mythic_state()
	if left == right:
		return
	var keys: Dictionary = left.duplicate(false)
	keys.merge(right, true)
	for key in keys:
		if left.get(key) != right.get(key):
			print("M5_DIFF label=%s key=%s before=%s after=%s" % [label, key, left.get(key), right.get(key)])
	_expect(false, "full state differential: " + label)
