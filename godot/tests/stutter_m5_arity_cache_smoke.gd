extends SceneTree

const Arity := preload("res://scripts/core/method_arity_cache.gd")
const Jetpack := preload("res://scripts/characters/viper_jetpack_state.gd")
const Chaos := preload("res://scripts/characters/viper_skill_chaos_spear_ball_motion_runtime.gd")
const Shield := preload("res://scripts/characters/smasher_shield_kiting_state.gd")
const Wheel := preload("res://scripts/characters/smasher_wheel_state.gd")
const Router := preload("res://scripts/characters/viper_skill_runtime_action_router.gd")
const Applier := preload("res://scripts/core/battle_scene_actor_update_result_applier.gd")
const Perks := preload("res://scripts/characters/runtime_perk_state.gd")

class OneArg:
	extends RefCounted
	var total := 0
	func award_gold(amount: int) -> int:
		total += amount
		return total

class ThreeArgs:
	extends RefCounted
	var total := 0
	var received: Dictionary = {}
	func award_gold(amount: int, context: Dictionary = {}, deps: Dictionary = {}) -> int:
		total += amount
		received = {"context": context, "deps": deps}
		return total

class Inherited:
	extends ThreeArgs

var _failures: Array[String] = []


func _init() -> void:
	Arity.enabled = OS.get_environment("STUTTER_M5_REVERSE_ARITY") != "1"
	Arity.clear()
	var context := {"selected_character_type": "viper", "probe": 71}
	var deps := {"probe": 93}
	var one := OneArg.new()
	var three := ThreeArgs.new()
	for adapter: Object in [Jetpack.new(), Chaos.new(), Shield.new(), Wheel.new(), Router.new(), Applier.new()]:
		for _repeat in range(3):
			var one_before: int = one.total
			var three_before: int = three.total
			_expect(int(adapter._call_award_gold(one, 7, context, deps)) == one_before + 7, "one-argument award dispatch")
			_expect(int(adapter._call_award_gold(three, 7, context, deps)) == three_before + 7, "three-argument award dispatch")
			_expect(three.received == {"context": context, "deps": deps}, "context/deps survive every production adapter")
	_expect(Arity.get_scan_count() == 2, "six adapters must share exactly two script/method misses; got %d" % Arity.get_scan_count())
	var another := ThreeArgs.new()
	_expect(Arity.accepts_arg_count(another, "award_gold", 3), "same-script new instance")
	_expect(Arity.get_scan_count() == 2, "new instance must reuse metadata")
	var inherited := Inherited.new()
	_expect(Arity.accepts_arg_count(inherited, "award_gold", 3), "inherited method metadata")
	_expect(not Arity.accepts_arg_count(three, "award_gold", 4), "maximum declared argument count")
	_expect(not Arity.accepts_arg_count(three, "missing", 0), "cache missing method")
	_expect(not Arity.accepts_arg_count(three, "missing", -1), "missing remains false for negative count")
	_expect(not Arity.accepts_arg_count(null, "award_gold", 1), "null target")
	var native := RefCounted.new()
	_expect(Arity.accepts_arg_count(native, "get_reference_count", 0), "native-only schema")
	_expect(not Arity.accepts_arg_count(native, "get_reference_count", 1), "native-only maximum arity")
	var swapped: Object = OneArg.new()
	_expect(not Arity.accepts_arg_count(swapped, "award_gold", 3), "old script before replacement")
	swapped.set_script(ThreeArgs)
	_expect(Arity.accepts_arg_count(swapped, "award_gold", 3), "script replacement must miss the old schema")
	var scans: int = Arity.get_scan_count()
	Arity.invalidate_script(three.get_script())
	_expect(Arity.accepts_arg_count(three, "award_gold", 3), "explicit script reload invalidation")
	_expect(Arity.get_scan_count() == scans + 1, "invalidated script must be queried again")
	_verify_air_strike(context)
	_verify_production_perk_target(context)
	Arity.clear()
	if _failures.is_empty():
		print("stutter_m5_arity_cache_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_air_strike(context: Dictionary) -> void:
	var jet := Jetpack.new()
	var perk := ThreeArgs.new()
	var deps := {"runtime_perk_state": perk}
	jet.offset_y = -150.0
	var result: Dictionary = jet.apply_air_strike_post_hit(Vector2(100, -20), 0.0, 25.0, context, deps)
	_expect(perk.total == Jetpack.AIR_STRIKE_GOLD, "real airborne hit awards gold")
	_expect(perk.received["context"] == context, "real hit preserves award context")
	_expect(result["ball_vel"] == Vector2(100, -20) * Jetpack.HIT_SPEED_MULTIPLIER, "air strike velocity parity")
	_expect(float(result["special_gauge"]) > 25.0, "air strike gauge parity")
	_expect(jet.air_strike_flash_timer > 0.0, "air strike feedback remains active")
	jet.offset_y = 0.0
	result = jet.apply_air_strike_post_hit(Vector2(100, -20), 0.0, 25.0, context, deps)
	_expect(perk.total == Jetpack.AIR_STRIKE_GOLD, "grounded reverse leg awards no gold")
	_expect(result["ball_vel"] == Vector2(100, -20), "grounded reverse leg preserves velocity")
	perk.received.clear()
	deps.clear()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _verify_production_perk_target(context: Dictionary) -> void:
	var perk := Perks.new()
	Arity.clear()
	var expected := 0
	for adapter: Object in [Jetpack.new(), Chaos.new(), Shield.new(), Wheel.new(), Router.new(), Applier.new()]:
		expected += 7
		_expect(int(adapter._call_award_gold(perk, 7, context, {})) == expected, "all adapters dispatch the real RuntimePerkState award")
	_expect(perk.gold_from_perks == 42, "real perk owner receives all six awards")
	_expect(Arity.get_scan_count() == 1, "real perk script metadata is queried once across all adapters")
