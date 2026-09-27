extends "res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd"

var _ember_battle_state: Object = null

const TriumphKindlePolicy := preload("res://scripts/characters/perk_fusion_triumph_kindle_policy.gd")

const TowerTrainingTimingJudgmentPolicy := preload(
	"res://scripts/tower_ascent/tower_training_timing_judgment_policy.gd"
)
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const TowerShopActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const TowerShopOwnerState := preload(
	"res://scripts/hud/character_info_overlay_owner_state.gd"
)
const TowerRewardPickOfferBuilder := preload(
	"res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd"
)
# 다우징 고글 보너스 카드는 기본 4장 뒤 다섯 번째 슬롯으로 붙는다. 상한을
# 리터럴 4 로 두면 그 보너스 슬롯의 카드는 영구히 구매 거절된다.
const REWARD_PICK_MAX_SLOT_COUNT := TowerRewardPickOfferBuilder.CARD_COUNT + 1

var _tower_shop_active_item_catalog: Object = TowerShopActiveItemCatalog.new()


func _grant_floor_ember_charge() -> void:
	if _floor_ember_charge.floor_number <= 0:
		return
	if not _run_state.try_grant_floor_transition_ember(_floor_ember_charge.floor_number, _floor_ember_charge.amount):
		_floor_ember_charge.clear()
		_transition_fade_state.set_ember_charge_count(0)
		return
	var projection: Object = _active_registry.get_cached_instance("ember_run_hud_projection") if _active_registry != null else null
	_floor_ember_charge.from_value = int(_run_state.ember_last_event.get("from", _run_state.get_ember()))
	var viewport: Rect2 = _renderer.get("_last_fullscreen_model").get("viewport_rect", Rect2(0, 0, 760, 750))
	_floor_ember_charge.begin(_run_state.get_ember(), projection, _tower_node_game_audio(), Vector2(viewport.get_center().x, viewport.position.y + 20.0), _run_state.get_ember_max())
	_transition_fade_state.set_ember_charge_count(int(_floor_ember_charge.model.count), _floor_ember_charge.amount, int(_floor_ember_charge.model.max_bonus))
	_floor_ember_preview.clear()


func get_floor_ember_charge_visual_model() -> Dictionary:
	return _floor_ember_charge.get_visual_model()


func get_run_state_snapshot() -> Dictionary:
	return _run_state.export_economy()


func peek_hud_currencies() -> Dictionary:
	return _run_state.peek_hud_currencies() if _run_state.has_started() else {}


func configure_ember_battle(registry: Object, owner: Object = null) -> bool:
	bind_run_stats_battle(registry, owner)
	if registry == null or not TowerAscentFeatureFlags.is_ember_rules_enabled() or not _run_state.has_started():
		return false
	var node: Dictionary = _get_node(_current_node_id)
	if node.is_empty():
		return false
	var score: Object = registry.get_instance("match_score_state")
	var ember: Object = registry.get_instance("ember_run_life_state")
	if score == null or ember == null or _run_state.get_ember() <= 0:
		return false
	# The facade's event lifecycle is the sole active-encounter lookup. Event
	# source nodes are questions and do not carry a seeded boss_ember.
	var encounter: Dictionary = call("get_event_combat_encounter")
	var boss_ember := TowerAscentTuning.ember_for_node(node)
	if not encounter.is_empty():
		boss_ember = int(encounter["boss_ember"])
	score.configure_ember_goal(_run_state.get_ember(), boss_ember)
	ember.begin_battle(_run_state, score)
	var scoreboard: Object = registry.get_instance("scoreboard_state")
	if scoreboard != null and scoreboard.has_method("sync_score_rules"):
		scoreboard.sync_score_rules(score, ember)
	_ember_battle_state = ember
	return true


func get_ember_run_state() -> Object:
	return _run_state


func bind_run_stats_battle(registry: Object, owner: Object = null) -> void:
	if not _run_state.has_started():
		return
	_run_stats_bindings.bind_battle(self, registry, owner if owner != null else _active_owner)
	_build_state["stats_character_type"] = _run_stats_bindings.character_type


func get_run_stats_snapshot() -> Dictionary:
	return _run_stats.export_state()


func record_player_ball_hit() -> void:
	if _run_state.has_started() and not _run_stats_closed:
		_run_stats.record_ball_hit()


func record_active_item_use(item_id: String) -> void:
	if _run_state.has_started() and not _run_stats_closed:
		_run_stats.record_item_use(item_id)


func refund_active_item_use(item_id: String) -> void:
	if _run_state.has_started() and not _run_stats_closed:
		_run_stats.refund_item_use(item_id)


func record_chosik_use(skill_name: String) -> void:
	if _run_state.has_started() and not _run_stats_closed:
		_run_stats.record_chosik_use(skill_name)


func refund_chosik_use(skill_name: String) -> void:
	if _run_state.has_started() and not _run_stats_closed:
		_run_stats.refund_chosik_use(skill_name)


func collect_gold(amount: int) -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return {"accepted": false, "reason": "feature_disabled"}
	if amount <= 0:
		return {"accepted": false, "reason": "invalid_amount"}
	# Battle gold must join an already-started run. Unlike the stage-entry Muhon
	# prewarm path below, an award must never create Tower state in a normal
	# campaign merely because the flow module is cached.
	if not _run_state.has_started():
		return {"accepted": false, "reason": "run_unavailable"}
	var apply_result: Dictionary = _run_state.apply_reward_bundle({"gold": amount})
	return {
		"accepted": true,
		"reason": "collected",
		"amount": amount,
		"balances": apply_result.get("balances", {}),
	}


func collect_muhon(amount: int, owner: Object = null) -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return {"accepted": false, "reason": "feature_disabled"}
	if amount <= 0:
		return {"accepted": false, "reason": "invalid_amount"}
	if not ensure_run_started(owner):
		return {"accepted": false, "reason": "run_unavailable"}
	var apply_result: Dictionary = _run_state.apply_reward_bundle({"muhon": amount})
	return {
		"accepted": true,
		"reason": "collected",
		"amount": amount,
		"balances": apply_result.get("balances", {}),
	}

func prewarm_muhon_collection(owner: Object = null) -> Dictionary:
	var started_usec: int = Time.get_ticks_usec()
	var already_started: bool = bool(_run_state.has_started())
	var accepted: bool = ensure_run_started(owner)
	return {
		"accepted": accepted,
		"already_started": already_started,
		"elapsed_usec": maxi(0, Time.get_ticks_usec() - started_usec),
		"run_id": _run_state.get_run_id() if accepted else "",
	}

func ensure_run_started(owner: Object, context: Dictionary = {}) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return false
	if _run_state.has_started():
		_sync_owner_chance_gems(owner)
		_guardian_spring_node.sync_owner_projection(owner, _run_state, _active_registry)
		_sync_record_identity(owner)
		return true
	var run_id := str(context.get(
		"run_id",
		_new_run_id("tower-run-")
	))
	var economy_variant: Variant = context.get("run_state", {})
	var economy: Dictionary = economy_variant if economy_variant is Dictionary else {}
	if not _run_state.begin(run_id, economy):
		return false
	_sync_owner_chance_gems(owner)
	_guardian_spring_node.sync_owner_projection(owner, _run_state, _active_registry)
	_sync_record_identity(owner)
	return true


# 층 도달·클리어 기록은 대부분 이 관문 직후에 쓰이므로 여기서 실제 전투 씬의 캐릭터·리그를
# 기록 저장소에 싣는다. 엔딩 경로 선택처럼 소유자 없이 쓰는 기록은 이번 런에 앞서 실은 값을
# 그대로 쓰고, 픽스처나 null 소유자는 그 값을 지우지 않는다.
func _sync_record_identity(owner: Object) -> void:
	var identity: Dictionary = TowerAscentRecordStore.build_live_identity(owner)
	if not identity.is_empty():
		_record_store.set_run_identity(identity)

func get_generated_shop_inventory() -> Array[Dictionary]:
	return _generated_shop_inventory.duplicate(true)

func get_purchase_history() -> Array[Dictionary]:
	return _purchase_history.duplicate(true)

func get_generated_training_offers() -> Array[Dictionary]:
	return _generated_training_offers.duplicate(true)

func get_training_history() -> Array[Dictionary]:
	return _training_history.duplicate(true)


func get_reward_pick_history() -> Array[Dictionary]:
	return _reward_pick_history.duplicate(true)


func get_victory_margin_reward_history() -> Array[Dictionary]:
	return _victory_margin_reward_history.duplicate(true)


func get_triumph_kindle_history() -> Array[Dictionary]:
	return _triumph_kindle_history.duplicate(true)


static func calculate_victory_margin_reward_amount(
	player_score: int,
	boss_score: int
) -> int:
	return maxi(0, player_score - boss_score)


func apply_victory_margin_reward(player_score: int, boss_score: int) -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return {"accepted": false, "applied": false, "reason": "feature_disabled"}
	if not _prepared or _prepared_resolution_id.is_empty():
		return {"accepted": false, "applied": false, "reason": "combat_unprepared"}
	if _ember_battle_state != null:
		_ember_battle_state.sync()
	var ember_active := _ember_battle_state != null and bool(_ember_battle_state.rules_active)
	if (ember_active and _ember_battle_state.boss_current > 0) or (not ember_active and player_score <= boss_score):
		return {
			"accepted": true,
			"applied": false,
			"reason": "not_player_victory",
			"amount": 0,
			"balances": _run_state.export_economy(),
		}
	var triumph_kindle := _apply_triumph_kindle(ember_active)
	# GRT-054: consume the two measured final scores. This formula must not be
	# rebuilt from WIN_GOAL, the deuce ladder, or a copied winning-score literal.
	var amount := calculate_victory_margin_reward_amount(
		player_score,
		boss_score
	)
	if ember_active:
		amount = int(_ember_battle_state.boss_max)
	var resolution_id := "%s:victory_margin_muhon" % _prepared_resolution_id
	var result: Dictionary = _node_action_transaction.apply_once(
		resolution_id,
		{},
		{"muhon": amount},
		_run_state,
		_resolution_ids
	)
	if not bool(result.get("accepted", false)):
		return result
	var record := _find_victory_margin_reward_record(resolution_id)
	if bool(result.get("applied", false)):
		record = {
			"node_id": _current_node_id,
			"node_resolution_id": resolution_id,
			"source_resolution_id": _prepared_resolution_id,
			"reward_kind": "victory_margin_muhon",
			"player_score": player_score,
			"boss_score": boss_score,
			"boss_ember_total": int(_ember_battle_state.boss_max) if ember_active else 0,
			"triumph_kindle": triumph_kindle.duplicate(true),
			"amount": amount,
		}
		_victory_margin_reward_history.append(record)
	result["triumph_kindle"] = triumph_kindle
	result["amount"] = int(record.get("amount", amount))
	result["record"] = record.duplicate(true)
	if not result.has("balances"):
		result["balances"] = _run_state.export_economy()
	return result


func _apply_triumph_kindle(ember_active: bool) -> Dictionary:
	var resolution_id := "%s:triumph_kindle" % _prepared_resolution_id
	# Both failed and full-Ember rolls consume this independent transaction.
	if _resolution_ids.has(resolution_id):
		for previous in _triumph_kindle_history:
			if str(previous.get("node_resolution_id", "")) == resolution_id:
				return previous.duplicate(true)
		return {"rolled": false, "succeeded": false, "resolution_id": resolution_id}
	var before := int(_run_state.get_ember())
	var receipt := {
		"rolled": false, "succeeded": false, "ember_full": false,
		"from": before, "to": before, "roll_bucket": -1, "resolution_id": resolution_id,
	}
	if not ember_active or not TowerAscentFeatureFlags.is_ember_rules_enabled():
		return receipt
	var battle_registry: Object = _prepared_battle_registry.get_ref() if _prepared_battle_registry != null else _active_registry
	var runtime_state := _get_registry_instance(battle_registry, "runtime_perk_state")
	if runtime_state == null or not runtime_state.has_method("has_perk_fusion_byproduct") \
		or not bool(runtime_state.has_perk_fusion_byproduct(TriumphKindlePolicy.BYPRODUCT_ID)):
		return receipt
	var transaction: Dictionary = _node_action_transaction.apply_once(
		resolution_id, {}, {}, _run_state, _resolution_ids
	)
	if not bool(transaction.get("applied", false)):
		return receipt
	receipt.merge(TriumphKindlePolicy.resolve(true, _map_seed, resolution_id), true)
	receipt["node_resolution_id"] = resolution_id
	receipt["source_resolution_id"] = _prepared_resolution_id
	if bool(receipt.succeeded):
		receipt.ember_full = before >= int(_run_state.get_ember_max())
		_run_state.apply_ember_delta(1, "triumph_kindle")
		_ember_battle_state.sync()
		var projection := _get_registry_instance(battle_registry, "ember_run_life_state")
		if projection != null and projection != _ember_battle_state:
			projection.sync()
		receipt.to = int(_run_state.get_ember())
	_triumph_kindle_history.append(receipt.duplicate(true))
	return receipt


func _find_victory_margin_reward_record(resolution_id: String) -> Dictionary:
	for record in _victory_margin_reward_history:
		if str(record.get("node_resolution_id", "")) == resolution_id:
			return record
	return {}


# 승리 결제(보상 카드·무공 강화)는 prepare_vertical_slice_combat 의 리셋이 _active_registry 를
# 비운 뒤, begin 이 다시 채우기 전에 일어난다. 정산(_apply_triumph_kindle)과 같은 이유로 준비
# 시점에 빌린 배틀 레지스트리로 폴백해야 삼재개문 면제·융합 무혼 할인이 runtime_perk_state 를 본다
# (2026-09-22: 보유해도 굴림 0회였던 결함). 노드 모달 안에서는 _active_registry 가 그대로 우선한다.
func _payment_registry() -> Object:
	if _active_registry != null:
		return _active_registry
	return _prepared_battle_registry.get_ref() if _prepared_battle_registry != null else null


func _get_effective_muhon_cost(base_cost: int) -> int:
	var runtime_state := _get_registry_instance(_payment_registry(), "runtime_perk_state")
	if runtime_state != null and runtime_state.has_method("get_effective_muhon_cost"):
		return maxi(0, int(runtime_state.call("get_effective_muhon_cost", base_cost)))
	return maxi(0, base_cost)


# Quotes and payments both start from the undiscounted authored list price.
func _get_effective_reward_pick_cost(choice: Dictionary, base_cost: int) -> int:
	var discounted_cost := maxi(0, base_cost)
	var runtime_state := _get_registry_instance(_payment_registry(), "runtime_perk_state")
	if (
		str(choice.get("reward_pick_kind", "")) == "fusion"
		and runtime_state != null
		and runtime_state.has_method("get_downtown_treasure_map_fusion_muhon_cost")
	):
		discounted_cost = int(runtime_state.call("get_downtown_treasure_map_fusion_muhon_cost", discounted_cost))
	return _get_effective_muhon_cost(discounted_cost)


func apply_reward_pick_purchase(
	slot_index: int,
	choice: Dictionary,
	cost: int,
	effect_callback: Callable,
	rollback_callback: Callable = Callable(),
	offer_generation: int = -1
) -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled() or not _prepared:
		return {"accepted": false, "applied": false, "reason": "reward_pick_unprepared"}
	if slot_index < 0 or slot_index >= REWARD_PICK_MAX_SLOT_COUNT:
		return {"accepted": false, "applied": false, "reason": "invalid_reward_pick_slot"}
	var choice_id := str(choice.get("id", choice.get("perk_id", ""))).strip_edges()
	if choice_id.is_empty():
		return {"accepted": false, "applied": false, "reason": "invalid_reward_pick_choice"}
	var generation := maxi(
		0,
		offer_generation if offer_generation >= 0 else int(choice.get(
			"reward_pick_offer_generation",
			choice.get("offer_generation", 0)
		))
	)
	var resolution_id := _reward_pick_resolution_id(slot_index, generation)
	var normalized_cost := _get_effective_reward_pick_cost(choice, cost)
	var listed_affordability: Dictionary = _run_state.can_afford({"muhon": normalized_cost})
	if not bool(listed_affordability.get("accepted", false)):
		return listed_affordability
	var waiver := _preview_samjaegaemun_muhon_waiver(
		_samjaegaemun_muhon_waiver_opportunity_id(resolution_id),
		resolution_id,
		normalized_cost
	)
	var effective_cost := int(waiver.get("effective_cost", normalized_cost))
	var grant := effect_callback
	var rollback := rollback_callback
	if str(choice.get("reward_pick_kind", "")) == "ember_capacity":
		if not _run_state.can_buy_ember_card(_prepared_resolution_id):
			return {"accepted": false, "applied": false, "reason": "ember_card_unavailable"}
		grant = Callable(_run_state, "grant_ember_card").bind(_prepared_resolution_id)
		rollback = Callable(_run_state, "restore_ember_state").bind(_run_state.export_economy())
	var result: Dictionary = _node_action_transaction.apply_once(
		resolution_id,
		{"muhon": effective_cost},
		{},
		_run_state,
		_resolution_ids,
		grant,
		rollback
	)
	var waiver_applied := (
		bool(waiver.get("waived", false))
		and bool(result.get("accepted", false))
		and bool(result.get("applied", false))
	)
	if bool(result.get("accepted", false)) and bool(result.get("applied", false)):
		waiver = _commit_samjaegaemun_muhon_waiver(waiver)
		waiver_applied = bool(waiver.get("waived", false))
		# 보상 카드 국면은 스코어보드가 닫혀 있어 매-프레임 ember.sync() 가 돌지 않는다.
		# 승자의 여유는 상단 띠 불씨 줄에 즉시 반영돼야 하므로 경로 픽업과 같이 여기서 동기화한다.
		if str(choice.get("reward_pick_kind", "")) == "ember_capacity" and _ember_battle_state != null:
			_ember_battle_state.sync()
	result["muhon_waived"] = waiver_applied
	result["muhon_waiver"] = waiver.duplicate(true)
	if bool(result.get("accepted", false)) and bool(result.get("applied", false)):
		var record := {
			"node_id": _current_node_id,
			"node_resolution_id": resolution_id,
			"slot_index": slot_index,
			"choice_id": choice_id,
			"choice_kind": str(choice.get("reward_pick_kind", "")),
			"base_cost": maxi(0, cost),
			"muhon_cost_reduction": maxi(0, cost) - normalized_cost,
			"cost": effective_cost,
			"muhon_waived": waiver_applied,
			"muhon_waiver": waiver.duplicate(true),
			"offer_generation": generation,
		}
		_reward_pick_history.append(record)
		result["record"] = record.duplicate(true)
		_notify_samjaegaemun_muhon_waiver(waiver, "reward_pick_purchase")
	return result


func apply_reward_pick_upgrade(
	upgrade_sequence: int,
	choice: Dictionary,
	target_level: int,
	cost: int,
	effect_callback: Callable,
	rollback_callback: Callable = Callable()
) -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled() or not _prepared:
		return {"accepted": false, "applied": false, "reason": "reward_pick_unprepared"}
	if upgrade_sequence < 0 or target_level <= 0:
		return {"accepted": false, "applied": false, "reason": "invalid_reward_pick_upgrade"}
	var choice_id := str(choice.get("id", choice.get("perk_id", ""))).strip_edges()
	if choice_id.is_empty():
		return {"accepted": false, "applied": false, "reason": "invalid_reward_pick_choice"}
	var resolution_id := _reward_pick_upgrade_resolution_id(upgrade_sequence)
	var normalized_cost := _get_effective_muhon_cost(cost)
	var listed_affordability: Dictionary = _run_state.can_afford({"muhon": normalized_cost})
	if not bool(listed_affordability.get("accepted", false)):
		return listed_affordability
	var waiver := _preview_samjaegaemun_muhon_waiver(
		_samjaegaemun_muhon_waiver_opportunity_id(resolution_id),
		resolution_id,
		normalized_cost
	)
	var effective_cost := int(waiver.get("effective_cost", normalized_cost))
	var result: Dictionary = _node_action_transaction.apply_once(
		resolution_id,
		{"muhon": effective_cost},
		{},
		_run_state,
		_resolution_ids,
		effect_callback,
		rollback_callback
	)
	var waiver_applied := (
		bool(waiver.get("waived", false))
		and bool(result.get("accepted", false))
		and bool(result.get("applied", false))
	)
	if bool(result.get("accepted", false)) and bool(result.get("applied", false)):
		waiver = _commit_samjaegaemun_muhon_waiver(waiver)
		waiver_applied = bool(waiver.get("waived", false))
	result["muhon_waived"] = waiver_applied
	result["muhon_waiver"] = waiver.duplicate(true)
	if bool(result.get("accepted", false)) and bool(result.get("applied", false)):
		var record := {
			"node_id": _current_node_id,
			"node_resolution_id": resolution_id,
			"choice_id": choice_id,
			"choice_kind": "upgrade",
			"target_level": target_level,
			"upgrade_sequence": upgrade_sequence,
			"base_cost": maxi(0, cost),
			"muhon_cost_reduction": maxi(0, cost) - normalized_cost,
			"cost": effective_cost,
			"muhon_waived": waiver_applied,
			"muhon_waiver": waiver.duplicate(true),
		}
		_reward_pick_history.append(record)
		result["record"] = record.duplicate(true)
		_notify_samjaegaemun_muhon_waiver(waiver, "reward_pick_upgrade")
	return result


func _reward_pick_resolution_id(slot_index: int, generation: int) -> String:
	if generation > 0:
		return "%s:reward_pick:reroll_%d:slot_%d" % [
			_prepared_resolution_id,
			generation,
			slot_index,
		]
	return "%s:reward_pick:slot_%d" % [_prepared_resolution_id, slot_index]


# 초식 소켓 강화 결제(docs/chosik_socket_upgrade_design.md). 무공 강화와 같은 순서(할인 → 잔액 →
# 삼재개문 굴림 → 한 번만 실행되는 거래 → 기록)지만 거래 id 는 초식·목표 단으로 따로 둔다
# (무공 강화 순번 id 와 겹치면 already_committed 로 막힌다).
func apply_reward_pick_chosik_socket(
	skill_id: String,
	target_tier: int,
	branch: String,
	cost: int,
	effect_callback: Callable,
	rollback_callback: Callable = Callable()
) -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled() or not _prepared:
		return {"accepted": false, "applied": false, "reason": "reward_pick_unprepared"}
	var clean_skill_id := skill_id.strip_edges()
	if clean_skill_id.is_empty() or target_tier <= 1:
		return {"accepted": false, "applied": false, "reason": "invalid_chosik_socket_upgrade"}
	var resolution_id := _reward_pick_chosik_socket_resolution_id(clean_skill_id, target_tier)
	var normalized_cost := _get_effective_muhon_cost(cost)
	var listed_affordability: Dictionary = _run_state.can_afford({"muhon": normalized_cost})
	if not bool(listed_affordability.get("accepted", false)):
		return listed_affordability
	var waiver := _preview_samjaegaemun_muhon_waiver(
		_samjaegaemun_muhon_waiver_opportunity_id(resolution_id),
		resolution_id,
		normalized_cost
	)
	var effective_cost := int(waiver.get("effective_cost", normalized_cost))
	var result: Dictionary = _node_action_transaction.apply_once(
		resolution_id,
		{"muhon": effective_cost},
		{},
		_run_state,
		_resolution_ids,
		effect_callback,
		rollback_callback
	)
	var committed := bool(result.get("accepted", false)) and bool(result.get("applied", false))
	var waiver_applied := false
	if committed:
		waiver = _commit_samjaegaemun_muhon_waiver(waiver)
		waiver_applied = bool(waiver.get("waived", false))
	result["muhon_waived"] = waiver_applied
	result["muhon_waiver"] = waiver.duplicate(true)
	if committed:
		var record := {
			"node_id": _current_node_id,
			"node_resolution_id": resolution_id,
			"choice_id": clean_skill_id,
			"choice_kind": "chosik_socket",
			"target_level": target_tier,
			"branch": branch,
			"base_cost": maxi(0, cost),
			"muhon_cost_reduction": maxi(0, cost) - normalized_cost,
			"cost": effective_cost,
			"muhon_waived": waiver_applied,
			"muhon_waiver": waiver.duplicate(true),
		}
		_reward_pick_history.append(record)
		result["record"] = record.duplicate(true)
		_notify_samjaegaemun_muhon_waiver(waiver, "reward_pick_chosik_socket")
	return result


func _reward_pick_chosik_socket_resolution_id(skill_id: String, target_tier: int) -> String:
	return "%s:reward_pick:chosik_socket:%s:tier_%d" % [
		_prepared_resolution_id,
		skill_id,
		target_tier,
	]


func _reward_pick_upgrade_resolution_id(upgrade_sequence: int) -> String:
	return "%s:reward_pick:upgrade_%d" % [
		_prepared_resolution_id,
		upgrade_sequence,
	]


# 삼재개문 굴림 기회 = 결제 하나(카드 슬롯·세대, 강화 순번, 수련 선택). 사용자 결정(2026-09-16): 노드당 1회가 아니라
# 결제마다 40% 굴림. 같은 결제 id 는 같은 결과(취소·재시도 재굴림 불가, GRT-011)이고 새 슬롯/리롤/강화 순번은 새 굴림.
func _samjaegaemun_muhon_waiver_opportunity_id(payment_id: String) -> String:
	return payment_id.strip_edges()


func _preview_samjaegaemun_muhon_waiver(
	opportunity_id: String,
	payment_id: String,
	base_cost: int
) -> Dictionary:
	var normalized_cost := maxi(0, base_cost)
	var runtime_state := _get_registry_instance(_payment_registry(), "runtime_perk_state")
	if (
		runtime_state != null
		and runtime_state.has_method("preview_samjaegaemun_muhon_waiver")
	):
		var receipt_value: Variant = runtime_state.call(
			"preview_samjaegaemun_muhon_waiver",
			_map_seed,
			opportunity_id,
			payment_id,
			normalized_cost
		)
		if receipt_value is Dictionary:
			return (receipt_value as Dictionary).duplicate(true)
	return {
		"opportunity_id": opportunity_id,
		"payment_id": payment_id,
		"base_cost": normalized_cost,
		"effective_cost": normalized_cost,
		"eligible": false,
		"waived": false,
		"roll_count": 0,
	}


func _commit_samjaegaemun_muhon_waiver(preview_receipt: Dictionary) -> Dictionary:
	var runtime_state := _get_registry_instance(_payment_registry(), "runtime_perk_state")
	if (
		runtime_state != null
		and runtime_state.has_method("commit_samjaegaemun_muhon_waiver")
	):
		var receipt_value: Variant = runtime_state.call(
			"commit_samjaegaemun_muhon_waiver",
			_map_seed,
			preview_receipt
		)
		if receipt_value is Dictionary:
			return (receipt_value as Dictionary).duplicate(true)
	return preview_receipt.duplicate(true)


func _notify_samjaegaemun_muhon_waiver(
	receipt: Dictionary,
	event_kind: String
) -> void:
	if not bool(receipt.get("waived", false)):
		return
	var runtime_state := _get_registry_instance(_payment_registry(), "runtime_perk_state")
	if runtime_state != null and runtime_state.has_method("notify_runtime_perk_activated"):
		runtime_state.call(
			"notify_runtime_perk_activated",
			str(receipt.get("perk_id", "megingjord")),
			event_kind,
			receipt.duplicate(true)
		)
	# 원본 메긴교르드 발동 연출(번개·플래시·문구·megin.wav). HUD 오오라는 보상 카드 국면에서
	# 모달 게이트에 막히므로 이 연출이 면제의 유일한 시청각 피드백이다. 카드·강화·수련 세 결제
	# 경로가 모두 이 함수를 지나며, 그리기는 battle_scene_drawer 가 탑 모달 위에서 맡는다.
	var mythic_item_runtime := _get_registry_instance(_payment_registry(), "mythic_item_runtime")
	if mythic_item_runtime != null and mythic_item_runtime.has_method("start_activation_effect"):
		mythic_item_runtime.call("start_activation_effect", _active_owner, _payment_registry())


func finalize_reward_pick(vision_boss_slot_id: String = "") -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled() or not _prepared:
		return {"accepted": false, "applied": false, "reason": "reward_pick_unprepared"}
	var resolution_id := "%s:reward_pick:continue" % _prepared_resolution_id
	var effect_callback := Callable()
	if not vision_boss_slot_id.strip_edges().is_empty():
		effect_callback = Callable(self, "_commit_reward_pick_vision_burn").bind(
			vision_boss_slot_id
		)
	var result: Dictionary = _node_action_transaction.apply_once(
		resolution_id,
		{},
		{},
		_run_state,
		_resolution_ids,
		effect_callback
	)
	if bool(result.get("accepted", false)) and bool(result.get("applied", false)):
		_reward_pick_history.append({
			"node_id": _current_node_id,
			"node_resolution_id": resolution_id,
			"choice_kind": "continue",
			"vision_boss_slot_id": vision_boss_slot_id.strip_edges(),
		})
	return result


func mark_reward_pick_vision_burned(boss_slot_id: String) -> bool:
	var normalized := boss_slot_id.strip_edges()
	if normalized.is_empty():
		return false
	if _run_state.get_burned_vision_boss_ids().has(normalized):
		return true
	return _run_state.mark_vision_boss_burned(normalized)


func _commit_reward_pick_vision_burn(boss_slot_id: String) -> bool:
	return mark_reward_pick_vision_burned(boss_slot_id)

func _build_shop_actions() -> Array[Dictionary]:
	var inventory := _get_or_create_shop_inventory()
	if inventory.is_empty():
		return []
	var balances: Dictionary = _run_state.export_economy()
	var result: Array[Dictionary] = []
	for stock_value in inventory.get("stock", []):
		if not (stock_value is Dictionary):
			continue
		var stock := stock_value as Dictionary
		var sold := bool(stock.get("sold", false))
		var price := maxi(0, int(stock.get("price", 0)))
		var affordable := int(balances.get("gold", 0)) >= price
		var enabled := not sold and affordable
		if str(stock.get("kind", "")) == "ember":
			enabled = enabled and _run_state.can_buy_shop_ember(_current_shop_floor_number())
		var unavailable_reason := ""
		if str(stock.get("kind", "")) == "ember" and not _run_state.can_buy_shop_ember(_current_shop_floor_number()):
			unavailable_reason = preload("res://scripts/tower_ascent/ember_localization.gd").text(5 if _run_state.get_ember() >= _run_state.get_ember_max() else 6)
		if sold:
			unavailable_reason = TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_SHOP_SOLD_OUT
			)
		elif not affordable:
			unavailable_reason = TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_INSUFFICIENT_GOLD,
				{
					"required": price,
					"shortfall": price - int(balances.get("gold", 0)),
				}
			)
		result.append({
			"id": "shop_purchase:%s" % str(stock.get("stock_id", "")),
			"label": _shop_stock_label(stock),
			"cost_gold": price,
			"cost_text": (
				TowerAscentNodeModalLocalization.text(
					TowerAscentNodeModalLocalization.KEY_SHOP_SOLD_OUT
				)
				if sold
				else TowerAscentNodeModalLocalization.text(
					TowerAscentNodeModalLocalization.KEY_COST_GOLD,
					{"amount": price}
				)
			),
			"enabled": enabled,
			"unavailable_reason": unavailable_reason,
			"payload": {
				"stock_id": str(stock.get("stock_id", "")),
				"choice": _shop_card_choice(stock),
				"presentation": {
					"current": TowerAscentNodeModalLocalization.text(
						TowerAscentNodeModalLocalization.KEY_STATE_OWNED
						if sold
						else TowerAscentNodeModalLocalization.KEY_STATE_LISTED
					),
					"result": TowerAscentNodeModalLocalization.text(
						TowerAscentNodeModalLocalization.KEY_STATE_OWNED
					),
					"target": _shop_stock_label(stock),
				},
			},
		})
	return result


func _shop_card_choice(stock: Dictionary) -> Dictionary:
	var stock_kind := str(stock.get("kind", ""))
	var rarity := str(stock.get("rarity", "common"))
	var choice := {
		"id": str(stock.get("item_name", stock.get("stock_id", ""))),
		"name": _shop_stock_label(stock),
		"description": str(stock.get("description", "")),
		"rarity": rarity,
		"is_unique": stock_kind == "premium",
		"tree": "item",
		"icon_color": stock.get("color", Color(0.78, 0.78, 0.78)),
		"card_content_kind": "active_item",
		"level_text": TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_SHOP_ACTIVE_RANK,
			{"rarity": _shop_rarity_label(rarity)}
		),
		"item_data": {
			"name": str(stock.get("item_name", "")),
			"display_name": str(stock.get("display_name", "")),
			"icon_path": str(stock.get("icon_path", "")),
			"icon_sheet_path": str(stock.get("icon_sheet_path", "")),
			"icon_frame_count": maxi(1, int(stock.get("icon_frame_count", 1))),
			"color": stock.get("color", Color(0.78, 0.78, 0.78)),
		},
	}
	if stock_kind == "capsule":
		choice["id"] = str(stock.get("stock_id", "capsule"))
		choice["rarity"] = "unknown"
		choice["is_unique"] = false
		choice["icon_color"] = Color(0.82, 0.64, 0.28)
		choice["description"] = TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_SHOP_CAPSULE_DESCRIPTION
		)
		choice["card_content_kind"] = "capsule"
		choice["level_text"] = TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_SHOP_CAPSULE_RANK
		)
		choice["item_data"] = {}
	return choice


func _shop_rarity_label(rarity: String) -> String:
	match rarity:
		"mythic":
			return "신화"
		"legendary":
			return "전설"
		"rare":
			return "희귀"
	return "일반"

func _shop_stock_label(stock: Dictionary) -> String:
	match str(stock.get("kind", "")):
		"premium":
			return TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_SHOP_PREMIUM_ITEM,
				{"name": str(stock.get("display_name", ""))}
			)
		"capsule":
			return TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_SHOP_CAPSULE
			)
	return str(stock.get("display_name", stock.get("item_name", "")))


func _build_shop_owned_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var active_slots_value: Variant = TowerShopOwnerState.owner_value(
		_active_owner,
		"active_item_slots",
		[]
	)
	var active_slots: Array = (
		active_slots_value as Array
		if active_slots_value is Array
		else []
	)
	var slot_capacity := TowerShopOwnerState.active_item_slot_capacity_from_registry(
		_active_registry,
		3
	)
	for slot_index in range(slot_capacity):
		var item_data: Dictionary = {}
		if slot_index < active_slots.size() and active_slots[slot_index] is Dictionary:
			item_data = (active_slots[slot_index] as Dictionary).duplicate(true)
		var stored_item_data := item_data.duplicate(true)
		var item_name := str(item_data.get("name", "")).strip_edges()
		if not item_name.is_empty():
			var catalog_item: Dictionary = _tower_shop_active_item_catalog.build_item_by_name(
				item_name
			)
			if not catalog_item.is_empty():
				catalog_item.merge(item_data, true)
				item_data = catalog_item
		var choice := _shop_owned_slot_choice(item_data, slot_index)
		if not choice.is_empty():
			var original_price := TowerAscentTuning.get_shop_active_item_gold_price(item_name)
			choice["stored_item_data"] = stored_item_data
			choice["sellable"] = original_price >= 0
			choice["sell_price"] = int(
				maxi(0, original_price) * TowerAscentTuning.SHOP_ACTIVE_ITEM_SELL_PRICE_RATIO
			)
			choice["unsellable_reason"] = (
				""
				if original_price >= 0
				else "탑 상점 원가표가 없는 전용 아이템은 판매할 수 없습니다."
			)
		result.append(
			choice
			if not choice.is_empty()
			else {
				"empty_slot": true,
				"slot_index": slot_index,
				"owned_kind": "active",
			}
		)
	return result


func _shop_owned_slot_choice(item_data: Dictionary, slot_index: int) -> Dictionary:
	if item_data.is_empty():
		return {}
	var rarity := str(item_data.get("rarity", item_data.get("quality", "common")))
	var display_name := str(item_data.get(
		"display_name",
		item_data.get("name", "")
	)).strip_edges()
	if display_name.is_empty():
		return {}
	return {
		"id": str(item_data.get("_inventory_id", item_data.get("name", display_name))),
		"name": display_name,
		"description": str(item_data.get("description", "")),
		"rarity": rarity,
		"level_text": str(item_data.get("level_text", _shop_rarity_label(rarity))),
		"icon_color": item_data.get("color", Color(0.78, 0.78, 0.78)),
		"card_content_kind": "active_item",
		"item_data": item_data.duplicate(true),
		"owned_kind": "active",
		"slot_index": slot_index,
	}


func _execute_shop_purchase(stock_id: String, requested_resolution_id: String = "") -> Dictionary:
	var inventory := _get_or_create_shop_inventory()
	if not inventory.is_empty() and not bool(inventory.get("accepted", false)):
		return {
			"accepted": false,
			"applied": false,
			"reason": str(inventory.get("reason", "shop_inventory_unavailable")),
			"missing_item_names": _string_array(inventory.get("missing_item_names", [])),
		}
	var stock := _find_shop_stock_in_inventory(inventory, stock_id)
	if stock.is_empty():
		return {"accepted": false, "reason": "unknown_shop_stock"}
	if bool(stock.get("sold", false)):
		return {"accepted": false, "reason": "sold_out"}
	var price := maxi(0, int(stock.get("price", 0)))
	var affordability: Dictionary = _run_state.can_afford({"gold": price})
	if not bool(affordability.get("accepted", false)):
		_refresh_shop_modal(str(affordability.get("reason", "insufficient_gold")))
		return affordability
	var stock_kind := str(stock.get("kind", ""))
	var item_name := str(stock.get("item_name", ""))
	var effect_callback := Callable(self, "_grant_shop_active_item").bind(item_name)
	var rollback_callback := Callable(self, "_rollback_shop_active_item").bind(item_name)
	if stock_kind == "ember":
		effect_callback = Callable(_run_state, "grant_shop_ember").bind(_current_shop_floor_number())
		rollback_callback = Callable(_run_state, "restore_ember_state").bind(_run_state.export_economy())
	var resolution_id := requested_resolution_id.strip_edges()
	if resolution_id.is_empty():
		resolution_id = _make_resolution_id(
			_current_node_id,
			"shop_purchase:%s" % stock_id
		)
	var transaction_result: Dictionary = _node_action_transaction.apply_once(
		resolution_id,
		{"gold": price},
		{},
		_run_state,
		_resolution_ids,
		effect_callback,
		rollback_callback
	)
	if not bool(transaction_result.get("accepted", false)) or not bool(transaction_result.get("applied", false)):
		var message := (
			TowerAscentNodeModalLocalization.text(TowerAscentNodeModalLocalization.KEY_SHOP_SLOT_FULL)
			if str(transaction_result.get("reason", "")) == "effect_rejected"
			else str(transaction_result.get("reason", "purchase_failed"))
		)
		transaction_result["message"] = message
		_refresh_shop_modal(message)
		return transaction_result
	stock["sold"] = true
	var purchase := {
		"node_id": _current_node_id,
		"node_resolution_id": resolution_id,
		"stock_id": stock_id,
		"kind": stock_kind,
		"item_name": item_name,
		"price": price,
	}
	_purchase_history.append(purchase)
	var active_items: Array = _build_state.get("active_items", [])
	if stock_kind != "ember":
		active_items.append({
			"item_name": item_name,
			"node_resolution_id": resolution_id,
		})
	_build_state["active_items"] = active_items
	_sync_owner_chance_gems(_active_owner)
	var purchased_name := str(stock.get("display_name", item_name))
	var success_message := TowerAscentNodeModalLocalization.text(
		TowerAscentNodeModalLocalization.KEY_SHOP_PURCHASED,
		{"name": purchased_name}
	)
	_refresh_shop_modal(success_message)
	transaction_result["purchase"] = purchase.duplicate(true)
	transaction_result["shop_transaction_feedback"] = {
		"event_id": resolution_id,
		"kind": "purchase",
		"gold_delta": -price,
		"item_name": purchased_name,
	}
	transaction_result["message"] = success_message
	_play_tower_shop_trade_sound()
	_request_run_autosave(true, transaction_result)
	return transaction_result

func _get_or_create_shop_inventory() -> Dictionary:
	var floor_number := _current_shop_floor_number()
	var existing_index := _get_shop_inventory_entry_index()
	if existing_index >= 0:
		var existing := _generated_shop_inventory[existing_index].duplicate(true)
		var price_validation: Dictionary = _shop_inventory_builder.normalize_existing_inventory_prices(
			existing,
			floor_number
		)
		if not bool(price_validation.get("accepted", false)):
			existing["accepted"] = false
			existing["reason"] = str(price_validation.get(
				"reason",
				"shop_inventory_unavailable"
			))
			existing["missing_item_names"] = _string_array(
				price_validation.get("missing_item_names", [])
			)
			existing["stock"] = []
			_generated_shop_inventory[existing_index] = existing
			return _generated_shop_inventory[existing_index]
		_generated_shop_inventory[existing_index] = existing
		return _generated_shop_inventory[existing_index]
	var generated: Dictionary = _shop_inventory_builder.build_inventory(
		_current_node_id,
		_map_seed,
		_active_owner,
		_active_registry,
		floor_number
	)
	if not bool(generated.get("accepted", false)):
		if str(generated.get("reason", "")) == "missing_active_item_price":
			_generated_shop_inventory.append(generated)
			return _generated_shop_inventory.back()
		return {}
	_generated_shop_inventory.append(generated)
	return _generated_shop_inventory.back()


func _current_shop_floor_number() -> int:
	# Node floors are one-based for GRT-054. The graph node is authoritative;
	# revealed_floor is only a restore/legacy fallback when the node is absent.
	var current_node: Dictionary = _get_node(_current_node_id)
	var fallback_floor := 1
	if _run_state != null and _run_state.has_method("get_revealed_floor"):
		fallback_floor = maxi(1, int(_run_state.call("get_revealed_floor")))
	return maxi(
		1,
		int(current_node.get("segment_floor", current_node.get("floor", fallback_floor)))
	)

func _get_shop_inventory_entry() -> Dictionary:
	var entry_index := _get_shop_inventory_entry_index()
	if entry_index >= 0:
		return _generated_shop_inventory[entry_index]
	return {}


func _get_shop_inventory_entry_index() -> int:
	for inventory_index in range(_generated_shop_inventory.size()):
		if str(_generated_shop_inventory[inventory_index].get("node_id", "")) == _current_node_id:
			return inventory_index
	return -1

func _find_shop_stock_in_inventory(inventory: Dictionary, stock_id: String) -> Dictionary:
	for stock_value in inventory.get("stock", []):
		if stock_value is Dictionary and str((stock_value as Dictionary).get("stock_id", "")) == stock_id:
			return stock_value as Dictionary
	return {}

func _grant_shop_active_item(item_name: String) -> bool:
	var runtime := _get_registry_instance(_active_registry, "active_item_runtime")
	return (
		runtime != null
		and runtime.has_method("grant_item_to_slot")
		and bool(runtime.call("grant_item_to_slot", item_name, _active_owner, _active_registry, false))
	)

func _rollback_shop_active_item(item_name: String) -> void:
	var runtime := _get_registry_instance(_active_registry, "active_item_runtime")
	if runtime != null and runtime.has_method("debug_remove_item_from_slot"):
		runtime.call("debug_remove_item_from_slot", item_name, _active_owner, _active_registry)


func _execute_shop_sale(
	slot_index: int,
	requested_resolution_id: String = ""
) -> Dictionary:
	var owned_items := _build_shop_owned_items()
	if slot_index < 0 or slot_index >= owned_items.size():
		return {"accepted": false, "applied": false, "reason": "invalid_shop_sale_slot"}
	var choice: Dictionary = owned_items[slot_index]
	if choice.is_empty() or bool(choice.get("empty_slot", false)):
		return {"accepted": false, "applied": false, "reason": "empty_shop_sale_slot"}
	if not bool(choice.get("sellable", false)):
		var unavailable := str(choice.get("unsellable_reason", "shop_item_unsellable"))
		_refresh_shop_modal(unavailable)
		return {
			"accepted": false,
			"applied": false,
			"reason": "shop_item_unsellable",
			"message": unavailable,
		}
	var stored_item_value: Variant = choice.get("stored_item_data", {})
	if not (stored_item_value is Dictionary) or (stored_item_value as Dictionary).is_empty():
		return {"accepted": false, "applied": false, "reason": "shop_sale_item_invalid"}
	var stored_item := (stored_item_value as Dictionary).duplicate(true)
	var item_name := str(stored_item.get("name", "")).strip_edges()
	var original_price := TowerAscentTuning.get_shop_active_item_gold_price(item_name)
	if original_price < 0:
		var unavailable := "탑 상점 원가표가 없는 전용 아이템은 판매할 수 없습니다."
		_refresh_shop_modal(unavailable)
		return {
			"accepted": false,
			"applied": false,
			"reason": "shop_item_unsellable",
			"message": unavailable,
		}
	var active_item_runtime := _get_registry_instance(_active_registry, "active_item_runtime")
	if (
		active_item_runtime == null
		or not active_item_runtime.has_method("discard_active_slot")
		or not active_item_runtime.has_method("build_tower_inventory_snapshot")
		or not active_item_runtime.has_method("restore_tower_inventory_snapshot")
	):
		return {"accepted": false, "applied": false, "reason": "missing_shop_sale_runtime"}
	var inventory_snapshot_value: Variant = active_item_runtime.call(
		"build_tower_inventory_snapshot",
		_active_owner,
		_active_registry
	)
	if not (inventory_snapshot_value is Dictionary):
		return {"accepted": false, "applied": false, "reason": "shop_sale_snapshot_failed"}
	var inventory_snapshot := (inventory_snapshot_value as Dictionary).duplicate(true)
	var resolution_id := requested_resolution_id.strip_edges()
	if resolution_id.is_empty():
		resolution_id = _next_shop_sale_resolution_id(slot_index, stored_item)
	var sell_price := int(
		original_price * TowerAscentTuning.SHOP_ACTIVE_ITEM_SELL_PRICE_RATIO
	)
	var transaction_result: Dictionary = _node_action_transaction.apply_once(
		resolution_id,
		{},
		{"gold": sell_price},
		_run_state,
		_resolution_ids,
		Callable(self, "_discard_shop_sale_slot").bind(slot_index, stored_item),
		Callable(self, "_rollback_shop_sale_inventory").bind(inventory_snapshot)
	)
	if not bool(transaction_result.get("accepted", false)) or not bool(transaction_result.get("applied", false)):
		var rejected_message := (
			"선택한 슬롯의 아이템이 변경되어 판매를 취소했습니다."
			if str(transaction_result.get("reason", "")) == "effect_rejected"
			else str(transaction_result.get("reason", "판매 실패"))
		)
		transaction_result["message"] = rejected_message
		_refresh_shop_modal(rejected_message)
		return transaction_result
	_capture_active_item_build_state()
	var sold_name := str(
		_tower_shop_active_item_catalog.build_item_by_name(item_name).get(
			"display_name",
			item_name
		)
	)
	var success_message := "%s 판매 완료 · +%d 금화" % [sold_name, sell_price]
	_refresh_shop_modal(success_message)
	transaction_result["sale"] = {
		"slot_index": slot_index,
		"item_name": item_name,
		"original_price": original_price,
		"sell_price": sell_price,
		"node_resolution_id": resolution_id,
	}
	# Rebuild the sale-id projection after load just like purchase/training ids.
	# The existing extensible build payload carries the receipt through reentry.
	var sale_history: Array = _build_state.get("shop_sale_history", [])
	sale_history.append(transaction_result["sale"].duplicate(true))
	_build_state["shop_sale_history"] = sale_history
	transaction_result["shop_transaction_feedback"] = {
		"event_id": resolution_id,
		"kind": "sale",
		"gold_delta": sell_price,
		"item_name": sold_name,
	}
	transaction_result["message"] = success_message
	_play_tower_shop_trade_sound()
	_request_run_autosave(true, transaction_result)
	return transaction_result


func _discard_shop_sale_slot(slot_index: int, expected_item: Dictionary) -> bool:
	var active_slots_value: Variant = TowerShopOwnerState.owner_value(
		_active_owner,
		"active_item_slots",
		[]
	)
	if not (active_slots_value is Array):
		return false
	var active_slots := active_slots_value as Array
	if (
		slot_index < 0
		or slot_index >= active_slots.size()
		or not (active_slots[slot_index] is Dictionary)
		or active_slots[slot_index] != expected_item
	):
		return false
	var runtime := _get_registry_instance(_active_registry, "active_item_runtime")
	return bool(runtime.call(
		"discard_active_slot",
		slot_index,
		_active_owner,
		_active_registry
	))


func _rollback_shop_sale_inventory(snapshot: Dictionary) -> void:
	var runtime := _get_registry_instance(_active_registry, "active_item_runtime")
	if runtime != null and runtime.has_method("restore_tower_inventory_snapshot"):
		runtime.call(
			"restore_tower_inventory_snapshot",
			snapshot,
			_active_owner,
			_active_registry
		)


func _next_shop_sale_resolution_id(slot_index: int, item_data: Dictionary) -> String:
	var base_id := _make_resolution_id(
		_current_node_id,
		"shop_sale:%d:%d" % [slot_index, hash(item_data)]
	)
	var sequence := 1
	var candidate := "%s:%d" % [base_id, sequence]
	while _resolution_ids.has(candidate):
		sequence += 1
		candidate = "%s:%d" % [base_id, sequence]
	return candidate


func _refresh_shop_modal(status_text: String) -> void:
	_node_modal_state.set_actions(_build_shop_actions())
	_node_modal_state.set_shop_owned_items(_build_shop_owned_items())
	_node_modal_state.set_balances(_run_state.export_economy())
	_node_modal_state.set_status_text(status_text)
	if has_method("_prewarm_shop_trade_cells"):
		call("_prewarm_shop_trade_cells")


func _play_tower_shop_trade_sound() -> void:
	var game_audio := _get_registry_instance(_active_registry, "game_audio")
	if game_audio != null and game_audio.has_method("play_tower_shop_trade"):
		game_audio.call("play_tower_shop_trade")

func _build_training_actions() -> Array[Dictionary]:
	var offer := _get_or_create_training_offer()
	if offer.is_empty():
		return []
	var balances: Dictionary = _run_state.export_economy()
	var cost := _get_current_training_base_cost()
	var result: Array[Dictionary] = []
	for choice_value in offer.get("stat_choices", []):
		if choice_value is Dictionary:
			result.append(_build_training_action(
				"stat",
				choice_value as Dictionary,
				cost,
				balances
			))
	return result


func _get_current_training_success_count() -> int:
	var success_count := 0
	for record_value in _training_history:
		if (
			record_value is Dictionary
			and str((record_value as Dictionary).get("node_id", "")) == _current_node_id
		):
			success_count += 1
	return success_count


func _get_current_training_cost() -> int:
	return _get_effective_muhon_cost(_get_current_training_base_cost())


func _get_current_training_base_cost() -> int:
	var step_successes := maxi(
		1,
		TowerAscentTuning.TEMP_PHASE_C_TRAINING_STAT_COST_STEP_SUCCESSES
	)
	return (
		TowerAscentTuning.TEMP_PHASE_C_TRAINING_STAT_BASE_COST
		+ floori(float(_get_current_training_success_count()) / float(step_successes))
	)


# 노드 1회 제한은 **수납술 카드에만** 걸린다(사용자 2026-09-10). 같은 수련장의
# 다른 수련은 종전대로 무제한 반복이며, 비용 등차만 오른다. 판정 근거는 이 노드의
# 수련 이력에 수납술이 있는지 하나뿐이다 — "아무 수련 1회 + 오퍼에 수납술 존재"로
# 보면 무관한 카드까지 함께 잠긴다.
func _is_storage_training_used_at_current_node() -> bool:
	for record_value in _training_history:
		if not (record_value is Dictionary):
			continue
		var record: Dictionary = record_value
		if str(record.get("node_id", "")) != _current_node_id:
			continue
		if (
			str(record.get("choice_id", "")).strip_edges()
			== TowerTrainingTimingJudgmentPolicy.STORAGE_TRAINING_ID
		):
			return true
	return false


func _is_storage_choice_node_limited(choice_id: String) -> bool:
	return (
		choice_id.strip_edges() == TowerTrainingTimingJudgmentPolicy.STORAGE_TRAINING_ID
		and _is_storage_training_used_at_current_node()
	)


func _training_storage_node_limit_message() -> String:
	return TowerAscentNodeModalLocalization.text(
		TowerAscentNodeModalLocalization.KEY_TRAINING_STORAGE_NODE_LIMIT
	)

func _build_training_action(
	choice_kind: String,
	choice: Dictionary,
	cost: int,
	balances: Dictionary
) -> Dictionary:
	var base_cost := cost
	cost = _get_effective_muhon_cost(base_cost)
	var runtime_state := _get_registry_instance(_active_registry, "runtime_perk_state")
	var live_choice: Dictionary = _training_offer_builder.build_live_choice_projection(
		choice_kind,
		choice,
		runtime_state
	)
	var choice_id := str(live_choice.get(
		"id",
		live_choice.get("perk_id", "")
	)).strip_edges()
	var action_id := "training_%s:%s" % [choice_kind, choice_id]
	var affordable := int(balances.get("muhon", 0)) >= cost
	var storage_node_limited := _is_storage_choice_node_limited(choice_id)
	var at_maximum: bool = bool(_training_offer_builder.is_live_choice_at_maximum(
		choice_kind,
		live_choice,
		runtime_state,
		_active_registry
	))
	var enabled: bool = (
		not storage_node_limited
		and not at_maximum
		and affordable
	)
	live_choice["training_timing_luck_percent"] = (
		TowerTrainingTimingJudgmentPolicy.BASE_LUCK_PERCENT
	)
	if choice_id == TowerTrainingTimingJudgmentPolicy.STORAGE_TRAINING_ID:
		# Storage is the structural exception: critical grants two slots while
		# great and base results grant one, so disclose the split on the card.
		live_choice["bonus_badge_text"] = TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_TRAINING_STORAGE_BADGE
		)
	else:
		var maximum_effect := (
			_training_base_increment(live_choice)
			* TowerTrainingTimingJudgmentPolicy.CRITICAL_MULTIPLIER
		)
		live_choice["bonus_badge_text"] = TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_TRAINING_JUDGMENT_MAX_BADGE,
			{"effect": _format_training_value(maximum_effect, live_choice)}
		)
	var unavailable_reason := ""
	var disabled_reason := ""
	if storage_node_limited:
		disabled_reason = "training_storage_node_limit"
		unavailable_reason = _training_storage_node_limit_message()
	elif at_maximum:
		disabled_reason = "training_maximum_reached"
		unavailable_reason = _training_maximum_message(live_choice)
	elif not affordable:
		disabled_reason = "insufficient_muhon"
		unavailable_reason = TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_INSUFFICIENT_MUHON,
			{
				"required": cost,
				"shortfall": cost - int(balances.get("muhon", 0)),
			}
		)
	var display_name := str(live_choice.get("name", choice_id))
	return {
		"id": action_id,
		"label": TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_TRAINING_STAT_OPTION,
			{"name": display_name}
		),
		"cost_text": TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_COST_MUHON,
			{"amount": cost}
		),
		# Numeric twin of `cost_text`: renderers draw it as "<amount> <soul orb>".
		"cost_muhon": cost,
		"base_cost": base_cost,
		"muhon_cost_reduction": base_cost - cost,
		"cost": cost,
		"muhon_waived": false,
		"enabled": enabled,
		"disabled_reason": disabled_reason,
		"unavailable_reason": unavailable_reason,
		"payload": {
			"choice_kind": choice_kind,
			"choice_id": choice_id,
			"choice": live_choice,
			"presentation": {
				"target": display_name,
			},
		},
	}

func _begin_training_timing_action(
	action: Dictionary,
	requested_resolution_id: String = ""
) -> Dictionary:
	var action_id := str(action.get("id", "")).strip_edges()
	var prepared := _prepare_training_timing_action(action_id, requested_resolution_id)
	if not bool(prepared.get("prepared", false)):
		return prepared
	var roll_index := _training_timing_roll_count
	var target_roll := TowerTrainingTimingJudgmentPolicy.roll_target(
		_map_seed,
		_current_node_id,
		action_id,
		roll_index,
		float(prepared.get(
			"luck_percent",
			TowerTrainingTimingJudgmentPolicy.BASE_LUCK_PERCENT
		))
	)
	# Exactly one authoritative target sample belongs to one valid card
	# press/release. Presentation frames and presentation RNG never enter here.
	_training_timing_roll_count += int(target_roll.get("roll_count", 0))
	var pending := prepared.duplicate(true)
	pending["action"] = action.duplicate(true)
	pending["target_roll"] = target_roll.duplicate(true)
	pending["gameplay_rng_state_before"] = _gameplay_rng_state.duplicate(true)
	if not _node_modal_state.begin_training_timing(pending, target_roll):
		_training_timing_roll_count = roll_index
		return {
			"accepted": false,
			"prepared": false,
			"reason": "training_timing_presentation_unavailable",
		}
	_node_modal_state.set_status_text(TowerAscentNodeModalLocalization.text(
		TowerAscentNodeModalLocalization.KEY_TRAINING_TIMING_PROMPT
	))
	# Preserve the consumed target roll. Restore uses the existing safe card
	# screen; it never rewinds the roll counter or serializes a running timer.
	_request_run_autosave(_training_timing_roll_count != roll_index, {"accepted": true})
	return {
		"accepted": true,
		"prepared": true,
		"action_id": action_id,
		"node_resolution_id": str(prepared.get("node_resolution_id", "")),
		"target_roll_count": int(target_roll.get("roll_count", 0)),
		"target_position": float(target_roll.get("target_position", 0.5)),
		"training_timing_roll_count": _training_timing_roll_count,
	}


func _prepare_training_timing_action(
	action_id: String,
	requested_resolution_id: String = ""
) -> Dictionary:
	var parsed := _parse_training_action_id(action_id)
	if parsed.is_empty():
		return {
			"accepted": false,
			"prepared": false,
			"reason": "invalid_training_action",
		}
	var choice_kind := str(parsed.get("choice_kind", ""))
	var choice_id := str(parsed.get("choice_id", ""))
	var choice := _find_training_choice(choice_kind, choice_id)
	if choice.is_empty():
		return {
			"accepted": false,
			"prepared": false,
			"reason": "unknown_training_choice",
		}
	var requested_resolution := requested_resolution_id.strip_edges()
	if not requested_resolution.is_empty() and _resolution_ids.has(requested_resolution):
		return {
			"accepted": true,
			"prepared": false,
			"applied": false,
			"reason": "already_committed",
			"node_resolution_id": requested_resolution,
		}
	if _is_storage_choice_node_limited(choice_id):
		var storage_limit_message := _training_storage_node_limit_message()
		_refresh_training_modal(storage_limit_message)
		return {
			"accepted": false,
			"prepared": false,
			"reason": "training_storage_node_limit",
			"message": storage_limit_message,
		}
	var runtime_state := _get_registry_instance(_active_registry, "runtime_perk_state")
	var live_choice: Dictionary = _training_offer_builder.build_live_choice_projection(
		choice_kind,
		choice,
		runtime_state
	)
	if _training_offer_builder.is_live_choice_at_maximum(
		choice_kind,
		live_choice,
		runtime_state,
		_active_registry
	):
		var maximum_message := _training_maximum_message(live_choice)
		_refresh_training_modal(maximum_message)
		return {
			"accepted": false,
			"prepared": false,
			"reason": "training_maximum_reached",
			"message": maximum_message,
		}
	var base_cost := _get_current_training_base_cost()
	var resolution_id := requested_resolution
	if resolution_id.is_empty():
		resolution_id = _make_resolution_id(
			_current_node_id,
			"%s:%d" % [action_id, _training_history.size()]
		)
	var cost := _get_effective_muhon_cost(base_cost)
	var affordability: Dictionary = _run_state.can_afford({"muhon": cost})
	if not bool(affordability.get("accepted", false)):
		var insufficient_message := TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_INSUFFICIENT_MUHON,
			{
				"required": cost,
				"shortfall": int(affordability.get("shortfall", cost)),
			}
		)
		affordability["prepared"] = false
		affordability["message"] = insufficient_message
		_refresh_training_modal(insufficient_message)
		return affordability
	if _resolution_ids.has(resolution_id):
		return {
			"accepted": true,
			"prepared": false,
			"applied": false,
			"reason": "already_committed",
			"node_resolution_id": resolution_id,
		}
	return {
		"accepted": true,
		"prepared": true,
		"action_id": action_id,
		"choice_kind": choice_kind,
		"choice_id": choice_id,
		"node_resolution_id": resolution_id,
		"base_cost": base_cost,
		"cost": cost,
		"muhon_cost_reduction": base_cost - cost,
		"muhon_waived": false,
		"luck_percent": float(live_choice.get(
			"training_timing_luck_percent",
			TowerTrainingTimingJudgmentPolicy.BASE_LUCK_PERCENT
		)),
	}


func _execute_training_action(
	action_id: String,
	requested_resolution_id: String = "",
	judgment_result: Dictionary = {}
) -> Dictionary:
	var parsed := _parse_training_action_id(action_id)
	if parsed.is_empty():
		return {"accepted": false, "reason": "invalid_training_action"}
	var choice_kind := str(parsed.get("choice_kind", ""))
	var choice_id := str(parsed.get("choice_id", ""))
	var choice := _find_training_choice(choice_kind, choice_id)
	if choice.is_empty():
		return {"accepted": false, "reason": "unknown_training_choice"}
	var requested_resolution := requested_resolution_id.strip_edges()
	if not requested_resolution.is_empty() and _resolution_ids.has(requested_resolution):
		return {
			"accepted": true,
			"applied": false,
			"reason": "already_committed",
			"node_resolution_id": requested_resolution,
		}
	if _is_storage_choice_node_limited(choice_id):
		var storage_limit_message := _training_storage_node_limit_message()
		_refresh_training_modal(storage_limit_message)
		return {
			"accepted": false,
			"reason": "training_storage_node_limit",
			"message": storage_limit_message,
		}
	var runtime_state := _get_registry_instance(_active_registry, "runtime_perk_state")
	var live_choice: Dictionary = _training_offer_builder.build_live_choice_projection(
		choice_kind,
		choice,
		runtime_state
	)
	if _training_offer_builder.is_live_choice_at_maximum(
		choice_kind,
		live_choice,
		runtime_state,
		_active_registry
	):
		var maximum_message := _training_maximum_message(live_choice)
		_refresh_training_modal(maximum_message)
		return {
			"accepted": false,
			"reason": "training_maximum_reached",
			"message": maximum_message,
		}
	var base_cost := _get_current_training_base_cost()
	var listed_cost := _get_effective_muhon_cost(base_cost)
	var resolution_id := requested_resolution
	if resolution_id.is_empty():
		resolution_id = _make_resolution_id(
			_current_node_id,
			"%s:%d" % [action_id, _training_history.size()]
		)
	var listed_affordability: Dictionary = _run_state.can_afford({"muhon": listed_cost})
	if not bool(listed_affordability.get("accepted", false)):
		var insufficient_message := TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_INSUFFICIENT_MUHON,
			{
				"required": listed_cost,
				"shortfall": int(listed_affordability.get("shortfall", listed_cost)),
			}
		)
		listed_affordability["message"] = insufficient_message
		_refresh_training_modal(insufficient_message)
		return listed_affordability
	var waiver := _preview_samjaegaemun_muhon_waiver(
		_samjaegaemun_muhon_waiver_opportunity_id(resolution_id),
		resolution_id,
		listed_cost
	)
	var cost := int(waiver.get("effective_cost", listed_cost))
	var effect_receipt: Dictionary = {}
	var transaction_result: Dictionary = _node_action_transaction.apply_once(
		resolution_id,
		{"muhon": cost},
		{},
		_run_state,
		_resolution_ids,
		Callable(self, "_grant_training_choice").bind(
			live_choice,
			effect_receipt,
			judgment_result
		),
		Callable(self, "_rollback_training_choice")
	)
	var waiver_applied := (
		bool(waiver.get("waived", false))
		and bool(transaction_result.get("accepted", false))
		and bool(transaction_result.get("applied", false))
	)
	if (
		bool(transaction_result.get("accepted", false))
		and bool(transaction_result.get("applied", false))
	):
		waiver = _commit_samjaegaemun_muhon_waiver(waiver)
		waiver_applied = bool(waiver.get("waived", false))
	transaction_result["muhon_waived"] = waiver_applied
	transaction_result["muhon_waiver"] = waiver.duplicate(true)
	_pending_runtime_perk_rollback_snapshot.clear()
	if not bool(transaction_result.get("accepted", false)) or not bool(transaction_result.get("applied", false)):
		var failed_message := str(transaction_result.get("reason", "training_failed"))
		transaction_result["message"] = failed_message
		_refresh_training_modal(failed_message)
		return transaction_result
	var display_name := str(choice.get("name", choice_id))
	var record := {
		"node_id": _current_node_id,
		"node_resolution_id": resolution_id,
		"choice_kind": choice_kind,
		"choice_id": choice_id,
		"display_name": display_name,
		"base_cost": base_cost,
		"muhon_cost_reduction": base_cost - listed_cost,
		"cost": cost,
		"muhon_waived": waiver_applied,
		"muhon_waiver": waiver.duplicate(true),
		# Compatibility fields remain inert so old snapshots do not infer a
		# stackable random bonus after the timing game replaced it.
		"lucky_triggered": false,
		"lucky_roll_count": 0,
		"timing_judgment_kind": str(effect_receipt.get(
			"judgment_kind",
			TowerTrainingTimingJudgmentPolicy.JUDGMENT_BASE
		)),
		"timing_target_roll_count": int(judgment_result.get(
			"target_roll_count",
			0
		)),
		"effect_multiplier": float(effect_receipt.get("effect_multiplier", 1.0)),
	}
	_training_history.append(record)
	_capture_runtime_perk_build_state()
	var build_entries: Array = _build_state.get("training", [])
	build_entries.append(record.duplicate(true))
	_build_state["training"] = build_entries
	var success_message := _build_training_receipt_message(
		live_choice,
		effect_receipt,
		waiver
	)
	_notify_samjaegaemun_muhon_waiver(waiver, "training_choice")
	# The authoritative training commit has already crossed into runtime state.
	# Refresh the canonical character-info row projection now so the very next
	# draw frame shows the applied value instead of a one-frame stale receipt.
	_prepare_training_stats_panel()
	# The stat and balance commit is immediate, but the confirmed result copy is
	# owned by the staged strike and must not appear before the dummy reaction.
	_refresh_training_modal("")
	transaction_result["training"] = record.duplicate(true)
	transaction_result["message"] = success_message
	_request_run_autosave(true, transaction_result)
	return transaction_result

func _resolve_training_timing() -> Dictionary:
	return _run_save_action(Callable(self, "_resolve_training_timing_scoped")) as Dictionary


func _resolve_training_timing_scoped() -> Dictionary:
	var stopped: Dictionary = _node_modal_state.stop_training_timing()
	if not bool(stopped.get("accepted", false)):
		return stopped
	var pending_value: Variant = stopped.get("pending_action", {})
	var pending: Dictionary = (
		pending_value as Dictionary if pending_value is Dictionary else {}
	)
	var action_value: Variant = pending.get("action", {})
	var action: Dictionary = (
		action_value as Dictionary if action_value is Dictionary else {}
	)
	var action_id := str(pending.get("action_id", action.get("id", "")))
	var resolution_id := str(pending.get("node_resolution_id", ""))
	var result := _execute_training_action(action_id, resolution_id, stopped)
	result["timing_target_roll_count"] = int(stopped.get("target_roll_count", 0))
	result["timing_judgment_kind"] = str(stopped.get(
		"judgment_kind",
		TowerTrainingTimingJudgmentPolicy.JUDGMENT_BASE
	))
	result["gameplay_rng_unchanged"] = (
		_dictionary_copy(pending.get("gameplay_rng_state_before", {}))
		== _gameplay_rng_state
	)
	if not bool(result.get("accepted", false)) or not bool(result.get("applied", false)):
		if not action.is_empty():
			_node_modal_state.record_action_feedback(action, result)
		_node_modal_state.cancel_training_timing()
		return result
	var message := str(result.get("message", ""))
	if not action.is_empty():
		var silent_feedback := result.duplicate(true)
		silent_feedback["message"] = ""
		_node_modal_state.record_action_feedback(action, silent_feedback)
	if not _node_modal_state.begin_training_strike(
		str(result.get("timing_judgment_kind", "")),
		message
	):
		# The authoritative result is already committed, so a presentation failure
		# may only clean up the retained timing state; it must never roll back stats.
		_node_modal_state.cancel_training_timing()
		_node_modal_state.set_status_text(message)
	return result


func _cancel_training_timing() -> Dictionary:
	var result: Dictionary = _node_modal_state.cancel_training_timing()
	if bool(result.get("accepted", false)):
		_node_modal_state.set_status_text(TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_TRAINING_TIMING_CANCELLED
		))
	_request_run_autosave(bool(result.get("accepted", false)), result)
	return result


func _get_or_create_training_offer() -> Dictionary:
	var existing := _get_training_offer_entry()
	if not existing.is_empty():
		return existing
	var generated: Dictionary = _training_offer_builder.build_offer(
		_current_node_id,
		_map_seed,
		_active_owner,
		_active_registry,
		TowerAscentTrainingOfferBuilder.OFFER_KIND_TRAINING
	)
	if not bool(generated.get("accepted", false)):
		return {}
	_generated_training_offers.append(generated)
	return _generated_training_offers.back()

func _get_training_offer_entry() -> Dictionary:
	for offer_index in range(_generated_training_offers.size()):
		var offer: Dictionary = _generated_training_offers[offer_index]
		if str(offer.get("node_id", "")) != _current_node_id:
			continue
		if _training_offer_builder.is_current_training_offer(offer):
			return offer
		var migrated: Dictionary = _training_offer_builder.migrate_legacy_training_offer(
			offer
		)
		if not migrated.is_empty():
			_generated_training_offers[offer_index] = migrated
			return _generated_training_offers[offer_index]
	return {}

func _find_training_choice(choice_kind: String, choice_id: String) -> Dictionary:
	if choice_kind != "stat":
		return {}
	var offer := _get_or_create_training_offer()
	for choice_value in offer.get("stat_choices", []):
		if (
			choice_value is Dictionary
			and str((choice_value as Dictionary).get("id", (choice_value as Dictionary).get("perk_id", ""))) == choice_id
		):
			return choice_value as Dictionary
	return {}

func _parse_training_action_id(action_id: String) -> Dictionary:
	var prefix := "training_stat:"
	if action_id.begins_with(prefix):
		var choice_id := action_id.trim_prefix(prefix).strip_edges()
		if not choice_id.is_empty():
			return {"choice_kind": "stat", "choice_id": choice_id}
	return {}

func _grant_training_choice(
	choice: Dictionary,
	effect_receipt: Dictionary,
	judgment_result: Dictionary = {}
) -> bool:
	var runtime_state := _get_registry_instance(_active_registry, "runtime_perk_state")
	if runtime_state == null or not runtime_state.has_method("apply_choice"):
		return false
	var training_id := str(choice.get("id", "")).strip_edges()
	# Recheck the production final-consumer gate inside the transaction callback.
	# A stale card cannot commit after the visible timing judgment was stopped.
	if (
		runtime_state.has_method("is_physique_training_saturated")
		and bool(runtime_state.call(
			"is_physique_training_saturated",
			training_id,
			_active_registry
		))
	):
		return false
	_pending_runtime_perk_rollback_snapshot.clear()
	if runtime_state.has_method("build_unlock_save_snapshot"):
		var snapshot_value: Variant = runtime_state.call("build_unlock_save_snapshot")
		if snapshot_value is Dictionary:
			_pending_runtime_perk_rollback_snapshot = (snapshot_value as Dictionary).duplicate(true)
	var applied_choice := choice.duplicate(true)
	var judgment_kind := str(judgment_result.get(
		"judgment_kind",
		TowerTrainingTimingJudgmentPolicy.JUDGMENT_BASE
	))
	var effect_multiplier := TowerTrainingTimingJudgmentPolicy.applied_multiplier(
		training_id,
		judgment_kind
	)
	applied_choice["training_effect_multiplier"] = effect_multiplier
	if not bool(runtime_state.call(
		"apply_choice",
		applied_choice,
		_active_owner,
		_active_registry
	)):
		_rollback_training_choice()
		return false
	effect_receipt["judgment_kind"] = judgment_kind
	effect_receipt["effect_multiplier"] = effect_multiplier
	effect_receipt["base_value"] = _training_base_increment(choice)
	effect_receipt["applied_value"] = (
		float(effect_receipt.get("base_value", 0.0)) * effect_multiplier
	)
	return true

func _rollback_training_choice(gameplay_rng_snapshot: Dictionary = {}) -> void:
	if not gameplay_rng_snapshot.is_empty():
		_gameplay_rng_state = gameplay_rng_snapshot.duplicate(true)
	if _pending_runtime_perk_rollback_snapshot.is_empty():
		return
	var runtime_state := _get_registry_instance(_active_registry, "runtime_perk_state")
	if runtime_state != null and runtime_state.has_method("apply_unlock_save_snapshot"):
		runtime_state.call(
			"apply_unlock_save_snapshot",
			_pending_runtime_perk_rollback_snapshot,
			_active_owner,
			_active_registry
		)


func _training_maximum_message(choice: Dictionary) -> String:
	if str(choice.get("id", "")) == TowerTrainingTimingJudgmentPolicy.STORAGE_TRAINING_ID:
		var max_count := maxi(0, int(choice.get("training_max_count", 0)))
		var derived_level_text := "%d/%d" % [max_count, max_count]
		return str(choice.get("level_text", derived_level_text))
	return TowerAscentNodeModalLocalization.text(
		TowerAscentNodeModalLocalization.KEY_TRAINING_MAXIMUM
	)


func _training_base_increment(choice: Dictionary) -> float:
	return (
		float(choice.get("training_amount", 0.0))
		* float(choice.get("training_multiplier", 1.0))
	)


func _build_training_receipt_message(
	choice: Dictionary,
	effect_receipt: Dictionary,
	muhon_waiver: Dictionary = {}
) -> String:
	var applied_text := _format_training_value(
		float(effect_receipt.get("applied_value", 0.0)),
		choice
	)
	var judgment_kind := str(effect_receipt.get(
		"judgment_kind",
		TowerTrainingTimingJudgmentPolicy.JUDGMENT_BASE
	))
	var judgment_key := TowerAscentNodeModalLocalization.KEY_TRAINING_TIMING_BASE
	if judgment_kind == TowerTrainingTimingJudgmentPolicy.JUDGMENT_CRITICAL:
		judgment_key = TowerAscentNodeModalLocalization.KEY_TRAINING_TIMING_CRITICAL
	elif judgment_kind == TowerTrainingTimingJudgmentPolicy.JUDGMENT_GREAT:
		judgment_key = TowerAscentNodeModalLocalization.KEY_TRAINING_TIMING_GREAT
	# 감소형 수련(활주 재충전/후딜, 쿨타임)은 카드 누적 문구와 같은 방향으로
	# "-" 를 찍어야 한다. 템플릿에 "+" 를 박아 두면 "재충전 시간 +7.8%" 로 읽힌다.
	var result_text := TowerAscentNodeModalLocalization.text(
		TowerAscentNodeModalLocalization.KEY_TRAINING_TIMING_RESULT,
		{
			"judgment": TowerAscentNodeModalLocalization.text(judgment_key),
			"name": str(choice.get(
				"training_value_label",
				choice.get("name", choice.get("id", ""))
			)),
			"sign": "-" if bool(choice.get("training_reduction", false)) else "+",
			"applied": applied_text,
		}
	)
	if bool(muhon_waiver.get("waived", false)):
		return "%s\n%s" % [
			TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_SAMJAEGAEMUN_WAIVER_RECEIPT
			),
			result_text,
		]
	return result_text


func _format_training_value(value: float, choice: Dictionary) -> String:
	var number_text := (
		str(int(roundf(value)))
		if is_equal_approx(value, roundf(value))
		else "%.1f" % value
	)
	var unit := str(choice.get("training_unit", ""))
	if LanguageSettings.get_language() == LanguageSettings.LANGUAGE_KOREAN:
		unit = str(choice.get("training_unit_ko", unit))
	return "%s%s" % [number_text, unit]


func set_training_gameplay_rng_state_for_tests(value: Dictionary) -> void:
	_gameplay_rng_state = value.duplicate(true)


func get_training_gameplay_rng_state_for_tests() -> Dictionary:
	return _gameplay_rng_state.duplicate(true)


func get_training_timing_roll_count_for_tests() -> int:
	return _training_timing_roll_count


func set_training_timing_roll_count_for_tests(value: int) -> void:
	_training_timing_roll_count = maxi(0, value)

func _capture_runtime_perk_build_state() -> void:
	var runtime_state: Object = (
		_active_registry.get_cached_instance("runtime_perk_state")
		if _active_registry != null and _active_registry.has_method("get_cached_instance") else null
	)
	if runtime_state == null or not runtime_state.has_method("build_unlock_save_snapshot"):
		return
	var snapshot_value: Variant = runtime_state.call("build_unlock_save_snapshot")
	if snapshot_value is Dictionary:
		_build_state["runtime_perk_snapshot"] = (snapshot_value as Dictionary).duplicate(true)

func _restore_runtime_perk_build_state(owner: Object, registry: Object) -> bool:
	var snapshot_value: Variant = _build_state.get("runtime_perk_snapshot", {})
	if not (snapshot_value is Dictionary) or (snapshot_value as Dictionary).is_empty():
		return true
	var runtime_state := _get_registry_instance(registry, "runtime_perk_state")
	if runtime_state == null or not runtime_state.has_method("apply_unlock_save_snapshot"):
		return false
	var result_value: Variant = runtime_state.call(
		"apply_unlock_save_snapshot",
		snapshot_value as Dictionary,
		owner,
		registry
	)
	var restored := (
		result_value is Dictionary
		and bool((result_value as Dictionary).get("restored", false))
	)
	if restored and owner != null:
		if not runtime_state.has_method("_sync_owner"):
			return false
		runtime_state.call("_sync_owner", owner)
	return restored


func _capture_active_item_build_state() -> bool:
	var active_item_runtime := _get_registry_instance(
		_active_registry,
		"active_item_runtime"
	)
	if (
		active_item_runtime == null
		or not active_item_runtime.has_method("build_tower_inventory_snapshot")
	):
		return false
	var snapshot_value: Variant = active_item_runtime.call(
		"build_tower_inventory_snapshot",
		_active_owner,
		_active_registry
	)
	if not (snapshot_value is Dictionary) or (snapshot_value as Dictionary).is_empty():
		return false
	_build_state["active_item_inventory_snapshot"] = (
		snapshot_value as Dictionary
	).duplicate(true)
	return true


func _restore_active_item_build_state(owner: Object, registry: Object) -> bool:
	var snapshot_value: Variant = _build_state.get(
		"active_item_inventory_snapshot",
		{}
	)
	if not (snapshot_value is Dictionary) or (snapshot_value as Dictionary).is_empty():
		return true
	var active_item_runtime := _get_registry_instance(registry, "active_item_runtime")
	if (
		active_item_runtime == null
		or not active_item_runtime.has_method("restore_tower_inventory_snapshot")
	):
		return false
	var result_value: Variant = active_item_runtime.call(
		"restore_tower_inventory_snapshot",
		snapshot_value as Dictionary,
		owner,
		registry
	)
	return (
		result_value is Dictionary
		and bool((result_value as Dictionary).get("accepted", false))
		and bool((result_value as Dictionary).get("restored", false))
	)

func _refresh_training_modal(status_text: String) -> void:
	_node_modal_state.set_actions(_build_training_actions())
	_node_modal_state.set_balances(_run_state.export_economy())
	_node_modal_state.set_status_text(status_text)


func _prepare_training_stats_panel() -> Dictionary:
	if _node_modal_kind != "training" or _active_owner == null or _active_registry == null:
		return {"prepared": false, "row_count": 0}
	var renderer := _get_registry_instance(_active_registry, "runtime_perk_overlay_renderer")
	if renderer == null or not renderer.has_method("prepare_tower_training_stats_panel"):
		return {"prepared": false, "row_count": 0}
	var result: Variant = renderer.call(
		"prepare_tower_training_stats_panel",
		_active_owner,
		_active_registry
	)
	return result as Dictionary if result is Dictionary else {
		"prepared": false,
		"row_count": 0,
	}
