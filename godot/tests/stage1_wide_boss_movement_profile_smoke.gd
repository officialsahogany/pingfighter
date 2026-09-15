extends SceneTree

const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Builder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const KEYS := ["boss_max_speed", "boss_movement_accel", "boss_movement_decel", "boss_movement_max_speed"]
var _failures: Array[String] = []

func _init() -> void:
	var owner := Fixture.SelectionOwner.new()
	var builder := Builder.new()
	owner.set("current_stage", 1)
	owner.set("stage1_boss_variant", "dalji")
	owner.set("playfield_width", 760.0)
	var legacy := builder.build_context(owner, null)
	var expected := [6.3175, 0.798 * 1.5, 0.798 * 1.5, 6.3175 * 1.5]
	for i in range(KEYS.size()):
		_expect(var_to_bytes(legacy[KEYS[i]]) == var_to_bytes(expected[i]), "760 original float bytes " + KEYS[i])
	for stage in [1, 2, 6]:
		for league in ["junior", "champion", "limit", "mythic"]:
			owner.set("current_stage", stage)
			owner.set("ai_mode", league)
			owner.set("playfield_width", 760.0)
			var narrow := builder.build_context(owner, null)
			owner.set("playfield_width", 1334.0)
			var wide := builder.build_context(owner, null)
			_expect(wide.boss_wide_movement_scale == 1334.0 / 760.0, "profile publishes width ratio")
			for key in KEYS:
				_expect(is_equal_approx(wide[key], narrow[key] * 1334.0 / 760.0), "wide profile " + key)
			for key in narrow:
				if str(key).begins_with("boss_dash_"):
					_expect(var_to_bytes(wide[key]) == var_to_bytes(narrow[key]), "dash unchanged " + str(key))
	# The existing reachability simulation delegates to the same resolver/context;
	# production dash urgency/cover reads boss_max_speed, never a new local scale.
	print("PW2_REV1_PROFILE legacy=", expected, " wide_scale=", Policy.get_boss_movement_scale(1334.0))
	_finish()

func _expect(value: bool, message: String) -> void:
	if not value:
		_failures.append(message)

func _finish() -> void:
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("stage1_wide_boss_movement_profile_smoke: ok")
	quit(0 if _failures.is_empty() else 1)
