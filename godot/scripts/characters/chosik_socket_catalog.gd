extends RefCounted

# 초식 소켓 강화 카탈로그. 기획 정본: docs/chosik_socket_upgrade_design.md
# 수직 슬라이스(2026-09-27): 세린 선풍각(shadow_step) 하나만 강화할 수 있다.
# 값은 전부 데이터로 두고, 런타임·UI 는 이 파일의 함수로만 읽는다.

const RuntimePerkProgression := preload("res://scripts/characters/runtime_perk_progression.gd")

# 슬라이스 되돌리기 스위치. false 면 소켓 상태가 있어도 선풍각은 예전처럼 천각심법을 읽고,
# 보상 화면에 초식 강화 입구가 열리지 않는다.
const FEATURE_ENABLED := true

const MIN_TIER := 1
const MAX_TIER := 5
const SOCKET_COUNT := 4
# 도달하는 단마다 고정 무혼 비용(사용자 2026-09-27). 무공 강화 카운터와 공유하지 않는다.
const TIER_COSTS := {2: 4, 3: 5, 4: 6, 5: 7}

const BRANCH_SEOMYEONG := "seomyeong" # 섬영계(閃影系): 빠르고 정확한 발
const BRANCH_YEOMAM := "yeomam" # 염암계(炎巖系): 보스를 굳히고 불로 밀어내는 발

const SKILL_SHADOW_STEP := "shadow_step"

const SKILLS := {
	SKILL_SHADOW_STEP: {
		"character": "viper",
		"branches": [BRANCH_SEOMYEONG, BRANCH_YEOMAM],
		# 아이콘 기준 비율 좌표. 채우는 순서 = 잔상 → 붉은 매듭 → 금빛 V → 발끝
		# (순간이동해서 차는 흐름). 실측: viper_shadow_step_skill_orb_watercolor_unified_v1.png.
		# 소켓 좌표는 아이콘 그림마다 다르다(파일 이름 → 채우는 순서대로 4점).
		"socket_uvs_by_icon": {
			# 수채화 당혜: 잔상 → 붉은 매듭 → 금빛 V → 발끝.
			"viper_shadow_step_skill_orb_watercolor_unified_v1.png": [
				Vector2(0.815, 0.455),
				Vector2(0.672, 0.418),
				Vector2(0.478, 0.470),
				Vector2(0.205, 0.425),
			],
			# 푸른 화살 구슬: 되돌아갈 자리 표식 → 화살 꼬리 → 화살 머리 → 그림자.
			"viper_shadow_step_skill_orb.png": [
				Vector2(0.735, 0.765),
				Vector2(0.705, 0.405),
				Vector2(0.320, 0.255),
				Vector2(0.245, 0.575),
			],
		},
		# 종파 선택 화면의 틀 없는 큰 그림에 쓸 부분(아이콘 기준 비율 사각형). 둥근 금테(반지름 약 0.445 부터)가
		# 들어오지 않게 가로·세로 반폭을 0.445 아래로 잡는다. 사각 끝에 걸친 금테·투명 모서리는 번짐 덮개가 덮는다.
		"branch_art_region_by_icon": {
			# 수채화 당혜: 발끝부터 잔상까지 가로로 길게.
			"viper_shadow_step_skill_orb_watercolor_unified_v1.png": Rect2(0.08, 0.26, 0.84, 0.46),
			# 푸른 화살 구슬: 화살 머리·그림자·표식이 위아래로 퍼져 거의 정사각.
			"viper_shadow_step_skill_orb.png": Rect2(0.08, 0.09, 0.84, 0.82),
		},
	},
}
# 모르는 그림은 둥근 테 안에 드는 가운데 정사각형만 쓴다.
const DEFAULT_BRANCH_ART_REGION := Rect2(0.19, 0.19, 0.62, 0.62)

# 구슬(소켓)끼리 이 거리(아이콘 폭 대비)보다 가깝지 않게 서로 밀어낸다(사용자 2026-10-06 "구슬이 너무 가까이 붙어있는
# 경우가 있음 이런건 없애줘"). 강화 화면 구슬의 금테 바깥 지름이 아이콘 폭의 0.16, 카드 소켓은 몸통 0.17 에 십자 가시 끝이
# 가운데에서 0.12 까지 뻗어서, 0.25 면 강화 화면 구슬 사이에 구슬 반 개 남짓 틈이 남고 카드 가시 끝끼리도 닿지 않는다.
const SOCKET_MIN_SPACING_UV := 0.25
# 밀린 구슬이 원판 테두리에도 붙지 않게 아이콘 가운데에서 이 거리 안에 둔다(강화 화면에서 금테 바깥과 원판 테두리 사이에
# 금테 반지름 넘게 틈이 남는다).
const SOCKET_MAX_CENTER_DISTANCE_UV := 0.36
static var _spaced_uv_cache: Dictionary = {}

# 종파 색. 색 변화는 아이콘 자체를 물들인다(위에 그림을 얹지 않는다).
const BRANCHES := {
	BRANCH_SEOMYEONG: {
		"order": 0,
		"tint": Color(0.06, 0.05, 0.10),
		"highlight": Color(0.66, 0.58, 1.0),
		"socket_glow": Color(0.72, 0.64, 1.0),
		"plate": Color(0.25, 0.16, 0.40), # 종파 선택 화면 이름 붓띠
	},
	BRANCH_YEOMAM: {
		"order": 1,
		"tint": Color(0.84, 0.16, 0.08),
		"highlight": Color(1.0, 0.72, 0.30),
		"socket_glow": Color(1.0, 0.52, 0.18),
		"plate": Color(0.43, 0.09, 0.07),
	},
}

# 물들이기 목표 색(아이콘 밝기 × 이 색). 섬영계는 검게, 염암계는 붉게(사용자 2026-09-27).
# 1 을 넘는 값은 밝은 부분을 더 밝게 물들인다(푸른 화살이 붉은 불꽃으로 읽히도록).
const ICON_TINT_TARGET := {
	BRANCH_SEOMYEONG: Color(0.46, 0.40, 0.64),
	BRANCH_YEOMAM: Color(1.70, 0.52, 0.26),
}
# 색 변화 강도(단 → 0..1). 1단은 원본 그대로.
# 2단부터 따뜻함·어둠이 읽히도록 조정(푸른 그림에 붉은빛을 얹으면 약한 세기에서 흐려 보인다, 2026-09-28 실측).
const TINT_STRENGTH_BY_TIER := {1: 0.0, 2: 0.42, 3: 0.60, 4: 0.76, 5: 0.90}

# 염암계 표(단 → 값). 5단은 4단 값을 유지하고 완성 보상이 붙는다.
const YEOMAM_READ_BONUS := {2: 0.04, 3: 0.07, 4: 0.10, 5: 0.10}
const YEOMAM_KNOCKBACK_CHANCE_PCT := {2: 17, 3: 30, 4: 45, 5: 45}
const YEOMAM_GUARD_FIRE_KNOCKBACK_PCT := 150

# 5단 완성 보상 중 "초식 강화 옵션"(공통). 세 번째 카드에 하나가 나온다.
const OPTION_COOLDOWN := "chosik_option_cooldown"
const OPTION_GAUGE_COST := "chosik_option_gauge_cost"
const OPTION_BRANCH_EFFECT := "chosik_option_branch_effect"
const OPTION_IDS := [OPTION_COOLDOWN, OPTION_GAUGE_COST, OPTION_BRANCH_EFFECT]
const OPTION_COOLDOWN_MULT := 0.70
const OPTION_GAUGE_COST_REDUCTION := 50.0
const OPTION_BRANCH_EFFECT_MULT := 1.5
const OPTION_GAUGE_COST_FLOOR := 10.0
const COMPLETION_KIND_BYPRODUCT := "byproduct"
const COMPLETION_KIND_OPTION := "option"
const COMPLETION_BYPRODUCT_CARD_COUNT := 2
const COMPLETION_CARD_COUNT := 3


static func is_enabled() -> bool:
	return FEATURE_ENABLED


static func is_supported_skill(skill_id: String) -> bool:
	return FEATURE_ENABLED and SKILLS.has(skill_id)


static func get_supported_skill_ids() -> Array[String]:
	var ids: Array[String] = []
	if not FEATURE_ENABLED:
		return ids
	for key: Variant in SKILLS.keys():
		ids.append(str(key))
	return ids


static func get_character_for_skill(skill_id: String) -> String:
	return str((SKILLS.get(skill_id, {}) as Dictionary).get("character", ""))


static func get_branches_for_skill(skill_id: String) -> Array[String]:
	var result: Array[String] = []
	var entry: Dictionary = SKILLS.get(skill_id, {})
	for value: Variant in entry.get("branches", []):
		result.append(str(value))
	return result


static func is_valid_branch(skill_id: String, branch: String) -> bool:
	return branch in get_branches_for_skill(skill_id)


# icon_path 의 파일 이름으로 좌표를 고른다. 모르는 그림이면 첫 등록 그림의 좌표로 대신한다.
# 적어 둔 특징 부위 좌표에서 출발해 너무 가까운 구슬끼리 밀어낸 좌표를 돌려준다(space_socket_uvs, 그림마다 한 번 계산).
static func get_socket_uvs(skill_id: String, icon_path: String = "") -> Array[Vector2]:
	var result: Array[Vector2] = []
	var entry: Dictionary = SKILLS.get(skill_id, {})
	var by_icon: Dictionary = entry.get("socket_uvs_by_icon", {})
	if by_icon.is_empty():
		return result
	var icon_file := icon_path.get_file()
	if not by_icon.has(icon_file):
		icon_file = str(by_icon.keys()[0])
	var cache_key := "%s|%s" % [skill_id, icon_file]
	if not _spaced_uv_cache.has(cache_key):
		_spaced_uv_cache[cache_key] = space_socket_uvs(get_authored_socket_uvs(skill_id, icon_file))
	for value: Variant in _spaced_uv_cache[cache_key] as Array:
		result.append(value as Vector2)
	return result


# 종파 선택 화면에서 틀 없이 크게 그릴 아이콘 부분(비율 사각형). icon_path 의 파일 이름으로 고른다.
static func get_branch_art_region(skill_id: String, icon_path: String = "") -> Rect2:
	var by_icon: Dictionary = (SKILLS.get(skill_id, {}) as Dictionary).get("branch_art_region_by_icon", {})
	var value: Variant = by_icon.get(icon_path.get_file(), null)
	return value as Rect2 if value is Rect2 else DEFAULT_BRANCH_ART_REGION


static func get_branch_plate_color(branch: String) -> Color:
	return get_branch_data(branch).get("plate", Color(0.25, 0.18, 0.12))


# 적어 둔 그대로의 좌표(밀어내기 전). 시험과 좌표 조정용.
static func get_authored_socket_uvs(skill_id: String, icon_file: String) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var by_icon: Dictionary = (SKILLS.get(skill_id, {}) as Dictionary).get("socket_uvs_by_icon", {})
	var values: Variant = by_icon.get(icon_file, [])
	if values is Array:
		for value: Variant in values as Array:
			if value is Vector2:
				result.append(value)
	return result


# 두 구슬이 SOCKET_MIN_SPACING_UV 보다 가까우면 잇는 선을 따라 반씩 밀어내고, 원판 밖으로 나간 구슬은 안으로 당긴다.
# 결과가 같은 입력에 늘 같도록 순서대로 되풀이한다(난수 없음).
static func space_socket_uvs(authored: Array[Vector2]) -> Array[Vector2]:
	var points: Array[Vector2] = authored.duplicate()
	var center := Vector2(0.5, 0.5)
	for _pass in range(64):
		var moved := false
		for i in range(points.size()):
			for j in range(i + 1, points.size()):
				var offset := points[j] - points[i]
				var distance := offset.length()
				if distance >= SOCKET_MIN_SPACING_UV - 0.0001:
					continue
				var direction := offset / distance if distance > 0.0001 else Vector2.RIGHT
				var push := (SOCKET_MIN_SPACING_UV - distance) * 0.5
				points[i] -= direction * push
				points[j] += direction * push
				moved = true
		for index in range(points.size()):
			var from_center := points[index] - center
			if from_center.length() > SOCKET_MAX_CENTER_DISTANCE_UV:
				points[index] = center + from_center.normalized() * SOCKET_MAX_CENTER_DISTANCE_UV
		if not moved:
			break
	return points


# 아이콘 물들이기 색: rgb = 종파 목표 색, a = 단 세기(chosik_socket_icon_colorize.gd).
# 1단·종파 없음은 흰색(원본 그대로).
static func get_icon_tint(branch: String, tier: int) -> Color:
	var strength := get_tint_strength(tier)
	if not ICON_TINT_TARGET.has(branch) or strength <= 0.0:
		return Color.WHITE
	var target: Color = ICON_TINT_TARGET[branch]
	return Color(target.r, target.g, target.b, strength)


static func clamp_tier(tier: int) -> int:
	return clampi(tier, MIN_TIER, MAX_TIER)


static func get_filled_socket_count(tier: int) -> int:
	return clampi(tier - MIN_TIER, 0, SOCKET_COUNT)


static func get_cost_for_target_tier(target_tier: int) -> int:
	return int(TIER_COSTS.get(target_tier, -1))


static func get_next_tier_cost(current_tier: int) -> int:
	return get_cost_for_target_tier(current_tier + 1)


static func get_branch_data(branch: String) -> Dictionary:
	return (BRANCHES.get(branch, {}) as Dictionary).duplicate(true)


static func get_tint_color(branch: String) -> Color:
	return (BRANCHES.get(branch, {}) as Dictionary).get("tint", Color.WHITE)


static func get_highlight_color(branch: String) -> Color:
	return (BRANCHES.get(branch, {}) as Dictionary).get("highlight", Color.WHITE)


static func get_socket_glow_color(branch: String) -> Color:
	return (BRANCHES.get(branch, {}) as Dictionary).get("socket_glow", Color(1.0, 0.86, 0.52))


static func get_tint_strength(tier: int) -> float:
	return float(TINT_STRENGTH_BY_TIER.get(clamp_tier(tier), 0.0))


# 섬영계는 천각심법 레인을 그대로 옮긴다: 2단 = 1성, 3단 = 2성, 4단 이상 = 극성.
static func get_seomyeong_lane_level(tier: int) -> int:
	return clampi(tier - 1, 0, 3)


static func get_branch_effect_mult(completion: Dictionary) -> float:
	if str(completion.get("kind", "")) == COMPLETION_KIND_OPTION and str(completion.get("id", "")) == OPTION_BRANCH_EFFECT:
		return OPTION_BRANCH_EFFECT_MULT
	return 1.0


static func get_seomyeong_aim_gain(tier: int, effect_mult: float = 1.0) -> float:
	var level := get_seomyeong_lane_level(tier)
	if level <= 0:
		return 0.0
	return minf(0.90, RuntimePerkProgression.get_value("kick_enhance", "runtime_aim_gain", level) * effect_mult)


static func get_seomyeong_hit_speed_bonus(tier: int, effect_mult: float = 1.0) -> float:
	var level := get_seomyeong_lane_level(tier)
	if level <= 0:
		return 0.0
	return RuntimePerkProgression.get_value("kick_enhance", "runtime_hit_speed_bonus", level) * effect_mult


static func get_seomyeong_prep_reduction(tier: int, effect_mult: float = 1.0) -> float:
	var level := get_seomyeong_lane_level(tier)
	if level <= 0:
		return 0.0
	return minf(0.90, RuntimePerkProgression.get_value("kick_enhance", "prep_reduction", level) * effect_mult)


# 표시 수치는 천각심법 문구 값 그대로(정밀도 10/23/40%, 공속 15/35/60%, 준비 9/20/35%).
static func get_seomyeong_display_values(tier: int, effect_mult: float = 1.0) -> Dictionary:
	var level := get_seomyeong_lane_level(tier)
	if level <= 0:
		return {"precision": 0, "speed": 0, "prep": 0}
	return {
		"precision": int(round(RuntimePerkProgression.get_value("kick_enhance", "authored_precision_pct", level) * effect_mult)),
		"speed": int(round(RuntimePerkProgression.get_value("kick_enhance", "authored_speed_pct", level) * effect_mult)),
		"prep": int(round(get_seomyeong_prep_reduction(tier, effect_mult) * 100.0)),
	}


static func get_yeomam_read_bonus(tier: int, effect_mult: float = 1.0) -> float:
	return clampf(float(YEOMAM_READ_BONUS.get(clamp_tier(tier), 0.0)) * effect_mult, 0.0, 1.0)


static func get_yeomam_knockback_chance_pct(tier: int, effect_mult: float = 1.0) -> int:
	return clampi(int(round(float(YEOMAM_KNOCKBACK_CHANCE_PCT.get(clamp_tier(tier), 0)) * effect_mult)), 0, 100)


static func get_yeomam_display_values(tier: int, effect_mult: float = 1.0) -> Dictionary:
	return {
		"stagger": int(round(get_yeomam_read_bonus(tier, effect_mult) * 100.0)),
		"knockback": get_yeomam_knockback_chance_pct(tier, effect_mult),
	}


static func is_option_id(option_id: String) -> bool:
	return option_id in OPTION_IDS
