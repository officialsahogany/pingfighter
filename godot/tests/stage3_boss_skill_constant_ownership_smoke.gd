extends SceneTree

const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const Stage3BossSkillState := preload("res://scripts/stages/stage3/stage3_boss_skill_state.gd")
const Stage3CurseChestState := preload("res://scripts/stages/stage3/stage3_curse_chest_state.gd")
const Stage3KuromiAwakeningState := preload("res://scripts/stages/stage3/stage3_kuromi_awakening_state.gd")
const Stage3KuromiEatingState := preload("res://scripts/stages/stage3/stage3_kuromi_eating_state.gd")
const Stage3PrismBurstState := preload("res://scripts/stages/stage3/stage3_prism_burst_state.gd")
const Stage3PsychoballState := preload("res://scripts/stages/stage3/stage3_psychoball_state.gd")
const Stage3StarpointState := preload("res://scripts/stages/stage3/stage3_starpoint_state.gd")
const Stage3TailWhipGeometry := preload("res://scripts/stages/stage3/stage3_tail_whip_geometry.gd")
const Stage3TailWhipState := preload("res://scripts/stages/stage3/stage3_tail_whip_state.gd")
const Stage3TearShowerState := preload("res://scripts/stages/stage3/stage3_tear_shower_state.gd")

const HOST_PATH := "res://scripts/stages/stage3/stage3_boss_skill_state.gd"
const EXPECTED_HOST_CONSTANTS := [
	"STAGE_ID",
	"BOSS_GAUGE_MAX",
	"BOSS_GAUGE_GAIN_ON_HIT",
]

var _failures: Array[String] = []


func _init() -> void:
	_verify_exact_host_constant_boundary()
	_verify_focused_owner_constants()

	if _failures.is_empty():
		print("stage3_boss_skill_constant_ownership_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_exact_host_constant_boundary() -> void:
	var host_source := FileAccess.get_file_as_string(HOST_PATH)
	var constant_pattern := RegEx.new()
	constant_pattern.compile("(?m)^const ([A-Z][A-Z0-9_]+) :?=")
	var actual_names: Array[String] = []
	for match_result in constant_pattern.search_all(host_source):
		actual_names.append(match_result.get_string(1))
	_expect(
		actual_names == EXPECTED_HOST_CONSTANTS,
		"Stage 3 host should retain only runtime-owned constants; got %s" % str(actual_names)
	)
	_expect(Stage3BossSkillState.STAGE_ID == 3, "host should retain its stage route identity")
	_expect(is_equal_approx(Stage3BossSkillState.BOSS_GAUGE_MAX, 500.0), "host should retain its public gauge scale")
	_expect(is_zero_approx(Stage3BossSkillState.BOSS_GAUGE_GAIN_ON_HIT), "host should retain the disabled boss-hit gauge policy")


func _verify_focused_owner_constants() -> void:
	_expect(is_equal_approx(Stage3TearShowerState.COOLDOWN_SEC, 25.0), "Tear owner should retain its cooldown constant")
	_expect(is_equal_approx(Stage3CurseChestState.COOLDOWN_SEC, 35.0), "Curse owner should retain its cooldown constant")
	_expect(is_equal_approx(Stage3PsychoballState.COOLDOWN_SEC, 70.0), "Psychoball owner should retain its cooldown constant")
	_expect(Stage3TailWhipState.POINT_COUNT <= 24, "Tail owner should retain the reduced live point budget")
	# 2026-07-31 7점제 재보정으로 2 -> 3. 절대값 단언은 룰 개편 때마다 갱신해야
	# 하므로, 값 자체보다 "매치 대비 비중이 유지되는가"를 같이 본다.
	_expect(Stage3KuromiAwakeningState.AWAKEN_SCORE == 3, "awakening owner should retain its score threshold")
	_expect(
		Stage3KuromiAwakeningState.AWAKEN_SCORE < MatchScoreState.WIN_GOAL,
		"the awakening threshold must stay reachable before a regular win ends the match"
	)
	_expect(is_equal_approx(Stage3KuromiEatingState.RELEASE_FRAMES, 190.0), "eating owner should retain its release frame")
	_expect(is_equal_approx(Stage3KuromiEatingState.SPIT_SOUND_LEAD_FRAMES, 18.0), "eating owner should retain its spit SFX lead frame")
	_expect(Stage3TailWhipGeometry.TAIL_POINT_COUNT == 24, "tail geometry owner should retain its point count")
	_expect(Stage3PrismBurstState.STRONG_MIN_COUNT == 18, "Prism owner should retain its strong burst minimum")
	_expect(Stage3PrismBurstState.MAX_PARTICLES == 60, "Prism owner should retain its particle cap")
	_expect(Stage3StarpointState.MAX_STAGE3_STARPOINT_DROPS == 10, "Starpoint owner should retain its drop cap")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
