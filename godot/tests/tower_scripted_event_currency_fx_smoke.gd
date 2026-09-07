extends SceneTree

const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")

# expect-zero-object-leaks
# Acceptance belongs to run_smoke_tests.ps1 after engine shutdown, not the seal.

const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const FlareCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const ShockwaveCache := preload("res://scripts/effects/impact_shockwave_texture_cache.gd")

var _failures: Array[String] = []
var _checks := 0
var _retired_playbacks: Array[WeakRef] = []

class Owner:
	extends Node2D
	var stage1_boss_variant := "dalji"
	var selected_character_type := "smasher"
	var current_stage := 4
	var active_item_slots: Array = []
	var runtime_perk_levels: Dictionary = {}
	var special_gauge := 0.0
	var special_gauge_max := 640.0
	var chance_gems_count := 0
	var chance_gems_max := 0
	func request_battle_redraw() -> void:
		queue_redraw()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	var invalid := _descriptor("unknown")
	_expect(not bool(Catalog.validate_descriptor(invalid).get("accepted", true)), "schema RED: unknown currency kind must reject")
	var duplicate_amount := _descriptor("spend")
	duplicate_amount["final_options"][0]["effect"]["presentation"]["currency_fx"]["amount"] = 7
	_expect(not bool(Catalog.validate_descriptor(duplicate_amount).get("accepted", true)), "schema RED: duplicate amount must reject")
	var owner := Owner.new()
	root.add_child(owner)
	var flow := Flow.new()
	_expect(flow.prepare_vertical_slice_combat(owner, {"run_id": "currency-fx", "map_seed": 2105}), "production Tower entry must prepare")
	var ready: Dictionary = flow.get_scripted_event_currency_fx_status()
	_expect(bool(ready.get("host_present", false)) and bool(ready.get("prepared", false)), "production entry must create and warm a real host")
	_expect(bool(ready.get("audio_ready", false)), "existing trade WAV must be warmed as a non-looping stream")
	var resources_before := _resource_ids(flow)
	var rng_before: Dictionary = flow.get("_gameplay_rng_state").duplicate(true)
	var run_state: Object = flow.get("_run_state")
	run_state.apply_economy_transaction({}, {"gold": 100})
	for kind in ["spend", "gain"]:
		var node_id := "currency-%s" % kind
		_install_event(flow, _descriptor(kind), node_id)
		var before_gold := int(run_state.export_economy().get("gold", 0))
		var result: Dictionary = flow.execute_node_action("scripted_event:taiji_elder:accept", node_id)
		_expect(bool(result.get("applied", false)), "production %s action must commit" % kind)
		var status: Dictionary = flow.get_scripted_event_currency_fx_status()
		_expect(bool(status.get("playing", false)) and str(status.get("kind", "")) == kind, "production action caller must play %s" % kind)
		_expect(bool(status.get("audio_playing", false)), "currency action must start the actual warmed one-shot player")
		_remember_playback(flow)
		var shared: Dictionary = status.get("shared", {})
		_expect(bool(shared.get("burst_tween_active", false)) and bool(shared.get("particle_emitting", false)), "the shared Plaza burst and particles must run")
		var expected_delta := -7 if kind == "spend" else 11
		_expect(int(run_state.export_economy().get("gold", 0)) == before_gold + expected_delta, "amount must come only from the transaction")
		_expect(resources_before == _resource_ids(flow) and int(status.get("prepare_count", 0)) == 1, "first playback must reuse every warmed texture, material, and audio stream")
		var node: Object = flow.get("_scripted_event_node")
		_expect(not str(node.export_state()).contains("currency_fx") and not str(node.get_history()).contains("currency_fx"), "one-shot presentation must never persist or replay from history")
		var plays := int(status.get("play_count", 0))
		flow.call("_execute_scripted_event_action", "scripted_event:taiji_elder:accept", node_id)
		_expect(int(flow.get_scripted_event_currency_fx_status().get("play_count", 0)) == plays, "duplicate resolution must not replay FX/audio")
		var modal: Object = flow.get("_node_modal_state")
		modal.close()
		_assert_stopped(flow, "modal_close")
	var played := int(flow.get_scripted_event_currency_fx_status().get("play_count", 0))
	var removed := _descriptor("spend")
	removed["final_options"][0]["effect"]["presentation"].erase("currency_fx")
	_install_event(flow, removed, "removed-channel")
	flow.execute_node_action("scripted_event:taiji_elder:accept", "removed-channel")
	_expect(int(flow.get_scripted_event_currency_fx_status().get("play_count", 0)) == played, "removed-channel reverse leg must produce no FX or sound")
	var no_cost := _descriptor("spend")
	no_cost["final_options"][0]["cost"] = {}
	_install_event(flow, no_cost, "no-cost")
	flow.execute_node_action("scripted_event:taiji_elder:accept", "no-cost")
	_expect(int(flow.get_scripted_event_currency_fx_status().get("play_count", 0)) == played, "zero-delta transactions must not emit a spend cue")
	var unaffordable := _descriptor("spend")
	unaffordable["final_options"][0]["cost"] = {"gold": 999999}
	_install_event(flow, unaffordable, "insufficient")
	var denied: Dictionary = flow.execute_node_action("scripted_event:taiji_elder:accept", "insufficient")
	_expect(not bool(denied.get("applied", false)) and int(flow.get_scripted_event_currency_fx_status().get("play_count", 0)) == played, "a failed transaction must never play FX or audio")
	_install_event(flow, _descriptor("gain"), "node-leave")
	flow.execute_node_action("scripted_event:taiji_elder:accept", "node-leave")
	_remember_playback(flow)
	_expect(flow.get("_gameplay_rng_state") == rng_before, "FX and one-shot audio must not advance authoritative gameplay RNG")
	var host: Object = flow.get("_scripted_event_currency_host")
	host.call("_process", 0.7)
	_assert_stopped(flow, "finite_lifetime")
	_install_event(flow, _descriptor("gain"), "node-leave-active")
	flow.execute_node_action("scripted_event:taiji_elder:accept", "node-leave-active")
	_remember_playback(flow)
	flow.call("_enter_route_aim", true)
	_assert_stopped(flow, "node_leave")
	await _verify_release_roundtrip(flow)
	_install_event(flow, _descriptor("gain"), "run-exit-active")
	flow.execute_node_action("scripted_event:taiji_elder:accept", "run-exit-active")
	_remember_playback(flow)
	flow.call("_finish_vertical_slice")
	_expect(not bool(flow.get_scripted_event_currency_fx_status().get("host_present", true)) and host.get("_audio") == null and host.get("_shared") == null, "run exit must release the live host's children and stream before queued deletion")
	await process_frame
	_expect(owner.get_child_count() == 0, "detached CanvasLayer and host must be freed on exit")
	owner.queue_free()
	host = null
	run_state = null
	flow = null
	await process_frame
	await _drain_retired_playbacks()
	Flags.debug_clear_vertical_slice_override()
	call_deferred("_finish")


func _finish() -> void:
	if _failures.is_empty():
		print("tower_scripted_event_currency_fx_seal: schema_red=2 production_entry=1 production_caller=1 spend=1 gain=1 audio_one_shot=1 modal_cleanup=1 node_cleanup=1 run_release=1 prewarm_resource_identity=1 first_play_prepare_delta=0 duplicate_red=1 removed_channel_red=1 zero_delta_red=1 transient_snapshot=1")
		print("tower_scripted_event_currency_fx_checks: %d" % _checks)
		print("tower_scripted_event_currency_fx_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_release_roundtrip(flow: Object) -> void:
	var host: Node = flow.get("_scripted_event_currency_host")
	# Exercise replacement without a modal-close stop, then stop -> replay and
	# the finite-duration path. Keep only weak handles to real engine playbacks.
	for kind in ["spend", "gain", "spend", "gain"]:
		_expect(bool(host.call("play_change", kind)), "warmed host must support repeated playback")
		_remember_playback(flow)
		host.call("prepare")
		_expect(host.get_child_count() == 2, "idempotent prepare must keep exactly two warmed children")
	await _drain_retired_playbacks(1)
	host.call("stop")
	_assert_stopped(flow, "repeated_play_stop")
	await _drain_retired_playbacks()
	_expect(bool(host.call("play_change", "gain")), "stop must preserve replay readiness")
	_remember_playback(flow)
	host.call("_process", 0.7)
	await _drain_retired_playbacks()
	for exit_tree_leg in [false, true]:
		var audio_player: AudioStreamPlayer = host.get("_audio")
		var old_audio_id := audio_player.get_instance_id()
		var old_shared_id := (host.get("_shared") as Node).get_instance_id()
		var prepare_count := int(host.get("_prepare_count"))
		_expect(bool(host.call("play_change", "gain")), "release roundtrip must start while audio is active")
		_remember_playback(flow)
		var parent := host.get_parent()
		if exit_tree_leg:
			parent.remove_child(host)
		else:
			host.call("release")
		_expect(audio_player.stream == null and host.get("_audio") == null and host.get("_shared") == null and host.get_child_count() == 0, "release must disconnect the stream and remove warmed children before reprepare")
		host.call("release")
		if exit_tree_leg:
			parent.add_child(host)
		# Reprepare in the same frame, while the old children await queue_free.
		host.call("prepare")
		_expect(host.get_child_count() == 2 and int(host.get("_prepare_count")) == prepare_count + 1, "release -> prepare must create one fresh child pair")
		_expect((host.get("_audio") as Node).get_instance_id() != old_audio_id and (host.get("_shared") as Node).get_instance_id() != old_shared_id, "reprepare must not reuse retired children")
		_expect(bool(flow.get_scripted_event_currency_fx_status().get("audio_ready", false)), "reprepare must restore warmed trade audio")
		await process_frame
		await _drain_retired_playbacks()
	print("currency_fx_lifecycle: replacement, stop-replay, finite-expiry, release-prepare, exit-tree-prepare exercised")


func _remember_playback(flow: Object) -> void:
	var host: Object = flow.get("_scripted_event_currency_host")
	var audio_player: AudioStreamPlayer = host.get("_audio")
	if audio_player.has_stream_playback():
		_retired_playbacks.append(weakref(audio_player.get_stream_playback()))


func _drain_retired_playbacks(active_tail: int = 0) -> void:
	# stop() clears the player's references immediately, but AudioServer retires
	# playback/bus records after mixing and a main-thread update. Headless frame
	# counts alone do not provide that real-time boundary. Bound the wait and
	# inspect the actual weak references; never hide a retained playback on quit.
	var deadline := Time.get_ticks_msec() + 1000
	while Time.get_ticks_msec() < deadline:
		var retired := true
		for index in range(_retired_playbacks.size() - active_tail):
			if _retired_playbacks[index].get_ref() != null:
				retired = false
		if retired:
			return
		await process_frame
		OS.delay_msec(1)
	_expect(false, "AudioServer retained stopped trade playback beyond the drain deadline")


func _descriptor(kind: String) -> Dictionary:
	var descriptor := EventFixture.descriptor()
	descriptor["phases"] = []
	var option: Dictionary = descriptor["final_options"][0]
	option["cost"] = {"gold": 7} if kind == "spend" else {}
	option["effect"] = {"rewards": {"gold": 11} if kind == "gain" else {}, "presentation": {"currency_fx": {"kind": kind}}}
	return descriptor


func _install_event(flow: Object, descriptor: Dictionary, node_id: String) -> void:
	var node := EventNode.new(Catalog.new({"taiji_elder": descriptor}))
	var snapshot: Dictionary = node.begin_visit("taiji_elder", node_id, 2105, null, null, {}, {"kind": "none"})
	flow.set("_scripted_event_node", node)
	flow.set("_current_node_id", node_id)
	flow.set("_node_modal_kind", "scripted_event")
	flow.set("_phase", Flow.PHASE_NODE_MODAL)
	flow.set("_active", true)
	var modal: Object = flow.get("_node_modal_state")
	modal.open(node_id, "scripted_event", {}, node.build_actions(node_id))
	modal.configure_scripted_event_presentation(snapshot)
	modal.restore_scripted_event_presentation_state({"phase": "decision", "dialogue_scope": "", "route_ready": false})


func _resource_ids(flow: Object) -> Array:
	var host: Object = flow.get("_scripted_event_currency_host")
	if host == null:
		return []
	var audio_player: AudioStreamPlayer = host.get("_audio")
	return [
		FlareCache.get_glow_texture().get_instance_id(),
		FlareCache.get_burst_texture().get_instance_id(),
		FlareCache.get_sparkle_texture().get_instance_id(),
		ShockwaveCache.get_full_ring_texture().get_instance_id(),
		(host.get("_aura") as Material).get_instance_id(),
		(host.get("_burst") as Material).get_instance_id(),
		audio_player.stream.get_instance_id() if audio_player.stream != null else 0,
	]


func _assert_stopped(flow: Object, scope: String) -> void:
	var status: Dictionary = flow.get_scripted_event_currency_fx_status()
	var shared: Dictionary = status.get("shared", {})
	_expect(not bool(status.get("playing", false)) and not bool(status.get("audio_playing", false)) and not bool(shared.get("particle_emitting", false)) and not bool(shared.get("burst_tween_active", false)) and not bool(shared.get("pulse_tween_active", false)), "%s must stop FX, audio, particles, and all tweens" % scope)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
