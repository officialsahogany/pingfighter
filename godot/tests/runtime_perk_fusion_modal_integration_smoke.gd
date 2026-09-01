extends SceneTree

const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const PerkFusionModalLayout := preload("res://scripts/characters/perk_fusion_modal_layout.gd")
const PerkFusionByproductCatalog := preload("res://scripts/characters/perk_fusion_byproduct_catalog.gd")
const PerkFusionOutcomeRules := preload("res://scripts/characters/perk_fusion_outcome_rules.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const PerkFusionOverlayRenderer := preload("res://scripts/hud/perk_fusion_overlay_renderer.gd")

var _failures: Array[String] = []


class UnlockAllStore:
	extends RefCounted

	func is_unlocked(_content_type: String, _content_id: String) -> bool:
		return true


class RegistryStub:
	extends RefCounted

	var state: Object
	var catalog: Object
	var mythic_runtime: Object
	var unlock_store := UnlockAllStore.new()


	func _init(state_value: Object, catalog_value: Object, mythic_value: Object = null) -> void:
		state = state_value
		catalog = catalog_value
		mythic_runtime = mythic_value


	func get_instance(key: String) -> Object:
		match key:
			"runtime_perk_state":
				return state
			"runtime_perk_catalog":
				return catalog
			"mythic_item_runtime":
				return mythic_runtime
			"tower_ascent_unlock_store":
				return unlock_store
		return null


# 비-5레벨 자격 fixture: item_luck과 같은 데이터 형상이지만 max_level=3인
# 융합 후보 — null 카탈로그의 max=5 가정이면 한계돌파 자격이 갈라진다.
class LimitBreakCatalogStub:
	extends RefCounted

	var real: Object = RuntimePerkCatalog.new()
	var stub_max_level := 3

	func get_perk_data(perk_id: String) -> Dictionary:
		if perk_id == "test_alloy_core":
			var data: Dictionary = real.get_perk_data("item_luck").duplicate(true)
			data["max_level"] = stub_max_level
			return data
		if perk_id == "test_alloy_lattice":
			var lattice: Dictionary = real.get_perk_data("common_bulk_up").duplicate(true)
			lattice["max_level"] = stub_max_level
			return lattice
		return real.get_perk_data(perk_id)


	func get_slot_cost_for_level(perk_data: Dictionary, level: int) -> int:
		return real.get_slot_cost_for_level(perk_data, level)


class MythicRuntimeStub:
	extends RefCounted

	var after_choice_calls := 0
	var choice_bonus_calls := 0

	func try_after_perk_choice(_choice_id: String, _owner: Object, _registry: Object) -> bool:
		after_choice_calls += 1
		return false

	func get_runtime_perk_choice_count_bonus(_owner: Object, _registry: Object) -> int:
		choice_bonus_calls += 1
		return 1


class CooldownProbe:
	extends RefCounted

	var pause_calls := 0
	var resume_calls := 0

	func pause_from_runtime_state(_runtime_state: Object, _owner: Object, _registry: Object) -> void:
		pause_calls += 1

	func resume_from_runtime_state(_runtime_state: Object) -> void:
		resume_calls += 1


class RollProbe:
	extends RefCounted

	var call_count := 0
	var value := 0.0


	func _init(p_value: float) -> void:
		value = p_value


	func next_roll() -> float:
		call_count += 1
		return value


class ResumeSafetyProbe:
	extends RefCounted

	var arm_calls := 0

	func try_arm_from_runtime_state(_runtime_state: Object, _owner: Object, _registry: Object) -> void:
		arm_calls += 1


class AbsorptionProbe:
	extends RefCounted

	var start_calls := 0

	func start_from_runtime_state(_runtime_state: Object, _owner: Object) -> void:
		start_calls += 1

	func is_active_from_runtime_state(_runtime_state: Object) -> bool:
		return start_calls > 0


const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")

var _overlay_draw_ran := false
var _overlay_state: Object
var _overlay_catalog: Object
var _overlay_renderer: Object
var _overlay_perf_probe: Object


class PerfLabelProbe:
	extends RefCounted

	var labels: Array = []

	func begin_sample() -> int:
		return 0

	func finish_sample(label: String, _start_usec: int) -> void:
		labels.append(label)


class FusionOverlayRendererProbe:
	extends RefCounted

	var draw_calls := 0
	var last_snapshot: Dictionary = {}
	var last_catalog: Object
	var last_view_size := Vector2.ZERO

	func prewarm_assets() -> void:
		pass

	func draw(
		_canvas: CanvasItem,
		snapshot: Dictionary,
		catalog: Object,
		view_size: Vector2,
		_icon_renderer: Object,
		_card_renderer: Object = null,
		_button_drawer: Object = null
	) -> void:
		draw_calls += 1
		last_snapshot = snapshot.duplicate(true)
		last_catalog = catalog
		last_view_size = view_size


class K6OutcomeHoverRendererProbe:
	extends PerkFusionOverlayRenderer

	var remove_hover_route := false

	func _draw_outcome_hover_feedback(
		canvas: CanvasItem,
		medallion_rect: Rect2,
		probability_rect: Rect2,
		display_name: String,
		tooltip_text: String,
		accent: Color,
		lod_contract: Dictionary
	) -> Dictionary:
		if remove_hover_route:
			return {"removed_hover_route": true}
		return super._draw_outcome_hover_feedback(
			canvas,
			medallion_rect,
			probability_rect,
			display_name,
			tooltip_text,
			accent,
			lod_contract
		)


class K4PointerRendererProbe:
	extends PerkFusionOverlayRenderer

	var remove_premium_button_route := false

	func _paint_premium_button(
		canvas: CanvasItem,
		rect: Rect2,
		label: String,
		enabled: bool,
		primary: bool,
		card_renderer: Object,
		hovered: bool,
		pressed: bool,
		reduced_lod: bool
	) -> bool:
		if remove_premium_button_route:
			return false
		return super._paint_premium_button(
			canvas,
			rect,
			label,
			enabled,
			primary,
			card_renderer,
			hovered,
			pressed,
			reduced_lod
		)


class K6ProductionCanvas:
	extends Node2D

	var outer_renderer: Object
	var runtime_state: Object
	var catalog: Object
	var view_size := Vector2(760.0, 750.0)

	func _draw() -> void:
		if outer_renderer == null or runtime_state == null:
			return
		outer_renderer.draw(self, runtime_state, catalog, view_size)


func _init() -> void:
	if OS.get_environment("FEEDBACK15_K6_HOVER_ROUTE_ONLY") == "1":
		await _verify_k6_outcome_hover_production_route()
		_finish_test_run()
		return
	if OS.get_environment("FEEDBACK15_K4_POINTER_ROUTE_ONLY") == "1":
		await _verify_k4_pointer_production_route()
		_finish_test_run()
		return
	_verify_material_cancel_is_a_noop()
	_verify_s2_commit_and_s4_next_modal_boundary()
	_verify_low_count_rare_promotion_commits_through_s2()
	_verify_result_box_dowsing_finish_is_transactionally_idempotent()
	_verify_rt_release_gate_blocks_phase_cascade()
	_verify_late_phase_click_routes_preserve_animation_and_finish_reveal()
	_verify_modal_preview_rebuilds_only_when_selection_changes()
	_verify_core_stabilizer_preview_matches_committed_result()
	_verify_modal_preview_matches_commit_catalog_for_non_default_max_levels()
	_verify_commit_authority_and_preview_cache_across_catalog_swaps()
	_verify_last_choice_closes_only_after_reveal()
	_verify_real_input_router_full_modal_roundtrip()
	_verify_real_router_cancel_paths_and_reset_release()
	await _verify_real_overlay_draw_routes_fusion_modal()
	await _verify_k4_pointer_production_route()
	await _verify_k6_outcome_hover_production_route()
	_finish_test_run()


func _finish_test_run() -> void:

	if _failures.is_empty():
		print("runtime_perk_fusion_modal_integration_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_material_cancel_is_a_noop() -> void:
	var fixture: Dictionary = _build_fixture(2)
	var state: Object = fixture["state"]
	var registry: Object = fixture["registry"]
	var original_choices: Array = state.current_choices.duplicate(true)
	state.choose_selected(null, registry, Vector2(760.0, 750.0))
	_expect(state.is_perk_fusion_modal_active(), "fusion card should enter the nested materials modal")
	var cancel_result: Dictionary = state._cancel_perk_fusion_modal()
	_expect(bool(cancel_result.get("cancel_to_choices", false)), "materials cancel should request the original choice screen")
	_expect(not state.is_perk_fusion_modal_active(), "materials cancel should leave only the raw perk choice screen")
	_expect(state.current_choices == original_choices, "materials cancel should restore the exact frozen offer snapshot")
	_expect(state.choice_active and state.pending_skill_choices == 2, "materials cancel must not close or consume the raw perk modal")
	_expect(state.selected_choice_sequence == 0 and state.get_perk_fusion_revision() == 0, "materials cancel must not mutate sequence or fusion revision")


func _verify_s2_commit_and_s4_next_modal_boundary() -> void:
	var fixture: Dictionary = _build_fixture(2)
	var state: Object = fixture["state"]
	var registry: Object = fixture["registry"]
	state.choose_selected(null, registry, Vector2(760.0, 750.0))
	_select_pair_and_enter_confirm(state)
	var commit_result: Dictionary = state._confirm_perk_fusion_modal(null, registry, _success_rolls())
	_expect(bool(commit_result.get("accepted", false)), "S2 confirm should commit one fusion record")
	_expect(state.choice_active, "S2 commit must keep raw choice_active true")
	_expect(state.pending_skill_choices == 2, "S2 commit must not consume pending choice count")
	_expect(state.selected_choice_sequence == 0, "S2 commit must not advance selected sequence")
	_expect(state.get_perk_fusion_revision() == 1, "S2 commit should advance fusion revision exactly once")
	_expect((state.get_perk_fusion_snapshot().get("records", []) as Array).size() == 1, "S2 commit should persist the record before animation")
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "animation", "committed result should enter animation without closing")

	state._confirm_perk_fusion_modal(null, registry)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "reveal", "animation confirm should only skip to reveal")
	_expect(state.pending_skill_choices == 2 and state.selected_choice_sequence == 0, "animation skip must not finish the choice")
	state._confirm_perk_fusion_modal(null, registry)
	_expect(not state.is_perk_fusion_modal_active(), "S4 reveal confirm should finish the nested flow")
	_expect(state.pending_skill_choices == 1, "S4 finish should consume exactly one pending choice")
	_expect(state.selected_choice_sequence == 1, "S4 finish should advance sequence exactly once")
	_expect(state.choice_active, "remaining pending choice should open the next guarded modal")
	_expect(str(state.current_choice_context.get("source", "")) == "battle_starpoint", "next pending modal should preserve its source context")
	_expect(str(state.last_selected_id) == "perk_fusion", "finish path should record the fusion selection identity")
	_expect(str(state.last_selected_choice.get("type", "")) == "fusion", "S4 snapshot should publish the canonical fusion reward type")
	_expect((state.last_selected_choice.get("fusion_record", {}) as Dictionary).has("fusion_id"), "finish snapshot should carry the committed fusion record")


# 코덱스 P2(2026-08-12): +1/+2 롤 희귀 승격은 빌더 단위 씰 + 시드 소스 문자열
# 검사만으로는 생산 경로 증명이 아니다 — 실제 S2 확정→레코드 커밋 경로를
# 결정적 롤(rare_slot=0.0)로 관통해 +1개 롤에서 희귀가 커밋됨을 봉인한다.
func _verify_low_count_rare_promotion_commits_through_s2() -> void:
	var fixture: Dictionary = _build_fixture(2)
	var state: Object = fixture["state"]
	var registry: Object = fixture["registry"]
	state.choose_selected(null, registry, Vector2(760.0, 750.0))
	_select_pair_and_enter_confirm(state)
	var rolls: Dictionary = _success_rolls()
	rolls["outcome"] = 0.90
	rolls["byproduct_count"] = 0.0
	rolls["rare_slot"] = 0.0
	var commit_result: Dictionary = state._confirm_perk_fusion_modal(null, registry, rolls)
	_expect(bool(commit_result.get("accepted", false)), "rare-promotion S2 confirm should commit a fusion record")
	var record: Dictionary = commit_result.get("record", {}) as Dictionary
	var byproducts: Array = record.get("byproducts", []) as Array
	_expect(byproducts.size() == 1, "a promoted one-reward roll should still grant exactly one Superior Martial Art")
	var byproduct_catalog: Object = PerkFusionByproductCatalog.new()
	var granted_id := str(byproducts[0]) if byproducts.size() == 1 else ""
	_expect(
		str(byproduct_catalog.get_data(granted_id).get("rarity", "")) == "rare",
		"the promoted single slot must come from the live rare pool through the real commit path"
	)
	var persisted: Array = state.get_perk_fusion_snapshot().get("records", []) as Array
	_expect(
		persisted.size() == 1 and (persisted[0] as Dictionary).get("byproducts", []) == byproducts,
		"the promoted rare must persist in the committed record snapshot"
	)


# 코덱스 P3: 프리뷰의 한계돌파 자격은 실 커밋과 같은 카탈로그(max_level)를
# 봐야 한다. dash_amplification은 실 max_level=3 — null 카탈로그의 5 가정
# 이면 자격 미달로 갈라진다. 비-한계돌파 부산물을 전부 선소유해 풀 후보가
# 자격 유무로만 비거나 채워지게 만들면(available.is_empty()가 가중치를
# 가른다) 갈라짐이 preview/commit 가중치 불일치로 관측된다.
func _verify_modal_preview_matches_commit_catalog_for_non_default_max_levels() -> void:
	var state := RuntimePerkState.new()
	var catalog := LimitBreakCatalogStub.new()
	var registry := RegistryStub.new(state, catalog)
	state.runtime_skill_levels = _maxed_runtime_levels(catalog, [
		"common_swiftness",
		"sensor",
		"test_alloy_core",
		"test_alloy_lattice",
	])
	var grant_record: Dictionary = state.commit_perk_fusion(
		["common_swiftness", "sensor"],
		{
			"outcome": "byproduct",
			"byproducts": [
				"overload_circuit",
				"reverb",
				"golden_trajectory",
				"static_field",
				"recycle_protocol",
				"core_stabilize",
				"dual_catalyst",
			],
		},
		catalog
	)
	_expect(not grant_record.is_empty(), "catalog-parity fixture should pre-own every non-limit-break byproduct")
	state.pending_skill_choices = 1
	state.choice_active = true
	state.animation_time = 10.0
	state.current_choice_context = {"source": "battle_starpoint"}
	state.current_choices = [
		_fusion_card(["test_alloy_core", "test_alloy_lattice"]),
		_reserved_card(),
		_dowsing_card(),
		_gold_card(),
	]
	state.selected_index = 0
	state.choose_selected(null, registry, Vector2(760.0, 750.0))
	_select_pair_and_enter_confirm(state)
	var preview: Dictionary = state.get_perk_fusion_modal_snapshot().get("outcome_preview", {}) as Dictionary
	var commit_result: Dictionary = state._confirm_perk_fusion_modal(null, registry, _success_rolls())
	var record: Dictionary = commit_result.get("record", {}) as Dictionary
	_expect(bool(commit_result.get("accepted", false)), "catalog-parity fixture should commit through the registry catalog")
	_expect(
		record.get("weights", {}) == preview.get("weights", {}),
		"S2 preview and committed result must read the same limit-break eligibility from the same catalog (real max_level=3 source)"
	)


# 코덱스 v2-P2: (A) S2 커밋은 커밋 시점 registry가 아니라 모달 시작 시
# 보존한 카탈로그를 권위로 쓴다 — A로 시작해 B registry로 confirm해도
# 프리뷰와 같은 가중치·같은 자격으로 커밋된다. (B) 프리뷰 캐시는 모달
# 경계에서 비워진다 — 리비전 불변 취소 후 다른 카탈로그로 재진입한 두
# 번째 모달이 첫 모달의 stale 프리뷰를 서빙하면 안 된다.
func _verify_commit_authority_and_preview_cache_across_catalog_swaps() -> void:
	var view_size := Vector2(760.0, 750.0)
	var state := RuntimePerkState.new()
	var catalog_a := LimitBreakCatalogStub.new()
	var registry_a := RegistryStub.new(state, catalog_a)
	var registry_real := RegistryStub.new(state, RuntimePerkCatalog.new())
	state.runtime_skill_levels = _maxed_runtime_levels(catalog_a, [
		"common_swiftness",
		"sensor",
		"test_alloy_core",
		"test_alloy_lattice",
	])
	var preowned_byproducts: Array = []
	for byproduct_id: String in PerkFusionByproductCatalog.GENERAL_IDS + PerkFusionByproductCatalog.RARE_IDS:
		if byproduct_id != "limit_break":
			preowned_byproducts.append(byproduct_id)
	var grant_record: Dictionary = state.commit_perk_fusion(
		["common_swiftness", "sensor"],
		{
			"outcome": "byproduct",
			"byproducts": preowned_byproducts,
		},
		catalog_a
	)
	_expect(not grant_record.is_empty(), "catalog-swap fixture should pre-own every non-limit-break byproduct")
	state.pending_skill_choices = 2
	state.choice_active = true
	state.animation_time = 10.0
	state.current_choice_context = {"source": "battle_starpoint"}
	state.current_choices = [
		_fusion_card(["test_alloy_core", "test_alloy_lattice"]),
		_reserved_card(),
		_dowsing_card(),
		_gold_card(),
	]
	state.selected_index = 0

	# (B) 첫 모달: A(max=3) 카탈로그로 materials 단계에서 재료 2종을 선택해
	# 프리뷰를 캐시에 남긴 뒤, 스냅샷 재조회가 없는 직접 취소로 닫는다 —
	# 취소 직전 마지막 캐시 키(재료·materials·리비전)가 두 번째 모달의 같은
	# 지점과 정확히 일치하는 실 stale 위험 시퀀스다.
	state.choose_selected(null, registry_a, view_size)
	state._perk_fusion_modal_flow.select_source_at(0)
	state._perk_fusion_modal_flow.select_source_at(1)
	var preview_a: Dictionary = state.get_perk_fusion_modal_snapshot().get("outcome_preview", {}) as Dictionary
	state._cancel_perk_fusion_modal()
	_expect(not state.is_perk_fusion_modal_active(), "catalog-swap fixture should fully cancel the first modal")
	# 두 번째 모달: 같은 재료·같은 phase·같은 리비전(커밋 없음)이지만
	# B(max=5) 카탈로그 — 경계 초기화가 있으면 자격 없음(빈 풀) 가중치로
	# 새로 계산되고, stale이면 첫 모달의 A 가중치가 그대로 서빙된다.
	var catalog_b := LimitBreakCatalogStub.new()
	catalog_b.stub_max_level = 5
	var registry_b := RegistryStub.new(state, catalog_b)
	state.choose_selected(null, registry_b, view_size)
	state._perk_fusion_modal_flow.select_source_at(0)
	state._perk_fusion_modal_flow.select_source_at(1)
	var preview_b: Dictionary = state.get_perk_fusion_modal_snapshot().get("outcome_preview", {}) as Dictionary
	_expect(
		preview_b.get("weights", {}) != preview_a.get("weights", {}),
		"a revision-unchanged re-entry with a different catalog must rebuild the preview (no stale cache across modal boundaries)"
	)
	state._cancel_perk_fusion_modal()
	_expect(not state.is_perk_fusion_modal_active(), "catalog-swap fixture should fully cancel the second modal")

	# (A) 커밋 권위: A로 시작 -> 실 카탈로그 registry로 confirm — 보존본이
	# 권위면 프리뷰와 같은 가중치로 커밋되고, 커밋 시점 재조회면 스텁 전용
	# 재료가 무효가 되거나 가중치가 갈라진다.
	state.choose_selected(null, registry_a, view_size)
	_select_pair_and_enter_confirm(state)
	var preview_commit: Dictionary = state.get_perk_fusion_modal_snapshot().get("outcome_preview", {}) as Dictionary
	var commit_result: Dictionary = state._confirm_perk_fusion_modal(null, registry_real, _success_rolls())
	var record: Dictionary = commit_result.get("record", {}) as Dictionary
	_expect(bool(commit_result.get("accepted", false)), "S2 confirm through a swapped registry must still commit with the preserved start catalog")
	_expect(
		record.get("weights", {}) == preview_commit.get("weights", {}),
		"the preserved start catalog must stay the single authority for both preview and commit weights"
	)


func _verify_last_choice_closes_only_after_reveal() -> void:
	var fixture: Dictionary = _build_fixture(1)
	var state: Object = fixture["state"]
	var registry: Object = fixture["registry"]
	var cooldown := CooldownProbe.new()
	var resume_safety := ResumeSafetyProbe.new()
	var absorption := AbsorptionProbe.new()
	state._skill_cooldown_pause = cooldown
	state._resume_safety = resume_safety
	state._starpoint_absorption = absorption
	state.choose_selected(null, registry, Vector2(760.0, 750.0))
	_select_pair_and_enter_confirm(state)
	state._confirm_perk_fusion_modal(null, registry, _success_rolls())
	_expect(state.choice_active and state.pending_skill_choices == 1, "last pending modal must remain guarded through committed animation")
	state._confirm_perk_fusion_modal(null, registry)
	_expect(state.choice_active and state.pending_skill_choices == 1, "last pending modal must remain guarded through reveal")
	state._confirm_perk_fusion_modal(null, registry)
	_expect(not state.choice_active, "last pending modal should close only on S4 reveal confirm")
	_expect(state.pending_skill_choices == 0 and state.selected_choice_sequence == 1, "last finish should consume/sequence exactly once")
	_expect(state.current_choices.is_empty(), "normal finish path should clear the frozen offer")
	_expect(cooldown.resume_calls == 1, "last S4 finish should resume skill cooldowns exactly once")
	_expect(resume_safety.arm_calls == 1, "last S4 finish should arm the resume ramp exactly once")
	_expect(absorption.start_calls == 1, "last S4 finish should start starpoint absorption exactly once")


func _verify_result_box_dowsing_finish_is_transactionally_idempotent() -> void:
	# The production opener shuffles ordinary lanes. Pin the global RNG so this
	# adversarial protected-lane fixture is deterministic across test order.
	seed(170071)
	var mythic := MythicRuntimeStub.new()
	var state := RuntimePerkState.new()
	var catalog := RuntimePerkCatalog.new()
	var registry := RegistryStub.new(state, catalog, mythic)
	var cooldown := CooldownProbe.new()
	var resume_safety := ResumeSafetyProbe.new()
	var absorption := AbsorptionProbe.new()
	state._skill_cooldown_pause = cooldown
	state._resume_safety = resume_safety
	state._starpoint_absorption = absorption

	# Build the plan's adversarial S2 fixture through the production opener:
	# the current full-slot contract reserves at most one rare Chosik replacement,
	# Dowsing marks another card, and an ordinary lane becomes the fusion card.
	PerkConversionFlags.debug_set_enabled(true)
	catalog.mythic_jackpot_offer_chance = 0.0
	var full_slot_roll := RollProbe.new(0.0)
	catalog.set_full_chosik_swap_offer_roll_for_tests(Callable(full_slot_roll, "next_roll"))
	state.runtime_skill_levels = _maxed_runtime_levels(catalog, [
		"item_luck",
		"common_bulk_up",
		"dash_lightweight",
		"dash_module_control",
		"unlock_magnum_grip",
		"unlock_plasma",
		"unlock_recovery_skill",
		"item_gauge_mastery",
	])
	# Keep one ordinary owned upgrade below max so the production opener has a
	# base lane before protected/full-slot lanes and fusion injection are added.
	state.runtime_skill_levels["item_gauge_mastery"] = 1
	state.pending_skill_choices = 2
	# 결정적 RNG seam: 실 open 경로가 스스로 융합 카드를 노출해야 한다 —
	# _try_inject 직접 호출 fallback은 실 배선 미관통을 은닉하므로 금지.
	state.set_test_perk_fusion_offer_roll_override(0.0, 0.0)
	state.open_next_choice(
		"smasher",
		catalog,
		true,
		null,
		registry,
		null,
		{"source": "result_box_starpoint_choice"}
	)
	var fusion_index: int = _find_choice_index(state.current_choices, "perk_fusion")
	_expect(fusion_index >= 0, "the real result-box open path should expose one fusion card deterministically")
	_expect(state._test_perk_fusion_offer_roll_override.is_empty(), "the deterministic offer seam must be consumed by the real open exactly once")
	_expect(full_slot_roll.call_count == 1, "combined S2 fixture should roll the full-slot Chosik gate exactly once")
	_expect(_count_offer_lane(state.current_choices, "full_chosik_swap_reserved") == 1, "combined S2 fixture should preserve one protected full-slot Chosik replacement")
	_expect(_count_offer_lane(state.current_choices, "dowsing_bonus") == 1, "combined S2 fixture should preserve the actual Dowsing bonus lane")
	_expect(mythic.choice_bonus_calls == 1, "initial result-box opener should query Dowsing exactly once")
	_expect(cooldown.pause_calls == 1, "initial result-box opener should pause cooldowns exactly once")
	state.selected_index = maxi(0, fusion_index)
	state.animation_time = 10.0

	var frozen_offer: Array = state.current_choices.duplicate(true)
	var frozen_context: Dictionary = state.current_choice_context.duplicate(true)
	var pending_before_s2: int = int(state.pending_skill_choices)
	var sequence_before_s2: int = int(state.selected_choice_sequence)
	var dowsing_calls_before_s2: int = mythic.choice_bonus_calls
	var pause_calls_before_s2: int = cooldown.pause_calls
	state.choose_selected(null, registry, Vector2(760.0, 750.0))
	_select_pair_and_enter_confirm(state)
	var commit_result: Dictionary = state._confirm_perk_fusion_modal(null, registry, _success_rolls())
	_expect(bool(commit_result.get("accepted", false)), "combined result-box S2 should commit its fusion record")
	_expect(state.get_perk_fusion_revision() == 1, "combined result-box S2 should advance fusion revision exactly once")
	_expect((state.get_perk_fusion_snapshot().get("records", []) as Array).size() == 1, "combined result-box S2 should append exactly one record")
	_expect(state.choice_active, "combined result-box S2 must keep raw choice_active true")
	_expect(state.pending_skill_choices == pending_before_s2, "combined result-box S2 must not consume pending choices")
	_expect(state.selected_choice_sequence == sequence_before_s2, "combined result-box S2 must not advance the choice sequence")
	_expect(state.current_choices == frozen_offer and state.current_choice_context == frozen_context, "combined result-box S2 must retain the frozen offer and source context")
	_expect(mythic.after_choice_calls == 0, "combined result-box S2 must not roll Megingjord")
	_expect(mythic.choice_bonus_calls == dowsing_calls_before_s2, "combined result-box S2 must not open/query the next Dowsing offer")
	_expect(cooldown.pause_calls == pause_calls_before_s2, "combined result-box S2 must not pause cooldowns for a next modal")
	_expect(cooldown.resume_calls == 0 and resume_safety.arm_calls == 0 and absorption.start_calls == 0, "combined result-box S2 must not run close/resume/ramp callbacks")

	state._confirm_perk_fusion_modal(null, registry)
	_expect(state.pending_skill_choices == pending_before_s2 and state.selected_choice_sequence == sequence_before_s2, "S3 skip must keep the raw result-box transaction frozen")
	_expect(mythic.after_choice_calls == 0 and mythic.choice_bonus_calls == dowsing_calls_before_s2, "S3 skip must not run Megingjord or next-open work")
	_expect(cooldown.pause_calls == pause_calls_before_s2 and cooldown.resume_calls == 0 and resume_safety.arm_calls == 0 and absorption.start_calls == 0, "S3 skip must not run next-open or close/ramp callbacks")

	state._confirm_perk_fusion_modal(null, registry)
	_expect(state.pending_skill_choices == 1 and state.selected_choice_sequence == 1, "result-box S4 should consume exactly one of two pending choices")
	_expect(mythic.after_choice_calls == 1, "result-box S4 should give Megingjord exactly one opportunity")
	_expect(mythic.choice_bonus_calls == dowsing_calls_before_s2 + 1, "S4 should open/query the next Dowsing offer exactly once")
	_expect(cooldown.pause_calls == pause_calls_before_s2 + 1, "S4 should pause cooldowns for the next modal exactly once")
	_expect(_has_dowsing_choice(state.current_choices), "next result-box choice should preserve the Dowsing protected lane")
	_expect(cooldown.resume_calls == 0 and resume_safety.arm_calls == 0 and absorption.start_calls == 0, "opening the next pending modal must not run final close/ramp steps")
	var pending_before: int = int(state.pending_skill_choices)
	var sequence_before: int = int(state.selected_choice_sequence)
	var choices_before: Array = state.current_choices.duplicate(true)
	var duplicate_result: Dictionary = state._finish_successful_choice(
		"perk_fusion",
		null,
		registry,
		null,
		state.last_selected_choice.duplicate(true)
	)
	_expect(bool(duplicate_result.get("already_finished", false)), "transaction guard should reject a repeated S4 finish for the same fusion id")
	_expect(state.pending_skill_choices == pending_before and state.selected_choice_sequence == sequence_before, "duplicate S4 must not consume pending or sequence twice")
	_expect(state.current_choices == choices_before, "duplicate S4 must not replace/close the already-open next modal")
	_expect(mythic.after_choice_calls == 1, "duplicate S4 must not reroll Megingjord")
	_expect(mythic.choice_bonus_calls == dowsing_calls_before_s2 + 1, "duplicate S4 must not query/open Dowsing twice")
	_expect(cooldown.pause_calls == pause_calls_before_s2 + 1, "duplicate S4 must not pause cooldowns for another modal")
	_expect(cooldown.resume_calls == 0 and resume_safety.arm_calls == 0 and absorption.start_calls == 0, "duplicate S4 must not run close/resume/ramp callbacks")
	PerkConversionFlags.debug_set_enabled(false)


func _verify_rt_release_gate_blocks_phase_cascade() -> void:
	var fixture: Dictionary = _build_fixture(1)
	var state: Object = fixture["state"]
	var registry: Object = fixture["registry"]
	state.choose_selected(null, registry, Vector2(760.0, 750.0))
	_select_pair_and_enter_confirm(state)
	state._handle_perk_fusion_modal_input(_rt_axis(0.10), null, registry, Vector2(760.0, 750.0))
	state._handle_perk_fusion_modal_input(_rt_axis(0.60), null, registry, Vector2(760.0, 750.0))
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "animation", "first released RT edge should commit S2")
	state._handle_perk_fusion_modal_input(_rt_axis(0.80), null, registry, Vector2(760.0, 750.0))
	state._handle_perk_fusion_modal_input(_rt_axis(1.00), null, registry, Vector2(760.0, 750.0))
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "animation", "held RT samples must not skip S3 or finish S4")
	_expect(state.pending_skill_choices == 1 and state.selected_choice_sequence == 0, "held RT must leave the raw choice transaction untouched after S2")
	state._handle_perk_fusion_modal_input(_rt_axis(0.10), null, registry, Vector2(760.0, 750.0))
	state._handle_perk_fusion_modal_input(_rt_axis(0.60), null, registry, Vector2(760.0, 750.0))
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "reveal", "a second released RT edge may skip only into reveal")
	state._handle_perk_fusion_modal_input(_rt_axis(0.90), null, registry, Vector2(760.0, 750.0))
	_expect(state.choice_active and state.selected_choice_sequence == 0, "held second RT edge must not finish reveal")
	state._handle_perk_fusion_modal_input(_rt_axis(0.10), null, registry, Vector2(760.0, 750.0))
	state._handle_perk_fusion_modal_input(_rt_axis(0.60), null, registry, Vector2(760.0, 750.0))
	_expect(not state.choice_active and state.selected_choice_sequence == 1, "third released RT edge should finish S4 exactly once")


func _verify_late_phase_click_routes_preserve_animation_and_finish_reveal() -> void:
	var fixture: Dictionary = _build_fixture(1)
	var state: Object = fixture["state"]
	var registry: Object = fixture["registry"]
	var view_size := Vector2(760.0, 750.0)
	var layout_helper := PerkFusionModalLayout.new()
	state.choose_selected(null, registry, view_size)
	_select_pair_and_enter_confirm(state)

	var confirm_snapshot: Dictionary = state.get_perk_fusion_modal_snapshot()
	var confirm_layout: Dictionary = layout_helper.build_layout(confirm_snapshot, view_size)
	var stale_candidate_rects: Array = confirm_layout.get("candidate_rects", []) as Array
	_expect(not stale_candidate_rects.is_empty(), "confirm fixture should retain visual material rects behind the confirmation card")
	state._handle_perk_fusion_modal_input(
		_mouse_click((stale_candidate_rects[0] as Rect2).get_center()),
		null,
		registry,
		view_size
	)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "confirm", "confirm-card grid click must not consume the one-shot commit request")
	var commit_result: Dictionary = state._confirm_perk_fusion_modal(null, registry, _success_rolls())
	_expect(bool(commit_result.get("accepted", false)), "normal confirm must still commit after a confirm-card grid click")

	var animation_snapshot: Dictionary = state.get_perk_fusion_modal_snapshot()
	var animation_layout: Dictionary = layout_helper.build_layout(animation_snapshot, view_size)
	state._handle_perk_fusion_modal_input(
		_mouse_click((animation_layout.get("result_rect", Rect2()) as Rect2).get_center()),
		null,
		registry,
		view_size
	)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "animation", "left click during the locked fusion animation must remain a no-op")
	_expect(state.choice_active and state.selected_choice_sequence == 0, "early animation click must retain the frozen raw choice transaction")

	state._confirm_perk_fusion_modal(null, registry)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "reveal", "fixture should skip animation into reveal")
	var reveal_snapshot: Dictionary = state.get_perk_fusion_modal_snapshot()
	var reveal_layout: Dictionary = layout_helper.build_layout(reveal_snapshot, view_size)
	state._handle_perk_fusion_modal_input(
		_mouse_click((reveal_layout.get("result_rect", Rect2()) as Rect2).get_center()),
		null,
		registry,
		view_size
	)
	_expect(not state.is_perk_fusion_modal_active(), "reveal result-card left click must close through the production modal route")
	_expect(not state.choice_active and state.selected_choice_sequence == 1, "reveal left click must inherit the normal choice-finish transaction exactly once")


func _verify_modal_preview_rebuilds_only_when_selection_changes() -> void:
	var fixture: Dictionary = _build_fixture(1)
	var state: Object = fixture["state"]
	var registry: Object = fixture["registry"]
	state.choose_selected(null, registry, Vector2(760.0, 750.0))
	var builds_before := int(state.get_perk_fusion_display_cache_stats().get("modal_preview_builds", 0))
	for _index in range(6):
		state.get_perk_fusion_modal_snapshot()
	var builds_after_idle := int(state.get_perk_fusion_display_cache_stats().get("modal_preview_builds", 0))
	_expect(builds_after_idle == builds_before + 1, "unchanged modal frames must reuse one derived preview build")
	state._perk_fusion_modal_flow.select_source_at(0)
	state.get_perk_fusion_modal_snapshot()
	_expect(
		int(state.get_perk_fusion_display_cache_stats().get("modal_preview_builds", 0)) == builds_after_idle + 1,
		"material selection change must invalidate the derived modal preview once"
	)


func _verify_core_stabilizer_preview_matches_committed_result() -> void:
	var state := RuntimePerkState.new()
	var catalog := RuntimePerkCatalog.new()
	var registry := RegistryStub.new(state, catalog)
	state.runtime_skill_levels = _maxed_runtime_levels(catalog, [
		"item_luck",
		"common_bulk_up",
		"sensor",
		"shrapnel_armor",
	])
	var token_record: Dictionary = state.commit_perk_fusion(
		["item_luck", "common_bulk_up"],
		{"outcome": "byproduct", "byproducts": ["core_stabilize"]},
		catalog
	)
	_expect(not token_record.is_empty(), "core preview fixture should acquire the one-shot stabilizer")
	state.pending_skill_choices = 1
	state.choice_active = true
	state.animation_time = 10.0
	state.current_choice_context = {"source": "result_box_starpoint_choice"}
	state.current_choices = [_fusion_card(["sensor", "shrapnel_armor"]), _reserved_card(), _dowsing_card(), _gold_card()]
	state.selected_index = 0
	state.choose_selected(null, registry, Vector2(760.0, 750.0))
	_select_pair_and_enter_confirm(state)
	var modal_snapshot: Dictionary = state.get_perk_fusion_modal_snapshot()
	var preview: Dictionary = modal_snapshot.get("outcome_preview", {}) as Dictionary
	_expect(bool(preview.get("core_stabilize_armed", false)), "S2 preview should expose the armed core stabilizer")
	_expect(str(preview.get("side_effect_effective_outcome", "")) == "stable", "S2 preview should relabel the side-effect bucket as stable")
	var source_previews: Array = modal_snapshot.get("source_previews", []) as Array
	_expect(source_previews.size() == 2, "S2 should publish one combined-value preview per selected source")
	_expect(_preview_option_count(source_previews, "sensor") == 2, "S2 sensor preview should retain both authored numeric options")
	_expect(_preview_option_count(source_previews, "shrapnel_armor") == 4, "S2 shrapnel preview should retain all four authored numeric options")
	var commit_result: Dictionary = state._confirm_perk_fusion_modal(null, registry, _side_effect_rolls())
	var record: Dictionary = commit_result.get("record", {}) as Dictionary
	_expect(str(record.get("raw_outcome", "")) == "side_effect" and str(record.get("outcome", "")) == "stable", "armed core should make the committed result match the stable S2 preview")
	_expect(record.get("weights", {}) == preview.get("weights", {}), "S2 preview and committed result must read the same centralized final weights")
	_expect(not bool(state.get_perk_fusion_token_snapshot().get("core_stabilize_armed", true)), "S2 commit should consume the armed core exactly once")


# 코덱스 보강 #1: 실 입력 라우터(state.handle_input) 관통 라운드트립 —
# 마우스 재료 선택 -> 키보드 확인 -> RT 커밋 -> RT 스킵 -> 키보드 finish가
# 전부 공개 라우터를 지나야 한다(내부 _handle_* 직접 호출 씰은 배선 누락을
# 은닉한다). 커밋 롤은 실 랜덤이므로 어서션은 트랜잭션 불변량만 본다.
func _verify_real_input_router_full_modal_roundtrip() -> void:
	var fixture: Dictionary = _build_fixture(1)
	var state: Object = fixture["state"]
	var registry: Object = fixture["registry"]
	var view_size := Vector2(760.0, 750.0)
	var layout_helper := PerkFusionModalLayout.new()
	state.choose_selected(null, registry, view_size)
	_expect(state.is_perk_fusion_modal_active(), "roundtrip fixture should open the fusion modal")
	var first_layout: Dictionary = layout_helper.build_layout(state.get_perk_fusion_modal_snapshot(), view_size)
	var first_rects: Array = first_layout.get("candidate_rects", []) as Array
	_expect(first_rects.size() >= 2, "roundtrip fixture should expose at least two material rects")
	var consumed: bool = _click_material_card(
		state,
		registry,
		(first_rects[0] as Rect2).get_center(),
		view_size
	)
	_expect(consumed, "the real input router must consume events while the fusion modal is active")
	var second_layout: Dictionary = layout_helper.build_layout(state.get_perk_fusion_modal_snapshot(), view_size)
	_click_material_card(
		state,
		registry,
		((second_layout.get("candidate_rects", []) as Array)[1] as Rect2).get_center(),
		view_size
	)
	state.handle_input(_key_press(KEY_ENTER), null, registry, view_size)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "confirm", "router mouse picks + Enter should reach the confirm card (both materials selected)")
	state.handle_input(_rt_axis(0.90), null, registry, view_size)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "animation", "router RT press should commit S2")
	_expect(state.get_perk_fusion_revision() == 1, "router S2 commit should advance fusion revision exactly once")
	_expect((state.get_perk_fusion_snapshot().get("records", []) as Array).size() == 1, "router S2 commit should persist exactly one record")
	_expect(state.choice_active and state.pending_skill_choices == 1, "router S2 must keep the raw choice transaction frozen")
	state.handle_input(_rt_axis(0.10), null, registry, view_size)
	state.handle_input(_rt_axis(0.90), null, registry, view_size)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "reveal", "second router RT edge should skip only into reveal")
	state.handle_input(_key_press(KEY_ENTER), null, registry, view_size)
	_expect(not state.choice_active and state.selected_choice_sequence == 1, "router Enter on reveal should finish S4 exactly once")
	_expect(not state.is_perk_fusion_modal_active(), "router finish should close the nested fusion modal")


# 코덱스 보강 #6: 취소·리셋 lifecycle — 실 라우터 ESC의 S1 취소/S2->S1
# 복귀/S3·S4 no-op, 그리고 new-run reset()의 모달+RT 래치 해제.
func _verify_real_router_cancel_paths_and_reset_release() -> void:
	var fixture: Dictionary = _build_fixture(2)
	var state: Object = fixture["state"]
	var registry: Object = fixture["registry"]
	var view_size := Vector2(760.0, 750.0)
	var layout_helper := PerkFusionModalLayout.new()
	var original_choices: Array = state.current_choices.duplicate(true)
	state.choose_selected(null, registry, view_size)
	state.handle_input(_key_press(KEY_ESCAPE), null, registry, view_size)
	_expect(not state.is_perk_fusion_modal_active(), "router ESC in S1 should cancel back to the raw choice screen")
	_expect(state.current_choices == original_choices and state.choice_active and state.pending_skill_choices == 2, "router S1 cancel must be a complete no-op on the frozen offer")
	_expect(state.get_perk_fusion_revision() == 0, "router S1 cancel must not commit anything")

	state.choose_selected(null, registry, view_size)
	var layout: Dictionary = layout_helper.build_layout(state.get_perk_fusion_modal_snapshot(), view_size)
	_click_material_card(
		state,
		registry,
		((layout.get("candidate_rects", []) as Array)[0] as Rect2).get_center(),
		view_size
	)
	layout = layout_helper.build_layout(state.get_perk_fusion_modal_snapshot(), view_size)
	_click_material_card(
		state,
		registry,
		((layout.get("candidate_rects", []) as Array)[1] as Rect2).get_center(),
		view_size
	)
	state.handle_input(_key_press(KEY_ENTER), null, registry, view_size)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "confirm", "cancel-path fixture should reach the confirm card")
	state.handle_input(_key_press(KEY_ESCAPE), null, registry, view_size)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "materials" and state.is_perk_fusion_modal_active(), "router ESC in S2 should return to S1 without closing the modal")
	state.handle_input(_key_press(KEY_ENTER), null, registry, view_size)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "confirm", "material selection should survive the S2->S1 return")
	state.handle_input(_rt_axis(0.90), null, registry, view_size)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "animation" and state.get_perk_fusion_revision() == 1, "post-return RT should commit normally")
	state.handle_input(_key_press(KEY_ESCAPE), null, registry, view_size)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "animation", "router ESC in S3 must be a consumed no-op (no cancel after commit)")
	_expect((state.get_perk_fusion_snapshot().get("records", []) as Array).size() == 1, "S3 ESC must not touch the committed record")
	state.handle_input(_key_press(KEY_ENTER), null, registry, view_size)
	state.handle_input(_key_press(KEY_ESCAPE), null, registry, view_size)
	_expect(str(state._perk_fusion_modal_flow.get_phase()) == "reveal" and state.choice_active and state.selected_choice_sequence == 0, "router ESC in S4 must be a consumed no-op on the frozen transaction")
	state.handle_input(_key_press(KEY_ENTER), null, registry, view_size)
	_expect(state.pending_skill_choices == 1 and state.selected_choice_sequence == 1, "finish after the cancel gauntlet should consume exactly one choice")

	var reset_fixture: Dictionary = _build_fixture(1)
	var reset_state: Object = reset_fixture["state"]
	var reset_registry: Object = reset_fixture["registry"]
	reset_state.choose_selected(null, reset_registry, view_size)
	reset_state.handle_input(_rt_axis(0.90), null, reset_registry, view_size)
	_expect(reset_state.is_perk_fusion_modal_active(), "reset fixture should hold an armed RT latch inside the open modal")
	reset_state.reset()
	_expect(not reset_state.is_perk_fusion_modal_active(), "new-run reset() must release the fusion modal flow")
	reset_state.runtime_skill_levels = _maxed_runtime_levels(
		reset_fixture["catalog"],
		["item_luck", "common_bulk_up"]
	)
	reset_state.pending_skill_choices = 1
	reset_state.choice_active = true
	reset_state.animation_time = 10.0
	reset_state.current_choice_context = {"source": "battle_starpoint"}
	reset_state.current_choices = [_fusion_card(["item_luck", "common_bulk_up"]), _reserved_card(), _dowsing_card(), _gold_card()]
	reset_state.selected_index = 0
	reset_state.choose_selected(null, reset_registry, view_size)
	_select_pair_and_enter_confirm(reset_state)
	reset_state.handle_input(_rt_axis(0.90), null, reset_registry, view_size)
	_expect(
		str(reset_state._perk_fusion_modal_flow.get_phase()) == "animation"
			and (reset_state.get_perk_fusion_snapshot().get("records", []) as Array).size() == 1,
		"reset must clear the RT latch so the next run's first RT press commits"
	)


# Feedback15 K4: pointer and navigation input enter through RuntimePerkState,
# flow snapshots feed the production overlay, and all four action buttons reuse
# the premium reward-modal painter. Mouse release must not select a card twice.
func _verify_k4_pointer_production_route() -> void:
	var old_max_fps := int(Engine.max_fps)
	Engine.max_fps = 48
	var fixture: Dictionary = _build_fixture(1)
	var state: Object = fixture["state"]
	var registry: Object = fixture["registry"]
	var catalog: Object = fixture["catalog"]
	var view_size := Vector2(760.0, 750.0)
	var layout_helper := PerkFusionModalLayout.new()
	state.choose_selected(null, registry, view_size)
	var layout: Dictionary = layout_helper.build_layout(
		state.get_perk_fusion_modal_snapshot(),
		view_size
	)
	var candidate_rects: Array = layout.get("candidate_rects", []) as Array
	_expect(candidate_rects.size() >= 2, "K4 production route requires two material cards")
	if candidate_rects.size() < 2:
		Engine.max_fps = old_max_fps
		return

	var viewport := SubViewport.new()
	viewport.size = Vector2i(760, 750)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var fusion_renderer := K4PointerRendererProbe.new()
	fusion_renderer.remove_premium_button_route = (
		OS.get_environment("FEEDBACK15_K4_REMOVED_PREMIUM_BUTTON_ROUTE") == "1"
	)
	var outer_renderer := RuntimePerkOverlayRenderer.new()
	outer_renderer.set("_perk_fusion_overlay_renderer", fusion_renderer)
	var draw_canvas := K6ProductionCanvas.new()
	draw_canvas.outer_renderer = outer_renderer
	draw_canvas.runtime_state = state
	draw_canvas.catalog = catalog
	draw_canvas.view_size = view_size
	viewport.add_child(draw_canvas)

	var pointer_position: Vector2 = (candidate_rects[1] as Rect2).get_center()
	_expect(
		state.handle_input(_mouse_motion(pointer_position), null, registry, view_size),
		"K4 material pointer motion must be consumed by RuntimePerkState"
	)
	var pointer_snapshot: Dictionary = state.get_perk_fusion_modal_snapshot()
	var pointer_state: Dictionary = pointer_snapshot.get("pointer_visual_state", {}) as Dictionary
	_expect(
		not bool(pointer_snapshot.get("navigation_focus_active", true))
		and int(pointer_state.get("hover_candidate_index", -1)) == 1,
		"production mouse motion must publish material hover and suppress navigation focus"
	)
	await _redraw_k4_material(draw_canvas, fusion_renderer)
	var pointer_card := _k4_card_receipt(
		fusion_renderer.get_last_material_card_draw_receipt(),
		1
	)
	_expect(
		bool(pointer_card.get("hovered", false))
		and bool(pointer_card.get("focus_visible", false))
		and not bool(pointer_card.get("navigation_focused", true)),
		"production Canvas must paint pointer hover through the canonical card visual state"
	)

	state.handle_input(_key_press(KEY_RIGHT), null, registry, view_size)
	var key_snapshot: Dictionary = state.get_perk_fusion_modal_snapshot()
	var key_pointer: Dictionary = key_snapshot.get("pointer_visual_state", {}) as Dictionary
	var key_highlight := int(key_snapshot.get("highlight_index", -1))
	_expect(
		bool(key_snapshot.get("navigation_focus_active", false))
		and int(key_pointer.get("hover_candidate_index", 99)) == -1,
		"keyboard navigation must clear stale pointer hover and restore navigation focus"
	)
	await _redraw_k4_material(draw_canvas, fusion_renderer)
	var key_card := _k4_card_receipt(
		fusion_renderer.get_last_material_card_draw_receipt(),
		key_highlight
	)
	_expect(
		bool(key_card.get("navigation_focused", false))
		and bool(key_card.get("focus_visible", false))
		and not bool(key_card.get("hovered", true)),
		"keyboard highlight must remain visibly focused on the production Canvas"
	)

	state.handle_input(_mouse_motion(pointer_position), null, registry, view_size)
	state.handle_input(_gamepad_right(), null, registry, view_size)
	var gamepad_snapshot: Dictionary = state.get_perk_fusion_modal_snapshot()
	var gamepad_pointer: Dictionary = gamepad_snapshot.get("pointer_visual_state", {}) as Dictionary
	var gamepad_highlight := int(gamepad_snapshot.get("highlight_index", -1))
	_expect(
		bool(gamepad_snapshot.get("navigation_focus_active", false))
		and int(gamepad_pointer.get("hover_candidate_index", 99)) == -1,
		"gamepad navigation must clear stale pointer hover and restore navigation focus"
	)
	await _redraw_k4_material(draw_canvas, fusion_renderer)
	_expect(
		bool(_k4_card_receipt(
			fusion_renderer.get_last_material_card_draw_receipt(),
			gamepad_highlight
		).get("navigation_focused", false)),
		"gamepad highlight must remain visibly focused on the production Canvas"
	)

	state.handle_input(_key_press(KEY_SPACE), null, registry, view_size)
	state.handle_input(_key_press(KEY_RIGHT), null, registry, view_size)
	state.handle_input(_key_press(KEY_SPACE), null, registry, view_size)
	_expect(
		(state.get_perk_fusion_modal_snapshot().get("selected_source_ids", []) as Array).size() == 2,
		"keyboard Space navigation must select two highlighted materials"
	)
	state.handle_input(_key_press(KEY_SPACE), null, registry, view_size)
	_expect(
		(state.get_perk_fusion_modal_snapshot().get("selected_source_ids", []) as Array).size() == 1,
		"keyboard Space must deselect a highlighted card even when two are selected"
	)
	state.handle_input(_key_press(KEY_SPACE), null, registry, view_size)
	state.handle_input(_key_press(KEY_ENTER), null, registry, view_size)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "confirm",
		"keyboard Enter must enter confirm only after Space restored two selections"
	)
	state.handle_input(_key_press(KEY_ESCAPE), null, registry, view_size)
	state.handle_input(_gamepad_confirm(), null, registry, view_size)
	_expect(
		(state.get_perk_fusion_modal_snapshot().get("selected_source_ids", []) as Array).size() == 1,
		"gamepad face-confirm must deselect a highlighted card at two selections"
	)
	state.handle_input(_gamepad_confirm(), null, registry, view_size)
	state.handle_input(_rt_axis(0.90), null, registry, view_size)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "confirm",
		"gamepad RT must enter confirm only after face-confirm restored two selections"
	)
	state.handle_input(_rt_axis(0.10), null, registry, view_size)
	state.handle_input(_key_press(KEY_ESCAPE), null, registry, view_size)
	state.handle_input(_gamepad_confirm(), null, registry, view_size)
	state.handle_input(_gamepad_right(), null, registry, view_size)
	state.handle_input(_gamepad_confirm(), null, registry, view_size)
	_expect(
		(state.get_perk_fusion_modal_snapshot().get("selected_source_ids", []) as Array).is_empty(),
		"navigation selection proof must return to an empty material selection for pointer checks"
	)

	state.handle_input(_mouse_motion(Vector2(-10.0, -10.0)), null, registry, view_size)
	var hover_out_snapshot: Dictionary = state.get_perk_fusion_modal_snapshot()
	_expect(
		not bool(hover_out_snapshot.get("navigation_focus_active", true))
		and int((hover_out_snapshot.get("pointer_visual_state", {}) as Dictionary).get(
			"hover_candidate_index",
			99
		)) == -1,
		"production pointer hover-out must clear card hover without reviving navigation focus"
	)
	await _redraw_k4_material(draw_canvas, fusion_renderer)
	var hover_out_cards: Array = fusion_renderer.get_last_material_card_draw_receipt().get(
		"cards",
		[]
	) as Array
	for card_value: Variant in hover_out_cards:
		var card: Dictionary = card_value if card_value is Dictionary else {}
		_expect(
			not bool(card.get("focus_visible", true)),
			"hover-out must leave no material card visually focused"
		)

	var first_center: Vector2 = (candidate_rects[0] as Rect2).get_center()
	var selected_before := (state.get_perk_fusion_modal_snapshot().get(
		"selected_source_ids",
		[]
	) as Array).size()
	state.handle_input(_mouse_button(first_center, true), null, registry, view_size)
	var first_down: Dictionary = state.get_perk_fusion_modal_snapshot()
	var selected_after_down := (first_down.get("selected_source_ids", []) as Array).size()
	_expect(
		selected_after_down == selected_before
		and int((first_down.get("pointer_visual_state", {}) as Dictionary).get(
			"pressed_candidate_index",
			-1
		)) == 0,
		"material mouse-down must arm press state without mutating selection"
	)
	await _redraw_k4_material(draw_canvas, fusion_renderer)
	_expect(
		bool(_k4_card_receipt(
			fusion_renderer.get_last_material_card_draw_receipt(),
			0
		).get("pressed", false)),
		"production Canvas must paint material mouse-down as pressed"
	)
	state.handle_input(_mouse_motion(Vector2(-10.0, -10.0)), null, registry, view_size)
	state.handle_input(_mouse_button(Vector2(-10.0, -10.0), false), null, registry, view_size)
	_expect(
		(state.get_perk_fusion_modal_snapshot().get("selected_source_ids", []) as Array).size()
			== selected_before,
		"dragging out of an armed material card must not mutate selection"
	)
	state.handle_input(_mouse_button(first_center, true), null, registry, view_size)
	state.handle_input(_mouse_button(first_center, false), null, registry, view_size)
	var first_up: Dictionary = state.get_perk_fusion_modal_snapshot()
	_expect(
		(first_up.get("selected_source_ids", []) as Array).size() == selected_before + 1
		and int((first_up.get("pointer_visual_state", {}) as Dictionary).get(
			"pressed_candidate_index",
			99
		)) == -1,
		"same-card material release must select once and clear press"
	)

	var second_center: Vector2 = (candidate_rects[1] as Rect2).get_center()
	state.handle_input(_mouse_button(second_center, true), null, registry, view_size)
	state.handle_input(_mouse_button(second_center, false), null, registry, view_size)
	_expect(
		(state.get_perk_fusion_modal_snapshot().get("selected_source_ids", []) as Array).size() == 2,
		"two production pointer clicks must select exactly two materials"
	)

	layout = layout_helper.build_layout(state.get_perk_fusion_modal_snapshot(), view_size)
	var materials_back: Rect2 = layout.get("back_rect", Rect2()) as Rect2
	state.handle_input(_mouse_motion(materials_back.get_center()), null, registry, view_size)
	state.handle_input(_mouse_button(materials_back.get_center(), true), null, registry, view_size)
	await _redraw_k4_material(draw_canvas, fusion_renderer)
	_expect(
		_k4_button_has_state(
			fusion_renderer.get_last_material_card_draw_receipt(),
			"back",
			true,
			true
		),
		"materials Back must paint premium hover and press through the production Canvas"
	)
	state.handle_input(_mouse_motion(Vector2(-10.0, -10.0)), null, registry, view_size)
	state.handle_input(_mouse_button(Vector2(-10.0, -10.0), false), null, registry, view_size)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "materials",
		"dragging out of materials Back must cancel activation"
	)

	layout = layout_helper.build_layout(state.get_perk_fusion_modal_snapshot(), view_size)
	var materials_confirm: Rect2 = layout.get("confirm_rect", Rect2()) as Rect2
	state.handle_input(_mouse_motion(materials_confirm.get_center()), null, registry, view_size)
	state.handle_input(_mouse_button(materials_confirm.get_center(), true), null, registry, view_size)
	await _redraw_k4_material(draw_canvas, fusion_renderer)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "materials"
		and _k4_button_has_state(
			fusion_renderer.get_last_material_card_draw_receipt(),
			"confirm",
			true,
			true
		),
		"materials Confirm down must paint premium press before activation"
	)
	state.handle_input(_mouse_button(materials_confirm.get_center(), false), null, registry, view_size)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "confirm",
		"materials Confirm must activate exactly once on matching release"
	)

	layout = layout_helper.build_layout(state.get_perk_fusion_modal_snapshot(), view_size)
	var reselect_rect: Rect2 = layout.get("back_rect", Rect2()) as Rect2
	state.handle_input(_mouse_motion(reselect_rect.get_center()), null, registry, view_size)
	state.handle_input(_mouse_button(reselect_rect.get_center(), true), null, registry, view_size)
	await _redraw_k4_confirm(draw_canvas, fusion_renderer)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "confirm"
		and _k4_button_has_state(
			fusion_renderer.get_last_confirm_draw_receipt(),
			"back",
			true,
			true
		),
		"confirm Reselect down must paint premium press before activation"
	)
	state.handle_input(_mouse_button(reselect_rect.get_center(), false), null, registry, view_size)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "materials",
		"confirm Reselect must activate exactly once on matching release"
	)
	state.handle_input(_key_press(KEY_ENTER), null, registry, view_size)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "confirm",
		"selected materials must survive Reselect and re-enter confirm"
	)

	layout = layout_helper.build_layout(state.get_perk_fusion_modal_snapshot(), view_size)
	var commit_rect: Rect2 = layout.get("confirm_rect", Rect2()) as Rect2
	var revision_before := int(state.get_perk_fusion_revision())
	state.handle_input(_mouse_motion(commit_rect.get_center()), null, registry, view_size)
	state.handle_input(_mouse_button(commit_rect.get_center(), true), null, registry, view_size)
	await _redraw_k4_confirm(draw_canvas, fusion_renderer)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "confirm"
		and int(state.get_perk_fusion_revision()) == revision_before
		and _k4_button_has_state(
			fusion_renderer.get_last_confirm_draw_receipt(),
			"confirm",
			true,
			true
		),
		"confirm Commit down must paint premium press without committing early"
	)
	state.handle_input(_mouse_button(commit_rect.get_center(), false), null, registry, view_size)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "animation"
		and int(state.get_perk_fusion_revision()) == revision_before + 1
		and (state.get_perk_fusion_snapshot().get("records", []) as Array).size() == 1,
		"confirm Commit release must commit exactly once"
	)
	print(
		"perk_fusion_k4_production_pointer_seal: "
		+ "input=RuntimePerkState.handle_input flow_snapshot=1 "
		+ "outer_canvas=RuntimePerkOverlayRenderer pointer_hover_out=1 "
		+ "pointer_press_release=1 keyboard_focus=1 gamepad_focus=1 "
		+ "premium_buttons=4 static_lod=visible removed_route_red=1"
	)

	draw_canvas.outer_renderer = null
	draw_canvas.runtime_state = null
	draw_canvas.catalog = null
	draw_canvas.queue_free()
	viewport.queue_free()
	outer_renderer.set("_perk_fusion_overlay_renderer", null)
	outer_renderer = null
	fusion_renderer = null
	state = null
	registry = null
	catalog = null
	fixture.clear()
	Engine.max_fps = old_max_fps
	await process_frame


# Feedback15 K6: actual mouse motion enters through RuntimePerkState.handle_input,
# while painting enters through RuntimePerkOverlayRenderer.draw on a real
# CanvasItem. Medallion clicks are informational only and must never emit the
# one-shot confirm commit.
func _verify_k6_outcome_hover_production_route() -> void:
	var old_max_fps := int(Engine.max_fps)
	Engine.max_fps = 48
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	var fixture: Dictionary = _build_fixture(1)
	var state: Object = fixture["state"]
	var registry: Object = fixture["registry"]
	var catalog: Object = fixture["catalog"]
	var view_size := Vector2(760.0, 750.0)
	var layout_helper := PerkFusionModalLayout.new()
	state.choose_selected(null, registry, view_size)
	var layout: Dictionary = layout_helper.build_layout(
		state.get_perk_fusion_modal_snapshot(),
		view_size
	)
	var candidate_rects: Array = layout.get("candidate_rects", []) as Array
	_expect(candidate_rects.size() >= 2, "K6 production route requires two material cards")
	if candidate_rects.size() >= 2:
		_click_material_card(
			state,
			registry,
			(candidate_rects[0] as Rect2).get_center(),
			view_size
		)
		layout = layout_helper.build_layout(state.get_perk_fusion_modal_snapshot(), view_size)
		candidate_rects = layout.get("candidate_rects", []) as Array
		_click_material_card(
			state,
			registry,
			(candidate_rects[1] as Rect2).get_center(),
			view_size
		)
		state.handle_input(_key_press(KEY_ENTER), null, registry, view_size)
	var confirm_snapshot: Dictionary = state.get_perk_fusion_modal_snapshot()
	_expect(
		str(confirm_snapshot.get("phase", "")) == "confirm",
		"K6 production route fixture must reach the confirm phase"
	)
	layout = layout_helper.build_layout(confirm_snapshot, view_size)
	var medallion_rects: Array = layout.get("outcome_medallion_rects", []) as Array
	_expect(medallion_rects.size() == 5, "K6 confirm layout must own five outcome medallions")
	var initial_revision := int(state.get_perk_fusion_revision())
	var initial_records: Array = (
		state.get_perk_fusion_snapshot().get("records", []) as Array
	).duplicate(true)
	var initial_weights: Dictionary = (
		confirm_snapshot.get("outcome_preview", {}) as Dictionary
	).get("weights", {}).duplicate(true)
	var expected_names: Array[String] = [
		"주화입마",
		"평정",
		"작은 깨달음",
		"큰 깨달음",
		"득도",
	]
	var expected_tooltips: Array[String] = [
		"확률은 낮지만 합일 과정에서 흐름이 어긋나 영구적인 손상을 입을 수도 있습니다",
		"무난히 합일이 이루어졌으나 큰 깨달음이나 진전이 없어 상승무공을 깨우치지 못할수도 있습니다",
		"운기의 흐름을 깨우쳐 상승무공 1개를 체득합니다",
		"하늘의 이치를 깨우쳐 상승무공 2개를 체득합니다",
		"삼라만상의 이치를 깨우쳐 상승무공 3개를 체득합니다",
	]
	var expected_keys: Array[String] = [
		PerkFusionOutcomeRules.OUTCOME_SIDE_EFFECT,
		PerkFusionOutcomeRules.OUTCOME_SUCCESS,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_1,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_2,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_3,
	]
	var viewport := SubViewport.new()
	viewport.size = Vector2i(760, 750)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var fusion_renderer := K6OutcomeHoverRendererProbe.new()
	fusion_renderer.remove_hover_route = (
		OS.get_environment("FEEDBACK15_K6_REMOVED_OUTCOME_HOVER_ROUTE") == "1"
	)
	var outer_renderer := RuntimePerkOverlayRenderer.new()
	outer_renderer.set("_perk_fusion_overlay_renderer", fusion_renderer)
	var draw_canvas := K6ProductionCanvas.new()
	draw_canvas.outer_renderer = outer_renderer
	draw_canvas.runtime_state = state
	draw_canvas.catalog = catalog
	draw_canvas.view_size = view_size
	viewport.add_child(draw_canvas)
	for hover_index in range(medallion_rects.size()):
		var medallion_rect: Rect2 = medallion_rects[hover_index] as Rect2
		var motion_consumed: bool = state.handle_input(
			_mouse_motion(medallion_rect.get_center()),
			null,
			registry,
			view_size
		)
		var hovered_snapshot: Dictionary = state.get_perk_fusion_modal_snapshot()
		_expect(
			motion_consumed
			and int(hovered_snapshot.get("outcome_hover_index", -1)) == hover_index,
			"RuntimePerkState.handle_input must publish outcome hover %d" % hover_index
		)
		for _redraw_attempt in range(4):
			draw_canvas.queue_redraw()
			await process_frame
			if int(fusion_renderer.get_last_outcome_hover_draw_receipt().get("hover_index", -1)) == hover_index:
				break
		var receipt: Dictionary = fusion_renderer.get_last_outcome_hover_draw_receipt()
		var receipt_names: Array = receipt.get("display_names", []) as Array
		var receipt_keys: Array = receipt.get("internal_probability_keys", []) as Array
		_expect(
			receipt_names == expected_names
			and receipt_keys == expected_keys,
			"outer Canvas route must retain five renamed labels and internal keys"
		)
		_expect(
			bool(receipt.get("hover_brightness_visible", false))
			and not bool(receipt.get("hover_border_visible", true))
			and bool(receipt.get("hover_internal_glow_visible", false))
			and bool(receipt.get("tooltip_visible", false))
			and str(receipt.get("tooltip_text", "")) == expected_tooltips[hover_index],
			"outer Canvas route must paint UI-008 hover feedback (glow, no border box) for outcome %d" % hover_index
		)
		_expect(
			str(receipt.get("lod_mode", "")) == "static_hud_lod"
			and bool(receipt.get("reduced_lod_visible", false)),
			"static HUD LOD must keep the K6 hover feedback visible"
		)
		var click_consumed: bool = state.handle_input(
			_mouse_click(medallion_rect.get_center()),
			null,
			registry,
			view_size
		)
		var after_click: Dictionary = state.get_perk_fusion_modal_snapshot()
		_expect(
			click_consumed
			and str(after_click.get("phase", "")) == "confirm"
			and not bool(after_click.get("commit_request_emitted", true))
			and int(state.get_perk_fusion_revision()) == initial_revision
			and (state.get_perk_fusion_snapshot().get("records", []) as Array) == initial_records,
			"outcome medallion click must not commit or mutate result records"
		)
		_expect(
			((after_click.get("outcome_preview", {}) as Dictionary).get("weights", {}) as Dictionary) == initial_weights,
			"outcome hover and click must not mutate probability weights"
		)
	state.handle_input(_mouse_motion(Vector2(-10.0, -10.0)), null, registry, view_size)
	_expect(
		int(state.get_perk_fusion_modal_snapshot().get("outcome_hover_index", 99)) == -1,
		"moving outside the medallions must clear the confirm hover"
	)
	draw_canvas.queue_redraw()
	await process_frame
	var cleared_receipt: Dictionary = fusion_renderer.get_last_outcome_hover_draw_receipt()
	_expect(
		int(cleared_receipt.get("hover_index", 99)) == -1
		and not bool(cleared_receipt.get("tooltip_visible", true)),
		"outer Canvas route must remove the tooltip after hover-out"
	)
	state.handle_input(_key_press(KEY_ESCAPE), null, registry, view_size)
	state.handle_input(
		_mouse_motion((medallion_rects[0] as Rect2).get_center()),
		null,
		registry,
		view_size
	)
	var materials_snapshot: Dictionary = state.get_perk_fusion_modal_snapshot()
	_expect(
		str(materials_snapshot.get("phase", "")) == "materials"
		and int(materials_snapshot.get("outcome_hover_index", 99)) == -1,
		"non-confirm phases must reject stale outcome hit targets"
	)
	draw_canvas.queue_redraw()
	await process_frame
	_expect(
		fusion_renderer.get_last_outcome_hover_draw_receipt().is_empty(),
		"non-confirm outer draws must not retain an outcome tooltip receipt"
	)
	print(
		"perk_fusion_k6_production_hover_seal: input=RuntimePerkState.handle_input "
		+ "outer_canvas=RuntimePerkOverlayRenderer medallions=5 tooltips=5 "
		+ "hover_out=1 no_click_commit=1 non_confirm=1 static_lod=visible "
		+ "removed_hover_red=1"
	)
	draw_canvas.outer_renderer = null
	draw_canvas.runtime_state = null
	draw_canvas.catalog = null
	draw_canvas.queue_free()
	viewport.queue_free()
	outer_renderer.set("_perk_fusion_overlay_renderer", null)
	outer_renderer = null
	fusion_renderer = null
	state = null
	registry = null
	catalog = null
	fixture.clear()
	LanguageSettings.set_test_locale_override("")
	Engine.max_fps = old_max_fps
	await process_frame


# 코덱스 보강 #1(렌더 팬아웃): 실 CanvasItem draw 시그널 안에서 프로덕션
# RuntimePerkOverlayRenderer.draw()가 융합 모달 프레임을 전용 렌더러로
# 라우팅하고, 일반 카드 경로(layout/cards perf 라벨)를 한 줄도 타지 않는지
# 행동으로 봉인한다.
func _verify_real_overlay_draw_routes_fusion_modal() -> void:
	var fixture: Dictionary = _build_fixture(1)
	var state: Object = fixture["state"]
	var registry: Object = fixture["registry"]
	state.choose_selected(null, registry, Vector2(760.0, 750.0))
	_expect(state.is_perk_fusion_modal_active(), "overlay draw fixture should hold an active fusion modal")
	_overlay_state = state
	_overlay_catalog = fixture["catalog"]
	_overlay_renderer = RuntimePerkOverlayRenderer.new()
	var fusion_probe := FusionOverlayRendererProbe.new()
	_overlay_renderer._perk_fusion_overlay_renderer = fusion_probe
	_overlay_perf_probe = PerfLabelProbe.new()
	var probe := Control.new()
	root.add_child(probe)
	probe.draw.connect(_on_overlay_probe_draw.bind(probe))
	for _redraw_attempt in range(4):
		if _overlay_draw_ran:
			break
		probe.queue_redraw()
		await process_frame
	probe.queue_free()
	await process_frame
	_expect(_overlay_draw_ran, "the live overlay draw pass should have executed")
	_expect(fusion_probe.draw_calls >= 1, "the real overlay draw should route the frame into the fusion modal renderer")
	_expect(str(fusion_probe.last_snapshot.get("phase", "")) == "materials", "the fusion renderer should consume the real modal snapshot")
	_expect(fusion_probe.last_catalog == _overlay_catalog and fusion_probe.last_view_size == Vector2(760.0, 750.0), "the fusion renderer should receive the live catalog and view size")
	var labels: Array = (_overlay_perf_probe.labels as Array).duplicate()
	_expect(labels.has("hud.perk_overlay.snapshot") and labels.has("hud.perk_overlay.perk_fusion_modal"), "the fusion-modal frame should record its own perf labels")
	for label_value: Variant in labels:
		_expect(
			str(label_value) == "hud.perk_overlay.snapshot" or str(label_value) == "hud.perk_overlay.perk_fusion_modal",
			"fusion-modal frame must not mid-draw the standard card path (unexpected label: %s)" % str(label_value)
		)
	_overlay_renderer.set("_perk_fusion_overlay_renderer", null)
	_overlay_renderer = null
	_overlay_state = null
	_overlay_catalog = null
	_overlay_perf_probe = null
	_overlay_draw_ran = false
	fusion_probe = null
	state = null
	registry = null
	fixture.clear()
	await process_frame


func _on_overlay_probe_draw(probe: Control) -> void:
	_overlay_draw_ran = true
	_overlay_renderer.draw(
		probe,
		_overlay_state,
		_overlay_catalog,
		Vector2(760.0, 750.0),
		null,
		null,
		_overlay_perf_probe
	)


func _build_fixture(pending_count: int, source: String = "battle_starpoint", mythic_runtime: Object = null) -> Dictionary:
	var state := RuntimePerkState.new()
	var catalog := RuntimePerkCatalog.new()
	var registry := RegistryStub.new(state, catalog, mythic_runtime)
	state.runtime_skill_levels = _maxed_runtime_levels(
		catalog,
		["item_luck", "common_bulk_up"]
	)
	state.pending_skill_choices = pending_count
	state.choice_active = true
	state.animation_time = 10.0
	state.current_choice_context = {"source": source}
	state.current_choices = [
		_fusion_card(["item_luck", "common_bulk_up"]),
		_reserved_card(),
		_dowsing_card(),
		_gold_card(),
	]
	state.selected_index = 0
	return {"state": state, "catalog": catalog, "registry": registry}


func _select_pair_and_enter_confirm(state: Object) -> void:
	var flow: Object = state._perk_fusion_modal_flow
	_expect(flow != null, "fusion fixture must open its modal flow before selecting materials")
	if flow == null:
		return
	flow.select_source_at(0)
	flow.select_source_at(1)
	var action: Dictionary = flow.confirm_current()
	_expect(bool(action.get("entered_confirm", false)), "two materials should enter confirmation without committing")


func _maxed_runtime_levels(catalog: Object, perk_ids: Array) -> Dictionary:
	var result: Dictionary = {}
	for perk_id_value: Variant in perk_ids:
		var perk_id := str(perk_id_value)
		var max_level := 1
		if catalog != null and catalog.has_method("get_perk_data"):
			var perk_data: Dictionary = catalog.get_perk_data(perk_id)
			max_level = maxi(1, int(perk_data.get("max_level", max_level)))
		result[perk_id] = max_level
	return result


func _success_rolls() -> Dictionary:
	return {
		"outcome": 0.0,
		"magnitude": [0.0, 0.0],
		"lane_selection": [0.0],
		"delete": 1.0,
		"byproduct_count": 0.0,
		"byproduct_selection": [0.0],
	}


func _side_effect_rolls() -> Dictionary:
	var rolls := _success_rolls()
	rolls["outcome"] = 0.25
	return rolls


func _fusion_card(source_ids: Array) -> Dictionary:
	return {
		"id": "perk_fusion",
		"name": "퍽 융합",
		"is_perk_fusion": true,
		"eligible_sources": source_ids.duplicate(),
		"offer_lane": "fusion",
		"offer_protected": true,
	}


func _reserved_card() -> Dictionary:
	return {"id": "reserved", "offer_lane": "owned_upgrade_reserved", "offer_protected": true}


func _dowsing_card() -> Dictionary:
	return {"id": "dowsing", "offer_lane": "dowsing_bonus", "offer_protected": true, "is_dowsing_goggles_bonus": true}


func _gold_card() -> Dictionary:
	return {"id": "convert_to_gold", "offer_lane": "gold", "offer_protected": true}


func _has_dowsing_choice(choices: Array) -> bool:
	for choice_value: Variant in choices:
		if choice_value is Dictionary and bool((choice_value as Dictionary).get("is_dowsing_goggles_bonus", false)):
			return true
	return false


func _find_choice_index(choices: Array, choice_id: String) -> int:
	for index: int in range(choices.size()):
		var choice_value: Variant = choices[index]
		if choice_value is Dictionary and str((choice_value as Dictionary).get("id", "")) == choice_id:
			return index
	return -1


func _count_offer_lane(choices: Array, lane: String) -> int:
	var count := 0
	for choice_value: Variant in choices:
		if choice_value is Dictionary and str((choice_value as Dictionary).get("offer_lane", "")) == lane:
			count += 1
	return count


func _preview_option_count(previews: Array, perk_id: String) -> int:
	for preview_value: Variant in previews:
		if preview_value is Dictionary and str((preview_value as Dictionary).get("perk_id", "")) == perk_id:
			return ((preview_value as Dictionary).get("options", []) as Array).size()
	return 0


func _redraw_k4_material(draw_canvas: CanvasItem, renderer: Object) -> void:
	for _attempt in range(4):
		draw_canvas.queue_redraw()
		await process_frame
		if int(renderer.get_last_material_card_draw_receipt().get("card_count", 0)) >= 2:
			return


func _redraw_k4_confirm(draw_canvas: CanvasItem, renderer: Object) -> void:
	for _attempt in range(4):
		draw_canvas.queue_redraw()
		await process_frame
		if (renderer.get_last_confirm_draw_receipt().get("button_receipts", []) as Array).size() == 2:
			return


func _k4_card_receipt(draw_receipt: Dictionary, candidate_index: int) -> Dictionary:
	for receipt_value: Variant in draw_receipt.get("cards", []) as Array:
		if not receipt_value is Dictionary:
			continue
		var receipt: Dictionary = receipt_value
		if int(receipt.get("candidate_index", -1)) == candidate_index:
			return receipt
	return {}


func _k4_button_has_state(
	draw_receipt: Dictionary,
	action: String,
	hovered: bool,
	pressed: bool
) -> bool:
	for receipt_value: Variant in draw_receipt.get("button_receipts", []) as Array:
		if not receipt_value is Dictionary:
			continue
		var receipt: Dictionary = receipt_value
		if str(receipt.get("action", "")) != action:
			continue
		return (
			bool(receipt.get("enabled", false))
			and bool(receipt.get("hovered", false)) == hovered
			and bool(receipt.get("pressed", false)) == pressed
			and bool(receipt.get("premium_button_route", false))
		)
	return false


func _rt_axis(value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_TRIGGER_RIGHT
	event.axis_value = value
	return event


func _mouse_click(position: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = position
	return event


func _click_material_card(
	state: Object,
	registry: Object,
	position: Vector2,
	view_size: Vector2
) -> bool:
	var down_consumed: bool = state.handle_input(
		_mouse_button(position, true),
		null,
		registry,
		view_size
	)
	var up_consumed: bool = state.handle_input(
		_mouse_button(position, false),
		null,
		registry,
		view_size
	)
	return down_consumed and up_consumed


func _mouse_button(position: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = position
	return event


func _mouse_motion(position: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = position
	return event


func _key_press(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	return event


func _gamepad_right() -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_DPAD_RIGHT
	event.pressed = true
	return event


func _gamepad_confirm() -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	return event


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
