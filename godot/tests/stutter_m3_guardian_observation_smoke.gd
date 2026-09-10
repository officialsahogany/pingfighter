extends SceneTree

const Counts := preload("res://scripts/core/battle_perf_guardian_counters.gd")
const Fixture := preload("res://tools/stutter_m3_loadout_fixture.gd")
var failures := 0
var checks := 0


func _init() -> void:
	Counts.arm("orosha")
	Counts.observe("orosha", false, true)
	_check(Counts.update_calls == 1 and Counts.summoned_calls == 0 and Counts.visible_calls == 0, "owned/stowed/visible flag alone is not summoned evidence")
	_check(Counts.snapshot().active_pet_id == "", "stowed guardian cannot claim active pet id")
	Counts.observe("orosha", true, true)
	_check(Counts.summoned_calls == 1 and Counts.visible_calls == 1 and Counts.wrong_pet_calls == 0, "actual matching summon observed")
	Counts.observe("maribo", true, true)
	_check(Counts.wrong_pet_calls == 1, "wrong summoned guardian rejected")
	Counts.arm("")
	Counts.observe("orosha", true, true)
	_check(Counts.wrong_pet_calls == 1, "unplanned guardian contaminates control")
	Counts.arm("orosha")
	_check(Counts.update_calls == 0 and Counts.summoned_calls == 0, "measurement boundary resets preparation observations")
	var fixture := Fixture.new()
	_check(not fixture.install(null, null, "invalid", "", ""), "invalid factorial arm rejected before injection")
	fixture = Fixture.new()
	_check(not fixture.install(null, null, "G", "res://missing_m3_source.log", ""), "missing canonical log rejected")
	var parsed: Variant = JSON.parse_string('[{"id":"example","count":1}]')
	_check(Fixture.same_source_value(parsed, [{"id": "example", "count": 1}]), "JSON numeric representation preserves exact production count")
	_check(not Fixture.same_source_value(parsed, [{"id": "example", "count": 2}]), "different numeric count rejected")
	_check(not Fixture.same_source_value(parsed, [{"id": "example", "count": "1"}]), "numeric string rejected")
	_check(not Fixture.same_source_value(parsed, [{"id": "example"}]), "missing field rejected")
	_check(not Fixture.same_source_value([1, 2], [2.0, 1.0]), "array ordering preserved")
	print("stutter_m3_guardian_observation_smoke: checks=%d failures=%d" % [checks, failures])
	if failures == 0:
		print("stutter_m3_guardian_observation_smoke: ok")
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)
