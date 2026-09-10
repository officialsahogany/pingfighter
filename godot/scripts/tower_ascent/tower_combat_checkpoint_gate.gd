extends RefCounted

const Checkpoint := preload("res://scripts/tower_ascent/tower_combat_checkpoint.gd")
const ScoreCheckpoint := preload("res://scripts/tower_ascent/tower_combat_score_checkpoint.gd")
const Owners := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")
const CharacterContext := preload("res://scripts/characters/runtime_perk_character_context.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const ModalLifecycle := preload("res://scripts/tower_ascent/tower_combat_save_modal_lifecycle.gd")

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


func begin_entry(next_encounter: Dictionary) -> void:
	if _restoring: return
	encounter = next_encounter.duplicate(true)
	battle_attempt = Crypto.new().generate_random_bytes(16).hex_encode()
	sequence = 0
	_checkpoint.clear()
	_envelope.clear()
	_receipt = null
	_held_result = 0
	failure_reason = ""
	_released = false
	_continue_unsaved = false
	_set_wait_state("idle")


func accepted_score(flow: Object, owner: Node, registry: Object) -> bool:
	if not Flags.is_vertical_slice_enabled(): return false
	# Fixture owners cannot accidentally write the player's real slot.
	if owner == null or not owner.is_inside_tree() or owner.get_tree().current_scene != owner: return false
	if int(flow.get("_phase")) != 0: return false
	# S4 remains the owner of scripted-event COMBAT. Its victory/card completion
	# protocol is not promoted into S5 by the shared numeric COMBAT phase.
	if _event_combat_is_excluded(flow):
		failure_reason = "event_combat_checkpoint_out_of_scope"
		return false
	var run: Object = flow.get_ember_run_state()
	if run == null or run.get_run_id().is_empty(): return false
	_service = owner.get_tree().root.get_node_or_null("TowerRunSaveCoordinator")
	var selection := owner.get_tree().root.get_node_or_null("GameSelectionState")
	if _service == null or selection == null: return false
	_scene = owner
	_registry = registry
	_session = selection.get_selection()
	if encounter.is_empty():
		begin_entry({"stage": int(owner.get("current_stage")), "variant": str(_session.stage_boss_variant)})
	_capture_started = Time.get_ticks_usec()
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	flow.call("_capture_runtime_perk_build_state")
	var live: Dictionary = flow.export_snapshot()
	# The history is economic evidence; its old presentation clock is not.
	_clear_history_clocks(live)
	# Canonical node/gauntlet identity comes from the same-boundary graph, not
	# mutable menu selection or a previous battle's transition callback.
	var resolved := Checkpoint.resolve_encounter(live)
	if not resolved.is_empty() and not resolved.has("display_name"):
		resolved["display_name"] = encounter.get("display_name", "")
	encounter = resolved
	var score := ScoreCheckpoint.capture(registry.get_cached_instance("match_score_state"), registry.get_cached_instance("ember_run_life_state"), registry.get_cached_instance("round_flow_state"))
	var owners := Owners.capture(owner, registry, int(owner.get("current_stage")), CharacterContext.new().get_owner_character_type(owner))
	sequence += 1
	_checkpoint = {"version": Checkpoint.VERSION, "run_id": str(live.run_id), "node_id": str(live.current_node_id),
		"battle_attempt": battle_attempt, "generation": 0, "base_generation": 0, "base_sha256": "",
		"sequence": sequence, "encounter": encounter.duplicate(true), "live_snapshot": live,
		"score": score, "owners": owners, "complete": not encounter.is_empty() and not owners.is_empty() and not score.is_empty()}
	_receipt = null
	_envelope.clear()
	failure_reason = "" if _checkpoint.complete else "combat_required_owner_missing"
	_wait_started = Time.get_ticks_usec()
	_blocked_started_usec = 0
	_released = false
	_continue_unsaved = false
	_deadline_usec = _now_usec() + WAIT_BUDGET_USEC
	_set_wait_state("waiting")
	_try_submit()
	_capture_usec = Time.get_ticks_usec() - _capture_started
	return true


func filter_result(result: int) -> int:
	if _released: return 0
	if _checkpoint.is_empty(): return result
	if result != 0: _held_result = result
	if _continue_unsaved and _held_result != 0 and is_dirty():
		_released = true
		_set_wait_state("idle")
		print("TOWER_COMBAT_CONTINUE_UNSAVED sequence=%d dirty=%s durable=false" % [sequence, str(is_dirty())])
		return _held_result # Keep checkpoint, coordinator work and receipt unchanged.
	poll_wait()
	if _receipt == null or not _receipt.is_durable(): return 0
	if _held_result == 0: return 0
	var status: Dictionary = _receipt.get_status()
	var released := _held_result
	var gate_wait_usec := 0 if _blocked_started_usec == 0 else Time.get_ticks_usec() - _blocked_started_usec
	print("TOWER_COMBAT_DURABLE sequence=%d generation=%d capture_usec=%d score_to_release_usec=%d gate_added_wait_usec=%d result=%d" % [sequence, int(status.generation), _capture_usec, Time.get_ticks_usec() - _wait_started, gate_wait_usec, released])
	_checkpoint.clear()
	_held_result = 0
	_receipt = null
	_released = true
	_set_wait_state("idle")
	return released


func poll_wait() -> void:
	if _checkpoint.is_empty() or _restoring or _released: return
	if _receipt != null and _receipt.is_durable():
		_set_wait_state("idle")
		return
	if wait_state == "failed": return
	if _now_usec() >= _deadline_usec:
		if failure_reason.is_empty(): failure_reason = "combat_durable_timeout"
		_set_wait_state("failed")
		print("TOWER_COMBAT_SAVE_FAILED sequence=%d reason=%s budget_usec=%d dirty=%s" % [sequence, failure_reason, WAIT_BUDGET_USEC, str(is_dirty())])
		return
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
	return not _checkpoint.is_empty() and (_receipt == null or not _receipt.is_durable())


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


func detach_scene() -> void:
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
	if _envelope.is_empty():
		var durable: Dictionary = _service.get_durable_snapshot()
		var previous: Dictionary = durable.snapshot
		if previous.is_empty() or previous.get("run_id") != _checkpoint.run_id:
			failure_reason = "combat_durable_base_missing"
			return
		_envelope = Checkpoint.base_snapshot(previous)
		_clear_history_clocks(_envelope)
		_checkpoint.base_generation = int(previous.get("combat_checkpoint", {}).get("base_generation", durable.generation))
		_checkpoint.base_sha256 = Checkpoint.fingerprint(_envelope)
		_envelope["combat_checkpoint"] = _checkpoint.duplicate(true)
	var admission: Dictionary = _service.request_snapshot(_envelope, _session, _scene)
	if bool(admission.get("accepted", false)):
		_receipt = admission.completion
	else:
		failure_reason = str(admission.get("reason", "admission_failed"))


func prepare_restore(checkpoint: Dictionary) -> void:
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
