extends SceneTree

# 초식 소켓 강화 수직 슬라이스(세린 선풍각) 봉인. 기획: docs/chosik_socket_upgrade_design.md
#
# 1) 상태: 단별 비용 4/5/6/7, 첫 칸 종파 선택·잠금, 5단 상한, 완성 보상, 저장·복원·초기화.
# 2) 수치: 섬영계 = 천각심법 1성/2성/극성 레인, 염암계 = 경직 +4/+7/+10%p·넉백볼 17/30/45%.
# 3) 보스 AI: 염암계 보너스는 선풍각 보너스 serial 이 밀렸을 때만 판정을 연다. 없으면 주니어·챔피언은
#    예전처럼 완전 no-op 이고, 보너스는 연계 굴림에 붙지 않는다.
# 4) 선풍각 적중: 소켓이 켜진 선풍각은 천각심법 레벨을 읽지 않는다(반대 레그: 소켓 상태가 없으면 읽는다).
# 5) 준비 동작: 섬영계는 유도 전개 길이를 줄인다.
# 6) 전투 초식구슬 툴팁: 2단부터 제목 "선풍각 · 염암계 3단", 종파 색 상자에 지금 단의 효과·완성 보상.
#    소켓으로 움직이는 선풍각은 천각심법 줄을 적지 않는다(반대 레그: 소켓 상태가 없으면 적는다).
#    합친 제목이 머리띠에 들지 않는 언어는 이름 아래 줄. 실제 _draw 경로의 그리기 영수증까지 본다.
# 7) 구슬 간격: 그림마다 적어 둔 구슬 좌표가 가까우면 밀어내서, 강화 화면·카드 소켓 어디서도 구슬끼리 붙지 않는다.

const ChosikSocketCatalog := preload("res://scripts/characters/chosik_socket_catalog.gd")
const ChosikSocketState := preload("res://scripts/characters/chosik_socket_state.gd")
const ChosikSocketEffects := preload("res://scripts/characters/chosik_socket_effects.gd")
const ChosikSocketLocalization := preload("res://scripts/characters/chosik_socket_localization.gd")
const RuntimePerkProgression := preload("res://scripts/characters/runtime_perk_progression.gd")
const BossAiPredictionState := preload("res://scripts/ai/boss_ai_prediction_state.gd")
const ViperSkillRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const ViperSkillGeometry := preload("res://scripts/characters/viper_skill_geometry.gd")
const ViperSkillMarshalKickRuntime := preload("res://scripts/characters/viper_skill_marshal_kick_runtime.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const SmasherSkillOrbTooltipRenderer := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const ChosikSocketModel := preload("res://scripts/tower_ascent/tower_reward_pick_chosik_socket_model.gd")
const ChosikSocketForgeLayout := preload("res://scripts/hud/chosik_socket_forge_layout.gd")

# 그리는 쪽 비율(chosik_socket_forge_renderer 금테 1.24배, runtime_perk_choice_card_renderer 소켓 0.074·가시 끝 1.62배).
const FORGE_RIM_SCALE := 1.24
const CARD_SOCKET_RADIUS_UV := 0.074
const CARD_SOCKET_SPIKE_TIP := 1.62

const LIMIT_BOSS_PADDLE_WIDTH: float = 107.0
const HITBOX_PADDING: float = 5.0
const BALL_SIZE: float = 28.6
const MISS_THRESHOLD: float = LIMIT_BOSS_PADDLE_WIDTH * 0.5 + HITBOX_PADDING + BALL_SIZE * 0.5

var _failures: Array[String] = []
var _checks := 0


class FakeInput:
	var snapshot := {
		"left_pressed": false,
		"right_pressed": false,
		"up_pressed": false,
		"down_pressed": false,
		"direction": 0.0,
	}

	func get_snapshot() -> Dictionary:
		return snapshot


class FakeSkillConfig:
	func is_skill_equipped(skill_name: String) -> bool:
		return skill_name in ["shadow_step", "marshal_kick"]

	func get_skill_cost(skill_name: String) -> float:
		return 100.0 if skill_name == "shadow_step" else 80.0


class FakeSkillState:
	func trigger_configured_cooldown(_skill_name: String, _now_msec: int, _skill_config: Object) -> void:
		pass

	func get_configured_cooldown_remaining(_skill_name: String, _now_msec: int, _skill_config: Object) -> float:
		return 0.0


class FakeOrbHud:
	func trigger_gauge_spin(_now_msec: int) -> void:
		pass


class FakeAudio:
	func play_viper_backstep() -> void:
		pass

	func play_viper_shadow_kick() -> void:
		pass

	func play_dash_start(_is_half: bool) -> void:
		pass

	func stop_dash_delay() -> void:
		pass


class FakeFeedback:
	func set_screen_shake(_duration: float, _amount: float) -> void:
		pass

	func max_screen_shake(_duration: float, _amount: float) -> void:
		pass


class FakeBallPhysics:
	func apply_dampened_multiplier(_current_speed: float, raw_multiplier: float) -> float:
		return raw_multiplier


# 천각심법 레벨을 돌려주는 퍽 상태. socket_state 가 null 이면 소켓 강화가 없는 예전 경로다.
class FakePerkState:
	var kick_enhance_level := 0
	var socket_state: Object = null

	func get_runtime_skill_level(skill_id: String) -> int:
		return kick_enhance_level if skill_id == "kick_enhance" else 0

	func award_gold(amount: int) -> int:
		return max(0, amount)


class FakePerkStateWithSockets:
	extends FakePerkState

	func get_chosik_socket_state() -> Object:
		return socket_state


# 실제 CanvasItem _draw 에서 툴팁 렌더러가 hover 판정 뒤 부르는 바로 그 함수를 돌린다.
class TooltipProbe:
	extends Control

	var renderer: Object = null
	var hover_context: Dictionary = {}
	var skill_data: Dictionary = {}
	var draw_count := 0

	func _draw() -> void:
		if renderer == null:
			return
		renderer.call("_draw_tooltip", self, hover_context, skill_data)
		draw_count += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_costs_and_tiers()
	_test_branch_lock_and_validation()
	_test_completion_rules()
	_test_export_restore_reset()
	_test_seomyeong_profile_matches_kick_enhance_lanes()
	_test_yeomam_profile_and_completion_options()
	_test_unsupported_skill_is_inactive()
	_test_socket_uvs_keep_beads_apart()
	_test_localization_complete()
	_test_skill_config_modifiers_and_cache()
	_test_bonus_opens_zero_chance_league_only_with_pending_bonus()
	_test_bonus_never_rides_chained_rolls()
	_test_bonus_serial_expires_on_descent()
	_test_knockback_with_explicit_chance()
	_test_shadow_step_hit_reads_sockets_not_kick_enhance()
	_test_shadow_step_hit_publishes_bonus_event()
	_test_shadow_step_homing_windup_shortened()
	_test_orb_tooltip_title_rows_and_legacy_line()
	_test_orb_tooltip_completion_rows_and_cost_numbers()
	_test_orb_tooltip_long_title_moves_to_second_line()
	await _test_orb_tooltip_draw_receipt()
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("chosik_socket_seonpunggak_smoke: ok (%d checks)" % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


# --- 1) 상태 ---------------------------------------------------------------


func _test_costs_and_tiers() -> void:
	_expect(ChosikSocketCatalog.get_cost_for_target_tier(2) == 4, "2단 비용은 무혼 4")
	_expect(ChosikSocketCatalog.get_cost_for_target_tier(3) == 5, "3단 비용은 무혼 5")
	_expect(ChosikSocketCatalog.get_cost_for_target_tier(4) == 6, "4단 비용은 무혼 6")
	_expect(ChosikSocketCatalog.get_cost_for_target_tier(5) == 7, "5단 비용은 무혼 7")
	_expect(ChosikSocketCatalog.get_cost_for_target_tier(6) == -1, "6단은 없다")
	var state := ChosikSocketState.new()
	_expect(state.get_tier("shadow_step") == 1, "처음 선풍각은 1단")
	_expect(state.get_next_cost("shadow_step") == 4, "1단에서 다음 비용은 4")
	_expect(bool(state.advance("shadow_step", ChosikSocketCatalog.BRANCH_SEOMYEONG).get("accepted", false)), "종파를 고르면 2단으로 오른다")
	for expected_tier in [3, 4, 5]:
		var result: Dictionary = state.advance("shadow_step")
		_expect(bool(result.get("accepted", false)) and state.get_tier("shadow_step") == expected_tier, "종파가 정해진 뒤에는 종파 없이 %d단으로 오른다" % expected_tier)
	_expect(state.is_max_tier("shadow_step"), "5단이 상한")
	var over: Dictionary = state.advance("shadow_step")
	_expect(not bool(over.get("accepted", true)) and str(over.get("reason", "")) == ChosikSocketState.REASON_MAX_TIER, "5단 위로는 오르지 않는다")
	_expect(ChosikSocketCatalog.get_filled_socket_count(5) == 4, "5단이면 소켓 4칸이 다 찬다")
	_expect(ChosikSocketCatalog.get_filled_socket_count(1) == 0, "1단은 소켓 0칸")


func _test_branch_lock_and_validation() -> void:
	var state := ChosikSocketState.new()
	var missing: Dictionary = state.advance("shadow_step")
	_expect(str(missing.get("reason", "")) == ChosikSocketState.REASON_BRANCH_REQUIRED, "첫 칸은 종파 없이 못 채운다")
	var invalid: Dictionary = state.advance("shadow_step", "not_a_branch")
	_expect(str(invalid.get("reason", "")) == ChosikSocketState.REASON_INVALID_BRANCH, "모르는 종파는 거부")
	_expect(state.get_tier("shadow_step") == 1, "거부된 시도는 단을 바꾸지 않는다")
	state.advance("shadow_step", ChosikSocketCatalog.BRANCH_YEOMAM)
	state.advance("shadow_step", ChosikSocketCatalog.BRANCH_SEOMYEONG)
	_expect(state.get_branch("shadow_step") == ChosikSocketCatalog.BRANCH_YEOMAM, "첫 칸에서 고른 종파는 잠긴다(두 번째 칸에 다른 종파를 줘도 바뀌지 않음)")
	_expect(state.get_tier("shadow_step") == 3, "잠긴 종파로 계속 오른다")
	var unsupported: Dictionary = state.advance("marshal_kick", ChosikSocketCatalog.BRANCH_SEOMYEONG)
	_expect(str(unsupported.get("reason", "")) == ChosikSocketState.REASON_UNSUPPORTED, "슬라이스에서는 선풍각만 강화할 수 있다")
	state.revert_advance("shadow_step", 2, ChosikSocketCatalog.BRANCH_YEOMAM)
	_expect(state.get_tier("shadow_step") == 2 and state.get_branch("shadow_step") == ChosikSocketCatalog.BRANCH_YEOMAM, "구매 실패 복원은 이전 단으로 되돌린다")
	state.revert_advance("shadow_step", 1, ChosikSocketCatalog.BRANCH_YEOMAM)
	_expect(state.get_tier("shadow_step") == 1 and not state.has_branch("shadow_step"), "1단으로 되돌리면 종파도 비운다")


func _test_completion_rules() -> void:
	var state := _state_at(ChosikSocketCatalog.BRANCH_SEOMYEONG, 4)
	_expect(not state.needs_completion_choice("shadow_step"), "4단은 완성 보상을 고르지 않는다")
	_expect(not state.choose_completion("shadow_step", {"kind": "option", "id": ChosikSocketCatalog.OPTION_COOLDOWN}), "5단 전에는 완성 보상을 붙일 수 없다")
	state.advance("shadow_step")
	_expect(state.needs_completion_choice("shadow_step"), "5단이 되면 완성 보상을 골라야 한다")
	state.set_completion_offer("shadow_step", [
		{"kind": "byproduct", "id": "reverb"},
		{"kind": "byproduct", "id": "recycle_protocol"},
		{"kind": "option", "id": ChosikSocketCatalog.OPTION_GAUGE_COST},
	])
	_expect(not state.choose_completion("shadow_step", {"kind": "option", "id": ChosikSocketCatalog.OPTION_COOLDOWN}), "제시되지 않은 카드는 고를 수 없다")
	_expect(not state.choose_completion("shadow_step", {"kind": "option", "id": "bogus"}), "모르는 옵션은 거부")
	_expect(state.choose_completion("shadow_step", {"kind": "byproduct", "id": "reverb"}), "제시된 상승무공은 고를 수 있다")
	_expect(state.get_owned_completion_byproduct_ids() == ["reverb"], "고른 상승무공은 보유 목록에 오른다")
	_expect(not state.needs_completion_choice("shadow_step"), "고른 뒤에는 다시 고르지 않는다")
	_expect(not state.choose_completion("shadow_step", {"kind": "byproduct", "id": "recycle_protocol"}), "완성 보상은 한 번만 붙는다")
	_expect(state.get_completion_offer("shadow_step").is_empty(), "고른 뒤 제시 카드는 지운다")


func _test_export_restore_reset() -> void:
	var state := _state_at(ChosikSocketCatalog.BRANCH_YEOMAM, 5)
	state.set_completion_offer("shadow_step", [{"kind": "option", "id": ChosikSocketCatalog.OPTION_BRANCH_EFFECT}])
	state.choose_completion("shadow_step", {"kind": "option", "id": ChosikSocketCatalog.OPTION_BRANCH_EFFECT})
	var exported: Dictionary = state.export_state()
	var restored := ChosikSocketState.new()
	restored.restore_state(exported)
	_expect(restored.get_tier("shadow_step") == 5, "복원 뒤 단 유지")
	_expect(restored.get_branch("shadow_step") == ChosikSocketCatalog.BRANCH_YEOMAM, "복원 뒤 종파 유지")
	_expect(restored.has_completion_option("shadow_step", ChosikSocketCatalog.OPTION_BRANCH_EFFECT), "복원 뒤 완성 보상 유지")
	var pending := _state_at(ChosikSocketCatalog.BRANCH_SEOMYEONG, 5)
	pending.set_completion_offer("shadow_step", [{"kind": "byproduct", "id": "reverb"}, {"kind": "option", "id": ChosikSocketCatalog.OPTION_COOLDOWN}])
	var pending_restored := ChosikSocketState.new()
	pending_restored.restore_state(pending.export_state())
	_expect(pending_restored.get_completion_offer("shadow_step").size() == 2, "고르기 전 제시 카드도 이어하기로 복원된다")
	var junk := ChosikSocketState.new()
	junk.restore_state({"records": {
		"shadow_step": {"tier": 3, "branch": "bogus"},
		"marshal_kick": {"tier": 3, "branch": ChosikSocketCatalog.BRANCH_SEOMYEONG},
		"blade_rush": "x",
	}})
	_expect(not junk.has_any_record(), "잘못된 기록(모르는 종파·미지원 초식·형식 오류)은 복원하지 않는다")
	var before_revision := restored.get_revision()
	restored.reset()
	_expect(not restored.has_any_record() and restored.get_tier("shadow_step") == 1, "판이 끝나면 초기화된다")
	_expect(restored.get_revision() != before_revision, "초기화는 revision 을 바꾼다(동기화 캐시 무효화)")


# --- 2) 수치 ---------------------------------------------------------------


func _test_seomyeong_profile_matches_kick_enhance_lanes() -> void:
	var tier_one := ChosikSocketEffects.build_profile(ChosikSocketState.new(), "shadow_step")
	_expect(bool(tier_one.get("active", false)), "기능이 켜져 있으면 1단 선풍각도 소켓 경로다")
	_expect(is_zero_approx(float(tier_one.get("hit_speed_bonus", -1.0))) and is_equal_approx(float(tier_one.get("prep_mult", 0.0)), 1.0), "1단은 보너스 없음")
	for tier in [2, 3, 4, 5]:
		var level := clampi(tier - 1, 0, 3)
		var profile := ChosikSocketEffects.build_profile(_state_at(ChosikSocketCatalog.BRANCH_SEOMYEONG, tier), "shadow_step")
		_expect(is_equal_approx(float(profile.get("aim_gain", -1.0)), RuntimePerkProgression.get_value("kick_enhance", "runtime_aim_gain", level)), "섬영계 %d단 조준 이득 = 천각심법 %d성" % [tier, level])
		_expect(is_equal_approx(float(profile.get("hit_speed_bonus", -1.0)), RuntimePerkProgression.get_value("kick_enhance", "runtime_hit_speed_bonus", level)), "섬영계 %d단 공속 = 천각심법 %d성" % [tier, level])
		_expect(is_equal_approx(float(profile.get("prep_mult", -1.0)), 1.0 - RuntimePerkProgression.get_value("kick_enhance", "prep_reduction", level)), "섬영계 %d단 준비 동작 = 천각심법 %d성" % [tier, level])
		_expect(int(profile.get("knockback_chance_pct", -1)) == 0 and is_zero_approx(float(profile.get("read_bonus", -1.0))), "섬영계에는 염암계 효과가 없다")
	var display := ChosikSocketCatalog.get_seomyeong_display_values(4)
	_expect(int(display.get("precision", 0)) == 40 and int(display.get("speed", 0)) == 60 and int(display.get("prep", 0)) == 35, "섬영계 4단 표시 수치 40/60/35")


func _test_yeomam_profile_and_completion_options() -> void:
	var expected := {2: [0.04, 17], 3: [0.07, 30], 4: [0.10, 45], 5: [0.10, 45]}
	for tier: int in expected.keys():
		var profile := ChosikSocketEffects.build_profile(_state_at(ChosikSocketCatalog.BRANCH_YEOMAM, tier), "shadow_step")
		_expect(is_equal_approx(float(profile.get("read_bonus", -1.0)), float(expected[tier][0])), "염암계 %d단 경직 보너스" % tier)
		_expect(int(profile.get("knockback_chance_pct", -1)) == int(expected[tier][1]), "염암계 %d단 넉백볼 확률" % tier)
		_expect(int(profile.get("knockback_fixed_pct", -1)) == 150, "염암계 넉백볼은 화재형 넉백 150%")
		_expect(is_zero_approx(float(profile.get("hit_speed_bonus", -1.0))), "염암계에는 섬영계 효과가 없다")
	var boosted := _state_at(ChosikSocketCatalog.BRANCH_YEOMAM, 5)
	boosted.set_completion_offer("shadow_step", [{"kind": "option", "id": ChosikSocketCatalog.OPTION_BRANCH_EFFECT}])
	boosted.choose_completion("shadow_step", {"kind": "option", "id": ChosikSocketCatalog.OPTION_BRANCH_EFFECT})
	var boosted_profile := ChosikSocketEffects.build_profile(boosted, "shadow_step")
	_expect(is_equal_approx(float(boosted_profile.get("read_bonus", 0.0)), 0.15), "종파 효과 50% 강화는 경직 보너스를 1.5배로")
	_expect(int(boosted_profile.get("knockback_chance_pct", 0)) == 68, "종파 효과 50% 강화는 넉백볼 45% → 68%")
	var cooldown := _state_at(ChosikSocketCatalog.BRANCH_SEOMYEONG, 5)
	cooldown.choose_completion("shadow_step", {"kind": "option", "id": ChosikSocketCatalog.OPTION_COOLDOWN})
	_expect(is_equal_approx(float(ChosikSocketEffects.build_profile(cooldown, "shadow_step").get("cooldown_mult", 0.0)), 0.70), "쿨타임 옵션은 0.7배")
	var gauge := _state_at(ChosikSocketCatalog.BRANCH_SEOMYEONG, 5)
	gauge.choose_completion("shadow_step", {"kind": "option", "id": ChosikSocketCatalog.OPTION_GAUGE_COST})
	_expect(is_equal_approx(float(ChosikSocketEffects.build_profile(gauge, "shadow_step").get("gauge_cost_reduction", 0.0)), 50.0), "기력 옵션은 50 감소")


func _test_unsupported_skill_is_inactive() -> void:
	var state := ChosikSocketState.new()
	_expect(not bool(ChosikSocketEffects.build_profile(state, "marshal_kick").get("active", true)), "무영발은 슬라이스에서 소켓 경로가 아니다")
	_expect(not bool(ChosikSocketEffects.build_profile(null, "shadow_step").get("active", true)), "소켓 상태가 없으면 선풍각도 예전 경로")


# 7) 구슬 간격: 어느 그림이든 구슬끼리 붙지 않는다(사용자 2026-10-06 "구슬이 너무 가까이 붙어있는 경우가 있음").
# 전제 레그: 수채화 당혜의 적어 둔 좌표에는 실제로 붙는 쌍이 있다(밀어내기가 없으면 RED 가 나는 입력).
func _test_socket_uvs_keep_beads_apart() -> void:
	var skill_id := ChosikSocketCatalog.SKILL_SHADOW_STEP
	var spacing := ChosikSocketCatalog.SOCKET_MIN_SPACING_UV
	var by_icon: Dictionary = (ChosikSocketCatalog.SKILLS[skill_id] as Dictionary).get("socket_uvs_by_icon", {})
	_expect(by_icon.size() >= 2, "선풍각은 그림 두 장의 구슬 좌표를 가진다")
	var crowded_icons: Array[String] = []
	for icon_file_value: Variant in by_icon.keys():
		var icon_file := str(icon_file_value)
		var authored := ChosikSocketCatalog.get_authored_socket_uvs(skill_id, icon_file)
		if _min_pair_distance(authored) < spacing:
			crowded_icons.append(icon_file)
		var spaced := ChosikSocketCatalog.get_socket_uvs(skill_id, "res://assets/skills/" + icon_file)
		_expect(spaced.size() == ChosikSocketCatalog.SOCKET_COUNT, "%s: 구슬 4개" % icon_file)
		_expect(_min_pair_distance(spaced) >= spacing - 0.001,
			"%s: 구슬 사이 거리 %.3f 은 %.2f 이상이어야 한다" % [icon_file, _min_pair_distance(spaced), spacing])
		# 카드 소켓 십자 가시 끝(가운데에서 아이콘 폭 0.074 x 1.62)끼리도 닿지 않는다.
		_expect(_min_pair_distance(spaced) > 2.0 * CARD_SOCKET_RADIUS_UV * CARD_SOCKET_SPIKE_TIP,
			"%s: 카드 소켓 가시 끝끼리 닿지 않는다" % icon_file)
		for uv: Vector2 in spaced:
			_expect(uv.distance_to(Vector2(0.5, 0.5)) <= ChosikSocketCatalog.SOCKET_MAX_CENTER_DISTANCE_UV + 0.001,
				"%s: 밀린 구슬도 원판 안 (%.3f, %.3f)" % [icon_file, uv.x, uv.y])
		if _min_pair_distance(authored) >= spacing:
			var unchanged := true
			for index in range(authored.size()):
				unchanged = unchanged and spaced[index].distance_to(authored[index]) < 0.0001
			_expect(unchanged, "%s: 이미 넉넉한 구슬은 적어 둔 특징 부위 그대로" % icon_file)
		# 강화 화면 실제 배치: 금테(구슬 반지름 x 1.24)끼리 금테 반지름 이상 떨어지고, 원판 테두리와도 금테 반지름 이상 떨어진다.
		var layout := ChosikSocketForgeLayout.build(Rect2(0.0, 0.0, 1600.0, 654.0), spaced)
		var centers: Array = layout.get("bead_centers", [])
		var rim_radius := float(layout.get("bead_radius", 0.0)) * FORGE_RIM_SCALE
		var medallion_center: Vector2 = layout.get("medallion_center", Vector2.ZERO)
		var medallion_radius := float(layout.get("medallion_radius", 0.0))
		_expect(centers.size() == ChosikSocketCatalog.SOCKET_COUNT and rim_radius > 0.0, "%s: 강화 화면 구슬 배치" % icon_file)
		for i in range(centers.size()):
			var rim_margin := medallion_radius - ((centers[i] as Vector2).distance_to(medallion_center) + rim_radius)
			_expect(rim_margin >= rim_radius,
				"%s: 강화 화면 %d번 구슬 금테와 원판 테두리 사이 %.1fpx 은 금테 반지름 %.1fpx 이상" % [icon_file, i + 1, rim_margin, rim_radius])
			for j in range(i + 1, centers.size()):
				var gap := (centers[i] as Vector2).distance_to(centers[j] as Vector2) - 2.0 * rim_radius
				_expect(gap >= rim_radius, "%s: 강화 화면 %d·%d번 구슬 금테 사이 틈 %.1fpx 은 금테 반지름 %.1fpx 이상" % [icon_file, i + 1, j + 1, gap, rim_radius])
	_expect(crowded_icons.has("viper_shadow_step_skill_orb_watercolor_unified_v1.png"),
		"전제: 수채화 당혜의 적어 둔 좌표에는 붙는 쌍이 있다 (got %s)" % str(crowded_icons))
	var fallback := ChosikSocketCatalog.get_socket_uvs(skill_id, "res://assets/skills/unknown_orb.png")
	_expect(fallback.size() == ChosikSocketCatalog.SOCKET_COUNT and _min_pair_distance(fallback) >= spacing - 0.001,
		"모르는 그림도 첫 그림의 밀어낸 좌표로 대신한다")
	var again := ChosikSocketCatalog.space_socket_uvs(
		ChosikSocketCatalog.get_authored_socket_uvs(skill_id, "viper_shadow_step_skill_orb_watercolor_unified_v1.png"))
	var cached := ChosikSocketCatalog.get_socket_uvs(skill_id, "viper_shadow_step_skill_orb_watercolor_unified_v1.png")
	var same := again.size() == cached.size()
	for index in range(mini(again.size(), cached.size())):
		same = same and again[index].is_equal_approx(cached[index])
	_expect(same, "밀어내기는 같은 입력에 늘 같은 좌표(캐시 = 새 계산)")


func _min_pair_distance(points: Array[Vector2]) -> float:
	var best := INF
	for i in range(points.size()):
		for j in range(i + 1, points.size()):
			best = minf(best, points[i].distance_to(points[j]))
	return best


func _test_localization_complete() -> void:
	_expect(ChosikSocketLocalization.has_all_locales(), "초식 강화 문구는 7개 언어가 모두 있어야 한다")
	for key: Variant in ChosikSocketLocalization.TEXT.keys():
		var ko := str((ChosikSocketLocalization.TEXT[key] as Dictionary).get("ko", ""))
		_expect(ko.find("—") < 0, "한국어 문구에 엠대시 금지: %s" % str(key))


func _test_skill_config_modifiers_and_cache() -> void:
	var config := ViperSkillConfig.new()
	var base_cooldown := config.get_cooldown_seconds("shadow_step")
	var base_cost := config.get_skill_cost("shadow_step")
	var cached_before: Dictionary = config.get_snapshot()
	_expect(not config.set_chosik_socket_modifiers({}, {}), "같은 값이면 설정을 건드리지 않는다")
	_expect(config.set_chosik_socket_modifiers({"shadow_step": 0.7}, {"shadow_step": 50.0}), "값이 바뀌면 교체한다")
	_expect(is_equal_approx(config.get_cooldown_seconds("shadow_step"), base_cooldown * 0.7), "선풍각 쿨타임 0.7배")
	_expect(is_equal_approx(config.get_skill_cost("shadow_step"), base_cost - 50.0), "선풍각 기력 50 감소")
	_expect(is_equal_approx(config.get_cooldown_seconds("marshal_kick"), float(ViperSkillConfig.COOLDOWN_SECONDS["marshal_kick"])), "다른 초식은 그대로")
	var cached_after: Dictionary = config.get_snapshot()
	_expect(not is_same(cached_before, cached_after), "보정이 바뀌면 스냅샷 캐시가 새로 만들어진다(GRT-020)")
	_expect(is_equal_approx(float((cached_after.get("cooldown_seconds", {}) as Dictionary).get("shadow_step", 0.0)), base_cooldown * 0.7), "스냅샷 쿨타임에도 반영")
	_expect(is_equal_approx(float((cached_after.get("skill_costs", {}) as Dictionary).get("shadow_step", 0.0)), base_cost - 50.0), "스냅샷 기력에도 반영")
	config.reset_runtime_skills()
	_expect(is_equal_approx(config.get_cooldown_seconds("shadow_step"), base_cooldown), "초기화하면 보정도 풀린다")


# --- 3) 보스 AI ------------------------------------------------------------


func _test_bonus_opens_zero_chance_league_only_with_pending_bonus() -> void:
	var base := {
		"boss_mistake_chance": 0.0,
		"boss_kick_read_failure_chance": 0.0,
		"boss_kick_read_failure_chain_bonus": 0.0,
		"viper_kick_read_bonus_chance": 1.0,
		"boss_center_x": 380.0,
	}
	var with_bonus: Dictionary = base.duplicate(true)
	with_bonus["viper_kick_read_event_id"] = 1
	with_bonus["viper_kick_read_bonus_event_id"] = 1
	seed(11)
	var armed_state: Object = BossAiPredictionState.new()
	_expect(absf(_run_prediction(armed_state, 380.0, _base_context(with_bonus)) - 380.0) >= MISS_THRESHOLD, "주니어(기본 0%)에서도 염암계 보너스 이벤트는 경직 판정을 연다")
	var no_bonus_event: Dictionary = base.duplicate(true)
	no_bonus_event["viper_kick_read_event_id"] = 1
	no_bonus_event["viper_kick_read_bonus_event_id"] = 0
	no_bonus_event["boss_mistake_chance"] = 1.0
	for seed_value in range(12):
		seed(seed_value)
		var state: Object = BossAiPredictionState.new()
		var quiet: Dictionary = no_bonus_event.duplicate(true)
		quiet["viper_kick_read_event_id"] = 0
		var before: float = _run_prediction(state, 380.0, _base_context(quiet))
		var after: float = _run_prediction(state, 380.0, _base_context(no_bonus_event))
		if absf(after - before) > 0.001:
			_expect(false, "보너스 이벤트가 없으면 주니어는 예전처럼 완전 no-op (%.2f -> %.2f)" % [before, after])
			return
	_checks += 1


func _test_bonus_never_rides_chained_rolls() -> void:
	var context := {
		"boss_mistake_chance": 0.0,
		"boss_kick_read_failure_chance": 0.0,
		"boss_kick_read_failure_chain_bonus": 0.0,
		"viper_kick_read_event_id": 1,
		"viper_kick_read_chained_event_id": 1,
		"viper_kick_read_bonus_event_id": 0,
		"viper_kick_read_bonus_chance": 1.0,
		"boss_center_x": 380.0,
	}
	seed(3)
	var state: Object = BossAiPredictionState.new()
	_expect(absf(_run_prediction(state, 380.0, _base_context(context)) - 380.0) <= 0.001, "연계 킥 굴림에는 염암계 보너스가 붙지 않는다")


func _test_bonus_serial_expires_on_descent() -> void:
	var state: Object = BossAiPredictionState.new()
	var context := _base_context({
		"boss_mistake_chance": 0.0,
		"boss_kick_read_failure_chance": 0.0,
		"viper_kick_read_event_id": 1,
		"viper_kick_read_bonus_event_id": 1,
		"viper_kick_read_bonus_chance": 1.0,
		"boss_center_x": 380.0,
	})
	# 하강(vy >= 0)은 이 랠리의 기회를 끝낸다: 보너스 serial 도 굴림 없이 확인 처리.
	state.predict_future_x(Vector2(380.0, 300.0), Vector2(0.0, 6.0), 1.0, 0.0, 760.0, LIMIT_BOSS_PADDLE_WIDTH, context)
	_expect(int(state.kick_read_bonus_event_id) == 1, "하강 전환에서 보너스 serial 을 확인 처리한다")
	var later := context.duplicate(true)
	later["viper_kick_read_event_id"] = 2
	seed(5)
	_expect(absf(_run_prediction(state, 380.0, later) - 380.0) <= 0.001, "만료된 보너스는 다음 평범한 킥에 붙지 않는다")


# --- 4) 선풍각 적중 ----------------------------------------------------------


func _test_knockback_with_explicit_chance() -> void:
	var runtime: Object = ViperSkillRuntime.new()
	ViperSkillMarshalKickRuntime.mark_kick_skill_knockback_pending_with(runtime, 100, 150)
	_expect(int(runtime.kick_skill_knockback_pending_pct) == 150, "확률 100% 면 넉백볼이 확정 무장된다")
	ViperSkillMarshalKickRuntime.mark_kick_skill_knockback_pending_with(runtime, 0, 150)
	_expect(int(runtime.kick_skill_knockback_pending_pct) == 0, "확률 0% 면 무장하지 않는다")


func _test_shadow_step_hit_reads_sockets_not_kick_enhance() -> void:
	# 같은 적중을 세 조건으로 비교한다: 소켓 1단(천각심법 3성 보유) / 소켓 없음(천각심법 3성) / 섬영계 4단.
	var tier_one_speed := _shadow_step_hit_speed(_perk_state_with_sockets(ChosikSocketState.new(), 3))
	var legacy := FakePerkState.new()
	legacy.kick_enhance_level = 3
	var legacy_speed := _shadow_step_hit_speed(legacy)
	var seomyeong_speed := _shadow_step_hit_speed(_perk_state_with_sockets(_state_at(ChosikSocketCatalog.BRANCH_SEOMYEONG, 4), 0))
	_expect(tier_one_speed > 0.0 and legacy_speed > 0.0, "fixture: 선풍각 적중이 공을 쳐야 한다")
	_expect(is_equal_approx(legacy_speed / tier_one_speed, 1.0 + RuntimePerkProgression.get_value("kick_enhance", "runtime_hit_speed_bonus", 3)), "소켓 1단 선풍각은 천각심법 공속을 받지 않는다(반대 레그: 소켓이 없으면 받는다)")
	_expect(is_equal_approx(seomyeong_speed, legacy_speed), "섬영계 4단 공속 = 천각심법 극성 공속")


func _test_shadow_step_hit_publishes_bonus_event() -> void:
	var yeomam_runtime: Object = ViperSkillRuntime.new()
	_apply_shadow_step_hit(yeomam_runtime, _perk_state_with_sockets(_state_at(ChosikSocketCatalog.BRANCH_YEOMAM, 4), 0))
	_expect(int(yeomam_runtime.kick_read_event_id) == 1, "선풍각 적중은 킥 읽기 이벤트를 한 번 낸다")
	_expect(int(yeomam_runtime.kick_read_bonus_event_id) == 1, "염암계 선풍각 적중은 보너스 이벤트를 함께 낸다")
	var published: Dictionary = yeomam_runtime.get_boss_ai_context()
	_expect(int(published.get("viper_kick_read_bonus_event_id", -1)) == 1, "보스 AI 문맥에 보너스 serial 이 실린다")
	_expect(is_equal_approx(float(published.get("viper_kick_read_bonus_chance", 0.0)), 0.10), "보스 AI 문맥에 보너스 확률 10% 가 실린다")
	var seomyeong_runtime: Object = ViperSkillRuntime.new()
	_apply_shadow_step_hit(seomyeong_runtime, _perk_state_with_sockets(_state_at(ChosikSocketCatalog.BRANCH_SEOMYEONG, 4), 0))
	_expect(int(seomyeong_runtime.kick_read_bonus_event_id) == 0, "섬영계는 보너스 이벤트를 내지 않는다")
	# 넉백볼: 염암계 4단 45%. 고정 시드 200회에서 대략 45% 가 무장돼야 한다(천각심법 0성이어도).
	var armed := 0
	for index in range(200):
		seed(1000 + index)
		var runtime: Object = ViperSkillRuntime.new()
		_apply_shadow_step_hit(runtime, _perk_state_with_sockets(_state_at(ChosikSocketCatalog.BRANCH_YEOMAM, 4), 0))
		if int(runtime.kick_skill_knockback_pending_pct) == 150:
			armed += 1
	_expect(armed >= 70 and armed <= 110, "염암계 4단 넉백볼 무장률은 45%% 부근이어야 한다(실측 %d/200)" % armed)
	var none := 0
	for index in range(60):
		seed(2000 + index)
		var runtime2: Object = ViperSkillRuntime.new()
		_apply_shadow_step_hit(runtime2, _perk_state_with_sockets(ChosikSocketState.new(), 3))
		if int(runtime2.kick_skill_knockback_pending_pct) != 0:
			none += 1
	_expect(none == 0, "소켓 1단 선풍각은 천각심법 극성이어도 넉백볼을 무장하지 않는다")


func _test_shadow_step_homing_windup_shortened() -> void:
	var base_runtime := _activate_homing_shadow_step(_perk_state_with_sockets(ChosikSocketState.new(), 0))
	var fast_runtime := _activate_homing_shadow_step(_perk_state_with_sockets(_state_at(ChosikSocketCatalog.BRANCH_SEOMYEONG, 4), 0))
	_expect(base_runtime != null and fast_runtime != null, "fixture: 유도 선풍각이 발동해야 한다")
	if base_runtime == null or fast_runtime == null:
		return
	_expect(bool(base_runtime.shadow_step_homing) and bool(fast_runtime.shadow_step_homing), "fixture: 공이 가까우면 유도 전개")
	_expect(is_equal_approx(float(base_runtime.shadow_windup_total_frames), ViperSkillGeometry.SHADOW_STEP_WINDUP_FRAMES), "1단은 전개 9프레임 그대로")
	var expected := ViperSkillGeometry.SHADOW_STEP_WINDUP_FRAMES * (1.0 - RuntimePerkProgression.get_value("kick_enhance", "prep_reduction", 3))
	_expect(is_equal_approx(float(fast_runtime.shadow_windup_total_frames), expected), "섬영계 4단은 전개를 35% 줄인다")
	_expect(is_equal_approx(float(fast_runtime.shadow_windup_frames), expected), "남은 전개도 줄인 길이에서 시작한다")


# --- 도우미 ------------------------------------------------------------------


# --- 6) 전투 초식구슬 툴팁 ------------------------------------------------


func _test_orb_tooltip_title_rows_and_legacy_line() -> void:
	LanguageSettings.set_test_locale_override("ko")
	var renderer := SmasherSkillOrbTooltipRenderer.new()
	var skill_data: Dictionary = ViperSkillConfig.new().get_skill_data("shadow_step")
	var state := ChosikSocketState.new()
	var context := _tooltip_context(_perk_state_with_sockets(state, 3))

	var metrics: Dictionary = renderer._build_tooltip_metrics(context, skill_data)
	_expect(
		_tooltip_title(metrics) == "선풍각"
		and is_zero_approx(float(metrics.get("chosik_box_height", -1.0)))
		and is_equal_approx(_tooltip_header_height(metrics), SmasherSkillOrbTooltipRenderer.HEADER_HEIGHT),
		"1단 툴팁은 초식 이름만 적고 소켓 상자를 그리지 않는다"
	)
	_expect(
		str(renderer._build_description_with_runtime_bonus(skill_data, context)).find("천각심법") < 0,
		"소켓으로 움직이는 선풍각 툴팁은 천각심법 줄을 적지 않는다(런타임도 읽지 않는다)"
	)
	var legacy := FakePerkState.new()
	legacy.kick_enhance_level = 3
	_expect(
		str(renderer._build_description_with_runtime_bonus(skill_data, _tooltip_context(legacy))).find("천각심법") >= 0,
		"반대 레그: 소켓 상태가 없으면 선풍각 툴팁에 천각심법 줄이 그대로 붙는다"
	)

	state.advance("shadow_step", ChosikSocketCatalog.BRANCH_YEOMAM)
	metrics = renderer._build_tooltip_metrics(context, skill_data)
	_expect(_tooltip_title(metrics) == "선풍각 · 염암계 2단", "염암계 2단 툴팁 제목 = \"선풍각 · 염암계 2단\" (실제 %s)" % _tooltip_title(metrics))
	_expect(_tooltip_lines(metrics) == ["경직 확률 +4%p", "용광로 넉백볼 17%"], "염암계 2단 상자 = 경직·넉백볼 (실제 %s)" % str(_tooltip_lines(metrics)))

	state.advance("shadow_step")
	metrics = renderer._build_tooltip_metrics(context, skill_data)
	_expect(_tooltip_title(metrics) == "선풍각 · 염암계 3단", "염암계 3단 툴팁 제목 = \"선풍각 · 염암계 3단\" (실제 %s)" % _tooltip_title(metrics))
	_expect(_tooltip_lines(metrics) == ["경직 확률 +7%p", "용광로 넉백볼 30%"], "염암계 3단 상자 값이 한 단 오른다 (실제 %s)" % str(_tooltip_lines(metrics)))
	_expect(
		is_equal_approx(
			float(metrics.get("chosik_box_height", 0.0)),
			2.0 * SmasherSkillOrbTooltipRenderer.CHOSIK_ROW_HEIGHT + 2.0 * SmasherSkillOrbTooltipRenderer.CHOSIK_BOX_PADDING
		)
		and str((metrics.get("title_layout", {}) as Dictionary).get("subtitle", "?")).is_empty()
		and is_equal_approx(_tooltip_header_height(metrics), SmasherSkillOrbTooltipRenderer.HEADER_HEIGHT),
		"한국어는 합친 제목이 한 줄에 들어 머리띠 높이가 그대로이고, 상자 높이는 줄 수를 따른다"
	)

	var seomyeong_metrics: Dictionary = renderer._build_tooltip_metrics(
		_tooltip_context(_perk_state_with_sockets(_state_at(ChosikSocketCatalog.BRANCH_SEOMYEONG, 2), 0)),
		skill_data
	)
	_expect(
		_tooltip_title(seomyeong_metrics) == "선풍각 · 섬영계 2단"
		and _tooltip_lines(seomyeong_metrics) == ["킥 발사 정밀도 +10%", "공속 +15%", "준비 동작 -9%"],
		"섬영계 2단 툴팁 = 정밀도·공속·준비 동작 (실제 %s %s)" % [_tooltip_title(seomyeong_metrics), str(_tooltip_lines(seomyeong_metrics))]
	)
	var accent: Color = (seomyeong_metrics.get("chosik_section", {}) as Dictionary).get("accent", Color.WHITE)
	_expect(
		accent.is_equal_approx(ChosikSocketCatalog.get_socket_glow_color(ChosikSocketCatalog.BRANCH_SEOMYEONG)),
		"툴팁 테두리·머리띠·상자는 종파 색을 쓴다"
	)


func _test_orb_tooltip_completion_rows_and_cost_numbers() -> void:
	LanguageSettings.set_test_locale_override("ko")
	var renderer := SmasherSkillOrbTooltipRenderer.new()
	var config := ViperSkillConfig.new()
	var state := _state_at(ChosikSocketCatalog.BRANCH_YEOMAM, 5)
	var context := _tooltip_context(_perk_state_with_sockets(state, 0))

	var metrics: Dictionary = renderer._build_tooltip_metrics(context, config.get_skill_data("shadow_step"))
	var lines := _tooltip_lines(metrics)
	var kinds := _tooltip_kinds(metrics)
	_expect(
		_tooltip_title(metrics) == "선풍각 · 염암계 5단"
		and lines == ["경직 확률 +10%p", "용광로 넉백볼 45%", ChosikSocketLocalization.text("completion_pending")]
		and kinds.back() == ChosikSocketModel.TOOLTIP_ROW_PENDING,
		"5단(완성 보상 대기) 툴팁 = 4단 값 + 완성 보상 안내 (실제 %s)" % str(lines)
	)

	_expect(
		state.choose_completion("shadow_step", {"kind": ChosikSocketCatalog.COMPLETION_KIND_OPTION, "id": ChosikSocketCatalog.OPTION_BRANCH_EFFECT}),
		"완성 보상(종파 효과 강화)을 고를 수 있어야 한다"
	)
	metrics = renderer._build_tooltip_metrics(context, config.get_skill_data("shadow_step"))
	lines = _tooltip_lines(metrics)
	_expect(
		lines == ["경직 확률 +15%p", "용광로 넉백볼 68%", "완성 보상: 염암계 효과 50% 강화"]
		and _tooltip_kinds(metrics).back() == ChosikSocketModel.TOOLTIP_ROW_COMPLETION,
		"종파 효과 강화는 효과 값을 1.5배로 적고 완성 보상 줄을 붙인다 (실제 %s)" % str(lines)
	)

	var cooldown_state := _state_at(ChosikSocketCatalog.BRANCH_YEOMAM, 5)
	cooldown_state.choose_completion("shadow_step", {"kind": ChosikSocketCatalog.COMPLETION_KIND_OPTION, "id": ChosikSocketCatalog.OPTION_COOLDOWN})
	var cooldown_context := _tooltip_context(_perk_state_with_sockets(cooldown_state, 0))
	var modifiers := ChosikSocketEffects.build_skill_config_modifiers(cooldown_state, "viper")
	config.set_chosik_socket_modifiers(modifiers.get("cooldown_mults", {}), modifiers.get("cost_reductions", {}))
	var cooldown_data: Dictionary = config.get_skill_data("shadow_step")
	var cooldown_text := str(renderer._compose_cooldown_text(
		cooldown_data,
		cooldown_context,
		renderer._get_effective_skill_cooldown_seconds(cooldown_data, cooldown_context),
		0.0
	))
	_expect(
		_tooltip_lines(renderer._build_tooltip_metrics(cooldown_context, cooldown_data)).back() == "완성 보상: 선풍각 쿨타임 30% 감소"
		and cooldown_text == "쿨타임: 10.5초",
		"쿨타임 옵션은 완성 보상 줄과 툴팁 쿨타임 숫자(15초 → 10.5초)에 함께 보인다 (실제 %s)" % cooldown_text
	)

	var cost_state := _state_at(ChosikSocketCatalog.BRANCH_SEOMYEONG, 5)
	cost_state.choose_completion("shadow_step", {"kind": ChosikSocketCatalog.COMPLETION_KIND_OPTION, "id": ChosikSocketCatalog.OPTION_GAUGE_COST})
	var cost_context := _tooltip_context(_perk_state_with_sockets(cost_state, 0))
	modifiers = ChosikSocketEffects.build_skill_config_modifiers(cost_state, "viper")
	config.set_chosik_socket_modifiers(modifiers.get("cooldown_mults", {}), modifiers.get("cost_reductions", {}))
	var cost_data: Dictionary = config.get_skill_data("shadow_step")
	_expect(
		_tooltip_lines(renderer._build_tooltip_metrics(cost_context, cost_data)).back() == "완성 보상: 선풍각 기력 소모 50 감소"
		and is_equal_approx(float(renderer._get_effective_skill_cost(cost_data, cost_context)), 50.0),
		"기력 옵션은 완성 보상 줄과 툴팁 기력 비용(100 → 50)에 함께 보인다"
	)


func _test_orb_tooltip_long_title_moves_to_second_line() -> void:
	LanguageSettings.set_test_locale_override("en")
	var renderer := SmasherSkillOrbTooltipRenderer.new()
	var skill_data: Dictionary = ViperSkillConfig.new().get_skill_data("shadow_step")
	var metrics: Dictionary = renderer._build_tooltip_metrics(
		_tooltip_context(_perk_state_with_sockets(_state_at(ChosikSocketCatalog.BRANCH_YEOMAM, 3), 0)),
		skill_data
	)
	var layout: Dictionary = metrics.get("title_layout", {})
	var font: Font = ThemeDB.fallback_font
	var branch := ChosikSocketLocalization.branch_name(ChosikSocketCatalog.BRANCH_YEOMAM)
	var combined := ChosikSocketLocalization.text("tier_branch_label", {"skill": str(skill_data.get("korean", "")), "branch": branch, "tier": 3})
	var ratio_size := int(ceil(16.0 * SmasherSkillOrbTooltipRenderer.CHOSIK_TITLE_MIN_RATIO))
	_expect(
		font.get_string_size(combined, HORIZONTAL_ALIGNMENT_LEFT, -1.0, ratio_size).x > float(layout.get("room", 0.0)),
		"전제: 영어 합친 제목(%s)은 85%% 크기로도 머리띠 한 줄에 들지 않는다" % combined
	)
	_expect(
		str(layout.get("text", "")) == str(skill_data.get("korean", ""))
		and str(layout.get("subtitle", "")) == ChosikSocketLocalization.text("branch_tier_label", {"branch": branch, "tier": 3})
		and is_equal_approx(
			_tooltip_header_height(metrics),
			SmasherSkillOrbTooltipRenderer.HEADER_HEIGHT + SmasherSkillOrbTooltipRenderer.CHOSIK_SUBTITLE_HEIGHT
		),
		"들지 않는 제목은 초식 이름 아래 줄에 종파·단을 적고 머리띠를 그 줄만큼 늘린다 (실제 %s / %s)" % [str(layout.get("text", "")), str(layout.get("subtitle", ""))]
	)
	_expect(
		font.get_string_size(str(layout.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(layout.get("size", 0))).x <= float(layout.get("room", 0.0))
		and font.get_string_size(str(layout.get("subtitle", "")), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10).x <= SmasherSkillOrbTooltipRenderer.TOOLTIP_WIDTH - 2.0 * SmasherSkillOrbTooltipRenderer.PADDING,
		"머리띠의 두 줄은 오른쪽 표지·툴팁 폭 안에 든다(UI-009)"
	)
	for line_value: Variant in metrics.get("chosik_lines", []) as Array:
		var line_text := str((line_value as Dictionary).get("text", ""))
		_expect(
			font.get_string_size(SmasherSkillOrbTooltipRenderer.CHOSIK_BULLET + line_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x
			<= SmasherSkillOrbTooltipRenderer.TOOLTIP_WIDTH - 2.0 * SmasherSkillOrbTooltipRenderer.PADDING - 16.0 + 0.5,
			"영어 소켓 줄도 상자 폭 안에서 접힌다: %s" % line_text
		)


func _test_orb_tooltip_draw_receipt() -> void:
	LanguageSettings.set_test_locale_override("ko")
	var renderer := SmasherSkillOrbTooltipRenderer.new()
	var config := ViperSkillConfig.new()
	var probe := TooltipProbe.new()
	probe.renderer = renderer
	probe.hover_context = _tooltip_context(_perk_state_with_sockets(_state_at(ChosikSocketCatalog.BRANCH_YEOMAM, 3), 3))
	probe.skill_data = config.get_skill_data("shadow_step")
	get_root().add_child(probe)
	probe.queue_redraw()
	await process_frame
	var receipt: Dictionary = renderer.get_last_chosik_socket_receipt()
	var tooltip_rect: Rect2 = receipt.get("tooltip_rect", Rect2())
	var header_rect: Rect2 = receipt.get("header_rect", Rect2())
	var box_rect: Rect2 = receipt.get("box_rect", Rect2())
	_expect(
		probe.draw_count >= 1
		and str(receipt.get("title_text", "")) == "선풍각 · 염암계 3단"
		and receipt.get("line_texts", []) == ["경직 확률 +7%p", "용광로 넉백볼 30%"],
		"실제 _draw 경로가 합친 제목과 소켓 줄을 그린다 (영수증 %s)" % str(receipt)
	)
	_expect(
		box_rect.has_area()
		and tooltip_rect.encloses(box_rect)
		and box_rect.position.y >= header_rect.end.y
		and box_rect.end.y <= tooltip_rect.end.y - SmasherSkillOrbTooltipRenderer.EFFECT_PREVIEW_HEIGHT - SmasherSkillOrbTooltipRenderer.PADDING,
		"소켓 상자는 머리띠 아래·이펙트 미리보기 위·툴팁 안에 그린다"
	)

	LanguageSettings.set_test_locale_override("en")
	probe.skill_data = config.get_skill_data("shadow_step")
	probe.queue_redraw()
	await process_frame
	receipt = renderer.get_last_chosik_socket_receipt()
	header_rect = receipt.get("header_rect", Rect2())
	_expect(
		not str(receipt.get("subtitle", "")).is_empty()
		and is_equal_approx(header_rect.size.y, SmasherSkillOrbTooltipRenderer.HEADER_HEIGHT + SmasherSkillOrbTooltipRenderer.CHOSIK_SUBTITLE_HEIGHT),
		"영어는 실제 그리기에서도 둘째 줄과 늘어난 머리띠를 쓴다 (영수증 %s)" % str(receipt)
	)

	LanguageSettings.set_test_locale_override("ko")
	probe.hover_context = _tooltip_context(_perk_state_with_sockets(ChosikSocketState.new(), 3))
	probe.skill_data = config.get_skill_data("shadow_step")
	probe.queue_redraw()
	await process_frame
	_expect(
		probe.draw_count >= 3 and renderer.get_last_chosik_socket_receipt().is_empty(),
		"1단 툴팁을 그리면 소켓 표시 영수증이 비워진다"
	)
	probe.queue_free()


func _tooltip_context(perk_state: Object) -> Dictionary:
	return {
		"runtime_perk_state": perk_state,
		"scale_factor": 1.0,
		"selected_character_type": "viper",
		"view_size": Vector2(1488.0, 918.0),
		"game_offset": Vector2(364.0, 84.0),
		"mouse_pos": Vector2(300.0, 700.0),
		"special_gauge": 300.0,
		"skill_context": {},
	}


func _tooltip_title(metrics: Dictionary) -> String:
	return str((metrics.get("title_layout", {}) as Dictionary).get("text", ""))


func _tooltip_header_height(metrics: Dictionary) -> float:
	return float((metrics.get("title_layout", {}) as Dictionary).get("header_height", 0.0))


func _tooltip_lines(metrics: Dictionary) -> Array[String]:
	var texts: Array[String] = []
	for line_value: Variant in metrics.get("chosik_lines", []) as Array:
		texts.append(str((line_value as Dictionary).get("text", "")))
	return texts


func _tooltip_kinds(metrics: Dictionary) -> Array[String]:
	var kinds: Array[String] = []
	for line_value: Variant in metrics.get("chosik_lines", []) as Array:
		kinds.append(str((line_value as Dictionary).get("kind", "")))
	return kinds


func _state_at(branch: String, tier: int) -> Object:
	var state := ChosikSocketState.new()
	if tier >= 2:
		state.advance("shadow_step", branch)
	for _step in range(max(0, tier - 2)):
		state.advance("shadow_step")
	return state


func _perk_state_with_sockets(state: Object, kick_enhance_level: int) -> Object:
	var perk := FakePerkStateWithSockets.new()
	perk.socket_state = state
	perk.kick_enhance_level = kick_enhance_level
	return perk


func _build_viper_deps(perk_state: Object) -> Dictionary:
	return {
		"input_reader": FakeInput.new(),
		"skill_config": FakeSkillConfig.new(),
		"skill_state": FakeSkillState.new(),
		"orb_hud_state": FakeOrbHud.new(),
		"audio": FakeAudio.new(),
		"feedback": FakeFeedback.new(),
		"runtime_perk_state": perk_state,
		"ball_physics": FakeBallPhysics.new(),
	}


func _hit_scene() -> Dictionary:
	return {
		"ball_pos": Vector2(420.0, 690.0),
		"ball_vel": Vector2(0.0, 9.0),
		"player_collision_cooldown": 0.0,
		"ball_impact_boost": 1.0,
	}


func _hit_context() -> Dictionary:
	var context := {
		"width": 760.0,
		"height": 750.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"boss_pos": Vector2(380.0, 25.0),
		"ball_size": BALL_SIZE,
	}
	context.merge(_hit_scene(), true)
	return context


func _apply_shadow_step_hit(runtime: Object, perk_state: Object) -> Dictionary:
	var deps := _build_viper_deps(perk_state)
	runtime.shadow_step_homing = true
	return runtime._apply_shadow_step_hit(Vector2(420.0, 690.0), Vector2(160.0, 120.0), 1, "hologram", _hit_scene(), _hit_context(), deps)


func _shadow_step_hit_speed(perk_state: Object) -> float:
	seed(42)
	var runtime: Object = ViperSkillRuntime.new()
	var result := _apply_shadow_step_hit(runtime, perk_state)
	var velocity: Variant = result.get("ball_vel", Vector2.ZERO)
	return (velocity as Vector2).length() if velocity is Vector2 else 0.0


func _activate_homing_shadow_step(perk_state: Object) -> Object:
	var runtime: Object = ViperSkillRuntime.new()
	var deps := _build_viper_deps(perk_state)
	runtime.dash_origin_pos = Vector2(120.0, 700.0)
	runtime.dash_origin_valid = true
	runtime.dash_grace_frames = 36.0
	deps["input_reader"].snapshot["down_pressed"] = true
	var config := {
		"width": 760.0,
		"height": 750.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"ball_active": true,
		"ball_pos": Vector2(470.0, 640.0),
		"ball_vel": Vector2(0.0, 6.0),
		"ball_size": BALL_SIZE,
		"player_paddle_width": 155.0,
		"player_paddle_height": 50.0,
		"player_floor_y": 700.0,
		"boss_pos": Vector2(380.0, 25.0),
	}
	var activation: Dictionary = runtime.try_activate_before_movement(1.0 / 60.0, Vector2(420.0, 700.0), 300.0, config, deps)
	if not bool(activation.get("activated", false)):
		return null
	return runtime


func _base_context(overrides: Dictionary) -> Dictionary:
	var context := {
		"ai_mode": "limit",
		"play_left": 0.0,
		"play_right": 760.0,
		"hitbox_padding": HITBOX_PADDING,
		"ball_size": BALL_SIZE,
		"boss_y": 25.0,
		"boss_hitbox_height": 40.0,
		"boss_movement_accel": 1.4082,
		"boss_movement_max_speed": 11.1497,
	}
	context.merge(overrides, true)
	return context


func _run_prediction(state: Object, arrival_x: float, context: Dictionary) -> float:
	return float(state.predict_future_x(
		Vector2(arrival_x, 700.0),
		Vector2(0.0, -8.0),
		1.0,
		0.0,
		760.0,
		LIMIT_BOSS_PADDLE_WIDTH,
		context
	))


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
