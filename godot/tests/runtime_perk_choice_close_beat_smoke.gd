extends SceneTree

# 무공 선택 닫힘 여운 봉인 (화면 전환 연출 조사 2026-09-23 §5-1 "무공 선택 닫힘").
#
#  1. 곡선: 판은 0.24초에 걷히고, 카드는 들렸다가(1.055) 곡선으로 줄어들며(0.12) 무혼 흡수의
#     도착 섬광 시점(0.7초의 85%)에 패들에 닿는다. 받아 드는 빛은 초반에만 있다.
#  2. 흡수 도우미: 무장한 여운은 같은 흐름의 흡수 시작에만 실리고, 해제/주인 없음/리셋은 버린다.
#  3. 생산 경로: 실제 RuntimePerkState.choose_selected(표준 확정)로 고르면 게임 계약은 그대로다
#     (무공은 그 프레임에 적용, 모달도 그 프레임에 닫힘). 그 위에 흡수 효과가 고른 카드 사각형과
#     선택을 싣는다. 생산 오버레이 렌더러의 닫힌 가지가 그 효과로 카드를 그리고, 생산 update 틱이
#     시계를 흘린다. 흡수가 끝나면 그리지 않는다.
#  4. 연쇄: 대기 선택이 남아 다음 선택이 바로 열리면 흡수가 시작되지 않으므로 여운도 없고,
#     무장한 것은 해제되어 다음 흡수로 새지 않는다.

const TowerSliceFixture := preload("res://tests/support/tower_ascent_vertical_slice_fixture.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const RuntimePerkStarpointAbsorption := preload("res://scripts/characters/runtime_perk_starpoint_absorption.gd")
const CloseBeat := preload("res://scripts/hud/runtime_perk_choice_close_beat.gd")

const VIEW := Vector2(1334.0, 750.0)
const LEG_COUNT := 4

var _failures: Array[String] = []
var _legs_completed := 0


class DynamicOwner:
	extends RefCounted

	var values: Dictionary = {
		"selected_character_type": "smasher",
		"current_stage": 1,
		"runtime_perk_levels": {},
		"runtime_perk_effective_levels": {},
		"runtime_perk_pending_choices": 0,
		"runtime_perk_starpoints": 0,
		"runtime_perk_gold": 0,
		"runtime_perk_choice_active": false,
		"runtime_accessory_slot_bonus": 0,
		"runtime_laurel_leaf_count": 0,
		"runtime_paddle_scale": 1.0,
		"runtime_paddle_base_width": 155.0,
		"runtime_paddle_base_height": 50.0,
		"player_paddle_width": 155.0,
		"player_paddle_height": 50.0,
		"player_paddle_scale": 1.0,
		"player_pos": Vector2(300.0, 700.0),
		"item_perk_level_bonus": 0,
		"viper_ignition_aura_active": false,
		"ball_vel": Vector2(0.0, 12.0),
		"player_collision_cooldown": 0.0,
	}

	func _get(property: StringName) -> Variant:
		return values.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		values[str(property)] = value
		return true


class FakeOfferCatalog:
	extends RefCounted

	var choices: Array = []

	func get_choices(
		_character_type: String,
		_levels: Dictionary,
		_exclude_instant: bool,
		_target_count: int,
		_owner: Object = null,
		_registry: Object = null
	) -> Array:
		return choices.duplicate(true)


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class OverlayProbe:
	extends Node2D

	var renderer: Object
	var state: Object
	var catalog: Object

	func _draw() -> void:
		renderer.draw(self, state, catalog, VIEW, null, null)


func _init() -> void:
	# 전투 무공 선택 경로: 탑 수직 슬라이스가 켜져 있으면 별점이 탑 무혼으로 가 선택이 열리지 않는다.
	TowerSliceFixture.begin_legacy_campaign()
	call_deferred("_run")


func _run() -> void:
	_curve_contract()
	_absorption_helper_contract()
	await _production_pick_path()
	_chained_pick_disarms()
	if _legs_completed != LEG_COUNT:
		_failures.append("runtime_perk_choice_close_beat_smoke: only %d of %d legs completed (a leg aborted)" % [_legs_completed, LEG_COUNT])
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("runtime_perk_choice_close_beat_smoke: ok")
	await process_frame
	TowerSliceFixture.end_feature_flag_scope()
	quit(0 if _failures.is_empty() else 1)


func _curve_contract() -> void:
	_expect(is_equal_approx(CloseBeat.backdrop_alpha(0.0), 1.0), "curve: the backdrop starts at the settled modal alpha 1.0")
	_expect(is_zero_approx(CloseBeat.backdrop_alpha(CloseBeat.BACKDROP_FADE_SEC)), "curve: the backdrop is gone after 0.24s")
	var previous := 2.0
	var monotonic := true
	for step in range(0, 13):
		var alpha := CloseBeat.backdrop_alpha(float(step) * 0.02)
		if alpha > previous + 0.0001:
			monotonic = false
		previous = alpha
	_expect(monotonic, "curve: the backdrop only fades")
	var rect := Rect2(Vector2(560.0, 220.0), Vector2(214.0, 316.0))
	var target := Vector2(380.0, 725.0)
	_expect(is_equal_approx(CloseBeat.card_scale(0.0), 1.0) and CloseBeat.card_center(rect, target, 0.0).is_equal_approx(rect.get_center()), "curve: the card starts exactly where it was picked")
	_expect(is_equal_approx(CloseBeat.card_scale(CloseBeat.LIFT_SEC), CloseBeat.LIFT_SCALE), "curve: the card lifts to 1.055 first")
	_expect(CloseBeat.card_center(rect, target, CloseBeat.LIFT_SEC).is_equal_approx(rect.get_center() + Vector2(0.0, -CloseBeat.LIFT_PX)), "curve: the lift raises the card 30px")
	var arrival := CloseBeat.ARRIVAL_SEC - 0.0001
	_expect(CloseBeat.card_scale(arrival) < 0.13 and CloseBeat.card_center(rect, target, arrival).distance_to(target) < 1.0, "curve: the card shrinks into the paddle")
	_expect(is_equal_approx(CloseBeat.ARRIVAL_SEC, RuntimePerkStarpointAbsorption.DURATION * 0.85) and CloseBeat.ARRIVAL_SEC < RuntimePerkStarpointAbsorption.DURATION, "curve: arrival meets the absorption burst inside the absorption window")
	_expect(not CloseBeat.is_card_in_flight(CloseBeat.ARRIVAL_SEC), "curve: nothing flies after arrival")
	_expect(is_equal_approx(CloseBeat.flash_alpha(0.0), CloseBeat.FLASH_PEAK_ALPHA) and is_zero_approx(CloseBeat.flash_alpha(CloseBeat.FLASH_END_SEC)), "curve: the acceptance light is brightest on the click frame and gone by 0.18s")
	_expect(CloseBeat.flash_alpha(0.05) < CloseBeat.flash_alpha(0.0) and CloseBeat.flash_alpha(0.12) < CloseBeat.flash_alpha(0.05), "curve: the acceptance light only fades")
	_expect(is_equal_approx(CloseBeat.dismiss_scale(0.0), 1.0) and is_zero_approx(CloseBeat.dismiss_drop(0.0)), "curve: unpicked cards start exactly in place")
	_expect(CloseBeat.dismiss_scale(CloseBeat.DISMISS_SEC - 0.0001) < 0.06 and not CloseBeat.is_dismissing(CloseBeat.DISMISS_SEC), "curve: unpicked cards fold to a point by 0.16s")
	_legs_completed += 1


func _absorption_helper_contract() -> void:
	var owner := DynamicOwner.new()
	var helper: Object = RuntimePerkStarpointAbsorption.new()
	var payload := {"choice": {"id": "probe"}, "card_rect": Rect2(0, 0, 10, 10), "paper_variant": 1, "animation_time": 1.0}
	helper.arm_choice_close(payload)
	helper.start(owner)
	var carried: Dictionary = helper.get_choice_close_effect()
	_expect(not carried.is_empty() and str((carried.get(RuntimePerkStarpointAbsorption.CHOICE_CLOSE_KEY, {}) as Dictionary).get("choice", {}).get("id", "")) == "probe", "helper: an armed close rides the next absorption start")
	_expect(not helper.has_pending_choice_close(), "helper: starting consumes the armed close")
	helper.update(RuntimePerkStarpointAbsorption.DURATION + 0.01, Vector2.ZERO, owner, {})
	_expect(helper.get_choice_close_effect().is_empty(), "helper: the close ends with the absorption")
	helper.start(owner)
	_expect(helper.get_choice_close_effect().is_empty(), "helper: a plain absorption carries no close")
	helper.arm_choice_close(payload)
	helper.disarm_choice_close()
	helper.start(owner)
	_expect(helper.get_choice_close_effect().is_empty(), "helper: a disarmed close never reaches an absorption")
	helper.arm_choice_close(payload)
	helper.start(null)
	_expect(not helper.has_pending_choice_close() and helper.get_choice_close_effect().is_empty(), "helper: an ownerless start drops the armed close")
	helper.arm_choice_close(payload)
	helper.reset()
	_expect(not helper.has_pending_choice_close(), "helper: reset drops the armed close")
	_legs_completed += 1


func _production_pick_path() -> void:
	var fixture := _make_fixture(1)
	var perk_state: Object = fixture.perk_state
	var owner: Object = fixture.owner
	var registry: Object = fixture.registry
	_expect(bool(fixture.opened) and bool(perk_state.is_choice_active()), "production: the choice opens through collect_star_points")
	perk_state.animation_time = 0.30
	perk_state.selected_index = 1
	var rects: Array = perk_state.get_card_rects(VIEW)
	var chosen: Dictionary = (perk_state.current_choices[1] as Dictionary).duplicate(true)
	var chosen_id := str(chosen.get("id", ""))
	var chosen_rect: Rect2 = rects[1] if rects.size() > 1 else Rect2()
	perk_state.choose_selected(owner, registry, VIEW)
	_expect(not bool(perk_state.is_choice_active()), "production: the pick still closes the modal on the click frame (game contract unchanged)")
	_expect(int((perk_state.runtime_skill_levels as Dictionary).get(chosen_id, 0)) >= 1, "production: the pick still applies the perk on the click frame (%s)" % chosen_id)
	var effect: Dictionary = CloseBeat.get_effect(perk_state)
	var close: Dictionary = effect.get(RuntimePerkStarpointAbsorption.CHOICE_CLOSE_KEY, {})
	_expect(not effect.is_empty(), "production: the absorption started by the close carries the picked card")
	_expect((close.get("card_rect", Rect2()) as Rect2).is_equal_approx(chosen_rect) and chosen_rect.has_area(), "production: the carried rect is the picked card's rect")
	_expect(int(close.get("paper_variant", -1)) == 1 and str((close.get("choice", {}) as Dictionary).get("id", "")) == chosen_id, "production: the carried card keeps its slot variant and choice")
	_expect(not perk_state._starpoint_absorption.has_pending_choice_close(), "production: nothing stays armed after the pick")

	var renderer: Object = RuntimePerkOverlayRenderer.new()
	_expect(bool(renderer.has_visible_effects(perk_state, null)), "production: the battle drawer's visibility gate lets the closed overlay draw")
	var probe := OverlayProbe.new()
	probe.renderer = renderer
	probe.state = perk_state
	probe.catalog = fixture.catalog
	root.add_child(probe)
	var before := int(CloseBeat.get_last_draw_receipt().get("serial", 0))
	await _render(probe)
	var first: Dictionary = CloseBeat.get_last_draw_receipt()
	_expect(int(first.get("serial", 0)) > before, "production: the closed overlay draws the close beat")
	_expect(is_equal_approx(float(first.get("card_scale", 0.0)), 1.0) and is_equal_approx(float(first.get("backdrop_alpha", 0.0)), 1.0), "production: the first closed frame continues the modal (card 1.0, backdrop 1.0)")
	_expect(int(first.get("dismissed_count", 0)) == 2, "production: the two unpicked cards fold away from their places (%d)" % int(first.get("dismissed_count", 0)))
	perk_state.update(0.30, VIEW, owner, registry)
	await _render(probe)
	var mid: Dictionary = CloseBeat.get_last_draw_receipt()
	_expect(float(mid.get("card_scale", 0.0)) < CloseBeat.LIFT_SCALE and float(mid.get("card_scale", 0.0)) > CloseBeat.END_SCALE, "production: the update tick moves the card mid-flight (%.3f)" % float(mid.get("card_scale", 0.0)))
	_expect(is_zero_approx(float(mid.get("backdrop_alpha", 1.0))), "production: the backdrop has lifted by 0.30s")
	_expect(int(mid.get("dismissed_count", -1)) == 0, "production: the unpicked cards are gone by 0.30s")
	_expect((mid.get("card_center", Vector2.ZERO) as Vector2).y > chosen_rect.get_center().y, "production: the card is heading down toward the paddle")
	perk_state.update(0.45, VIEW, owner, registry)
	var after := int(CloseBeat.get_last_draw_receipt().get("serial", 0))
	await _render(probe)
	_expect(int(CloseBeat.get_last_draw_receipt().get("serial", 0)) == after, "production: nothing is drawn once the absorption window ends")
	probe.queue_free()
	await process_frame
	_legs_completed += 1


func _chained_pick_disarms() -> void:
	var fixture := _make_fixture(2)
	var perk_state: Object = fixture.perk_state
	_expect(bool(fixture.opened) and int(perk_state.pending_skill_choices) >= 2, "chain: two pending choices open")
	perk_state.animation_time = 0.30
	perk_state.selected_index = 0
	perk_state.choose_selected(fixture.owner, fixture.registry, VIEW)
	_expect(bool(perk_state.is_choice_active()), "chain: the next choice opens at once")
	_expect(CloseBeat.get_effect(perk_state).is_empty(), "chain: no absorption, so no close beat between chained choices")
	_expect(not perk_state._starpoint_absorption.has_pending_choice_close(), "chain: the unused close is disarmed, not left for a later absorption")
	_legs_completed += 1


func _make_fixture(star_points: int) -> Dictionary:
	var owner := DynamicOwner.new()
	var perk_state: Object = RuntimePerkState.new()
	var catalog: Object = RuntimePerkCatalog.new()
	var offers := FakeOfferCatalog.new()
	offers.choices = _passive_choices(catalog)
	var registry := FakeRegistry.new()
	registry.instances = {
		"runtime_perk_state": perk_state,
		"runtime_perk_catalog": catalog,
	}
	var opened := bool(perk_state.collect_star_points(star_points, "smasher", offers, owner, registry))
	return {"owner": owner, "perk_state": perk_state, "registry": registry, "catalog": catalog, "opened": opened}


# 활성 해금(비행 경로)이 아닌 일반 무공 세 장. 카탈로그 목록 순서로 결정적으로 고른다.
func _passive_choices(catalog: Object) -> Array:
	var picked: Array = []
	for entry_value in catalog.get_debug_perk_entries("smasher"):
		var entry: Dictionary = entry_value
		if str(entry.get("debug_group", "")) != "common":
			continue
		if str(entry.get("unlocks_skill", "")) != "" or bool(entry.get("is_mythic", false)):
			continue
		picked.append(entry.duplicate(true))
		if picked.size() == 3:
			break
	return picked


func _render(probe: Node2D) -> void:
	probe.queue_redraw()
	await process_frame
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append("runtime_perk_choice_close_beat_smoke: " + message)
