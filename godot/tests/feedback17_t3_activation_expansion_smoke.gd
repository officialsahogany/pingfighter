extends SceneTree

const ActiveItemAipillActions := preload("res://scripts/items/active_item_aipill_actions.gd")
const ActiveItemBrickWallActions := preload("res://scripts/items/active_item_brick_wall_actions.gd")
const ActiveItemFieldItemMotion := preload("res://scripts/items/active_item_field_item_motion.gd")
const ActiveItemFieldSpawnQueue := preload("res://scripts/items/active_item_field_spawn_queue.gd")
const ActiveItemThrowActivation := preload("res://scripts/items/active_item_throw_activation.gd")
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleSceneMatchFlowDriver := preload(
	"res://scripts/core/battle_scene_match_flow_driver.gd"
)
const LaurelLeafShieldState := preload("res://scripts/characters/laurel_leaf_shield_state.gd")
const MythicItemCapacityGaugeRuntime := preload(
	"res://scripts/items/mythic_item_capacity_gauge_runtime.gd"
)
const MythicItemSoulBurstRuntime := preload("res://scripts/items/mythic_item_soul_burst_runtime.gd")
const MythicItemVenomMistRuntime := preload("res://scripts/items/mythic_item_venom_mist_runtime.gd")
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const RuntimePerkActivationNotifier := preload(
	"res://scripts/characters/runtime_perk_activation_notifier.gd"
)
const RuntimePerkHudActivationState := preload(
	"res://scripts/characters/runtime_perk_hud_activation_state.gd"
)
const SmasherCleanseState := preload("res://scripts/characters/smasher_cleanse_state.gd")
const SmasherDashSpiritState := preload("res://scripts/characters/smasher_dash_spirit_state.gd")
const SmasherDashState := preload("res://scripts/characters/smasher_dash_state.gd")
const SmasherRecoveryState := preload("res://scripts/characters/smasher_recovery_state.gd")
const SmasherWarpGateState := preload("res://scripts/characters/smasher_warp_gate_state.gd")
const StarpointBonusDropPolicy := preload(
	"res://scripts/stages/common/starpoint_bonus_drop_policy.gd"
)
const StarpointDowsingAttraction := preload(
	"res://scripts/stages/common/starpoint_dowsing_attraction.gd"
)

const WIRED_SOURCE_KINDS := {
	"dash_acceleration": "dash_started",
	"perk_boost_charge": "free_dash_armed",
	"perk_laurel_shield": "leaf_blocked_ball",
	"combo_amplifier_chip": "drive_activated",
	"dash_spirit": "laser_afterimage_created",
	"extension_gear": "recovery_activated",
	"blade_amp": "air_blade_started",
	"four_poisons": "chosik_effect_applied",
	"kick_enhance": "furnace_knockback_ball_armed",
	"adversity_armor": "invincible_barrier_created",
	"chargebag": "wall_bounce_gauge_increased",
	"commando_arm": "throw_item_armed",
	"dowsing_pendulum": "field_item_attraction_started",
	"foul_whistle": "score_negated",
	"knee_pads": "half_dash_hit_gauge_increased",
	"lucky_coin": "bonus_item_spawn_queued",
	"master": "brick_wall_installation_started",
	"neural_helmet": "aipill_activated",
	"rainbow_fur_glove": "skill_cooldown_reduced",
	"reinforced_boomerang_gauntlet": "boomerang_throw_armed",
	"sage_ring": "level_bonus_started",
	"shrapnel_armor": "shards_fired",
	"soul_burst": "full_dash_started",
	"star_detector": "bonus_muhon_spawned",
	"venom_mist_gauntlet": "poison_mist_created",
	"angel_blessing": "stage_blessing_rolled",
	"baal_boots": "weather_absorbed",
	"celestial_armor": "immunity_consumed",
	"horn_strawberry_mask": "transformation_started",
	"megingjord": "reward_pick_purchase",
	"odins_eye": "revival_started",
	"pandora_legacy": "round_win_selection_queued",
	"poseidon_trident": "water_vortex_started",
	"sacred_laurel": "leaf_blocked_ball",
	"yangui_hoechun": "energy_wave_started",
	"banana_master": "banana_throw_armed",
	"battery": "stage_gauge_preserved",
}
const SURFACE_ABSENT_SOURCES := [
	"downtown_treasure_map",
	"dowsing_goggles",
]


class FakeRegistry:
	extends RefCounted

	var runtime_perk_state: Object
	var instances: Dictionary

	func _init(perk_state: Object, extra_instances: Dictionary = {}) -> void:
		runtime_perk_state = perk_state
		instances = extra_instances

	func get_instance(key: String) -> Object:
		if key == "runtime_perk_state":
			return runtime_perk_state
		return instances.get(key, null)


class RecordingPerkState:
	extends RefCounted

	var runtime_skill_levels: Dictionary = {}
	var activation_state: Object = RuntimePerkHudActivationState.new()

	func notify_runtime_perk_activated(
		perk_id: String,
		event_kind: String = "",
		metadata: Dictionary = {}
	) -> bool:
		return bool(activation_state.notify_activation(
			perk_id,
			event_kind,
			runtime_skill_levels,
			metadata
		))

	func get_runtime_perk_hud_activation_snapshot() -> Dictionary:
		return activation_state.get_snapshot()

	func get_converted_perk_effect_level(perk_id: String) -> int:
		return int(runtime_skill_levels.get(perk_id, 0))

	func latch_runtime_perk_hud_deferred_activation(
		perk_id: String,
		event_kind: String,
		metadata: Dictionary = {}
	) -> bool:
		if not activation_state.has_method("latch_deferred_activation"):
			return false
		return bool(activation_state.latch_deferred_activation(
			perk_id,
			event_kind,
			runtime_skill_levels,
			metadata
		))

	func take_runtime_perk_hud_deferred_activations() -> Array:
		if not activation_state.has_method("take_deferred_activations"):
			return []
		return activation_state.take_deferred_activations()

	func has_runtime_perk_hud_deferred_activations() -> bool:
		if not activation_state.has_method("has_deferred_activations"):
			return false
		return bool(activation_state.has_deferred_activations())

	func clear_runtime_perk_hud_deferred_activation(perk_id: String) -> bool:
		if not activation_state.has_method("clear_deferred_activation"):
			return false
		return bool(activation_state.clear_deferred_activation(perk_id))

	func get_runtime_perk_hud_deferred_activation_count() -> int:
		if not activation_state.has_method("get_deferred_activation_count"):
			return 0
		return int(activation_state.get_deferred_activation_count())

	func get_dash_duration_frames(base_frames: float) -> float:
		return base_frames

	func get_dash_recharge_frames(base_frames: float) -> float:
		return base_frames

	func get_dash_acceleration_bonus() -> float:
		return 0.25 if int(runtime_skill_levels.get("dash_acceleration", 0)) > 0 else 0.0

	func get_dash_acceleration_level() -> int:
		return int(runtime_skill_levels.get("dash_acceleration", 0))

	func get_mystic_dice_multiplier(_lane: String) -> float:
		return 1.0

	func get_boost_charge_chance_pct() -> float:
		return 100.0 if int(runtime_skill_levels.get("perk_boost_charge", 0)) > 0 else 0.0

	func get_runtime_skill_bonus(perk_id: String) -> float:
		return 1.0 if int(runtime_skill_levels.get(perk_id, 0)) > 0 else 0.0

	func get_runtime_skill_level(perk_id: String) -> int:
		return int(runtime_skill_levels.get(perk_id, 0))


class FakeOwner:
	extends RefCounted

	var player_pos := Vector2(280.0, 690.0)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var special_gauge := 500.0

	func request_battle_redraw() -> void:
		pass

	func queue_redraw() -> void:
		pass


class FakeTransitionOwner:
	extends RefCounted

	var current_stage := 2
	var special_gauge := 240.0
	var special_gauge_max := 500.0


class FakeTransitionContextBuilder:
	extends RefCounted

	func build_match_flow_deps(_registry: Object, current_stage: int = 1) -> Dictionary:
		return {"current_stage": current_stage}


class FakeTransitionController:
	extends RefCounted

	var round_restart_calls := 0

	func reset_for_stage_transition(_deps: Dictionary, _callbacks: Dictionary) -> Dictionary:
		return {"special_gauge": 0.0}

	func handle_round_restart(
		_reason: String,
		_deps: Dictionary,
		_callbacks: Dictionary
	) -> void:
		round_restart_calls += 1


class FakeTransitionResultApplier:
	extends RefCounted

	func apply_reset_result(owner: Object, result: Dictionary) -> void:
		owner.set("special_gauge", float(result.get("special_gauge", 0.0)))


class FakeTransitionActiveItemRuntime:
	extends RefCounted

	var aipill_active := false
	var reset_calls := 0

	func is_aipill_active() -> bool:
		return aipill_active

	func reset_for_stage_transition(_owner: Object, _registry: Object) -> void:
		reset_calls += 1


class BatteryTransitionRuntime:
	extends RefCounted

	var capacity_gauge_runtime: Object = MythicItemCapacityGaugeRuntime.new()
	var runtime_perk_state_ref: Object
	var stage_advance_calls := 0

	func _init(perk_state: Object) -> void:
		runtime_perk_state_ref = perk_state

	func get_converted_perk_effect_level(perk_id: String) -> int:
		return int(runtime_perk_state_ref.get_converted_perk_effect_level(perk_id))

	func get_stage_transition_gauge(
		current_gauge: float,
		gauge_max: float,
		aipill_active: bool
	) -> float:
		return float(capacity_gauge_runtime.get_stage_transition_gauge(
			self,
			current_gauge,
			gauge_max,
			aipill_active
		))

	func get_battery_gauge_preserve_pct() -> float:
		return float(capacity_gauge_runtime.get_battery_gauge_preserve_pct(self))

	func on_stage_advance(_owner: Object, _registry: Object) -> void:
		stage_advance_calls += 1


class FakeHudStripRenderer:
	extends RefCounted

	var POINTER_OUTSIDE_VIEW := Vector2(-100000.0, -100000.0)
	var draw_calls := 0

	func has_visible_entries(levels: Dictionary, _display_projection: Dictionary) -> bool:
		return not levels.is_empty()

	func draw(
		_canvas: CanvasItem,
		_levels: Dictionary,
		_catalog: Object,
		_icon_renderer: Object,
		_game_offset: Vector2,
		_game_size: Vector2,
		_display_projection: Dictionary,
		_pointer_position: Vector2
	) -> Dictionary:
		draw_calls += 1
		return {}

	func get_strip_entries_cached(
		_levels: Dictionary,
		_catalog: Object,
		_display_projection: Dictionary
	) -> Array:
		return [{"id": "battery"}]

	func get_strip_layout(_entry_count: int, _game_offset: Vector2, _game_size: Vector2) -> Dictionary:
		return {"visible": true}


class FakeSkillConfig:
	extends RefCounted

	func is_skill_equipped(_skill_name: String) -> bool:
		return true

	func get_skill_cost(_skill_name: String) -> float:
		return 0.0


class DynamicHolder:
	extends RefCounted

	var values: Dictionary = {}

	func _get(property: StringName) -> Variant:
		return values.get(String(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		values[String(property)] = value
		return true


class FakeEffectFeedback:
	extends RefCounted

	func trigger_registry_feedback(
		_registry: Object,
		_a: bool,
		_b: bool,
		_amount: float,
		_intensity: float
	) -> void:
		pass

	func play_first_audio(_registry: Object, _methods: Array) -> void:
		pass


class FakeAipillStateApplier:
	extends RefCounted

	func apply_aipill_state(target: Object, state: Dictionary) -> void:
		target.set("aipill_state", state)


class FakeBrickGeometry:
	extends RefCounted

	func build_wall_rect(_owner: Object, _runtime: Object) -> Rect2:
		return Rect2(100.0, 300.0, 560.0, 30.0)

	func get_gauge_center(_owner: Object, wall_rect: Rect2) -> Vector2:
		return wall_rect.get_center()


class FakeBrickInstallation:
	extends RefCounted

	func start_installation(wall_rect: Rect2, center: Vector2) -> Dictionary:
		return {"wall_rect": wall_rect, "center": center, "installing": true}


class FakeBrickParticles:
	extends RefCounted

	func spawn_install_particles(particles: Array[Dictionary], _wall_rect: Rect2) -> void:
		particles.append({"spawned": true})


class FakeBrickStateApplier:
	extends RefCounted

	func apply_brick_wall_installation_state(target: Object, state: Dictionary) -> void:
		target.set("brick_state", state)


class FakeSpawnPool:
	extends RefCounted

	func build_lucky_coin_bonus_spawn_item(_registry: Object, _owner: Object) -> Dictionary:
		return {"name": "fixture_item"}


class FakeFieldMotion:
	extends RefCounted

	func roll_lucky_coin_bonus_position(anchor: Vector2, _use_offset: bool) -> Vector2:
		return anchor

	func build_lucky_coin_bonus_field_item(item_data: Dictionary, position: Vector2) -> Dictionary:
		return {"item": item_data, "position": position}


class FakeSpawnPortals:
	extends RefCounted

	var queued := 0

	func queue_lucky_coin_bonus_after_portal(
		_field_item: Dictionary,
		_position: Vector2,
		_release_msec: int
	) -> void:
		queued += 1


class FakeBonusRuntime:
	extends RefCounted

	var count := 1

	func roll_star_detector_bonus_drop_count() -> int:
		return count


class FakeAudioRouter:
	extends RefCounted

	func play_soul_burst_audio(_runtime: Object, _registry: Object) -> void:
		pass

	func play_venom_mist_spawn_audio(_runtime: Object, _registry: Object) -> void:
		pass

	func apply_ragnarok_feedback(
		_runtime: Object,
		_deps: Dictionary,
		_amount: float,
		_intensity: float
	) -> void:
		pass


class FakeConvertedRuntime:
	extends RefCounted

	var soul_burst_effect_timer_frames := 0.0
	var soul_burst_dash_active := false
	var soul_burst_center := Vector2.ZERO
	var soul_burst_direction := 0.0
	var soul_burst_particles: Array = []
	var soul_burst_shockwaves: Array = []
	var soul_burst_wind_trails: Array = []
	var venom_mist_field_active := false
	var venom_mist_center := Vector2.ZERO
	var venom_mist_duration_frames := 0.0
	var venom_mist_timer_frames := 0.0
	var venom_mist_gauge_drain_accumulator := 0.0
	var venom_mist_boss_in_field := false
	var venom_mist_particles: Array = []
	var audio_router: Object = FakeAudioRouter.new()
	var runtime_perk_state_ref: Object = null

	func get_converted_perk_effect_level(_perk_id: String) -> int:
		return 1

	func _get_dict(value: Variant) -> Dictionary:
		return value if value is Dictionary else {}

	func _get_vector2(value: Variant) -> Vector2:
		return value if value is Vector2 else Vector2.ZERO

	func _safe_owner_get(owner: Object, key: String, fallback: Variant) -> Variant:
		if owner == null:
			return fallback
		var value: Variant = owner.get(key)
		return fallback if value == null else value


var _failed := false


func _init() -> void:
	_verify_handoff_cardinality()
	_verify_full_registration_matrix()
	_verify_same_frame_dedupe()
	_verify_dash_and_boost_production_path()
	_verify_extension_gear_production_paths()
	_verify_leaf_defense_production_path()
	_verify_throw_production_paths()
	_verify_attraction_production_paths()
	_verify_active_item_production_paths()
	_verify_bonus_spawn_production_paths()
	_verify_sustained_mythic_production_paths()
	_verify_battery_deferred_stage_entry_path()
	if _failed:
		quit(1)
		return
	print("feedback17_t3_activation_expansion_smoke: ok")
	quit(0)


func _verify_handoff_cardinality() -> void:
	_expect(WIRED_SOURCE_KINDS.size() == 37, "AC2 should wire Battery as the deferred stage-entry source")
	_expect(SURFACE_ABSENT_SOURCES.size() == 2, "AC2 should preserve the two intentionally excluded result-card sources")
	_expect(
		WIRED_SOURCE_KINDS.size() + SURFACE_ABSENT_SOURCES.size() == 39,
		"the handoff title says 40, but its enumerated source list contains exactly 39"
	)


func _verify_full_registration_matrix() -> void:
	for source_id_value: Variant in WIRED_SOURCE_KINDS.keys():
		var source_id := str(source_id_value)
		var event_kind := str(WIRED_SOURCE_KINDS[source_id])
		var owned_state := _new_perk_state([source_id])
		var owned_registry := FakeRegistry.new(owned_state)
		_expect(
			RuntimePerkActivationNotifier.notify(owned_registry, source_id, event_kind),
			"owned source should accept one activation: %s" % source_id
		)
		var owned_events := _get_events(owned_state)
		_expect(owned_events.size() == 1, "owned source should retain exactly one event: %s" % source_id)
		if owned_events.size() == 1:
			_expect(str(owned_events[0].get("perk_id", "")) == source_id, "source id should round-trip")
			_expect(str(owned_events[0].get("event_kind", "")) == event_kind, "event kind should round-trip")

		var unowned_state := _new_perk_state([])
		_expect(
			not RuntimePerkActivationNotifier.notify(
				FakeRegistry.new(unowned_state),
				source_id,
				event_kind
			),
			"unowned source should reject notification: %s" % source_id
		)
		_expect(_get_events(unowned_state).is_empty(), "unowned source must be a no-op: %s" % source_id)


func _verify_same_frame_dedupe() -> void:
	var perk_state := _new_perk_state(["chargebag"])
	var registry := FakeRegistry.new(perk_state)
	var metadata := {
		"_dedupe_key": "chargebag:wall_bounce_gauge_increased",
		"_dedupe_frame": 91,
	}
	_expect(RuntimePerkActivationNotifier.notify(registry, "chargebag", "wall_bounce_gauge_increased", metadata), "first wall contact should emit")
	_expect(not RuntimePerkActivationNotifier.notify(registry, "chargebag", "wall_bounce_gauge_increased", metadata), "same-frame duplicate wall contact should be rejected")
	_expect(_get_events(perk_state).size() == 1, "same-frame wall contact should retain one burst")
	metadata["_dedupe_frame"] = 92
	_expect(RuntimePerkActivationNotifier.notify(registry, "chargebag", "wall_bounce_gauge_increased", metadata), "next-frame real contact should emit")
	_expect(_get_events(perk_state).size() == 2, "next-frame contact should retain a second burst")
	var stored_metadata: Dictionary = _get_events(perk_state)[0].get("metadata", {})
	_expect(not stored_metadata.has("_dedupe_key"), "private dedupe metadata must not leak to the HUD snapshot")


func _verify_dash_and_boost_production_path() -> void:
	var perk_state := _new_perk_state(["dash_acceleration", "perk_boost_charge"])
	perk_state.runtime_skill_levels["perk_boost_charge"] = 10000
	var registry := FakeRegistry.new(perk_state)
	var dash_state := SmasherDashState.new()
	dash_state.reset_full(1)
	var chance_pct: float = perk_state.get_boost_charge_chance_pct()
	_expect(chance_pct > 0.0, "boost-charge fixture should expose a non-zero chance")
	seed(_find_seed_for_pct(chance_pct, true))
	_expect(dash_state.start(1.0, false, perk_state, registry), "production full dash should start")
	var events := _get_events(perk_state)
	_expect(events.size() == 2, "one production dash should emit dash and armed boost exactly once")
	if events.size() == 2:
		_expect(str(events[0].get("perk_id", "")) == "dash_acceleration", "dash receipt should be first")
		_expect(str(events[1].get("perk_id", "")) == "perk_boost_charge", "armed free-dash receipt should be second")
	_expect(not dash_state.start(0.0, false, perk_state, registry), "zero-direction dash should reject a no-op start")
	_expect(_get_events(perk_state).size() == 2, "rejected zero-direction dash must not emit")

	var spirit_state := _new_perk_state(["dash_spirit"])
	spirit_state.runtime_skill_levels["dash_spirit"] = 10000
	var spirit_chance: float = spirit_state.get_runtime_skill_bonus("dash_spirit") * 100.0
	_expect(spirit_chance > 0.0, "dash-spirit fixture should expose a non-zero chance")
	seed(_find_seed_for_pct(spirit_chance, true))
	var spirit := SmasherDashSpiritState.new()
	_expect(
		spirit.try_spawn_from_dash(
			1.0,
			false,
			Vector2(300.0, 690.0),
			Vector2(155.0, 50.0),
			{"runtime_perk_state": spirit_state, "registry": FakeRegistry.new(spirit_state)},
			15.0
		),
		"production full dash should create a laser afterimage"
	)
	_expect(_get_events(spirit_state).size() == 1, "laser creation should emit once")
	_expect(
		not spirit.try_spawn_from_dash(
			1.0,
			true,
			Vector2.ZERO,
			Vector2(155.0, 50.0),
			{"runtime_perk_state": spirit_state, "registry": FakeRegistry.new(spirit_state)}
		),
		"half dash should be a dash-spirit no-op"
	)
	_expect(_get_events(spirit_state).size() == 1, "half-dash no-op must not emit")


func _verify_extension_gear_production_paths() -> void:
	var skill_config := FakeSkillConfig.new()
	var base_config := {"player_paddle_size": Vector2(155.0, 50.0)}

	var recovery_state := _new_perk_state(["extension_gear"])
	var recovery := SmasherRecoveryState.new()
	var recovery_result: Dictionary = recovery.update_input(
		{"up_pressed": true},
		1000,
		500.0,
		Vector2(300.0, 690.0),
		{"player_paddle_size": Vector2(155.0, 50.0), "dash_snapshot": {"recovering": true}},
		{"skill_config": skill_config, "runtime_perk_state": recovery_state, "registry": FakeRegistry.new(recovery_state)}
	)
	_expect(bool(recovery_result.get("activated", false)), "recovery should activate through production input")
	_expect(_single_event_kind(recovery_state) == "recovery_activated", "recovery should emit at start")
	var recovery_serial: int = _latest_serial(recovery_state)
	recovery.update_effects(10.0, {}, {})
	_expect(_latest_serial(recovery_state) == recovery_serial, "recovery duration updates must not re-emit")

	var cleanse_state := _new_perk_state(["extension_gear"])
	var cleanse := SmasherCleanseState.new()
	var cleanse_result: Dictionary = cleanse.update_input(
		{"up_pressed": true},
		1000,
		500.0,
		Vector2(300.0, 690.0),
		{"player_paddle_size": Vector2(155.0, 50.0), "player_status_effect_active": true},
		{"skill_config": skill_config, "runtime_perk_state": cleanse_state, "registry": FakeRegistry.new(cleanse_state)}
	)
	_expect(bool(cleanse_result.get("activated", false)), "cleanse should activate through production input")
	_expect(_single_event_kind(cleanse_state) == "cleanse_activated", "cleanse should emit at start")
	var cleanse_serial: int = _latest_serial(cleanse_state)
	cleanse.update_effects(10.0, base_config, {})
	_expect(_latest_serial(cleanse_state) == cleanse_serial, "cleanse duration updates must not re-emit")

	var warp_state := _new_perk_state(["extension_gear"])
	var warp := SmasherWarpGateState.new()
	var warp_deps := {"skill_config": skill_config, "runtime_perk_state": warp_state, "registry": FakeRegistry.new(warp_state)}
	var initial_result: Dictionary = warp.update_input(
		{"down_pressed": true}, 1000, 500.0, Vector2(300.0, 690.0), base_config, warp_deps
	)
	_expect(not bool(initial_result.get("activated", false)), "warp hold should not activate on its first frame")
	_expect(_get_events(warp_state).is_empty(), "incomplete warp hold must not emit")
	var warp_result: Dictionary = warp.update_input(
		{"down_pressed": true}, 1501, 500.0, Vector2(300.0, 690.0), base_config, warp_deps
	)
	_expect(bool(warp_result.get("activated", false)), "completed warp hold should activate")
	_expect(_single_event_kind(warp_state) == "warp_gate_activated", "warp should emit at start")
	var warp_serial: int = _latest_serial(warp_state)
	warp.update_effects(1.0, {}, warp_deps)
	_expect(_latest_serial(warp_state) == warp_serial, "warp duration updates must not re-emit")


func _verify_leaf_defense_production_path() -> void:
	var perk_state := _new_perk_state(["perk_laurel_shield", "sacred_laurel"])
	var registry := FakeRegistry.new(perk_state)
	var shield := LaurelLeafShieldState.new()
	shield.activate(2)
	var context := {
		"player_pos": Vector2(300.0, 690.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_size": 28.6,
		"gameplay_frame": 44,
	}
	var owner_center := Vector2(377.5, 715.0)
	var scene := {"ball_pos": owner_center + Vector2(196.0, 0.0), "ball_vel": Vector2(0.0, 8.0)}
	var result: Dictionary = shield.resolve_ball_collision(scene, context, {"registry": registry})
	_expect(bool(result.get("laurel_leaf_hit", false)), "production leaf should block the descending ball")
	var events := _get_events(perk_state)
	_expect(events.size() == 2, "one shared leaf block should emit once for each owned source")
	_expect(shield.resolve_ball_collision(scene, context, {"registry": registry}).is_empty(), "destroyed leaf should not block twice")
	_expect(_get_events(perk_state).size() == 2, "destroyed-leaf retry must not emit")


func _verify_throw_production_paths() -> void:
	var perk_state := _new_perk_state([
		"commando_arm",
		"reinforced_boomerang_gauntlet",
		"banana_master",
	])
	var registry := FakeRegistry.new(perk_state)
	var controller := DynamicHolder.new()
	controller.values["pending_throws"] = []
	var activation := ActiveItemThrowActivation.new()
	activation.call(
		"_queue_controller_pending_throw",
		controller,
		FakeOwner.new(),
		registry,
		"boomerang",
		250,
		Vector2(380.0, 300.0)
	)
	activation.call(
		"_queue_controller_pending_throw",
		controller,
		FakeOwner.new(),
		registry,
		"banana",
		250,
		Vector2(380.0, 300.0)
	)
	var events := _get_events(perk_state)
	_expect(events.size() == 4, "two real queued throws should emit two generic and two specialized receipts")
	_expect((controller.values["pending_throws"] as Array).size() == 2, "production throw queue should contain both throws")


func _verify_attraction_production_paths() -> void:
	var perk_state := _new_perk_state(["dowsing_pendulum"])
	var registry := FakeRegistry.new(perk_state)
	var dowsing_context := {
		"range": 500.0,
		"force": 3.5,
		"max_speed": 8.0,
		"min_distance": 10.0,
		"activation_registry": registry,
	}
	var drop := {"pos": Vector2(100.0, 100.0), "vel": Vector2.ZERO}
	StarpointDowsingAttraction.apply_to_drop(drop, dowsing_context, Vector2(300.0, 100.0), 1.0)
	_expect(_single_event_kind(perk_state) == "muhon_attraction_started", "moving Muhon should emit on attraction start")
	StarpointDowsingAttraction.apply_to_drop(drop, dowsing_context, Vector2(300.0, 100.0), 1.0)
	_expect(_get_events(perk_state).size() == 1, "sustained Muhon attraction must not re-emit")

	var item_state := _new_perk_state(["dowsing_pendulum"])
	var item_registry := FakeRegistry.new(item_state)
	var field_item := {
		"position": Vector2(100.0, 100.0),
		"velocity": Vector2.ZERO,
		"radius": 12.0,
		"bounce_count": 0,
	}
	var item_context: Dictionary = dowsing_context.duplicate(true)
	item_context["activation_registry"] = item_registry
	ActiveItemFieldItemMotion.new().advance_field_item_in_place(
		field_item,
		Rect2(280.0, 80.0, 155.0, 50.0),
		item_context,
		1.0 / 60.0
	)
	_expect(_single_event_kind(item_state) == "field_item_attraction_started", "moving field item should emit on attraction start")
	ActiveItemFieldItemMotion.new().advance_field_item_in_place(
		field_item,
		Rect2(280.0, 80.0, 155.0, 50.0),
		item_context,
		1.0 / 60.0
	)
	_expect(_get_events(item_state).size() == 1, "sustained field-item attraction must not re-emit")


func _verify_active_item_production_paths() -> void:
	var neural_state := _new_perk_state(["neural_helmet"])
	var neural_registry := FakeRegistry.new(neural_state)
	var target := DynamicHolder.new()
	_expect(
		ActiveItemAipillActions.new().activate(
			target,
			neural_registry,
			FakeAipillStateApplier.new(),
			FakeEffectFeedback.new()
		),
		"production AIPill activation should succeed"
	)
	_expect(_single_event_kind(neural_state) == "aipill_activated", "AIPill state application should emit once")

	var wall_state := _new_perk_state(["master"])
	var wall_registry := FakeRegistry.new(wall_state)
	var particles: Array[Dictionary] = []
	_expect(
		ActiveItemBrickWallActions.new().activate(
			DynamicHolder.new(),
			FakeOwner.new(),
			wall_registry,
			false,
			particles,
			FakeBrickGeometry.new(),
			FakeBrickInstallation.new(),
			FakeBrickParticles.new(),
			FakeBrickStateApplier.new(),
			FakeEffectFeedback.new()
		),
		"production brick-wall installation should start"
	)
	_expect(_single_event_kind(wall_state) == "brick_wall_installation_started", "brick installation should emit once")
	_expect(particles.size() == 1, "brick installation should create its production particle receipt")


func _verify_bonus_spawn_production_paths() -> void:
	var lucky_state := _new_perk_state(["lucky_coin"])
	var lucky_registry := FakeRegistry.new(lucky_state)
	var portals := FakeSpawnPortals.new()
	var queued: bool = bool(ActiveItemFieldSpawnQueue.new().call(
		"_queue_lucky_coin_bonus_after_portal",
		lucky_registry,
		1000,
		Vector2(380.0, 300.0),
		false,
		FakeOwner.new(),
		FakeSpawnPool.new(),
		FakeFieldMotion.new(),
		portals,
		null
	))
	_expect(queued and portals.queued == 1, "production lucky bonus should reach the portal queue")
	_expect(_single_event_kind(lucky_state) == "bonus_item_spawn_queued", "queued lucky bonus should emit once")

	var star_state := _new_perk_state(["star_detector"])
	var star_runtime := FakeBonusRuntime.new()
	var star_registry := FakeRegistry.new(star_state)
	_expect(
		StarpointBonusDropPolicy.roll_star_detector_bonus_drop_count(
			{"mythic_item_runtime": star_runtime, "registry": star_registry}
		) == 1,
		"production star-detector bonus should return one extra Muhon"
	)
	_expect(_single_event_kind(star_state) == "bonus_muhon_spawned", "extra Muhon should emit once")
	star_runtime.count = 0
	_expect(
		StarpointBonusDropPolicy.roll_star_detector_bonus_drop_count(
			{"mythic_item_runtime": star_runtime, "registry": star_registry}
		) == 0,
		"zero bonus should remain a no-op"
	)
	_expect(_get_events(star_state).size() == 1, "zero star bonus must not emit")


func _verify_sustained_mythic_production_paths() -> void:
	var previous_conversion_flag := PerkConversionFlags.is_enabled()
	PerkConversionFlags.debug_set_enabled(true)
	var runtime := FakeConvertedRuntime.new()

	var soul_state := _new_perk_state(["soul_burst"])
	var soul_registry := FakeRegistry.new(soul_state)
	runtime.runtime_perk_state_ref = soul_state
	var soul_result: Dictionary = MythicItemSoulBurstRuntime.new().try_consume_dash(
		runtime,
		500.0,
		Vector2(380.0, 700.0),
		1.0,
		soul_registry
	)
	_expect(bool(soul_result.get("activated", false)), "production soul-burst dash should activate")
	_expect(_single_event_kind(soul_state) == "full_dash_started", "soul-burst start should emit once")
	var soul_serial: int = _latest_serial(soul_state)
	MythicItemSoulBurstRuntime.new().update_runtime(runtime, 1.0)
	_expect(_latest_serial(soul_state) == soul_serial, "soul-burst duration updates must not re-emit")

	var venom_state := _new_perk_state(["venom_mist_gauntlet"])
	var venom_registry := FakeRegistry.new(venom_state)
	runtime.runtime_perk_state_ref = venom_state
	var venom := MythicItemVenomMistRuntime.new()
	venom.start_field(runtime, Vector2(380.0, 250.0), venom_registry)
	_expect(_single_event_kind(venom_state) == "poison_mist_created", "poison mist creation should emit once")
	var venom_serial: int = _latest_serial(venom_state)
	venom.update_runtime(runtime, null, venom_registry, 1.0)
	_expect(_latest_serial(venom_state) == venom_serial, "poison-mist duration updates must not re-emit")

	PerkConversionFlags.debug_set_enabled(previous_conversion_flag)


func _verify_battery_deferred_stage_entry_path() -> void:
	var previous_conversion_flag := PerkConversionFlags.is_enabled()
	PerkConversionFlags.debug_set_enabled(true)
	var perk_state := _new_perk_state(["battery"])
	var controller := FakeTransitionController.new()
	var active_item_runtime := FakeTransitionActiveItemRuntime.new()
	var mythic_runtime := BatteryTransitionRuntime.new(perk_state)
	var registry := FakeRegistry.new(perk_state, {
		"battle_update_context": FakeTransitionContextBuilder.new(),
		"match_flow_controller": controller,
		"battle_scene_match_reset_result_applier": FakeTransitionResultApplier.new(),
		"active_item_runtime": active_item_runtime,
		"mythic_item_runtime": mythic_runtime,
	})
	var owner := FakeTransitionOwner.new()
	var driver := BattleSceneMatchFlowDriver.new()
	driver.reset_for_stage_transition(owner, registry, Callable(), Callable())
	_expect(is_equal_approx(owner.special_gauge, 60.0), "Battery stage entry should apply the real Lv.1 25% gauge preservation")
	_expect(
		perk_state.get_runtime_perk_hud_deferred_activation_count() == 1,
		"an actually applied Battery preservation should latch once at stage entry"
	)
	_expect(_get_events(perk_state).is_empty(), "stage entry should defer the burst until the slot HUD is drawn")

	var drawer := BattleSceneDrawer.new(true) # Enabled renderer fixture; product gate is off.
	var strip_renderer := FakeHudStripRenderer.new()
	drawer.hud_strip_renderer = strip_renderer
	var canvas := Node2D.new()
	drawer._draw_perk_hud_strip(
		canvas,
		registry,
		Vector2(1280.0, 750.0),
		{"game_offset": Vector2(260.0, 0.0), "game_size": Vector2(760.0, 750.0)}
	)
	_expect(strip_renderer.draw_calls == 1, "the Battery receipt should be consumed from the actual first HUD draw path")
	_expect(_get_events(perk_state).size() == 1, "the first slot HUD frame should emit exactly one deferred Battery burst")
	_expect(_single_event_kind(perk_state) == "stage_gauge_preserved", "the deferred Battery burst should retain its event kind")
	_expect(
		perk_state.get_runtime_perk_hud_deferred_activation_count() == 0,
		"the first slot HUD frame should consume the Battery latch"
	)

	drawer._draw_perk_hud_strip(
		canvas,
		registry,
		Vector2(1280.0, 750.0),
		{"game_offset": Vector2(260.0, 0.0), "game_size": Vector2(760.0, 750.0)}
	)
	driver.handle_round_restart(registry, "fixture", Callable())
	drawer._draw_perk_hud_strip(
		canvas,
		registry,
		Vector2(1280.0, 750.0),
		{"game_offset": Vector2(260.0, 0.0), "game_size": Vector2(760.0, 750.0)}
	)
	driver.reset_for_continue(owner, registry, Callable(), Callable())
	drawer._draw_perk_hud_strip(
		canvas,
		registry,
		Vector2(1280.0, 750.0),
		{"game_offset": Vector2(260.0, 0.0), "game_size": Vector2(760.0, 750.0)}
	)
	_expect(controller.round_restart_calls == 1, "the fixture should traverse the production round-restart path")
	_expect(_get_events(perk_state).size() == 1, "redraw, round restart, and continue reentry must not duplicate the Battery burst")

	var no_op_state := _new_perk_state(["battery"])
	_expect(
		no_op_state.latch_runtime_perk_hud_deferred_activation(
			"battery",
			"stale_fixture"
		),
		"the no-op fixture should begin with a stale deferred latch"
	)
	var no_op_registry := FakeRegistry.new(no_op_state, {
		"battle_update_context": FakeTransitionContextBuilder.new(),
		"match_flow_controller": FakeTransitionController.new(),
		"battle_scene_match_reset_result_applier": FakeTransitionResultApplier.new(),
		"active_item_runtime": FakeTransitionActiveItemRuntime.new(),
		"mythic_item_runtime": BatteryTransitionRuntime.new(no_op_state),
	})
	var no_op_owner := FakeTransitionOwner.new()
	no_op_owner.special_gauge = 3.0
	driver.reset_for_stage_transition(no_op_owner, no_op_registry, Callable(), Callable())
	_expect(is_zero_approx(no_op_owner.special_gauge), "a floored zero-gauge Battery result should remain a no-op")
	_expect(
		no_op_state.get_runtime_perk_hud_deferred_activation_count() == 0,
		"a new stage transition should clear the stale latch without relatching a no-op"
	)
	drawer._draw_perk_hud_strip(
		canvas,
		no_op_registry,
		Vector2(1280.0, 750.0),
		{"game_offset": Vector2(260.0, 0.0), "game_size": Vector2(760.0, 750.0)}
	)
	_expect(_get_events(no_op_state).is_empty(), "an owned but zero-effect Battery transition must not emit")

	var unowned_state := _new_perk_state(["dash_acceleration"])
	var unowned_registry := FakeRegistry.new(unowned_state, {
		"battle_update_context": FakeTransitionContextBuilder.new(),
		"match_flow_controller": FakeTransitionController.new(),
		"battle_scene_match_reset_result_applier": FakeTransitionResultApplier.new(),
		"active_item_runtime": FakeTransitionActiveItemRuntime.new(),
		"mythic_item_runtime": BatteryTransitionRuntime.new(unowned_state),
	})
	var unowned_owner := FakeTransitionOwner.new()
	driver.reset_for_stage_transition(unowned_owner, unowned_registry, Callable(), Callable())
	drawer._draw_perk_hud_strip(
		canvas,
		unowned_registry,
		Vector2(1280.0, 750.0),
		{"game_offset": Vector2(260.0, 0.0), "game_size": Vector2(760.0, 750.0)}
	)
	_expect(is_zero_approx(unowned_owner.special_gauge), "unowned Battery should preserve no gauge")
	_expect(
		unowned_state.get_runtime_perk_hud_deferred_activation_count() == 0,
		"unowned Battery must not latch"
	)
	_expect(_get_events(unowned_state).is_empty(), "unowned Battery must not emit on a visible HUD draw")
	canvas.free()
	drawer = null
	PerkConversionFlags.debug_set_enabled(previous_conversion_flag)


func _new_perk_state(source_ids: Array) -> Object:
	var perk_state := RecordingPerkState.new()
	for source_id_value: Variant in source_ids:
		perk_state.runtime_skill_levels[str(source_id_value)] = 1
	return perk_state


func _get_events(perk_state: Object) -> Array:
	return perk_state.get_runtime_perk_hud_activation_snapshot().get("events", [])


func _latest_serial(perk_state: Object) -> int:
	return int(perk_state.get_runtime_perk_hud_activation_snapshot().get("latest_serial", 0))


func _single_event_kind(perk_state: Object) -> String:
	var events := _get_events(perk_state)
	_expect(events.size() == 1, "fixture should retain exactly one activation event")
	if events.size() != 1:
		return ""
	return str(events[0].get("event_kind", ""))


func _find_seed_for_pct(chance_pct: float, should_pass: bool) -> int:
	for candidate: int in range(1, 10000):
		seed(candidate)
		var passes := randf() < chance_pct / 100.0
		if passes == should_pass:
			return candidate
	return -1


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
