extends SceneTree

# 보스 흔들림 게이지·무너짐 봉인 (득점의 손맛 실험 B2·B4·B5, 2026-09-29).
#
# 계약:
#  1. 충전: 가장자리 강타·정타·상태이상 보스·휘둘림 45%/30%·초식 공 반환·새 상태이상(0.75초 재충전) — 값은
#     boss_stagger_state 상수를 그대로 따른다(9/29 빈도 조정). 기세·리그·저항 배율. 무너짐 대기·헬렐레 중에는 안 찬다.
#  2. 무너짐은 가득 찬 뒤 플레이어의 다음 타구가 보스 쪽으로 갈 때, 랠리 중일 때만 시작한다(채운 공에서는 안 무너진다).
#     새 스턴 체계가 아니라
#     status_effect_state 의 보스 스턴(출처 scoring_feel_posture_break)이라 보스 AI 가 실제로 멈추고
#     렌더러 스턴 키가 켜진다. 길이는 무너짐 타구 비행 × 리그 비율(격전 0.6, 0.3~1.5초, 비행을 모르면 0.9초):
#     사용자 10/03 "스턴걸리면 무조건 거의 이기던데" → 헬렐레가 풀리면 보스가 쫓는다. 무너짐 타구가 끝날 때까지
#     보스는 대시를 못 쓴다(상태 dash_block → 보스 AI 문맥 boss_dash_enabled=false).
#  3. 결정타 = 무너뜨린 그 공이 보스에 닿지 않고 득점(헬렐레가 먼저 풀려도). 보스가 받아치면 기회가 끝나고 그 반환은
#     게이지를 채우지 않는다. 보스 득점은 게이지를 BOSS_SCORE_KEEP_RATIO 만 남기고, 가득 찬 채 끝난 랠리는 대기를 넘긴다.
#  4. 생산 경로: 실제 register_player_hit(정타 기력·충전), 실제 보스 반환 후처리, 실제 효과 틱(무너짐 발동)을
#     관통한다. 실험이 꺼지면 같은 호출이 기존 값과 한 치도 다르지 않다(반증 레그).

const Experiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const Stagger := preload("res://scripts/status/boss_stagger_state.gd")
const Runtime := preload("res://scripts/core/scoring_feel_runtime.gd")
const StatusState := preload("res://scripts/status/status_effect_state.gd")
const Router := preload("res://scripts/ball/paddle_bounce_event_router.gd")
const PostHitHandler := preload("res://scripts/ball/paddle_bounce_post_hit_handler.gd")
const EffectsController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const Feedback := preload("res://scripts/effects/battle_feedback_state.gd")
const BossAiState := preload("res://scripts/ai/boss_ai_state.gd")
const BossAiContextBuilder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")

const DELTA := 1.0 / 60.0
const FIELD_W := 1334.0

var _failures: Array[String] = []


class Registry:
	extends RefCounted
	var modules: Dictionary = {}

	func get_instance(key: String) -> Object:
		return modules.get(key, null)

	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)


class IntensityFake:
	extends RefCounted
	var tier := 0
	var hits: Array[String] = []

	func get_rally_tier() -> int:
		return tier

	# 실제 보스 반환 후처리가 랠리 피드백 라우터를 거치며 부르는 면(paddle_bounce_rally_feedback_router).
	func register_hit(side: String) -> void:
		hits.append(side)

	func calculate(_ball_vel: Vector2) -> float:
		return 0.0

	func did_rally_tier_advance() -> bool:
		return false


# 생산 보스 AI 문맥 빌더가 읽는 소유자 값(boss_ai_context_builder_smoke 의 소유자와 같은 꼴).
class BuilderOwner:
	extends RefCounted
	var current_stage := 3
	var ai_mode := "champion"
	var stage1_boss_variant := "dalji"
	var stage_boss_variant := ""
	var ball_active := true
	var player_pos := Vector2(200.0, 690.0)
	var ball_pos := Vector2(650.0, 145.0)
	var ball_vel := Vector2(0.0, -8.0)
	var ball_impact_boost := 1.0
	var ball_boost_decay_rate := 0.975
	var ball_min_boost := 0.7
	var selected_character_type := "viper"


class AudioSpy:
	extends RefCounted
	var sweet := 0
	var posture_break := 0
	var gong := 0

	func update(_delta: float) -> void:
		pass

	func play_paddle_hit(_x: float = 0.0) -> void:
		pass

	func play_sweet_spot_accent(_x: float = 0.0) -> void:
		sweet += 1

	func play_posture_break_accent(_x: float = 0.0) -> void:
		posture_break += 1

	func play_decisive_blow_gong() -> void:
		gong += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_charge_math_contract()
	_scramble_and_skill_shot_contract()
	_fresh_debuff_contract()
	_break_and_dizzy_contract()
	_next_hit_break_contract()
	_dizzy_ratio_contract()
	_boss_ai_freeze_contract()
	_rescue_dash_block_contract()
	_score_resolution_contract()
	_router_production_path_contract()
	_boss_return_production_path_contract()
	_effects_tick_production_path_contract()
	Experiment.reset_cache_for_test()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("boss_stagger_gauge_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _charge_math_contract() -> void:
	var stagger: Object = Stagger.new()
	stagger.configure_league("champion")
	var edge: float = Stagger.CHARGE_EDGE_HIT
	_near(stagger.note_player_paddle_hit(0.8, 600.0, false, 0), edge, "edge hit charges CHARGE_EDGE_HIT")
	_near(stagger.note_player_paddle_hit(-0.9, 600.0, false, 0), edge, "left edge charges the same")
	_near(stagger.note_player_paddle_hit(0.02, 600.0, false, 0), Stagger.CHARGE_SWEET_SPOT, "sweet spot charges CHARGE_SWEET_SPOT")
	_near(stagger.note_player_paddle_hit(0.5, 600.0, false, 0), 0.0, "a plain mid hit charges nothing")
	_near(stagger.note_player_paddle_hit(0.5, 600.0, true, 0), Stagger.CHARGE_HIT_WHILE_DEBUFFED, "a hit toward a debuffed boss charges CHARGE_HIT_WHILE_DEBUFFED")
	var accumulated: float = edge * 2.0 + Stagger.CHARGE_SWEET_SPOT + Stagger.CHARGE_HIT_WHILE_DEBUFFED
	_expect(accumulated < Stagger.GAUGE_MAX, "fixture: the accumulation leg stays under a full gauge (%.1f)" % accumulated)
	_near(stagger.get_value(), accumulated, "charges accumulate")
	var momentum: Object = Stagger.new()
	momentum.configure_league("champion")
	_near(momentum.note_player_paddle_hit(0.8, 600.0, false, 2), edge * 1.2, "rally tier 2 multiplies by 1.2")
	for league in [["junior", 1.15], ["limit", 0.95], ["mythic", 0.9]]:
		var scaled: Object = Stagger.new()
		scaled.configure_league(str(league[0]))
		_near(scaled.note_player_paddle_hit(0.8, 600.0, false, 0), edge * float(league[1]), "%s league scales the edge charge" % league[0])
	var capped: Object = Stagger.new()
	for _index in range(12):
		capped.note_player_paddle_hit(0.8, 600.0, false, 0)
	_near(capped.get_value(), 100.0, "the gauge caps at 100")
	_expect(capped.is_pending_break(), "a full gauge waits to break")
	_near(capped.note_player_paddle_hit(0.8, 600.0, false, 0), 0.0, "no charge while a break is pending")


func _scramble_and_skill_shot_contract() -> void:
	var stagger: Object = Stagger.new()
	stagger.configure_league("champion")
	stagger.note_player_paddle_hit(0.5, 300.0, false, 0)
	_near(stagger.note_boss_return(300.0 + FIELD_W * 0.46, FIELD_W, false, 0), Stagger.CHARGE_BOSS_SCRAMBLE_FAR, "boss dragged 46% of the field charges the far scramble")
	stagger.note_player_paddle_hit(0.5, 300.0, false, 0)
	_near(stagger.note_boss_return(300.0 - FIELD_W * 0.31, FIELD_W, false, 0), Stagger.CHARGE_BOSS_SCRAMBLE_NEAR, "boss dragged 31% (either way) charges the near scramble")
	stagger.note_player_paddle_hit(0.5, 300.0, false, 0)
	_near(stagger.note_boss_return(300.0 + FIELD_W * 0.2, FIELD_W, false, 0), 0.0, "a short boss step charges nothing")
	_near(stagger.note_boss_return(300.0 + FIELD_W * 0.9, FIELD_W, false, 0), 0.0, "no player-hit mark (e.g. a serve) charges nothing")
	_near(stagger.note_boss_return(300.0, FIELD_W, true, 0), Stagger.CHARGE_SKILL_SHOT_RETURN, "returning a skill shot charges CHARGE_SKILL_SHOT_RETURN")
	var counts: Dictionary = stagger.get_debug_state().get("charge_counts", {})
	_expect(int(counts.get("boss_scramble_far", 0)) == 1 and int(counts.get("boss_scramble_near", 0)) == 1, "far and near scrambles are counted apart (frequency tuning reads them)")


func _fresh_debuff_contract() -> void:
	var status: Object = StatusState.new()
	var stagger: Object = Stagger.new()
	stagger.configure_league("champion")
	stagger.update(DELTA, -6.0, true, status, 0)
	status.apply_status("boss", "slow", 90.0, {"multiplier": 0.5}, "smoke_skill_a")
	stagger.update(DELTA, -6.0, true, status, 0)
	var fresh: float = Stagger.CHARGE_FRESH_DEBUFF
	_expect(fresh * 2.0 < Stagger.GAUGE_MAX, "fixture: two fresh debuffs stay under a full gauge")
	_near(stagger.get_value(), fresh, "a fresh boss debuff charges CHARGE_FRESH_DEBUFF")
	status.apply_status("boss", "slow", 120.0, {"multiplier": 0.5}, "smoke_skill_a")
	for _frame in range(60):
		stagger.update(DELTA, -6.0, true, status, 0)
	_near(stagger.get_value(), fresh, "refreshing the same source is not a fresh debuff")
	status.apply_status("boss", "confusion", 90.0, {}, "smoke_skill_b")
	stagger.update(DELTA, -6.0, true, status, 0)
	_near(stagger.get_value(), fresh * 2.0, "a new source after the cooldown charges again")
	status.apply_status("boss", "reverse", 90.0, {}, "smoke_skill_c")
	stagger.update(DELTA, -6.0, true, status, 0)
	_near(stagger.get_value(), fresh * 2.0, "a second fresh debuff inside 0.75s is cooled down (no per-frame flood, GRT-011)")
	var serial_before: int = int(status.get_boss_fresh_debuff_serial())
	status.apply_status("player", "slow", 90.0, {"multiplier": 0.5}, "smoke_player")
	_expect(int(status.get_boss_fresh_debuff_serial()) == serial_before, "player statuses never move the boss serial")
	for _frame in range(60):
		stagger.update(DELTA, -6.0, false, status, 0)
	status.apply_status("boss", "burn", 90.0, {}, "smoke_skill_d")
	stagger.update(DELTA, -6.0, false, status, 0)
	_near(stagger.get_value(), fresh * 2.0, "a debuff that lands outside the rally (serve wait) does not charge")


func _break_and_dizzy_contract() -> void:
	var status: Object = StatusState.new()
	var stagger: Object = _full_gauge("champion")
	_expect(stagger.is_pending_break(), "full gauge is pending")
	_expect(not stagger.update(DELTA, 7.0, true, status, 0), "no break while the ball flies at the player")
	_expect(not stagger.update(DELTA, -7.0, false, status, 0), "no break outside the rally")
	_expect(stagger.update(DELTA, -7.0, true, status, 0), "break starts the frame the ball heads to the boss")
	_expect(bool(status.has_status_source("boss", "stun", Stagger.SOURCE)), "the break is a real boss stun from the posture source")
	var stun: Dictionary = status.get_status_source("boss", "stun", Stagger.SOURCE)
	_near(float(stun.get("remaining_frames", 0.0)), 54.0, "without a flight estimate the champion dizzy lasts 0.9s (54 frames)")
	_expect(bool(status.has_status_source("boss", "dash_block", Stagger.SOURCE)), "the break also blocks the boss's rescue dash")
	_expect(status.get_boss_ai_context().get("boss_dash_enabled", true) == false, "boss AI context turns the dash off while the break shot lives")
	_expect(bool(status.get_boss_ai_context().get("active_item_grenade_stun_active", false)), "boss AI context carries the stun (AI freeze branch)")
	_expect(bool(status.get_actor_draw_context().get("active_item_boss_stun_active", false)), "actor draw context carries the stun (헬렐레 sheet / stars)")
	_near(stagger.get_value(), 0.0, "the gauge empties on break")
	_expect(stagger.get_break_count() == 1, "break count increments")
	_near(stagger.charge(Stagger.KIND_EDGE_HIT, Stagger.CHARGE_EDGE_HIT, 0), 0.0, "no charge while the boss is dizzy")
	_expect(stagger.is_decisive_window(status), "decisive window is open while dizzy")
	for _frame in range(60):
		status.update(1.0, {}, {})
		stagger.update(DELTA, -7.0, true, status, 0)
	_expect(not bool(status.has_status_source("boss", "stun", Stagger.SOURCE)), "the stun expires before the ball arrives")
	_expect(stagger.is_decisive_window(status), "the break shot still counts as decisive after the stun (the boss failed to stop it)")
	_expect(status.get_boss_ai_context().get("boss_dash_enabled", true) == false, "and the boss still cannot dash")
	_near(stagger.charge(Stagger.KIND_EDGE_HIT, Stagger.CHARGE_EDGE_HIT, 0), 0.0, "no charge while the break shot lives")
	_near(stagger.note_boss_return(600.0 + FIELD_W * 0.5, FIELD_W, true, 0), 0.0, "the boss stopping the break shot charges nothing (no scramble or skill refill)")
	_expect(not stagger.is_decisive_window(status), "the boss stopping the break shot ends the decisive chance")
	stagger.update(DELTA, 7.0, true, status, 0)
	_expect(not bool(status.has_status_source("boss", "dash_block", Stagger.SOURCE)), "the next tick lifts the dash block")
	_expect(status.get_boss_ai_context().get("boss_dash_enabled", true) != false, "boss AI context no longer turns the dash off")
	_near(stagger.charge(Stagger.KIND_EDGE_HIT, Stagger.CHARGE_EDGE_HIT, 0), Stagger.CHARGE_EDGE_HIT * 0.8, "charging resumes after the break shot (one break raises resistance: x0.8)")

	var scored_status: Object = StatusState.new()
	var scored: Object = _full_gauge("champion")
	scored.update(DELTA, -7.0, true, scored_status, 0)
	_expect(scored.is_decisive_window(scored_status), "fixture: a live break shot")
	scored.resolve_score("player", true)
	_expect(not scored.is_decisive_window(scored_status), "a point ends the break shot")
	scored.update(DELTA, -7.0, true, scored_status, 0)
	_expect(not bool(scored_status.has_status_source("boss", "dash_block", Stagger.SOURCE)), "and its dash block")

	var dead_status: Object = StatusState.new()
	var dead: Object = _full_gauge("champion")
	dead.update(DELTA, -7.0, true, dead_status, 0)
	_expect(dead.is_decisive_window(dead_status), "fixture: a live break shot before the ball dies")
	dead.update(DELTA, -7.0, false, dead_status, 0)
	_expect(not dead.is_decisive_window(dead_status), "a dead ball (a cancelled point back to the serve) ends the break shot, so it never leaks into the next rally")

	var mythic_status: Object = StatusState.new()
	var mythic: Object = _full_gauge("mythic")
	mythic.update(DELTA, -7.0, true, mythic_status, 0)
	_near(float(mythic_status.get_status_source("boss", "stun", Stagger.SOURCE).get("remaining_frames", 0.0)), 42.0, "mythic fallback dizzy lasts 0.7s")


# 가득 채운 공에서는 무너지지 않는다. 대기를 본 플레이어의 다음 타구가 보스 쪽으로 갈 때 무너진다.
func _next_hit_break_contract() -> void:
	var status: Object = StatusState.new()
	var stagger: Object = Stagger.new()
	stagger.configure_league("champion")
	while not stagger.is_pending_break():
		stagger.note_player_paddle_hit(0.8, 600.0, false, 0)
	_expect(not stagger.update(DELTA, -7.0, true, status, 0), "the edge hit that fills the gauge does not break on its own ball")
	stagger.note_boss_return(600.0, FIELD_W, false, 0)
	_expect(not stagger.update(DELTA, 7.0, true, status, 0), "no break while the boss return flies at the player")
	stagger.note_player_paddle_hit(0.5, 600.0, false, 0)
	_expect(stagger.update(DELTA, -7.0, true, status, 0), "the player's next hit toward the boss breaks it")

	var debuff_status: Object = StatusState.new()
	var debuffed: Object = Stagger.new()
	debuffed.configure_league("champion")
	debuffed.update(DELTA, -6.0, true, debuff_status, 0)
	debuffed.charge(Stagger.KIND_EDGE_HIT, Stagger.GAUGE_MAX - 1.0, 0)
	debuff_status.apply_status("boss", "slow", 90.0, {"multiplier": 0.5}, "smoke_fill_debuff")
	_expect(not debuffed.update(DELTA, -6.0, true, debuff_status, 0), "a debuff that fills the gauge mid-flight waits for the next player hit too")
	_expect(debuffed.is_pending_break(), "and the gauge is pending")
	debuffed.note_player_paddle_hit(0.5, 600.0, false, 0)
	_expect(debuffed.update(DELTA, -6.0, true, debuff_status, 0), "then the next player hit breaks it")


# 헬렐레는 무너짐 타구 비행의 앞부분만 덮는다(격전 60%). 남은 시간에 보스가 쫓는다 — 멈춘 보스만 피하면 되는 확정 득점이 아니다.
func _dizzy_ratio_contract() -> void:
	var slow_status: Object = StatusState.new()
	var slow: Object = _full_gauge("champion")
	_expect(slow.update(DELTA, -4.0, true, slow_status, 0, 120.0), "a slow break shot still breaks")
	var dizzy: float = float(slow_status.get_status_source("boss", "stun", Stagger.SOURCE).get("remaining_frames", 0.0))
	_near(dizzy, 72.0, "a 120-frame break shot dizzies the champion boss for 60%% of its flight (72 frames)")
	_expect(dizzy < 120.0, "the boss recovers before the ball reaches its line")
	_near(float(slow_status.get_status_source("boss", "dash_block", Stagger.SOURCE).get("remaining_frames", 0.0)), 120.0 + Stagger.BREAK_DASH_BLOCK_MARGIN_SEC * 60.0, "the dash block covers the whole flight (+margin)")
	var fast_status: Object = StatusState.new()
	var fast: Object = _full_gauge("champion")
	fast.update(DELTA, -12.0, true, fast_status, 0, 40.0)
	_near(float(fast_status.get_status_source("boss", "stun", Stagger.SOURCE).get("remaining_frames", 0.0)), 24.0, "a fast 40-frame break shot dizzies for 24 frames")
	_near(Stagger.resolve_dizzy_frames("champion", 20.0), Stagger.DIZZY_MIN_SEC * 60.0, "a very fast shot keeps the 0.3s minimum")
	_near(Stagger.resolve_dizzy_frames("champion", 900.0), Stagger.DIZZY_MAX_SEC * 60.0, "a very slow shot is capped at 1.5s")
	_near(Stagger.resolve_dizzy_frames("junior", 100.0), 70.0, "junior dizzies 70%% of the flight")
	_near(Stagger.resolve_dizzy_frames("mythic", 100.0), 50.0, "mythic dizzies 50%% of the flight")


func _boss_ai_freeze_contract() -> void:
	var control_state: Object = BossAiState.new()
	var control_pos := Vector2(320.0, 25.0)
	var control_vel := 0.0
	for _frame in range(20):
		var control_result: Dictionary = control_state.update(DELTA, control_pos, control_vel, _ai_context({}))
		control_pos = control_result.get("boss_pos", control_pos)
		control_vel = float(control_result.get("boss_vel", 0.0))
	_expect(control_pos.x > 330.0, "control: an unstunned boss chases the ball (x %.1f)" % control_pos.x)

	var status: Object = StatusState.new()
	var stagger: Object = _full_gauge("champion")
	stagger.update(DELTA, -7.0, true, status, 0)
	var frozen_state: Object = BossAiState.new()
	var frozen_pos := Vector2(320.0, 25.0)
	var frozen_vel := 0.0
	for _frame in range(20):
		var result: Dictionary = frozen_state.update(DELTA, frozen_pos, frozen_vel, _ai_context(status.get_boss_ai_context()))
		frozen_pos = result.get("boss_pos", frozen_pos)
		frozen_vel = float(result.get("boss_vel", 0.0))
	_near(frozen_pos.x, 320.0, "the posture break freezes the real boss AI in place")
	for _frame in range(60):
		status.update(1.0, {}, {})
	stagger.update(DELTA, -7.0, true, status, 0)
	var recovered_context: Dictionary = status.get_boss_ai_context()
	_expect(not recovered_context.has("active_item_grenade_stun_active"), "fixture: the dizzy wore off mid-flight")
	_expect(recovered_context.get("boss_dash_enabled", true) == false, "the recovering boss still cannot dash")
	for _frame in range(20):
		var recovered: Dictionary = frozen_state.update(DELTA, frozen_pos, frozen_vel, _ai_context(recovered_context))
		frozen_pos = recovered.get("boss_pos", frozen_pos)
		frozen_vel = float(recovered.get("boss_vel", 0.0))
	_expect(frozen_pos.x > 330.0, "after the dizzy the real boss AI chases the ball again (x %.1f)" % frozen_pos.x)


# 무너짐 타구 동안 보스 구조 대시가 실제로 막힌다: 생산 문맥 빌더가 상태 문맥을 덮어 boss_dash_enabled 를 끄고,
# 실제 boss_ai_state 의 대시 첫 관문이 그것을 읽는다. 대조군(같은 문맥, 무너짐 없음)은 대시한다.
func _rescue_dash_block_contract() -> void:
	var control_state: Object = BossAiState.new()
	control_state.update(DELTA, Vector2(40.0, 25.0), 0.0, _dash_context({}))
	_expect(bool(control_state.get_dash_draw_context().get("boss_dash_active", false)), "control: the fixture boss rescue-dashes to a far ball")

	var status: Object = StatusState.new()
	var stagger: Object = _full_gauge("champion")
	stagger.update(DELTA, -7.0, true, status, 0)
	for _frame in range(60):
		status.update(1.0, {}, {})
	stagger.update(DELTA, -7.0, true, status, 0)
	_expect(not bool(status.has_status_source("boss", "stun", Stagger.SOURCE)), "fixture: only the dash block remains (the dizzy wore off)")
	var blocked_state: Object = BossAiState.new()
	blocked_state.update(DELTA, Vector2(40.0, 25.0), 0.0, _dash_context(status.get_boss_ai_context()))
	_expect(not bool(blocked_state.get_dash_draw_context().get("boss_dash_active", false)), "the recovered boss cannot rescue-dash while the break shot lives")

	var registry := Registry.new()
	registry.modules["status_effect_state"] = status
	var built: Dictionary = BossAiContextBuilder.new().build_context(BuilderOwner.new(), registry)
	_expect(built.get("boss_dash_enabled", true) == false, "the real boss AI context builder carries the dash block")
	var clean_registry := Registry.new()
	clean_registry.modules["status_effect_state"] = StatusState.new()
	var clean: Dictionary = BossAiContextBuilder.new().build_context(BuilderOwner.new(), clean_registry)
	_expect(bool(clean.get("boss_dash_enabled", false)), "control: without a break the real builder keeps the stage dash on")


func _dash_context(extra: Dictionary) -> Dictionary:
	# boss_ai_stage_dash_smoke 의 3스테이지 대시 문맥: 왼쪽 끝 보스, 가까이 올라오는 먼 공, 대시 확률 1.
	var context := {
		"current_stage": 3,
		"ai_mode": "junior",
		"width": 760.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"boss_y": 25.0,
		"hitbox_padding": 5.0,
		"ball_size": 28.6,
		"boss_max_speed": 6.3175 * 1.06,
		"boss_movement_accel": 0.798 * 1.5 * 1.06,
		"boss_movement_decel": 0.798 * 1.5 * 1.06,
		"boss_movement_max_speed": 6.3175 * 1.5 * 1.06,
		"boss_dash_enabled": true,
		"boss_dash_max_tokens": 1,
		"boss_dash_max_distance": 380.16 * 1.10,
		"boss_dash_trigger_chance": 1.0,
		"boss_dash_chain_enabled": false,
		"boss_dash_chain_trigger_chance": 1.0,
		"boss_dash_cooldown_min_seconds": 36.0,
		"boss_dash_cooldown_max_seconds": 49.5,
		"boss_dash_stun_seconds": 0.60,
		"boss_mistake_chance": 0.0,
		"ball_active": true,
		"waiting_for_serve": false,
		"player_serves": true,
		"ball_pos": Vector2(650.0, 145.0),
		"ball_vel": Vector2(0.0, -8.0),
		"ball_impact_boost": 1.0,
		"ball_boost_decay_rate": 0.975,
		"ball_min_boost": 0.70,
	}
	context.merge(extra, true)
	return context


func _score_resolution_contract() -> void:
	var stagger: Object = Stagger.new()
	stagger.configure_league("champion")
	for _index in range(2):
		stagger.note_player_paddle_hit(0.8, 600.0, false, 0)
	stagger.resolve_score("boss", false)
	_near(stagger.get_value(), Stagger.CHARGE_EDGE_HIT * 2.0 * Stagger.BOSS_SCORE_KEEP_RATIO, "a boss point keeps BOSS_SCORE_KEEP_RATIO of the gauge")
	var full: Object = _full_gauge("champion")
	full.resolve_score("player", false)
	_expect(full.is_pending_break(), "a full gauge carries its pending break into the next rally")
	_near(full.get_value(), 100.0, "the full value is kept")
	var carried_status: Object = StatusState.new()
	_expect(not full.update(DELTA, -8.0, true, carried_status, 0), "a carried break does not fire on the serve (the ball rises before any player hit)")
	full.note_player_paddle_hit(0.5, 600.0, false, 0)
	_expect(full.update(DELTA, -8.0, true, carried_status, 0), "a carried break fires once the player actually hits the ball")
	var carried_again: Object = _full_gauge("champion")
	carried_again.resolve_score("player", false)
	carried_again.resolve_score("boss", false)
	_near(carried_again.get_value(), Stagger.GAUGE_MAX * Stagger.BOSS_SCORE_KEEP_RATIO, "a boss point shrinks even a pending gauge")
	_expect(not carried_again.is_pending_break(), "and cancels the pending break")
	var ended: Object = Stagger.new()
	for _index in range(6):
		ended.note_player_paddle_hit(0.8, 600.0, false, 0)
	ended.clear_for_match_end()
	_near(ended.get_value(), 0.0, "a finished match clears the gauge")
	_expect(not ended.is_pending_break(), "a finished match leaves no pending break")
	var counted: Object = Stagger.new()
	counted.resolve_score("player", true)
	_expect(counted.get_decisive_count() == 1, "decisive points are counted")
	counted.reset()
	_expect(counted.get_decisive_count() == 0 and is_zero_approx(counted.get_value()), "battle reset clears everything")


func _router_production_path_contract() -> void:
	var context := {
		"gauge_charge_per_hit": 50.0,
		"gauge_max": 500.0,
		"selected_character_type": "smasher",
		"boss_pos": Vector2(617.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"ai_mode": "champion",
		"width": FIELD_W,
	}
	# 꺼짐(기본): 기존 값 그대로.
	Experiment.debug_set_features([])
	var off_setup := _runtime_setup(2)
	var off_gauge: float = Router.new().register_player_hit(Vector2(600.0, 690.0), 0.0, false, false, 100.0, context, off_setup["deps"])
	_near(off_gauge, 150.0, "off: a center hit gains exactly the base 50 (no sweet bonus, no momentum)")
	_near(off_setup["runtime"].stagger.get_value(), 0.0, "off: the gauge never charges")
	_expect(off_setup["audio"].sweet == 0, "off: no sweet-spot accent")

	Experiment.debug_set_features(["stagger", "sweet_spot", "momentum"])
	var on_setup := _runtime_setup(2)
	var sweet_gauge: float = Router.new().register_player_hit(Vector2(600.0, 690.0), 0.0, false, false, 100.0, context, on_setup["deps"])
	_near(sweet_gauge, 185.0, "on: center hit = 100 + 50 x1.2 momentum + 25 sweet bonus")
	_near(on_setup["runtime"].stagger.get_value(), Stagger.CHARGE_SWEET_SPOT * 1.2, "on: sweet spot charges CHARGE_SWEET_SPOT x1.2")
	_expect(on_setup["audio"].sweet == 1, "on: sweet-spot accent plays once")
	_expect(int(on_setup["runtime"].presentation.get_debug_state().get("live_sweet", 0)) == 1, "on: a sweet-spot flash is live")
	var capped_gauge: float = Router.new().register_player_hit(Vector2(600.0, 690.0), 0.0, false, false, 480.0, context, on_setup["deps"])
	_near(capped_gauge, 500.0, "on: the sweet bonus respects the energy cap")
	var edge_gauge: float = Router.new().register_player_hit(Vector2(660.0, 690.0), 0.9, false, false, 100.0, context, on_setup["deps"])
	_near(edge_gauge, 160.0, "on: an edge hit gets momentum but no sweet bonus")
	var drive_gauge: float = Router.new().register_player_hit(Vector2(600.0, 690.0), 0.0, true, false, 100.0, context, on_setup["deps"])
	_near(drive_gauge, 100.0, "on: a drive hit still skips energy (and the sweet bonus)")
	# 정타 3 회(정타 2 + 드라이브 정타 1) + 가장자리 1 회, 모두 기세 x1.2. 합이 가득 참을 넘으면 100 에서 멈추고 대기한다.
	var router_total: float = (Stagger.CHARGE_SWEET_SPOT * 3.0 + Stagger.CHARGE_EDGE_HIT) * 1.2
	_near(on_setup["runtime"].stagger.get_value(), minf(router_total, Stagger.GAUGE_MAX), "on: every player hit class charges the stagger gauge")
	_expect(bool(on_setup["runtime"].stagger.is_pending_break()) == (router_total >= Stagger.GAUGE_MAX), "on: the router leg is pending exactly when it reached a full gauge")
	Experiment.debug_clear_override()


func _boss_return_production_path_contract() -> void:
	Experiment.debug_set_features(["stagger"])
	var setup := _runtime_setup(0)
	var runtime: Object = setup["runtime"]
	runtime.stagger.note_player_paddle_hit(0.5, 300.0, false, 0)
	var context := {
		"boss_pos": Vector2(300.0 + FIELD_W * 0.46 - 50.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"width": FIELD_W,
		"ai_mode": "champion",
		"boss_vel": 0.0,
	}
	var handler: Object = PostHitHandler.new()
	handler.apply(false, Vector2(300.0 + FIELD_W * 0.46, 70.0), Vector2(0.0, 9.0), 0.2, 100.0, false, false, false, 0.0, 0.0, false, false, 0.0, context, setup["deps"])
	_near(runtime.stagger.get_value(), Stagger.CHARGE_BOSS_SCRAMBLE_FAR, "the real boss post-hit path charges a 46% scramble")
	runtime.stagger.note_player_paddle_hit(0.5, 700.0, false, 0)
	context["boss_pos"] = Vector2(650.0, 25.0)
	handler.apply(false, Vector2(700.0, 70.0), Vector2(0.0, 9.0), 0.1, 100.0, false, true, false, 0.0, 0.0, false, false, 0.0, context, setup["deps"])
	var boss_path_total: float = Stagger.CHARGE_BOSS_SCRAMBLE_FAR + Stagger.CHARGE_SKILL_SHOT_RETURN
	_near(runtime.stagger.get_value(), boss_path_total, "returning a power smash charges CHARGE_SKILL_SHOT_RETURN through the real path")
	Experiment.debug_set_features([])
	runtime.stagger.note_player_paddle_hit(0.5, 300.0, false, 0)
	handler.apply(false, Vector2(1000.0, 70.0), Vector2(0.0, 9.0), 0.1, 100.0, false, true, false, 0.0, 0.0, false, false, 0.0, context, setup["deps"])
	_near(runtime.stagger.get_value(), boss_path_total, "off: the boss path never reaches the runtime")
	Experiment.debug_clear_override()


func _effects_tick_production_path_contract() -> void:
	Experiment.debug_set_features(["stagger"])
	var setup := _runtime_setup(0)
	var runtime: Object = setup["runtime"]
	var status: Object = setup["status"]
	var feedback: Object = Feedback.new()
	var deps := {
		"feedback": feedback,
		"status_effect_state": status,
		"scoring_feel_runtime": runtime,
		"audio": setup["audio"],
	}
	for _index in range(9):
		runtime.stagger.note_player_paddle_hit(0.8, 600.0, false, 0)
	_expect(runtime.stagger.is_pending_break(), "fixture: gauge is full")
	var controller: Object = EffectsController.new()
	controller.update(DELTA, _effects_context(Vector2(0.0, 8.0), false, setup["registry"]), deps)
	_expect(not bool(status.has_status_source("boss", "stun", Stagger.SOURCE)), "effects tick: no break while the ball falls to the player")
	controller.update(DELTA, _effects_context(Vector2(0.0, -8.0), true, setup["registry"]), deps)
	_expect(not bool(status.has_status_source("boss", "stun", Stagger.SOURCE)), "effects tick: hitstop frames never start a break")
	controller.update(DELTA, _effects_context(Vector2(0.0, -8.0), false, setup["registry"]), deps)
	_expect(bool(status.has_status_source("boss", "stun", Stagger.SOURCE)), "effects tick: the real controller starts the break")
	_expect(setup["audio"].posture_break == 1, "effects tick: the break accent plays once")
	_expect(bool(runtime.presentation.get_debug_state().get("break_active", false)), "effects tick: the break burst is live")
	controller.update(DELTA, _effects_context(Vector2(0.0, -8.0), false, setup["registry"]), deps)
	_expect(feedback.fixed_shake_offset.length() > 0.0, "effects tick: the break pushes a deterministic shake")
	_expect(bool(runtime.capture_score("player", setup["registry"])), "score capture: a player point on the live break shot is decisive")
	for _frame in range(30):
		status.update(1.0, {}, {})
	controller.update(DELTA, _effects_context(Vector2(0.0, -8.0), false, setup["registry"]), deps)
	_expect(not bool(status.has_status_source("boss", "stun", Stagger.SOURCE)), "fixture: the dizzy wore off before the ball arrived")
	_expect(bool(status.has_status_source("boss", "dash_block", Stagger.SOURCE)), "fixture: the dash block still lives (so lifting it below is not a timeout)")
	_expect(bool(runtime.capture_score("player", setup["registry"])), "score capture: still decisive after the dizzy (the boss never touched the break shot)")
	var return_context := {
		"boss_pos": Vector2(560.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"width": FIELD_W,
		"ai_mode": "champion",
		"boss_vel": 0.0,
	}
	PostHitHandler.new().apply(false, Vector2(610.0, 70.0), Vector2(0.0, 9.0), 0.1, 100.0, false, true, false, 0.0, 0.0, false, false, 0.0, return_context, setup["deps"])
	_expect(not bool(runtime.capture_score("player", setup["registry"])), "score capture: the real boss return path ends the decisive chance")
	_near(runtime.stagger.get_value(), 0.0, "the real boss return of the break shot refills nothing")
	controller.update(DELTA, _effects_context(Vector2(0.0, 8.0), false, setup["registry"]), deps)
	_expect(not bool(status.has_status_source("boss", "dash_block", Stagger.SOURCE)), "effects tick: the dash block lifts after the boss return")

	Experiment.debug_set_features([])
	var off_setup := _runtime_setup(0)
	for _index in range(9):
		off_setup["runtime"].stagger.note_player_paddle_hit(0.8, 600.0, false, 0)
	var off_deps := {
		"feedback": Feedback.new(),
		"status_effect_state": off_setup["status"],
		"scoring_feel_runtime": off_setup["runtime"],
		"audio": off_setup["audio"],
	}
	controller.update(DELTA, _effects_context(Vector2(0.0, -8.0), false, off_setup["registry"]), off_deps)
	_expect(not bool(off_setup["status"].has_status_source("boss", "stun", Stagger.SOURCE)), "off: the effects tick never breaks the boss")
	Experiment.debug_clear_override()


func _runtime_setup(rally_tier: int) -> Dictionary:
	var registry := Registry.new()
	var runtime: Object = Runtime.new()
	var status: Object = StatusState.new()
	var intensity := IntensityFake.new()
	intensity.tier = rally_tier
	var audio := AudioSpy.new()
	registry.modules["scoring_feel_runtime"] = runtime
	registry.modules["status_effect_state"] = status
	registry.modules["ball_intensity"] = intensity
	return {
		"registry": registry,
		"runtime": runtime,
		"status": status,
		"audio": audio,
		"deps": {
			"registry": registry,
			"ball_intensity": intensity,
			"status_effect_state": status,
			"audio": audio,
		},
	}


func _full_gauge(league: String) -> Object:
	var stagger: Object = Stagger.new()
	stagger.configure_league(league)
	while not stagger.is_pending_break():
		stagger.charge(Stagger.KIND_EDGE_HIT, 30.0, 0)
	# 채운 공에서는 무너지지 않으므로, 대기를 연 "다음 타구"(가운데, 충전 없음)까지 친 상태로 돌려준다.
	stagger.note_player_paddle_hit(0.5, 600.0, false, 0)
	return stagger


func _effects_context(ball_vel: Vector2, hitstop: bool, registry: Object) -> Dictionary:
	return {
		"current_msec": 0,
		"ai_mode": "champion",
		"width": FIELD_W,
		"ball_pos": Vector2(600.0, 400.0),
		"ball_vel": ball_vel,
		"ball_active": true,
		"waiting_for_serve": false,
		"boss_pos": Vector2(617.0, 25.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"short_hitstop_active": hitstop,
		"registry": registry,
		"dash_snapshot": {},
	}


func _ai_context(extra: Dictionary) -> Dictionary:
	var context := {
		"current_stage": 3,
		"ai_mode": "champion",
		"width": 760.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"boss_y": 25.0,
		"hitbox_padding": 5.0,
		"ball_size": 28.6,
		"boss_max_speed": 6.3175,
		"boss_movement_accel": 1.2,
		"boss_movement_decel": 1.2,
		"boss_movement_max_speed": 9.4,
		"boss_dash_enabled": false,
		"boss_mistake_chance": 0.0,
		"ball_active": true,
		"waiting_for_serve": false,
		"player_serves": true,
		"ball_pos": Vector2(650.0, 300.0),
		"ball_vel": Vector2(0.0, -8.0),
		"ball_impact_boost": 1.0,
		"ball_boost_decay_rate": 0.975,
		"ball_min_boost": 0.70,
	}
	context.merge(extra, true)
	return context


func _near(actual: float, expected: float, label: String) -> void:
	_expect(absf(actual - expected) <= 0.001, "%s (expected %.3f, got %.3f)" % [label, expected, actual])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("boss_stagger_gauge_smoke: " + label)
