extends RefCounted

const Checkpoint := preload("res://scripts/tower_ascent/tower_combat_checkpoint.gd")
const ScoreCheckpoint := preload("res://scripts/tower_ascent/tower_combat_score_checkpoint.gd")
const Owners := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")
const CharacterContext := preload("res://scripts/characters/runtime_perk_character_context.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const ModalLifecycle := preload("res://scripts/tower_ascent/tower_combat_save_modal_lifecycle.gd")
const CaptureBudget := preload("res://scripts/tower_ascent/tower_combat_capture_budget.gd")
const FingerprintBudget := preload("res://scripts/tower_ascent/tower_combat_fingerprint_budget.gd")

signal wait_state_changed

# Includes the normal 1.75 s scoreboard hold. More than ten times the observed
# sub-second writer cost, without making a permanent disk failure a silent hang.
const WAIT_BUDGET_USEC := 10000000
const HISTORY_CLOCK_PATHS := ["ember_history", "run_state/ember_history"]

var wait_state := "idle"
var _deadline_usec := 0
var _released := false
var _continue_unsaved := false
var _clock_override_usec := -1
var encounter: Dictionary = {}
var battle_attempt := ""
var sequence := 0
var failure_reason := ""
var _checkpoint: Dictionary = {}
var _envelope: Dictionary = {}
var _receipt: RefCounted
var _service: Node
var _scene: Node
var _session: Dictionary = {}
var _held_result := 0
var _retry_after := 0
var _capture_started := 0
var _capture_usec := 0
var _wait_started := 0
var _blocked_started_usec := 0
var _restoring := false
var _registry: Object
var _failure_modal := ModalLifecycle.new()
var _capture_required := false
var _capture_flow: WeakRef
var _capture_run_id := ""
var _capture_node_id := ""
var _capture_stage := 0
var _capture_player := 0
var _capture_boss := 0
var _capture_step := 0
var _capture_image: CaptureBudget
var _graph_image: CaptureBudget
var _graph_cache: Dictionary = {}
var _graph_cache_run := ""
var _graph_cache_revision := Vector2i(-1, -1)
var _capture_graph_revision := Vector2i(-1, -1)
var _fingerprint: FingerprintBudget
var _live_image: Dictionary = {}
var _score_image: Dictionary = {}
var _owner_cursor: Dictionary = {}
var _graph_capture_count := 0
var _capture_restart := false
var _base_capture: Dictionary = {}
var _debug_combat_override := false
var _checkpoint_skipped := false
# Score-edge frame and first durable sighting. Next to score_to_release they tell
# a slow write, a frozen main thread and a scoreboard held by an overlay apart.
var _wait_started_frame := 0
var _durable_seen_usec := 0
var last_release_metrics: Dictionary = {}


func begin_entry(next_encounter: Dictionary) -> void:
	if _restoring: return
	_retire_boundary()
	encounter = next_encounter.duplicate(true)
	battle_attempt = Crypto.new().generate_random_bytes(16).hex_encode()
	sequence = 0
	_debug_combat_override = false


# 미저장 자연 경계를 정리한다: 미승인 캡처는 폐기하고(런의 진실은 마지막 내구
# 체크포인트), 이미 승인된 쓰기는 코디네이터에서 계속 돌되 이 게이트를 더 붙들지
# 않는다(코디네이터의 cancel_combat_capture 는 승인 전 등록만 취소한다).
func _retire_boundary() -> void:
	_cancel_capture()
	# F5 retires a skipped natural battle too; its own no-save policy takes over.
	_checkpoint_skipped = false
	_checkpoint.clear()
	_envelope.clear()
	_receipt = null
	_held_result = 0
	failure_reason = ""
	_released = false
	_continue_unsaved = false
	_set_wait_state("idle")


# F5 디버그 피커가 고른 전투는 런의 현재 노드 encounter 가 아니다. 그대로 캡처하면
# 같은 층에선 그래프 보스 정체성으로 기록되고 다른 층이면 combat_encounter 검증
# 실패로 저장 실패 모달이 뜬다 — 자연 전환의 begin_entry 가 해제할 때까지 이 게이트는
# 대기를 무장하지 않고 실 슬롯에서 분리된다. 피커는 스테이지·점수를 리셋하므로 진행
# 중이던 자연 득점 캡처는 다음 스텝에서 combat_capture_boundary_changed 로 무효화되는데,
# 대기만 남기면 디버그 전투 도중 낡은 실패면이 뜬다 — 표시 시점에 그 경계를 정리한다
# (복원 중이면 finish_restore 가 쓰는 체크포인트를 지키기 위해 플래그만 세운다).
func mark_debug_combat_override() -> void:
	_debug_combat_override = true
	if _restoring: return
	_retire_boundary()
	failure_reason = "debug_combat_override"


func is_debug_combat_override() -> bool:
	return _debug_combat_override


func accepted_score(flow: Object, owner: Node, registry: Object) -> bool:
	if not Flags.is_vertical_slice_enabled(): return false
	# Fixture owners cannot accidentally write the player's real slot.
	if owner == null or not owner.is_inside_tree() or owner.get_tree().current_scene != owner: return false
	if int(flow.get("_phase")) != 0: return false
	# F5 owns the no-save decision before S10 capability/skip admission.
	if _debug_combat_override:
		failure_reason = "debug_combat_override"
		# 직전 자연 득점이 내구 해제된 뒤라면 _released 가 남아 filter_result 가 이
		# 미저장 결과를 0 으로 잡아 서브가 열리지 않는다 — 통과시킨다.
		_released = false
		return false
	_scene = owner
	_registry = registry
	_capture_stage = int(owner.get("current_stage"))
	_released = false
	_held_result = 0
	if _checkpoint_skipped: return true
	# S4 remains the owner of scripted-event COMBAT. Its victory/card completion
	# protocol is not promoted into S5 by the shared numeric COMBAT phase.
	if _event_combat_is_excluded(flow):
		_skip_checkpoint("event_combat_checkpoint_out_of_scope")
		return false
	var run: Object = flow.get_ember_run_state()
	if run == null or run.get_run_id().is_empty(): return false
	_service = owner.get_tree().root.get_node_or_null("TowerRunSaveCoordinator")
	var selection := owner.get_tree().root.get_node_or_null("GameSelectionState")
	if _service == null or selection == null: return false
	_scene = owner
	_registry = registry
	# Inspect the existing manifest without creating missing gameplay owners or
	# capturing their data on the score edge. Capability is battle-local.
	var fields := Owners.schema(_capture_stage, CharacterContext.new().get_owner_character_type(owner))
	if fields.is_empty():
		_skip_checkpoint("combat_owner_schema_unavailable")
		return true
	for path: String in fields:
		if Owners.resolve(path, owner, registry) == null:
			_skip_checkpoint("combat_required_owner_missing:" + path)
			return true
	# Record identity/scalars only. The scoreboard is armed before returning;
	# live capture advances only while the scoreboard still holds this boundary.
	_capture_flow = weakref(flow)
	_capture_run_id = run.get_run_id()
	_capture_node_id = str(flow.get("_current_node_id"))
	_capture_stage = int(owner.get("current_stage"))
	var score: Object = registry.get_cached_instance("match_score_state")
	if score == null:
		_skip_checkpoint("combat_score_owner_missing")
		return true
	_capture_player = int(score.player_score)
	_capture_boss = int(score.boss_score)
	_capture_graph_revision = flow.get_combat_graph_revision()
	sequence += 1
	_capture_required = true
	_capture_step = 0
	_capture_usec = 0
	_capture_restart = true
	_held_result = 0
	failure_reason = ""
	_wait_started = Time.get_ticks_usec()
	_wait_started_frame = Engine.get_process_frames()
	_durable_seen_usec = 0
	_blocked_started_usec = 0
	_released = false
	_continue_unsaved = false
	_deadline_usec = _now_usec() + WAIT_BUDGET_USEC
	_set_wait_state("waiting")
	if not _service.queue_combat_capture(self, owner):
		cancel_deferred_capture("combat_capture_admission_closed")
	return true


func capture_deferred() -> void:
	advance_deferred_capture(true)


func advance_deferred_capture(for_shutdown: bool = false) -> bool:
	var started := Time.get_ticks_usec()
	var complete := _advance_deferred_capture(for_shutdown)
	_capture_usec += Time.get_ticks_usec() - started
	return complete


func _advance_deferred_capture(for_shutdown: bool) -> bool:
	# Each stage gets its own scoreboard-wait frame. Only private data is
	# traversed incrementally; the authoritative live image remains coherent.
	while _capture_required:
		if not _capture_boundary_valid(): return true
		var sample := _capture_perf_begin()
		var deadline := Time.get_ticks_usec() + CaptureBudget.FRAME_BUDGET_USEC
		if for_shutdown: deadline = 9223372036854775807
		match _capture_step:
			0:
				if _capture_restart:
					_graph_image = null
					_base_capture = {}
					_capture_restart = false
				if _graph_image == null:
					_capture_started = Time.get_ticks_usec()
					_capture_image = null
					_fingerprint = null
					if _graph_cache_run != _capture_run_id or _graph_cache_revision != _capture_graph_revision:
						_graph_image = CaptureBudget.new()
						_graph_capture_count += 1
						_graph_image.begin(_capture_flow.get_ref().get_combat_graph_view())
				if _graph_image != null:
					var complete := _graph_image.advance(deadline)
					_capture_perf_end("graph", sample)
					if not complete: return false
					if _graph_image.failed:
						cancel_deferred_capture("combat_graph_invalid")
						return true
					_graph_cache = _graph_image.take_snapshot()
					_graph_cache_run = _capture_run_id
					_graph_cache_revision = _capture_graph_revision
					_graph_image = null
				else:
					_capture_perf_end("graph_skip", sample)
				_capture_step = 1
			1:
				_capture_build()
				_capture_step = 2
			2:
				_live_image = _capture_flow.get_ref().export_snapshot(false, _graph_cache)
				_capture_perf_end("snapshot", sample)
				_capture_step = 3
			3:
				_capture_score_identity()
				if _checkpoint_skipped: return true
				_capture_step = 4
			4:
				if _owner_cursor.is_empty():
					_owner_cursor = Owners.begin_capture(_scene, _registry, _capture_stage, CharacterContext.new().get_owner_character_type(_scene))
				var complete := Owners.advance_capture(_owner_cursor, deadline)
				_capture_perf_end("owners", sample)
				if not complete: return false
				_capture_step = 5
			5:
				_capture_assemble()
				if not bool(_checkpoint.get("complete", false)):
					cancel_deferred_capture("combat_required_owner_missing")
					return true
				_capture_step = 6
			6:
				if _base_capture.is_empty(): _base_capture = _service.begin_durable_combat_base_capture()
				if _base_capture.run_id.is_empty() or _base_capture.run_id != _checkpoint.get("run_id"):
					_base_capture = {}
					_capture_perf_end("base_copy", sample)
					_skip_checkpoint("combat_durable_base_missing")
					return true
				var complete: bool = _base_capture.image.advance(deadline)
				if not complete:
					_capture_perf_end("base_copy", sample)
					return false
				if _base_capture.image.failed:
					_capture_perf_end("base_copy", sample)
					cancel_deferred_capture("combat_base_invalid")
					return true
				_envelope = _base_capture.image.take_snapshot()
				_clear_history_clocks(_envelope)
				_checkpoint.base_generation = int(_base_capture.generation)
				_base_capture = {}
				_fingerprint = FingerprintBudget.new()
				_fingerprint.begin(_envelope)
				_capture_perf_end("base_copy", sample)
				_capture_step = 7
			7:
				var complete := _fingerprint.advance(deadline)
				_capture_perf_end("fingerprint", sample)
				if not complete: return false
				if _fingerprint.failed:
					cancel_deferred_capture("combat_fingerprint_invalid")
					return true
				_checkpoint.base_sha256 = _fingerprint.digest
				_envelope["combat_checkpoint"] = _checkpoint
				_capture_image = CaptureBudget.new()
				_capture_image.begin(_envelope)
				_capture_step = 8
			8:
				var complete := _capture_image.advance(deadline)
				_capture_perf_end("admission_copy", sample)
				if not complete: return false
				if _capture_image.failed:
					cancel_deferred_capture("invalid_handoff")
					return true
				_capture_step = 9
			9:
				var admission: Dictionary = _service.request_prepared_snapshot(_capture_image, _session, _scene)
				_capture_perf_end("admission", sample)
				_capture_required = false
				_capture_image = null
				if bool(admission.get("accepted", false)):
					_receipt = admission.completion
				else:
					failure_reason = str(admission.get("reason", "admission_failed"))
					if failure_reason == "invalid_handoff": _skip_checkpoint(failure_reason)
				return true
		if not for_shutdown: return false
	return true


func _capture_boundary_valid() -> bool:
	if not _capture_required or _capture_flow == null: return false
	var flow: Object = _capture_flow.get_ref()
	if not is_instance_valid(flow) or not is_instance_valid(_scene) or not is_instance_valid(_registry):
		cancel_deferred_capture("combat_capture_owner_left")
		return false
	var run: Object = flow.get_ember_run_state()
	var score: Object = _registry.get_cached_instance("match_score_state")
	if (int(flow.get("_phase")) != 0 or run == null or run.get_run_id() != _capture_run_id
		or str(flow.get("_current_node_id")) != _capture_node_id
		or int(_scene.get("current_stage")) != _capture_stage
		or flow.get_combat_graph_revision() != _capture_graph_revision
		or score == null or int(score.player_score) != _capture_player or int(score.boss_score) != _capture_boss):
		cancel_deferred_capture("combat_capture_boundary_changed")
		return false
	var scoreboard: Object = _registry.get_cached_instance("scoreboard_state")
	if scoreboard == null or not scoreboard.is_active():
		cancel_deferred_capture("combat_capture_boundary_changed")
		return false
	return true


func _capture_build() -> void:
	if not _capture_required or _capture_flow == null: return
	var flow: Object = _capture_flow.get_ref()
	if not is_instance_valid(flow) or not is_instance_valid(_scene) or _registry == null:
		cancel_deferred_capture("combat_capture_owner_left")
		return
	var run: Object = flow.get_ember_run_state()
	var score_state: Object = _registry.get_cached_instance("match_score_state")
	if (int(flow.get("_phase")) != 0 or run == null or run.get_run_id() != _capture_run_id
		or str(flow.get("_current_node_id")) != _capture_node_id
		or int(_scene.get("current_stage")) != _capture_stage
		or int(score_state.player_score) != _capture_player or int(score_state.boss_score) != _capture_boss):
		cancel_deferred_capture("combat_capture_boundary_changed")
		return
	var owner := _scene
	var registry := _registry
	var sample := _capture_perf_begin()
	_session = owner.get_tree().root.get_node("GameSelectionState").get_selection()
	if encounter.is_empty():
		encounter = {"stage": _capture_stage, "variant": str(_session.stage_boss_variant)}
		battle_attempt = Crypto.new().generate_random_bytes(16).hex_encode()
	_capture_perf_end("identity", sample)
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	sample = _capture_perf_begin()
	flow.call("_capture_runtime_perk_build_state")
	_capture_perf_end("build", sample)
	_owner_cursor = {}


func _capture_score_identity() -> void:
	var sample := _capture_perf_begin()
	var live := _live_image
	# The history is economic evidence; its old presentation clock is not.
	_clear_history_clocks(live)
	# Canonical node/gauntlet identity comes from the same-boundary graph, not
	# mutable menu selection or a previous battle's transition callback.
	var resolved := Checkpoint.resolve_encounter(live)
	if not resolved.is_empty() and not resolved.has("display_name"):
		resolved["display_name"] = encounter.get("display_name", "")
	encounter = resolved
	if encounter.is_empty():
		_capture_perf_end("score_identity", sample)
		_skip_checkpoint("combat_encounter_unresolved")
		return
	if int(encounter.get("stage", 0)) != _capture_stage:
		_capture_perf_end("score_identity", sample)
		_skip_checkpoint("combat_encounter_stage_mismatch")
		return
	_score_image = ScoreCheckpoint.capture(_registry.get_cached_instance("match_score_state"), _registry.get_cached_instance("ember_run_life_state"), _registry.get_cached_instance("round_flow_state"))
	_capture_perf_end("score_identity", sample)


func _capture_assemble() -> void:
	var sample := _capture_perf_begin()
	var live := _live_image
	var score := _score_image
	var owners: Dictionary = {} if _owner_cursor.is_empty() or _owner_cursor.failed else _owner_cursor.result
	_checkpoint = {"version": Checkpoint.VERSION, "run_id": str(live.run_id), "node_id": str(live.current_node_id),
		"battle_attempt": battle_attempt, "generation": 0, "base_generation": 0, "base_sha256": "",
		"sequence": sequence, "encounter": encounter.duplicate(true), "live_snapshot": live,
		"score": score, "owners": owners, "complete": not encounter.is_empty() and not owners.is_empty() and not score.is_empty()}
	_receipt = null
	_envelope.clear()
	failure_reason = "" if _checkpoint.complete else "combat_required_owner_missing"
	_capture_perf_end("assemble", sample)


func get_capture_perf_logger() -> Object:
	return _registry.get_cached_instance("battle_perf_logger") if is_instance_valid(_registry) else null


func _capture_perf_begin() -> int:
	var logger := get_capture_perf_logger()
	return int(logger.begin_sample()) if logger != null else 0


func _capture_perf_end(step: String, started: int) -> void:
	var logger := get_capture_perf_logger()
	if logger != null: logger.finish_sample("process.frame.combat_capture." + step, started)


func cancel_deferred_capture(reason: String) -> void:
	if reason in ["combat_required_owner_missing", "combat_graph_invalid", "combat_base_invalid", "combat_fingerprint_invalid", "invalid_handoff"]:
		_skip_checkpoint(reason)
		return
	_capture_flow = null
	_capture_image = null
	_graph_image = null
	_fingerprint = null
	_owner_cursor = {}
	failure_reason = reason
	_base_capture = {}
	# Keep the local dirty barrier; cancellation is never durability. Reset or
	# explicit unsaved-continue remains responsible for retiring this gate.


func _skip_checkpoint(reason: String) -> void:
	if _checkpoint_skipped: return
	_checkpoint_skipped = true
	_cancel_capture()
	_checkpoint.clear()
	_envelope.clear()
	_receipt = null
	failure_reason = reason
	_continue_unsaved = false
	_set_wait_state("idle")
	var variant := str(encounter.get("variant", ""))
	if is_instance_valid(_scene) and _scene.is_inside_tree():
		var selection := _scene.get_tree().root.get_node_or_null("GameSelectionState")
		if selection != null: variant = str(selection.get_selection().get("stage_boss_variant", variant))
	print("TOWER_COMBAT_CHECKPOINT_SKIPPED reason=%s stage=%d variant=%s" % [reason, _capture_stage, variant])


func _cancel_capture() -> void:
	if is_instance_valid(_service): _service.cancel_combat_capture(self)
	_capture_flow = null
	_capture_image = null
	_graph_image = null
	_fingerprint = null
	_owner_cursor = {}
	_capture_required = false
	_base_capture = {}


func filter_result(result: int) -> int:
	if _released: return 0
	if _checkpoint_skipped: return _release_skipped_result(result)
	if not _capture_required and _checkpoint.is_empty(): return result
	if result != 0: _held_result = result
	if _continue_unsaved and _held_result != 0 and is_dirty():
		_released = true
		_set_wait_state("idle")
		print("TOWER_COMBAT_CONTINUE_UNSAVED sequence=%d dirty=%s durable=false" % [sequence, str(is_dirty())])
		return _held_result # Keep checkpoint, coordinator work and receipt unchanged.
	poll_wait()
	if _checkpoint_skipped: return _release_skipped_result(_held_result)
	if _capture_required: return 0
	if _receipt == null or not _receipt.is_durable(): return 0
	if _held_result == 0: return 0
	var status: Dictionary = _receipt.get_status()
	var released := _held_result
	var gate_wait_usec := 0 if _blocked_started_usec == 0 else Time.get_ticks_usec() - _blocked_started_usec
	_note_durable_seen()
	last_release_metrics = {"score_to_release_usec": Time.get_ticks_usec() - _wait_started,
		"durable_seen_usec": _durable_seen_usec, "frames": Engine.get_process_frames() - _wait_started_frame}
	print("TOWER_COMBAT_DURABLE sequence=%d generation=%d capture_usec=%d score_to_release_usec=%d gate_added_wait_usec=%d result=%d durable_seen_usec=%d frames=%d" % [sequence, int(status.generation), _capture_usec, int(last_release_metrics.score_to_release_usec), gate_wait_usec, released, _durable_seen_usec, int(last_release_metrics.frames)])
	_checkpoint.clear()
	_envelope.clear()
	_held_result = 0
	_receipt = null
	_released = true
	_set_wait_state("idle")
	return released


func _release_skipped_result(result: int) -> int:
	if result != 0: _released = true
	return result


func poll_wait() -> void:
	if (not _capture_required and _checkpoint.is_empty()) or _restoring or _released: return
	if _receipt != null and str(_receipt.get_status().state) == "rejected":
		_skip_checkpoint(str(_receipt.get_status().reason))
		return
	if not _capture_required and _receipt != null and _receipt.is_durable():
		_note_durable_seen()
		_set_wait_state("idle")
		return
	if wait_state == "failed": return
	if _now_usec() >= _deadline_usec:
		if failure_reason.is_empty(): failure_reason = "combat_durable_timeout"
		_set_wait_state("failed")
		print("TOWER_COMBAT_SAVE_FAILED sequence=%d reason=%s budget_usec=%d dirty=%s elapsed_usec=%d frames=%d" % [sequence, failure_reason, WAIT_BUDGET_USEC, str(is_dirty()), Time.get_ticks_usec() - _wait_started, Engine.get_process_frames() - _wait_started_frame])
		return
	if _capture_required: return # Polling cannot bypass the coordinator's frame fence.
	if _receipt == null: _try_submit()
	if _receipt == null: return
	var status: Dictionary = _receipt.get_status()
	if _held_result != 0 and _blocked_started_usec == 0: _blocked_started_usec = Time.get_ticks_usec()
	failure_reason = str(status.get("reason", ""))
	if str(status.state) == "retrying" and Time.get_ticks_msec() >= _retry_after:
		_retry_after = Time.get_ticks_msec() + 1000
		_service.retry()


func retry_wait() -> bool:
	if wait_state != "failed" or _released: return false
	_deadline_usec = _now_usec() + WAIT_BUDGET_USEC
	_set_wait_state("waiting")
	if _receipt != null and str(_receipt.get_status().state) in ["superseded", "cancelled"]:
		_receipt = null
	if _service != null and _receipt != null and not _receipt.is_durable(): _service.retry()
	return true


func continue_without_save() -> bool:
	if wait_state != "failed" or _released: return false
	_continue_unsaved = true
	# Never acknowledge durability or discard failed/pending coordinator work.
	_set_wait_state("idle")
	return true


func is_dirty() -> bool:
	return _capture_required or (not _checkpoint.is_empty() and (_receipt == null or not _receipt.is_durable()))


func _note_durable_seen() -> void:
	if _durable_seen_usec == 0: _durable_seen_usec = maxi(1, Time.get_ticks_usec() - _wait_started)


func _set_wait_state(value: String) -> void:
	if wait_state == value: return
	# This is a physical modal entry, not just a scoreboard/input hold. Reuse
	# Tower's cooldown/activation-clock, loop-audio and resume-safety contract.
	if value == "failed": _failure_modal.enter(_scene, _registry)
	else: release_failure_modal()
	wait_state = value
	wait_state_changed.emit()


func release_failure_modal() -> void:
	_failure_modal.leave() # Also called before flow reset and scene teardown.


func detach_scene(flush_pending: bool = false) -> void:
	if flush_pending and is_instance_valid(_service): _service.flush_combat_capture(self)
	_cancel_capture()
	release_failure_modal()
	_registry = null
	_scene = null


func _now_usec() -> int:
	return _clock_override_usec if _clock_override_usec >= 0 else Time.get_ticks_usec()


func set_clock_for_tests(usec: int) -> void:
	_clock_override_usec = usec


func _event_combat_is_excluded(flow: Object) -> bool:
	var combat: Dictionary = flow.get_event_combat_state()
	return not combat.is_empty() and str(combat.get("status", "")) != "resolved"


func _try_submit() -> void:
	if _checkpoint.is_empty() or not bool(_checkpoint.complete) or _service == null or _receipt != null: return
	# Retry admission uses the same frame fence and budget as the first attempt.
	# A failed writer with an existing receipt retries its already-private image.
	_capture_required = true
	_capture_step = 6
	_capture_image = null
	_base_capture = {}
	if not _service.queue_combat_capture(self, _scene):
		cancel_deferred_capture("combat_capture_admission_closed")


func prepare_restore(checkpoint: Dictionary) -> void:
	_cancel_capture()
	_checkpoint_skipped = false
	_restoring = true
	_checkpoint = checkpoint.duplicate(true)
	encounter = checkpoint.encounter.duplicate(true)
	battle_attempt = checkpoint.battle_attempt
	sequence = checkpoint.sequence
	_receipt = null
	_held_result = 0


func has_restore() -> bool:
	return _restoring


func finish_restore(flow: Object, owner: Object, registry: Object) -> bool:
	if not _restoring: return false
	# Match/stage setup has finished. Reinstall the same-boundary inventory/build,
	# then the stricter live owner image (charges, once receipts and RNG).
	if not flow.call("_restore_runtime_perk_build_state", owner, registry) or not flow.call("_restore_active_item_build_state", owner, registry):
		failure_reason = "combat_restore_build"
		return false
	if not Owners.restore(_checkpoint.owners, owner, registry):
		failure_reason = "combat_restore_owner"
		return false
	if not ScoreCheckpoint.restore(_checkpoint.score, registry.get_cached_instance("match_score_state"), registry.get_cached_instance("ember_run_life_state"), registry.get_cached_instance("round_flow_state"), registry.get_cached_instance("scoreboard_state"), flow.get_ember_run_state()):
		failure_reason = "combat_restore_score"
		return false
	# Owners.restore reinstalls the suspended personal guardian; reapply the
	# run's active guest only after that image has finished restoring.
	if flow.has_method("begin_guest_guardian_battle"):
		flow.begin_guest_guardian_battle(owner, registry)
	var guest_image: Dictionary = _checkpoint.owners.guardian.get("guest_runtime", {})
	if not guest_image.is_empty() and not preload("res://scripts/lingpet/lingpet_guest_companion_checkpoint.gd").restore(
		guest_image, registry.get_cached_instance("lingpet_egg_runtime"), owner, registry):
		failure_reason = "combat_restore_guest"
		return false
	_restoring = false
	registry.get_cached_instance("scoreboard_state").set("combat_checkpoint_gate", null)
	_checkpoint.clear() # Already durable on disk; do not create a new score event.
	return true


func prepare_owners(owner: Object, registry: Object) -> bool:
	return Owners.prepare(registry, int(owner.get("current_stage")), CharacterContext.new().get_owner_character_type(owner))


static func _clear_history_clocks(snapshot: Dictionary) -> void:
	# Only Ember presentation histories carry old process clocks. Other present
	# or future fields named msec retain their authoritative value.
	for path: String in HISTORY_CLOCK_PATHS:
		var value: Variant = snapshot
		for key: String in path.split("/"):
			value = value.get(key) if value is Dictionary else null
		if value is Array:
			for event: Variant in value:
				if event is Dictionary and event.has("msec"): event.msec = 0
