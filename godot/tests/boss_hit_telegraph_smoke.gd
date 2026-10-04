extends SceneTree

# 보스 적중 예고(득점의 손맛 실험 B6) 봉인 (2026-09-29).
#
# 계약:
#  1. 창 기하: 공 중심이 보스 접촉선(히트박스 아래 + 공 크기)에 닿기까지 남은 프레임. 보스 쪽이 아니면 -1.
#  2. 판정 횟수: 창에 들어온 첫 틱에 한 번, 무장 전이면 4프레임마다 다시. 무장 뒤·창 밖에서는 카드 소유자를 읽지 않는다.
#  3. 예고 = 실제 발동(예고하는 17장 전부): 카드 소유자를 준비 상태로 만들어 예고 판정을 본 뒤, 실제 접촉 함수를 불러
#     카드가 정말 나가는지 대조한다. 준비 안 됨·이미 발동 중(채찍·소용돌이·포승·거미줄·솜뭉치·명상)·스턴(비연·묵현)·
#     구로미 각성·인왕 문맥·파법호신결(막히는 카드)이면 예고가 없고 접촉도 카드를 내지 않는다(또는 막힌다). 막히지 않는
#     카드(옥토비탄·거미줄)는 파법호신결 중에도 예고한다. 확률 카드(7층)는 예고하지 않는다. 소유자 필드 이름이 바뀌면
#     여기서 RED 가 된다(예고가 조용히 사라지지 않게).
#  4. 생산 경로: 실제 효과 컨트롤러 → scoring_feel_runtime 이 달지 채찍 준비 + 다가오는 공이면 무장하고 연출이 보인다.
#     공이 돌아서면 풀리고, 기능 목록에 hit_telegraph 가 없으면 판정도 연출도 없다.

const Experiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const Runtime := preload("res://scripts/core/scoring_feel_runtime.gd")
const Sources := preload("res://scripts/stages/common/boss_hit_telegraph_sources.gd")
const TelegraphState := preload("res://scripts/stages/common/boss_hit_telegraph_state.gd")
const StatusState := preload("res://scripts/status/status_effect_state.gd")
const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")
const EffectsController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const Feedback := preload("res://scripts/effects/battle_feedback_state.gd")
const DaljiCooldown := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_cooldown_state.gd")
const DaljiWhip := preload("res://scripts/stages/stage1/stage1_dalji_whip_skill_state.gd")
const Sanjeok := preload("res://scripts/tower_ascent/tower_sanjeok_combat_state.gd")
const GaksiCooldown := preload("res://scripts/stages/stage1/stage1_gaksital_boss_skill_cooldown_state.gd")
const GaksiFanWind := preload("res://scripts/stages/stage1/stage1_gaksital_fan_wind_skill_state.gd")
const PodoCooldown := preload("res://scripts/stages/stage1/stage1_pododaejang_boss_skill_cooldown_state.gd")
const PodoArrestRope := preload("res://scripts/stages/stage1/stage1_pododaejang_arrest_rope_skill_state.gd")
const Stage2Router := preload("res://scripts/stages/stage2/stage2_boss_variant_skill_state.gd")
const Stage3Router := preload("res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd")
const Stage4Router := preload("res://scripts/stages/stage4/stage4_boss_variant_skill_state.gd")
const Stage5Router := preload("res://scripts/stages/stage5/stage5_boss_state.gd")

const DELTA := 1.0 / 60.0
const BOSS_POS := Vector2(600.0, 25.0)
const BOSS_SIZE := Vector2(100.0, 40.0)
const BALL_SIZE := 10.0

var _failures: Array[String] = []


class Registry:
	extends RefCounted
	var modules: Dictionary = {}

	func get_instance(key: String) -> Object:
		return modules.get(key, null)

	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)


class ParryRuntime:
	extends RefCounted
	var active := false
	var parried: Array[String] = []

	func is_perk_fusion_boss_skill_parry_active() -> bool:
		return active

	func try_parry_perk_fusion_boss_skill(skill_id: String, _label: String, _pos: Vector2) -> Dictionary:
		if active:
			parried.append(skill_id)
		return {"parried": active}


class TowerFlow:
	extends RefCounted
	var encounter_id := ""

	func get_event_combat_presentation_encounter() -> Dictionary:
		return {"encounter_id": encounter_id}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_window_geometry_contract()
	_evaluation_cadence_contract()
	_dalji_whip_contract()
	_sanjeok_contract()
	_alice_parry_exemption_contract()
	_biyeon_stun_contract()
	_hongryun_contract()
	_stage1_variant_cards_contract()
	_stage2_cards_contract()
	_stage3_default_and_teddy_contract()
	_ponk_meditation_contract()
	_mukhyeon_contract()
	_probabilistic_exclusion_contract()
	_production_path_contract()
	_light_not_stroke_contract()
	Experiment.reset_cache_for_test()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("boss_hit_telegraph_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _window_geometry_contract() -> void:
	# 접촉선 = 25 + 40 + 10 = 75. 공 y 267, 위로 8px/프레임 → 24프레임.
	_near(TelegraphState.frames_to_boss_contact(Vector2(650.0, 267.0), Vector2(0.0, -8.0), BALL_SIZE, BOSS_POS, BOSS_SIZE), 24.0, "24 frames from the boss contact line")
	_near(TelegraphState.frames_to_boss_contact(Vector2(650.0, 267.0), Vector2(0.0, 8.0), BALL_SIZE, BOSS_POS, BOSS_SIZE), -1.0, "a ball flying at the player is never in the window")
	_near(TelegraphState.frames_to_boss_contact(Vector2(650.0, 60.0), Vector2(0.0, -8.0), BALL_SIZE, BOSS_POS, BOSS_SIZE), -1.0, "a ball already past the contact line is out")


func _evaluation_cadence_contract() -> void:
	var state: Object = TelegraphState.new()
	var far := Vector2(650.0, 500.0)
	_expect(not state.step_window(1.0, far, Vector2(0.0, -8.0), BALL_SIZE, BOSS_POS, BOSS_SIZE, true), "outside the window: no owner read")
	var inside := Vector2(650.0, 250.0)
	_expect(state.step_window(1.0, inside, Vector2(0.0, -8.0), BALL_SIZE, BOSS_POS, BOSS_SIZE, true), "entering the window asks for one owner read")
	_expect(not state.commit_evaluation(""), "no card: not armed")
	var reads := 0
	for frame in range(8):
		if state.step_window(1.0, inside - Vector2(0.0, 8.0 * float(frame + 1)), Vector2(0.0, -8.0), BALL_SIZE, BOSS_POS, BOSS_SIZE, true):
			reads += 1
			state.commit_evaluation("" if reads < 2 else "whip")
	_expect(reads == 2, "unarmed: the owner is read again every 4 frames (%d reads in 8 frames)" % reads)
	_expect(state.is_armed() and state.get_armed_card() == "whip", "a card that becomes ready inside the window still arms")
	_expect(not state.step_window(1.0, Vector2(650.0, 150.0), Vector2(0.0, -8.0), BALL_SIZE, BOSS_POS, BOSS_SIZE, true), "armed: no further owner reads")
	_expect(state.get_side() > 0.0, "a ball landing right of the boss center puts the mark on the right")
	state.step_window(1.0, Vector2(650.0, 150.0), Vector2(0.0, 8.0), BALL_SIZE, BOSS_POS, BOSS_SIZE, true)
	_expect(not state.is_armed(), "the ball turning away disarms")
	_expect(state.step_window(1.0, Vector2(560.0, 250.0), Vector2(-1.0, -8.0), BALL_SIZE, BOSS_POS, BOSS_SIZE, true), "a new approach reads again")
	_expect(state.get_side() < 0.0, "a ball landing left of the boss center puts the mark on the left")
	_expect(not state.step_window(1.0, Vector2(560.0, 250.0), Vector2(0.0, -8.0), BALL_SIZE, BOSS_POS, BOSS_SIZE, false), "a dead ball (serve wait, scoreboard) never reads")


func _dalji_whip_contract() -> void:
	var registry := Registry.new()
	var cooldown: Object = DaljiCooldown.new()
	var whip: Object = DaljiWhip.new()
	registry.modules["stage1_dalji_boss_skill_cooldown_state"] = cooldown
	registry.modules["stage1_dalji_whip_skill_state"] = whip
	var context := {"current_stage": 1, "stage1_boss_variant": "dalji"}
	var owner_deps := {"stage1_dalji_boss_skill_cooldown_state": cooldown}
	_expect(not bool(cooldown.is_ready("whip")), "fixture: the whip starts charging")
	_expect(Sources.resolve_armed_card(context, registry, {}) == "", "charging whip: no telegraph")
	var fired: Dictionary = whip.register_boss_hit(Vector2(0.0, 8.0), context, owner_deps)
	_expect(not bool(fired.get("whip_activated", false)), "and the contact fires nothing (telegraph did not lie by omission)")

	cooldown.reset_slot_cooldown("whip")
	_expect(Sources.resolve_armed_card(context, registry, {}) == "whip", "ready whip: telegraph")
	fired = whip.register_boss_hit(Vector2(0.0, 8.0), context, owner_deps)
	_expect(bool(fired.get("whip_activated", false)), "and the very next contact fires the whip")

	# 활성 중인 채찍: HUD 범퍼로 카드가 ready 여도 다음 접촉은 채찍을 끝낼 뿐이다.
	cooldown.reset_slot_cooldown("whip")
	_expect(bool(cooldown.is_ready("whip")) and bool(whip.get("active")), "fixture: card reads ready while the whip is active")
	_expect(Sources.resolve_armed_card(context, registry, {}) == "", "active whip: no telegraph even though the card reads ready")
	fired = whip.register_boss_hit(Vector2(0.0, 8.0), context, owner_deps)
	_expect(not bool(fired.get("whip_activated", false)) and bool(fired.get("whip_deactivated", false)), "and that contact only ends the whip")

	# 파법호신결: 막히는 카드는 예고하지 않는다(접촉에서 소모되지만 효과가 없다).
	var parry := ParryRuntime.new()
	parry.active = true
	var fresh_cooldown: Object = DaljiCooldown.new()
	var fresh_whip: Object = DaljiWhip.new()
	registry.modules["stage1_dalji_boss_skill_cooldown_state"] = fresh_cooldown
	registry.modules["stage1_dalji_whip_skill_state"] = fresh_whip
	fresh_cooldown.reset_slot_cooldown("whip")
	_expect(Sources.resolve_armed_card(context, registry, {"runtime_perk_state": parry}) == "", "parry guard up: a parry-eligible card is not telegraphed")
	fired = fresh_whip.register_boss_hit(Vector2(0.0, 8.0), context, {"stage1_dalji_boss_skill_cooldown_state": fresh_cooldown, "runtime_perk_state": parry})
	_expect(not bool(fired.get("whip_activated", false)) and parry.parried.has("whip"), "and the contact is parried, not fired")
	parry.active = false
	fresh_cooldown.reset_slot_cooldown("whip")
	_expect(Sources.resolve_armed_card(context, registry, {"runtime_perk_state": parry}) == "whip", "guard down: telegraph returns")

	# 변형이 다르면(각시탈 문맥) 달지 채찍을 예고하지 않는다.
	_expect(Sources.resolve_armed_card({"current_stage": 1, "stage1_boss_variant": "gaksi"}, registry, {}) == "", "another stage-1 boss never borrows the dalji whip")


func _sanjeok_contract() -> void:
	var registry := Registry.new()
	var flow := TowerFlow.new()
	flow.encounter_id = "sanjeok"
	var sanjeok: Object = Sanjeok.new()
	sanjeok.cooldown_remaining_frames = 0.0
	registry.modules["tower_ascent_flow_owner"] = flow
	registry.modules["tower_sanjeok_combat_state"] = sanjeok
	var context := {
		"current_stage": 1,
		"stage1_boss_variant": "podo",
		"ball_active": true,
		"ball_pos": Vector2(650.0, 220.0),
		"ball_vel": Vector2(0.0, -8.0),
		"boss_pos": BOSS_POS,
		"boss_hitbox_height": BOSS_SIZE.y,
		"ball_size": BALL_SIZE,
	}
	sanjeok.update(1.0, context, {})
	_expect(bool(sanjeok.get("preparing")), "fixture: the sanjeok raises its club for the incoming ball")
	_expect(Sources.resolve_armed_card(context, registry, {}) == "sanjeok_club_strike", "sanjeok: the club wind-up is telegraphed")
	var velocity: Vector2 = sanjeok.register_boss_hit(Vector2(0.0, 8.0), context, {}, 8.0, 8.0)
	_expect(velocity == Vector2.ZERO and bool(sanjeok.is_holding_ball()), "and the contact really grabs the ball")
	sanjeok.update(1.0, context, {})
	_expect(Sources.resolve_armed_card(context, registry, {}) == "", "cooldown/holding: no telegraph")
	flow.encounter_id = ""
	_expect(Sources.resolve_armed_card(context, registry, {}) == "", "the podo slot without the sanjeok encounter is not the sanjeok")


func _alice_parry_exemption_contract() -> void:
	var registry := Registry.new()
	var router: Object = Stage3Router.new()
	router.active_variant = "alice"
	registry.modules["stage3_boss_skill_state"] = router
	var alice: Object = router.alice_state
	var context := {"current_stage": 3, "stage_boss_variant": "alice", "ball_active": true}
	alice.size_shift_cooldown = 0.0
	alice.rabbit_cooldown = 5.0
	_expect(Sources.resolve_armed_card(context, registry, {}) == "size_shift", "alice: 여의변화 first")
	var fired: Dictionary = router.register_boss_hit(Vector2(0.0, 8.0), context, {})
	_expect(bool(fired.get("alice_size_shift_triggered", false)), "and the contact fires it")
	alice.rabbit_cooldown = 0.0
	var parry := ParryRuntime.new()
	parry.active = true
	_expect(Sources.resolve_armed_card(context, registry, {"runtime_perk_state": parry}) == "rabbit_projectile", "옥토비탄 is never parried, so it stays telegraphed under the guard")
	fired = router.register_boss_hit(Vector2(0.0, 8.0), context, {"runtime_perk_state": parry})
	_expect(bool(fired.get("alice_rabbit_triggered", false)), "and the guarded contact still fires it")


func _biyeon_stun_contract() -> void:
	var registry := Registry.new()
	var router: Object = Stage4Router.new()
	router.set_variant("biyeon")
	registry.modules["stage4_ponk_skill_state"] = router
	var biyeon: Object = router.biyeon
	var status: Object = StatusState.new()
	var context := {"current_stage": 4, "stage_boss_variant": "biyeon", "ball_active": true, "waiting_for_serve": false}
	biyeon.update(DELTA, context, {"status_effect_state": status})
	biyeon.slash_cooldown = 0.0
	_expect(Sources.resolve_armed_card(context, registry, {}) == "biyeon_gale_strike", "biyeon: 질풍일섬 telegraphed")
	status.apply_status("boss", "stun", 60.0, {}, "smoke_stun")
	_expect(Sources.resolve_armed_card(context, registry, {}) == "", "a stunned biyeon skips the slash, so no telegraph")
	router.register_boss_hit(Vector2(0.0, 8.0), context, {"status_effect_state": status})
	_expect(not bool(biyeon.get("slash_pending")), "and the stunned contact really does not slash")
	status.clear_status("boss", "stun", "smoke_stun")
	biyeon.update(DELTA, context, {"status_effect_state": status})
	biyeon.slash_cooldown = 0.0
	_expect(Sources.resolve_armed_card(context, registry, {}) == "biyeon_gale_strike", "stun over: telegraph returns")
	router.register_boss_hit(Vector2(0.0, 8.0), context, {"status_effect_state": status})
	_expect(bool(biyeon.get("slash_pending")), "and the contact slashes")


func _hongryun_contract() -> void:
	var registry := Registry.new()
	var router: Object = Stage5Router.new()
	registry.modules["stage5_hongryun_state"] = router
	var context := {"current_stage": 5, "stage_boss_variant": ""}
	_expect(Sources.resolve_armed_card(context, registry, {}) == "", "orbs not full: no telegraph")
	router.inferno_ready = true
	_expect(Sources.resolve_armed_card(context, registry, {}) == "hongryun_inferno", "홍련폭염 ready: telegraph")
	var result: Dictionary = router.register_boss_paddle_contact(Vector2(0.0, 8.0), {}, context)
	_expect(bool(result.get("stage5_hongryun_inferno_started", false)), "and the contact starts the inferno")
	_expect(Sources.resolve_armed_card(context, registry, {}) == "", "inferno burning: no telegraph")


func _stage1_variant_cards_contract() -> void:
	var registry := Registry.new()
	var gaksi_cooldown: Object = GaksiCooldown.new()
	var fan_wind: Object = GaksiFanWind.new()
	registry.modules["stage1_gaksital_boss_skill_cooldown_state"] = gaksi_cooldown
	registry.modules["stage1_gaksital_fan_wind_skill_state"] = fan_wind
	var gaksi_context := {"current_stage": 1, "stage1_boss_variant": "gaksi", "ball_pos": Vector2(650.0, 70.0), "boss_pos": BOSS_POS}
	var gaksi_deps := {"stage1_gaksital_boss_skill_cooldown_state": gaksi_cooldown}
	_expect(Sources.resolve_armed_card(gaksi_context, registry, {}) == "", "gaksi: charging fan wind is not telegraphed")
	gaksi_cooldown.reset_slot_cooldown("fan_wind")
	_expect(Sources.resolve_armed_card(gaksi_context, registry, {}) == "fan_wind", "gaksi: ready fan wind is telegraphed")
	_expect(bool(fan_wind.try_consume_boss_hit(gaksi_context, gaksi_deps)), "and the contact starts the vortex")
	gaksi_cooldown.reset_slot_cooldown("fan_wind")
	_expect(Sources.resolve_armed_card(gaksi_context, registry, {}) == "", "a vortex already charging: no telegraph even though the card reads ready")
	_expect(not bool(fan_wind.try_consume_boss_hit(gaksi_context, gaksi_deps)), "and that contact starts nothing")

	var podo_cooldown: Object = PodoCooldown.new()
	var rope: Object = PodoArrestRope.new()
	registry.modules["stage1_pododaejang_boss_skill_cooldown_state"] = podo_cooldown
	registry.modules["stage1_pododaejang_arrest_rope_skill_state"] = rope
	var podo_context := {"current_stage": 1, "stage1_boss_variant": "podo", "player_pos": Vector2(600.0, 690.0), "boss_pos": BOSS_POS}
	var podo_deps := {"stage1_pododaejang_boss_skill_cooldown_state": podo_cooldown}
	podo_cooldown.reset_slot_cooldown("arrest_rope")
	_expect(Sources.resolve_armed_card(podo_context, registry, {}) == "arrest_rope", "podo: ready arrest rope is telegraphed")
	_expect(bool(rope.register_boss_hit(podo_context, podo_deps)), "and the contact throws the rope")
	podo_cooldown.reset_slot_cooldown("arrest_rope")
	_expect(Sources.resolve_armed_card(podo_context, registry, {}) == "", "a rope in flight: no telegraph even though the card reads ready")
	_expect(not bool(rope.register_boss_hit(podo_context, podo_deps)), "and that contact throws nothing")


func _stage2_cards_contract() -> void:
	var registry := Registry.new()
	var router: Object = Stage2Router.new()
	registry.modules["stage2_boss_skill_state"] = router
	router.active_variant = "arachne"
	var arachne: Object = router.arachne_state
	arachne.web_trap_cooldown = 0.0
	var arachne_context := {"current_stage": 2, "stage_boss_variant": "arachne", "ball_pos": Vector2(650.0, 70.0), "ball_size": BALL_SIZE, "boss_pos": BOSS_POS, "boss_paddle_width": BOSS_SIZE.x}
	var parry := ParryRuntime.new()
	parry.active = true
	_expect(Sources.resolve_armed_card(arachne_context, registry, {"runtime_perk_state": parry}) == "web_trap", "arachne: the web is never parried, so it is telegraphed under the guard")
	var fired: Dictionary = router.register_boss_hit(Vector2(0.0, 8.0), arachne_context, {"runtime_perk_state": parry})
	_expect(bool(fired.get("arachne_web_trap_triggered", false)), "and the guarded contact still fires the web")
	_expect(Sources.resolve_armed_card(arachne_context, registry, {}) == "", "a web in flight: no telegraph")

	var mole_router: Object = Stage2Router.new()
	registry.modules["stage2_boss_skill_state"] = mole_router
	mole_router.active_variant = "molewang"
	mole_router.molewang_state.spinning_claw_cooldown = 0.0
	var mole_context := {"current_stage": 2, "stage_boss_variant": "molewang", "ball_pos": Vector2(650.0, 70.0), "ball_size": BALL_SIZE, "boss_pos": BOSS_POS, "boss_paddle_width": BOSS_SIZE.x}
	_expect(Sources.resolve_armed_card(mole_context, registry, {}) == "spinning_claw", "molewang: ready spinning claw is telegraphed")
	fired = mole_router.register_boss_hit(Vector2(0.0, 8.0), mole_context, {})
	_expect(bool(fired.get("molewang_spinning_claw_triggered", false)), "and the contact claws")
	_expect(Sources.resolve_armed_card(mole_context, registry, {}) == "", "claw cooling down: no telegraph")


func _stage3_default_and_teddy_contract() -> void:
	var registry := Registry.new()
	var router: Object = Stage3Router.new()
	registry.modules["stage3_boss_skill_state"] = router
	var psycho: Object = router.get("_psychoball_state")
	psycho.psycho_cooldown = 0.0
	var yeonmyo_context := {"current_stage": 3, "stage_boss_variant": "", "ball_active": true, "waiting_for_serve": false}
	router.kuromi_awakening = true
	_expect(Sources.resolve_armed_card(yeonmyo_context, registry, {}) == "", "yeonmyo: kuromi awakening blocks the psycho ball, so no telegraph")
	var fired: Dictionary = router.register_boss_hit(Vector2(0.0, 8.0), yeonmyo_context, {})
	_expect(not bool(fired.get("stage3_psychoball_hit_triggered", false)), "and the awakened contact fires nothing")
	router.kuromi_awakening = false
	_expect(Sources.resolve_armed_card(yeonmyo_context, registry, {}) == "psycho_ball", "yeonmyo: ready psycho ball is telegraphed")
	fired = router.register_boss_hit(Vector2(0.0, 8.0), yeonmyo_context, {})
	_expect(bool(fired.get("stage3_psychoball_hit_triggered", false)), "and the contact fires it")

	var teddy_router: Object = Stage3Router.new()
	registry.modules["stage3_boss_skill_state"] = teddy_router
	teddy_router.active_variant = "teddy_bear"
	var teddy: Object = teddy_router.teddy_bear_state
	teddy.cotton_throw_cooldown = 0.0
	var teddy_context := {"current_stage": 3, "stage_boss_variant": "teddy_bear", "ball_pos": Vector2(650.0, 70.0), "boss_pos": BOSS_POS, "player_pos": Vector2(600.0, 690.0)}
	_expect(Sources.resolve_armed_card(teddy_context, registry, {}) == "cotton_throw", "teddy: ready cotton throw is telegraphed first")
	fired = teddy_router.register_boss_hit(Vector2(0.0, 8.0), teddy_context, {})
	_expect(bool(fired.get("teddy_cotton_throw_triggered", false)), "and the contact throws cotton")
	_expect(Sources.resolve_armed_card(teddy_context, registry, {}) == "", "cotton in flight blocks the chain: no telegraph")
	fired = teddy_router.register_boss_hit(Vector2(0.0, 8.0), teddy_context, {})
	var any_card: bool = (
		bool(fired.get("teddy_cotton_throw_triggered", false))
		or bool(fired.get("teddy_cotton_bomb_triggered", false))
		or bool(fired.get("teddy_deadly_hug_triggered", false))
		or bool(fired.get("teddy_heart_beam_triggered", false))
	)
	_expect(not any_card, "and that contact fires no card")


func _ponk_meditation_contract() -> void:
	var registry := Registry.new()
	var router: Object = Stage4Router.new()
	registry.modules["stage4_ponk_skill_state"] = router
	router.meditation_cooldown_seconds = 0.0
	var inwang_context := {"current_stage": 4, "stage_boss_variant": "ponk", "stage4_is_inwang": true}
	_expect(Sources.resolve_armed_card(inwang_context, registry, {}) == "", "ponk slot as inwang: no meditation telegraph")
	router.register_boss_hit(Vector2(0.0, 8.0), inwang_context, {})
	_expect(not bool(router.get("meditation_active")), "and the inwang contact never meditates")
	var context := {"current_stage": 4, "stage_boss_variant": "ponk", "ball_pos": Vector2(650.0, 70.0), "boss_pos": BOSS_POS}
	_expect(Sources.resolve_armed_card(context, registry, {}) == "meditation", "ponk: ready meditation is telegraphed")
	router.register_boss_hit(Vector2(0.0, 8.0), context, {})
	_expect(bool(router.get("meditation_active")), "and the contact starts meditating")
	_expect(Sources.resolve_armed_card(context, registry, {}) == "", "already meditating: no telegraph")


func _mukhyeon_contract() -> void:
	var registry := Registry.new()
	var router: Object = Stage5Router.new()
	registry.modules["stage5_hongryun_state"] = router
	router.set_variant("mukhyeon")
	var mukhyeon: Object = router.mukhyeon
	var status: Object = StatusState.new()
	var context := {"current_stage": 5, "stage_boss_variant": "mukhyeon", "ball_active": true, "waiting_for_serve": false}
	mukhyeon.update(DELTA, context, {"status_effect_state": status})
	mukhyeon.charge_cooldown = 0.0
	_expect(Sources.resolve_armed_card(context, registry, {}) == "mukhyeon_tempered_hit", "mukhyeon: ready tempered hit is telegraphed")
	status.apply_status("boss", "stun", 60.0, {}, "smoke_stun")
	_expect(Sources.resolve_armed_card(context, registry, {}) == "", "a stunned mukhyeon skips the tempered hit, so no telegraph")
	var stunned: Dictionary = router.register_boss_paddle_contact(Vector2(0.0, 8.0), {}, context)
	_near(float(stunned.get("stage5_mukhyeon_contact_multiplier", 0.0)), 1.0, "and the stunned contact is not tempered")
	status.clear_status("boss", "stun", "smoke_stun")
	mukhyeon.update(DELTA, context, {"status_effect_state": status})
	mukhyeon.charge_cooldown = 0.0
	var tempered: Dictionary = router.register_boss_paddle_contact(Vector2(0.0, 8.0), {}, context)
	_expect(float(tempered.get("stage5_mukhyeon_contact_multiplier", 1.0)) > 1.0, "the contact after the stun is tempered (x1.18)")


func _probabilistic_exclusion_contract() -> void:
	var registry := Registry.new()
	_expect(Sources.resolve_armed_card({"current_stage": 7}, registry, {}) == "", "stage 7 clone/cloud roll at contact, so they are never telegraphed")
	_expect(Sources.resolve_armed_card({"current_stage": 6}, registry, {}) == "", "stage 6 has instant cards only")
	_expect(Sources.resolve_armed_card({"current_stage": 1}, null, {}) == "", "no registry: nothing")


func _production_path_contract() -> void:
	Experiment.debug_set_features(["hit_telegraph"])
	var setup := _production_setup()
	var runtime: Object = setup["runtime"]
	var controller: Object = EffectsController.new()
	setup["cooldown"].reset_slot_cooldown("whip")
	controller.update(DELTA, _effects_context(Vector2(650.0, 500.0), Vector2(0.0, -8.0), setup["registry"]), setup["deps"])
	_expect(not bool(runtime.hit_telegraph.is_armed()), "far ball: not armed yet")
	controller.update(DELTA, _effects_context(Vector2(650.0, 250.0), Vector2(0.0, -8.0), setup["registry"]), setup["deps"])
	_expect(bool(runtime.hit_telegraph.is_armed()), "effects tick: a ready whip and an incoming ball arm the telegraph")
	controller.update(DELTA, _effects_context(Vector2(650.0, 242.0), Vector2(0.0, -8.0), setup["registry"]), setup["deps"])
	_expect(bool(runtime.telegraph_presentation.has_visible_work()), "effects tick: the mark fades in")
	controller.update(DELTA, _effects_context(Vector2(650.0, 90.0), Vector2(0.0, 8.0), setup["registry"]), setup["deps"])
	_expect(not bool(runtime.hit_telegraph.is_armed()), "the returned ball disarms")
	for _frame in range(20):
		controller.update(DELTA, _effects_context(Vector2(650.0, 300.0), Vector2(0.0, 8.0), setup["registry"]), setup["deps"])
	_expect(not bool(runtime.telegraph_presentation.has_visible_work()), "the mark fades out")

	Experiment.debug_set_features(["stagger"])
	var off := _production_setup()
	off["cooldown"].reset_slot_cooldown("whip")
	controller.update(DELTA, _effects_context(Vector2(650.0, 250.0), Vector2(0.0, -8.0), off["registry"]), off["deps"])
	_expect(not bool(off["runtime"].hit_telegraph.is_armed()), "off: without hit_telegraph the owner is never read")
	_expect(int(off["runtime"].hit_telegraph.get_debug_state().get("evaluation_count", -1)) == 0, "off: zero evaluations")
	Experiment.debug_clear_override()


# 선 없이 빛만(구운 표식 + 빛무리), 그리기 경로는 아무것도 만들지 않는다(GRT-003/063). 판정 표는 소유자를 바꾸는
# 호출(consume/register/try/set_variant/_select_explicit_variant)을 하지 않는다.
func _light_not_stroke_contract() -> void:
	var presentation: String = FileAccess.get_file_as_string("res://scripts/effects/boss_hit_telegraph_presentation.gd")
	for stroke in ["draw_line(", "draw_arc(", "draw_polyline(", "draw_rect(", "draw_circle(", "draw_colored_polygon("]:
		_expect(not presentation.contains(stroke), "the telegraph draws no %s (light only)" % stroke)
	_expect(not presentation.contains("ShaderMaterial") and not presentation.contains(".gdshader"), "no new shader, so no PSO prewarm step")
	var draw_body: String = SourceContractFunctionBody.extract(presentation, "func draw(")
	_expect(not draw_body.is_empty(), "fixture: the telegraph draw body is found")
	_expect(not draw_body.contains(".append(") and not draw_body.contains(".new(") and not draw_body.contains("Image"), "the telegraph draw path allocates nothing")
	var sources: String = FileAccess.get_file_as_string("res://scripts/stages/common/boss_hit_telegraph_sources.gd")
	for mutator in ["consume_on_hit", "register_boss_hit", "try_consume_boss_hit", "register_boss_paddle_contact", "set_variant", "_select_explicit_variant", "try_parry", "activate_for_test"]:
		_expect(not sources.contains("." + mutator + "(") and not sources.contains("\"" + mutator + "\""), "the telegraph table never calls %s, directly or by name (read-only)" % mutator)


func _production_setup() -> Dictionary:
	var registry := Registry.new()
	var runtime: Object = Runtime.new()
	var cooldown: Object = DaljiCooldown.new()
	var whip: Object = DaljiWhip.new()
	var status: Object = StatusState.new()
	registry.modules["scoring_feel_runtime"] = runtime
	registry.modules["status_effect_state"] = status
	registry.modules["stage1_dalji_boss_skill_cooldown_state"] = cooldown
	registry.modules["stage1_dalji_whip_skill_state"] = whip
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


func _effects_context(ball_pos: Vector2, ball_vel: Vector2, registry: Object) -> Dictionary:
	return {
		"current_msec": 0,
		"current_stage": 1,
		"stage1_boss_variant": "dalji",
		"ai_mode": "champion",
		"width": 1334.0,
		"ball_pos": ball_pos,
		"ball_vel": ball_vel,
		"ball_size": BALL_SIZE,
		"ball_active": true,
		"waiting_for_serve": false,
		"boss_pos": BOSS_POS,
		"boss_paddle_width": BOSS_SIZE.x,
		"boss_hitbox_height": BOSS_SIZE.y,
		"boss_paddle_size": BOSS_SIZE,
		"short_hitstop_active": false,
		"registry": registry,
	}


func _near(actual: float, expected: float, label: String) -> void:
	if not is_equal_approx(actual, expected):
		_failures.append("boss_hit_telegraph_smoke: %s (expected %.3f, got %.3f)" % [label, expected, actual])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("boss_hit_telegraph_smoke: " + label)
