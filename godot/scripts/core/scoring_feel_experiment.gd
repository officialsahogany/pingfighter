extends RefCounted

# 득점의 손맛 실험 스위치 (설계 조사 제안서 B절, 2026-09-29).
#
# 기본값: 실제 플레이(에디터 F5·익스포트)는 보스 다음 스킬 게이지(B7)와 수호령 다음 스킬 게이지만 켠다(사용자
# 2026-10-04 착지 결정 "게이지만 켜서", 수호령 게이지 "시작하자"). 두 게이지는 연출만이라 게임 규칙이 그대로다.
# 흔들림 게이지·정타·기세·득점 박자·적중 예고·조작 커브는 기력·보스 이동·오디오 호출을 바꾸므로 꺼 둔다(사용자가
# 켜서 체감한 뒤 정한다).
# 스크립트 스모크(res://tests·tools 메인 루프)는 이 기본값도 쓰지 않는다(꺼짐). 플래그 파일을 무시하는 것과 같은
# 이유로, 스모크 약 2,000개의 기대값이 실제 플레이 기본값에 끌려가지 않게 한다. 스모크에서 켜려면 env 나
# debug_set_features 를 쓴다.
#
# 켜는 법(우선순위 순):
#   1. 환경 변수 PINGFIGHTER_SCORING_FEEL
#      - "on"/"1"/"true"/"yes": 기본 묶음(흔들림·득점 박자·정타·기세·적중 예고·보스 다음 스킬·수호령 다음 스킬)
#      - "all": 기본 묶음 + 조작 커브
#      - "off"/"0"/"false"/"no": 전부 끔(플래그 파일보다 우선)
#      - 쉼표 목록(예: "stagger,sweet_spot"): 적힌 기능만
#   2. 파일 res://scoring_feel_experiment.flag — 빈 파일이면 기본 묶음, 내용이 있으면 1과 같은 문법.
#   3. 둘 다 없으면 실제 플레이는 GAME_DEFAULT_FEATURES, 스크립트 스모크는 전부 끔.
#
# 온라인 대전은 별도 시뮬레이션(online_match_simulation)이라 이 스위치를 읽지 않는다.
# 판정은 부트 프리웜(scoring_feel_runtime.prewarm_assets_step)에서 한 번 한다. 전투 프레임의
# 첫 조회가 USB 디스크에서 파일을 찾는 일이 없게 하기 위해서다(GRT-003).

const ENV_KEY := "PINGFIGHTER_SCORING_FEEL"
const FLAG_PATH := "res://scoring_feel_experiment.flag"

const FEATURE_STAGGER := "stagger"
const FEATURE_SCORE_BEAT := "score_beat"
const FEATURE_SWEET_SPOT := "sweet_spot"
const FEATURE_MOMENTUM := "momentum"
const FEATURE_CONTROLLED_CURVE := "controlled_curve"
# B6 보스 적중 예고: 준비된 타격 카드가 이번 반환에 발동할 때 보스 곁에 주홍 표식(연출만, 게임플레이 불변).
const FEATURE_HIT_TELEGRAPH := "hit_telegraph"
# B7 보스 다음 스킬 게이지: 보스 왼쪽에 다음 카드 얼굴과 세로 충전 캡슐(연출만, 게임플레이 불변). 사용자 2026-10-03.
const FEATURE_BOSS_NEXT_SKILL := "boss_next_skill"
# 수호령 다음 스킬 게이지: 수호령 몸 왼쪽의 세로 지속시간 바 대신 보스 게이지와 같은 엠블럼·충전 캡슐(0.8배, 남색·금 판).
# 연출만, 게임플레이 불변. 사용자 2026-10-04. 소유자 lingpet_next_skill_gauge(수호령 런타임이 프리웜·틱·그리기).
const FEATURE_GUARDIAN_NEXT_SKILL := "guardian_next_skill"

const DEFAULT_BUNDLE: Array[String] = [
	FEATURE_STAGGER,
	FEATURE_SCORE_BEAT,
	FEATURE_SWEET_SPOT,
	FEATURE_MOMENTUM,
	FEATURE_HIT_TELEGRAPH,
	FEATURE_BOSS_NEXT_SKILL,
	FEATURE_GUARDIAN_NEXT_SKILL,
]
# 실제 플레이 기본값(env·파일이 없을 때). 게임 규칙을 바꾸는 기능을 여기에 넣으면 씰이 RED 가 된다.
const GAME_DEFAULT_FEATURES: Array[String] = [FEATURE_BOSS_NEXT_SKILL, FEATURE_GUARDIAN_NEXT_SKILL]
const ALL_FEATURES: Array[String] = [
	FEATURE_STAGGER,
	FEATURE_SCORE_BEAT,
	FEATURE_SWEET_SPOT,
	FEATURE_MOMENTUM,
	FEATURE_CONTROLLED_CURVE,
	FEATURE_HIT_TELEGRAPH,
	FEATURE_BOSS_NEXT_SKILL,
	FEATURE_GUARDIAN_NEXT_SKILL,
]

const _ON_VALUES: Array[String] = ["1", "true", "yes", "on"]
const _OFF_VALUES: Array[String] = ["0", "false", "no", "off"]

static var _resolved := false
static var _enabled: Dictionary = {}
static var _source := "default_off"
static var _override_active := false


static func prewarm() -> void:
	if _resolved:
		return
	_resolve_from_environment()


static func is_enabled(feature: String) -> bool:
	if not _resolved:
		_resolve_from_environment()
	return bool(_enabled.get(feature, false))


static func is_any_enabled() -> bool:
	if not _resolved:
		_resolve_from_environment()
	return not _enabled.is_empty()


static func get_enabled_features() -> Array[String]:
	if not _resolved:
		_resolve_from_environment()
	var features: Array[String] = []
	for feature in ALL_FEATURES:
		if bool(_enabled.get(feature, false)):
			features.append(feature)
	return features


static func get_source() -> String:
	if not _resolved:
		_resolve_from_environment()
	return _source


# 순수 판정(씰용). env_raw 가 비어 있으면 파일을 보고, 파일도 없으면 game_default 일 때만 실제 플레이 기본값.
# 반환 = {기능 id: true}.
static func resolve_features(env_raw: String, flag_exists: bool, flag_text: String = "", game_default: bool = false) -> Dictionary:
	var env_value := env_raw.strip_edges().to_lower()
	if not env_value.is_empty():
		return _parse(env_value)
	if not flag_exists:
		return _bundle(GAME_DEFAULT_FEATURES) if game_default else {}
	var flag_value := flag_text.strip_edges().to_lower()
	if flag_value.is_empty():
		return _bundle(DEFAULT_BUNDLE)
	return _parse(flag_value)


static func debug_set_features(features: Array) -> void:
	_enabled.clear()
	for feature in features:
		var feature_id := str(feature).strip_edges().to_lower()
		if ALL_FEATURES.has(feature_id):
			_enabled[feature_id] = true
	_resolved = true
	_override_active = true
	_source = "debug_override"


static func debug_clear_override() -> void:
	reset_cache_for_test()


static func reset_cache_for_test() -> void:
	_resolved = false
	_enabled = {}
	_source = "default_off"
	_override_active = false


static func _resolve_from_environment() -> void:
	_resolved = true
	var env_raw := OS.get_environment(ENV_KEY)
	# 플래그 파일은 실제 플레이(에디터 F5·익스포트)만 켠다. 스크립트 스모크(res://tests·tools 메인 루프)는
	# 같은 프로젝트 폴더를 보므로, 파일 하나로 스모크 약 2,000개의 기대값이 바뀌지 않게 파일을 무시한다.
	# 환경 변수는 스모크에서도 읽는다 — A/B 검증 실행을 일부러 켤 수 있어야 한다.
	# 실제 플레이 기본값(GAME_DEFAULT_FEATURES)도 같은 이유로 스모크에서는 쓰지 않는다.
	var automated := is_automated_test_run()
	var flag_exists := not automated and FileAccess.file_exists(FLAG_PATH)
	var flag_text := ""
	if env_raw.strip_edges().is_empty() and flag_exists:
		flag_text = FileAccess.get_file_as_string(FLAG_PATH)
	_enabled = resolve_features(env_raw, flag_exists, flag_text, not automated)
	if not env_raw.strip_edges().is_empty():
		_source = "env"
	elif flag_exists:
		_source = "flag_file"
	elif not automated:
		_source = "game_default"
	else:
		_source = "default_off"


# 메인 루프가 스모크/도구 스크립트(SceneTree 파생)인가. 일반 실행의 메인 루프는 스크립트 없는 SceneTree 다.
static func is_automated_test_run() -> bool:
	var loop := Engine.get_main_loop()
	if loop == null:
		return false
	var script: Variant = loop.get_script()
	if not (script is Script):
		return false
	var path := (script as Script).resource_path
	return path.begins_with("res://tests/") or path.begins_with("res://tools/")


static func _parse(value: String) -> Dictionary:
	if _OFF_VALUES.has(value):
		return {}
	if _ON_VALUES.has(value):
		return _bundle(DEFAULT_BUNDLE)
	if value == "all":
		return _bundle(ALL_FEATURES)
	var result: Dictionary = {}
	for token in value.split(",", false):
		var feature_id := token.strip_edges()
		if ALL_FEATURES.has(feature_id):
			result[feature_id] = true
	return result


static func _bundle(features: Array[String]) -> Dictionary:
	var result: Dictionary = {}
	for feature in features:
		result[feature] = true
	return result
