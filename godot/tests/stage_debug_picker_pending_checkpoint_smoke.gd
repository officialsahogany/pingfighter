extends SceneTree

# 저장 대기 중 F5 전환: 실 피커 입력(Enter) → _apply_selected_stage → 게이트 경로.
# 이전 자연 득점의 미승인 캡처가 남은 채 스테이지가 바뀌면 캡처는 어차피
# combat_capture_boundary_changed 로 무효화되므로, 오버라이드 표시 시점에 그 경계를
# 정리해 마감 뒤에도 낡은 "저장 실패" 면이 디버그 전투에 뜨지 않아야 한다
# (472743534 리뷰 재현, 실 슬롯 쓰기 없는 캡처 전용 코디네이터).

const Gate := preload("res://scripts/tower_ascent/tower_combat_checkpoint_gate.gd")
const Picker := preload("res://scripts/core/stage_debug_picker.gd")
const State := preload("res://scripts/core/battle_scene_state.gd")
const Score := preload("res://scripts/core/match_score_state.gd")
const Scoreboard := preload("res://scripts/hud/scoreboard_state.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")


class Owner:
	extends Node2D
	var values: Dictionary = State.DEFAULT_VALUES.duplicate(true)

	func _get(key: StringName) -> Variant:
		return values.get(str(key))

	func _set(key: StringName, value: Variant) -> bool:
		if not values.has(str(key)):
			return false
		values[str(key)] = value
		return true


class Run:
	extends RefCounted

	func get_run_id() -> String:
		return "picker-pending-run"


class Flow:
	extends RefCounted
	var _phase := 0
	var _current_node_id := "natural-node"
	var combat_checkpoint_gate := Gate.new()
	var run := Run.new()

	func get_ember_run_state() -> Object:
		return run

	func get_event_combat_state() -> Dictionary:
		return {}

	func get_combat_graph_revision() -> Vector2i:
		return Vector2i(1, 1)


class CaptureOnlyCoordinator:
	extends Node
	var queued := 0
	var cancelled := 0

	func queue_combat_capture(_gate: RefCounted, _owner: Node) -> bool:
		queued += 1
		return true

	func cancel_combat_capture(_gate: RefCounted) -> void:
		cancelled += 1


class PauseOwner:
	extends RefCounted

	func _capture_resume_pre_choice_velocity(_owner: Object) -> void:
		pass

	func pause_skill_cooldowns(_owner: Object, _registry: Object, _id: int) -> void:
		pass

	func resume_skill_cooldowns(_owner: Object, _registry: Object, _id: int) -> void:
		pass

	func has_skill_cooldown_pause() -> bool:
		return false

	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void:
		pass


class Registry:
	extends RefCounted
	var flow := Flow.new()
	var score := Score.new()
	var scoreboard := Scoreboard.new()
	var pause_owner := PauseOwner.new()
	# S10 inspects cached production owners before queuing capture. Keep picker
	# reset stubs separate; only capability lookup uses the prepared real registry.
	var capability_registry := preload("res://scripts/resources/gameplay_module_registry.gd").new()

	func get_instance(key: String) -> Object:
		match key:
			"tower_ascent_flow_owner":
				return flow
			"match_score_state":
				return score
			"scoreboard_state":
				return scoreboard
			"battle_scene_skill_tooltip_driver", "runtime_perk_state":
				return pause_owner
		return null

	func get_cached_instance(key: String) -> Object:
		if key in ["tower_ascent_flow_owner", "match_score_state", "scoreboard_state"]:
			return get_instance(key)
		return capability_registry.get_cached_instance(key)


var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	# 이 프로세스 안에서만 자동로드를 캡처 전용 코디네이터로 바꾼다(디스크 쓰기 없음).
	var original := root.get_node("TowerRunSaveCoordinator")
	root.remove_child(original)
	original.free()
	var service := CaptureOnlyCoordinator.new()
	service.name = "TowerRunSaveCoordinator"
	root.add_child(service)
	var owner := Owner.new()
	owner.set("current_stage", 1)
	root.add_child(owner)
	current_scene = owner
	var registry := Registry.new()
	var gate: RefCounted = registry.flow.combat_checkpoint_gate
	_expect(gate.prepare_owners(owner, registry.capability_registry), "prepare current production owners before natural capture")
	gate.begin_entry({"stage": 1, "variant": "dalji"})
	registry.score.force_score(1, 0)
	registry.scoreboard.start(1, 0, false, "player")
	_expect(gate.accepted_score(registry.flow, owner, registry), "natural score queues a capture")
	_expect(service.queued == 1 and gate.wait_state == "waiting" and gate.is_dirty(), "natural capture is pending (unadmitted) before F5")
	var deadline: int = int(gate.get("_deadline_usec"))

	var picker := Picker.new()
	picker.toggle(owner)
	picker.selected_index = picker._find_stage_index(2)
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	_expect(picker.handle_input(enter, owner, registry, Vector2(1280, 720)), "production picker accepts the new stage")
	_expect(owner.current_stage == 2 and gate.is_debug_combat_override(), "F5 changes stage and marks the gate")
	_expect(not gate.is_dirty() and gate.wait_state == "idle" and not bool(gate.get("_capture_required")), "F5 retires the pending natural boundary instead of leaving it armed")
	_expect(service.cancelled == 1, "retired capture is withdrawn from the coordinator")
	_expect(gate.failure_reason == "debug_combat_override", "retired boundary reports the debug override, not a stale capture reason")
	gate.set_clock_for_tests(deadline + 1)
	gate.poll_wait()
	_expect(gate.wait_state == "idle" and not gate.is_dirty(), "no stale failure surface after the retired score's deadline")
	_expect(gate.filter_result(1) == 1, "debug battle result passes the gate immediately")
	gate.set_clock_for_tests(-1)

	# 디버그 전투의 득점은 실 슬롯에 닿지 않는다.
	registry.score.force_score(2, 0)
	_expect(not gate.accepted_score(registry.flow, owner, registry) and gate.failure_reason == "debug_combat_override", "debug battle score is refused")
	_expect(service.queued == 1 and gate.wait_state == "idle", "refused debug score queues nothing")

	# 자연 전환이 오버라이드를 풀면 다시 체크포인트한다(역방향 대조).
	gate.begin_entry({"stage": 2, "variant": "molewang"})
	_expect(gate.prepare_owners(owner, registry.capability_registry), "prepare the next natural battle's production owners")
	_expect(not gate.is_debug_combat_override() and not gate.is_dirty() and gate.wait_state == "idle", "natural entry clears the override cleanly")
	_expect(gate.accepted_score(registry.flow, owner, registry) and service.queued == 2 and gate.wait_state == "waiting", "natural score after the override checkpoints again")
	gate.detach_scene()
	registry.capability_registry.clear_all()
	current_scene = null
	owner.free()
	print("F5_PENDING_CHECKS assertions=%d failures=%s" % [_checks, JSON.stringify(_failures)])
	if _failures.is_empty():
		print("stage_debug_picker_pending_checkpoint_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
