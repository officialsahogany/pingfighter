extends SceneTree

const ActiveItemEffectController := preload(
	"res://scripts/items/active_item_effect_controller.gd"
)
const ActiveItemFieldSpawnController := preload(
	"res://scripts/items/active_item_field_spawn_controller.gd"
)
const ActiveItemSlotController := preload(
	"res://scripts/items/active_item_slot_controller.gd"
)
const MythicItemAutoDefenseRuntime := preload(
	"res://scripts/items/mythic_item_auto_defense_runtime.gd"
)
const MythicItemRagnarokRuntime := preload(
	"res://scripts/items/mythic_item_ragnarok_runtime.gd"
)
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const PlayerMovementState := preload("res://scripts/characters/player_movement_state.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const SmasherDashState := preload("res://scripts/characters/smasher_dash_state.gd")
const SmasherPlayerController := preload(
	"res://scripts/characters/smasher_player_controller.gd"
)


class FakeOwner:
	extends RefCounted

	var current_stage := 1
	var arena_mode_enabled := false
	var equipment_slots: Dictionary = {}
	var passive_item_inventory: Array = []
	var passive_item_slots: Dictionary = {}
	var equipped_passive_items: Dictionary = {}
	var mythic_item_state: Dictionary = {}
	var accessory_slot_count := 4
	var active_item_slots: Array = []
	var special_gauge := 0.0
	var special_gauge_max := 500.0
	var selected_character_type := "smasher"
	var player_pos := Vector2(300.0, 700.0)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var player_paddle_scale := 1.0
	var runtime_paddle_scale := 1.0
	var ball_pos := Vector2(380.0, 360.0)
	var ball_vel := Vector2(4.0, -5.0)
	var player_collision_cooldown := 0.0
	var boss_collision_cooldown := 0.0
	var sensor_equipped := false
	var sensor_enabled := false
	var sensor_ready := false
	var sensor_cooldown_sec := 0.0
	var sensor_cooldown_remaining_sec := 0.0
	var sensor_cooldown_progress := 0.0
	var sensor_auto_dash_effect_active := false
	var sensor_last_dash_direction := 0.0
	var sensor_context: Dictionary = {}
	var values: Dictionary = {}

	func _get(property: StringName) -> Variant:
		return values.get(String(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		values[String(property)] = value
		return true

	func queue_redraw() -> void:
		pass

	func request_battle_redraw() -> void:
		pass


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


class FakeWeaponController:
	extends RefCounted

	func get_weapons() -> Array:
		return ["pistol"]


class FakeInputReader:
	extends RefCounted

	func get_snapshot() -> Dictionary:
		return {
			"down_pressed": false,
			"left_pressed": false,
			"right_pressed": false,
			"action_pressed": false,
			"direction": 0.0,
		}


class FakeRoundState:
	extends RefCounted

	var waiting_for_serve := false

	func is_waiting_for_serve() -> bool:
		return waiting_for_serve


class FakeAudio:
	extends RefCounted

	var dash_start_calls := 0

	func play_dash_start(_is_half: bool) -> void:
		dash_start_calls += 1

	func stop_dash_delay() -> void:
		pass


class FakeFeedback:
	extends RefCounted

	func set_screen_shake(_amount: float, _intensity: float) -> void:
		pass

	func max_screen_shake(_amount: float, _intensity: float) -> void:
		pass


class FakeComboState:
	extends RefCounted

	func start_dash_combo_grace() -> void:
		pass

	func clear_effects() -> void:
		pass


class FakePoseidonRuntime:
	extends RefCounted

	func try_trigger_vortex(
		_runtime: Object,
		_owner: Object,
		_registry: Object,
		_direction: float,
		_constants: Dictionary
	) -> bool:
		return false


class SensorRuntimeHarness:
	extends RefCounted

	var helper: Object = MythicItemAutoDefenseRuntime.new()
	var runtime_perk_state_ref: Object
	var equipped_items: Dictionary = {}
	var sensor_enabled := true
	var sensor_cooldown_timer_frames := 0.0
	var sensor_auto_dash_recharge_timer_frames := 0.0
	var sensor_auto_dash_tokens := 0
	var sensor_auto_dash_token_max := 0
	var sensor_last_dash_direction := 0.0
	var sensor_auto_dash_effect_timer_frames := 0.0
	var sensor_auto_dash_center := Vector2.ZERO
	var poseidon_runtime: Object = FakePoseidonRuntime.new()

	func _init(perk_state: Object) -> void:
		runtime_perk_state_ref = perk_state

	func get_converted_perk_effect_level(perk_id: String) -> int:
		return int(runtime_perk_state_ref.get_converted_perk_effect_level(perk_id))

	func is_sensor_auto_dash_ready() -> bool:
		return bool(helper.is_sensor_auto_dash_ready(self))

	func get_sensor_cooldown_frames() -> float:
		return float(helper.get_sensor_cooldown_frames(self))

	func build_sensor_auto_dash_request(
		player_pos: Vector2,
		config: Dictionary,
		deps: Dictionary = {}
	) -> Dictionary:
		return helper.build_sensor_auto_dash_request(self, player_pos, config, deps)

	func notify_sensor_auto_dash_started(
		player_center: Vector2,
		direction: float,
		deps: Dictionary = {}
	) -> void:
		helper.notify_sensor_auto_dash_started(self, player_center, direction, deps, {})

	func _get_dict(value: Variant) -> Dictionary:
		return value if value is Dictionary else {}

	func _get_vector2(value: Variant) -> Vector2:
		return value if value is Vector2 else Vector2.ZERO

	func _safe_owner_get(owner: Object, key: String, fallback: Variant) -> Variant:
		if owner == null:
			return fallback
		var value: Variant = owner.get(key)
		return fallback if value == null else value

	func _sync_owner(_owner: Object, _registry: Object = null) -> void:
		pass


class FakeRagnarokAudioRouter:
	extends RefCounted

	var shot_count := 0

	func play_ragnarok_shot_audio(_runtime: Object, _registry: Object) -> void:
		shot_count += 1

	func apply_ragnarok_feedback(
		_runtime: Object,
		_deps: Dictionary,
		_amount: float,
		_intensity: float
	) -> void:
		pass


class RagnarokRuntimeHarness:
	extends RefCounted

	var runtime_perk_state_ref: Object
	var ragnarok_stun_ball_active := false
	var ragnarok_stun_attempted_this_rally := false
	var ragnarok_original_speed := 0.0
	var ragnarok_first_shot_speed := 0.0
	var ragnarok_ball_started_msec := -1000000
	var audio_router: Object = FakeRagnarokAudioRouter.new()

	func _init(perk_state: Object) -> void:
		runtime_perk_state_ref = perk_state

	func get_converted_perk_effect_level(perk_id: String) -> int:
		return int(runtime_perk_state_ref.get_converted_perk_effect_level(perk_id))

	func _get_dict(value: Variant) -> Dictionary:
		return value if value is Dictionary else {}


class FakeSpawnQueue:
	extends RefCounted

	var should_queue := true
	var call_count := 0

	func queue_item_after_portal(
		_owner: Object,
		_registry: Object,
		_spawn_pool: Object,
		_field_item_motion: Object,
		_spawn_portals: Object,
		_perf_logger: Object = null
	) -> bool:
		call_count += 1
		return should_queue


class FakeEffectiveOnlyPerkState:
	extends RefCounted

	var notify_attempt_count := 0
	var accepted_events: Array = []

	func get_item_spawn_delay_msec(base_delay_msec: int) -> int:
		return maxi(1, int(round(float(base_delay_msec) * 0.85)))

	func notify_runtime_perk_activated(
		_perk_id: String,
		_event_kind: String = "",
		_metadata: Dictionary = {}
	) -> bool:
		notify_attempt_count += 1
		return false

	func get_runtime_perk_hud_activation_snapshot() -> Dictionary:
		return {"events": accepted_events}


var _effect_controller: Object = null


func _init() -> void:
	_verify_actual_item_success_order()
	_verify_item_negative_legs()
	_verify_all_caffeine_success_seams()
	_verify_item_luck_causal_receipt()
	_verify_sensor_conversion_activation_hook()
	_verify_ragnarok_conversion_activation_hook()
	print("feedback16_t3_runtime_perk_activation_hooks_smoke: ok")
	quit(0)


func _verify_actual_item_success_order() -> void:
	var perk_state := RuntimePerkState.new()
	perk_state.runtime_skill_levels = {
		"item_caffeine": 2,
		"item_gauge_mastery": 1,
		"item_recycle": 5,
	}
	perk_state.item_perk_level_bonus = 20
	var owner := FakeOwner.new()
	owner.active_item_slots = [_build_item("vitamin_pill")]
	var registry := FakeRegistry.new(perk_state)
	var recycle_chance: float = perk_state.get_active_item_recycle_chance()
	var success_seed := _find_seed_for_roll(recycle_chance, true)
	_expect(success_seed >= 0, "fixture should find a deterministic successful recycle seed")
	seed(success_seed)
	_effect_controller = ActiveItemEffectController.new()
	var slot_controller := ActiveItemSlotController.new()
	_expect(
		slot_controller.use_slot(
			0,
			owner,
			registry,
			false,
			Callable(self, "_activate_vitamin_item")
		),
		"actual active-item use should succeed"
	)
	_expect(owner.active_item_slots.size() == 1, "successful recycle should retain the slot")
	_expect(owner.special_gauge > 0.0, "actual item use should apply gauge mastery")
	var events: Array = perk_state.get_runtime_perk_hud_activation_snapshot().get("events", [])
	_expect(events.size() == 3, "one successful use should retain all three same-frame activation receipts")
	if events.size() != 3:
		return
	_expect(str(events[0].get("perk_id", "")) == "item_caffeine", "duration extension should be first at the applied-effect seam")
	_expect(str(events[1].get("perk_id", "")) == "item_gauge_mastery", "post-effect gauge increase should be second")
	_expect(str(events[2].get("perk_id", "")) == "item_recycle", "retained slot should be recorded only after recycle success")
	_expect(int(events[0].get("serial", 0)) == 1 and int(events[2].get("serial", 0)) == 3, "same-frame activation serials must preserve production order")


func _verify_item_negative_legs() -> void:
	var capped_state := RuntimePerkState.new()
	capped_state.runtime_skill_levels = {"item_gauge_mastery": 1}
	var capped_owner := FakeOwner.new()
	capped_owner.special_gauge = capped_owner.special_gauge_max
	capped_owner.active_item_slots = [_build_item("plain")]
	_expect(
		ActiveItemSlotController.new().use_slot(
			0,
			capped_owner,
			FakeRegistry.new(capped_state),
			false,
			Callable(self, "_apply_success")
		),
		"max-gauge fixture item should still apply"
	)
	_expect(
		_get_events(capped_state).is_empty(),
		"a post-clamp max-gauge no-op must not emit gauge mastery"
	)

	var no_recycle_state := RuntimePerkState.new()
	no_recycle_state.runtime_skill_levels = {"item_recycle": 5}
	no_recycle_state.item_perk_level_bonus = 20
	var no_recycle_owner := FakeOwner.new()
	var excluded_item := _build_item("boomerang")
	excluded_item["no_recycle"] = true
	no_recycle_owner.active_item_slots = [excluded_item]
	var success_seed := _find_seed_for_roll(
		no_recycle_state.get_active_item_recycle_chance(),
		true
	)
	seed(success_seed)
	_expect(
		ActiveItemSlotController.new().use_slot(
			0,
			no_recycle_owner,
			FakeRegistry.new(no_recycle_state),
			false,
			Callable(self, "_apply_success")
		),
		"no-recycle fixture item should still apply"
	)
	_expect(no_recycle_owner.active_item_slots.is_empty(), "no_recycle item must be consumed")
	_expect(_get_events(no_recycle_state).is_empty(), "no_recycle exclusion must not emit recycle activation")

	var roll_fail_state := RuntimePerkState.new()
	roll_fail_state.runtime_skill_levels = {"item_recycle": 1}
	var roll_fail_owner := FakeOwner.new()
	roll_fail_owner.active_item_slots = [_build_item("banana")]
	var failure_seed := _find_seed_for_roll(
		roll_fail_state.get_active_item_recycle_chance(),
		false
	)
	_expect(failure_seed >= 0, "fixture should find a deterministic failed recycle seed")
	seed(failure_seed)
	_expect(
		ActiveItemSlotController.new().use_slot(
			0,
			roll_fail_owner,
			FakeRegistry.new(roll_fail_state),
			false,
			Callable(self, "_apply_success")
		),
		"roll-fail fixture item should still apply"
	)
	_expect(roll_fail_owner.active_item_slots.is_empty(), "failed recycle roll should consume the item")
	_expect(_get_events(roll_fail_state).is_empty(), "failed recycle roll must not emit activation")

	var rejected_state := RuntimePerkState.new()
	rejected_state.runtime_skill_levels = {
		"item_caffeine": 1,
		"item_gauge_mastery": 1,
		"item_recycle": 1,
	}
	var rejected_owner := FakeOwner.new()
	rejected_owner.active_item_slots = [_build_item("vitamin_pill")]
	_expect(
		not ActiveItemSlotController.new().use_slot(
			0,
			rejected_owner,
			FakeRegistry.new(rejected_state),
			false,
			Callable(self, "_apply_failure")
		),
		"failed item effect must reject the slot use"
	)
	_expect(_get_events(rejected_state).is_empty(), "failed item effect must emit no activation receipts")


func _verify_all_caffeine_success_seams() -> void:
	var perk_state := RuntimePerkState.new()
	perk_state.runtime_skill_levels = {"item_caffeine": 2}
	var registry := FakeRegistry.new(
		perk_state,
		{"commando_weapon_controller": FakeWeaponController.new()}
	)
	var owner := FakeOwner.new()
	var controllers: Array = []
	for _index in range(7):
		controllers.append(ActiveItemEffectController.new())
	_expect(controllers[0].activate_vitamin_pill(owner, registry), "caffeine Vitamin Drink seam should succeed")
	_expect(controllers[1].activate_long_boost(owner, registry), "caffeine Giant Potion seam should succeed")
	_expect(controllers[2].activate_strange_vial(owner, registry), "caffeine Strange Vial seam should succeed")
	_expect(controllers[3].activate_magnet_field(owner, registry), "caffeine Magnet Field seam should succeed")
	_expect(controllers[4].activate_holy_barrier(owner, registry), "caffeine Holy Barrier seam should succeed")
	_expect(controllers[5].activate_dash_boost(owner, registry), "caffeine Dash Boost seam should succeed")
	_expect(
		controllers[6].activate_doping_potion({"duration": 480.0}, owner, registry),
		"caffeine Doping Potion seam should succeed"
	)
	var events := _get_events(perk_state)
	var expected_ids := [
		"vitamin_pill",
		"long_boost",
		"strange_vial",
		"magnet_field",
		"holy_barrier",
		"dash_boost",
		"doping_potion",
	]
	_expect(events.size() == expected_ids.size(), "all seven actual caffeine seams should emit exactly once")
	for event_index in range(expected_ids.size()):
		var event: Dictionary = events[event_index]
		_expect(str(event.get("perk_id", "")) == "item_caffeine", "each extended duration should retain caffeine identity")
		_expect(
			str(Dictionary(event.get("metadata", {})).get("active_item_id", ""))
			== str(expected_ids[event_index]),
			"caffeine event order should match the seven actual success seams"
		)
	_expect(
		not controllers[0].activate_vitamin_pill(owner, registry),
		"already-active Vitamin Drink should reject a duplicate application"
	)
	_expect(_get_events(perk_state).size() == 7, "rejected caffeine application must not emit")

	var base_state := RuntimePerkState.new()
	var base_registry := FakeRegistry.new(base_state)
	_expect(
		ActiveItemEffectController.new().activate_dash_boost(owner, base_registry),
		"base-duration Dash Boost should still activate"
	)
	_expect(_get_events(base_state).is_empty(), "multiplier 1.0 without raw caffeine must not emit")


func _verify_item_luck_causal_receipt() -> void:
	var accelerated_state := RuntimePerkState.new()
	accelerated_state.runtime_skill_levels = {"item_luck": 1}
	var accelerated_queue := FakeSpawnQueue.new()
	var accelerated := _build_spawn_controller(accelerated_queue, true)
	accelerated.call(
		"_update_spawn_timer",
		FakeOwner.new(),
		FakeRegistry.new(accelerated_state)
	)
	_expect(accelerated_queue.call_count == 1, "accelerated due window should reach the actual portal queue")
	var accelerated_events := _get_events(accelerated_state)
	_expect(accelerated_events.size() == 1, "successful item-luck accelerated queue should emit once")
	_expect(str(accelerated_events[0].get("perk_id", "")) == "item_luck", "accelerated queue should retain item_luck identity")

	var natural_state := RuntimePerkState.new()
	natural_state.runtime_skill_levels = {"item_luck": 1}
	var natural_queue := FakeSpawnQueue.new()
	var natural := _build_spawn_controller(natural_queue, false)
	natural.call("_update_spawn_timer", FakeOwner.new(), FakeRegistry.new(natural_state))
	_expect(natural_queue.call_count == 1, "elapsed base delay should still queue naturally")
	_expect(_get_events(natural_state).is_empty(), "elapsed base-delay spawn must not be misreported as item luck")

	var failed_queue_state := RuntimePerkState.new()
	failed_queue_state.runtime_skill_levels = {"item_luck": 1}
	var failed_queue := FakeSpawnQueue.new()
	failed_queue.should_queue = false
	var queue_failure := _build_spawn_controller(failed_queue, true)
	queue_failure.call("_update_spawn_timer", FakeOwner.new(), FakeRegistry.new(failed_queue_state))
	_expect(failed_queue.call_count == 1, "queue-failure fixture should reach the queue seam")
	_expect(_get_events(failed_queue_state).is_empty(), "failed portal queue must not emit item luck")

	var blocked_state := RuntimePerkState.new()
	blocked_state.runtime_skill_levels = {"item_luck": 1}
	var blocked_queue := FakeSpawnQueue.new()
	var blocked := _build_spawn_controller(blocked_queue, true)
	var blocked_owner := FakeOwner.new()
	blocked_owner.current_stage = 50
	blocked.call("_update_spawn_timer", blocked_owner, FakeRegistry.new(blocked_state))
	_expect(blocked_queue.call_count == 0, "blocked stage must not reach the portal queue")
	_expect(_get_events(blocked_state).is_empty(), "blocked spawn must not emit item luck")

	var effective_only_state := FakeEffectiveOnlyPerkState.new()
	var effective_only_queue := FakeSpawnQueue.new()
	var effective_only := _build_spawn_controller(effective_only_queue, true)
	effective_only.call(
		"_update_spawn_timer",
		FakeOwner.new(),
		FakeRegistry.new(effective_only_state)
	)
	_expect(effective_only_queue.call_count == 1, "effective-only fixture should reach the successful queue")
	_expect(effective_only_state.notify_attempt_count == 1, "causal queue should ask the authoritative notifier once")
	_expect(
		effective_only_state.accepted_events.is_empty(),
		"effective-only ownership cannot turn a rejected authoritative notification into an event"
	)


func _verify_sensor_conversion_activation_hook() -> void:
	var previous_flag := PerkConversionFlags.is_enabled()
	PerkConversionFlags.debug_set_enabled(true)
	var perk_state := RuntimePerkState.new()
	perk_state.runtime_skill_levels = {"sensor": 1}
	var runtime := SensorRuntimeHarness.new(perk_state)
	var owner := FakeOwner.new()
	var dash_state := SmasherDashState.new()
	dash_state.reset_full(1)
	dash_state.token_state.dash_tokens = 0
	dash_state.token_state.dash_charge_timer = 220.0
	var audio := FakeAudio.new()
	var feedback := FakeFeedback.new()
	var registry := FakeRegistry.new(perk_state, {
		"mythic_item_runtime": runtime,
		"smasher_dash_state": dash_state,
		"game_audio": audio,
		"battle_feedback_state": feedback,
	})
	var round_state := FakeRoundState.new()
	var deps := {
		"owner": owner,
		"registry": registry,
		"input_reader": FakeInputReader.new(),
		"dash_state": dash_state,
		"movement_state": PlayerMovementState.new(),
		"mythic_item_runtime": runtime,
		"round_state": round_state,
		"audio": audio,
		"feedback": feedback,
		"combo_state": FakeComboState.new(),
	}
	var config := {
		"selected_character_type": "smasher",
		"special_gauge": 100.0,
		"ball_active": true,
		"ball_pos": Vector2(50.0, 610.0),
		"ball_vel": Vector2(-6.0, 8.0),
		"height": 750.0,
		"width": 760.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"paddle_width": owner.player_paddle_width,
		"paddle_height": owner.player_paddle_height,
	}
	var controller := SmasherPlayerController.new()
	round_state.waiting_for_serve = true
	var blocked_result: Dictionary = controller.call(
		"_try_sensor_auto_dash",
		owner.player_pos,
		0.0,
		config,
		deps
	)
	_expect(not bool(blocked_result.get("activated", false)), "serve-wait should reject conversion-ON sensor dash")
	_expect(_get_events(perk_state).is_empty(), "blocked sensor request must not emit")

	round_state.waiting_for_serve = false
	var success_result: Dictionary = controller.call(
		"_try_sensor_auto_dash",
		owner.player_pos,
		0.0,
		config,
		deps
	)
	_expect(bool(success_result.get("activated", false)), "conversion-ON production sensor path should start an actual dash")
	var events := _get_events(perk_state)
	_expect(events.size() == 1, "actual sensor dash should emit exactly once")
	_expect(str(events[0].get("perk_id", "")) == "sensor", "sensor receipt should retain its source id")
	_expect(str(events[0].get("event_kind", "")) == "auto_dash_started", "sensor receipt should be post-start")

	var cooldown_result: Dictionary = controller.call(
		"_try_sensor_auto_dash",
		owner.player_pos,
		0.0,
		config,
		deps
	)
	_expect(not bool(cooldown_result.get("activated", false)), "spent sensor token should reject the immediate retry")
	_expect(_get_events(perk_state).size() == 1, "cooldown/token-rejected sensor retry must not emit")
	PerkConversionFlags.debug_set_enabled(previous_flag)


func _verify_ragnarok_conversion_activation_hook() -> void:
	var previous_flag := PerkConversionFlags.is_enabled()
	PerkConversionFlags.debug_set_enabled(true)
	var success_state := RuntimePerkState.new()
	success_state.runtime_skill_levels = {"ragnarok_hammer": 1}
	var success_registry := FakeRegistry.new(success_state)
	var success_runtime := RagnarokRuntimeHarness.new(success_state)
	var ragnarok_helper := MythicItemRagnarokRuntime.new()
	var trigger_chance: float = ragnarok_helper.get_trigger_chance(success_runtime) / 100.0
	var success_seed := _find_seed_for_roll(trigger_chance, true)
	_expect(success_seed >= 0, "fixture should find a deterministic successful Ragnarok seed")
	seed(success_seed)
	var success_result: Dictionary = ragnarok_helper.try_apply_player_hit(
		success_runtime,
		Vector2(0.0, -10.0),
		100.0,
		{"registry": success_registry},
		{}
	)
	_expect(bool(success_result.get("activated", false)), "conversion-ON production Ragnarok hit should arm a stun ball")
	var success_events := _get_events(success_state)
	_expect(success_events.size() == 1, "actual armed Ragnarok ball should emit exactly once")
	_expect(str(success_events[0].get("perk_id", "")) == "ragnarok_hammer", "Ragnarok receipt should retain its source id")
	_expect(str(success_events[0].get("event_kind", "")) == "stun_shot_armed", "Ragnarok receipt should be post-arm")

	var gauge_state := RuntimePerkState.new()
	gauge_state.runtime_skill_levels = {"ragnarok_hammer": 1}
	var gauge_registry := FakeRegistry.new(gauge_state)
	var gauge_runtime := RagnarokRuntimeHarness.new(gauge_state)
	var gauge_result: Dictionary = ragnarok_helper.try_apply_player_hit(
		gauge_runtime,
		Vector2(0.0, -10.0),
		0.0,
		{"registry": gauge_registry},
		{}
	)
	_expect(not bool(gauge_result.get("activated", false)), "insufficient gauge must reject Ragnarok")
	_expect(_get_events(gauge_state).is_empty(), "insufficient-gauge Ragnarok must emit no receipt")

	var roll_state := RuntimePerkState.new()
	roll_state.runtime_skill_levels = {"ragnarok_hammer": 1}
	var roll_registry := FakeRegistry.new(roll_state)
	var roll_runtime := RagnarokRuntimeHarness.new(roll_state)
	var failure_seed := _find_seed_for_roll(trigger_chance, false)
	_expect(failure_seed >= 0, "fixture should find a deterministic rejected Ragnarok seed")
	seed(failure_seed)
	var roll_result: Dictionary = ragnarok_helper.try_apply_player_hit(
		roll_runtime,
		Vector2(0.0, -10.0),
		100.0,
		{"registry": roll_registry},
		{}
	)
	_expect(not bool(roll_result.get("activated", false)), "failed chance roll must reject Ragnarok")
	_expect(_get_events(roll_state).is_empty(), "failed Ragnarok chance roll must emit no receipt")
	PerkConversionFlags.debug_set_enabled(previous_flag)


func _build_spawn_controller(queue: Object, accelerated_window: bool) -> Object:
	var controller := ActiveItemFieldSpawnController.new()
	controller.spawn_queue = queue
	var now_msec := maxi(10, Time.get_ticks_msec())
	var elapsed_msec := maxi(8, now_msec - 1)
	controller.spawn_scheduler.next_item_spawn_delay_msec = (
		elapsed_msec + maxi(4, int(round(float(elapsed_msec) * 0.10)))
		if accelerated_window
		else maxi(1, elapsed_msec - 2)
	)
	controller.spawn_scheduler.last_item_spawn_msec = maxi(1, now_msec - elapsed_msec)
	return controller


func _build_item(item_id: String) -> Dictionary:
	return {
		"name": item_id,
		"effect": item_id,
		"display_name": item_id,
		"cooldown_msec": 0,
		"consumable": true,
		"no_global_cooldown": true,
	}


func _activate_vitamin_item(_item_data: Dictionary, owner: Object, registry: Object) -> bool:
	return bool(_effect_controller.activate_vitamin_pill(owner, registry))


func _apply_success(_item_data: Dictionary, _owner: Object, _registry: Object) -> bool:
	return true


func _apply_failure(_item_data: Dictionary, _owner: Object, _registry: Object) -> bool:
	return false


func _get_events(perk_state: Object) -> Array:
	return perk_state.get_runtime_perk_hud_activation_snapshot().get("events", [])


func _find_seed_for_roll(chance: float, should_pass: bool) -> int:
	for candidate in range(1, 10000):
		seed(candidate)
		var passes := randf() < chance
		if passes == should_pass:
			return candidate
	return -1


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
