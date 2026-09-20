extends RefCounted

# 마지막으로 고른 난이도(리그) 저장소. 캐릭터 선택 화면에서 고른 수련/격전/
# 극한/초월이 게임을 껐다 켜도 그대로 복원되도록 user:// 에 기록한다.
# GameSelectionState.league_mode 가 세션 안의 진실이고 이 파일은 그 첫 시드다.
# 온라인 강제 champion, 둑탑 이어하기 세션 복원처럼 사용자가 직접 고르지 않은
# 값은 여기 쓰지 않는다(쓰기 소유자: character_select_screen._select_league_mode,
# 부스 리셋 exhibition_reset_handler).

const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")

const SETTINGS_PATH := "user://league_settings.cfg"
const SETTINGS_SCHEMA_VERSION := 1
const SETTINGS_SECTION := "league"
const SETTINGS_SCHEMA_KEY := "schema_version"
const SETTINGS_LEAGUE_MODE_KEY := "mode"
const DEFAULT_LEAGUE_MODE := "junior"
const LEAGUE_MODES: Array[String] = ["junior", "champion", "limit", "mythic"]

static var _cached_league_mode := ""

# 테스트 전용 설정 파일 경로 seam: 저장까지 포함한 전체 실경로를 스크래치
# 파일로 돌린다 — 스모크가 실 사용자 설정(SETTINGS_PATH)에 어떤 쓰기도 하지
# 않게 하며, 도중 크래시 잔재도 스크래치 파일뿐이다. 빈 문자열로 해제.
static var _test_settings_path_override := ""


static func get_league_mode() -> String:
	if not _cached_league_mode.is_empty():
		return _cached_league_mode
	var config := _load_settings()
	_cached_league_mode = normalize_saved_league_mode(
		str(config.get_value(SETTINGS_SECTION, SETTINGS_LEAGUE_MODE_KEY, DEFAULT_LEAGUE_MODE))
	)
	return _cached_league_mode


static func set_league_mode(mode: String) -> String:
	var normalized := normalize_saved_league_mode(mode)
	_cached_league_mode = normalized
	var config := _load_settings()
	config.set_value(SETTINGS_SECTION, SETTINGS_SCHEMA_KEY, SETTINGS_SCHEMA_VERSION)
	config.set_value(SETTINGS_SECTION, SETTINGS_LEAGUE_MODE_KEY, normalized)
	if config.save(_settings_path()) != OK:
		print_verbose("Failed to save league settings: %s" % _settings_path())
	return normalized


static func normalize_saved_league_mode(mode: String) -> String:
	# 공용 정규화(BattleSceneConfig)는 모르는 값을 champion 으로 흡수한다. 저장
	# 파일의 빈 값/손상 값은 첫 실행 기본(junior)으로 돌린다 — 파일이 깨졌다고
	# 난이도가 몰래 올라가면 안 된다.
	var key := mode.strip_edges().to_lower().replace(" ", "").replace("_", "").replace("-", "")
	if key.ends_with("league"):
		key = key.trim_suffix("league")
	if not LEAGUE_MODES.has(key):
		return DEFAULT_LEAGUE_MODE
	return BattleSceneConfig.normalize_league_mode(key)


static func reset_cache_for_tests() -> void:
	_cached_league_mode = ""


static func set_test_settings_path_override(path: String) -> void:
	_test_settings_path_override = path
	_cached_league_mode = ""


static func _settings_path() -> String:
	if not _test_settings_path_override.is_empty():
		return _test_settings_path_override
	return SETTINGS_PATH


static func _load_settings() -> ConfigFile:
	var config := ConfigFile.new()
	if FileAccess.file_exists(_settings_path()):
		var result := config.load(_settings_path())
		if result != OK:
			return ConfigFile.new()
	return config
