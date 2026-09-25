extends SceneTree

const State := preload("res://scripts/stages/stage7/stage7_akamu_state.gd")
const Fixture := preload("res://tests/support/stage7_wide_mobile_fixture.gd")
# 2026-09-25 묵선: 바람 기운·각성 입자 팔레트(표시 전용)가 바뀌어 스냅숏 해시만 갱신했다. 팔레트 크기가 같아 난수 소비는
# 그대로다(EXPECTED_RNG 불변으로 확인).
const EXPECTED := "4c55a561cef5c6358d3171b1af6764d9e6b555d48e989488e525a994d21b8af8"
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
