extends SceneTree

# 탑 영구 기록(tower_ascent_records.cfg)의 캐릭터·리그 신원 씰 (사용자 2026-09-24).
# - 저장소: 실린 신원이 층 도달·일반 클리어·진엔딩 기록에 디스크까지 남고, 잘못된 값은 버리며,
#   같은 이벤트 재기록은 신원이 달라도 충돌이 아니고, load() 는 신원을 지우지 않는다.
# - 신원 관문: 트리의 current_scene 인 전투 씬만 신원을 준다. RefCounted·트리 밖·다른 씬·null
#   소유자는 빈 신원이라 테스트 런이 캐릭터별 통계에 섞이지 않는다.
# - 생산 경로: ensure_run_started(실제 씬)가 신원을 싣고, 픽스처·null 소유자는 지우지 않으며,
#   resolve_defeat 정산의 floor_reached 기록에 신원이 남고, _reset_runtime_state 가 비운다.
# 사용자 세이브 보호: 실제 씬 흉내는 ensure_run_started 호출 동안만 current_scene 으로 두고,
# 정산은 픽스처 소유자로만 돌려 자동저장·런 폐기가 실사용 슬롯에 닿지 않는다. 기록 파일은
# 전부 이 스모크 전용 경로다.

const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const Records := preload("res://scripts/tower_ascent/tower_ascent_record_store.gd")

const LIVE_IDENTITY := {
	"character_id": "viper",
	"runtime_character_id": "viper",
	"league_mode": "mythic",
}
const EXPECTED_LEGS := 4

var _failures: Array[String] = []
var _completed_legs := 0
var _exit_calls := 0


class FakeScoreboard:
	extends RefCounted
	func get_player_points() -> int:
		return 0
	func get_boss_points() -> int:
		return MatchScoreState.WIN_GOAL
	func get_win_goal() -> int:
		return MatchScoreState.WIN_GOAL
	func get_last_scoring_side() -> String:
		return "boss"


class FakeRuntimeState:
	extends RefCounted
	func _capture_resume_pre_choice_velocity(_owner: Object) -> void:
		pass
	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void:
		pass
	func _resume_skill_cooldowns_for_choice() -> void:
		pass
	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void:
		pass


class FakeRegistry:
	extends RefCounted
	var scoreboard := FakeScoreboard.new()
	var runtime := FakeRuntimeState.new()
	var guardian := preload("res://tests/support/tower_settlement_dashboard_fixture.gd").GuardianRuntime.new()
	func get_instance(key: String) -> Object:
		if key == "lingpet_egg_runtime":
			return guardian
		if key == "scoreboard_state":
			return scoreboard
		if key == "runtime_perk_state":
			return runtime
		return null
	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


# 전투 씬과 같은 필드를 가져도 RefCounted 픽스처는 신원을 주면 안 된다.
class FixtureOwner:
	extends RefCounted
	var current_stage := 6
	var chance_gems_count := 0
	var chance_gems_max := 0
	var selected_character_id := "ufo_player"
	var selected_runtime_character_id := "smasher"
	var ai_mode := "champion"
	func request_battle_redraw() -> void:
		pass


class LiveOwner:
	extends Node
	var current_stage := 6
	var chance_gems_count := 0
	var chance_gems_max := 0
	var selected_character_id := "viper"
	var selected_runtime_character_id := "viper"
	var ai_mode := "mythic"
	func request_battle_redraw() -> void:
		pass


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var token := "%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var paths: Array[String] = [
		"user://tower_record_identity_store_%s.cfg" % token,
		"user://tower_record_identity_settlement_%s.cfg" % token,
		"user://tower_record_identity_reset_%s.cfg" % token,
	]
	for path in paths:
		_cleanup(path)
	_verify_store_contract(paths[0])
	_verify_live_identity_gate()
	await _verify_production_settlement_path(paths[1])
	await _verify_reset_keeps_next_fixture_run_anonymous(paths[2])
	for path in paths:
		_cleanup(path)
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	_expect(_completed_legs == EXPECTED_LEGS, "every leg must run to its end (%d/%d)" % [_completed_legs, EXPECTED_LEGS])
	if _failures.is_empty():
		print("tower_ascent_record_character_identity_smoke: ok")
		call_deferred("quit", 0)
		return
	for failure in _failures:
		push_error(failure)
	call_deferred("quit", 1)


func _verify_store_contract(path: String) -> void:
	var store := Records.new()
	store.set_save_path(path)
	store.set_run_identity({
		"character_id": "  soldier ",
		"runtime_character_id": &"soldier",
		"league_mode": "limit",
		"stage_id": "3",
	})
	_expect(
		store.get_run_identity() == {"character_id": "soldier", "runtime_character_id": "soldier", "league_mode": "limit"},
		"identity keeps only the three keys, trimmed, with StringName accepted"
	)
	store.set_run_identity({"character_id": "", "runtime_character_id": 7, "league_mode": null})
	_expect(store.get_run_identity().is_empty(), "blank, numeric and null identity values are dropped")

	store.set_run_identity(LIVE_IDENTITY)
	var floor_id := "identity-store:floor_04:defeat_settlement:floor_reached"
	var standard_id := "identity-store:standard_clear"
	var true_id := "identity-store:true_clear"
	_expect(bool(store.record_floor_reached(4, floor_id, "biyeon", "청풍검객 비연").get("changed", false)), "floor event commits")
	_expect(bool(store.record_clear(9, Records.ENDING_STANDARD, false, standard_id).get("changed", false)), "standard clear commits")
	_expect(bool(store.record_clear(12, Records.ENDING_TRUE, true, true_id).get("changed", false)), "true clear commits")
	for event_id: String in [floor_id, standard_id, true_id]:
		_expect_identity(_read_event(path, event_id), LIVE_IDENTITY, "%s keeps the run identity on disk" % event_id)
	var floor_event := _read_event(path, floor_id)
	_expect(
		str(floor_event.get("kind", "")) == "floor_reached"
			and int(floor_event.get("floor", 0)) == 4
			and str(floor_event.get("boss_id", "")) == "biyeon",
		"identity leaves the existing floor fields intact"
	)

	# 정산 재시도는 같은 이벤트 id 를 다시 쓴다. 신원이 달라도 충돌이 아니고 처음 신원이 남는다.
	store.set_run_identity({"character_id": "soldier", "runtime_character_id": "soldier", "league_mode": "junior"})
	var retry: Dictionary = store.record_floor_reached(4, floor_id, "biyeon", "청풍검객 비연")
	_expect(
		bool(retry.get("accepted", false)) and str(retry.get("reason", "")) == "already_committed",
		"a retry with another identity is still the same event"
	)
	_expect_identity(_read_event(path, floor_id), LIVE_IDENTITY, "a retry keeps the first committed identity")

	store.set_run_identity(LIVE_IDENTITY)
	store.load()
	_expect(store.get_run_identity() == LIVE_IDENTITY, "load() keeps the run identity")

	store.set_run_identity({})
	var anonymous_id := "identity-store:floor_02:defeat_settlement:floor_reached"
	_expect(bool(store.record_floor_reached(2, anonymous_id).get("changed", false)), "anonymous event still commits")
	var anonymous_event := _read_event(path, anonymous_id)
	_expect(int(anonymous_event.get("floor", 0)) == 2, "anonymous event reaches the disk")
	for key: String in Records.IDENTITY_KEYS:
		_expect(not anonymous_event.has(key), "an empty identity adds no %s" % key)
	_completed_legs += 1


func _verify_live_identity_gate() -> void:
	_expect(Records.build_live_identity(null).is_empty(), "null owner has no identity")
	_expect(
		Records.build_live_identity(FixtureOwner.new()).is_empty(),
		"a RefCounted fixture owner has no identity even with battle-scene fields"
	)
	var live := LiveOwner.new()
	_expect(Records.build_live_identity(live).is_empty(), "an owner outside the tree has no identity")
	var decoy := Node.new()
	root.add_child(live)
	root.add_child(decoy)
	var previous_scene := current_scene
	current_scene = decoy
	_expect(Records.build_live_identity(live).is_empty(), "a node that is not the current scene has no identity")
	current_scene = live
	_expect(Records.build_live_identity(live) == LIVE_IDENTITY, "the current battle scene provides character and league")
	live.ai_mode = "  "
	var blank_league := Records.build_live_identity(live)
	_expect(
		not blank_league.has("league_mode") and str(blank_league.get("runtime_character_id", "")) == "viper",
		"a blank league is left out without dropping the character"
	)
	current_scene = previous_scene
	root.remove_child(live)
	root.remove_child(decoy)
	live.free()
	decoy.free()
	_completed_legs += 1


func _verify_production_settlement_path(path: String) -> void:
	var owner := FixtureOwner.new()
	var registry := FakeRegistry.new()
	var flow := TowerAscentFlowOwner.new()
	flow.set_record_store_path_for_tests(path)
	var records: Object = flow.get("_record_store")
	_expect(flow.prepare_vertical_slice_combat(owner, {
		"run_id": "identity-settlement",
		"current_stage": owner.current_stage,
		"map_seed": 4606,
		"run_state": {"chance_gems": 0},
		"registry": registry,
	}), "settlement fixture prepares a generated run")
	_expect(flow.begin_vertical_slice(owner, Callable(), {"registry": registry}), "settlement fixture enters the flow")
	_expect(records.get_run_identity().is_empty(), "a fixture owner alone leaves the run anonymous")

	_expect(_start_run_as_live_scene(flow, {}), "the live scene passes the run gate")
	_expect(records.get_run_identity() == LIVE_IDENTITY, "the run gate copies the live scene identity onto the record store")
	_expect(flow.ensure_run_started(owner), "a fixture owner still passes the run gate")
	_expect(flow.ensure_run_started(null), "a null owner still passes the run gate")
	_expect(records.get_run_identity() == LIVE_IDENTITY, "fixture and null owners keep the identity already captured")

	_expect(flow.resolve_defeat(registry, owner, Callable(), Callable(self, "_record_exit")), "zero-gem defeat settles")
	_expect(flow.get_phase_name() == "RUN_SETTLEMENT", "the defeat opens the shared settlement")
	var floor_events := _read_events_with_suffix(path, ":floor_reached")
	_expect(floor_events.size() == 1, "the settlement writes exactly one floor_reached event (%d)" % floor_events.size())
	for event: Dictionary in floor_events:
		_expect_identity(event, LIVE_IDENTITY, "the settlement floor_reached event keeps the run identity")
	await process_frame
	_completed_legs += 1


func _verify_reset_keeps_next_fixture_run_anonymous(path: String) -> void:
	# 같은 흐름 인스턴스가 실제 씬 런 뒤 리셋되고 픽스처 런을 돌 때 이전 신원이 새면 안 된다.
	var flow := TowerAscentFlowOwner.new()
	flow.set_record_store_path_for_tests(path)
	var records: Object = flow.get("_record_store")
	_expect(_start_run_as_live_scene(flow, {"run_id": "identity-previous-run"}), "the previous live run starts")
	_expect(records.get_run_identity() == LIVE_IDENTITY, "the previous run captured the live identity")
	flow.call("_reset_runtime_state")
	_expect(records.get_run_identity().is_empty(), "a run reset clears the identity for the next or restored run")

	var owner := FixtureOwner.new()
	var registry := FakeRegistry.new()
	_expect(flow.prepare_vertical_slice_combat(owner, {
		"run_id": "identity-fixture-run",
		"current_stage": owner.current_stage,
		"map_seed": 4607,
		"run_state": {"chance_gems": 0},
		"registry": registry,
	}), "the fixture run prepares after the reset")
	_expect(flow.begin_vertical_slice(owner, Callable(), {"registry": registry}), "the fixture run enters the flow")
	_expect(flow.resolve_defeat(registry, owner, Callable(), Callable(self, "_record_exit")), "the fixture defeat settles")
	var floor_events := _read_events_with_suffix(path, ":floor_reached")
	_expect(floor_events.size() == 1, "the fixture settlement writes exactly one floor_reached event (%d)" % floor_events.size())
	for event: Dictionary in floor_events:
		for key: String in Records.IDENTITY_KEYS:
			_expect(not event.has(key), "the fixture settlement carries no %s" % key)
	await process_frame
	_completed_legs += 1


# 실제 씬 흉내는 이 호출 동안만 둔다. 자동저장·런 폐기 경로는 여기서 불리지 않는다.
func _start_run_as_live_scene(flow: Object, context: Dictionary) -> bool:
	var live := LiveOwner.new()
	root.add_child(live)
	var previous_scene := current_scene
	current_scene = live
	var started: bool = flow.ensure_run_started(live, context)
	current_scene = previous_scene
	root.remove_child(live)
	live.free()
	return started


func _read_event(path: String, event_id: String) -> Dictionary:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return {}
	var value: Variant = config.get_value(Records.EVENT_SECTION, event_id, {})
	return value if value is Dictionary else {}


func _read_events_with_suffix(path: String, suffix: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var config := ConfigFile.new()
	if config.load(path) != OK or not config.has_section(Records.EVENT_SECTION):
		return result
	for key: String in config.get_section_keys(Records.EVENT_SECTION):
		if not key.ends_with(suffix):
			continue
		var value: Variant = config.get_value(Records.EVENT_SECTION, key)
		if value is Dictionary:
			result.append(value)
	return result


func _expect_identity(event: Dictionary, expected: Dictionary, message: String) -> void:
	for key: String in Records.IDENTITY_KEYS:
		_expect(
			event.has(key) == expected.has(key) and str(event.get(key, "")) == str(expected.get(key, "")),
			"%s (%s)" % [message, key]
		)


func _record_exit() -> void:
	_exit_calls += 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _cleanup(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
