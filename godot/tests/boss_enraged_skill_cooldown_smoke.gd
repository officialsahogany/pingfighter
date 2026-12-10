extends SceneTree

# 기획서 결정 1(분노 공통 강화) 2조각: 원본 분노 변형이 없는 보스의 스킬 쿨타임 0.8배.
# 효과 컨텍스트가 boss_skill_cooldown_tick_scale(공통 강화 1.25, 그 밖 1.0)을 싣고, 보스 스킬
# 소유자는 쿨타임이 줄어드는 자리에서만 곱한다. 효과 컨트롤러가 부르는 실제 입구(1층 쿨타임 상태,
# 2·3층 변형 라우터, 4층 지도 상태, 5층 보스 상태, 6·7층 상태)로 같은 시간을 돌려 카드의 남은
# 시간이 1.25배로 줄었는지 잰다. 우두옥졸(8층)은 시간 쿨타임 스킬이 없는 임시 보스라 빠진다.

const EffectsOwnerContextBuilder := preload("res://scripts/core/battle_update_effects_owner_context_builder.gd")
const Stage1PodoCooldownState := preload("res://scripts/stages/stage1/stage1_pododaejang_boss_skill_cooldown_state.gd")
const Stage2BossVariantState := preload("res://scripts/stages/stage2/stage2_boss_variant_skill_state.gd")
const Stage3BossVariantState := preload("res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd")
const Stage4MapState := preload("res://scripts/stages/stage4/stage4_map_state.gd")
const Stage4VariantState := preload("res://scripts/stages/stage4/stage4_boss_variant_skill_state.gd")
const Stage5BossState := preload("res://scripts/stages/stage5/stage5_boss_state.gd")
const Stage6TetriserState := preload("res://scripts/stages/stage6/stage6_tetriser_state.gd")
const Stage7AkamuState := preload("res://scripts/stages/stage7/stage7_akamu_state.gd")

const ENRAGED_TICK_SCALE := 1.25
const FRAMES := 30
const DT := 1.0 / 60.0
const CASES := ["podo", "molewang", "arachne", "alice", "biyeon", "ure", "hongryun", "danhong", "mukhyeon", "tetriser", "akamu"]
# 같은 30프레임 동안 쿨타임이 실제로 줄어야 하는 카드. 여기 없는 카드는 배율과 무관해야 한다.
const EXPECTED_DRAINING_SKILLS := {
	"podo": ["patrol_guards", "arrest_rope"],
	"molewang": ["tunnel_raid", "spinning_claw"],
	"arachne": ["web_trap", "web_rescue", "spider_rage"],
	"alice": ["mirror_world", "size_shift", "rabbit_projectile"],
	"biyeon": ["biyeon_crosswind", "biyeon_azure_vortex", "biyeon_wind_veil"],
	"ure": ["ure_triple_thunder", "ure_thunder_resonance", "ure_storm_drum_domain"],
	"hongryun": ["hongryun_fireball"],
	"danhong": ["danhong_ash_mark", "danhong_talisman_barrier"],
	"mukhyeon": ["mukhyeon_mirror_gate", "mukhyeon_shard_rain", "mukhyeon_tempered_hit"],
	"tetriser": ["stage6_tetro_drop", "stage6_guard", "stage6_wall"],
	"akamu": ["stage7_clone", "stage7_shuriken", "stage7_cloud", "stage7_superspeed"],
}

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var data: Dictionary = {}

	func _init(initial_data: Dictionary) -> void:
		data = initial_data.duplicate(true)

	func _get(property: StringName) -> Variant:
		return data.get(str(property), null)


class FakeRegistry:
	extends RefCounted

	func get_instance(_key: String) -> Object:
		return null


func _init() -> void:
	_verify_effects_context_scale()
	for case_id in CASES:
		_verify_case(str(case_id))
	_verify_molewang_friend_moles_tick_carry()

	if _failures.is_empty():
		print("boss_enraged_skill_cooldown_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_effects_context_scale() -> void:
	var builder: Object = EffectsOwnerContextBuilder.new()
	var cases := [
		[{"current_stage": 2, "stage_boss_variant": "molewang", "enraged_boss_active": true}, ENRAGED_TICK_SCALE, "enraged Molewang"],
		[{"current_stage": 2, "stage_boss_variant": "molewang", "enraged_boss_active": false}, 1.0, "calm Molewang"],
		[{"current_stage": 2, "stage_boss_variant": "cheongringwi", "enraged_boss_active": true}, 1.0, "enraged Cheongringwi (native variant)"],
		[{"current_stage": 1, "stage1_boss_variant": "podo", "enraged_boss_active": true}, ENRAGED_TICK_SCALE, "enraged Podo"],
		[{"current_stage": 1, "stage1_boss_variant": "gaksital", "enraged_boss_active": true}, 1.0, "enraged Gaksital alias (native variant)"],
		[{"current_stage": 7, "enraged_boss_active": true}, ENRAGED_TICK_SCALE, "enraged Stage 7"],
		[{"current_stage": 50, "enraged_boss_active": true}, 1.0, "enraged special stage 50"],
	]
	for case in cases:
		var context: Dictionary = builder.build_context(FakeOwner.new(case[0]), FakeRegistry.new(), "smasher", {})
		var scale := float(context.get("boss_skill_cooldown_tick_scale", -1.0))
		_expect(abs(scale - float(case[1])) <= 0.0001, "effects context skill cooldown tick scale should be %.2f for %s, got %.4f" % [float(case[1]), str(case[2]), scale])


func _verify_case(case_id: String) -> void:
	var calm := _measure(case_id, 1.0)
	var enraged := _measure(case_id, ENRAGED_TICK_SCALE)
	var expected: Array = EXPECTED_DRAINING_SKILLS.get(case_id, [])
	for skill_id in calm.keys():
		var calm_drain := float(calm[skill_id])
		var enraged_drain := float(enraged.get(skill_id, -1.0))
		print("[BossEnragedCooldown] case=%s skill=%s calm=%.5f enraged=%.5f" % [case_id, skill_id, calm_drain, enraged_drain])
		if expected.has(skill_id):
			_expect(calm_drain > 0.0001, "%s %s cooldown should drain during the calm window" % [case_id, skill_id])
			_expect(abs(enraged_drain - calm_drain * ENRAGED_TICK_SCALE) <= 0.0001, "%s %s cooldown should drain 1.25x in an enraged battle (calm %.5f, enraged %.5f)" % [case_id, skill_id, calm_drain, enraged_drain])
		else:
			_expect(abs(enraged_drain - calm_drain) <= 0.0001, "%s %s is not a timed cooldown card and must ignore the enraged tick scale (calm %.5f, enraged %.5f)" % [case_id, skill_id, calm_drain, enraged_drain])
	for skill_id in expected:
		_expect(calm.has(skill_id), "%s HUD should publish the %s card" % [case_id, skill_id])


func _measure(case_id: String, tick_scale: float) -> Dictionary:
	var rig := _new_rig(case_id)
	var context := _context(case_id)
	if tick_scale != 1.0:
		context["boss_skill_cooldown_tick_scale"] = tick_scale
	_advance(case_id, rig, context, 0.0)
	var before := _remaining_by_skill(rig["owner"])
	for _frame in range(FRAMES):
		_advance(case_id, rig, context, DT)
	var after := _remaining_by_skill(rig["owner"])
	var drains := {}
	for skill_id in before.keys():
		if after.has(skill_id):
			drains[skill_id] = float(before[skill_id]) - float(after[skill_id])
	return drains


func _verify_molewang_friend_moles_tick_carry() -> void:
	# 지굴원군은 정수 틱 카운터다. 1.25배는 소수 나머지를 넘겨 60틱에 75틱을 줄인다.
	for scale_and_ticks in [[1.0, 60], [ENRAGED_TICK_SCALE, 75]]:
		var rig := _new_rig("molewang")
		var context := _context("molewang")
		context["boss_skill_cooldown_tick_scale"] = float(scale_and_ticks[0])
		var molewang: Object = rig["owner"]
		var start := int(molewang.get("friend_moles_cooldown_ticks_remaining"))
		for _frame in range(60):
			_advance("molewang", rig, context, DT)
		var spent := start - int(molewang.get("friend_moles_cooldown_ticks_remaining"))
		_expect(start > 100, "Molewang friend-mole cooldown should start armed (got %d ticks)" % start)
		_expect(spent == int(scale_and_ticks[1]), "Molewang friend-mole cooldown should spend %d ticks in 60 frames at scale %.2f, spent %d" % [int(scale_and_ticks[1]), float(scale_and_ticks[0]), spent])


func _new_rig(case_id: String) -> Dictionary:
	var rig := {"deps": {}}
	match case_id:
		"podo":
			var podo: Object = Stage1PodoCooldownState.new()
			podo.reset()
			rig["driver"] = podo
			rig["owner"] = podo
		"molewang", "arachne":
			var stage2: Object = Stage2BossVariantState.new()
			stage2.reset()
			rig["driver"] = stage2
			rig["owner"] = stage2.molewang_state if case_id == "molewang" else stage2.arachne_state
			rig["owner"].reset()
		"alice":
			var stage3: Object = Stage3BossVariantState.new()
			stage3.reset()
			rig["driver"] = stage3
			rig["owner"] = stage3.alice_state
			rig["owner"].reset()
		"biyeon", "ure":
			var map_state: Object = Stage4MapState.new()
			map_state.reset()
			var stage4: Object = Stage4VariantState.new()
			stage4.reset()
			rig["driver"] = map_state
			rig["deps"] = {"stage4_ponk_skill_state": stage4}
			rig["owner"] = stage4.biyeon if case_id == "biyeon" else stage4.ure
		"hongryun", "danhong", "mukhyeon":
			var stage5: Object = Stage5BossState.new()
			stage5.reset()
			rig["driver"] = stage5
			rig["owner"] = stage5 if case_id == "hongryun" else (stage5.danhong if case_id == "danhong" else stage5.mukhyeon)
		"tetriser":
			var tetriser: Object = Stage6TetriserState.new()
			tetriser.reset()
			rig["driver"] = tetriser
			rig["owner"] = tetriser
		"akamu":
			var akamu: Object = Stage7AkamuState.new()
			akamu.reset()
			# 초고속은 각성 완료 때 50초 쿨타임으로 처음 나타난다(스킬 카드 계약 스모크와 같은 준비).
			akamu.debug_force_complete_awakening()
			rig["driver"] = akamu
			rig["owner"] = akamu
	return rig


func _advance(case_id: String, rig: Dictionary, context: Dictionary, delta: float) -> void:
	var driver: Object = rig["driver"]
	if case_id == "podo":
		driver.update(delta * 60.0, context, rig["deps"])
	else:
		driver.update(delta, context, rig["deps"])


func _context(case_id: String) -> Dictionary:
	var stage := 1
	match case_id:
		"molewang", "arachne":
			stage = 2
		"alice":
			stage = 3
		"biyeon", "ure":
			stage = 4
		"hongryun", "danhong", "mukhyeon":
			stage = 5
		"tetriser":
			stage = 6
		"akamu":
			stage = 7
	var context := {
		"current_stage": stage,
		"stage1_boss_variant": "podo" if case_id == "podo" else "dalji",
		"stage_boss_variant": case_id if stage >= 2 and stage <= 5 else "",
		"ball_active": true,
		"waiting_for_serve": false,
		"player_score": 0,
		"boss_score": 0,
		"width": 760.0,
		"height": 750.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"player_pos": Vector2(302.5, 680.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_pos": Vector2(380.0, 350.0),
		"ball_vel": Vector2(2.0, 8.0),
		"ball_size": 28.6,
		"dash_snapshot": {"active": false},
	}
	return context


func _remaining_by_skill(owner: Object) -> Dictionary:
	var result := {}
	var hud_value: Variant = owner.get_hud_context()
	var hud: Dictionary = hud_value if hud_value is Dictionary else {}
	for key_value in hud.keys():
		if not str(key_value).ends_with("_boss_skill_hud_skills"):
			continue
		for skill_value in hud.get(key_value, []):
			if skill_value is Dictionary:
				var skill: Dictionary = skill_value
				result[str(skill.get("id", ""))] = float(skill.get("cooldown_remaining", skill.get("cooldown", 0.0)))
	return result


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
