extends SceneTree

# 보상 화면 초식 소켓 강화(선풍각 수직 슬라이스) 흐름 스모크.
# 기획: docs/chosik_socket_upgrade_design.md §3.3·§3.8·§7.
# 입구는 실제 초식구슬 hover 판정(skill_orb_tooltip_hover_state)의 자리를 쓰고, 입력은 보상 화면
# 상태의 handle_input 으로만 넣는다(UI-004: 렌더러·상태 내부를 직접 부르지 않는다).

const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerAscentFlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const TowerRewardPickState := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const SkillOrbTooltipHoverState := preload("res://scripts/hud/skill_orb_tooltip_hover_state.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")
const ChosikSocketCatalog := preload("res://scripts/characters/chosik_socket_catalog.gd")
const ChosikSocketLocalization := preload("res://scripts/characters/chosik_socket_localization.gd")
const ChosikSocketModel := preload("res://scripts/tower_ascent/tower_reward_pick_chosik_socket_model.gd")
const PerkFusionByproductCatalog := preload("res://scripts/characters/perk_fusion_byproduct_catalog.gd")
const ChosikSocketIconColorize := preload("res://scripts/characters/chosik_socket_icon_colorize.gd")
const ChosikSocketForgeLayout := preload("res://scripts/hud/chosik_socket_forge_layout.gd")
const ChosikSocketForgeRenderer := preload("res://scripts/hud/chosik_socket_forge_renderer.gd")
const ChosikSocketBranchPickRenderer := preload("res://scripts/hud/chosik_socket_branch_pick_renderer.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")

const BOSS_SLOT_ID := "floor_01_dalji"
const RESOLUTION_ID := "reward-pick-chosik-socket"
const SKILL := "shadow_step"

var _failures: Array[String] = []


class OwnerNode:
	extends Node2D

	var values: Dictionary = {
		"selected_character_type": "viper",
		"current_stage": 1,
		"stage1_boss_variant": "dalji",
		"stage_boss_variant": "",
		"starting_dash_tokens": 1,
		"special_gauge": 0.0,
	}

	func _get(property: StringName) -> Variant:
		return values.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		if not values.has(str(property)):
			return false
		values[str(property)] = value
		return true


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class FixedOfferBuilder:
	extends RefCounted

	var offer: Dictionary = {}

	func build_offer(
		_context: Dictionary,
		_owner: Object,
		_registry: Object,
		_roll_overrides: Dictionary = {},
		_reroll_counter: int = 0
	) -> Dictionary:
		return offer.duplicate(true)


class FakeFlowOwner:
	extends RefCounted

	var context: Dictionary = {
		"node_resolution_id": RESOLUTION_ID,
		"boss_slot_id": BOSS_SLOT_ID,
	}
	var balances: Dictionary = {"muhon": 30, "gold": 0, "chance_gems": 3}
	var discount := 0
	var chosik_calls: Array[Dictionary] = []
	var committed_ids: Dictionary = {}
	var reject_next_chosik_after_effect := false

	func get_reward_pick_context() -> Dictionary:
		return context.duplicate(true)

	func get_run_state_snapshot() -> Dictionary:
		return balances.duplicate(true)

	func _get_effective_muhon_cost(base_cost: int) -> int:
		return maxi(0, base_cost - discount)

	func apply_reward_pick_chosik_socket(
		skill_id: String,
		target_tier: int,
		branch: String,
		cost: int,
		effect_callback: Callable,
		rollback_callback: Callable = Callable()
	) -> Dictionary:
		var effective := _get_effective_muhon_cost(cost)
		chosik_calls.append({
			"skill_id": skill_id,
			"target_tier": target_tier,
			"branch": branch,
			"cost": cost,
			"effective_cost": effective,
		})
		var resolution_id := "%s:chosik:%s:%d" % [RESOLUTION_ID, skill_id, target_tier]
		if committed_ids.has(resolution_id):
			return {"accepted": true, "applied": false, "reason": "already_committed"}
		if int(balances.get("muhon", 0)) < effective:
			return {"accepted": false, "applied": false, "reason": "insufficient_muhon"}
		if not effect_callback.is_valid() or not bool(effect_callback.call()):
			return {"accepted": false, "applied": false, "reason": "effect_rejected"}
		if reject_next_chosik_after_effect:
			reject_next_chosik_after_effect = false
			if rollback_callback.is_valid():
				rollback_callback.call()
			return {"accepted": false, "applied": false, "reason": "injected_debit_rejection"}
		balances["muhon"] = int(balances.get("muhon", 0)) - effective
		committed_ids[resolution_id] = true
		return {"accepted": true, "applied": true, "reason": "committed", "node_resolution_id": resolution_id}

	func finalize_reward_pick(_vision_boss_slot_id: String = "") -> Dictionary:
		return {"accepted": true, "applied": true, "reason": "committed"}

	func mark_reward_pick_vision_burned(_boss_slot_id: String) -> Dictionary:
		return {"accepted": true}


class Fixture:
	extends RefCounted

	var owner: OwnerNode
	var registry: FakeRegistry
	var runtime: Object
	var flow: FakeFlowOwner
	var renderer: Object
	var hover_state: Object
	var state: Object
	var view_size := Vector2.ZERO


class OrbLayerHarness:
	extends Node2D

	var state: Object = null
	var cluster: Dictionary = {"scale_factor": 1.0}
	var draw_count := 0

	func _draw() -> void:
		if state == null:
			return
		state.draw_chosik_orb_layer(self, "under")
		state.draw_chosik_orb_layer(self, "over", cluster)
		draw_count += 1


# 실제 보상 화면 그리기 경로(state.draw → 보상 화면 렌더러 → 강화 모달 → 구슬 채우기 화면).
class ModalHarness:
	extends Node2D

	var state: Object = null
	var view_size := Vector2.ZERO
	var draw_count := 0

	func _draw() -> void:
		if state == null:
			return
		state.draw(self, view_size)
		draw_count += 1


func _init() -> void:
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	call_deferred("_run")


func _run() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var conversion_was_enabled := PerkConversionFlags.is_enabled()
	PerkConversionFlags.debug_set_enabled(true)
	_verify_icon_colorize_tint_contract()
	_verify_completion_offer_pool_rules()
	_verify_orb_entry_hover_press_and_branch_pick()
	_verify_compare_to_completion_choice()
	_verify_rollback_and_insufficient_balance()
	_verify_non_viper_loadout_hides_entry()
	_verify_production_economy_chosik_transaction()
	await _verify_orb_layer_draw_receipts()
	await _verify_orb_tooltip_rows_follow_socket_state()
	await _verify_forge_draw_receipt_geometry()
	await _verify_branch_pick_draw_receipt()
	PerkConversionFlags.debug_set_enabled(conversion_was_enabled)
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_reward_pick_chosik_socket_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


# 5단 완성 보상 후보: 보유 제외·합일 전용 제외·모자라면 옵션으로 채움·같은 씨앗이면 같은 세 장.
func _verify_icon_colorize_tint_contract() -> void:
	_expect(ChosikSocketCatalog.get_icon_tint(ChosikSocketCatalog.BRANCH_YEOMAM, 1) == Color.WHITE, "tier 1 must keep the original icon")
	_expect(ChosikSocketCatalog.get_icon_tint("", 4) == Color.WHITE, "a missing branch must keep the original icon")
	var red := ChosikSocketCatalog.get_icon_tint(ChosikSocketCatalog.BRANCH_YEOMAM, 3)
	var dark := ChosikSocketCatalog.get_icon_tint(ChosikSocketCatalog.BRANCH_SEOMYEONG, 5)
	_expect(
		is_equal_approx(red.a, ChosikSocketCatalog.get_tint_strength(3))
		and red.r > 1.0 and red.r > red.g * 2.0 and red.g > red.b
		and is_equal_approx(dark.a, ChosikSocketCatalog.get_tint_strength(5))
		and dark.r < 0.6 and dark.g < 0.6 and dark.b < 0.8,
		"yeomam must colorize toward bright red and seomyeong toward dark, with tier strength in alpha"
	)
	var strengths: Array[float] = []
	for tier in range(2, 6):
		strengths.append(ChosikSocketCatalog.get_icon_tint(ChosikSocketCatalog.BRANCH_YEOMAM, tier).a)
	_expect(
		strengths[0] < strengths[1] and strengths[1] < strengths[2] and strengths[2] < strengths[3],
		"each tier must colorize one step further"
	)
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.2, 0.4, 0.9, 1.0))
	var texture := ImageTexture.create_from_image(image)
	ChosikSocketIconColorize.clear_for_tests()
	_expect(ChosikSocketIconColorize.peek_luminance(texture) == null, "the luminance copy must not exist before prewarm")
	var baked := ChosikSocketIconColorize.prewarm_texture(texture)
	var luminance := ChosikSocketIconColorize.peek_luminance(texture)
	_expect(
		baked and luminance != null and luminance.get_size() == texture.get_size(),
		"prewarm must bake one luminance copy for the exact texture instance"
	)
	_expect(
		ChosikSocketIconColorize.peek_luminance(ImageTexture.create_from_image(image)) == null,
		"another texture instance must not borrow the baked copy"
	)
	# 큰 그림(종파 선택 그림·구슬 채우기 원판)용 사본(사용자 2026-10-06 "해상도 올리는걸로"): 256 보다 큰 원본은 같은 해독에서
	# HUD 사본(256)과 따로 원본 해상도 사본을 굽고, 둘 다 선형 필터로 감싼다. 작은 원본은 HUD 사본을 같이 쓴다.
	var big := Image.create(600, 300, false, Image.FORMAT_RGBA8)
	big.fill(Color(0.8, 0.3, 0.2, 1.0))
	var big_texture := ImageTexture.create_from_image(big)
	ChosikSocketIconColorize.prewarm_texture(big_texture)
	var big_hd := ChosikSocketIconColorize.peek_hd(big_texture)
	var small_hd := ChosikSocketIconColorize.peek_hd(texture)
	_expect(
		ChosikSocketIconColorize.peek_luminance(big_texture) != null
		and ChosikSocketIconColorize.peek_luminance(big_texture).get_size() == Vector2(256.0, 128.0)
		and not big_hd.is_empty()
		and (big_hd.get("luminance_hd") as Texture2D).get_size() == Vector2(600.0, 300.0)
		and (big_hd.get("art_linear") as CanvasTexture).texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		and (big_hd.get("luminance_hd") as CanvasTexture).texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		and not small_hd.is_empty()
		and (small_hd.get("luminance_hd") as Texture2D).get_size() == texture.get_size(),
		"a large icon must bake a 256 HUD copy plus a full-resolution linear-filtered copy for the big views"
	)
	# 헤드리스 렌더러는 get_image 가 텍스처의 이미지를 복사 없이 돌려준다. 프리웜이 그 이미지를 줄이거나 바꾸면 안 된다.
	var after_image := big_texture.get_image()
	_expect(
		after_image != null
		and after_image.get_size() == Vector2i(600, 300)
		and after_image.get_format() == Image.FORMAT_RGBA8,
		"baking the copies must not shrink or convert the texture's own image (got %s)" % (str(after_image.get_size()) if after_image != null else "null")
	)
	ChosikSocketIconColorize.clear_for_tests()


func _verify_completion_offer_pool_rules() -> void:
	var first := ChosikSocketModel.roll_completion_offer([], true, "seed-a:shadow_step")
	var again := ChosikSocketModel.roll_completion_offer([], true, "seed-a:shadow_step")
	_expect(first == again, "the completion offer must be deterministic for one seed key")
	_expect(
		first.size() == ChosikSocketCatalog.COMPLETION_CARD_COUNT
		and _count_kind(first, ChosikSocketCatalog.COMPLETION_KIND_BYPRODUCT) == 2
		and _count_kind(first, ChosikSocketCatalog.COMPLETION_KIND_OPTION) == 1,
		"a full pool must offer two ascended arts and one form option"
	)
	var excluded_seen := false
	var meridian_seen_without_conversion := false
	var duplicate_seen := false
	for seed_index in range(200):
		var offer := ChosikSocketModel.roll_completion_offer([], true, "seed-%d" % seed_index)
		var ids: Array[String] = []
		for card: Dictionary in offer:
			var reward_id := str(card.get("id", ""))
			if reward_id in ChosikSocketModel.COMPLETION_EXCLUDED_BYPRODUCT_IDS:
				excluded_seen = true
			if reward_id in ids:
				duplicate_seen = true
			ids.append(reward_id)
		var no_conversion := ChosikSocketModel.roll_completion_offer([], false, "seed-%d" % seed_index)
		for card: Dictionary in no_conversion:
			if str(card.get("id", "")) == "meridian_expand":
				meridian_seen_without_conversion = true
	_expect(not excluded_seen, "fusion-bound ascended arts (core_stabilize, limit_break) must never be offered")
	_expect(not duplicate_seen, "one completion offer must not repeat a reward")
	_expect(not meridian_seen_without_conversion, "meridian_expand must follow the perk-conversion pool gate")
	var all_but_reverb: Array = []
	for byproduct_id: String in PerkFusionByproductCatalog.GENERAL_IDS + PerkFusionByproductCatalog.RARE_IDS:
		if byproduct_id != "reverb":
			all_but_reverb.append(byproduct_id)
	var short := ChosikSocketModel.roll_completion_offer(all_but_reverb, true, "seed-short")
	_expect(
		short.size() == 3
		and _count_kind(short, ChosikSocketCatalog.COMPLETION_KIND_BYPRODUCT) == 1
		and str(short[0].get("id", "")) == "reverb"
		and _count_kind(short, ChosikSocketCatalog.COMPLETION_KIND_OPTION) == 2,
		"a short ascended-art pool must be filled with form options"
	)
	var all_owned: Array = PerkFusionByproductCatalog.GENERAL_IDS + PerkFusionByproductCatalog.RARE_IDS
	var options_only := ChosikSocketModel.roll_completion_offer(all_owned, true, "seed-empty")
	_expect(
		options_only.size() == 3 and _count_kind(options_only, ChosikSocketCatalog.COMPLETION_KIND_OPTION) == 3,
		"an exhausted ascended-art pool must still offer three form options"
	)


# 입구 → hover·누름 → 종파 선택 → 2단 구매 → 강화 연출 → 비교 단계.
func _verify_orb_entry_hover_press_and_branch_pick() -> void:
	var fx := _build_fixture("viper")
	var state := fx.state
	_expect(bool(state.is_chosik_entry_visible()), "a viper reward board must expose the chosik orb entry")
	var slot := _find_orb_slot(fx, SKILL)
	_expect(not slot.is_empty(), "the production hover geometry must report the equipped shadow_step orb")
	if slot.is_empty():
		_teardown(fx)
		return
	var center: Vector2 = slot.get("center", Vector2.ZERO)
	var radius := float(slot.get("radius", 0.0))
	var overlay: Dictionary = state.build_chosik_orb_overlay_model()
	var orb := _overlay_orb(overlay, SKILL)
	_expect(
		not orb.is_empty()
		and (orb.get("center", Vector2.ZERO) as Vector2).is_equal_approx(center)
		and is_equal_approx(float(orb.get("radius", 0.0)), radius)
		and int(orb.get("cost", -1)) == 4
		and bool(orb.get("actionable", false))
		and bool(orb.get("affordable", false))
		and str(orb.get("tooltip_body", "")) == ChosikSocketLocalization.text("entry_cta"),
		"the overlay orb must sit on the hover slot (GRT-022) and show the tier-2 cost of four"
	)
	_expect(
		(overlay.get("cluster_bounds", Rect2()) as Rect2).has_area()
		and (overlay.get("cluster_bounds", Rect2()) as Rect2).encloses(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)),
		"the entry label anchor must enclose the whole orb cluster"
	)
	_move(fx, center)
	_expect(bool(_overlay_orb(state.build_chosik_orb_overlay_model(), SKILL).get("hovered", false)), "hovering the orb must light its hover state")
	_move(fx, center + Vector2(radius * 6.0, 0.0))
	_expect(not bool(_overlay_orb(state.build_chosik_orb_overlay_model(), SKILL).get("hovered", true)), "moving off the orb must clear its hover state")
	_press(fx, center, true)
	_expect(
		bool(_overlay_orb(state.build_chosik_orb_overlay_model(), SKILL).get("pressed", false))
		and str(state.get("_mode")) == "board",
		"pressing the orb must show a press state without opening yet"
	)
	_press(fx, center + Vector2(radius * 6.0, 0.0), false)
	_expect(str(state.get("_mode")) == "board", "releasing away from the pressed orb must cancel the entry")
	_tap(fx, center)
	var modal := _inline_modal(fx)
	var chosik := modal.get("chosik_socket", {}) as Dictionary
	_expect(
		str(modal.get("kind", "")) == "chosik_socket"
		and str(chosik.get("phase", "")) == "branch_pick"
		and (modal.get("cards", []) as Array).size() == 2
		and not bool(modal.get("confirm_enabled", true))
		and bool(modal.get("show_all_levels", false))
		and not ((modal.get("layout", {}) as Dictionary).get("arrow_rect", Rect2()) as Rect2).has_area()
		and not str(chosik.get("notice", "")).is_empty(),
		"tapping the orb must open the branch pick: two cards, no arrow, confirm locked until a pick"
	)
	var cards: Array = modal.get("cards", []) as Array
	if cards.size() == 2:
		var left := cards[0] as Dictionary
		var right := cards[1] as Dictionary
		var left_choice := left.get("choice", {}) as Dictionary
		var left_panel := left.get("branch_pick", {}) as Dictionary
		var right_panel := right.get("branch_pick", {}) as Dictionary
		_expect(
			str(left.get("chosik_branch", "")) == ChosikSocketCatalog.BRANCH_SEOMYEONG
			and str(right.get("chosik_branch", "")) == ChosikSocketCatalog.BRANCH_YEOMAM
			and str(chosik.get("view", "")) == "branch"
			and str(left_panel.get("name", "")) == ChosikSocketLocalization.branch_name(ChosikSocketCatalog.BRANCH_SEOMYEONG)
			and str(left_panel.get("identity", "")) == ChosikSocketLocalization.branch_identity(ChosikSocketCatalog.BRANCH_SEOMYEONG)
			and (left_panel.get("rows", []) as Array) == ChosikSocketModel.build_branch_summary_rows(ChosikSocketCatalog.BRANCH_SEOMYEONG)
			and str(right_panel.get("name", "")) == ChosikSocketLocalization.branch_name(ChosikSocketCatalog.BRANCH_YEOMAM)
			and (left_panel.get("tint", Color.WHITE) as Color) == ChosikSocketCatalog.get_icon_tint(ChosikSocketCatalog.BRANCH_SEOMYEONG, ChosikSocketCatalog.MAX_TIER)
			and (right_panel.get("accent", Color.WHITE) as Color) == ChosikSocketCatalog.get_socket_glow_color(ChosikSocketCatalog.BRANCH_YEOMAM)
			and (left_panel.get("art_region", Rect2()) as Rect2).has_area(),
			"branch cards must carry the big-art panel (name, identity, summary rows, tier-5 tint, branch colour, art crop)"
		)
		# 사용자 2026-10-06 "그림안에 박힌 구슬 4개는 없애줘": 종파 카드에는 소켓 구슬이 없다.
		_expect(
			not left_choice.has("chosik_sockets")
			and not (right.get("choice", {}) as Dictionary).has("chosik_sockets"),
			"branch cards must not carry socket orbs any more"
		)
	fx.flow.discount = 1
	_expect(int(_inline_modal(fx).get("cost", -1)) == 3, "the chosik cost must follow the shared Muhon discount route")
	fx.flow.discount = 0
	_press_key(fx, KEY_ENTER)
	_expect(fx.flow.chosik_calls.is_empty(), "confirming without a school must not reach the transaction")
	var layout := _inline_modal(fx).get("layout", {}) as Dictionary
	var rects: Array = layout.get("card_rects", []) as Array
	if rects.size() == 2:
		# hover 는 0.16초에 걸쳐 오른다(그림이 부드럽게 커짐). 반쯤 지난 값 → 다 오른 값 → 떼면 내려감.
		_move(fx, (rects[1] as Rect2).get_center())
		fx.state.update(TowerRewardPickState.CHOSIK_CARD_HOVER_EASE_SEC * 0.5)
		var half_cards: Array = _inline_modal(fx).get("cards", []) as Array
		var half_blend := float((half_cards[1] as Dictionary).get("hover_blend", 0.0))
		fx.state.update(0.2)
		var hover_cards: Array = _inline_modal(fx).get("cards", []) as Array
		_expect(
			half_blend > 0.3 and half_blend < 0.7
			and is_equal_approx(float((hover_cards[1] as Dictionary).get("hover_blend", 0.0)), 1.0)
			and is_equal_approx(float((hover_cards[0] as Dictionary).get("hover_blend", 1.0)), 0.0)
			and not bool((hover_cards[1] as Dictionary).get("selected", true)),
			"hovering a school card must ease only that card up (half %.2f) without selecting it" % half_blend
		)
		_move(fx, Vector2.ZERO)
		fx.state.update(0.2)
		_expect(
			is_zero_approx(float(((_inline_modal(fx).get("cards", []) as Array)[1] as Dictionary).get("hover_blend", 1.0))),
			"moving off a school card must ease it back down"
		)
		_tap(fx, (rects[0] as Rect2).get_center())
	modal = _inline_modal(fx)
	_expect(
		int((modal.get("chosik_socket", {}) as Dictionary).get("selected_index", -1)) == 0
		and bool(((modal.get("cards", []) as Array)[0] as Dictionary).get("selected", false))
		and bool(modal.get("confirm_enabled", false)),
		"tapping a school card must select it and unlock the confirm button"
	)
	_tap(fx, ((modal.get("layout", {}) as Dictionary).get("confirm_button_rect", Rect2()) as Rect2).get_center())
	var chosik_state: Object = fx.runtime.get_chosik_socket_state()
	_expect(
		fx.flow.chosik_calls.size() == 1
		and str(fx.flow.chosik_calls[0].get("skill_id", "")) == SKILL
		and int(fx.flow.chosik_calls[0].get("target_tier", 0)) == 2
		and str(fx.flow.chosik_calls[0].get("branch", "")) == ChosikSocketCatalog.BRANCH_SEOMYEONG
		and int(fx.flow.chosik_calls[0].get("cost", 0)) == 4
		and int(fx.flow.balances.get("muhon", -1)) == 26
		and int(chosik_state.get_tier(SKILL)) == 2
		and str(chosik_state.get_branch(SKILL)) == ChosikSocketCatalog.BRANCH_SEOMYEONG,
		"confirming the school must pay four Muhon through the transaction and lock the branch at tier 2"
	)
	# 무공 강화의 카드 연소가 아니라 첫 구슬이 차오르는 연출이 시작된다(사용자 2026-10-05).
	modal = _inline_modal(fx)
	var forge := _forge(modal)
	var fill := forge.get("fill", {}) as Dictionary
	_expect(
		not bool((modal.get("upgrade_success", {}) as Dictionary).get("active", false))
		and str((modal.get("chosik_socket", {}) as Dictionary).get("view", "")) == "forge"
		and bool(fill.get("active", false))
		and int(fill.get("bead_index", -1)) == 0
		and int(fill.get("from_tier", 0)) == 1
		and int(fill.get("target_tier", 0)) == 2
		and int(forge.get("filled", -1)) == 0
		and is_zero_approx(float(forge.get("tint_from", -1.0)))
		and float(forge.get("tint_to", 0.0)) > 0.0
		and not bool(modal.get("confirm_enabled", true)),
		"confirming the school must start filling the first orb (not the Mugong card burn) with confirm locked"
	)
	fx.state.update(0.6)
	_tap(fx, ((modal.get("layout", {}) as Dictionary).get("confirm_button_rect", Rect2()) as Rect2).get_center())
	_expect(
		fx.flow.chosik_calls.size() == 1
		and bool((_forge(_inline_modal(fx)).get("fill", {}) as Dictionary).get("active", false)),
		"a click during the fill must neither buy another orb nor cut the fill"
	)
	fx.state.update(1.2)
	modal = _inline_modal(fx)
	forge = _forge(modal)
	_expect(
		(forge.get("fill", {}) as Dictionary).is_empty()
		and int(forge.get("filled", -1)) == 1
		and int(forge.get("next_index", -1)) == 1
		and str(forge.get("header", "")) == ChosikSocketLocalization.text("branch_tier_label", {
			"branch": ChosikSocketLocalization.branch_name(ChosikSocketCatalog.BRANCH_SEOMYEONG),
			"tier": 2,
		})
		and str(forge.get("preview_title", "")) == ChosikSocketLocalization.text("forge_next", {"tier": 3})
		and _deltas_of(forge.get("preview_rows", [])) == ["(▲13%)", "(▲20%)", "(▲11%)"]
		and (forge.get("uvs", []) as Array).size() == ChosikSocketCatalog.SOCKET_COUNT
		and int(modal.get("cost", -1)) == 5
		and bool(modal.get("confirm_enabled", false))
		and str(modal.get("confirm_text", "")) == ChosikSocketLocalization.text("forge_confirm")
		and str((modal.get("chosik_socket", {}) as Dictionary).get("notice", "")) == ChosikSocketLocalization.text("forge_hint")
		and (modal.get("cards", []) as Array).size() == 1,
		"after the first orb the forge must show one lit orb, the next orb (tier 3 gains) and a cost of five, with no compare cards"
	)
	var forge_layout := ChosikSocketForgeLayout.build(
		(modal.get("layout", {}) as Dictionary).get("card_band_rect", Rect2()),
		forge.get("uvs", [])
	)
	var bead_centers: Array = forge_layout.get("bead_centers", [])
	if bead_centers.size() == ChosikSocketCatalog.SOCKET_COUNT:
		_move(fx, bead_centers[3])
		forge = _forge(_inline_modal(fx))
		var preview_texts: Array = []
		for row_value: Variant in forge.get("preview_rows", []) as Array:
			preview_texts.append(str((row_value as Dictionary).get("text", "")))
		_expect(
			int(forge.get("hover_bead", -1)) == 3
			and str(forge.get("preview_title", "")) == ChosikSocketLocalization.text("forge_bead", {"index": 4, "tier": 5})
			and ChosikSocketLocalization.text("completion_hint") in preview_texts,
			"hovering the last empty orb must preview tier 5 and its completion reward"
		)
		_tap(fx, bead_centers[3])
		_expect(fx.flow.chosik_calls.size() == 1, "tapping an orb that is not next must not buy")
		_tap(fx, bead_centers[1])
		forge = _forge(_inline_modal(fx))
		_expect(
			fx.flow.chosik_calls.size() == 2
			and int(fx.flow.chosik_calls[1].get("target_tier", 0)) == 3
			and int(chosik_state.get_tier(SKILL)) == 3
			and int((forge.get("fill", {}) as Dictionary).get("bead_index", -1)) == 1,
			"tapping the next empty orb must buy it and fill the second orb"
		)
		_press_key(fx, KEY_SPACE)
		_expect(
			(_forge(_inline_modal(fx)).get("fill", {}) as Dictionary).is_empty()
			and int(_forge(_inline_modal(fx)).get("filled", -1)) == 2,
			"a key must skip the fill straight to the lit orb"
		)
		_move(fx, Vector2.ZERO)
		_press_key(fx, KEY_RIGHT)
		_expect(int(_forge(_inline_modal(fx)).get("hover_bead", -1)) == 0, "the arrow keys must point at orbs one by one")
	else:
		_expect(false, "the forge must lay out four orbs (got %d)" % bead_centers.size())
	_press_key(fx, KEY_ESCAPE)
	_expect(str(fx.state.get("_mode")) == "board", "escape must close the chosik modal back to the board")
	_teardown(fx)


# 3·4·5단(5·6·7) → 완성 보상 세 장 → 고르기 → 5단 완성 보기.
func _verify_compare_to_completion_choice() -> void:
	var fx := _build_fixture("viper")
	var chosik_state: Object = fx.runtime.get_chosik_socket_state()
	chosik_state.advance(SKILL, ChosikSocketCatalog.BRANCH_YEOMAM)
	var slot := _find_orb_slot(fx, SKILL)
	if slot.is_empty():
		_expect(false, "completion fixture must find the shadow_step orb")
		_teardown(fx)
		return
	_tap(fx, slot.get("center", Vector2.ZERO))
	_expect(
		_deltas_of(_forge(_inline_modal(fx)).get("preview_rows", [])) == [
			ChosikSocketLocalization.text("delta_pp", {"value": 3}),
			"(▲13%)",
		],
		"the next-orb stagger gain must keep its percentage-point unit (%p)"
	)
	for target_tier in [3, 4, 5]:
		_press_key(fx, KEY_ENTER)
		if target_tier == 5:
			var final_modal := _inline_modal(fx)
			var final_fill := _forge(final_modal).get("fill", {}) as Dictionary
			_expect(
				str((final_modal.get("chosik_socket", {}) as Dictionary).get("view", "")) == "forge"
				and str((final_modal.get("chosik_socket", {}) as Dictionary).get("phase", "")) == "completion"
				and bool(final_fill.get("final", false))
				and int(final_fill.get("bead_index", -1)) == 3,
				"filling the fourth orb must stay on the forge until the fill ends, then open the completion choice"
			)
		_press_key(fx, KEY_SPACE)
		_expect(int(chosik_state.get_tier(SKILL)) == target_tier, "ENTER must buy tier %d" % target_tier)
	var paid: Array[int] = []
	for call: Dictionary in fx.flow.chosik_calls:
		paid.append(int(call.get("cost", 0)))
	_expect(
		paid == [5, 6, 7] and int(fx.flow.balances.get("muhon", -1)) == 12,
		"tiers 3, 4, 5 must cost 5, 6, 7 Muhon"
	)
	var modal := _inline_modal(fx)
	var chosik := modal.get("chosik_socket", {}) as Dictionary
	var offer: Array = chosik_state.get_completion_offer(SKILL)
	var owned: Array = fx.runtime.get_perk_fusion_owned_byproduct_ids()
	var expected_offer := ChosikSocketModel.roll_completion_offer(owned, PerkConversionFlags.is_enabled(), "%s:%s" % [RESOLUTION_ID, SKILL])
	_expect(
		str(chosik.get("phase", "")) == "completion"
		and (modal.get("cards", []) as Array).size() == 3
		and offer == expected_offer
		and not bool(modal.get("confirm_enabled", true)),
		"reaching tier 5 must persist the seeded three-card completion offer and lock confirm until a pick"
	)
	_expect(
		not bool(fx.state.call("_has_no_affordable_unspent_card")),
		"a pending completion choice must keep the reward board from auto-finishing"
	)
	var byproduct_index := -1
	for index in range(offer.size()):
		if str((offer[index] as Dictionary).get("kind", "")) == ChosikSocketCatalog.COMPLETION_KIND_BYPRODUCT:
			byproduct_index = index
			break
	_expect(byproduct_index >= 0, "the full-pool offer must contain an ascended art")
	var completion_cards: Array = modal.get("cards", []) as Array
	var completion_rects: Array = (modal.get("layout", {}) as Dictionary).get("card_rects", []) as Array
	var upgrades: Object = fx.renderer.get("_reward_upgrades")
	var heads_match := completion_rects.size() == completion_cards.size()
	var continuations := 0
	for card_index in range(mini(completion_cards.size(), completion_rects.size())):
		var content: Dictionary = upgrades.build_tower_reward_upgrade_card_content_layout(
			completion_cards[card_index],
			completion_rects[card_index]
		)
		var heads := 0
		for row_value: Variant in content.get("rows", []) as Array:
			if bool((row_value as Dictionary).get("continuation", false)):
				continuations += 1
			else:
				heads += 1
		var source_rows: Array = upgrades.call("_tower_reward_upgrade_card_source_rows", completion_cards[card_index])
		heads_match = heads_match and heads == source_rows.size()
	_expect(
		heads_match and continuations >= 1,
		"wrapped completion descriptions must keep one bullet per item and indent continuation lines"
	)
	for _step in range(byproduct_index + 1):
		_press_key(fx, KEY_RIGHT)
	_expect(
		int((_inline_modal(fx).get("chosik_socket", {}) as Dictionary).get("selected_index", -1)) == byproduct_index,
		"arrow keys must move the completion selection"
	)
	_press_key(fx, KEY_ENTER)
	var chosen_id := str((offer[byproduct_index] as Dictionary).get("id", "")) if byproduct_index >= 0 else ""
	modal = _inline_modal(fx)
	_expect(
		not chosen_id.is_empty() and str(chosik_state.get_completion(SKILL).get("id", "")) == chosen_id,
		"choosing an ascended art must attach it to the form record"
	)
	_expect(
		chosen_id in fx.runtime.get_perk_fusion_owned_byproduct_ids(),
		"a chosen completion ascended art must feed the shared owned-byproduct gate (got %s)" % [
			str(fx.runtime.get_perk_fusion_owned_byproduct_ids())
		]
	)
	_expect(
		str((modal.get("chosik_socket", {}) as Dictionary).get("phase", "")) == "maxed"
		and not bool(modal.get("confirm_enabled", true))
		and str(modal.get("max_rank_text", "")) == ChosikSocketLocalization.text("max_tier"),
		"after the choice the modal must become the read-only tier-5 view"
	)
	var maxed_forge := _forge(modal)
	_expect(
		str((modal.get("chosik_socket", {}) as Dictionary).get("view", "")) == "forge"
		and int(maxed_forge.get("filled", -1)) == ChosikSocketCatalog.SOCKET_COUNT
		and int(maxed_forge.get("next_index", 0)) == -1
		and str(maxed_forge.get("preview_title", "?")).is_empty()
		and not str(maxed_forge.get("completion_text", "")).is_empty(),
		"the tier-5 view must show four lit orbs, no next orb and the chosen completion reward"
	)
	var maxed_texts: Array = []
	for row_value: Variant in ((modal.get("cards", []) as Array)[0] as Dictionary).get("stat_rows", []) as Array:
		maxed_texts.append(str((row_value as Dictionary).get("text", "")))
	_expect(
		not (ChosikSocketLocalization.text("completion_hint") in maxed_texts)
		and maxed_texts.size() == 3,
		"a completed form must drop the pending completion hint and list its reward instead"
	)
	_press_key(fx, KEY_ESCAPE)
	var orb := _overlay_orb(fx.state.build_chosik_orb_overlay_model(), SKILL)
	_expect(
		int(orb.get("tier", 0)) == 5
		and not bool(orb.get("actionable", true))
		and int(orb.get("cost", 0)) == -1
		and bool(fx.state.call("_has_no_affordable_unspent_card")),
		"a completed form must stop glowing and stop holding the board open"
	)
	_teardown(fx)


func _verify_rollback_and_insufficient_balance() -> void:
	var fx := _build_fixture("viper")
	var chosik_state: Object = fx.runtime.get_chosik_socket_state()
	var slot := _find_orb_slot(fx, SKILL)
	if slot.is_empty():
		_expect(false, "rollback fixture must find the shadow_step orb")
		_teardown(fx)
		return
	_tap(fx, slot.get("center", Vector2.ZERO))
	fx.flow.reject_next_chosik_after_effect = true
	_press_key(fx, KEY_RIGHT)
	_press_key(fx, KEY_ENTER)
	_expect(
		int(chosik_state.get_tier(SKILL)) == 1
		and str(chosik_state.get_branch(SKILL)).is_empty()
		and int(fx.flow.balances.get("muhon", -1)) == 30
		and str((_inline_modal(fx).get("chosik_socket", {}) as Dictionary).get("phase", "")) == "branch_pick"
		and str(fx.state.build_view_model(fx.view_size).get("status_text", "")) == "injected_debit_rejection",
		"a debit rejection after the socket effect must restore tier, branch and balance"
	)
	fx.flow.balances["muhon"] = 3
	var calls_before := fx.flow.chosik_calls.size()
	_expect(not bool(_inline_modal(fx).get("confirm_enabled", true)), "an unaffordable school pick must keep confirm locked")
	_press_key(fx, KEY_ENTER)
	_expect(
		fx.flow.chosik_calls.size() == calls_before and int(chosik_state.get_tier(SKILL)) == 1,
		"an insufficient balance must reject before invoking the transaction"
	)
	_press_key(fx, KEY_ESCAPE)
	_expect(
		not bool(_overlay_orb(fx.state.build_chosik_orb_overlay_model(), SKILL).get("affordable", true))
		and bool(fx.state.call("_has_no_affordable_unspent_card")),
		"an unaffordable socket must dim its cost and not hold the board open"
	)
	_teardown(fx)


func _verify_non_viper_loadout_hides_entry() -> void:
	var fx := _build_fixture("smasher")
	_expect(not bool(fx.state.is_chosik_entry_visible()), "a loadout without socket forms must not show the chosik entry")
	_expect(fx.state.build_chosik_orb_overlay_model().is_empty(), "the overlay model must stay empty without socket forms")
	var slots: Array = fx.hover_state.get_skill_orb_slots(fx.owner, fx.registry)
	if not slots.is_empty():
		_tap(fx, (slots[0] as Dictionary).get("center", Vector2.ZERO))
	_expect(str(fx.state.get("_mode")) == "board", "tapping an unsupported orb must not open the chosik modal")
	_teardown(fx)


func _verify_production_economy_chosik_transaction() -> void:
	var flow: Object = TowerAscentFlowOwner.new()
	var owner := OwnerNode.new()
	# 세린 초상 프리웜은 이 경제 다리와 무관하다(원장 거래만 본다).
	owner.values["selected_character_type"] = "smasher"
	_expect(
		flow.prepare_vertical_slice_combat(owner, {
			"run_id": "reward-pick-chosik-transaction",
			"current_stage": 1,
			"map_seed": 2727,
			"run_state": {"muhon": 20, "gold": 0, "chance_gems": 3},
		}),
		"production flow must prepare the chosik transaction fixture"
	)
	var effect_calls: Array[int] = []
	var first: Dictionary = flow.apply_reward_pick_chosik_socket(
		SKILL, 2, ChosikSocketCatalog.BRANCH_SEOMYEONG, 4,
		func() -> bool:
			effect_calls.append(2)
			return true
	)
	var replay: Dictionary = flow.apply_reward_pick_chosik_socket(
		SKILL, 2, ChosikSocketCatalog.BRANCH_SEOMYEONG, 4,
		func() -> bool:
			effect_calls.append(99)
			return true
	)
	var history: Array = flow.get_reward_pick_history()
	var record: Dictionary = history[history.size() - 1] if not history.is_empty() else {}
	_expect(
		bool(first.get("applied", false))
		and str(record.get("choice_kind", "")) == "chosik_socket"
		and str(record.get("node_resolution_id", "")).ends_with(":reward_pick:chosik_socket:shadow_step:tier_2")
		and int(record.get("target_level", 0)) == 2
		and int(flow.get_run_state_snapshot().get("muhon", -1)) == 16,
		"the production economy owner must debit four Muhon under a form-and-tier transaction id"
	)
	_expect(
		not bool(replay.get("applied", true)) and effect_calls == [2]
		and int(flow.get_run_state_snapshot().get("muhon", -1)) == 16,
		"replaying the same tier purchase must be idempotent"
	)
	var denied: Dictionary = flow.apply_reward_pick_chosik_socket(
		SKILL, 3, ChosikSocketCatalog.BRANCH_SEOMYEONG, 50,
		func() -> bool:
			effect_calls.append(3)
			return true
	)
	_expect(
		not bool(denied.get("accepted", true)) and effect_calls == [2],
		"an unaffordable tier must be rejected before its effect runs"
	)
	owner.free()


func _verify_orb_layer_draw_receipts() -> void:
	var fx := _build_fixture("viper")
	var slot := _find_orb_slot(fx, SKILL)
	var harness := OrbLayerHarness.new()
	harness.state = fx.state
	get_root().add_child(harness)
	harness.queue_redraw()
	await process_frame
	var receipt: Dictionary = fx.renderer.get_tower_reward_chosik_orb_receipt()
	var title_rect: Rect2 = receipt.get("title_rect", Rect2())
	var bounds: Rect2 = fx.state.build_chosik_orb_overlay_model().get("cluster_bounds", Rect2())
	_expect(
		harness.draw_count >= 1
		and int(receipt.get("inner_light_count", 0)) == 1
		and int(receipt.get("cost_count", 0)) == 1
		and title_rect.has_area()
		and title_rect.end.y <= bounds.position.y + 0.5
		and not (receipt.get("tooltip_rect", Rect2()) as Rect2).has_area(),
		"the over layer must light the socket form, print its cost and place the entry label above the cluster"
	)
	if not slot.is_empty():
		_move(fx, slot.get("center", Vector2.ZERO))
		harness.queue_redraw()
		await process_frame
		receipt = fx.renderer.get_tower_reward_chosik_orb_receipt()
		_expect(
			(receipt.get("tooltip_rect", Rect2()) as Rect2).has_area(),
			"hovering the orb must draw the entry tooltip"
		)
	_tap(fx, slot.get("center", Vector2.ZERO) if not slot.is_empty() else Vector2.ZERO)
	_expect(
		not bool(fx.state.is_chosik_entry_visible()) and fx.state.build_chosik_orb_overlay_model().is_empty(),
		"the orb entry must hide while the chosik modal is open"
	)
	harness.queue_free()
	_teardown(fx)


# 보상 화면 구슬 툴팁: 1단은 제목·본문만, 2단부터 지금 단의 효과 줄, 5단 완성 보상을 고른 뒤에는 완성 보상 줄.
# 완성 보상 대기 안내는 본문이 적으므로 줄로 겹쳐 적지 않는다. 그린 판은 줄 수만큼 커지고 모든 줄을 담는다.
func _verify_orb_tooltip_rows_follow_socket_state() -> void:
	var fx := _build_fixture("viper")
	var slot := _find_orb_slot(fx, SKILL)
	if slot.is_empty():
		_expect(false, "the tooltip-row fixture must find the shadow_step orb")
		_teardown(fx)
		return
	var harness := OrbLayerHarness.new()
	harness.state = fx.state
	get_root().add_child(harness)
	_move(fx, slot.get("center", Vector2.ZERO))
	var orb := _overlay_orb(fx.state.build_chosik_orb_overlay_model(), SKILL)
	_expect((orb.get("tooltip_rows", [null]) as Array).is_empty(), "a tier-1 orb tooltip must not list effect rows")
	harness.queue_redraw()
	await process_frame
	var receipt: Dictionary = fx.renderer.get_tower_reward_chosik_orb_receipt()
	var tier1_rect: Rect2 = receipt.get("tooltip_rect", Rect2())
	_expect(tier1_rect.has_area() and int(receipt.get("tooltip_row_count", -1)) == 0, "the tier-1 hover tooltip must draw with no rows")

	var chosik_state: Object = fx.runtime.get_chosik_socket_state()
	chosik_state.advance(SKILL, ChosikSocketCatalog.BRANCH_YEOMAM)
	chosik_state.advance(SKILL)
	orb = _overlay_orb(fx.state.build_chosik_orb_overlay_model(), SKILL)
	var expected_rows := ChosikSocketModel.build_tier_rows(ChosikSocketCatalog.BRANCH_YEOMAM, 3)
	_expect(
		_row_texts(orb) == expected_rows
		and _row_kinds(orb) == [ChosikSocketModel.TOOLTIP_ROW_EFFECT, ChosikSocketModel.TOOLTIP_ROW_EFFECT]
		and str(orb.get("tooltip_title", "")) == ChosikSocketLocalization.text("tier_branch_label", {
			"skill": str(fx.state.call("_get_chosik_skill_name", SKILL)),
			"branch": ChosikSocketLocalization.branch_name(ChosikSocketCatalog.BRANCH_YEOMAM),
			"tier": 3,
		}),
		"a yeomam tier-3 orb tooltip must list the tier-3 stagger and knockback rows (got %s)" % str(_row_texts(orb))
	)
	harness.queue_redraw()
	await process_frame
	receipt = fx.renderer.get_tower_reward_chosik_orb_receipt()
	var tier3_rect: Rect2 = receipt.get("tooltip_rect", Rect2())
	var font: Font = ThemeDB.fallback_font
	var body_size := 13
	var line_height := font.get_height(body_size) + 2.0
	_expect(
		int(receipt.get("tooltip_row_count", -1)) == 2
		and absf((tier3_rect.size.y - tier1_rect.size.y) - 2.0 * line_height) <= 0.5,
		"the drawn tooltip must grow by exactly two row lines (tier1 %s, tier3 %s)" % [tier1_rect, tier3_rect]
	)
	var bullet_width := font.get_string_size("◆ ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, body_size).x
	for row_text: String in expected_rows:
		_expect(
			bullet_width + font.get_string_size(row_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, body_size).x + 2.0 * float(body_size)
			<= tier3_rect.size.x + 0.5,
			"the tooltip panel must be wide enough for the row: %s" % row_text
		)

	chosik_state.advance(SKILL)
	chosik_state.advance(SKILL)
	orb = _overlay_orb(fx.state.build_chosik_orb_overlay_model(), SKILL)
	_expect(
		_row_texts(orb) == ChosikSocketModel.build_tier_rows(ChosikSocketCatalog.BRANCH_YEOMAM, 5).slice(0, 2)
		and str(orb.get("tooltip_body", "")) == ChosikSocketLocalization.text("completion_pending"),
		"a pending tier-5 tooltip must keep the effect rows and leave the pending notice to the body line"
	)
	_expect(
		chosik_state.choose_completion(SKILL, {
			"kind": ChosikSocketCatalog.COMPLETION_KIND_OPTION,
			"id": ChosikSocketCatalog.OPTION_GAUGE_COST,
		}),
		"the fixture must be able to pick the gauge-cost completion option"
	)
	orb = _overlay_orb(fx.state.build_chosik_orb_overlay_model(), SKILL)
	var reward_row := ChosikSocketLocalization.text("completion_owned", {
		"reward": ChosikSocketLocalization.text(ChosikSocketCatalog.OPTION_GAUGE_COST, {
			"skill": str(fx.state.call("_get_chosik_skill_name", SKILL)),
		}),
	})
	_expect(
		_row_texts(orb).size() == 3
		and _row_texts(orb)[2] == reward_row
		and _row_kinds(orb)[2] == ChosikSocketModel.TOOLTIP_ROW_COMPLETION
		and str(orb.get("tooltip_body", "")) == ChosikSocketLocalization.text("max_tier"),
		"after the tier-5 pick the tooltip must add the chosen completion reward row (got %s)" % str(_row_texts(orb))
	)
	harness.queue_redraw()
	await process_frame
	_expect(
		int(fx.renderer.get_tower_reward_chosik_orb_receipt().get("tooltip_row_count", -1)) == 3,
		"the drawn tooltip must carry the completion reward row"
	)
	harness.queue_free()
	_teardown(fx)


# 구슬 채우기 화면을 실제 그리기 경로로 그려, 그린 구슬 자리 = 클릭 판정 자리(GRT-022), 채우는 도중·끝난 뒤 구슬 상태,
# 섬광 뒤 아이콘 색이 오르는 중간값, 정적 LOD 에서도 네 구슬이 그려지는지 본다(UI-004).
func _verify_forge_draw_receipt_geometry() -> void:
	var fx := _build_fixture("viper")
	var chosik_state: Object = fx.runtime.get_chosik_socket_state()
	chosik_state.advance(SKILL, ChosikSocketCatalog.BRANCH_YEOMAM)
	var slot := _find_orb_slot(fx, SKILL)
	if slot.is_empty():
		_expect(false, "the forge draw fixture must find the shadow_step orb")
		_teardown(fx)
		return
	_tap(fx, slot.get("center", Vector2.ZERO))
	var harness := ModalHarness.new()
	harness.state = fx.state
	harness.view_size = fx.view_size
	get_root().add_child(harness)
	var upgrades: Object = fx.renderer.get("_reward_upgrades")
	harness.queue_redraw()
	await process_frame
	var receipt: Dictionary = upgrades.get_last_chosik_forge_receipt()
	var modal := _inline_modal(fx)
	var layout := ChosikSocketForgeLayout.build(
		(modal.get("layout", {}) as Dictionary).get("card_band_rect", Rect2()),
		_forge(modal).get("uvs", [])
	)
	var centers: Array = layout.get("bead_centers", [])
	_expect(
		harness.draw_count >= 1
		and _bead_states(receipt) == ["filled", "next", "empty", "empty"]
		and _bead_centers_match(receipt, centers)
		and bool(receipt.get("textures_ready", false))
		and ChosikSocketForgeRenderer.is_prewarmed()
		and str(receipt.get("icon_source", "")) == "hd"
		and str(upgrades.get_last_tower_reward_upgrade_draw_receipt().get("mode", "")) == "chosik_forge"
		and int(upgrades.get_last_tower_reward_upgrade_draw_receipt().get("normal_card_count", -1)) == 0
		and str(receipt.get("preview_title", "")) == ChosikSocketLocalization.text("forge_next", {"tier": 3}),
		"the production draw must paint the forge (no compare cards) with the linear-filtered full-resolution icon and orbs exactly on the hit-test centers (icon %s, receipt %s)" % [str(receipt.get("icon_source", "")), str(receipt.get("beads", []))]
	)
	if centers.size() == ChosikSocketCatalog.SOCKET_COUNT:
		_move(fx, centers[2])
		harness.queue_redraw()
		await process_frame
		receipt = upgrades.get_last_chosik_forge_receipt()
		var hovered := (receipt.get("beads", []) as Array)[2] as Dictionary
		_expect(
			float(hovered.get("radius", 0.0)) > float(layout.get("bead_radius", 0.0))
			and str(receipt.get("preview_title", "")) == ChosikSocketLocalization.text("forge_bead", {"index": 3, "tier": 4}),
			"hovering an empty orb must lift it and preview its tier in the drawn info panel"
		)
	_move(fx, Vector2.ZERO)
	_press_key(fx, KEY_ENTER)
	fx.state.update(0.6)
	harness.queue_redraw()
	await process_frame
	receipt = upgrades.get_last_chosik_forge_receipt()
	_expect(
		_bead_states(receipt) == ["filled", "filling", "empty", "empty"]
		and int(receipt.get("filling_index", -1)) == 1
		and float(receipt.get("fill_level", 0.0)) > 0.0
		and float(receipt.get("fill_level", 1.0)) < 1.0
		and float(receipt.get("flash_progress", 0.0)) < 0.0
		and str(receipt.get("header_text", "")) == str(_forge(_inline_modal(fx)).get("header_from", "?")),
		"mid-fill the second orb must be partly filled before the flash, with the old tier still titled (receipt fill=%s)" % str(receipt.get("fill_level", -1.0))
	)
	var from_strength := ChosikSocketCatalog.get_tint_strength(2)
	var to_strength := ChosikSocketCatalog.get_tint_strength(3)
	fx.state.update(0.47)
	harness.queue_redraw()
	await process_frame
	receipt = upgrades.get_last_chosik_forge_receipt()
	_expect(
		float(receipt.get("flash_progress", -1.0)) >= 0.0
		and float(receipt.get("tint_strength", 0.0)) > from_strength
		and float(receipt.get("tint_strength", 1.0)) < to_strength
		and str(receipt.get("header_text", "")) == str(_forge(_inline_modal(fx)).get("header", "?")),
		"after the flash the icon colour must be climbing toward the new tier and the title must read the new tier"
	)
	fx.state.update(1.0)
	harness.queue_redraw()
	await process_frame
	receipt = upgrades.get_last_chosik_forge_receipt()
	_expect(
		_bead_states(receipt) == ["filled", "filled", "next", "empty"]
		and is_equal_approx(float(receipt.get("tint_strength", 0.0)), to_strength),
		"after the fill the second orb must stay lit and the third must become next"
	)
	var previous_max_fps := int(Engine.max_fps)
	Engine.max_fps = BattleRenderQuality.FPS_CAP_LOD_MAX_FPS
	BattleRenderQuality.reset_cache_for_test()
	harness.queue_redraw()
	await process_frame
	receipt = upgrades.get_last_chosik_forge_receipt()
	_expect(
		bool(receipt.get("static_lod", false)) and (receipt.get("beads", []) as Array).size() == ChosikSocketCatalog.SOCKET_COUNT,
		"the static HUD LOD must still draw all four orbs"
	)
	Engine.max_fps = previous_max_fps
	BattleRenderQuality.reset_cache_for_test()
	harness.queue_free()
	_teardown(fx)


# 종파 선택(사용자 2026-10-06 "위에 초식그림을 메인으로 좌, 우에 배열하고 하단에 설명", "그림안에 박힌 구슬 4개는 없애줘
# 그림 주변에 원형이나 둘러싼게 없게", "호버를 하면 그림이 약간 커지는 느낌"). 실제 그리기 경로에서 무공 카드가 아니라
# 카드 자리마다 큰 그림 + 아래 한지 설명이 그려지고, 그림은 둥근 금테 안쪽만 잘라 그린다. hover 하면 그 그림만 가운데를
# 지키며 부드럽게 커지고, 누르면 덜 커지고, 떼면 돌아온다. 고르면 다른 쪽이 어두워진다. 정적 LOD 에서도 다 그린다.
func _verify_branch_pick_draw_receipt() -> void:
	var fx := _build_fixture("viper")
	var slot := _find_orb_slot(fx, SKILL)
	if slot.is_empty():
		_expect(false, "the branch-pick draw fixture must find the shadow_step orb")
		_teardown(fx)
		return
	_tap(fx, slot.get("center", Vector2.ZERO))
	var harness := ModalHarness.new()
	harness.state = fx.state
	harness.view_size = fx.view_size
	get_root().add_child(harness)
	var upgrades: Object = fx.renderer.get("_reward_upgrades")
	harness.queue_redraw()
	await process_frame
	var receipt: Dictionary = upgrades.get_last_chosik_branch_pick_receipt()
	var modal := _inline_modal(fx)
	var rects: Array = (modal.get("layout", {}) as Dictionary).get("card_rects", []) as Array
	var panels: Array = receipt.get("panels", []) as Array
	var draw_receipt: Dictionary = upgrades.get_last_tower_reward_upgrade_draw_receipt()
	_expect(
		harness.draw_count >= 1
		and str((modal.get("chosik_socket", {}) as Dictionary).get("view", "")) == "branch"
		and str(draw_receipt.get("mode", "")) == "chosik_branch_pick"
		and int(draw_receipt.get("normal_card_count", -1)) == 0
		and panels.size() == 2
		and rects.size() == 2
		and bool(receipt.get("textures_ready", false))
		and ChosikSocketBranchPickRenderer.is_prewarmed(),
		"the production draw must paint the branch-pick view on both card slots instead of Mugong cards (mode %s, panels %d)" % [str(draw_receipt.get("mode", "")), panels.size()]
	)
	for index in range(mini(panels.size(), rects.size())):
		var panel := panels[index] as Dictionary
		var rect := rects[index] as Rect2
		var art: Rect2 = panel.get("art", Rect2())
		var paper: Rect2 = panel.get("paper", Rect2())
		var rows_rect: Rect2 = panel.get("rows_rect", Rect2())
		var region: Rect2 = panel.get("art_region", Rect2())
		_expect(
			(panel.get("rect", Rect2()) as Rect2).is_equal_approx(rect)
			and str(panel.get("art_source", "")) == "region_hd"
			and rect.encloses(art)
			and art.size.x >= rect.size.x * 0.5
			and art.get_center().y < paper.position.y
			and absf(region.get_center().x - 0.5) < 0.05
			and region.size.x * 0.5 <= 0.445
			and region.size.y * 0.5 <= 0.445
			and rect.encloses(paper)
			and paper.encloses(rows_rect)
			and float(panel.get("rows_bottom", INF)) <= rows_rect.end.y + 0.5
			and int(panel.get("row_count", 0)) >= 3
			and is_zero_approx(float(panel.get("grow", -1.0))),
			"branch panel %d must draw a big frameless art cut inside the round rim above the paper, rows inside the paper (receipt %s)" % [index, str(panel)]
		)
	if rects.size() == 2 and panels.size() == 2:
		var art_point := (rects[0] as Rect2).position + (rects[0] as Rect2).size * Vector2(0.5, 0.28)
		_move(fx, art_point)
		fx.state.update(TowerRewardPickState.CHOSIK_CARD_HOVER_EASE_SEC * 0.4)
		harness.queue_redraw()
		await process_frame
		var mid := (upgrades.get_last_chosik_branch_pick_receipt().get("panels", []) as Array)[0] as Dictionary
		fx.state.update(0.2)
		harness.queue_redraw()
		await process_frame
		var grown_panels: Array = upgrades.get_last_chosik_branch_pick_receipt().get("panels", []) as Array
		var grown := grown_panels[0] as Dictionary
		var other := grown_panels[1] as Dictionary
		var base_art: Rect2 = grown.get("art_base", Rect2())
		var grown_art: Rect2 = grown.get("art", Rect2())
		_expect(
			float(mid.get("grow", 0.0)) > 0.0
			and float(mid.get("grow", 1.0)) < ChosikSocketBranchPickRenderer.ART_HOVER_GROWTH * 0.9
			and is_equal_approx(float(grown.get("grow", 0.0)), ChosikSocketBranchPickRenderer.ART_HOVER_GROWTH)
			and grown_art.size.x > base_art.size.x * 1.05
			and grown_art.get_center().is_equal_approx(base_art.get_center())
			and (rects[0] as Rect2).encloses(grown_art)
			and is_zero_approx(float(other.get("grow", -1.0)))
			and not bool(grown.get("selected", true)),
			"hovering a school art must grow only that art smoothly about its centre (mid %.3f, end %.3f, other %.3f)" % [float(mid.get("grow", -1.0)), float(grown.get("grow", -1.0)), float(other.get("grow", -1.0))]
		)
		_press(fx, art_point, true)
		harness.queue_redraw()
		await process_frame
		var pressed_panel := (upgrades.get_last_chosik_branch_pick_receipt().get("panels", []) as Array)[0] as Dictionary
		_expect(
			bool(pressed_panel.get("pressed", false))
			and float(pressed_panel.get("grow", 1.0)) < float(grown.get("grow", 0.0)),
			"pressing a school art must show a press state (grows less than the hover)"
		)
		_press(fx, Vector2.ZERO, false)
		_move(fx, Vector2.ZERO)
		fx.state.update(0.2)
		harness.queue_redraw()
		await process_frame
		var rest := (upgrades.get_last_chosik_branch_pick_receipt().get("panels", []) as Array)[0] as Dictionary
		_expect(
			is_zero_approx(float(rest.get("grow", -1.0))) and int(fx.state.get("_chosik_selected_index")) == -1,
			"leaving the art (and releasing away) must shrink it back without selecting"
		)
		_tap(fx, (rects[1] as Rect2).get_center())
		fx.state.update(0.2)
		harness.queue_redraw()
		await process_frame
		var picked_panels: Array = upgrades.get_last_chosik_branch_pick_receipt().get("panels", []) as Array
		var unpicked := picked_panels[0] as Dictionary
		var picked := picked_panels[1] as Dictionary
		_expect(
			bool(picked.get("selected", false))
			and is_equal_approx(float(picked.get("dim", 0.0)), 1.0)
			and float(unpicked.get("dim", 1.0)) < 1.0
			and float(picked.get("aura_alpha", 0.0)) > float(unpicked.get("aura_alpha", 1.0))
			and float(picked.get("underglow", 0.0)) > 0.0
			and is_zero_approx(float(unpicked.get("underglow", -1.0))),
			"picking a school must keep its art bright with a glow rising behind its paper while the other dims"
		)
	var previous_max_fps := int(Engine.max_fps)
	Engine.max_fps = BattleRenderQuality.FPS_CAP_LOD_MAX_FPS
	BattleRenderQuality.reset_cache_for_test()
	harness.queue_redraw()
	await process_frame
	receipt = upgrades.get_last_chosik_branch_pick_receipt()
	_expect(
		bool(receipt.get("static_lod", false)) and (receipt.get("panels", []) as Array).size() == 2,
		"the static HUD LOD must still draw both school panels"
	)
	Engine.max_fps = previous_max_fps
	BattleRenderQuality.reset_cache_for_test()
	harness.queue_free()
	_teardown(fx)


func _forge(modal: Dictionary) -> Dictionary:
	var chosik_value: Variant = modal.get("chosik_socket", {})
	var forge_value: Variant = (chosik_value as Dictionary).get("forge", {}) if chosik_value is Dictionary else {}
	return forge_value if forge_value is Dictionary else {}


func _deltas_of(rows_value: Variant) -> Array:
	var deltas: Array = []
	if rows_value is Array:
		for row_value: Variant in rows_value as Array:
			deltas.append(str((row_value as Dictionary).get("delta", "")))
	return deltas


func _bead_states(receipt: Dictionary) -> Array:
	var states: Array = []
	for bead_value: Variant in receipt.get("beads", []) as Array:
		states.append(str((bead_value as Dictionary).get("state", "")))
	return states


func _bead_centers_match(receipt: Dictionary, centers: Array) -> bool:
	var beads: Array = receipt.get("beads", []) as Array
	if beads.size() != centers.size() or beads.is_empty():
		return false
	for index in range(beads.size()):
		if not ((beads[index] as Dictionary).get("center", Vector2.INF) as Vector2).is_equal_approx(centers[index]):
			return false
	return true


func _row_texts(orb: Dictionary) -> Array:
	var texts: Array = []
	for row_value: Variant in orb.get("tooltip_rows", []) as Array:
		texts.append(str((row_value as Dictionary).get("text", "")))
	return texts


func _row_kinds(orb: Dictionary) -> Array:
	var kinds: Array = []
	for row_value: Variant in orb.get("tooltip_rows", []) as Array:
		kinds.append(str((row_value as Dictionary).get("kind", "")))
	return kinds


func _build_fixture(character: String) -> Fixture:
	var fx := Fixture.new()
	fx.owner = OwnerNode.new()
	fx.owner.values["selected_character_type"] = character
	get_root().add_child(fx.owner)
	fx.view_size = fx.owner.get_viewport_rect().size
	fx.runtime = RuntimePerkState.new()
	fx.flow = FakeFlowOwner.new()
	fx.renderer = RuntimePerkOverlayRenderer.new()
	fx.hover_state = SkillOrbTooltipHoverState.new()
	fx.registry = FakeRegistry.new()
	fx.registry.instances = {
		"runtime_perk_state": fx.runtime,
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
		"runtime_perk_overlay_renderer": fx.renderer,
		"runtime_perk_icon_renderer": RuntimePerkIconRenderer.new(),
		"tower_ascent_flow_owner": fx.flow,
		"skill_orb_tooltip_hover_state": fx.hover_state,
		"battle_view_layout": BattleViewLayout.new(),
		"battle_scene_config": BattleSceneConfig.new(),
		"viper_skill_config": ViperSkillConfig.new(),
		"smasher_skill_config": SmasherSkillConfig.new(),
	}
	var builder := FixedOfferBuilder.new()
	builder.offer = {
		"accepted": true,
		"boss_slot_id": BOSS_SLOT_ID,
		"offer_generation": 0,
		"choices": [{
			"id": "tower_bag_expansion",
			"name": "tower_bag_expansion",
			"reward_pick_kind": "bag_expansion",
			"reward_pick_cost": 99,
			"is_instant": true,
		}],
	}
	fx.state = TowerRewardPickState.new()
	fx.state.set("_offer_builder", builder)
	_expect(fx.state.start(fx.owner, fx.registry, Callable()), "the chosik fixture must start the production reward-pick state")
	fx.state.update(0.5)
	return fx


func _teardown(fx: Fixture) -> void:
	if fx.state != null:
		fx.state.reset()
	if fx.owner != null and is_instance_valid(fx.owner):
		fx.owner.free()


func _find_orb_slot(fx: Fixture, skill_id: String) -> Dictionary:
	var slots: Array = fx.hover_state.get_skill_orb_slots(fx.owner, fx.registry)
	for slot_value: Variant in slots:
		if slot_value is Dictionary and str((slot_value as Dictionary).get("skill_name", "")) == skill_id:
			return (slot_value as Dictionary).duplicate(true)
	return {}


func _overlay_orb(overlay: Dictionary, skill_id: String) -> Dictionary:
	for orb_value: Variant in overlay.get("orbs", []) as Array:
		if orb_value is Dictionary and str((orb_value as Dictionary).get("skill_id", "")) == skill_id:
			return orb_value as Dictionary
	return {}


func _inline_modal(fx: Fixture) -> Dictionary:
	var value: Variant = fx.state.build_view_model(fx.view_size).get("inline_modal", {})
	return (value as Dictionary).duplicate(true) if value is Dictionary else {}


func _move(fx: Fixture, position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = position
	fx.state.handle_input(event, fx.view_size)


func _press(fx: Fixture, position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = position
	fx.state.handle_input(event, fx.view_size)


func _tap(fx: Fixture, position: Vector2) -> void:
	_press(fx, position, true)
	_press(fx, position, false)


func _press_key(fx: Fixture, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	fx.state.handle_input(event, fx.view_size)


func _row_deltas(card: Dictionary) -> Array:
	var deltas: Array = []
	for row_value: Variant in card.get("stat_rows", []) as Array:
		deltas.append(str((row_value as Dictionary).get("delta", "")))
	return deltas


func _count_kind(offer: Array, kind: String) -> int:
	var count := 0
	for card_value: Variant in offer:
		if card_value is Dictionary and str((card_value as Dictionary).get("kind", "")) == kind:
			count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
