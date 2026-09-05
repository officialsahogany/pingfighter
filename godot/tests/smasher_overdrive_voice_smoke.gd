extends SceneTree

# expect-zero-object-leaks

const GameAudio := preload("res://scripts/audio/game_audio.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const SmasherOverdriveState := preload("res://scripts/characters/smasher_overdrive_state.gd")

const VOICE_PATHS := [
	"res://assets/sounds/voice/mika_byeokryeok_yuseong_activation_v1.mp3",
	"res://assets/sounds/voice/mika_byeokryeok_yuseong_activation_v2.mp3",
]

var _failures: Array[String] = []


class FakeSkillConfig:
	extends RefCounted

	func is_skill_equipped(skill_name: String) -> bool:
		return skill_name == "smasher_overdrive"

	func get_skill_cost(_skill_name: String) -> float:
		return 220.0


class FakeSkillState:
	extends RefCounted

	var triggered_skill := ""

	func get_configured_cooldown_remaining(
		_skill_name: String,
		_current_msec: int,
		_config: Object
	) -> float:
		return 0.0

	func trigger_configured_cooldown(
		skill_name: String,
		_current_msec: int,
		_config: Object
	) -> void:
		triggered_skill = skill_name


class FakeInputReader:
	extends RefCounted

	func get_snapshot() -> Dictionary:
		return {"secondary_action_pressed": true, "power_smash_direction": 1}


class ProductionAudioProbe:
	extends RefCounted

	var audio: Object = null
	var activation_calls := 0

	func play_smasher_overdrive_activation() -> void:
		activation_calls += 1
		audio.play_smasher_overdrive_activation()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var voice_candidates: Array[AudioStream] = []
	for voice_path in VOICE_PATHS:
		_expect(FileAccess.file_exists(voice_path), "activation voice should exist: %s" % voice_path)
		var stream: AudioStream = ProjectResourceLoader.load_audio_stream(voice_path)
		_expect(stream != null, "activation voice should load: %s" % voice_path)
		if stream != null:
			voice_candidates.append(stream)
		var import_config := ConfigFile.new()
		_expect(import_config.load("%s.import" % voice_path) == OK, "activation voice should have an import sidecar: %s" % voice_path)
		_expect(not bool(import_config.get_value("params", "loop", true)), "activation voice must remain one-shot: %s" % voice_path)

	var audio := GameAudio.new()
	var activation_player := AudioStreamPlayer.new()
	var activation_stream := AudioStreamGenerator.new()
	activation_player.stream = activation_stream
	get_root().add_child(activation_player)
	var voice_player := AudioStreamPlayer.new()
	get_root().add_child(voice_player)
	audio.set("smasher_overdrive_activation_sfx", activation_player)
	audio.set("mika_smasher_overdrive_voice_sfx", voice_player)
	audio.set("mika_smasher_overdrive_voice_streams", voice_candidates)

	var audio_owner: Object = audio.get("smasher_skill_audio")
	var voice_spec: Dictionary = audio_owner.get_spec("smasher_overdrive_voice")
	_expect(str(voice_spec.get("path", "")) == VOICE_PATHS[0], "voice cue should use the first take as its primary stream")
	_expect(is_equal_approx(float(voice_spec.get("gain_db", 0.0)), -2.5), "voice cue should use the activation-voice gain")
	_expect(audio_owner.get_voice_prewarm_stream_paths().has(VOICE_PATHS[0]), "primary voice should be prewarmed")
	_expect(audio_owner.get_voice_prewarm_stream_paths().has(VOICE_PATHS[1]), "alternate voice should be prewarmed")

	var audio_probe := ProductionAudioProbe.new()
	audio_probe.audio = audio
	var skill_state := FakeSkillState.new()
	var overdrive_state := SmasherOverdriveState.new()
	var result: Dictionary = overdrive_state.try_launch_on_player_hit(
		Vector2(5.0, -10.0),
		{"ball_active": true, "special_gauge": 300.0, "current_msec": 1000},
		{
			"input_reader": FakeInputReader.new(),
			"skill_config": FakeSkillConfig.new(),
			"skill_state": skill_state,
			"power_state": RefCounted.new(),
			"audio": audio_probe,
		}
	)
	_expect(bool(result.get("launched", false)), "real player-paddle launch edge should activate Byeokryeok Yuseong")
	_expect(audio_probe.activation_calls == 1, "successful activation should call the production audio facade exactly once")
	_expect(str(skill_state.triggered_skill) == "smasher_overdrive", "activation should preserve the compatibility cooldown id")
	_expect(activation_player.stream == activation_stream, "voice playback must retain the existing thunderbolt layer")
	_expect(voice_candidates.has(voice_player.stream), "activation should choose one of the two authored voice takes")

	audio.set("mika_smasher_overdrive_voice_streams", [])
	audio_probe.audio = null
	voice_candidates.clear()
	voice_player.stop()
	voice_player.stream = null
	activation_player.stop()
	activation_player.stream = null
	voice_player.free()
	activation_player.free()
	audio = null
	audio_owner = null
	audio_probe = null
	overdrive_state = null
	skill_state = null
	ProjectResourceLoader.clear_caches()
	# Audio retirement follows wall time on the mixer thread; four headless
	# frames can finish before it drains, especially during parallel validation.
	await create_timer(0.35).timeout
	for _frame_index in 4:
		await process_frame

	if _failures.is_empty():
		print("smasher_overdrive_voice_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
