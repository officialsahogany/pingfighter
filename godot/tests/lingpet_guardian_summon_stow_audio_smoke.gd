extends SceneTree

## 사운드작업3: 영혼소환술 소환 큐(guardian_summon_cast)와 수호령 귀환 큐(guardian_stow_return).
## 등록/프리웜/실물 로드, 생산 토글·생명력 0 강제 수납 경로의 1회 발화, 실 GameAudio 상호 배타 재생을 봉인한다.

const LingpetCombatAudio := preload("res://scripts/audio/lingpet_combat_audio.gd")
const Manifest := preload("res://scripts/audio/game_audio_setup_manifest.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Factory := preload("res://scripts/audio/game_audio_player_factory.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const LingpetEggRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")
const Smoke := preload("res://tests/lingpet_egg_runtime_smoke.gd")

const SUMMON_PATH := "res://assets/sounds/lingpet/guardian_summon_cast.wav"
const STOW_PATH := "res://assets/sounds/lingpet/guardian_stow_return.wav"

var _failures: Array[String] = []


class FakeAudio:
	extends RefCounted
	var counts: Dictionary = {}
	func hit(cue: String) -> void:
		counts[cue] = int(counts.get(cue, 0)) + 1
	func count(cue: String) -> int:
		return int(counts.get(cue, 0))
	func play_lingpet_guardian_summon_transition() -> void: hit("summon")
	func play_lingpet_guardian_stow_transition() -> void: hit("stow")
	func play_lingpet_duration_warning(_stage: int) -> void: hit("warning")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_registration_and_assets()
	_verify_toggle_and_expiry_routing()
	_verify_real_exclusive_playback()
	if _failures.is_empty():
		print("lingpet_guardian_summon_stow_audio_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _verify_registration_and_assets() -> void:
	var owner := LingpetCombatAudio.new()
	_expect(owner.get_item_player_ids().has("guardian_summon") and owner.get_item_player_ids().has("guardian_stow"), "both guardian cues must be item-phase lingpet combat players")
	_expect(str(owner.get_spec("guardian_summon").get("path", "")) == SUMMON_PATH, "guardian_summon path")
	_expect(str(owner.get_spec("guardian_stow").get("path", "")) == STOW_PATH, "guardian_stow path")
	_expect(owner.get_item_prewarm_stream_paths().has(SUMMON_PATH) and owner.get_item_prewarm_stream_paths().has(STOW_PATH), "both guardian cues must prewarm with the item group")
	var step3: Array[String] = Manifest.get_stream_paths(Manifest.new(), 3)
	_expect(step3.has(SUMMON_PATH) and step3.has(STOW_PATH), "both guardian cues must prewarm at manifest step 3")
	for path: String in [SUMMON_PATH, STOW_PATH]:
		_expect(FileAccess.file_exists(path), "asset present " + path)
		_expect(Loader.get_wav_intake_issue(path) == "", "intake issue " + path + ": " + Loader.get_wav_intake_issue(path))
		var stream := Loader.load_audio_stream(path) as AudioStreamWAV
		_expect(stream != null, "real WAV must load " + path)
		if stream != null:
			_expect(stream.stereo and stream.mix_rate == 48000 and stream.format == AudioStreamWAV.FORMAT_16_BITS, "canonical 48k stereo PCM16 " + path)
			_expect(stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "one-shot " + path)
			_expect(stream.get_length() > 1.5 and stream.get_length() < 2.5, "expected 1.8~2.1s length " + path)


func _verify_toggle_and_expiry_routing() -> void:
	var owner := _make_runtime_owner()
	var audio := FakeAudio.new()
	var registry := Smoke.FakeRegistry.new({"game_audio": audio})
	var runtime: Object = LingpetEggRuntime.new()
	registry.instances["lingpet_egg_runtime"] = runtime
	_expect(runtime.debug_grant_and_activate_pet("maribo", owner, false, "", "", registry), "fixture should activate a guardian")
	runtime.set_duration_pool_for_tests(60.0, 60.0)
	_expect(audio.count("summon") == 0 and audio.count("stow") == 0, "hatch activation must not play the toggle cues")

	# 최소 소환 유지 시간 전 토글은 소비되지만 수납되지 않는다 -> 큐 없음.
	runtime.update(0.5, owner, registry)
	_expect(runtime.try_toggle_guardian_stow(owner, registry), "early toggle edge should still be consumed")
	_expect(not runtime.is_guardian_stowed(), "early toggle must not stow before the minimum hold")
	_expect(audio.count("stow") == 0, "a rejected stow must not play the return cue")

	runtime.update(6.0, owner, registry)
	_expect(runtime.try_toggle_guardian_stow(owner, registry), "stow toggle should be consumed")
	_expect(runtime.is_guardian_stowed(), "guardian should stow after the minimum hold")
	_expect(audio.count("stow") == 1 and audio.count("summon") == 0, "stowing via Soul Summoning Art must play the return cue exactly once")
	runtime.update(2.0, owner, registry)
	_expect(audio.count("stow") == 1 and audio.count("summon") == 0, "finishing the stow transition must not replay a cue")

	_expect(runtime.try_toggle_guardian_stow(owner, registry), "resummon toggle should be consumed")
	_expect(audio.count("summon") == 1 and audio.count("stow") == 1, "resummoning must play the summon cue exactly once")
	# 전이 중 재입력은 소비만 되고(예측 가능한 no-op) 큐를 다시 내지 않는다.
	_expect(runtime.try_toggle_guardian_stow(owner, registry), "toggle during transition should be consumed")
	_expect(audio.count("summon") == 1 and audio.count("stow") == 1, "an in-flight transition must not replay either cue")
	runtime.update(0.53, owner, registry)
	_expect(runtime.is_companion_active(), "resummon completion should restore companion_active")
	_expect(audio.count("summon") == 1 and audio.count("stow") == 1, "completing the summon transition must not replay a cue")

	# 생명력(지속 풀) 0 -> 강제 수납도 귀환 큐를 낸다.
	runtime.update(6.0, owner, registry)
	runtime.set_duration_pool_for_tests(0.05, 60.0)
	runtime.update(0.1, owner, registry)
	_expect(runtime.is_guardian_stowed(), "duration exhaustion should stow the guardian")
	_expect(audio.count("stow") == 2, "vitality-0 forced stow must play the return cue once")
	runtime.update(1.0, owner, registry)
	_expect(audio.count("stow") == 2 and audio.count("summon") == 1, "ticking while stowed after exhaustion must not replay cues")

	# 이미 수납된 상태의 강제 수납(초식 제거)은 큐를 내지 않는다.
	runtime.on_soul_summon_art_removed(owner, registry)
	_expect(audio.count("stow") == 2, "removing the art while already stowed must not play the return cue")

	if runtime.has_method("reset_for_tests"):
		runtime.reset_for_tests()
	registry.instances.clear()


func _verify_real_exclusive_playback() -> void:
	var host := Node.new()
	root.add_child(host)
	var audio := GameAudio.new()
	audio.owner_node = host
	audio.player_factory = Factory.new()
	audio._setup_item_command_sfx()
	var summon: AudioStreamPlayer = audio.lingpet_combat_audio.get_player("guardian_summon")
	var stow: AudioStreamPlayer = audio.lingpet_combat_audio.get_player("guardian_stow")
	_expect(summon != null and summon.stream is AudioStreamWAV, "production setup must create the summon player with its WAV")
	_expect(stow != null and stow.stream is AudioStreamWAV, "production setup must create the stow player with its WAV")
	if summon != null and summon.stream != null and stow != null and stow.stream != null:
		_expect(is_equal_approx(summon.volume_db, -3.0) and is_equal_approx(stow.volume_db, -1.0), "authored gains")
		_expect(audio._get_sfx_players().has(summon) and audio._get_sfx_players().has(stow), "both players must join the SFX bus projection")
		audio.play_lingpet_guardian_summon_transition()
		_expect(summon.playing and not stow.playing, "summon cue must play alone")
		audio.play_lingpet_guardian_stow_transition()
		_expect(stow.playing and not summon.playing, "stow cue must stop the summon cue")
		audio.play_lingpet_guardian_summon_transition()
		_expect(summon.playing and not stow.playing, "summon cue must stop the stow cue")
	for child in host.get_children():
		child.queue_free()
	audio = null
	host.queue_free()


func _make_runtime_owner() -> Object:
	var owner := Smoke.FakeOwner.new()
	owner.ai_mode = "champion"
	owner.lingpet_owned_pet_ids = ["maribo"]
	owner.owned_lingpet_ids = ["maribo"]
	owner.owned_ringpet_ids = ["maribo"]
	owner.lingpet_slots = ["maribo", "", ""]
	owner.ringpet_slots = owner.lingpet_slots.duplicate()
	owner.lingpet_slot_pet_ids = owner.lingpet_slots.duplicate()
	owner.ringpet_slot_pet_ids = owner.lingpet_slots.duplicate()
	owner.lingpet_active_slot_index = 0
	owner.ringpet_active_slot_index = 0
	return owner
