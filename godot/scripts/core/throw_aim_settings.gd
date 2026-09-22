extends RefCounted

# 투척류 아이템 조준 방식 설정 (ESC → 설정 → 게임 탭, 사용자 2026-09-22).
# manual = 번호키/슬롯 클릭으로 아이템을 들고 마우스로 겨눈 뒤 좌클릭으로 던진다(포인터 조준 홀드,
# active_item_throw_aim.gd). auto = 종전처럼 사용 즉시 보스 쪽으로 던진다(자동 조준).
# 저장은 user://gameplay_settings.cfg [gameplay] throw_aim_mode. 진동 감도 설정과 같은 정적 캐시 패턴.

const SETTINGS_PATH := "user://gameplay_settings.cfg"
const SETTINGS_SCHEMA_VERSION := 1
const SETTINGS_SECTION := "gameplay"
const SETTINGS_SCHEMA_KEY := "schema_version"
const SETTINGS_THROW_AIM_MODE_KEY := "throw_aim_mode"

const THROW_AIM_MODE_AUTO := "auto"
const THROW_AIM_MODE_MANUAL := "manual"
const THROW_AIM_MODE_DEFAULT := THROW_AIM_MODE_MANUAL
const THROW_AIM_MODES: Array[String] = [THROW_AIM_MODE_AUTO, THROW_AIM_MODE_MANUAL]

static var _cached_throw_aim_mode := ""


static func get_throw_aim_mode() -> String:
	if not _cached_throw_aim_mode.is_empty():
		return _cached_throw_aim_mode
	var config := _load_settings()
	_cached_throw_aim_mode = normalize_throw_aim_mode(
		str(config.get_value(SETTINGS_SECTION, SETTINGS_THROW_AIM_MODE_KEY, THROW_AIM_MODE_DEFAULT))
	)
	return _cached_throw_aim_mode


static func set_throw_aim_mode(mode: String) -> String:
	var normalized := normalize_throw_aim_mode(mode)
	_cached_throw_aim_mode = normalized
	var config := _load_settings()
	config.set_value(SETTINGS_SECTION, SETTINGS_SCHEMA_KEY, SETTINGS_SCHEMA_VERSION)
	config.set_value(SETTINGS_SECTION, SETTINGS_THROW_AIM_MODE_KEY, normalized)
	config.save(SETTINGS_PATH)
	return normalized


static func cycle_throw_aim_mode(direction: int) -> String:
	if direction == 0:
		return get_throw_aim_mode()
	var index := THROW_AIM_MODES.find(get_throw_aim_mode())
	if index < 0:
		index = THROW_AIM_MODES.find(THROW_AIM_MODE_DEFAULT)
	var step := 1 if direction >= 0 else -1
	return set_throw_aim_mode(THROW_AIM_MODES[(index + step + THROW_AIM_MODES.size()) % THROW_AIM_MODES.size()])


static func reset_throw_aim_mode() -> String:
	return set_throw_aim_mode(THROW_AIM_MODE_DEFAULT)


static func normalize_throw_aim_mode(mode: String) -> String:
	var trimmed := mode.strip_edges().to_lower()
	if THROW_AIM_MODES.has(trimmed):
		return trimmed
	return THROW_AIM_MODE_DEFAULT


static func is_manual_throw_aim() -> bool:
	return get_throw_aim_mode() == THROW_AIM_MODE_MANUAL


# 씰 전용: 디스크를 다시 읽게 캐시를 비운다.
static func clear_cache_for_tests() -> void:
	_cached_throw_aim_mode = ""


static func _load_settings() -> ConfigFile:
	var config := ConfigFile.new()
	if FileAccess.file_exists(SETTINGS_PATH):
		if config.load(SETTINGS_PATH) != OK:
			return ConfigFile.new()
	return config
