extends SceneTree

# 피드백26-8/9(2026-09-16, 사용자 단순화): 3층·6층 입장 시 불씨 최대치 +1 → 전량 회복. 연출은 최대치 증가
# (새 받침 공개)가 먼저, 그다음 회복 비행. 2·4·5·7층은 옛 전투 수 기반 지급(+2~+4) 그대로.
# 단위(튜닝·런 상태·구간 길이) + 연출 상태기(공개 → 비행, 스킵) + 실제 흐름(2층 → 3층 지도 전환) 으로 판정한다.

const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Run := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const Charge := preload("res://scripts/tower_ascent/tower_ascent_floor_ember_charge.gd")
const HudProjection := preload("res://scripts/hud/ember_run_hud_projection.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const Badge := preload("res://scripts/tower_ascent/tower_floor_plaque_ember_badge_drawer.gd")
const Fixture := preload("res://tests/support/fb25_b_floor_ember_fixture.gd")

var _failures: Array[String] = []


class AudioProbe extends RefCounted:
	var collects := 0
	var reveals := 0
	func play_starpoint_collect() -> void:
		collects += 1
	func play_gauge_full() -> void:
		reveals += 1


func _init() -> void:
	_tuning_contract()
	_run_state_contract()
	_charge_sequence()
	_charge_skip()
	_production_flow_floor_three()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("fb26_floor_ember_max_bonus_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _tuning_contract() -> void:
	_expect(Tuning.EMBER_MAX_BONUS_FLOORS == [3, 6], "bonus floors are exactly three and six")
	for floor_number in [3, 6]:
		var grant := Tuning.floor_ember_grant(floor_number, 1, 4, 7, Run.EMBER_CAP)
		_expect(int(grant.max_bonus) == 1 and int(grant.amount) == 4, "floor %d grant = max +1 then refill to 8 (%s)" % [floor_number, str(grant)])
		_expect(int(Tuning.floor_ember_grant(floor_number, 1, 8, 7, Run.EMBER_CAP).amount) == 0, "floor %d full life only raises the max" % floor_number)
	for floor_number in [2, 4, 5, 7, 8]:
		var grant := Tuning.floor_ember_grant(floor_number, 2, 4, 7, Run.EMBER_CAP)
		_expect(int(grant.max_bonus) == 0 and int(grant.amount) == Tuning.floor_ember_amount(2), "floor %d keeps the fight-based grant (%s)" % [floor_number, str(grant)])
	var capped := Tuning.floor_ember_grant(6, 1, 10, Run.EMBER_CAP, Run.EMBER_CAP)
	_expect(int(capped.max_bonus) == 0 and int(capped.amount) == 2, "at the cap the max stays and the refill completes (%s)" % str(capped))
	_expect(is_equal_approx(Tuning.floor_ember_charge_duration(3, 1), Tuning.floor_ember_charge_duration(3) + Tuning.EMBER_MAX_REVEAL_SEC), "reveal adds its window in front of the flights")
	_expect(is_equal_approx(Tuning.floor_ember_charge_duration(0, 1), Tuning.EMBER_CHARGE_MIN_SEC + Tuning.EMBER_MAX_REVEAL_SEC), "max-only segment (no flights) still opens for the reveal")
	_expect(Badge.badge_label({"amount": 4, "max_bonus": 1}) == "MAX+1" and Badge.badge_label({"amount": 3, "max_bonus": 0}) == "+3", "plaque badge reads MAX+1 on bonus floors")


func _run_state_contract() -> void:
	var run := Run.new()
	run.begin("fb26-ember", {"gold": 0, "muhon": 0})
	run.apply_ember_delta(-3, "round_lost")
	_expect(run.get_ember() == 4 and run.get_ember_max() == 7, "fixture life 4/7")
	_expect(run.try_grant_floor_transition_ember(2, 2) and run.get_ember() == 6 and run.get_ember_max() == 7, "floor two keeps the plain grant (6/7)")
	_expect(run.try_grant_floor_transition_ember(3, 2) and run.get_ember() == 8 and run.get_ember_max() == 8, "floor three raises the max first and refills (8/8)")
	var history: Array = run.get_ember_history()
	_expect(history.size() >= 3 and str(history[history.size() - 2].reason) == "floor_max" and str(history[history.size() - 1].reason) == "floor", "history records max raise before the refill")
	_expect(int(history[history.size() - 2].to) == 8 and int(history[history.size() - 1].from) == 6 and int(history[history.size() - 1].to) == 8, "max event 7→8 then refill 6→8")
	_expect(not run.try_grant_floor_transition_ember(3, 2) and run.get_ember() == 8, "floor three never pays twice")
	run.apply_ember_delta(-5, "round_lost")
	_expect(run.try_grant_floor_transition_ember(4, 3) and run.get_ember() == 6 and run.get_ember_max() == 8, "floor four keeps the plain +3 against the new max")
	_expect(run.try_grant_floor_transition_ember(5, 2) and run.try_grant_floor_transition_ember(6, 2) and run.get_ember() == 9 and run.get_ember_max() == 9, "floor six raises to 9 and refills")
	var economy: Dictionary = run.export_economy()
	var restored := Run.new()
	restored.begin("fb26-restore", {"gold": 0, "muhon": 0})
	restored.restore_ember_state(economy)
	_expect(restored.get_ember_max() == 9 and restored.get_ember() == 9, "raised max survives the economy round trip")
	print("FB26_EMBER_MAX run=", run.get_ember(), "/", run.get_ember_max(), " history=", history.size())


func _charge_sequence() -> void:
	var projection := HudProjection.new()
	var audio := AudioProbe.new()
	var charge := Charge.new()
	charge.prepare(3, 4, 4, 8, Vector2(100, 100), 1)
	_expect(int(charge.model.count) == 4 and int(charge.model.max_bonus) == 1, "prepare keeps four flights and the max bonus")
	_expect(is_equal_approx(float(charge.model.arrival_times[0]), Tuning.EMBER_MAX_REVEAL_SEC + Tuning.EMBER_CHARGE_LEAD + Tuning.EMBER_CHARGE_FLIGHT), "first flight lands after the reveal window")
	charge.begin(8, projection, audio, Vector2(380, 20), 8)
	_expect(projection.player_max == 7 and int(projection.display_hold.player_max_override) == 7 and projection.player_current == 4, "begin holds the HUD at the old max (7) and old life (4)")
	# 피드백28 C9: 공개는 구간 첫 샘플에서 바로 열린다(최대치 증가 애니메이션이 먼저, 충전 연출은 그 뒤).
	_expect(projection.player_max == 7 and not bool(charge.model.max_revealed) and audio.reveals == 0, "before the first sample the HUD still holds the old max")
	charge.sample(0.0)
	_expect(bool(charge.model.max_revealed) and projection.player_max == 8 and int(projection.display_hold.player_max_override) == -1, "reveal opens the eighth socket at the segment start, before any flight")
	_expect(is_equal_approx(float(charge.model.charge_start_sec), Tuning.EMBER_MAX_REVEAL_SEC), "the charge presentation is scheduled after the reveal window")
	_expect(int(projection.max_reveal.slot) == 7 and int(projection.max_reveal.msec) > 0 and audio.reveals == 1, "reveal publishes the new slot pulse and one cue")
	_expect(projection.player_current == 4 and audio.collects == 0, "no ember has arrived at the reveal")
	var payload: Dictionary = Presentation.get_row_payload(projection)
	_expect(int(payload.get("max_reveal", {}).get("slot", -1)) == 7 and int(payload.player_max) == 8, "row payload carries the reveal slot and the new max")
	_expect(not Row.is_slot_lit(7, 8, payload, "player") and not Row.is_slot_lit(4, 8, payload, "player"), "new socket and refill sockets are still empty at the reveal")
	charge.sample(float(charge.model.arrival_times[0]) + 0.001)
	_expect(projection.player_current == 5 and audio.collects == 1, "first refill ember lands after the reveal")
	for index in range(1, 4):
		charge.sample(float(charge.model.arrival_times[index]) + 0.001)
	_expect(projection.player_current == 8 and audio.collects == 4, "all four refill embers land in order")
	charge.sample(Tuning.floor_ember_charge_duration(4, 1) + 0.001)
	_expect(projection.player_current == 8 and projection.player_max == 8 and not bool(charge.model.active), "segment ends full at 8/8")
	# 최대치만 늘고 비행이 없는 경우(만충 입장): 구간은 열리고 공개만 한다.
	var projection_full := HudProjection.new()
	var charge_full := Charge.new()
	charge_full.prepare(6, 0, 8, 9, Vector2.ZERO, 1)
	charge_full.begin(8, projection_full, null, Vector2(380, 20), 9)
	_expect(bool(charge_full.model.active) and projection_full.player_max == 8, "max-only segment is active and holds the old max")
	charge_full.sample(Tuning.EMBER_MAX_REVEAL_SEC)
	_expect(projection_full.player_max == 9 and int(projection_full.max_reveal.slot) == 8, "max-only segment reveals the ninth socket")
	charge_full.sample(Tuning.floor_ember_charge_duration(0, 1) + 0.001)
	_expect(not bool(charge_full.model.active) and projection_full.player_max == 9, "max-only segment closes with the new max")


func _charge_skip() -> void:
	var projection := HudProjection.new()
	var audio := AudioProbe.new()
	var charge := Charge.new()
	charge.prepare(3, 3, 5, 8, Vector2.ZERO, 1)
	charge.begin(8, projection, audio, Vector2(380, 20), 8)
	charge.sample(0.05)
	charge.skip()
	_expect(bool(charge.model.max_revealed) and projection.player_max == 8 and projection.player_current == 8 and audio.reveals == 1, "skip reveals the max and completes every arrival (8/8)")
	_expect(int(projection.display_hold.player_max_override) == -1 and int(projection.display_hold.player_current_override) == -1, "skip releases both display holds")


func _production_flow_floor_three() -> void:
	var fixture := Fixture.new()
	if not fixture.graph_ready:
		_expect(false, "production graph fixture")
		return
	fixture.configure(1, 4)
	var run: Object = fixture.base.run
	# 2층에 서 있는 런: 2층 지급은 이미 받았고, 다음은 3층(최대치 +1 → 전량 회복).
	var floor_two := ""
	var floor_three := ""
	for node: Dictionary in fixture.flow.get_graph_nodes():
		if Tuning.ember_floor(node) == 2 and str(node.get("kind", "")) in ["boss", "combat"] and floor_two.is_empty():
			floor_two = str(node.id)
		if Tuning.ember_floor(node) == 3 and bool(node.get("gatekeeper", false)):
			floor_three = str(node.id)
	_expect(not floor_two.is_empty() and not floor_three.is_empty(), "generated map has a floor-two combat node and a floor-three gate")
	if floor_two.is_empty() or floor_three.is_empty():
		fixture.close()
		return
	run.ember_gameplay_floor = 2
	run.ember_floor_grant_history.assign([2])
	fixture.flow.set("_current_node_id", floor_two)
	fixture.flow.set("_route_source_node_id", floor_two)
	fixture.flow._refresh_floor_ember_preview()
	fixture.flow.get("_route_target_ids").assign([floor_three])
	fixture.flow._refresh_route_target_cache()
	fixture.target_id = floor_three
	var preview: Dictionary = fixture.flow.get_pending_floor_ember_preview()
	_expect(int(preview.get("floor", 0)) == 3 and int(preview.get("max_bonus", 0)) == 1 and int(preview.get("amount", 0)) == 4, "floor-three preview announces max +1 and a refill of 4 (%s)" % str(preview))
	fixture.start_transition()
	_expect(fixture.flow.get_phase_name() == "MAP_TRANSITION", "route selector commits the transition")
	var transition: Object = fixture.flow.get("_transition_fade_state")
	var charge_start: float = transition.get_ember_charge_start_sec()
	fixture.advance_until(charge_start)
	var charge: Dictionary = fixture.flow.get_floor_ember_charge_visual_model()
	_expect(bool(charge.active) and int(charge.count) == 4 and int(charge.max_bonus) == 1, "charge segment carries four flights and the max bonus (%s)" % str([charge.active, charge.count, charge.max_bonus]))
	_expect(run.get_ember() == 8 and run.get_ember_max() == 8, "economy pays max +1 and the refill at segment start (8/8)")
	var projection: Object = HudProjection.cached_projection(fixture.base.registry)
	_expect(projection != null and projection.player_current == 4, "HUD holds the old life while the new socket is revealed")
	fixture.advance_until(charge_start + 0.02)
	projection = HudProjection.cached_projection(fixture.base.registry)
	_expect(projection.player_max == 8 and projection.player_current == 4 and int(projection.max_reveal.slot) == 7, "reveal opens the eighth socket at the segment start, before any ember flies")
	fixture.advance_until(charge_start + float(charge.arrival_times[0]) + 0.02)
	projection = HudProjection.cached_projection(fixture.base.registry)
	_expect(projection.player_current == 5 and fixture.sound.collects == 1, "first refill ember arrives after the reveal")
	fixture.advance_until(charge_start + Tuning.floor_ember_charge_duration(4, 1))
	projection = HudProjection.cached_projection(fixture.base.registry)
	_expect(projection.player_current == 8 and projection.player_max == 8 and fixture.sound.collects == 4, "segment ends at 8/8 with four arrivals")
	fixture.advance_until(transition.get_map_transition_duration_sec())
	_expect(run.ember_floor_grant_history == [2, 3] and not run.try_grant_floor_transition_ember(3, 2), "floor three is paid exactly once")
	print("FB26_EMBER_MAX flow floor3 life=", run.get_ember(), "/", run.get_ember_max(), " collects=", fixture.sound.collects)
	fixture.close()


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)
