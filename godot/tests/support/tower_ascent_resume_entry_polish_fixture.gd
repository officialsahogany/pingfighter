extends "res://tests/support/tower_ascent_resume_entry_fixture.gd"

const MenuAudio := preload("res://scripts/audio/main_menu_audio_controller.gd")
const Ready := preload("res://scripts/core/battle_scene_ready_lifecycle.gd")
const NodeBgm := preload("res://scripts/audio/tower_node_bgm_audio.gd")


class LiveAudio:
	extends "res://scripts/audio/game_audio.gd"
	var players: Dictionary = {}
	var host: Node
	var reject_playback := false
	var playback_calls := 0
	func _ensure_bgm_player(id: String) -> AudioStreamPlayer:
		if reject_playback: return null
		return players.get(id) as AudioStreamPlayer
	func _get_bgm_player(id: String) -> AudioStreamPlayer:
		return players.get(id) as AudioStreamPlayer
	func prepare_players(parent: Node) -> void:
		host = parent
		owner_node = parent
		var ids: Array[String] = stage_bgm_audio.get_bgm_ids()
		ids.append_array(NodeBgm.BGM_IDS)
		for id in ids:
			var player := AudioStreamPlayer.new()
			player.name = "S7_" + id
			var stream := AudioStreamWAV.new()
			stream.data = PackedByteArray([0, 1, 0, 255, 0, 1, 0, 255])
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = 8
			player.stream = stream
			player.volume_db = -80.0
			parent.add_child(player)
			players[id] = player
	func play_stage_bgm(stage: int) -> bool:
		playback_calls += 1
		return super.play_stage_bgm(stage)
	func live_player() -> AudioStreamPlayer:
		return _get_bgm_player(get_current_bgm_name())


class MenuProbe:
	extends "res://scripts/ui/main_menu_scene.gd"
	func _ready() -> void: set_process(false)
	func _process(_delta: float) -> void: pass
	func _play_start_transition_sound() -> void: pass
	func _start_button_stack_fade_tween() -> void: pass
	func _start_ambient_layer_fade_tween() -> void: pass
	func _start_bgm_duck_tween() -> void: pass


class StartupProbe:
	extends "res://scripts/core/battle_scene_startup_controller.gd"
	func _apply_selection_state(_owner: Object) -> void: pass
	func _configure_battle_window(_owner: Object, _getter: Callable) -> void: pass
	func _prewarm_first_draw_loading(_owner: Object, _getter: Callable) -> void: pass


class Logo:
	extends RefCounted
	var begins := 0
	func begin(_owner: Object) -> bool:
		begins += 1
		return true


class RejectTower:
	extends RefCounted
	var audio: Object
	var start_before_reject := false
	func get_phase_name() -> String: return "NODE_MODAL"
	func activate_prepared_resume(_finish: Callable, _gauntlet: Callable, _victory: Callable) -> bool:
		if start_before_reject: audio.play_bgm(NodeBgm.BGM_IDS[0])
		return false


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	_reverse = OS.get_environment("S7_REVERSE")
	_expect(_reverse in ["", "logo_guard", "fresh_logo", "online_logo", "stale_flags", "no_node_handoff", "no_combat_handoff", "early_release", "battle_latch"], "known S7 reverse leg")
	_write_snapshots()
	if not _failures.is_empty():
		_finish_s7()
		return
	if _reverse in ["", "logo_guard", "fresh_logo", "online_logo", "stale_flags"]:
		await _logo_legs()
	for phase in ["NODE_MODAL", "MAP_TRANSITION", "COMBAT"]:
		if not _reverse.is_empty():
			if _reverse == "no_node_handoff" and phase != "NODE_MODAL": continue
			elif _reverse in ["no_combat_handoff", "early_release"] and phase != "COMBAT": continue
			elif _reverse not in ["no_node_handoff", "no_combat_handoff", "early_release"]: continue
		await _bgm_boundary(phase)
	if _reverse in ["", "early_release", "battle_latch"]:
		await _failure_legs()
	_finish_s7()


func _finish_s7() -> void:
	Flags.debug_clear_vertical_slice_override()
	print("S7_CHECKS assertions=%d failures=%s ember=%s reverse=%s" % [_checks, JSON.stringify(_failures), OS.get_environment("TOWER_ASCENT_EMBER_RULES"), _reverse])
	if _failures.is_empty(): print("S7_CHILD: ok")
	quit(0 if _failures.is_empty() else 1)


func _logo_legs() -> void:
	var before := _checks
	var failed_before := _failures.size()
	var selection := root.get_node("GameSelectionState")
	selection.tower_resume_entry = null
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	menu.set_script(MenuProbe)
	root.add_child(menu)
	var logo := Logo.new()
	var registry := Ports.Registry.new()
	registry.instances.penguin_logo_intro = logo
	var startup := StartupProbe.new()
	var owner := Node2D.new()
	root.add_child(owner)
	var entry := Entry.new()
	entry.inspect_slot(_slot("NODE_MODAL"))
	menu.run_entry = entry
	selection.request_skip_battle_logo_once() # install must consume this stale token.
	menu.call("_on_start_pressed")
	_expect(entry.state == "installed" and menu._resume_selected, "real menu installs resume before transition")
	_expect(selection.skip_battle_logo_once, "resume transition requests a fresh logo skip after install")
	Ready.new().ready(startup, owner, registry, Callable(registry, "get_instance"), {})
	_expect(logo.begins == 0, "resume never calls penguin_logo_intro.begin")
	_expect(not selection.skip_battle_logo_once, "ready consumes resume skip once")
	# Failure before ready must also clean the new token, not only an already-consumed one.
	selection.request_skip_battle_logo_once()
	entry.fail("s7_before_ready")
	_expect(not selection.skip_battle_logo_once, "failure clears an unconsumed resume logo token")
	selection.request_skip_battle_logo_once() # A late transition request after failure.
	_expect(entry.fallback_once(self) and not entry.fallback_once(self), "fallback is scheduled exactly once")
	_expect(not selection.skip_battle_logo_once, "fallback also clears a late logo request")
	var previous_begins := logo.begins
	Ready.new().ready(startup, owner, registry, Callable(registry, "get_instance"), {})
	_expect(logo.begins == previous_begins + 1, "next direct entry after fallback retains its ordinary logo")
	selection.tower_resume_entry = null
	menu.run_entry = Entry.new()
	menu._resume_selected = false
	menu.transitioning = false
	previous_begins = logo.begins
	menu.call("_on_start_pressed")
	Ready.new().ready(startup, owner, registry, Callable(registry, "get_instance"), {})
	_expect(logo.begins == previous_begins, "fresh menu entry still skips logo")
	previous_begins = logo.begins
	selection.request_online_match({"mode": "host"})
	Ready.new().ready(startup, owner, registry, Callable(registry, "get_instance"), {})
	_expect(logo.begins == previous_begins, "online entry still skips logo")
	selection.cancel_online_match_request()
	menu.queue_free()
	owner.queue_free()
	await process_frame
	await process_frame
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await process_frame
	_leg_done("logo", before, failed_before)


func _new_menu_player() -> AudioStreamPlayer:
	var menu := MenuAudio.new()
	var player := menu.start_preloaded_bgm(self)
	_expect(player != null and player.playing and player.get_parent() == root, "actual named root menu player starts")
	menu.persist_bgm_for_handoff(self)
	menu.stop_bgm(self)
	return player


func _bgm_boundary(phase: String) -> void:
	var before := _checks
	var failed_before := _failures.size()
	var entry := Entry.new()
	entry.inspect_slot(_slot(phase))
	var selection := root.get_node("GameSelectionState")
	selection.tower_resume_entry = null
	_expect(entry.install(selection), "install " + phase)
	var owner := Ports.owner()
	root.add_child(owner)
	var registry := Ports.registry(_private)
	var audio := LiveAudio.new()
	audio.prepare_players(owner)
	registry.instances.game_audio = audio
	var events := EventDriver.new()
	registry.instances.battle_scene_match_event_driver = events
	registry.instances.battle_scene_match_flow_driver = MatchDriver.new()
	var tower := Flow.new()
	tower.set("_route_serve_runtime", Ports.RouteServe.new())
	tower.set_record_store_path_for_tests(_private.path_join("s7_" + phase + ".cfg"))
	if phase == "COMBAT": _install_event_descriptor(tower)
	registry.instances.tower_ascent_flow_owner = tower
	var menu := _new_menu_player()
	var intro_state := IntroState.new()
	var intro := Intro.new()
	# Not ready: branch recognition is not activation and cannot release music.
	intro.begin_stage_landing_intro(intro_state, owner, registry, Callable(registry, "get_instance"), Callable(registry, "get_cached_instance"))
	_expect(is_instance_valid(menu) and menu.playing and not menu.is_queued_for_deletion(), "retry keeps menu playing " + phase)
	var deadline := Time.get_ticks_msec() + 90000
	while not entry.prepare_step(tower, owner, registry) and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect(entry.state == "ready", "production prepare ready " + phase + ":" + entry.failure_reason)
	intro.begin_stage_landing_intro(intro_state, owner, registry, Callable(registry, "get_instance"), Callable(registry, "get_cached_instance"))
	_expect(entry.state == "active" and entry.activation_count == 1, "production activation once " + phase)
	if phase == "COMBAT":
		_expect(events.encounters.size() == 1, "saved combat reaches real match route callback")
		_expect(menu.playing and not menu.is_queued_for_deletion(), "combat transition waits for its later BGM start")
		# Execute the production loader's final audio work step, retaining its actual
		# GameAudio.play_stage_bgm -> playback controller -> AudioStreamPlayer path.
		var transition := ProductionEventDriver.new()
		transition.set("_stage_transition_loading_next_stage", int(owner.get("current_stage")))
		transition.set("_stage_transition_loading_work_step", ProductionEventDriver.STAGE_TRANSITION_WORK_STEP_DONE - 1)
		transition.call("_run_stage_transition_loading_work_step", owner, registry, int(owner.get("current_stage")))
		_expect(audio.playback_calls == 1, "combat loader starts stage BGM once")
	var destination := audio.live_player()
	_expect(destination != null and destination.playing, "actual destination player playing " + phase)
	_expect(not menu.playing and menu.is_queued_for_deletion(), "menu stopped at successful BGM handoff " + phase)
	await process_frame
	_expect(root.get_node_or_null(MenuAudio.PRELOADED_BGM_PLAYER_NAME) == null, "named root player removed " + phase)
	intro.begin_stage_landing_intro(intro_state, owner, registry, Callable(registry, "get_instance"), Callable(registry, "get_cached_instance"))
	_expect(entry.activation_count == 1, "repeated intro cannot activate again " + phase)
	if phase == "COMBAT": _expect(audio.playback_calls == 1, "repeated resume intro cannot restart battle BGM")
	else:
		_expect(int(tower.get_tower_node_bgm_debug_state().start_count) == 1, "resumed node BGM is not restarted")
		_expect(audio.get_current_bgm_name() in NodeBgm.BGM_IDS, "resumed map uses production node BGM catalog")
	tower.call("_reset_runtime_state")
	audio.stop_bgm()
	registry.instances.clear()
	owner.queue_free()
	await process_frame
	_leg_done(phase, before, failed_before)


func _failure_legs() -> void:
	var before := _checks
	var failed_before := _failures.size()
	for started in [false, true]:
		var entry := Entry.new()
		entry.inspect_slot(_slot("NODE_MODAL"))
		var selection := root.get_node("GameSelectionState")
		selection.tower_resume_entry = null
		_expect(entry.install(selection), "failure fixture installed")
		entry.state = "ready" # Deliberate activation rejection, beyond the loader gate.
		var owner := Ports.owner()
		root.add_child(owner)
		var registry := Ports.Registry.new()
		var audio := LiveAudio.new()
		audio.prepare_players(owner)
		var tower := RejectTower.new()
		tower.audio = audio
		tower.start_before_reject = started
		registry.instances = {"game_audio": audio, "tower_ascent_flow_owner": tower,
			"battle_scene_match_event_driver": EventDriver.new(), "battle_scene_match_flow_driver": MatchDriver.new()}
		var menu := _new_menu_player()
		Intro.new().begin_stage_landing_intro(IntroState.new(), owner, registry, Callable(registry, "get_instance"), Callable(registry, "get_cached_instance"))
		_expect(entry.state == "failed" and entry.fallback_count == 1, "activation rejection reaches fallback")
		_expect(menu.playing and not menu.is_queued_for_deletion(), "failed activation retains actual menu even after transient BGM start")
		audio.play_bgm(NodeBgm.BGM_IDS[0])
		_expect(menu.playing and not menu.is_queued_for_deletion(), "failed subscription cannot consume a later unrelated BGM")
		audio.stop_bgm()
		MenuAudio.release_preloaded_bgm_player(self)
		owner.queue_free()
		selection.tower_resume_entry = null
		await process_frame
		await process_frame
		if current_scene != null:
			current_scene.queue_free()
			current_scene = null
		await process_frame
	# The normal start_battle_bgm latch still gates a second call.
	var owner := Ports.owner()
	root.add_child(owner)
	var audio := LiveAudio.new()
	audio.prepare_players(owner)
	var registry := Ports.Registry.new()
	registry.instances.game_audio = audio
	var flow: Object = load("res://scripts/core/battle_scene_flow_controller.gd").new()
	var intro := Intro.new()
	intro.start_battle_bgm(flow, owner, Callable(registry, "get_instance"))
	intro.start_battle_bgm(flow, owner, Callable(registry, "get_instance"))
	_expect(flow._battle_bgm_started and audio.playback_calls == 1, "production battle BGM latch stays one-shot")
	audio.stop_bgm()
	var menu := _new_menu_player()
	audio.begin_resume_menu_bgm_handoff(owner)
	audio.finish_resume_menu_bgm_handoff(true)
	audio.reject_playback = true
	_expect(not audio.play_bgm(NodeBgm.BGM_IDS[0]), "missing destination rejects actual playback")
	_expect(menu.playing and not menu.is_queued_for_deletion(), "activation without playback retains menu")
	audio.reject_playback = false
	_expect(audio.play_bgm(NodeBgm.BGM_IDS[0]), "later destination playback succeeds")
	_expect(not menu.playing and menu.is_queued_for_deletion(), "later successful playback completes waiting handoff")
	await process_frame
	menu = _new_menu_player()
	audio.play_bgm(NodeBgm.BGM_IDS[0])
	_expect(menu.playing and not menu.is_queued_for_deletion(), "consumed handoff cannot release another menu player")
	MenuAudio.release_preloaded_bgm_player(self)
	audio.stop_bgm()
	await process_frame
	menu = _new_menu_player()
	audio.begin_resume_menu_bgm_handoff(owner)
	audio.finish_resume_menu_bgm_handoff(true)
	audio.stage_bgm_playback_controller.set_bgm_muted_state(true)
	_expect(audio.play_bgm(NodeBgm.BGM_IDS[0]), "existing explicit mute is an accepted playback selection")
	_expect(not audio.live_player().playing and not menu.playing, "muted resume keeps both actual players silent")
	audio.stage_bgm_playback_controller.set_bgm_muted_state(false)
	await process_frame
	menu = _new_menu_player()
	audio.begin_resume_menu_bgm_handoff(owner)
	audio.finish_resume_menu_bgm_handoff(true)
	owner.queue_free()
	await process_frame
	# Simulate a delayed completion after the original scene was destroyed.
	audio.get("_resume_menu_bgm_handoff").playback_started()
	_expect(is_instance_valid(menu) and menu.playing and not menu.is_queued_for_deletion(), "departed owner cannot release a later menu")
	MenuAudio.release_preloaded_bgm_player(self)
	await process_frame
	_leg_done("failure_and_latch", before, failed_before)


func _leg_done(label: String, before: int, failed_before: int) -> void:
	print("S7_LEG phase=%s assertions=%d failures=%s" % [label, _checks - before, JSON.stringify(_failures.slice(failed_before))])
