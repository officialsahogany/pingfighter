extends SceneTree

# 난이도(리그) 마지막 설정 유지 씰 (사용자 요청 2026-09-20: 초월/극한/수련 등
# 설정해 둔 난이도가 게임을 껐다 켜도 그대로 유지).
#
# 1) LeagueSettings 저장소: 기본 junior, 저장→캐시 초기화(재시작 모사)→복원,
#    손상 값은 champion 이 아니라 junior 로 폴백, 실 user:// 파일 무접촉.
# 2) GameSelectionState: set_league_mode 만 "세션에서 골랐음"을 켜고 둑탑
#    이어하기식 직접 대입은 켜지 않는다.
# 3) 캐릭터 선택 화면 실 씬(_ready → _load_selection_state): 첫 진입은 저장된
#    난이도로 시드하고 세션 상태에도 올린다. 라이브 선택은 저장소에 쓴다.
#    세션에서 이미 정해진 값(온라인 강제 등)은 저장값보다 우선한다.
# 4) 트리 밖 인스턴스의 _select_league_mode 는 저장소에 쓰지 않는다(형제
#    구조 스모크가 실 사용자 설정을 오염시키지 않는 계약).

const LeagueSettings := preload("res://scripts/core/league_settings.gd")
const GameSelectionState := preload("res://scripts/core/game_selection_state.gd")
const CharacterSelectScreen := preload("res://scripts/ui/character_select_screen.gd")
const CharacterSelectScene := preload("res://scenes/character_select.tscn")
const MainMenuAudioController := preload("res://scripts/audio/main_menu_audio_controller.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

var failure_count: int = 0
var _scratch_path := ""
var _real_settings_existed := false
var _real_settings_sha := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_scratch_path = "user://league_mode_persistence_smoke_scratch_%d.cfg" % OS.get_process_id()
	_snapshot_real_settings_file()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_scratch_path))
	_expect(not FileAccess.file_exists(_scratch_path), "the scratch settings path must start absent")
	LeagueSettings.set_test_settings_path_override(_scratch_path)

	_verify_store_roundtrip()
	_verify_store_corrupt_fallback()
	_verify_session_choice_flag()
	_verify_off_tree_select_does_not_persist()
	await _verify_character_select_entry_seed_and_persist()

	LeagueSettings.set_test_settings_path_override("")
	_expect(FileAccess.file_exists(_scratch_path), "the live-selection leg must leave a scratch save behind (proves the real save path ran)")
	_expect(DirAccess.remove_absolute(ProjectSettings.globalize_path(_scratch_path)) == OK, "scratch cleanup must report success")
	_expect(not FileAccess.file_exists(_scratch_path), "the scratch file must be gone after cleanup")
	_verify_real_settings_file_untouched()

	ProjectResourceLoader.clear_caches()
	await process_frame
	await process_frame
	OS.delay_msec(250)
	await process_frame
	await process_frame
	_clear_root_bgm_meta()
	if failure_count > 0:
		quit(1)
		return
	print("league_mode_persistence_smoke: ok")
	quit(0)


func _verify_store_roundtrip() -> void:
	LeagueSettings.reset_cache_for_tests()
	_expect(LeagueSettings.get_league_mode() == "junior", "a fresh profile must default to the junior league")
	_expect(not FileAccess.file_exists(_scratch_path), "reading the default must not create the settings file")

	_expect(LeagueSettings.set_league_mode("mythic") == "mythic", "set_league_mode must return the normalized mode")
	_expect(LeagueSettings.get_league_mode() == "mythic", "the cached mode must follow the last save")
	var config := ConfigFile.new()
	_expect(config.load(_scratch_path) == OK, "saving must exercise the real ConfigFile path (scratch file must load back)")
	_expect(
		int(config.get_value(LeagueSettings.SETTINGS_SECTION, LeagueSettings.SETTINGS_SCHEMA_KEY, -1)) == LeagueSettings.SETTINGS_SCHEMA_VERSION,
		"the saved file must carry the schema version"
	)
	_expect(
		str(config.get_value(LeagueSettings.SETTINGS_SECTION, LeagueSettings.SETTINGS_LEAGUE_MODE_KEY, "")) == "mythic",
		"the saved file must carry the selected league"
	)

	# 재시작 모사: 정적 캐시를 비우면 다음 읽기는 디스크에서 와야 한다.
	LeagueSettings.reset_cache_for_tests()
	_expect(LeagueSettings.get_league_mode() == "mythic", "after a cold cache (restart) the saved league must be restored from disk")

	_expect(LeagueSettings.set_league_mode("Limit League") == "limit", "league spellings must normalize through the shared rule")
	LeagueSettings.reset_cache_for_tests()
	_expect(LeagueSettings.get_league_mode() == "limit", "the normalized league must be what lands on disk")
	_expect(LeagueSettings.set_league_mode("champion") == "champion", "champion must remain a saveable league")
	LeagueSettings.reset_cache_for_tests()
	_expect(LeagueSettings.get_league_mode() == "champion", "champion must round-trip through disk")


func _verify_store_corrupt_fallback() -> void:
	# 손상/빈 값은 공용 정규화의 champion 흡수가 아니라 첫 실행 기본(junior)으로.
	for corrupt_value in ["garbage", "", "   "]:
		var config := ConfigFile.new()
		config.set_value(LeagueSettings.SETTINGS_SECTION, LeagueSettings.SETTINGS_SCHEMA_KEY, LeagueSettings.SETTINGS_SCHEMA_VERSION)
		config.set_value(LeagueSettings.SETTINGS_SECTION, LeagueSettings.SETTINGS_LEAGUE_MODE_KEY, corrupt_value)
		_expect(config.save(_scratch_path) == OK, "corrupt fixture must be written to the scratch path")
		LeagueSettings.reset_cache_for_tests()
		_expect(
			LeagueSettings.get_league_mode() == "junior",
			"a corrupt saved league (%s) must fall back to junior, never champion" % corrupt_value.strip_edges()
		)
	_expect(LeagueSettings.normalize_saved_league_mode("MYTHIC") == "mythic", "saved-league normalization must accept case variants")
	_expect(LeagueSettings.normalize_saved_league_mode("junior_league") == "junior", "saved-league normalization must accept the legacy suffix spelling")
	_expect(LeagueSettings.normalize_saved_league_mode("nonsense") == "junior", "unknown saved values must fall back to junior")


func _verify_session_choice_flag() -> void:
	var state: Node = GameSelectionState.new()
	_expect(not state.has_session_league_choice(), "a fresh GameSelectionState must report no session league choice")
	_expect(str(state.get_selection().get("league_mode", "")) == "junior", "a fresh GameSelectionState must still default to junior for direct battle boots")
	state.set_league_mode("limit")
	_expect(state.has_session_league_choice(), "set_league_mode must mark the session league as chosen")
	_expect(str(state.get_selection().get("league_mode", "")) == "limit", "set_league_mode must still store the normalized league")
	state.free()

	# 둑탑 이어하기(_assign_session)는 필드를 직접 대입한다 — 사용자 선택이 아니다.
	var resumed: Node = GameSelectionState.new()
	resumed.set("league_mode", "champion")
	_expect(not resumed.has_session_league_choice(), "a tower-resume style direct field assignment must not count as a session league choice")
	_expect(str(resumed.get_selection().get("league_mode", "")) == "champion", "direct field assignment must still be visible in the selection")
	resumed.free()

	# 선택 화면 진입 해석기(프로덕션 헬퍼): 세션 미선택이면 저장값을 복원하고
	# 세션 상태에도 올린다. 이미 골랐으면 세션 값을 그대로 쓴다.
	LeagueSettings.set_league_mode("mythic")
	var screen: Control = CharacterSelectScreen.new()
	var fresh: Node = GameSelectionState.new()
	var resolved: String = screen._resolve_entry_league_mode(fresh, fresh.get_selection())
	_expect(resolved == "mythic", "first entry of a session must resolve to the saved league")
	_expect(str(fresh.get_selection().get("league_mode", "")) == "mythic", "first entry must push the saved league into the session state")
	_expect(fresh.has_session_league_choice(), "seeding from the saved league must count as the session choice")
	fresh.set_league_mode("champion")
	var kept: String = screen._resolve_entry_league_mode(fresh, fresh.get_selection())
	_expect(kept == "champion", "once the session chose a league, entry must keep the session value over the saved one")
	_expect(LeagueSettings.get_league_mode() == "mythic", "entry resolution must never write to the saved league")
	fresh.free()
	screen.free()


func _verify_off_tree_select_does_not_persist() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_scratch_path))
	LeagueSettings.reset_cache_for_tests()
	var screen: Control = CharacterSelectScreen.new()
	screen._select_league_mode("mythic")
	_expect(screen.selected_league_mode == "mythic", "off-tree selection must still update the screen state")
	_expect(not FileAccess.file_exists(_scratch_path), "an off-tree screen instance must not write the saved league")
	_expect(LeagueSettings.get_league_mode() == "junior", "an off-tree selection must not change the saved league cache")
	screen.free()


func _verify_character_select_entry_seed_and_persist() -> void:
	var state: Node = root.get_node_or_null("GameSelectionState")
	if state == null:
		state = GameSelectionState.new()
		state.name = "GameSelectionState"
		root.add_child(state)
	_expect(not state.has_session_league_choice(), "this smoke process must reach the select screen without a prior session league choice")
	LeagueSettings.set_league_mode("mythic")
	_clear_root_bgm_meta()
	MainMenuAudioController.release_preloaded_bgm_player(self)
	await process_frame

	# 실 씬 _ready → _load_selection_state 관통: 첫 진입은 저장된 난이도.
	var screen: Control = CharacterSelectScene.instantiate()
	screen.auto_start_battle = false
	root.add_child(screen)
	await process_frame
	_expect(screen.selected_league_mode == "mythic", "first character-select entry must show the saved league")
	_expect(str(state.get_selection().get("league_mode", "")) == "mythic", "first entry must seed the session league from the saved league")
	_expect(state.has_session_league_choice(), "first entry must mark the session league as chosen")
	_expect(screen._league_brush_mark_mode == "mythic", "the restored league must own the settled brush mark")

	# 라이브 화면에서 고른 난이도는 저장소에 쓴다.
	screen._select_league_mode("limit")
	_expect(screen.selected_league_mode == "limit", "live selection must update the screen league")
	_expect(str(state.get_selection().get("league_mode", "")) == "limit", "live selection must update the session league")
	LeagueSettings.reset_cache_for_tests()
	_expect(LeagueSettings.get_league_mode() == "limit", "live selection must persist the league to disk")
	screen.free()
	screen = null
	await process_frame

	# 세션에서 정해진 값(온라인 강제 champion 등)은 저장값(limit)보다 우선한다.
	state.set_league_mode("champion")
	screen = CharacterSelectScene.instantiate()
	screen.auto_start_battle = false
	root.add_child(screen)
	await process_frame
	_expect(screen.selected_league_mode == "champion", "re-entry within the session must keep the session league over the saved league")
	_expect(LeagueSettings.get_league_mode() == "limit", "re-entry must not rewrite the saved league")
	screen.free()
	screen = null
	MainMenuAudioController.release_preloaded_bgm_player(self)
	await process_frame


func _snapshot_real_settings_file() -> void:
	_real_settings_existed = FileAccess.file_exists(LeagueSettings.SETTINGS_PATH)
	_real_settings_sha = FileAccess.get_sha256(LeagueSettings.SETTINGS_PATH) if _real_settings_existed else ""


func _verify_real_settings_file_untouched() -> void:
	var exists_now := FileAccess.file_exists(LeagueSettings.SETTINGS_PATH)
	_expect(exists_now == _real_settings_existed, "the real user league settings file must not be created or deleted by this smoke")
	if exists_now and _real_settings_existed:
		_expect(FileAccess.get_sha256(LeagueSettings.SETTINGS_PATH) == _real_settings_sha, "the real user league settings file must not be rewritten by this smoke")


func _clear_root_bgm_meta() -> void:
	if root == null:
		return
	if root.has_meta("bgm_muted"):
		root.remove_meta("bgm_muted")
	if root.has_meta("main_menu_bgm_muted"):
		root.remove_meta("main_menu_bgm_muted")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failure_count += 1
	push_error(message)
