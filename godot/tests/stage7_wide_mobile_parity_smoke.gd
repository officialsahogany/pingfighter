extends SceneTree

const State := preload("res://scripts/stages/stage7/stage7_akamu_state.gd")
const Fixture := preload("res://tests/support/stage7_wide_mobile_fixture.gd")
const EXPECTED := "36230c983a4bd9aba7b234a1899ac19ffe6d89c2815c7e089cc8e3df8cfc2954"
const EXPECTED_RNG := -1387193619824545880

func _init() -> void:
	var baseline := OS.get_environment("PW9_STAGE7_BASELINE") == "1"
	var state: Object = load("res://.godot/pw9_stage7/baseline_sources/stage7_akamu_state.gd").new() if baseline else State.new()
	var result := Fixture.sample(state)
	print("PW9_STAGE7_MOBILE ", JSON.stringify(result))
	var passed: bool = baseline or (result.sha256 == EXPECTED and result.rng == EXPECTED_RNG)
	if passed:
		print("stage7_wide_mobile_parity_smoke: ok baseline=", baseline)
	else:
		push_error("Stage 7 mobile snapshot/RNG differs from 440806ef8")
	quit(0 if passed else 1)
