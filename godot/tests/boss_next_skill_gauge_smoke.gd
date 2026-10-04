extends SceneTree

# 보스 다음 스킬 게이지(득점의 손맛 실험 B7, 2026-10-03) 씰.
#
#  1. 고르기: 레일 정렬 그대로 다음 카드 하나(준비 > 남은 시간 짧은 충전). 시전 중·다 씀·잠김·수호령은 빼고, 시전 중
#     카드만 남으면 그 카드.
#  2. 레일 일치: 1~7층 보스 19가지(변형·탑 산적·원숭이 포함)마다 실제 층 필러 드로어의 build_hud_obstacle_cards 가
#     게시하는 레일과 같은 상태 키·같은 카드 묶음이고, 게이지 카드 = 레일에서 시전 중이 아닌 첫 카드.
#  3. 엠블럼: 그 레일 카드마다 보스 스킬 엠블럼 카탈로그에 문양이 있고, 그 층 전투 진입 로딩(공통 11단계)이 준비하는
#     목록(get_stage_skill_ids)에 들었다. 레일 카드 그림이 없던 4층 비연·우레 카드도 엠블럼이 있다.
#  4. 생산 틱 관통: 실제 효과 틱(battle_effects_update_controller)으로 표본 간격·준비·주홍 표식·시전 터짐·다음 카드
#     교체·경타 정지·경기 끝 숨김·리셋 복귀. 반증: 기능을 끄면 카드 소유자를 한 번도 읽지 않는다.
#  5. 그리기: 트리에 붙은 CanvasItem 의 실제 _draw 에서 명령이 나가고, 기능을 끄면(사라진 뒤)·쓰러진 보스면 0.
#     생산 드로어는 peek 만 하고, 층 드로어는 배우 다음·공보다 먼저 부른다. 그리기 경로는 선·할당·카탈로그 조회 없음.
#  6. 엠블럼 준비 전후: 로딩 전(차가운 실행)에는 게이지가 엠블럼을 싣지 않고(로더 일 0) 카드 색 빛 띠가 판을 대신한다.
#     카탈로그 로딩 단계가 끝나면 다음 표본부터 판·문양이 그 띠를 한 장씩 바꾼다. 문양이 없는 카드는 판 안쪽 창 빛.
#  7. 배치: 판 30x40 = 원본 3:4, 문양 54장이 알파 경계 비율 그대로 안쪽 창 96% 에 가운데, 캡슐이 판 고리에 매달린다.

const Experiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const Runtime := preload("res://scripts/core/scoring_feel_runtime.gd")
const Source := preload("res://scripts/stages/common/boss_next_skill_source.gd")
const Presentation := preload("res://scripts/effects/boss_next_skill_presentation.gd")
const Catalog := preload("res://scripts/stages/common/boss_skill_emblem_catalog.gd")
const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")
const EffectsController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const EffectsDrawer := preload("res://scripts/core/battle_playfield_effects_drawer.gd")
const Feedback := preload("res://scripts/effects/battle_feedback_state.gd")
const StatusState := preload("res://scripts/status/status_effect_state.gd")
const Stage1Drawer := preload("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")
const Stage2Drawer := preload("res://scripts/stages/stage2/stage2_pillar_scene_drawer.gd")
const Stage5Drawer := preload("res://scripts/stages/stage5/stage5_hongryun_pillar_scene_drawer.gd")
const Stage6Drawer := preload("res://scripts/stages/stage6/stage6_tetriser_pillar_scene_drawer.gd")
const Stage7Drawer := preload("res://scripts/stages/stage7/stage7_akamu_pillar_scene_drawer.gd")
const DaljiCooldown := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_cooldown_state.gd")
const DaljiRenderer := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd")
const GaksiCooldown := preload("res://scripts/stages/stage1/stage1_gaksital_boss_skill_cooldown_state.gd")
const GaksiRenderer := preload("res://scripts/stages/stage1/stage1_gaksital_boss_skill_hud_renderer.gd")
const PodoCooldown := preload("res://scripts/stages/stage1/stage1_pododaejang_boss_skill_cooldown_state.gd")
const PodoRenderer := preload("res://scripts/stages/stage1/stage1_pododaejang_boss_skill_hud_renderer.gd")
const Sanjeok := preload("res://scripts/tower_ascent/tower_sanjeok_combat_state.gd")
const SanjeokRenderer := preload("res://scripts/tower_ascent/tower_sanjeok_skill_hud_renderer.gd")
const Monkey := preload("res://scripts/tower_ascent/tower_monkey_combat_state.gd")
const MonkeyRenderer := preload("res://scripts/tower_ascent/tower_monkey_skill_hud_renderer.gd")
const Stage2Router := preload("res://scripts/stages/stage2/stage2_boss_variant_skill_state.gd")
const Stage2Renderer := preload("res://scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd")
const Stage3Router := preload("res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd")
const Stage3Renderer := preload("res://scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd")
const Stage4Router := preload("res://scripts/stages/stage4/stage4_boss_variant_skill_state.gd")
const Stage4Renderer := preload("res://scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd")
const Stage5Router := preload("res://scripts/stages/stage5/stage5_boss_state.gd")
const Stage5Renderer := preload("res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd")
const Stage6State := preload("res://scripts/stages/stage6/stage6_tetriser_state.gd")
const Stage6Renderer := preload("res://scripts/stages/stage6/stage6_tetriser_boss_skill_hud_renderer.gd")
const Stage7State := preload("res://scripts/stages/stage7/stage7_akamu_state.gd")
const Stage7Renderer := preload("res://scripts/stages/stage7/stage7_akamu_boss_skill_hud_renderer.gd")

const DELTA := 1.0 / 60.0
const BOSS_POS := Vector2(600.0, 25.0)
const BOSS_SIZE := Vector2(100.0, 40.0)

var _failures: Array[String] = []
var _pending_prewarm: Array[Object] = []
var _cold_probe: Object = null
var _cold_count := 0


class Registry:
	extends RefCounted
	var modules: Dictionary = {}

	func get_instance(key: String) -> Object:
		return modules.get(key, null)

	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)


class TowerFlow:
	extends RefCounted
	var encounter_id := ""

	func get_event_combat_presentation_encounter() -> Dictionary:
		return {"encounter_id": encounter_id}


class SpinningTopFake:
	extends RefCounted
	var active := false

	func is_active() -> bool:
		return active

	func activate(_context: Dictionary, _deps: Dictionary) -> bool:
		active = true
		return true


class ScoreboardFake:
	extends RefCounted
	var pending_reset := false

	func has_pending_game_reset() -> bool:
		return pending_reset

	func is_active() -> bool:
		return false


class ProbeCanvas:
	extends Node2D
	var runtime: Object = null
	var presentation: Object = null
	var draw_context: Dictionary = {}
	var last_drawn := -1

	func _draw() -> void:
		last_drawn = 0
		if presentation != null:
			last_drawn = int(presentation.draw(self, Vector2.ZERO, draw_context["boss_pos"], draw_context["boss_paddle_size"], float(draw_context["width"])))
		elif runtime != null:
			last_drawn = int(runtime.draw_under_ball(self, Vector2.ZERO, draw_context))


class DrawSpy:
	extends RefCounted
	var calls := 0

	func draw_under_ball(_canvas: CanvasItem, _shake: Vector2, _context: Dictionary) -> int:
		calls += 1
		return 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_pick_order_contract()
	await _rail_parity_contract()
	# 엠블럼을 싣기 전(차가운 실행) → 1층 전투 진입 로딩과 같은 카탈로그 단계 → 나머지는 따뜻한 전투.
	await _cold_fallback_contract()
	await _prewarm_stage_emblems(1)
	await _warm_emblem_contract()
	_production_tick_contract()
	_fire_detection_contract()
	_side_contract()
	_layout_contract()
	_wiring_contract()
	await _draw_path_contract()
	Experiment.reset_cache_for_test()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("boss_next_skill_gauge_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _pick_order_contract() -> void:
	var slow := {"id": "slow", "status": "charging", "progress": 0.2, "sort_remaining": 9.0}
	var soon := {"id": "soon", "status": "charging", "progress": 0.8, "sort_remaining": 2.0}
	var ready := {"id": "ready", "status": "ready", "ready": true, "progress": 1.0}
	var casting := {"id": "casting", "status": "casting", "progress": 1.0}
	var used := {"id": "used", "status": "used", "used": true}
	var locked := {"id": "locked", "status": "locked"}
	var lingpet := {"id": "lingpet_skill", "status": "ready", "ready": true, "is_lingpet": true}
	_expect(str(Source.pick_next([slow, soon]).get("id", "")) == "soon", "the card with less time left is next")
	_expect(str(Source.pick_next([slow, soon, ready]).get("id", "")) == "ready", "a ready card is next")
	_expect(str(Source.pick_next([casting, slow, soon]).get("id", "")) == "soon", "a casting card is not the next card")
	_expect(str(Source.pick_next([used, locked, lingpet, slow]).get("id", "")) == "slow", "spent, locked and guardian cards are skipped")
	_expect(str(Source.pick_next([used, casting]).get("id", "")) == "casting", "only a casting card left: that card")
	_expect(Source.pick_next([used, locked, lingpet]).is_empty(), "nothing left: no card")
	_expect(Source.pick_next([]).is_empty(), "no rail: no card")
	_near(Source.fill_of(casting), 1.0, "casting fills the capsule like the rail card")
	_near(Source.fill_of(ready), 1.0, "ready fills the capsule")
	_near(Source.fill_of(slow), 0.2, "charging follows progress")
	_near(Source.fill_of(used), 0.0, "spent is empty")


func _rail_parity_contract() -> void:
	var cases: Array[Dictionary] = []
	cases.append(_case("dalji", 1, {"stage1_boss_variant": "dalji"}, {"stage1_dalji_boss_skill_cooldown_state": DaljiCooldown.new(), "stage1_dalji_boss_skill_hud_renderer": DaljiRenderer.new()}))
	cases.append(_case("gaksi", 1, {"stage1_boss_variant": "gaksital"}, {"stage1_gaksital_boss_skill_cooldown_state": GaksiCooldown.new(), "stage1_gaksital_boss_skill_hud_renderer": GaksiRenderer.new()}))
	cases.append(_case("podo", 1, {"stage1_boss_variant": "podo"}, {"stage1_pododaejang_boss_skill_cooldown_state": PodoCooldown.new(), "stage1_pododaejang_boss_skill_hud_renderer": PodoRenderer.new()}))
	var sanjeok_flow := TowerFlow.new()
	sanjeok_flow.encounter_id = "sanjeok"
	cases.append(_case("sanjeok", 1, {"stage1_boss_variant": "podo"}, {"tower_ascent_flow_owner": sanjeok_flow, "tower_sanjeok_combat_state": Sanjeok.new(), "tower_sanjeok_skill_hud_renderer": SanjeokRenderer.new(), "stage1_pododaejang_boss_skill_cooldown_state": PodoCooldown.new(), "stage1_pododaejang_boss_skill_hud_renderer": PodoRenderer.new()}))
	for variant in ["cheongringwi", "arachne", "molewang"]:
		var stage2: Object = Stage2Router.new()
		stage2.active_variant = variant
		cases.append(_case("stage2_" + variant, 2, {"stage_boss_variant": variant}, {"stage2_boss_skill_state": stage2, "stage2_boss_skill_hud_renderer": Stage2Renderer.new()}))
	var monkey_flow := TowerFlow.new()
	monkey_flow.encounter_id = "monkey_forest"
	cases.append(_case("monkey", 2, {}, {"tower_ascent_flow_owner": monkey_flow, "tower_monkey_combat_state": Monkey.new(), "tower_monkey_skill_hud_renderer": MonkeyRenderer.new(), "stage2_boss_skill_state": Stage2Router.new(), "stage2_boss_skill_hud_renderer": Stage2Renderer.new()}))
	for variant in ["yeonmyo", "alice", "teddy_bear"]:
		var stage3: Object = Stage3Router.new()
		stage3.active_variant = variant
		cases.append(_case("stage3_" + variant, 3, {"stage_boss_variant": variant}, {"stage3_boss_skill_state": stage3, "stage3_boss_skill_hud_renderer": Stage3Renderer.new()}))
	for variant in ["ponk", "biyeon", "ure"]:
		var stage4: Object = Stage4Router.new()
		stage4.set_variant(variant)
		cases.append(_case("stage4_" + variant, 4, {"stage_boss_variant": variant}, {"stage4_ponk_skill_state": stage4, "stage4_ponk_boss_skill_hud_renderer": Stage4Renderer.new()}))
	for variant in ["hongryun", "mukhyeon", "danhong"]:
		var stage5: Object = Stage5Router.new()
		stage5.set_variant(variant)
		cases.append(_case("stage5_" + variant, 5, {"stage_boss_variant": variant}, {"stage5_hongryun_state": stage5, "stage5_hongryun_boss_skill_hud_renderer": Stage5Renderer.new()}))
	cases.append(_case("stage6", 6, {}, {"stage6_tetriser_state": Stage6State.new(), "stage6_tetriser_boss_skill_hud_renderer": Stage6Renderer.new()}))
	cases.append(_case("stage7", 7, {}, {"stage7_akamu_state": Stage7State.new(), "stage7_akamu_boss_skill_hud_renderer": Stage7Renderer.new()}))
	_expect(cases.size() == 19, "fixture: 19 boss rails (got %d)" % cases.size())

	# 레일 순서가 갈리는 경우 하나: 달지 상모돌리기만 준비되면 레일 첫 카드와 게이지가 함께 상모돌리기로 바뀐다.
	var dalji_ready: Dictionary = _case("dalji_whip_ready", 1, {"stage1_boss_variant": "dalji"}, {"stage1_dalji_boss_skill_cooldown_state": DaljiCooldown.new(), "stage1_dalji_boss_skill_hud_renderer": DaljiRenderer.new()})
	dalji_ready["registry"].modules["stage1_dalji_boss_skill_cooldown_state"].reset_slot_cooldown("whip")
	cases.append(dalji_ready)
	# 생산 로딩처럼 레일 렌더러 프리웜을 끝낸다. 원숭이 렌더러는 카드 그림을 스레드 로더로 여러 프레임에 걸쳐 싣는다.
	for _frame in range(600):
		var still_loading: Array[Object] = []
		for renderer in _pending_prewarm:
			if not bool(renderer.prewarm_assets_step()):
				still_loading.append(renderer)
		_pending_prewarm = still_loading
		if _pending_prewarm.is_empty():
			break
		await process_frame
	_expect(_pending_prewarm.is_empty(), "fixture: every rail renderer finished its prewarm")

	var drawers := {
		1: Stage1Drawer.new(),
		2: Stage2Drawer.new(),
		3: Stage1Drawer.new(),
		4: Stage1Drawer.new(),
		5: Stage5Drawer.new(),
		6: Stage6Drawer.new(),
		7: Stage7Drawer.new(),
	}
	for test_case in cases:
		var label := str(test_case["label"])
		var registry: Registry = test_case["registry"]
		var context: Dictionary = test_case["context"]
		var keys: Dictionary = Source.resolve_rail_keys(context, {}, registry)
		var rail: Dictionary = Source.read_rail(context, {}, registry)
		_expect(not rail.is_empty(), "%s: the gauge reads a rail" % label)
		var skills: Array = rail.get("skills", [])
		var production: Dictionary = drawers[int(context["current_stage"])].build_hud_obstacle_cards(context.duplicate(true), registry)
		var cards: Array = production.get("cards", [])
		_expect(not cards.is_empty(), "%s: fixture: the production pillar drawer publishes the rail" % label)
		if cards.is_empty():
			continue
		_expect(str(cards[0].get("cooldown_key", "")) == str(keys.get("state_key", "")), "%s: same owner as the rail (%s vs %s)" % [label, cards[0].get("cooldown_key", ""), keys.get("state_key", "")])
		var rail_ids: Array[String] = []
		var first_live := ""
		for card in cards:
			var card_id := str(card.get("skill_id", ""))
			rail_ids.append(card_id)
			var entry: Dictionary = Source.find_entry(skills, card_id)
			_expect(not entry.is_empty(), "%s: rail card %s is in the gauge's list" % [label, card_id])
			if first_live.is_empty() and not entry.is_empty() and not Source.is_casting(entry) and not Source.is_spent(entry):
				first_live = card_id
		var gauge_ids: Array[String] = []
		for value in skills:
			gauge_ids.append(str((value as Dictionary).get("id", "")))
		rail_ids.sort()
		gauge_ids.sort()
		_expect(rail_ids == gauge_ids, "%s: the same card set as the rail (%s vs %s)" % [label, rail_ids, gauge_ids])
		var picked := str(Source.pick_next(skills).get("id", ""))
		_expect(picked == first_live, "%s: gauge card = first live rail card (%s vs %s)" % [label, picked, first_live])
		var stage := int(context["current_stage"])
		var stage_ids: Array = Catalog.get_stage_skill_ids(stage)
		for card_id in rail_ids:
			_expect(Catalog.has_emblem(card_id), "%s: card %s has a boss skill emblem" % [label, card_id])
			_expect(card_id in stage_ids, "%s: card %s is in the stage %d emblem loading list" % [label, card_id, stage])
	_expect(Source.read_rail({"current_stage": 8}, {}, Registry.new()).is_empty(), "no rail table for other stages")
	_expect(Source.read_rail({"current_stage": 1}, {}, null).is_empty(), "no registry: nothing")


func _case(label: String, stage: int, extra: Dictionary, modules: Dictionary) -> Dictionary:
	var registry := Registry.new()
	for key in modules:
		registry.modules[key] = modules[key]
		# 생산 로딩처럼 레일 렌더러 프리웜을 끝낸다(산적·원숭이 렌더러는 프리웜 때만 카드 그림을 싣는다).
		var module: Object = modules[key]
		if str(key).ends_with("_renderer") and module.has_method("prewarm_assets_step"):
			var done := false
			for _step in range(400):
				if bool(module.prewarm_assets_step()):
					done = true
					break
			if not done:
				_pending_prewarm.append(module)
	var context := {
		"current_stage": stage,
		"width": 760.0,
		"ai_mode": "champion",
		"ball_active": true,
		"waiting_for_serve": false,
		"view_size": Vector2(1920.0, 1080.0),
		"game_offset": Vector2(413.0, 0.0),
		"game_size": Vector2(1094.0, 1080.0),
		"boss_pos": BOSS_POS,
		"boss_paddle_width": BOSS_SIZE.x,
		"boss_hitbox_height": BOSS_SIZE.y,
	}
	context.merge(extra, true)
	return {"label": label, "registry": registry, "context": context}


func _production_tick_contract() -> void:
	Experiment.debug_set_features(["boss_next_skill"])
	var setup := _production_setup()
	var runtime: Object = setup["runtime"]
	var cooldown: Object = setup["cooldown"]
	var controller: Object = EffectsController.new()
	var presentation: Object = runtime.next_skill_presentation
	controller.update(DELTA, _effects_context(setup["registry"], false), setup["deps"])
	var state: Dictionary = presentation.get_debug_state()
	_expect(int(state["ingest_count"]) == 1, "the first effects tick samples the rail at once")
	_expect(str(state["card_id"]) == "spinning_top", "fresh dalji: 팽이치기 (shorter cooldown) is next (got %s)" % state["card_id"])
	_expect(not bool(state["hit_trigger"]), "팽이치기 is instant: no cinnabar mark")
	_expect(bool(state["plate_ready"]) and bool(state["symbol_ready"]), "the first sample picks up the stage-loaded plate and 팽이치기 symbol")
	_expect(state["symbol_source"] == Catalog.get_symbol_alpha_rect("spinning_top"), "the symbol is cut at its own alpha box")
	for _frame in range(8):
		controller.update(DELTA, _effects_context(setup["registry"], false), setup["deps"])
	state = presentation.get_debug_state()
	_expect(int(state["ingest_count"]) == 3, "the rail is read every 3 frames, not every frame (got %d samples in 9 frames)" % int(state["ingest_count"]))
	_expect(float(state["visibility"]) > 0.0, "the gauge fades in")

	cooldown.reset_slot_cooldown("whip")
	_tick(controller, setup, 3)
	state = presentation.get_debug_state()
	_expect(str(state["card_id"]) == "whip", "a ready 상모돌리기 jumps ahead (got %s)" % state["card_id"])
	_expect(bool(state["ready"]) and bool(state["hit_trigger"]), "ready, with the boss-hit cinnabar mark")
	_expect(state["symbol_source"] == Catalog.get_symbol_alpha_rect("whip"), "the ready card brings its own symbol")
	_near(float(state["target_fill"]), 1.0, "a ready card fills the capsule")

	var fires_before := int(state["fire_count"])
	_expect(bool(cooldown.consume_on_hit("whip", {}, {})), "fixture: the boss contact casts the whip (production consume)")
	_tick(controller, setup, 3)
	state = presentation.get_debug_state()
	_expect(int(state["fire_count"]) == fires_before + 1, "the cast bursts the whip symbol once")
	_expect(str(state["card_id"]) == "spinning_top", "and the next card takes its place (got %s)" % state["card_id"])
	_tick(controller, setup, 9)
	_expect(int(presentation.get_debug_state()["fire_count"]) == fires_before + 1, "a casting card does not burst again")

	var samples_before := int(presentation.get_debug_state()["ingest_count"])
	for _frame in range(9):
		controller.update(DELTA, _effects_context(setup["registry"], true), setup["deps"])
	_expect(int(presentation.get_debug_state()["ingest_count"]) == samples_before, "short hitstop: no rail reads")

	var scoreboard := ScoreboardFake.new()
	scoreboard.pending_reset = true
	setup["registry"].modules["scoreboard_state"] = scoreboard
	runtime.commit_score("boss", false, null, setup["registry"])
	_tick(controller, setup, 30)
	state = presentation.get_debug_state()
	_expect(str(state["card_id"]) == "" and is_zero_approx(float(state["visibility"])), "a finished match hides the gauge until the next battle")
	runtime.reset()
	_expect(not bool(presentation.get_debug_state()["symbol_ready"]), "reset drops the held emblem (the next battle may be another boss)")
	_tick(controller, setup, 3)
	_expect(str(presentation.get_debug_state()["card_id"]) != "", "the battle boundary (reset) brings it back")
	_expect(bool(presentation.get_debug_state()["symbol_ready"]), "and the new battle picks its emblem up again")

	Experiment.debug_set_features(["stagger"])
	var off := _production_setup()
	off["cooldown"].reset_slot_cooldown("whip")
	_tick(controller, off, 9)
	_expect(int(off["runtime"].next_skill_presentation.get_debug_state()["ingest_count"]) == 0, "off: the rail owner is never read")
	_expect(not bool(off["runtime"].next_skill_presentation.get_debug_state()["symbol_ready"]), "off: no emblem is held")
	_expect(not bool(off["runtime"].next_skill_presentation.has_visible_work()), "off: nothing to draw")

	# 켠 채로 그리다가 끄면 사라진다(게임 중 스위치를 바꿔도 남지 않는다).
	Experiment.debug_set_features(["boss_next_skill"])
	_tick(controller, setup, 6)
	_expect(bool(presentation.has_visible_work()), "fixture: visible while on")
	Experiment.debug_set_features(["stagger"])
	_tick(controller, setup, 24)
	_expect(not bool(presentation.has_visible_work()), "switched off mid-battle: the gauge fades out")
	Experiment.debug_clear_override()


func _fire_detection_contract() -> void:
	Experiment.debug_set_features(["boss_next_skill"])
	var setup := _production_setup()
	var runtime: Object = setup["runtime"]
	var cooldown: Object = setup["cooldown"]
	var controller: Object = EffectsController.new()
	var spinning_top := SpinningTopFake.new()
	# 1층 팽이는 준비되는 그 틱에 바로 시전한다: 표본에 "준비"가 찍히지 않아도 가득 찼던 카드가 시전이면 터진다.
	cooldown.skill_runtime["spinning_top"]["timer"] = 959.5
	_tick(controller, setup, 1)
	var state: Dictionary = runtime.next_skill_presentation.get_debug_state()
	_expect(str(state["card_id"]) == "spinning_top" and float(state["target_fill"]) > 0.95, "fixture: 팽이치기 almost full")
	cooldown.update(1.0, {"current_stage": 1, "ball_active": true}, {"stage1_dalji_spinning_top_skill_state": spinning_top})
	_expect(spinning_top.active, "fixture: the owner casts 팽이치기 the tick it is ready")
	_tick(controller, setup, 3)
	state = runtime.next_skill_presentation.get_debug_state()
	_expect(int(state["fire_count"]) == 1, "an instant cast without a sampled ready still bursts")
	_expect(str(state["card_id"]) == "whip", "상모돌리기 is next while 팽이 spins")

	# 남은 카드가 모두 시전 중이면 게이지는 시전 중인 카드를 보여 준다. 그 카드는 한 번만 터진다(매 표본 다시 터지지 않는다).
	cooldown.reset_slot_cooldown("whip")
	_tick(controller, setup, 3)
	_expect(str(runtime.next_skill_presentation.get_debug_state()["card_id"]) == "whip", "fixture: a ready whip while 팽이 spins")
	var fires_before := int(runtime.next_skill_presentation.get_debug_state()["fire_count"])
	_expect(bool(cooldown.consume_on_hit("whip", {}, {})), "fixture: the whip is cast too")
	_tick(controller, setup, 12)
	state = runtime.next_skill_presentation.get_debug_state()
	_expect(bool(state["casting"]), "every card casting: the gauge shows a casting card")
	_expect(int(state["fire_count"]) == fires_before + 1, "the whip bursts once; a casting card shown for four samples never bursts again (got %d)" % (int(state["fire_count"]) - fires_before))

	# 반증: 73% 찬 카드가 다른 이유로 비워지면(전투 리셋 등) 시전으로 세지 않는다. 0.5 이상 줄었으니 문턱(0.85)이 가른다.
	var other := _production_setup()
	other["cooldown"].skill_runtime["spinning_top"]["timer"] = 700.0
	_tick(controller, other, 1)
	other["cooldown"].reset()
	_tick(controller, other, 3)
	_expect(int(other["runtime"].next_skill_presentation.get_debug_state()["fire_count"]) == 0, "negative control: a half-full card reset to zero is not a cast")
	Experiment.debug_clear_override()


func _side_contract() -> void:
	_expect(Presentation.resolve_side(Vector2(600.0, 25.0), -1.0, 760.0) < 0.0, "the gauge sits left of the boss")
	_expect(Presentation.resolve_side(Vector2(4.0, 25.0), -1.0, 760.0) > 0.0, "760 field: a boss on the left wall flips it right")
	_expect(Presentation.resolve_side(Vector2(30.0, 25.0), 1.0, 760.0) > 0.0, "it stays right until the boss leaves the wall (no flicker)")
	_expect(Presentation.resolve_side(Vector2(80.0, 25.0), 1.0, 760.0) < 0.0, "and returns left with room to spare")
	# 1334 전장: 카드 레일 틀이 전장 안 왼쪽 위(x 66~193)에 있다. 게이지는 그 위로 들어가지 않는다.
	_expect(Presentation.resolve_side(Vector2(150.0, 25.0), -1.0, 1334.0) > 0.0, "1334 field: next to the in-field card rail it flips right")
	_expect(Presentation.resolve_side(Vector2(150.0, 25.0), -1.0, 760.0) < 0.0, "control: the same spot on a 760 field stays left (the rail is in the pillar)")
	_expect(Presentation.resolve_side(Vector2(260.0, 25.0), 1.0, 1334.0) < 0.0, "1334 field: clear of the rail it returns left")
	var limit_x: float = Presentation.WIDE_RAIL_CLEAR_X + Presentation.SIDE_GAP + Presentation.PLATE_RADIUS
	_expect(Presentation.resolve_side(Vector2(limit_x, 25.0), -1.0, 1334.0) < 0.0, "fixture: the last boss x that keeps the gauge left")
	var left_at_limit: Vector2 = Presentation.emblem_center(Vector2(limit_x, 25.0), BOSS_SIZE, -1.0, 1334.0)
	_expect(left_at_limit.x - Presentation.PLATE_SIZE.x * 0.5 >= Presentation.WIDE_RAIL_CLEAR_X - 0.001, "a left gauge never reaches the rail frame")
	var left: Vector2 = Presentation.emblem_center(BOSS_POS, BOSS_SIZE, -1.0, 1334.0)
	var right: Vector2 = Presentation.emblem_center(BOSS_POS, BOSS_SIZE, 1.0, 1334.0)
	_expect(left.x < BOSS_POS.x and right.x > BOSS_POS.x + BOSS_SIZE.x, "left side is left of the hitbox, right side right of it")
	var bounds: Rect2 = Presentation.gauge_bounds(Vector2(1280.0, 25.0), BOSS_SIZE, 1.0, 1334.0)
	_expect(bounds.end.x <= 1334.0, "the gauge never leaves the field")


# 차가운 실행: 이 층 엠블럼을 아직 아무도 싣지 않았다. 게이지는 표본을 받아도 로더를 부르지 않고 빛 띠로 그린다.
func _cold_fallback_contract() -> void:
	_expect(Catalog.peek_plate() == null and Catalog.peek_emblem("spinning_top") == null, "fixture: no emblem is loaded yet")
	var before: Dictionary = Catalog.get_prewarm_debug_snapshot()
	var presentation: Object = Presentation.new()
	presentation.ingest("spinning_top", 0.5, false, false, Color(0.9, 0.6, 0.2), false, 0.0, false)
	presentation.update(0.5, true)
	var state: Dictionary = presentation.get_debug_state()
	_expect(not bool(state["plate_ready"]) and not bool(state["symbol_ready"]), "cold: the gauge holds no emblem")
	var count: int = await _probe_draw(presentation)
	_expect(Catalog.get_prewarm_debug_snapshot() == before, "cold: sampling and drawing a card schedules no emblem load (%s)" % Catalog.get_prewarm_debug_snapshot())
	_expect(count >= 8, "cold: the capsule and the card-colour band stand in for the plate (%d commands)" % count)
	_cold_probe = presentation
	_cold_count = count


# 1층 전투 진입 로딩이 부르는 카탈로그 단계 그대로(prewarm_ids → 끝날 때까지 prewarm_step, 단계마다 한 프레임).
func _prewarm_stage_emblems(stage: int) -> void:
	Catalog.prewarm_ids(Catalog.get_stage_skill_ids(stage))
	var deadline := Time.get_ticks_msec() + 30000
	while not Catalog.prewarm_step() and Time.get_ticks_msec() < deadline:
		await process_frame
	var snapshot: Dictionary = Catalog.get_prewarm_debug_snapshot()
	_expect(int(snapshot["pending"]) == 0 and (snapshot["failed_ids"] as Array).is_empty(), "fixture: stage %d emblems loaded through the catalog step (%s)" % [stage, snapshot])


func _warm_emblem_contract() -> void:
	var presentation: Object = _cold_probe
	_expect(presentation != null, "fixture: the cold gauge is kept")
	if presentation == null:
		return
	presentation.ingest("spinning_top", 0.5, false, false, Color(0.9, 0.6, 0.2), false, 0.0, false)
	var state: Dictionary = presentation.get_debug_state()
	_expect(bool(state["plate_ready"]) and bool(state["symbol_ready"]), "warm: the next sample picks up the loaded plate and symbol")
	var count: int = await _probe_draw(presentation)
	_expect(count == _cold_count + 1, "warm: the plate and its symbol replace the band one for one (%d vs cold %d)" % [count, _cold_count])
	presentation.ingest("not_a_boss_card", 0.5, false, false, Color(0.9, 0.6, 0.2), false, 0.0, false)
	presentation.update(0.5, true)
	state = presentation.get_debug_state()
	_expect(bool(state["plate_ready"]) and not bool(state["symbol_ready"]) and state["symbol_source"] == Rect2(), "a card without an emblem keeps the plate")
	var unknown: int = await _probe_draw(presentation)
	_expect(unknown == count, "and its window light stands in for the symbol one for one (%d vs %d)" % [unknown, count])


func _layout_contract() -> void:
	_expect(Presentation.PLATE_SIZE == Vector2(30.0, 40.0), "the plate is 30x40 game units (gate A review: 1080p 43x58 px)")
	_expect(is_equal_approx(Presentation.PLATE_SIZE.x / Presentation.PLATE_SIZE.y, Presentation.PLATE_SOURCE_SIZE.x / Presentation.PLATE_SOURCE_SIZE.y), "and keeps the plate art's 3:4")
	var plate_texture: Texture2D = Catalog.peek_plate()
	_expect(plate_texture != null and plate_texture.get_size() == Presentation.PLATE_SOURCE_SIZE, "the loaded plate is the 192x256 source")
	_expect(Presentation.PLATE_INNER_PX == Catalog.get_plate_inner_rect() and Presentation.PLATE_RING_PX == Catalog.get_plate_ring_anchor(), "the layout uses the catalog's measured window and ring")
	var center := Vector2(300.0, 60.0)
	var plate: Rect2 = Presentation.plate_rect(center)
	var window: Rect2 = Presentation.inner_window(plate)
	var ids: Array = Catalog.get_symbol_ids()
	_expect(ids.size() == 54, "fixture: 54 symbols")
	for value in ids:
		var id := str(value)
		var source: Rect2 = Catalog.get_symbol_alpha_rect(id)
		_expect(source.has_area() and Rect2(Vector2.ZERO, Vector2(256.0, 256.0)).encloses(source), "%s: the alpha box lies inside the 256 symbol" % id)
		var rect: Rect2 = Presentation.symbol_rect(plate, source)
		_expect(window.grow(0.001).encloses(rect), "%s: the symbol stays inside the plate window" % id)
		_near(maxf(rect.size.x / window.size.x, rect.size.y / window.size.y), Presentation.SYMBOL_FILL, "%s: the symbol fills 96%% of the window on its tight side" % id)
		_expect(absf(rect.size.x / rect.size.y - source.size.x / source.size.y) < 0.001, "%s: the symbol keeps its aspect" % id)
		_expect(rect.get_center().distance_to(window.get_center()) < 0.001, "%s: the symbol is centered in the window" % id)
	var capsule: Rect2 = Presentation.capsule_rect(center)
	var ring: Vector2 = Presentation.plate_point(plate, Presentation.PLATE_RING_PX)
	_expect(absf(capsule.get_center().x - ring.x) < 0.001, "the capsule hangs straight under the plate ring")
	_expect(capsule.position.y > ring.y and capsule.position.y < plate.end.y, "its head starts just under the ring, behind the ring's lower loop")
	var mark: Vector2 = Presentation.plate_point(plate, Presentation.HIT_MARK_PX)
	var glint: Vector2 = Presentation.plate_point(plate, Presentation.READY_GLINT_PX)
	_expect(mark.x > center.x and mark.y < window.position.y, "the cinnabar mark sits on the top-right scroll, above the window")
	_expect(glint.x < center.x and glint.y < window.position.y, "the ready glint sits on the top-left scroll, above the window")


func _probe_draw(presentation: Object) -> int:
	var canvas := ProbeCanvas.new()
	canvas.name = "BossNextSkillEmblemProbe"
	canvas.presentation = presentation
	canvas.draw_context = {"boss_pos": BOSS_POS, "boss_paddle_size": BOSS_SIZE, "width": 1334.0}
	root.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var drawn: int = canvas.last_drawn
	canvas.queue_free()
	await process_frame
	return drawn


func _wiring_contract() -> void:
	var scene_source := FileAccess.get_file_as_string("res://scripts/core/battle_playfield_scene_drawer.gd")
	var draw_body: String = SourceContractFunctionBody.extract(scene_source, "func draw(")
	_expect(not draw_body.is_empty(), "fixture: the playfield draw body is found")
	var actors_at := draw_body.find("effects_drawer.draw_actors(")
	var gauge_at := draw_body.find("effects_drawer.draw_scoring_feel_under_ball(")
	var ball_effects_at := draw_body.find("ball_drawer.draw_ball_effects(")
	var ball_at := draw_body.find("ball_drawer.draw_ball(")
	_expect(actors_at > 0 and gauge_at > actors_at, "the gauge is drawn after the actors (beside the boss)")
	_expect(ball_effects_at > gauge_at and ball_at > gauge_at, "and before the ball and its effects (it never covers the ball)")

	var presentation := FileAccess.get_file_as_string("res://scripts/effects/boss_next_skill_presentation.gd")
	for stroke in ["draw_line(", "draw_arc(", "draw_polyline(", "draw_rect(", "draw_circle(", "draw_colored_polygon("]:
		_expect(not presentation.contains(stroke), "the gauge draws no %s (ink and light only)" % stroke)
	for section in ["func draw(", "func _draw_capsule(", "func _draw_emblem(", "func _draw_fire(", "func _draw_band("]:
		var body: String = SourceContractFunctionBody.extract(presentation, section)
		_expect(not body.is_empty(), "fixture: %s found" % section)
		for forbidden in [".new(", ".append(", "Image", "load(", "duplicate(", "BossSkillEmblemCatalog."]:
			_expect(not body.contains(forbidden), "%s allocates and looks up nothing (%s)" % [section, forbidden])
	var gauge_code := _code_only(presentation) + _code_only(FileAccess.get_file_as_string("res://scripts/core/scoring_feel_runtime.gd"))
	for loader_call in ["prewarm_ids(", "prewarm_step(", "ResourceLoader"]:
		_expect(not gauge_code.contains(loader_call), "the gauge never loads emblems itself (%s): stage loading owns them" % loader_call)
	var source := _code_only(FileAccess.get_file_as_string("res://scripts/stages/common/boss_next_skill_source.gd"))
	for mutator in ["consume_on_hit", "register_boss_hit", "reset_slot_cooldown", "set_variant", "activate", "append_entry", "get_instance("]:
		_expect(not source.contains("." + mutator), "the rail reader never calls %s (read-only, peek only)" % mutator)


# 주석을 뺀 코드 줄만(주석이 금지 호출 이름을 설명하느라 그 이름을 담을 수 있다).
func _code_only(text: String) -> String:
	var lines: PackedStringArray = []
	for line in text.split("\n"):
		var hash_at := line.find("#")
		lines.append(line if hash_at < 0 else line.substr(0, hash_at))
	return "\n".join(lines)


func _draw_path_contract() -> void:
	Experiment.debug_set_features(["boss_next_skill"])
	var setup := _production_setup()
	var runtime: Object = setup["runtime"]
	var controller: Object = EffectsController.new()
	setup["cooldown"].skill_runtime["spinning_top"]["timer"] = 480.0
	_tick(controller, setup, 20)
	var canvas := ProbeCanvas.new()
	canvas.name = "BossNextSkillProbe"
	canvas.runtime = runtime
	canvas.draw_context = {"boss_pos": BOSS_POS, "boss_paddle_size": BOSS_SIZE, "width": 1334.0, "boss_render_interpolation_enabled": false}
	root.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var charging: int = canvas.last_drawn
	_expect(charging >= 9, "a real _draw paints the capsule, the plate and the symbol (commands %d)" % charging)
	setup["cooldown"].reset_slot_cooldown("whip")
	_tick(controller, setup, 20)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(canvas.last_drawn > charging, "a ready boss-hit card adds its mark and glint (%d vs %d)" % [canvas.last_drawn, charging])
	canvas.draw_context["boss_defeated_by_health"] = true
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(canvas.last_drawn == 0, "a defeated boss shows no gauge")
	canvas.draw_context.erase("boss_defeated_by_health")
	Experiment.debug_set_features(["stagger"])
	_tick(controller, setup, 24)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(canvas.last_drawn == 0, "switched off: the faded gauge draws nothing")

	var drawer: Object = EffectsDrawer.new()
	var spy := DrawSpy.new()
	var spy_registry := Registry.new()
	spy_registry.modules["scoring_feel_runtime"] = spy
	drawer.draw_scoring_feel_under_ball(canvas, spy_registry, Vector2.ZERO, {})
	_expect(spy.calls == 1, "the under-ball pass peeks the cached runtime and draws it")
	drawer.draw_scoring_feel_under_ball(canvas, Registry.new(), Vector2.ZERO, {})
	drawer.draw_scoring_feel_under_ball(RefCounted.new(), spy_registry, Vector2.ZERO, {})
	_expect(spy.calls == 1, "no cached runtime or a non-canvas draws nothing")
	canvas.queue_free()
	await process_frame
	Experiment.debug_clear_override()


func _production_setup() -> Dictionary:
	var registry := Registry.new()
	var runtime: Object = Runtime.new()
	var cooldown: Object = DaljiCooldown.new()
	var status: Object = StatusState.new()
	registry.modules["scoring_feel_runtime"] = runtime
	registry.modules["status_effect_state"] = status
	registry.modules["stage1_dalji_boss_skill_cooldown_state"] = cooldown
	registry.modules["stage1_dalji_boss_skill_hud_renderer"] = DaljiRenderer.new()
	return {
		"registry": registry,
		"runtime": runtime,
		"cooldown": cooldown,
		"deps": {
			"feedback": Feedback.new(),
			"status_effect_state": status,
			"scoring_feel_runtime": runtime,
		},
	}


func _tick(controller: Object, setup: Dictionary, frames: int) -> void:
	for _frame in range(frames):
		controller.update(DELTA, _effects_context(setup["registry"], false), setup["deps"])


func _effects_context(registry: Object, hitstop: bool) -> Dictionary:
	return {
		"current_msec": 0,
		"current_stage": 1,
		"stage1_boss_variant": "dalji",
		"ai_mode": "champion",
		"width": 1334.0,
		"ball_pos": Vector2(650.0, 400.0),
		"ball_vel": Vector2(0.0, 8.0),
		"ball_size": 10.0,
		"ball_active": true,
		"waiting_for_serve": false,
		"boss_pos": BOSS_POS,
		"boss_paddle_width": BOSS_SIZE.x,
		"boss_hitbox_height": BOSS_SIZE.y,
		"boss_paddle_size": BOSS_SIZE,
		"short_hitstop_active": hitstop,
		"registry": registry,
	}


func _near(actual: float, expected: float, label: String) -> void:
	if not is_equal_approx(actual, expected):
		_failures.append("boss_next_skill_gauge_smoke: %s (expected %.3f, got %.3f)" % [label, expected, actual])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("boss_next_skill_gauge_smoke: " + label)
