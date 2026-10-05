extends SceneTree

const State := preload("res://scripts/stages/stage7/stage7_akamu_state.gd")
const Fixture := preload("res://tests/support/stage7_wide_mobile_fixture.gd")
# 2026-09-25 묵선: 바람 기운·각성 입자 팔레트(표시 전용)가 바뀌어 스냅숏 해시만 갱신했다. 팔레트 크기가 같아 난수 소비는
# 그대로다(EXPECTED_RNG 불변으로 확인).
# 2026-10-05 묵선 바람 방어막을 몸 그림 중심에 놓아 오라 중심·각성 폭발 입자 위치만 (0, +12) 바뀌었다
# (HEAD 상태와 키 경로별 비교로 확인, 난수 소비 불변 = EXPECTED_RNG 그대로).
const EXPECTED := "a7bd919cce5855af3cee18f305746541c0c81a354e791e8ca26a9e2d07ee3745"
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
