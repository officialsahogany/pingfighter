extends RefCounted

const TowerAuditionBuildConfig := preload(
	"res://scripts/tower_ascent/tower_audition_build_config.gd"
)
const VERTICAL_SLICE_ENV_KEY := "TOWER_ASCENT_VERTICAL_SLICE"
# Tower Ascent is the default production flow in the main Godot project.
# Keep an explicit environment OFF as the reversible legacy-campaign QA route.
const DEFAULT_VERTICAL_SLICE_ENABLED := true
# 신선계(끝 층 다음, 10층 이후): 11층 4천왕 연전과 12층 진엔딩이 생산 경로에 아직 배선되지 않았다
# (생산 호출자 0, 11층 묶음 슬롯 해석이 비어 도착이 막힌다). 그래서 기본은 꺼 두고, 재클리어 엔딩 선택의
# "더 오른다"를 숨긴다(사용자 2026-10-07, 9층 엔딩 수정과 함께). 환경 변수로 켜면 개발 중인 길을 시험한다.
const IMMORTAL_REALM_ENV_KEY := "TOWER_ASCENT_IMMORTAL_REALM"
const DEFAULT_IMMORTAL_REALM_ENABLED := false

static var _vertical_slice_override: int = -1
static var _immortal_realm_override: int = -1


static func is_ember_rules_enabled() -> bool:
	return OS.get_environment("TOWER_ASCENT_EMBER_RULES").strip_edges().to_lower() not in ["0", "false", "no", "off"]


static func is_vertical_slice_enabled() -> bool:
	if _vertical_slice_override >= 0:
		return _vertical_slice_override == 1
	var raw_value := OS.get_environment(VERTICAL_SLICE_ENV_KEY).strip_edges().to_lower()
	return resolve_vertical_slice_enabled(
		raw_value,
		OS.has_feature(TowerAuditionBuildConfig.TEMP_AUDITION_EXPORT_FEATURE),
		DEFAULT_VERTICAL_SLICE_ENABLED
	)


static func resolve_vertical_slice_enabled(
	raw_value: String,
	has_audition_export_feature: bool,
	default_enabled: bool = DEFAULT_VERTICAL_SLICE_ENABLED
) -> bool:
	var normalized := raw_value.strip_edges().to_lower()
	if normalized in ["1", "true", "yes", "on"]:
		return true
	if normalized in ["0", "false", "no", "off"]:
		return false
	return (
		default_enabled
		or TowerAuditionBuildConfig.is_enabled_for_export_feature(
			has_audition_export_feature
		)
	)


static func debug_set_vertical_slice_enabled(enabled: bool) -> void:
	_vertical_slice_override = 1 if enabled else 0


static func debug_clear_vertical_slice_override() -> void:
	_vertical_slice_override = -1


static func is_immortal_realm_enabled() -> bool:
	if _immortal_realm_override >= 0:
		return _immortal_realm_override == 1
	return resolve_immortal_realm_enabled(OS.get_environment(IMMORTAL_REALM_ENV_KEY))


static func resolve_immortal_realm_enabled(
	raw_value: String,
	default_enabled: bool = DEFAULT_IMMORTAL_REALM_ENABLED
) -> bool:
	var normalized := raw_value.strip_edges().to_lower()
	if normalized in ["1", "true", "yes", "on"]:
		return true
	if normalized in ["0", "false", "no", "off"]:
		return false
	return default_enabled


static func debug_set_immortal_realm_enabled(enabled: bool) -> void:
	_immortal_realm_override = 1 if enabled else 0


static func debug_clear_immortal_realm_override() -> void:
	_immortal_realm_override = -1
