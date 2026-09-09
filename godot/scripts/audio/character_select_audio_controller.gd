extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BgmMuteState := preload("res://scripts/audio/bgm_mute_state.gd")
const MainMenuAudioController := preload("res://scripts/audio/main_menu_audio_controller.gd")
const MainMenuAudioStreamPolicy := preload("res://scripts/audio/main_menu_audio_stream_policy.gd")

# 캐릭터 선택 BGM = 메뉴 흐름 공유 트랙(조선의 달북). 부트 로딩 중간에
# 시작된 /root 상주 플레이어를 입양해 곡을 끊지 않고 이어가고, 씬 이탈
# 시에도 정지하지 않는다(스테이지 로딩까지 지속, 해제는 전투 BGM 핸드오프).
const CHARACTER_SELECT_BGM_PATH := MainMenuAudioController.MAIN_MENU_BGM_PATH
const DIFFICULTY_SELECT_SOUND_PATH := "res://assets/sounds/ui_character_select_difficulty_check.wav"
const BATTLE_ENTRY_SOUND_PATH := "res://assets/sounds/ui_character_select_battle_entry_gong.wav"
const BGM_BUS_NAME := "BGM"
const SFX_BUS_NAME := "SFX"
const DIFFICULTY_SELECT_GAIN_DB := 2.0
const BATTLE_ENTRY_GAIN_DB := -4.0

var bgm_player: AudioStreamPlayer = null
var button_audio := preload("res://scripts/audio/menu_button_audio.gd").new()


func play_ui_button_hover() -> void:
	button_audio.play_ui_button_hover()


func play_ui_button_click() -> void:
	button_audio.play_ui_button_click()


func play_ui_back() -> void:
	button_audio.play_ui_back()


var bgm_loop_enabled := false
var bgm_muted := false
var _menu_bgm: MainMenuAudioController = MainMenuAudioController.new()
var difficulty_select_player: AudioStreamPlayer = null
var battle_entry_player: AudioStreamPlayer = null
var click_voice_player: AudioStreamPlayer = null
var click_voice_pending := false
var click_voice_delay_remaining := 0.0
var confirm_voice_player: AudioStreamPlayer = null
var confirm_voice_pending := false
var confirm_voice_delay_remaining := 0.0


func get_snapshot() -> Dictionary:
	return {
		"bgm_player": bgm_player,
		"bgm_loop_enabled": bgm_loop_enabled,
		"bgm_muted": bgm_muted,
		"difficulty_select_player": difficulty_select_player,
		"battle_entry_player": battle_entry_player,
		"click_voice_player": click_voice_player,
		"click_voice_pending": click_voice_pending,
		"click_voice_delay_remaining": click_voice_delay_remaining,
		"confirm_voice_player": confirm_voice_player,
		"confirm_voice_pending": confirm_voice_pending,
		"confirm_voice_delay_remaining": confirm_voice_delay_remaining,
	}


func restore_bgm_muted(tree: SceneTree) -> bool:
	bgm_muted = bool(_menu_bgm.restore_muted(tree))
	return bgm_muted


func setup(host: Node, bgm_finished_callback: Callable) -> void:
	if host == null or Engine.is_editor_hint():
		return
	teardown(bgm_finished_callback)
	button_audio.setup(host)

	# /root 상주 메뉴 BGM 플레이어를 입양(부트/메인메뉴에서 이미 재생 중이면
	# 그대로 이어짐), 없으면 같은 트랙으로 /root에 새로 만든다 — 전투 복귀
	# 재진입 경로 커버. 루프는 스트림 복제본에 이미 걸려 있고, finished
	# 콜백은 비루프 엣지 안전망으로만 연결한다.
	bgm_player = _menu_bgm.start_preloaded_bgm(host.get_tree())
	if bgm_player != null:
		if (
			bgm_finished_callback.is_valid()
			and not bgm_player.is_connected("finished", bgm_finished_callback)
		):
			bgm_player.connect("finished", bgm_finished_callback)
		if bgm_player.stream != null:
			bgm_loop_enabled = true

	MainMenuAudioStreamPolicy.ensure_bus(
		SFX_BUS_NAME,
		MainMenuAudioController.DEFAULT_SFX_VOLUME
	)
	click_voice_player = _create_voice_player(host, "ClickMotionVoice")
	confirm_voice_player = _create_voice_player(host, "ConfirmIntroVoice")
	difficulty_select_player = _create_sfx_player(
		host,
		"DifficultySelectSfx",
		DIFFICULTY_SELECT_SOUND_PATH,
		DIFFICULTY_SELECT_GAIN_DB
	)
	battle_entry_player = _create_sfx_player(
		host,
		"CharacterSelectBattleEntrySfx",
		BATTLE_ENTRY_SOUND_PATH,
		BATTLE_ENTRY_GAIN_DB
	)


func on_bgm_finished(host_inside_tree: bool) -> void:
	if not bgm_loop_enabled or bgm_muted:
		return
	if bgm_player == null or bgm_player.stream == null or not host_inside_tree:
		return
	bgm_player.play()


func toggle_bgm(tree: SceneTree) -> bool:
	bgm_muted = bool(_menu_bgm.toggle_preloaded_bgm(tree))
	bgm_player = _menu_bgm.bgm_player
	return bgm_muted


func play_difficulty_select() -> void:
	if difficulty_select_player == null or difficulty_select_player.stream == null:
		return
	difficulty_select_player.stop()
	difficulty_select_player.play()


func play_battle_entry(tree: SceneTree) -> bool:
	if (
		battle_entry_player == null
		or battle_entry_player.stream == null
		or tree == null
		or tree.root == null
	):
		return false
	var player := battle_entry_player
	battle_entry_player = null
	player.reparent(tree.root)
	var cleanup_callable := Callable(player, "queue_free")
	if not player.finished.is_connected(cleanup_callable):
		player.finished.connect(cleanup_callable, CONNECT_ONE_SHOT)
	player.play()
	return true


func prepare_click_voice(character: Dictionary) -> void:
	if click_voice_player == null:
		return
	# A silent reaction must clear any previous character's delayed/loaded
	# click voice before the normal confirm-voice fallback is considered.
	stop_click_voice()
	if bool(character.get("click_motion_voice_disabled", false)):
		return
	var path := str(character.get("click_motion_voice_path", ""))
	if path == "":
		path = str(character.get("confirm_intro_voice_path", ""))
	if path == "":
		return
	var stream := ProjectResourceLoader.load_audio_stream(path)
	if stream == null:
		return
	click_voice_player.stream = stream
	click_voice_player.volume_db = float(character.get(
		"click_motion_voice_volume_db",
		character.get("confirm_intro_voice_volume_db", -5.0)
	))
	click_voice_delay_remaining = max(0.0, float(character.get(
		"click_motion_voice_delay",
		character.get("confirm_intro_voice_delay", 0.0)
	)))
	click_voice_pending = true
	if click_voice_delay_remaining <= 0.0:
		update_click_voice(0.0)


func update_click_voice(delta: float) -> void:
	if not click_voice_pending:
		return
	click_voice_delay_remaining -= delta
	if click_voice_delay_remaining > 0.0:
		return
	click_voice_pending = false
	click_voice_delay_remaining = 0.0
	if click_voice_player != null and click_voice_player.stream != null:
		click_voice_player.play()


func stop_click_voice() -> void:
	click_voice_pending = false
	click_voice_delay_remaining = 0.0
	if click_voice_player != null:
		click_voice_player.stop()
		click_voice_player.stream = null


func prepare_confirm_voice(character: Dictionary) -> void:
	if confirm_voice_player == null:
		return
	var path := str(character.get("confirm_intro_voice_path", ""))
	if path == "":
		return
	var stream := ProjectResourceLoader.load_audio_stream(path)
	if stream == null:
		return
	confirm_voice_player.stop()
	confirm_voice_player.stream = stream
	confirm_voice_player.volume_db = float(character.get("confirm_intro_voice_volume_db", -6.0))
	confirm_voice_delay_remaining = max(0.0, float(character.get("confirm_intro_voice_delay", 0.0)))
	confirm_voice_pending = true
	if confirm_voice_delay_remaining <= 0.0:
		update_confirm_voice(0.0)


func update_confirm_voice(delta: float) -> void:
	if not confirm_voice_pending:
		return
	confirm_voice_delay_remaining -= delta
	if confirm_voice_delay_remaining > 0.0:
		return
	confirm_voice_pending = false
	confirm_voice_delay_remaining = 0.0
	if confirm_voice_player != null and confirm_voice_player.stream != null:
		confirm_voice_player.play()


func stop_confirm_voice() -> void:
	confirm_voice_pending = false
	confirm_voice_delay_remaining = 0.0
	if confirm_voice_player != null:
		confirm_voice_player.stop()
		confirm_voice_player.stream = null


func teardown(bgm_finished_callback: Callable = Callable()) -> void:
	button_audio.teardown()
	bgm_loop_enabled = false
	stop_click_voice()
	stop_confirm_voice()
	_dispose_audio_player(difficulty_select_player)
	_dispose_audio_player(battle_entry_player)
	# 공유 /root 메뉴 BGM 플레이어는 정지·해제하지 않는다 — 전투 씬의
	# 스테이지 로딩 화면과 메인메뉴 복귀가 이어받는다. 콜백 연결만 푼다.
	if bgm_player != null and is_instance_valid(bgm_player):
		if bgm_finished_callback.is_valid() and bgm_player.is_connected("finished", bgm_finished_callback):
			bgm_player.disconnect("finished", bgm_finished_callback)
	_dispose_audio_player(click_voice_player)
	_dispose_audio_player(confirm_voice_player)
	bgm_player = null
	difficulty_select_player = null
	battle_entry_player = null
	click_voice_player = null
	confirm_voice_player = null


func _create_voice_player(host: Node, player_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.bus = SFX_BUS_NAME
	host.add_child(player)
	return player


func _create_sfx_player(
	host: Node,
	player_name: String,
	stream_path: String,
	volume_db: float
) -> AudioStreamPlayer:
	var player := _create_voice_player(host, player_name)
	player.volume_db = volume_db
	player.stream = ProjectResourceLoader.load_audio_stream(
		stream_path,
		"Missing character-select SFX: %s",
		"Failed to load character-select SFX: %s"
	)
	return player


func _dispose_audio_player(player: AudioStreamPlayer, finished_callback: Callable = Callable()) -> void:
	if player == null:
		return
	if finished_callback.is_valid() and player.is_connected("finished", finished_callback):
		player.disconnect("finished", finished_callback)
	if player.playing:
		player.stop()
	player.stream = null
	if player.get_parent() != null:
		player.get_parent().remove_child(player)
	player.free()
