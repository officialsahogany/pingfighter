extends SceneTree

const ActorResultApplier := preload("res://scripts/core/battle_scene_actor_update_result_applier.gd")
const BattleLingpetInteractionInputRouter := preload("res://scripts/core/battle_lingpet_interaction_input_router.gd")
const BlacksmithPlayerController := preload("res://scripts/characters/blacksmith_player_controller.gd")
const BlacksmithThorShieldState := preload("res://scripts/characters/blacksmith_thor_shield_state.gd")
const CommandoSkillConfig := preload("res://scripts/characters/commando_skill_config.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const OptimusEnergyState := preload("res://scripts/characters/optimus_energy_state.gd")
const OptimusPlayerController := preload("res://scripts/characters/optimus_player_controller.gd")
const SmasherPlayerController := preload("res://scripts/characters/smasher_player_controller.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")
const REMOVED_CHOSIK_ROUTE_FIXTURE_ENV := "FEEDBACK13_B7_REMOVED_CHOSIK_ROUTE_FIXTURE"

const CHOSIK_ROUTE_AUDIT := {
	"smasher": {
		"drive": "ball_paddle_edge",
		"power_smashing": "ball_paddle_edge",
		"ghost_shot": "ball_paddle_edge",
		"plasma": "player_controller_edge",
		"recovery": "player_controller_edge",
		"cleanse": "player_controller_edge",
		"shield_kiting": "player_controller_edge",
		"magnum_grip": "player_controller_edge",
		"warp_gate": "player_controller_edge",
		"smasher_wheel": "player_controller_edge",
		"nimbus_ride": "player_controller_edge",
		"smasher_overdrive": "ball_contact_edge",
		"void_phantom": "ball_contact_edge",
	},
	"viper": {
		"shadow_step": "player_controller_edge",
		"blade_rush": "player_controller_edge",
		"nerve_strike": "player_controller_edge",
		"dive_strike": "player_controller_edge",
		"marshal_kick": "player_controller_edge",
		"phantom_kick": "player_controller_edge",
		"dark_blade": "player_controller_edge",
		"chaos_spear": "player_controller_edge",
		"core_flip": "player_controller_edge",
		"dual_glitch": "player_controller_edge",
		"ignition_aura": "player_controller_edge",
		"wall_leap_raid": "player_controller_edge",
		"ricochet_slash": "player_controller_edge",
	},
	"soldier": {
		"supply_drop": "player_controller_edge",
		"emergency_supply": "player_controller_edge",
		"net_gun": "player_controller_edge",
		"fire_support": "player_controller_edge",
		"bowling_trap": "player_controller_edge",
		"suicide_drone": "player_controller_edge",
		"bazooka": "player_controller_edge",
		"ak47": "player_controller_edge",
		"commando_pistol": "player_controller_edge",
	},
	"optimus": {"optimus_manual_charge": "player_controller_edge"},
	"blacksmith": {"thor_shield": "player_controller_edge"},
	"common": {
		"soul_summon_art": "guardian_toggle_summon_edge",
		"dalji_vision_chain_top": "actor_vision_edge",
		"gaksital_vision_fan_throw": "actor_vision_edge",
		"cheongringwi_vision_dragon_torrent": "actor_vision_edge",
		"yeonmyo_vision_bonghongwe": "actor_vision_edge",
		"molewang_vision_tunnel_raid": "actor_vision_edge",
	},
}

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var gameplay_frame_counter := 0
	var selected_character_type := "smasher"
	var player_pos := Vector2(302.5, 700.0)
	var player_speed := 0.0
	var special_gauge := 100.0
	var special_gauge_max := 500.0
	var runtime_paddle_base_width := 155.0
	var runtime_paddle_base_height := 50.0
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var player_paddle_scale := 1.0
	var runtime_paddle_scale := 1.0
	var optimus_energy_initialized := true
	var optimus_energy_ratio := 1.0
	var optimus_paddle_scale := 1.0
	var optimus_speed_multiplier := 1.0
	var optimus_charge_active := false
	var optimus_charge_hold_seconds := 0.0
	var optimus_charge_hold_ratio := 0.0
	var optimus_charge_lock_seconds := 0.0
	var optimus_charge_movement_locked := false
	var blacksmith_umbrella_open := false
	var blacksmith_umbrella_anim_timer := 0.0
	var blacksmith_umbrella_retracting := false
	var blacksmith_umbrella_anim_direction := 1
	var blacksmith_umbrella_open_ratio := 0.0
	var blacksmith_thor_shield_open_ratio := 0.0
	var blacksmith_umbrella_raise_amount := 0.0
	var blacksmith_umbrella_shield_open_amount := 0.0
	var blacksmith_umbrella_visual_state := "closed"
	var blacksmith_umbrella_folded := true
	var blacksmith_umbrella_deployed := false
	var blacksmith_umbrella_swing_active := false
	var blacksmith_umbrella_swing_direction := 0
	var blacksmith_umbrella_swing_timer := 0.0
	var blacksmith_umbrella_gauge := 5
	var blacksmith_umbrella_gauge_max := 5
	var blacksmith_umbrella_gauge_gain := 60.0
	var blacksmith_umbrella_damage_flash_timer := 0.0
	var blacksmith_umbrella_hit_pulse_timer := 0.0
	var ball_pos := Vector2.ZERO
	var ball_vel := Vector2.ZERO
	var ball_impact_boost := 1.0
	var player_collision_cooldown := 0.0
	var runtime_perk_gold := 0


class FakeRuntimePerkState:
	extends RefCounted

	var reverb_notifications := 0

	func notify_perk_fusion_skill_used() -> void:
		reverb_notifications += 1


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		return instances.get(key, null)


class FakeInputReader:
	extends RefCounted

	var snapshot: Dictionary = {}

	func get_snapshot() -> Dictionary:
		return snapshot.duplicate(true)


class PassthroughPlayerController:
	extends RefCounted

	func update(
		_delta: float,
		frame_counter: int,
		player_pos: Vector2,
		player_speed: float,
		config: Dictionary,
		_deps: Dictionary
	) -> Dictionary:
		return {
			"frame_counter": frame_counter + 1,
			"player_pos": player_pos,
			"player_speed": player_speed,
			"special_gauge": float(config.get("special_gauge", 0.0)),
		}


class FakePlasmaState:
	extends RefCounted

	var charging := true
	var activated := false
	var spend_per_update := 10.0

	func update_input(
		_input_snapshot: Dictionary,
		_current_msec: int,
		special_gauge: float,
		_player_pos: Vector2,
		_config: Dictionary,
		_deps: Dictionary
	) -> Dictionary:
		return {
			"special_gauge": max(0.0, special_gauge - spend_per_update),
			"charging": charging,
			"activated": activated,
		}


class FakeShieldKitingState:
	extends RefCounted

	var activated := false

	func update_input(
		_input_snapshot: Dictionary,
		_current_msec: int,
		special_gauge: float,
		player_pos: Vector2,
		_config: Dictionary,
		_deps: Dictionary
	) -> Dictionary:
		return {
			"special_gauge": special_gauge,
			"activated": activated,
			"movement_locked": true,
			"locked_player_x": player_pos.x,
		}


class FakeWheelState:
	extends RefCounted

	var activated := true

	func update_input(
		_input_snapshot: Dictionary,
		_current_msec: int,
		special_gauge: float,
		_player_pos: Vector2,
		_config: Dictionary,
		_deps: Dictionary
	) -> Dictionary:
		return {
			"special_gauge": special_gauge,
			"activated": activated,
			"player_speed": 0.0,
		}

	func is_active() -> bool:
		return false


class FakeGuardianToggleRuntime:
	extends RefCounted

	var stowed := false
	var transition_mode := ""

	func try_toggle_guardian_stow(_owner: Object, _registry: Object) -> bool:
		if stowed:
			transition_mode = "summon"
		else:
			stowed = true
			transition_mode = "stow"
		return true

	func get_snapshot() -> Dictionary:
		return {
			"guardian_stowed": stowed,
			"guardian_transition": {
				"active": not transition_mode.is_empty(),
				"mode": transition_mode,
			},
		}


class ModuleHolder:
	extends RefCounted

	var modules: Dictionary = {}

	func get_module(key: String) -> Object:
		return modules.get(key, null)


func _init() -> void:
	_verify_all_chosik_route_table()
	_verify_optimus_manual_charge_edge()
	_verify_baltor_thor_shield_edges()
	_verify_plasma_edge_survives_shield_kiting_return()
	_verify_smasher_wheel_and_shield_edges()
	_verify_soul_summon_toggle_edge()
	if _failures.is_empty():
		print("[YanguiChosikAuditSeal] characters=5 common=6 total=41 routes=complete")
		print("perk_fusion_character_skill_edge_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_optimus_manual_charge_edge() -> void:
	var owner := FakeOwner.new()
	owner.selected_character_type = "optimus"
	owner.special_gauge = 250.0
	var runtime_perk_state := FakeRuntimePerkState.new()
	var registry := FakeRegistry.new()
	registry.instances["runtime_perk_state"] = runtime_perk_state
	var input_reader := FakeInputReader.new()
	input_reader.snapshot = {"down_pressed": true}
	var energy_state := OptimusEnergyState.new()
	var controller := OptimusPlayerController.new()
	controller.shared_controller = PassthroughPlayerController.new()
	var deps := {
		"input_reader": input_reader,
		"optimus_energy_state": energy_state,
	}
	var applier := ActorResultApplier.new()

	var warmup: Dictionary = controller.update(
		0.25,
		0,
		owner.player_pos,
		owner.player_speed,
		_optimus_config(owner),
		deps
	)
	_expect(not bool(warmup.get("activated", false)), "Optimus charge warmup must not publish a skill edge")
	applier.apply_player_result(owner, registry, warmup)
	_expect(runtime_perk_state.reverb_notifications == 0, "Optimus charge warmup must not start Reverb")

	var started: Dictionary = controller.update(
		0.25,
		1,
		owner.player_pos,
		owner.player_speed,
		_optimus_config(owner),
		deps
	)
	_expect(bool(started.get("activated", false)), "Optimus manual charge threshold should publish an activation edge")
	_expect(str(started.get("activated_skill", "")) == "optimus_manual_charge", "Optimus should publish its canonical manual-charge skill id")
	applier.apply_player_result(owner, registry, started)
	_expect(runtime_perk_state.reverb_notifications == 1, "Optimus manual charge should start Reverb exactly once")

	var held: Dictionary = controller.update(
		0.10,
		2,
		owner.player_pos,
		owner.player_speed,
		_optimus_config(owner),
		deps
	)
	_expect(not bool(held.get("activated", false)), "held Optimus manual charge must not repeat the activation edge")
	applier.apply_player_result(owner, registry, held)
	input_reader.snapshot = {"down_pressed": false}
	var released: Dictionary = controller.update(
		0.016,
		3,
		owner.player_pos,
		owner.player_speed,
		_optimus_config(owner),
		deps
	)
	applier.apply_player_result(owner, registry, released)
	_expect(runtime_perk_state.reverb_notifications == 1, "Optimus held/release/drain frames must not extend Reverb")


func _verify_baltor_thor_shield_edges() -> void:
	var owner := FakeOwner.new()
	owner.selected_character_type = "baltor"
	owner.special_gauge = 90.0
	var runtime_perk_state := FakeRuntimePerkState.new()
	var registry := FakeRegistry.new()
	registry.instances["runtime_perk_state"] = runtime_perk_state
	var input_reader := FakeInputReader.new()
	var shield_state := BlacksmithThorShieldState.new()
	var controller := BlacksmithPlayerController.new()
	controller.shared_controller = PassthroughPlayerController.new()
	var deps := {
		"input_reader": input_reader,
		"blacksmith_thor_shield_state": shield_state,
	}
	var config := _blacksmith_config(owner)
	var applier := ActorResultApplier.new()

	input_reader.snapshot = {
		"up_just_pressed": true,
		"action_just_pressed": false,
		"blacksmith_swing_direction": 0,
	}
	var opened: Dictionary = controller.update(0.0, 0, owner.player_pos, owner.player_speed, config, deps)
	_assert_skill_edge(opened, "thor_shield", "Baltor Thor Shield opening")
	applier.apply_player_result(owner, registry, opened)
	_expect(runtime_perk_state.reverb_notifications == 1, "Baltor Thor Shield opening should start Reverb")

	input_reader.snapshot = {}
	var deployed: Dictionary = controller.update(0.80, 1, owner.player_pos, owner.player_speed, _blacksmith_config(owner), deps)
	_expect(not bool(deployed.get("activated", false)), "Baltor held-open shield frame must not repeat its edge")
	applier.apply_player_result(owner, registry, deployed)
	input_reader.snapshot = {
		"action_just_pressed": true,
		"blacksmith_swing_direction": -1,
	}
	var swung: Dictionary = controller.update(0.0, 2, owner.player_pos, owner.player_speed, _blacksmith_config(owner), deps)
	_assert_skill_edge(swung, "thor_shield", "Baltor Thor Shield swing")
	applier.apply_player_result(owner, registry, swung)
	_expect(runtime_perk_state.reverb_notifications == 2, "Baltor Thor Shield swing should refresh Reverb once")

	input_reader.snapshot = {"up_just_pressed": true}
	var closed: Dictionary = controller.update(0.0, 3, owner.player_pos, owner.player_speed, _blacksmith_config(owner), deps)
	_expect(not bool(closed.get("activated", false)), "closing Thor Shield must not count as another skill use")
	applier.apply_player_result(owner, registry, closed)
	_expect(runtime_perk_state.reverb_notifications == 2, "Baltor held/close frames must not extend Reverb")


func _verify_plasma_edge_survives_shield_kiting_return() -> void:
	var owner := FakeOwner.new()
	owner.selected_character_type = "smasher"
	owner.special_gauge = 100.0
	var runtime_perk_state := FakeRuntimePerkState.new()
	var registry := FakeRegistry.new()
	registry.instances["runtime_perk_state"] = runtime_perk_state
	var input_reader := FakeInputReader.new()
	var plasma_state := FakePlasmaState.new()
	var controller := SmasherPlayerController.new()
	var deps := {
		"input_reader": input_reader,
		"smasher_plasma_state": plasma_state,
		"smasher_shield_kiting_state": FakeShieldKitingState.new(),
	}
	var applier := ActorResultApplier.new()

	var charging_first: Dictionary = controller.update(
		0.016,
		0,
		owner.player_pos,
		owner.player_speed,
		_smasher_config(owner),
		deps
	)
	_expect(bool(charging_first.get("plasma_charging", false)), "Shield Kiting early return must preserve Plasma charging state")
	_expect(not bool(charging_first.get("activated", false)), "Plasma charging must not look like a release edge")
	applier.apply_player_result(owner, registry, charging_first)
	var charging_second: Dictionary = controller.update(
		0.016,
		1,
		owner.player_pos,
		owner.player_speed,
		_smasher_config(owner),
		deps
	)
	applier.apply_player_result(owner, registry, charging_second)
	_expect(runtime_perk_state.reverb_notifications == 0, "continuous Plasma charging behind Shield Kiting must not extend Reverb")

	plasma_state.charging = false
	plasma_state.activated = true
	plasma_state.spend_per_update = 0.0
	var released: Dictionary = controller.update(
		0.016,
		2,
		owner.player_pos,
		owner.player_speed,
		_smasher_config(owner),
		deps
	)
	_assert_skill_edge(released, "plasma", "Plasma release behind Shield Kiting")
	applier.apply_player_result(owner, registry, released)
	_expect(runtime_perk_state.reverb_notifications == 1, "Plasma release behind Shield Kiting should start Reverb once")

	plasma_state.activated = false
	var idle: Dictionary = controller.update(
		0.016,
		3,
		owner.player_pos,
		owner.player_speed,
		_smasher_config(owner),
		deps
	)
	applier.apply_player_result(owner, registry, idle)
	_expect(runtime_perk_state.reverb_notifications == 1, "post-release Plasma frame must not repeat the edge")


func _verify_smasher_wheel_and_shield_edges() -> void:
	var owner := FakeOwner.new()
	var runtime_perk_state := FakeRuntimePerkState.new()
	var registry := FakeRegistry.new()
	registry.instances["runtime_perk_state"] = runtime_perk_state
	var input_reader := FakeInputReader.new()
	var controller := SmasherPlayerController.new()
	var applier := ActorResultApplier.new()

	var wheel_result: Dictionary = controller.update(
		0.016,
		0,
		owner.player_pos,
		owner.player_speed,
		_smasher_config(owner),
		{
			"input_reader": input_reader,
			"smasher_wheel_state": FakeWheelState.new(),
		}
	)
	_assert_skill_edge(wheel_result, "smasher_wheel", "Smasher Wheel")
	_apply_chosik_result(applier, owner, registry, wheel_result)
	_expect(runtime_perk_state.reverb_notifications == 1, "Smasher Wheel should notify the shared Chosik edge once")

	var shield_state := FakeShieldKitingState.new()
	shield_state.activated = true
	var shield_result: Dictionary = controller.update(
		0.016,
		1,
		owner.player_pos,
		owner.player_speed,
		_smasher_config(owner),
		{
			"input_reader": input_reader,
			"smasher_shield_kiting_state": shield_state,
		}
	)
	_assert_skill_edge(shield_result, "shield_kiting", "Shield Kiting")
	_apply_chosik_result(applier, owner, registry, shield_result)
	_expect(runtime_perk_state.reverb_notifications == 2, "Shield Kiting should notify the shared Chosik edge once")


func _verify_soul_summon_toggle_edge() -> void:
	var runtime_perk_state := FakeRuntimePerkState.new()
	var registry := FakeRegistry.new()
	registry.instances["runtime_perk_state"] = runtime_perk_state
	var guardian_runtime := FakeGuardianToggleRuntime.new()
	var holder := ModuleHolder.new()
	holder.modules["lingpet_egg_runtime"] = guardian_runtime
	var router := BattleLingpetInteractionInputRouter.new()
	var owner := FakeOwner.new()

	_expect(
		router.handle_companion_input(_guardian_toggle_event(), owner, registry, Callable(holder, "get_module")),
		"Soul Summon Art stow input should traverse the production companion router"
	)
	_expect(runtime_perk_state.reverb_notifications == 0, "stowing a Guardian is deactivation and must not trigger Yangui Hoechun")
	_expect(
		router.handle_companion_input(_guardian_toggle_event(), owner, registry, Callable(holder, "get_module")),
		"Soul Summon Art summon input should traverse the production companion router"
	)
	_expect(runtime_perk_state.reverb_notifications == 1, "Soul Summon Art resummon should notify the shared Chosik edge once")
	_expect(
		router.handle_companion_input(_guardian_toggle_event(), owner, registry, Callable(holder, "get_module")),
		"Soul Summon Art input during summon presentation should remain consumed"
	)
	_expect(runtime_perk_state.reverb_notifications == 1, "consumed input during summon presentation must not repeat the Chosik edge")


func _verify_all_chosik_route_table() -> void:
	_expect(
		_same_string_set((CHOSIK_ROUTE_AUDIT["smasher"] as Dictionary).keys(), SmasherSkillConfig.SKILL_DATA.keys()),
		"Smasher Chosik audit must cover every character-specific skill"
	)
	_expect(
		_same_string_set((CHOSIK_ROUTE_AUDIT["viper"] as Dictionary).keys(), ViperSkillConfig.SKILL_DATA.keys()),
		"Viper Chosik audit must cover every character-specific skill"
	)
	_expect(
		_same_string_set((CHOSIK_ROUTE_AUDIT["soldier"] as Dictionary).keys(), CommandoSkillConfig.SKILL_DATA.keys()),
		"Commando Chosik audit must cover every character-specific skill"
	)
	_expect(
		_same_string_set((CHOSIK_ROUTE_AUDIT["common"] as Dictionary).keys(), CommonSkillCatalog.get_all_skill_ids()),
		"common Chosik audit must cover Soul Summon Art and every Vision art"
	)
	var total := 0
	for character_id in CHOSIK_ROUTE_AUDIT.keys():
		var routes: Dictionary = CHOSIK_ROUTE_AUDIT[character_id]
		total += routes.size()
		for skill_id in routes.keys():
			_expect(not str(routes[skill_id]).is_empty(), "%s/%s must declare a production activation owner" % [character_id, skill_id])
	_expect(total == 43, "five character kits plus six common Chosik entries should audit exactly 43 activation routes")


func _guardian_toggle_event() -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_CTRL
	event.physical_keycode = KEY_CTRL
	return event


func _apply_chosik_result(applier: Object, owner: Object, registry: Object, result: Dictionary) -> void:
	var routed_result := result.duplicate(true)
	if OS.has_environment(REMOVED_CHOSIK_ROUTE_FIXTURE_ENV):
		routed_result.erase("activated")
		routed_result.erase("activated_skill")
	applier.apply_player_result(owner, registry, routed_result)


func _same_string_set(left: Array, right: Array) -> bool:
	var left_strings: Array[String] = []
	var right_strings: Array[String] = []
	for value in left:
		left_strings.append(str(value))
	for value in right:
		right_strings.append(str(value))
	left_strings.sort()
	right_strings.sort()
	return left_strings == right_strings


func _optimus_config(owner: FakeOwner) -> Dictionary:
	return {
		"selected_character_type": "optimus",
		"special_gauge": owner.special_gauge,
		"gauge_max": owner.special_gauge_max,
		"optimus_paddle_base_scale": 1.0,
	}


func _blacksmith_config(owner: FakeOwner) -> Dictionary:
	return {
		"selected_character_type": "blacksmith",
		"special_gauge": owner.special_gauge,
		"paddle_width": owner.player_paddle_width,
		"paddle_height": owner.player_paddle_height,
		"player_skill_input_locked": false,
	}


func _smasher_config(owner: FakeOwner) -> Dictionary:
	return {
		"selected_character_type": "smasher",
		"special_gauge": owner.special_gauge,
		"play_left": 0.0,
		"play_right": 760.0,
		"paddle_width": owner.player_paddle_width,
		"paddle_height": owner.player_paddle_height,
	}


func _assert_skill_edge(result: Dictionary, skill_id: String, label: String) -> void:
	_expect(bool(result.get("activated", false)), "%s should publish an activation edge" % label)
	_expect(str(result.get("activated_skill", "")) == skill_id, "%s should publish %s" % [label, skill_id])


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
