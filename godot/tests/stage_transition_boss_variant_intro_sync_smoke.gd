extends SceneTree

# 탑 노드 전환 시 이전 노드의 변형 보스가 공 생성 인트로 동안 그려지는 결함 씰.
#
# 결함 축: 스테이지 2/3 변형 보스 스킬 상태의 `active_variant` 는 `update()`
# 안에서만 오너의 `stage_boss_variant` 를 읽어 갱신된다. 인트로 동안은 update
# 가 돌지 않으므로 이전 노드의 하위 상태(아라크네 등)가 계속 선택되어 있고,
# 그 하위 상태의 `get_actor_draw_context()` 가 `"stage_boss_variant": VARIANT_ID`
# 를 실어 오너의 새 변형 값을 덮어쓴다 → 변형 렌더러가 이전 보스를 그린다.
#
# 이 씰은 결함이 끄는 축과 같은 축(오너 값 위에 하위 상태 컨텍스트를 merge 한
# 결과 키 값)을 노출한다. 전환 워크스텝 2 를 프로덕션 드라이버로 실제 구동한다.

const MatchEventDriver := preload("res://scripts/core/battle_scene_match_event_driver.gd")
const Stage2BossVariantSkillState := preload("res://scripts/stages/stage2/stage2_boss_variant_skill_state.gd")
const Stage3BossVariantSkillState := preload("res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd")

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var data: Dictionary = {}

	func _init(initial: Dictionary) -> void:
		data = initial.duplicate(true)

	func _get(property: StringName) -> Variant:
		return data.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		data[str(property)] = value
		return true

	func queue_redraw() -> void:
		pass


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary

	func _init(next_instances: Dictionary) -> void:
		instances = next_instances

	func get_instance(key: String) -> Object:
		return instances.get(key, null)


func _init() -> void:
	_verify_stage2_previous_variant_leaks_without_sync_then_transition_syncs()
	_verify_stage3_previous_variant_synced_on_transition()
	_verify_same_variant_and_empty_variant_paths()
	_verify_missing_state_is_tolerated()

	if _failures.is_empty():
		print("stage_transition_boss_variant_intro_sync_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


# 렌더러가 보는 것과 같은 축: 오너 변형 위에 하위 상태 draw 컨텍스트를 merge 한 값.
func _merged_variant(owner_variant: String, state: Object) -> String:
	var merged := {"stage_boss_variant": owner_variant}
	merged.merge(state.get_actor_draw_context(), true)
	return str(merged.get("stage_boss_variant", ""))


func _run_transition_step_2(owner: Object, registry: Object, next_stage: int) -> void:
	var driver: Object = MatchEventDriver.new()
	driver.set("_stage_transition_loading_work_step", 2)
	driver._run_stage_transition_loading_work_step(owner, registry, next_stage)


func _verify_stage2_previous_variant_leaks_without_sync_then_transition_syncs() -> void:
	var state: Object = Stage2BossVariantSkillState.new()
	# 이전 노드: 아라크네가 update 로 선택된 상태.
	state.update(1.0 / 60.0, {"current_stage": 2, "stage_boss_variant": "arachne", "boss_pos": Vector2(315.0, 25.0)}, {})
	_expect(str(state.active_variant) == "arachne", "precondition: previous node selected arachne")

	# 새 노드 진입: 오너는 이미 청린귀로 바뀌었지만 update 는 아직 돌지 않았다.
	# 결함 재현(반증 레그): 하위 상태 컨텍스트가 오너 값을 덮어쓴다.
	_expect(
		_merged_variant("cheongringwi", state) == "arachne",
		"counterproof: stale arachne sub-state overrides owner variant before sync (defect axis exposed)"
	)

	var owner := FakeOwner.new({"current_stage": 2, "stage_boss_variant": "cheongringwi"})
	var registry := FakeRegistry.new({"stage2_boss_skill_state": state})
	_run_transition_step_2(owner, registry, 2)

	_expect(str(state.active_variant) == "cheongringwi", "transition step 2 must select the owner's new variant")
	_expect(
		_merged_variant("cheongringwi", state) == "cheongringwi",
		"after transition the merged draw context must resolve to the owner's new variant"
	)


func _verify_stage3_previous_variant_synced_on_transition() -> void:
	var state: Object = Stage3BossVariantSkillState.new()
	state.update(1.0 / 60.0, {"current_stage": 3, "stage_boss_variant": "teddy_bear", "boss_pos": Vector2(315.0, 25.0)}, {})
	_expect(str(state.active_variant) == "teddy_bear", "precondition: previous node selected teddy_bear")
	_expect(
		_merged_variant("alice", state) == "teddy_bear",
		"counterproof(stage3): stale teddy_bear sub-state overrides owner variant before sync"
	)

	var owner := FakeOwner.new({"current_stage": 3, "stage_boss_variant": "alice"})
	var registry := FakeRegistry.new({"stage3_boss_skill_state": state})
	_run_transition_step_2(owner, registry, 3)

	_expect(str(state.active_variant) == "alice", "stage3 transition step 2 must select the owner's new variant")
	_expect(_merged_variant("alice", state) == "alice", "stage3 merged draw context must resolve to alice after transition")


func _verify_same_variant_and_empty_variant_paths() -> void:
	# 같은 변형 → 같은 변형: 유지.
	var state: Object = Stage2BossVariantSkillState.new()
	state.update(1.0 / 60.0, {"current_stage": 2, "stage_boss_variant": "arachne", "boss_pos": Vector2(315.0, 25.0)}, {})
	var owner := FakeOwner.new({"current_stage": 2, "stage_boss_variant": "arachne"})
	_run_transition_step_2(owner, FakeRegistry.new({"stage2_boss_skill_state": state}), 2)
	_expect(str(state.active_variant) == "arachne", "arachne -> arachne transition keeps arachne")

	# 빈 변형(캠페인 기본 진입) → 스테이지 기본 보스.
	var empty_owner := FakeOwner.new({"current_stage": 2, "stage_boss_variant": ""})
	_run_transition_step_2(empty_owner, FakeRegistry.new({"stage2_boss_skill_state": state}), 2)
	_expect(str(state.active_variant) == "cheongringwi", "empty owner variant resolves to the stage default boss")


func _verify_missing_state_is_tolerated() -> void:
	var owner := FakeOwner.new({"current_stage": 2, "stage_boss_variant": "cheongringwi"})
	_run_transition_step_2(owner, FakeRegistry.new({}), 2)
	_expect(true, "transition step 2 without variant states must not error")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
