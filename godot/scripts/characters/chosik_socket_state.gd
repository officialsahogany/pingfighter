extends RefCounted

# 초식 소켓 강화의 판 단위 상태. 초식 id 별 {종파, 단, 완성 보상} 을 기록한다.
# 슬롯 번호로 저장하지 않는다(GRT-030: 초식 교체·정렬로 슬롯이 밀린다).
# 판이 끝나면 reset(), 이어하기는 export_state()/restore_state().

const ChosikSocketCatalog := preload("res://scripts/characters/chosik_socket_catalog.gd")

const SAVE_VERSION := 1
const REASON_UNSUPPORTED := "unsupported_skill"
const REASON_MAX_TIER := "max_tier"
const REASON_BRANCH_REQUIRED := "branch_required"
const REASON_INVALID_BRANCH := "invalid_branch"
const REASON_COMPLETION_PENDING := "completion_pending"

var _records: Dictionary = {}
var _revision := 0
var _owned_byproducts_cache: Array[String] = []
var _owned_byproducts_cache_revision := -1


func reset() -> void:
	if _records.is_empty():
		return
	_records.clear()
	_revision += 1


func get_revision() -> int:
	return _revision


func has_any_record() -> bool:
	return not _records.is_empty()


func get_tier(skill_id: String) -> int:
	var record: Dictionary = _records.get(skill_id, {})
	return ChosikSocketCatalog.clamp_tier(int(record.get("tier", ChosikSocketCatalog.MIN_TIER)))


func get_branch(skill_id: String) -> String:
	return str((_records.get(skill_id, {}) as Dictionary).get("branch", ""))


func has_branch(skill_id: String) -> bool:
	return not get_branch(skill_id).is_empty()


func is_max_tier(skill_id: String) -> bool:
	return get_tier(skill_id) >= ChosikSocketCatalog.MAX_TIER


func get_completion(skill_id: String) -> Dictionary:
	var record: Dictionary = _records.get(skill_id, {})
	var completion: Variant = record.get("completion", {})
	return (completion as Dictionary).duplicate(true) if completion is Dictionary else {}


func has_completion(skill_id: String) -> bool:
	return not str(get_completion(skill_id).get("id", "")).is_empty()


func needs_completion_choice(skill_id: String) -> bool:
	return is_max_tier(skill_id) and not has_completion(skill_id)


func get_completion_offer(skill_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var record: Dictionary = _records.get(skill_id, {})
	for value: Variant in record.get("completion_offer", []):
		if value is Dictionary:
			result.append((value as Dictionary).duplicate(true))
	return result


func get_next_cost(skill_id: String) -> int:
	if is_max_tier(skill_id):
		return -1
	return ChosikSocketCatalog.get_next_tier_cost(get_tier(skill_id))


# 다음 단으로 올릴 수 있는지(재화는 호출자가 따로 본다).
func check_advance(skill_id: String, branch: String = "") -> Dictionary:
	if not ChosikSocketCatalog.is_supported_skill(skill_id):
		return {"accepted": false, "reason": REASON_UNSUPPORTED}
	if is_max_tier(skill_id):
		return {"accepted": false, "reason": REASON_MAX_TIER}
	var current := get_tier(skill_id)
	var target_branch := get_branch(skill_id)
	if current == ChosikSocketCatalog.MIN_TIER:
		if branch.is_empty():
			return {"accepted": false, "reason": REASON_BRANCH_REQUIRED}
		if not ChosikSocketCatalog.is_valid_branch(skill_id, branch):
			return {"accepted": false, "reason": REASON_INVALID_BRANCH}
		target_branch = branch
	return {
		"accepted": true,
		"reason": "",
		"from_tier": current,
		"target_tier": current + 1,
		"branch": target_branch,
		"cost": ChosikSocketCatalog.get_cost_for_target_tier(current + 1),
	}


func advance(skill_id: String, branch: String = "") -> Dictionary:
	var check := check_advance(skill_id, branch)
	if not bool(check.get("accepted", false)):
		return check
	var record: Dictionary = (_records.get(skill_id, {}) as Dictionary).duplicate(true)
	record["branch"] = str(check.get("branch", ""))
	record["tier"] = int(check.get("target_tier", ChosikSocketCatalog.MIN_TIER))
	if not record.has("completion"):
		record["completion"] = {}
	_records[skill_id] = record
	_revision += 1
	return check


# 이전 단으로 되돌린다(구매 실패 복원 전용). 1단으로 돌아가면 종파도 비운다.
func revert_advance(skill_id: String, from_tier: int, from_branch: String) -> void:
	if not _records.has(skill_id):
		return
	var record: Dictionary = (_records[skill_id] as Dictionary).duplicate(true)
	record["tier"] = ChosikSocketCatalog.clamp_tier(from_tier)
	record["branch"] = from_branch if from_tier > ChosikSocketCatalog.MIN_TIER else ""
	record.erase("completion_offer")
	if from_tier <= ChosikSocketCatalog.MIN_TIER:
		_records.erase(skill_id)
	else:
		_records[skill_id] = record
	_revision += 1


func set_completion_offer(skill_id: String, cards: Array) -> void:
	if not _records.has(skill_id):
		return
	var sanitized: Array[Dictionary] = []
	for value: Variant in cards:
		if value is Dictionary:
			var card: Dictionary = value
			var kind := str(card.get("kind", ""))
			var id := str(card.get("id", "")).strip_edges()
			if id.is_empty() or not (kind in [ChosikSocketCatalog.COMPLETION_KIND_BYPRODUCT, ChosikSocketCatalog.COMPLETION_KIND_OPTION]):
				continue
			sanitized.append({"kind": kind, "id": id})
	var record: Dictionary = (_records[skill_id] as Dictionary).duplicate(true)
	record["completion_offer"] = sanitized
	_records[skill_id] = record
	_revision += 1


func choose_completion(skill_id: String, reward: Dictionary) -> bool:
	if not needs_completion_choice(skill_id):
		return false
	var kind := str(reward.get("kind", ""))
	var id := str(reward.get("id", "")).strip_edges()
	if id.is_empty():
		return false
	if kind == ChosikSocketCatalog.COMPLETION_KIND_OPTION and not ChosikSocketCatalog.is_option_id(id):
		return false
	if kind != ChosikSocketCatalog.COMPLETION_KIND_OPTION and kind != ChosikSocketCatalog.COMPLETION_KIND_BYPRODUCT:
		return false
	var offer := get_completion_offer(skill_id)
	if not offer.is_empty():
		var in_offer := false
		for card in offer:
			if str(card.get("kind", "")) == kind and str(card.get("id", "")) == id:
				in_offer = true
				break
		if not in_offer:
			return false
	var record: Dictionary = (_records[skill_id] as Dictionary).duplicate(true)
	record["completion"] = {"kind": kind, "id": id}
	record.erase("completion_offer")
	_records[skill_id] = record
	_revision += 1
	return true


# 호출자는 읽기 전용으로 쓴다(revision 이 같으면 같은 배열을 돌려준다).
func get_owned_completion_byproduct_ids() -> Array[String]:
	if _owned_byproducts_cache_revision == _revision:
		return _owned_byproducts_cache
	_owned_byproducts_cache = _collect_owned_completion_byproduct_ids()
	_owned_byproducts_cache_revision = _revision
	return _owned_byproducts_cache


func _collect_owned_completion_byproduct_ids() -> Array[String]:
	var owned: Array[String] = []
	for skill_id: Variant in _records.keys():
		var completion := get_completion(str(skill_id))
		if str(completion.get("kind", "")) == ChosikSocketCatalog.COMPLETION_KIND_BYPRODUCT:
			var id := str(completion.get("id", "")).strip_edges()
			if not id.is_empty() and not (id in owned):
				owned.append(id)
	return owned


func has_completion_option(skill_id: String, option_id: String) -> bool:
	var completion := get_completion(skill_id)
	return str(completion.get("kind", "")) == ChosikSocketCatalog.COMPLETION_KIND_OPTION and str(completion.get("id", "")) == option_id


func remove_skill(skill_id: String) -> void:
	if _records.erase(skill_id):
		_revision += 1


func get_display_snapshot(skill_id: String) -> Dictionary:
	var tier := get_tier(skill_id)
	return {
		"skill_id": skill_id,
		"supported": ChosikSocketCatalog.is_supported_skill(skill_id),
		"tier": tier,
		"branch": get_branch(skill_id),
		"filled_sockets": ChosikSocketCatalog.get_filled_socket_count(tier),
		"max_tier": tier >= ChosikSocketCatalog.MAX_TIER,
		"next_cost": get_next_cost(skill_id),
		"completion": get_completion(skill_id),
		"needs_completion_choice": needs_completion_choice(skill_id),
	}


func export_state() -> Dictionary:
	var records: Dictionary = {}
	for skill_id: Variant in _records.keys():
		records[str(skill_id)] = (_records[skill_id] as Dictionary).duplicate(true)
	return {"version": SAVE_VERSION, "records": records}


func restore_state(value: Variant) -> void:
	_records.clear()
	_revision += 1
	if not (value is Dictionary):
		return
	var data: Dictionary = value
	var records_value: Variant = data.get("records", {})
	if not (records_value is Dictionary):
		return
	var records: Dictionary = records_value
	for skill_value: Variant in records.keys():
		var skill_id := str(skill_value)
		if not ChosikSocketCatalog.SKILLS.has(skill_id):
			continue
		var raw_value: Variant = records[skill_value]
		if not (raw_value is Dictionary):
			continue
		var raw: Dictionary = raw_value
		var tier := ChosikSocketCatalog.clamp_tier(int(raw.get("tier", ChosikSocketCatalog.MIN_TIER)))
		var branch := str(raw.get("branch", ""))
		if tier <= ChosikSocketCatalog.MIN_TIER or not ChosikSocketCatalog.is_valid_branch(skill_id, branch):
			continue
		var record := {"tier": tier, "branch": branch, "completion": {}}
		var completion_value: Variant = raw.get("completion", {})
		if completion_value is Dictionary and tier >= ChosikSocketCatalog.MAX_TIER:
			var completion: Dictionary = completion_value
			var kind := str(completion.get("kind", ""))
			var id := str(completion.get("id", "")).strip_edges()
			var option_ok := kind == ChosikSocketCatalog.COMPLETION_KIND_OPTION and ChosikSocketCatalog.is_option_id(id)
			var byproduct_ok := kind == ChosikSocketCatalog.COMPLETION_KIND_BYPRODUCT and not id.is_empty()
			if option_ok or byproduct_ok:
				record["completion"] = {"kind": kind, "id": id}
		_records[skill_id] = record
		var offer_value: Variant = raw.get("completion_offer", [])
		if offer_value is Array and not (offer_value as Array).is_empty() and needs_completion_choice(skill_id):
			set_completion_offer(skill_id, offer_value)
