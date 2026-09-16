extends SceneTree

# 캐릭터 정보창 수호령 탭 생명력 툴팁(피드백26-4, 2026-09-16): 수치는 퍼센트가 아니라 실제 생명력 초
# "현재 / 최대", 본문 첫 줄은 남은 시간(소환 중 = 소진까지, 수납/대기 = 완충까지, 소모 면제 = 소모 없음).
# 남은 시간은 런타임이 advance() 와 같은 입력으로 계산한 실제 소모/회복 속도로 나눈다(표시 ≠ 흐름 금지).
# 단위(투영 문구) + 실제 런타임 스냅샷(소환 → 수납) + 다국어 키 로 판정한다.

const Vitality := preload("res://scripts/hud/character_info_overlay_lingpet_vitality_projection.gd")
const Presenter := preload("res://scripts/hud/character_info_overlay_lingpet_presenter.gd")
const ValueUtils := preload("res://scripts/hud/character_info_overlay_value_utils.gd")
const LingpetEggRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")
const LingpetDurationState := preload("res://scripts/lingpet/lingpet_duration_state.gd")
const LanguageSettingsData := preload("res://scripts/core/language_settings_data.gd")
const Smoke := preload("res://tests/lingpet_egg_runtime_smoke.gd")

var _failures: Array[String] = []


class RatedOwner extends Smoke.FakeOwner:
	var lingpet_guardian_star_rating := 1
	var ringpet_guardian_star_rating := 1
	var lingpet_guardian_quality_score := 0.0
	var ringpet_guardian_quality_score := 0.0


func _init() -> void:
	_projection_text_contract()
	_live_runtime_contract()
	_localization_contract()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("fb26_guardian_vitality_tooltip_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _projection_text_contract() -> void:
	var draining := {"duration_pool": 38.4, "duration_pool_max": 47.0, "duration_draining": true, "duration_drain_exempt": false, "duration_drain_per_second": 0.9, "duration_recover_per_second": 0.0}
	_expect(Vitality.get_tooltip_value(draining) == "38초 / 47초", "tooltip value is the constant pool (%s)" % Vitality.get_tooltip_value(draining))
	_expect(Vitality.get_remaining_time_text(draining) == "소진까지 43초", "summoned guardian shows time until empty (%s)" % Vitality.get_remaining_time_text(draining))
	var exempt := draining.duplicate()
	exempt.duration_drain_exempt = true
	_expect(Vitality.get_remaining_time_text(exempt) == "소모 없음", "drain-exempt guardian shows no drain")
	var resting := {"duration_pool": 30.0, "duration_pool_max": 60.0, "duration_draining": false, "duration_drain_exempt": false, "duration_drain_per_second": 0.0, "duration_recover_per_second": 0.6}
	_expect(Vitality.get_remaining_time_text(resting) == "완충까지 50초", "stowed guardian shows time until full (%s)" % Vitality.get_remaining_time_text(resting))
	var full := resting.duplicate()
	full.duration_pool = 60.0
	_expect(Vitality.get_remaining_time_text(full) == "완충", "full pool reads full")
	# 옛 스냅샷(초 값 없음)은 퍼센트 폴백, 남은 시간 없음.
	_expect(Vitality.get_tooltip_value({"duration_pool_pct": 81}) == "81%" and Vitality.get_remaining_time_text({"duration_pool_pct": 81}) == "", "legacy snapshot without pool seconds falls back to percent")


func _live_runtime_contract() -> void:
	var owner := RatedOwner.new()
	owner.ai_mode = "champion"
	owner.lingpet_owned_pet_ids = ["maribo"]
	owner.owned_lingpet_ids = ["maribo"]
	owner.owned_ringpet_ids = ["maribo"]
	owner.lingpet_slots = ["maribo", "", ""]
	owner.ringpet_slots = owner.lingpet_slots.duplicate()
	owner.lingpet_slot_pet_ids = owner.lingpet_slots.duplicate()
	owner.ringpet_slot_pet_ids = owner.lingpet_slots.duplicate()
	owner.lingpet_active_slot_index = 0
	owner.ringpet_active_slot_index = 0
	var registry := Smoke.FakeRegistry.new()
	var runtime: Object = LingpetEggRuntime.new()
	registry.instances["lingpet_egg_runtime"] = runtime
	_expect(runtime.debug_grant_and_activate_pet("maribo", owner, false, "maribo_hydro_sphere", "lingpet_resonance_boost", registry, 3, 3, "maribo_bubble_trap", "lingpet_afterglow_leak", 2, 3), "fixture activates Maribo")
	runtime.update(6.1, owner, registry)
	runtime.set_duration_pool_for_tests(30.0, 60.0)
	var summoned: Dictionary = runtime.get_snapshot()
	_expect(bool(summoned.get("duration_draining", false)) and float(summoned.get("duration_drain_per_second", 0.0)) > 0.0, "summoned snapshot publishes a positive drain rate (%s)" % str(summoned.get("duration_drain_per_second")))
	_expect(is_zero_approx(float(summoned.get("duration_recover_per_second", 1.0))), "summoned snapshot has no recovery rate")
	# 소모 속도는 실제 흐름과 같다: 1초 진행 후 감소량 == 게시된 속도.
	var before := float(summoned.get("duration_pool", 0.0))
	runtime.update(1.0, owner, registry)
	var after := float(runtime.get_snapshot().get("duration_pool", 0.0))
	_expect(is_equal_approx(before - after, float(summoned.get("duration_drain_per_second", 0.0))), "published drain equals the real one-second drain (%.3f vs %.3f)" % [before - after, float(summoned.get("duration_drain_per_second", 0.0))])
	var panel: Dictionary = Presenter.build_panel_snapshot(owner, Callable(ValueUtils, "safe_owner_get"), 3)
	Presenter.merge_runtime_display_snapshot(panel, runtime.get_snapshot())
	_expect(panel.has("duration_pool") and panel.has("duration_drain_per_second"), "TAB panel snapshot carries the pool seconds and rate")
	_expect(Vitality.get_tooltip_value(panel).find("/") > 0 and Vitality.get_tooltip_value(panel).find("%") < 0, "live tooltip value is 'current / max' seconds, not percent (%s)" % Vitality.get_tooltip_value(panel))
	_expect(Vitality.get_remaining_time_text(panel).begins_with("소진까지"), "live summoned tooltip shows time until empty (%s)" % Vitality.get_remaining_time_text(panel))
	# 수납: 회복 속도 = 최대/100초, 남은 시간 = 완충까지.
	_expect(runtime.try_toggle_guardian_stow(owner, registry) and runtime.is_guardian_stowed(), "fixture stows the guardian")
	var stowed: Dictionary = runtime.get_snapshot()
	_expect(not bool(stowed.get("duration_draining", true)) and is_equal_approx(float(stowed.get("duration_recover_per_second", 0.0)), 60.0 / LingpetDurationState.REST_FULL_RECHARGE_SECONDS), "stowed snapshot publishes the rest recovery rate (%s)" % str(stowed.get("duration_recover_per_second")))
	var stowed_panel: Dictionary = Presenter.build_panel_snapshot(owner, Callable(ValueUtils, "safe_owner_get"), 3)
	Presenter.merge_runtime_display_snapshot(stowed_panel, stowed)
	_expect(Vitality.get_remaining_time_text(stowed_panel).begins_with("완충까지"), "live stowed tooltip shows time until full (%s)" % Vitality.get_remaining_time_text(stowed_panel))
	print("FB26_VITALITY summoned=", Vitality.get_tooltip_value(panel), " ", Vitality.get_remaining_time_text(panel), " stowed=", Vitality.get_remaining_time_text(stowed_panel))


func _localization_contract() -> void:
	var tables := {"EN": LanguageSettingsData.EXACT_TEXT_EN, "ZH": LanguageSettingsData.EXACT_TEXT_ZH, "JA": LanguageSettingsData.EXACT_TEXT_JA,
		"ES": LanguageSettingsData.EXACT_TEXT_ES, "PT_BR": LanguageSettingsData.EXACT_TEXT_PT_BR_OVERRIDES, "RU": LanguageSettingsData.EXACT_TEXT_RU_OVERRIDES}
	for key in ["소진까지 %s", "완충까지 %s", "완충", "소모 없음", "%d초"]:
		for table_name in tables.keys():
			_expect((tables[table_name] as Dictionary).has(key), "%s localizes '%s'" % [table_name, key])


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)
