extends RefCounted

# 무공 첫 획득 1회 아이템 지급 (사용자 결정 2026-09-14).
# 과거 Z19 규칙(전투 노드마다 1개)에서 "처음 획득했을 때 1회"로 바뀌었다.
# - 획득 시점(레벨 사이드이펙트 훅)에 바로 지급한다.
# - 그 순간 지급할 수 없었던 무공(액티브 런타임 부재·인벤토리 만석)은
#   원장에 오르지 않으므로 다음 전투 인트로 종료 시점에서 다시 시도한다.
#   레벨업·라운드 재시작·재입장은 원장에 이미 오른 무공을 다시 주지 않는다.
# - 원장은 런 저장 스냅샷(`mugong_item_grants`)과 전투 체크포인트 v1 필드
#   `_processed_entries`/`_last_result` 로 왕복한다. 필드명은 체크포인트
#   호환 식별자라 그대로 두었고, 키만 옛 노드 키에서 perk_id 로 바뀌었다.
#   옛 이미지의 노드 키(`stage:N`, `tower:...`)는 정리 후 무시한다.

const MUGONG_ITEM_GRANTS := [
	{"perk_id": "master", "item_id": "wall"},
	{"perk_id": "neural_helmet", "item_id": "aipill"},
	{"perk_id": "reinforced_boomerang_gauntlet", "item_id": "boomerang"},
]
const SAVE_VERSION := 1
const TRIGGER_ACQUIRE := "acquire"
const TRIGGER_STAGE_INTRO := "stage_intro"
const TRIGGER_SAVE_RESTORE := "save_restore"

# perk_id -> {"item_id": String, "trigger": String}. 오른 무공은 런 안에서
# 다시 지급되지 않는다(교체로 잃었다가 재획득해도 동일).
var _processed_entries: Dictionary = {}
var _last_result: Dictionary = {}


func reset() -> void:
	_processed_entries.clear()
	_last_result.clear()


static func get_grant_item_id(perk_id: String) -> String:
	for grant_value: Variant in MUGONG_ITEM_GRANTS:
		var grant: Dictionary = grant_value
		if str(grant.get("perk_id", "")) == perk_id:
			return str(grant.get("item_id", ""))
	return ""


static func is_mapped_perk(perk_id: String) -> bool:
	return not get_grant_item_id(perk_id).is_empty()


func has_granted(perk_id: String) -> bool:
	return _processed_entries.has(perk_id)


# 레벨 사이드이펙트 훅. 매핑되지 않은 무공은 빈 결과로 조용히 빠진다.
func on_perk_level_applied(
	runtime_state: Object,
	owner: Object,
	registry: Object,
	perk_id: String
) -> Dictionary:
	var clean_id: String = perk_id.strip_edges()
	if not is_mapped_perk(clean_id):
		return {}
	return reconcile(runtime_state, owner, registry, TRIGGER_ACQUIRE, clean_id)


# 전투 인트로 종료 훅. 획득 시점에 미지급으로 남은 무공만 다시 시도한다.
func on_ball_spawn_intro_finished(
	runtime_state: Object,
	owner: Object,
	registry: Object
) -> Dictionary:
	return reconcile(runtime_state, owner, registry, TRIGGER_STAGE_INTRO)


func reconcile(
	runtime_state: Object,
	owner: Object,
	registry: Object,
	trigger: String,
	focus_perk_id: String = ""
) -> Dictionary:
	if runtime_state == null or owner == null or registry == null:
		return _remember_result(_build_result(trigger, false, "missing_context", focus_perk_id))
	_purge_legacy_entries()

	var result: Dictionary = _build_result(trigger, true, "processed", focus_perk_id)
	var pending_grants: Array[Dictionary] = []
	for grant_value: Variant in MUGONG_ITEM_GRANTS:
		var grant: Dictionary = grant_value
		var perk_id: String = str(grant.get("perk_id", ""))
		if _get_runtime_skill_level(runtime_state, perk_id) <= 0:
			continue
		(result["owned_perk_ids"] as Array).append(perk_id)
		if _processed_entries.has(perk_id):
			continue
		pending_grants.append(grant)
		(result["pending_perk_ids"] as Array).append(perk_id)

	if (result["owned_perk_ids"] as Array).is_empty():
		result["reason"] = "no_owned_mugong"
		return _remember_result(result)
	if pending_grants.is_empty():
		result["reason"] = "already_granted"
		return _remember_result(result)

	var active_item_runtime: Object = _get_instance(registry, "active_item_runtime")
	if active_item_runtime == null or not active_item_runtime.has_method("grant_item_to_slot"):
		result["reason"] = "active_item_runtime_unavailable"
		for grant: Dictionary in pending_grants:
			_record_skipped_grant(result, grant, "active_item_runtime_unavailable")
		return _remember_result(result)

	for grant: Dictionary in pending_grants:
		var perk_id: String = str(grant.get("perk_id", ""))
		var item_id: String = str(grant.get("item_id", ""))
		var granted: bool = bool(active_item_runtime.grant_item_to_slot(
			item_id,
			owner,
			registry,
			false
		))
		if granted:
			_processed_entries[perk_id] = {"item_id": item_id, "trigger": trigger}
			(result["granted_perk_ids"] as Array).append(perk_id)
			(result["granted_item_ids"] as Array).append(item_id)
			continue
		_record_skipped_grant(result, grant, "inventory_full_or_grant_rejected")
		push_warning(
			"[RuntimePerkMugongItemGrant] %s skipped %s -> %s: inventory full or grant rejected; retrying at the next battle intro."
			% [trigger, perk_id, item_id]
		)

	var granted_count: int = (result["granted_item_ids"] as Array).size()
	var skipped_count: int = (result["skipped_grants"] as Array).size()
	if skipped_count <= 0:
		result["reason"] = "granted"
	elif granted_count <= 0:
		result["reason"] = "grant_rejected"
	else:
		result["reason"] = "partially_granted"
	return _remember_result(result)


func build_save_snapshot() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"granted_perk_ids": _sorted_granted_perk_ids(),
	}


# 원장이 없는 옛 스냅샷은 빈 원장으로 복원된다: 보유 무공은 다음 조정
# 시점에서 1회 지급된다(옛 규칙에서 노드마다 받던 것을 한 번 더 받는 셈).
func apply_save_snapshot(snapshot: Dictionary) -> bool:
	_processed_entries.clear()
	_last_result.clear()
	var ids_value: Variant = snapshot.get("granted_perk_ids", null)
	if not (ids_value is Array):
		return false
	for id_value: Variant in ids_value:
		var perk_id: String = str(id_value).strip_edges()
		if not is_mapped_perk(perk_id):
			continue
		_processed_entries[perk_id] = {
			"item_id": get_grant_item_id(perk_id),
			"trigger": TRIGGER_SAVE_RESTORE,
		}
	return true


func get_snapshot() -> Dictionary:
	return {
		"granted_perk_ids": _sorted_granted_perk_ids(),
		"last_result": _last_result.duplicate(true),
	}


# 저장 와이어에는 형제 코덱과 같은 untyped Array 를 실어 보낸다.
func _sorted_granted_perk_ids() -> Array:
	var ids: Array = []
	for key_value: Variant in _processed_entries.keys():
		var perk_id: String = str(key_value)
		if is_mapped_perk(perk_id):
			ids.append(perk_id)
	ids.sort()
	return ids


# 옛 체크포인트 이미지는 노드 키(`stage:N`, `tower:...`)를 담는다. 그 키는
# 새 원장에서 의미가 없으므로 지우고, 보유 무공은 미지급으로 취급한다.
func _purge_legacy_entries() -> void:
	if _processed_entries.is_empty():
		return
	var legacy_keys: Array[String] = []
	for key_value: Variant in _processed_entries.keys():
		var key: String = str(key_value)
		if not is_mapped_perk(key):
			legacy_keys.append(key)
	for key: String in legacy_keys:
		_processed_entries.erase(key)


func _get_runtime_skill_level(runtime_state: Object, perk_id: String) -> int:
	if runtime_state == null or not runtime_state.has_method("get_runtime_skill_level"):
		return 0
	return maxi(0, int(runtime_state.call("get_runtime_skill_level", perk_id)))


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)


func _build_result(
	trigger: String,
	processed: bool,
	reason: String,
	focus_perk_id: String = ""
) -> Dictionary:
	return {
		"trigger": trigger,
		"perk_id": focus_perk_id,
		"processed": processed,
		"reason": reason,
		"owned_perk_ids": [],
		"pending_perk_ids": [],
		"granted_perk_ids": [],
		"granted_item_ids": [],
		"skipped_grants": [],
	}


func _record_skipped_grant(result: Dictionary, grant: Dictionary, reason: String) -> void:
	(result["skipped_grants"] as Array).append({
		"perk_id": str(grant.get("perk_id", "")),
		"item_id": str(grant.get("item_id", "")),
		"reason": reason,
	})


func _remember_result(result: Dictionary) -> Dictionary:
	_last_result = result.duplicate(true)
	return _last_result.duplicate(true)
