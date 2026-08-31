extends SceneTree

const GameAudio := preload("res://scripts/audio/game_audio.gd")
const GameAudioPlayerFactory := preload(
	"res://scripts/audio/game_audio_player_factory.gd"
)
const TowerAscentRouteServeRuntime := preload(
	"res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)

const OUTPUT_DIR := "res://.godot/codex_captures/tower_route_audio_relisten"
const RECORD_SECONDS := 0.62
const PADDLE_SOURCE_LEFT_X := 95.0
const PADDLE_SOURCE_RIGHT_X := 665.0


class AudioRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("route paddle audio re-listen QA requires a real window/audio mix")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create route audio capture directory")
		return

	var game_audio := GameAudio.new()
	game_audio.owner_node = get_root()
	var player_factory := GameAudioPlayerFactory.new()
	var paddle_player: AudioStreamPlayer = player_factory.create(
		get_root(),
		"TowerRoutePaddleRelistenSfx",
		"res://assets/sounds/paddle_hit.wav",
		-5.0
	)
	if paddle_player == null or paddle_player.stream == null:
		_fail("production paddle-hit stream did not materialize")
		return
	var currency_player: AudioStreamPlayer = player_factory.create(
		get_root(),
		"TowerRouteCurrencyRelistenSfx",
		GameAudio.STAR_COLLECT_SOUND_PATH,
		-4.0
	)
	if currency_player == null or currency_player.stream == null:
		_fail("production route-currency collection stream did not materialize")
		return
	game_audio.paddle_hit_sfx = paddle_player
	game_audio.star_collect_sfx = currency_player
	game_audio.call("_ensure_hit_pan_buses")
	game_audio.game_audio_bus_controller.route_sfx_players(
		[paddle_player, currency_player],
		paddle_player,
		null
	)
	game_audio.game_audio_bus_controller.apply_sfx_bus_volume()
	game_audio.paddle_hit_audio_layers.setup(
		get_root(),
		paddle_player.stream,
		GameAudio.SFX_PAN_PADDLE_BUS_NAME
	)

	var route_runtime := TowerAscentRouteServeRuntime.new()
	route_runtime.set("_game_audio", game_audio)
	var master_bus_index := AudioServer.get_bus_index("Master")
	if master_bus_index < 0:
		_fail("Master audio bus is unavailable")
		return
	var record_effect := AudioEffectRecord.new()
	record_effect.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(master_bus_index, record_effect)
	var record_effect_index := AudioServer.get_bus_effect_count(master_bus_index) - 1
	await process_frame

	var left_recording: AudioStreamWAV = await _record_route_paddle_hit(
		route_runtime,
		game_audio,
		record_effect,
		PADDLE_SOURCE_LEFT_X,
		-0.72,
		output_dir.path_join("route_paddle_left_original.wav")
	)
	if left_recording == null:
		_cleanup_record_effect(master_bus_index, record_effect_index)
		return
	var left_pan := game_audio.paddle_hit_panner.get_pan()
	var right_recording: AudioStreamWAV = await _record_route_paddle_hit(
		route_runtime,
		game_audio,
		record_effect,
		PADDLE_SOURCE_RIGHT_X,
		0.72,
		output_dir.path_join("route_paddle_right_original.wav")
	)
	if right_recording == null:
		_cleanup_record_effect(master_bus_index, record_effect_index)
		return
	var right_pan := game_audio.paddle_hit_panner.get_pan()
	if not (left_pan < -0.3 and right_pan > 0.3):
		_cleanup_record_effect(master_bus_index, record_effect_index)
		_fail("production route paddle replay did not preserve left/right panning")
		return

	var relisten_player := AudioStreamPlayer.new()
	relisten_player.name = "TowerRoutePaddleSavedRelisten"
	relisten_player.bus = "SFX"
	relisten_player.stream = left_recording
	get_root().add_child(relisten_player)
	record_effect.set_recording_active(true)
	relisten_player.play()
	await create_timer(RECORD_SECONDS).timeout
	record_effect.set_recording_active(false)
	var relisten_recording := record_effect.get_recording()
	var relisten_output := output_dir.path_join("route_paddle_saved_relisten.wav")
	if (
		relisten_recording == null
		or relisten_recording.data.is_empty()
		or relisten_recording.save_to_wav(relisten_output) != OK
	):
		_cleanup_record_effect(master_bus_index, record_effect_index)
		_fail("saved production paddle cue did not replay into a non-silent recording")
		return

	var currency_flow := TowerAscentFlowOwner.new()
	var audio_registry := AudioRegistry.new()
	audio_registry.instances["game_audio"] = game_audio
	currency_flow.set("_active_registry", audio_registry)
	record_effect.set_recording_active(true)
	currency_flow.call("_play_route_currency_collect_sound")
	await create_timer(RECORD_SECONDS).timeout
	record_effect.set_recording_active(false)
	var currency_recording := record_effect.get_recording()
	var currency_output := output_dir.path_join("route_currency_collect_original.wav")
	if (
		currency_recording == null
		or currency_recording.data.is_empty()
		or currency_recording.save_to_wav(currency_output) != OK
	):
		_cleanup_record_effect(master_bus_index, record_effect_index)
		_fail("production route-currency collection cue did not record")
		return

	relisten_player.stop()
	relisten_player.stream = currency_recording
	record_effect.set_recording_active(true)
	relisten_player.play()
	await create_timer(RECORD_SECONDS).timeout
	record_effect.set_recording_active(false)
	var currency_relisten_recording := record_effect.get_recording()
	var currency_relisten_output := output_dir.path_join(
		"route_currency_collect_saved_relisten.wav"
	)
	if (
		currency_relisten_recording == null
		or currency_relisten_recording.data.is_empty()
		or currency_relisten_recording.save_to_wav(currency_relisten_output) != OK
	):
		_cleanup_record_effect(master_bus_index, record_effect_index)
		_fail("saved route-currency cue did not replay into a non-silent recording")
		return

	_cleanup_record_effect(master_bus_index, record_effect_index)
	print(
		(
			"tower_route_paddle_audio_relisten_qa: ok "
			+ "asset=res://assets/sounds/paddle_hit.wav left_bytes=%d right_bytes=%d "
			+ "relisten_bytes=%d left_pan=%.3f right_pan=%.3f "
			+ "currency_asset=%s currency_bytes=%d currency_relisten_bytes=%d"
		) % [
			left_recording.data.size(),
			right_recording.data.size(),
			relisten_recording.data.size(),
			left_pan,
			right_pan,
			GameAudio.STAR_COLLECT_SOUND_PATH,
			currency_recording.data.size(),
			currency_relisten_recording.data.size(),
		]
	)
	quit(0)


func _record_route_paddle_hit(
	route_runtime: Object,
	game_audio: Object,
	record_effect: AudioEffectRecord,
	source_x: float,
	contact_ratio: float,
	output_path: String
) -> AudioStreamWAV:
	game_audio.stop_training_strike_audio()
	game_audio.paddle_hit_audio_layers.stop_layers()
	game_audio.paddle_sound_cooldown = 0.0
	record_effect.set_recording_active(true)
	route_runtime.call(
		"_play_route_paddle_hit",
		source_x,
		8.7,
		contact_ratio
	)
	await create_timer(RECORD_SECONDS).timeout
	record_effect.set_recording_active(false)
	var recording := record_effect.get_recording()
	if (
		recording == null
		or recording.data.is_empty()
		or recording.save_to_wav(output_path) != OK
	):
		_fail("route paddle cue did not record at x=%.1f" % source_x)
		return null
	return recording


func _cleanup_record_effect(bus_index: int, effect_index: int) -> void:
	if (
		bus_index >= 0
		and effect_index >= 0
		and effect_index < AudioServer.get_bus_effect_count(bus_index)
	):
		AudioServer.remove_bus_effect(bus_index, effect_index)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
