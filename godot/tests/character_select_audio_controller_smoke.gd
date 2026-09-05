extends SceneTree

# expect-zero-object-leaks — run_smoke_tests.ps1이 종료 시 ObjectDB 누수
# 경고를 이 스모크에 한해 실패로 승격한다(오디오 playback 회수 봉인).
#
# 계약(2026-07-21 조선의 달북 메뉴 흐름 BGM 통합):
# - 캐릭터 선택 BGM은 부트/메인메뉴가 쓰는 /root 상주 플레이어
#   (PreloadedMenuBgmPlayer)를 입양한다 — 자체 플레이어를 새로 만들지 않는다.
# - 입양 시 볼륨을 표준 게인으로 정규화한다(시작 전환 덕킹 잔류 제거).
# - teardown은 BGM을 정지/해제하지 않는다(전투 씬 스테이지 로딩까지 연속
#   재생). 해제는 전투 BGM 핸드오프 release_preloaded_bgm_player가 담당.

const CharacterSelectAudioController := preload("res://scripts/audio/character_select_audio_controller.gd")
const MainMenuAudioController := preload("res://scripts/audio/main_menu_audio_controller.gd")
const MainMenuAudioStreamPolicy := preload("res://scripts/audio/main_menu_audio_stream_policy.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

var failure_count := 0
var bgm_finished_calls := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_screen_single_owner_contract()
	var host := Node.new()
	root.add_child(host)
	await process_frame

	# 부트 로딩 중간 시점 재현: /root 상주 플레이어를 먼저 만들어 재생하고,
	# 시작 전환 덕킹(-7dB) 잔류까지 흉내낸다.
	var menu_bgm := MainMenuAudioController.new()
	menu_bgm.restore_muted(self)
	var preloaded := menu_bgm.start_preloaded_bgm(self)
	_expect(preloaded != null and preloaded.playing, "boot preload should start the /root menu BGM player")
	var standard_volume_db := MainMenuAudioStreamPolicy.volume_to_db(MainMenuAudioController.MAIN_MENU_BGM_GAIN)
	if preloaded != null:
		preloaded.volume_db = standard_volume_db - 7.0

	var finished_callback := Callable(self, "_on_bgm_finished")
	var controller := CharacterSelectAudioController.new()
	controller.restore_bgm_muted(self)
	controller.setup(host, finished_callback)

	_expect(controller.bgm_player != null, "controller should expose the shared menu BGM player")
	_expect(controller.bgm_player == preloaded, "controller should ADOPT the /root menu BGM player instead of creating its own")
	_expect(_count_preloaded_players() == 1, "adoption should leave exactly one /root menu BGM player")
	_expect(controller.bgm_player != null and controller.bgm_player.playing, "adopted BGM should keep playing across the scene handoff")
	_expect(
		controller.bgm_player != null and is_equal_approx(controller.bgm_player.volume_db, standard_volume_db),
		"adoption should normalize the start-transition duck back to the standard gain"
	)
	_expect(controller.bgm_player != null and controller.bgm_player.stream != null, "adopted BGM player should carry the menu-flow stream")
	_expect(CharacterSelectAudioController.BGM_BUS_NAME == "BGM", "controller should retain the shared BGM bus contract")
	_expect(
		CharacterSelectAudioController.CHARACTER_SELECT_BGM_PATH == MainMenuAudioController.MAIN_MENU_BGM_PATH,
		"character-select BGM path should stay single-sourced from the menu-flow track"
	)
	_expect(controller.bgm_loop_enabled, "adopted character-select BGM should arm loop bookkeeping")
	controller.bgm_player.emit_signal("finished")
	_expect(bgm_finished_calls == 1, "controller should retain the host-provided finished callback contract")
	_expect(controller.click_voice_player != null and controller.confirm_voice_player != null, "controller should create both voice channels")
	_expect(CharacterSelectAudioController.SFX_BUS_NAME == "SFX", "controller should retain the shared SFX bus contract")
	var setup_snapshot := controller.get_snapshot()
	_expect(setup_snapshot.get("bgm_player", null) == controller.bgm_player, "snapshot should expose the owned BGM player")
	_expect(bool(setup_snapshot.get("bgm_loop_enabled", false)), "snapshot should expose loop state")
	_expect(setup_snapshot.get("click_voice_player", null) == controller.click_voice_player, "snapshot should expose the owned click voice player")

	controller.bgm_player.stop()
	controller.on_bgm_finished(true)
	_expect(controller.bgm_player.playing, "finished BGM should restart while its host is active")
	_expect(controller.toggle_bgm(self), "first BGM toggle should mute")
	_expect(controller.bgm_muted and not controller.bgm_player.playing, "mute should stop the BGM player")
	_expect(not controller.toggle_bgm(self), "second BGM toggle should unmute")
	_expect(not controller.bgm_muted and controller.bgm_player.playing, "unmute should resume the shared BGM")

	var voice_config := {
		"confirm_intro_voice_path": "res://voice/commandoselect.mp3",
		"confirm_intro_voice_delay": 0.25,
		"confirm_intro_voice_volume_db": -5.0,
	}
	controller.prepare_click_voice(voice_config)
	_expect(controller.click_voice_pending, "click voice should inherit the confirm-voice fallback and arm its delay")
	_expect(is_equal_approx(controller.click_voice_delay_remaining, 0.25), "click voice should preserve the configured fallback delay")
	_expect(is_equal_approx(controller.click_voice_player.volume_db, -5.0), "click voice should preserve the configured fallback volume")
	controller.update_click_voice(0.24)
	_expect(controller.click_voice_pending, "click voice should remain pending before the delay expires")
	controller.update_click_voice(0.02)
	_expect(not controller.click_voice_pending and controller.click_voice_player.playing, "click voice should play once its delay expires")
	controller.stop_click_voice()
	_expect(controller.click_voice_player.stream == null, "stopping click voice should release its stream")
	var silent_click_config := voice_config.duplicate()
	silent_click_config["click_motion_voice_disabled"] = true
	controller.prepare_click_voice(silent_click_config)
	_expect(controller.click_voice_player.stream == null, "an explicitly silent click should not inherit the confirm stream")
	_expect(not controller.click_voice_pending, "an explicitly silent click should not arm delayed confirm audio")

	controller.prepare_confirm_voice(voice_config)
	_expect(controller.confirm_voice_pending, "confirm voice should arm its own delayed playback")
	controller.update_confirm_voice(0.26)
	_expect(not controller.confirm_voice_pending and controller.confirm_voice_player.playing, "confirm voice should play once its delay expires")
	controller.stop_confirm_voice()
	_expect(controller.confirm_voice_player.stream == null, "stopping confirm voice should release its stream")

	# 재생 '중' teardown 레그: 음성 채널은 즉시 회수하되, 공유 BGM은 살아서
	# 계속 재생되어야 한다(캐릭터 선택 → 스테이지 로딩 연속성 씰).
	var playing_voice_config := {
		"confirm_intro_voice_path": "res://voice/commandoselect.mp3",
		"confirm_intro_voice_delay": 0.0,
		"confirm_intro_voice_volume_db": -5.0,
	}
	controller.prepare_click_voice(playing_voice_config)
	controller.prepare_confirm_voice(playing_voice_config)
	_expect(controller.click_voice_player.playing and controller.confirm_voice_player.playing, "playing-teardown leg precondition: both voices should be playing")
	_expect(controller.bgm_player.playing, "playing-teardown leg precondition: BGM should still be playing")
	var bgm_player := controller.bgm_player
	var click_player := controller.click_voice_player
	var confirm_player := controller.confirm_voice_player
	controller.teardown(finished_callback)
	_expect(controller.bgm_player == null and controller.click_voice_player == null and controller.confirm_voice_player == null, "teardown should clear all player references")
	_expect(not controller.bgm_loop_enabled, "teardown should disarm BGM looping")
	_expect(is_instance_valid(bgm_player), "teardown must NOT free the shared menu BGM player")
	_expect(is_instance_valid(bgm_player) and bgm_player.playing, "shared BGM should keep playing after teardown (stage-loading continuity)")
	_expect(
		is_instance_valid(bgm_player) and not bgm_player.is_connected("finished", finished_callback),
		"teardown should disconnect the finished callback from the surviving player"
	)
	_expect(not is_instance_valid(click_player), "teardown should free the click voice player even while playing")
	_expect(not is_instance_valid(confirm_player), "teardown should free the confirm voice player even while playing")

	# 전투 BGM 핸드오프 레그: 정적 해제 헬퍼가 /root 플레이어를 회수한다.
	MainMenuAudioController.release_preloaded_bgm_player(self)
	await process_frame
	_expect(not is_instance_valid(bgm_player), "battle handoff release should free the /root menu BGM player")
	_expect(_count_preloaded_players() == 0, "battle handoff release should leave no /root menu BGM player")

	# 전투 복귀 재진입 레그: 상주 플레이어가 없으면 같은 트랙으로 /root에
	# 새로 만들어 재생한다(교체 씬 핸드오프가 다시 가능해야 하므로 /root 소속).
	bgm_finished_calls = 0
	var reentry := CharacterSelectAudioController.new()
	reentry.restore_bgm_muted(self)
	reentry.setup(host, finished_callback)
	_expect(reentry.bgm_player != null, "battle-return entry should create a menu BGM player")
	if reentry.bgm_player != null:
		_expect(reentry.bgm_player.get_parent() == root, "battle-return BGM player should live under /root for cross-scene continuity")
		_expect(
			String(reentry.bgm_player.name) == MainMenuAudioController.PRELOADED_BGM_PLAYER_NAME,
			"battle-return BGM player should use the shared preloaded player name"
		)
		_expect(reentry.bgm_player.playing, "battle-return BGM should start playing")
		_expect(reentry.bgm_player.stream != null, "battle-return BGM should load the menu-flow stream")
	var reentry_player := reentry.bgm_player
	reentry.teardown(finished_callback)
	_expect(reentry_player == null or is_instance_valid(reentry_player), "re-entry teardown must also keep the shared BGM alive")
	MainMenuAudioController.release_preloaded_bgm_player(self)
	await process_frame
	_expect(reentry_player == null or not is_instance_valid(reentry_player), "final release should free the re-entry BGM player")

	host.queue_free()
	bgm_player = null
	reentry_player = null
	controller = null
	reentry = null
	menu_bgm = null
	preloaded = null
	host = null
	ProjectResourceLoader.clear_caches()
	await process_frame
	await process_frame
	# play()가 만든 AudioStreamPlayback은 stop() 후에도 오디오 스레드의 다음
	# mix 패스에서야 해제된다. 헤드리스 프레임은 실시간보다 빨라 즉시 quit하면
	# 해제가 프로세스 종료와 경합해 ObjectDB 누수 경고가 뜬다 — 실시간으로
	# mix 패스를 기다려 드레인한다.
	OS.delay_msec(250)
	await process_frame
	await process_frame
	_clear_root_bgm_meta()

	if failure_count > 0:
		quit(1)
		return
	print("character_select_audio_controller_smoke: ok")
	quit(0)


func _verify_screen_single_owner_contract() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/ui/character_select_screen.gd")
	for mirror_name in [
		"character_select_bgm_player",
		"character_select_bgm_loop_enabled",
		"character_select_bgm_muted",
		"click_motion_voice_player",
		"click_motion_voice_pending",
		"click_motion_voice_delay_remaining",
		"confirm_intro_voice_player",
		"confirm_intro_voice_pending",
		"confirm_intro_voice_delay_remaining",
	]:
		_expect(source.find("var %s" % mirror_name) == -1, "%s mirror should be removed" % mirror_name)
	_expect(source.find("func _sync_audio_facade") == -1, "screen should not synchronize audio mirrors")
	_expect(source.find("var _audio_controller: CharacterSelectAudioController") >= 0, "screen should keep one typed audio owner")


func _count_preloaded_players() -> int:
	var count := 0
	for child in root.get_children():
		if child is AudioStreamPlayer and String(child.name).contains(MainMenuAudioController.PRELOADED_BGM_PLAYER_NAME):
			count += 1
	return count


func _clear_root_bgm_meta() -> void:
	if root == null:
		return
	if root.has_meta("bgm_muted"):
		root.remove_meta("bgm_muted")
	if root.has_meta("main_menu_bgm_muted"):
		root.remove_meta("main_menu_bgm_muted")


func _on_bgm_finished() -> void:
	bgm_finished_calls += 1


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failure_count += 1
	push_error(message)
