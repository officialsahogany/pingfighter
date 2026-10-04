extends RefCounted

const Host := preload("res://scripts/effects/boss_soul_ascension_fx_host.gd")
const Source := preload("res://scripts/core/boss_soul_snapshot_source.gd")
const AudioCleanup := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")
const FxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const MIN_SKIP_SECONDS := 0.5

var elapsed := 0.0
var _active := false
var _host: Node2D
var _owner_ref: WeakRef
var _registry_ref: WeakRef
var _finish_callback := Callable()
var _pause_lease := false


func prewarm(owner: Node) -> bool:
	if not is_instance_valid(owner):
		return false
	if not is_instance_valid(_host):
		_host = Host.new()
		_host.retired.connect(_on_host_retired)
		_host.tree_exiting.connect(reset)
	if _host.get_parent() == null:
		_host.attach_to_canvas(owner)
	return _host.prewarm()


func get_fx_host() -> Node2D:
	return _host if is_instance_valid(_host) else null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_host) and _host.get_parent() == null:
		_host.free()


func start(owner: Object, registry: Object, finish_callback: Callable) -> bool:
	if _active or not (owner is CanvasItem) or not is_instance_valid(registry) or not is_instance_valid(_host):
		return false
	for key: String in ["online_match_session", "online_match_runtime"]:
		# Non-instantiating peek (GRT-003/042): offline runs never build the online
		# session, and a cold get_instance here compiled its script inside the
		# victory physics frame (~200-300 ms freeze). A module that was never
		# built cannot be an active match.
		var online: Object = registry.get_cached_instance(key) if registry.has_method("get_cached_instance") else registry.get_instance(key)
		if online != null and online.has_method("is_active") and bool(online.is_active()):
			return false
	var scoreboard: Object = registry.get_instance("scoreboard_state")
	if scoreboard == null or not scoreboard.has_method("is_match_won") or not bool(scoreboard.is_match_won()):
		return false
	var source := Source.resolve(owner, registry)
	if source.is_empty():
		return false
	FxRegistry.tear_down_from_canvas(owner)
	if not _host.begin(source):
		return false
	_owner_ref = weakref(owner)
	_registry_ref = weakref(registry)
	_finish_callback = finish_callback
	elapsed = 0.0
	_active = true
	owner.set("boss_soul_ascension_hidden", true)
	owner.set("boss_soul_ascension_active", true)
	var audio: Object = registry.get_instance("game_audio")
	AudioCleanup.stop_all(audio)
	_set_cooldown_pause(true)
	# Temporary existing non-looping sweep. A dedicated soul cue awaits the user.
	if audio != null and audio.has_method("play_tower_floor_reveal"):
		audio.play_tower_floor_reveal()
	_request_redraw()
	return true


func is_active() -> bool:
	return _active


func update(delta: float) -> void:
	if not _active:
		return
	if not is_instance_valid(_host) or not _host.playing:
		reset()
		return
	elapsed = minf(Host.DURATION, elapsed + maxf(0.0, delta))
	_host.sample(elapsed, delta)
	if elapsed >= Host.DURATION:
		_finish()
	else:
		_request_redraw()


func handle_input(event: InputEvent) -> bool:
	if not _active:
		return false
	var confirm := event.is_action_pressed("ui_accept")
	if event is InputEventKey:
		confirm = confirm or (event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	elif event is InputEventMouseButton:
		confirm = confirm or (event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if confirm and elapsed >= MIN_SKIP_SECONDS:
		_finish()
	return true


func sync_layout(offset: Vector2, size: Vector2) -> void:
	if is_instance_valid(_host):
		_host.sync_layout(offset, size)


func _finish() -> void:
	if not _active:
		return
	var callback := _finish_callback
	if is_instance_valid(_host):
		# Mark inactive before teardown emits its cancellation signal.
		_active = false
		_host.snap_to_end()
	reset()
	if callback.is_valid():
		callback.call()


func reset() -> void:
	_active = false
	_finish_callback = Callable()
	var owner: Object = _owner_ref.get_ref() if _owner_ref != null else null
	if is_instance_valid(owner):
		owner.set("boss_soul_ascension_hidden", false)
		owner.set("boss_soul_ascension_active", false)
	_set_cooldown_pause(false)
	if is_instance_valid(_host) and _host.playing:
		_host.tear_down()
	_request_redraw()
	_owner_ref = null
	_registry_ref = null


func _on_host_retired() -> void:
	if _active:
		reset()


func _set_cooldown_pause(paused: bool) -> void:
	if _pause_lease == paused:
		return
	var registry: Object = _registry_ref.get_ref() if _registry_ref != null else null
	var owner: Object = _owner_ref.get_ref() if _owner_ref != null else null
	if is_instance_valid(registry) and is_instance_valid(owner):
		var driver: Object = registry.get_instance("battle_scene_skill_tooltip_driver")
		if driver != null:
			var method := "pause_skill_cooldowns" if paused else "resume_skill_cooldowns"
			if driver.has_method(method):
				driver.call(method, owner, registry, get_instance_id())
	_pause_lease = paused


func _request_redraw() -> void:
	var owner: Object = _owner_ref.get_ref() if _owner_ref != null else null
	if is_instance_valid(owner) and owner.has_method("request_battle_redraw"):
		owner.request_battle_redraw()
