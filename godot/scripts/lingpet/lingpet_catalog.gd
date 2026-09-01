extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const DEFAULT_PET_ID := "maribo"
const SHARED_GUARDIAN_SPIRIT_EGG_PATH := "res://assets/sprites/lingpet/guardian_spirit_egg_traditional_variant_0_v1.png"
const SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH := "res://assets/sprites/lingpet/guardian_spirit_egg_traditional_crack_stage_1_v1.png"
const SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH := "res://assets/sprites/lingpet/guardian_spirit_egg_traditional_crack_stage_2_v1.png"
const REQUIRED_STAT_KEYS := [
	"patrol_speed_default",
	"patrol_speed_min",
	"patrol_speed_max",
	"catch_width",
	"catch_height",
	"defense_rate",
	"hit_gauge_gain",
	"gauge_gain_bonus_pct",
]
const REQUIRED_VISUAL_KEYS := [
	"egg",
	"egg_crack_1",
	"egg_crack_2",
	"companion_walk",
	"companion_strike",
	"companion_cast",
	"cutin_art",
	"cutin_anim",
	"cutin_dismiss_anim",
	"click_reaction_anim",
]
# S1 정적 정면 프레젠테이션 모델 (2026-08-04 사용자 확정 — 동적 cutin/click "완성"이
# 아니라 정적 폴백이다). "static"이면 동적 정면 3키(cutin_anim / cutin_dismiss_anim /
# click_reaction_anim)를 요구하지 않는 대신, 그 키(+companion_click_reaction_anim)를
# 정의하는 것 자체가 검증 실패다: 소비자들이 8×4·32f / 5×5·25f / 14×7·98f 그리드를
# 하드코딩하므로(acquire_cutin_overlay_host / companion_click_reaction_state) 정지화를
# 그 키에 꽂으면 조각난 프레임으로 그려진다 — 별칭 위장 금지. cutin_art는 계속 필수
# (획득 등장·퇴장·정보창이 전부 이 정적 원화로 폴백). 기존 펫(dynamic, 기본값)의
# 검증은 불변.
const FRONT_PRESENTATION_MODEL_KEY := "front_presentation_model"
const FRONT_PRESENTATION_DYNAMIC := "dynamic"
const FRONT_PRESENTATION_STATIC := "static"
const DYNAMIC_FRONT_VISUAL_KEYS := [
	"cutin_anim",
	"cutin_dismiss_anim",
	"click_reaction_anim",
]
const STATIC_FRONT_FORBIDDEN_VISUAL_KEYS := [
	"cutin_anim",
	"cutin_dismiss_anim",
	"click_reaction_anim",
	"companion_click_reaction_anim",
]
# S3-a 탑다운 탑승 렌더 모델 (docs/lingpet_topdown_mount_render_contract.md §A-1).
# ⚠️ 게이트 자격(MOUNT_SADDLE_SKILL_IDS, 안장 장착)과 렌더 구도(이 필드)는 서로
# 독립 축이다 — 안장 맵에는 온이마루가 이미 있으므로 그 맵을 렌더 계약 기준으로
# 쓰면 탑다운 키 없는 온이마루가 즉시 validate RED 가 된다. 미선언 = 현행
# 목말/일반 유지(문자열 강요 없음), "topdown" 선언 시에만 아래 키들이 필수가 된다.
const MOUNT_PRESENTATION_MODEL_KEY := "mount_presentation_model"
const MOUNT_PRESENTATION_TOPDOWN := "topdown"
const MOUNT_BASE_VISUAL_KEY := "companion_mount_base"
# topdown 선언 펫의 필수 visual_layout 키: 그리드 메타 4값(누락 시 5×5/25 기본값
# 오슬라이스) + 안장 소켓 2값(셀-로컬 px, §B-2).
const MOUNT_TOPDOWN_REQUIRED_LAYOUT_KEYS := [
	"companion_mount_base_cols",
	"companion_mount_base_rows",
	"companion_mount_base_frame_count",
	"companion_mount_base_draw_size",
	"companion_mount_base_saddle_x",
	"companion_mount_base_saddle_y",
]

const REQUIRED_ACTIVE_SKILL_KEYS := [
	"id",
	"runtime_kind",
	"name",
	"description",
	"cooldown",
	"card_texture_path",
]
# S2 permit 분류 (2026-08-05, D1): 액티브 스킬의 발동 모델을 선언적 필드로 구분한다
# (암묵 분기 금지 — slice_plan §2-3). "launch"(기본) = 기존 자동 발동 스킬.
# "interaction_permit" = 장착 자체가 자격인 스킬(안장): 쿨다운 없음(>0이면 검증
# 실패), 자동 무장·launch·skill-host update 대상 아님(runtime_kind가 디스패처
# 미지원 값이라 arm_windup의 has_supported_runtime 게이트에서도 자연 차단),
# 공유 쿨다운을 시작하지도 전달받지도 않는다. 카드는 노출 시점(S7)에 랜딩하므로
# 검증에서 card_texture_path 요구를 면제한다.
const ACTIVATION_MODEL_KEY := "activation_model"
const ACTIVATION_MODEL_LAUNCH := "launch"
const ACTIVATION_MODEL_INTERACTION_PERMIT := "interaction_permit"
# S7 전 노출 차단 (2026-08-05): true면 부화 롤·기본 로드아웃·후보/교체 오퍼·디버그
# 일반 후보에서 제외된다. 명시 장착(normalize_active_skill_id)은 여전히 통과한다 —
# "카탈로그 정의"와 "획득 노출"의 분리. 풀 순서에 기대지 말 것.
const ACQUISITION_LOCKED_KEY := "acquisition_locked"
const REQUIRED_PASSIVE_SKILL_KEYS := [
	"id",
	"name",
	"description",
]

const SKILL_LEVEL_MIN := 1
# Authored and persisted base ranks stop at 3. Enhancement bonuses are resolved
# separately and may raise the effective rank above this ceiling.
const SKILL_LEVEL_MAX := 3
const LEGACY_AUTHORED_LEVEL_SPAN := 4.0
const DEFAULT_ACTIVE_SKILL_LEVEL := 1
const DEFAULT_PASSIVE_SKILL_LEVEL := 1
const DEFAULT_ACTIVE_SLOT_COUNT := 1
const MAX_ACTIVE_SLOT_COUNT := 2
const DEFAULT_PASSIVE_SLOT_COUNT := 1
const MAX_PASSIVE_SLOT_COUNT := 2
const DEFAULT_ACTIVE_SKILL_SENTINEL := "__default_active_skill__"
const ACTIVE_COOLDOWN_REDUCTION_PCT_BY_LEVEL := [0.0, 5.28, 12.0]
const ACTIVE_WINDUP_REDUCTION_PCT_BY_LEVEL := [0.0, 3.52, 8.0]
const MIN_ACTIVE_COOLDOWN_SECONDS := 1.0
const MIN_ACTIVE_WINDUP_SECONDS := 0.05
const MIN_RING_DASH_REAPPEAR_DELAY_SECONDS := 0.01
const MIN_RING_DASH_DISTANCE := 0.0
const MIN_DWARF_SHRINK_SCALE := 0.20
const MIN_BOSS_SLOW_MULTIPLIER := 0.05
const MIN_SKELETON_ARCHER_TIMING_SECONDS := 0.05
const MIN_SELF_STUN_SECONDS := 0.0
const LEVEL_VALUE_NUMERIC_FLOORS := {
	"cooldown": MIN_ACTIVE_COOLDOWN_SECONDS,
	"windup_seconds": MIN_ACTIVE_WINDUP_SECONDS,
	"ring_dash_reappear_delay_seconds": MIN_RING_DASH_REAPPEAR_DELAY_SECONDS,
	"ring_dash_cooldown_seconds": MIN_ACTIVE_COOLDOWN_SECONDS,
	"ring_dash_min_distance": MIN_RING_DASH_DISTANCE,
	"shrink_scale": MIN_DWARF_SHRINK_SCALE,
	"boss_slow_multiplier": MIN_BOSS_SLOW_MULTIPLIER,
	"arrow_draw_time": MIN_SKELETON_ARCHER_TIMING_SECONDS,
	"arrow_cooldown_min": MIN_SKELETON_ARCHER_TIMING_SECONDS,
	"arrow_cooldown_max": MIN_SKELETON_ARCHER_TIMING_SECONDS,
	"self_stun_seconds": MIN_SELF_STUN_SECONDS,
}
const LEGACY_PASSIVE_ID_ALIASES := {
	"gauge_gain_bonus": "lingpet_resonance_boost",
	"maribo_resonance_boost": "lingpet_resonance_boost",
	"milkring_lactose_charge": "lingpet_resonance_boost",
	"lumion_circuit_resonance": "lingpet_resonance_boost",
	"red_dragon_core_resonance": "lingpet_resonance_boost",
	"lingpet_guard_instinct": "lingpet_afterglow_leak",
	"lingpet_direct_charge": "lingpet_afterglow_leak",
	"lingpet_swift_patrol": "lingpet_afterglow_leak",
	"lingpet_broad_guard": "lingpet_afterglow_leak",
	"lingpet_quick_cycle": "lingpet_afterglow_leak",
	"lingpet_fast_cast": "lingpet_afterglow_leak",
	"lingpet_focus_link": "lingpet_afterglow_leak",
	"lingpet_steady_body": "lingpet_afterglow_leak",
	"lingpet_intercept_rhythm": "lingpet_afterglow_leak",
}

static var _active_skill_id_index: Dictionary = {}
static var _active_skill_id_index_ready := false

const COMMON_PASSIVE_SKILL_POOL := [
	{
		"id": "lingpet_resonance_boost",
		"name": "기맥공명",
		"description": "플레이어가 공을 받아칠 때 수호령 기력 획득량이 증가합니다.",
		"icon_texture_path": "res://assets/sprites/lingpet/lingpet_resonance_boost_passive_icon_hwangyeok_v2.png",
		"category": "기력 증폭",
		"gauge_gain_bonus_pct_by_level": [4.0, 9.28, 16.0],
	},
	{
		"id": "lingpet_afterglow_leak",
		"name": "잔광영액",
		"description": "수호령이 공을 받아칠 때 빛나는 공명 유체를 흘립니다. 플레이어가 가까이 가면 유체를 흡수해 기력을 빠르게 얻고, 시간이 지나면 바닥으로 스며들어 사라집니다.",
		"icon_texture_path": "res://assets/sprites/lingpet/lingpet_afterglow_leak_passive_icon_hwangyeok_v2.png",
		"category": "기력 회수 / 필드 잔류물",
		"afterglow_total_gauge_by_level": [20.0, 55.2, 100.0],
		"afterglow_duration_seconds_by_level": [2.4, 2.752, 3.2],
		"afterglow_absorb_radius_by_level": [52.0, 59.04, 68.0],
		"afterglow_tick_count": 6,
	},
	{
		"id": "lingpet_tailwind_steps",
		"name": "순풍보법",
		"description": "수호령이 순풍의 기운을 발산해 플레이어의 이동 속도가 증가합니다.",
		"icon_texture_path": "res://assets/sprites/lingpet/lingpet_tailwind_steps_passive_icon_hwangyeok_v2.png",
		"category": "이동 속도",
		"player_speed_bonus_pct_by_level": [4.0, 9.28, 16.0],
	},
	{
		"id": "lingpet_starlight_tracking",
		"name": "무혼추적",
		"description": "무혼이 나타날 때 일정 확률로 수호령이 그 기운을 추적해 달려가고, 거둔 뒤 잠깐 머뭇거리다가 플레이어에게 가져다주면 보상을 획득합니다.",
		"icon_texture_path": "res://assets/sprites/lingpet/lingpet_starlight_tracking_passive_icon_hwangyeok_v2.png",
		"category": "보상 회수",
		"starpoint_tracking_chance_pct_by_level": [20.0, 37.6, 60.0],
		"starpoint_tracking_chase_speed_by_level": [420.0, 516.8, 640.0],
		"starpoint_tracking_collect_radius_by_level": [24.0, 29.28, 36.0],
	},
	{
		"id": "lingpet_ring_dash",
		"name": "축지호위",
		"description": "플레이어가 받기 어려운 공이 내려오고 수호령도 멀리 떨어져 있을 때, 일정 확률로 수호령이 잠깐 사라졌다가 공 앞에 재등장해 막아냅니다.",
		"icon_texture_path": "res://assets/sprites/lingpet/lingpet_ring_dash_passive_icon_hwangyeok_v2.png",
		"category": "긴급 수비",
		"ring_dash_chance_pct_by_level": [25.0, 38.2, 55.0],
		"ring_dash_reappear_delay_seconds_by_level": [0.080, 0.0624, 0.040],
		"ring_dash_cooldown_seconds_by_level": [13.0, 11.24, 9.0],
		"ring_dash_min_distance_by_level": [150.0, 128.88, 102.0],
		"ring_dash_lookahead_gap_by_level": [72.0, 93.12, 120.0],
	},
	{
		"id": "lingpet_light_eater",
		"name": "장생호흡",
		"description": "수호령 소환 중 지속시간 소모 속도가 느려집니다.",
		"icon_texture_path": "res://assets/sprites/lingpet/lingpet_light_eater_passive_icon_hwangyeok_v2.png",
		"category": "지속시간 효율",
		"duration_drain_reduction_pct_by_level": [10.0, 22.32, 38.0],
	},
]

const PETS := {
	"maribo": {
		"id": "maribo",
		"display_name": "마리보",
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 120.0,
			"patrol_speed_min": 70.0,
			"patrol_speed_max": 135.0,
			"catch_width": 100.0,
			"catch_height": 44.0,
			"defense_rate": 0.30,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_idle": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/maribo/maribo_companion_25f.png",
			"companion_move_left": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/maribo/maribo_companion_move_left_25f.png",
			"companion_move_right": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/maribo/maribo_companion_move_right_25f.png",
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/maribo/maribo_companion_25f.png",
			"companion_strike": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/maribo/maribo_companion_25f.png",
			"companion_cast": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/maribo/maribo_companion_25f.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/maribo/maribo_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/maribo/maribo_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/maribo/maribo_cutin_dismiss_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/maribo/maribo_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/maribo/maribo_companion_click_reaction_anim.png",
		},
		"visual_layout": {
			"companion_walk_draw_size": 104.0,
		},
		"active_skill_pool": [
			{
				"id": "maribo_hydro_sphere",
				"runtime_kind": "hydro_sphere",
				"name": "창해수창",
				"description": "물의 기운이 담긴 창을 던집니다. 상대 진영 벽에 닿으면 5초 동안 가로로 넓은 물장판을 만듭니다.",
				"cooldown": 40.0,
				"windup_seconds": 1.0,
				"card_texture_path": "res://assets/sprites/lingpet/maribo_hydro_sphere_skillcard_imagegen_v2.png",
				"icon_texture_path": "res://assets/sprites/lingpet/maribo_hydro_sphere_skill_icon_hwangyeok_v2.png",
			},
			{
				"id": "maribo_bubble_trap",
				"runtime_kind": "bubble_trap",
				"name": "수옥결계",
				"description": "성급에 따라 속도와 수가 늘어나는 물방울을 발사합니다. 상대가 닿으면 2.0~4.0초 동안 물방울에 갇혀 움직일 수 없고, 2성부터 낮은 확률로 공에 터지지 않는 거대 무지개 물방울이 먼저 나갑니다.",
				"cooldown": 25.0,
				"windup_seconds": 0.75,
				"card_texture_path": "res://assets/sprites/lingpet/maribo_bubble_trap_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/maribo_bubble_trap_skill_icon_hwangyeok_v2.png",
			},
		],
		"effect_text": "수호령이 공을 직접 튕기면 기력 +40 / 창해수창 또는 수옥결계 중 획득 시 선택된 액티브를 자동 사용합니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.",
	},
	"lunabi": {
		"id": "lunabi",
		"display_name": "달벳",
		"motion_style": "sortie_flight",
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 285.0,
			"patrol_speed_min": 210.0,
			"patrol_speed_max": 390.0,
			"catch_width": 88.0,
			"catch_height": 58.0,
			"defense_rate": 0.0,
			# Flight-style lingpet: appearance_rate (출현율) shortens the hidden wait
			# between vanish and reappear. Defense is patrol-only so defense_rate stays 0.
			"appearance_rate": 0.30,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lunabi/lunabi_companion_25f.png",
			"companion_strike": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lunabi/lunabi_companion_25f.png",
			"companion_cast": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lunabi/lunabi_companion_25f.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lunabi/lunabi_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lunabi/lunabi_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lunabi/lunabi_cutin_dismiss_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lunabi/lunabi_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lunabi/lunabi_companion_click_reaction_anim.png",
		},
		"active_skill": {
			"id": "lunabi_headbutt",
			"runtime_kind": "headbutt",
			"name": "월각돌진",
			"description": "달벳이 상대를 향해 돌진해 밀쳐냅니다. 2성부터 돌진을 2회, 3성부터 3회 연속으로 날립니다. 2성부터는 20% 확률로 2초간 기를 모아 단일 월각강타(넉백 +30%·1초 기절)를 날리고, 3성에서는 25% 확률·넉백 +50%·1.5초 기절로 강화됩니다. 상대가 이동 중이면 빗나갈 수 있습니다.",
			"cooldown": 30.0,
			"windup_seconds": 0.45,
			"knockback_scale_by_level": [1.10, 1.232, 1.40],
			"headbutt_count_by_level": [1, 2, 3],
			"mega_chance_by_level": [0.0, 0.20, 0.25],
			"mega_knockback_bonus_pct_by_level": [0.0, 0.30, 0.50],
			"mega_stun_seconds_by_level": [0.0, 1.0, 1.5],
			"card_texture_path": "res://assets/sprites/lingpet/lunabi_headbutt_skillcard_imagegen_v1.png",
			"icon_texture_path": "res://assets/sprites/lingpet/lunabi_headbutt_skill_icon_hwangyeok_v2.png",
		},
		"effect_text": "전장 전체를 자유비행합니다. 가끔 화면 밖으로 사라졌다가 다시 들어오며, 공과 겹치면 날개로 받아칩니다. 월각돌진: 30초마다 상대에게 돌진해 넉백시키며, 성급이 오를수록 넉백 거리(+10~40%)와 연속 돌진 횟수(2성 2회·3성 3회)가 늘어납니다. 2성부터 일정 확률로 기를 모은 월각강타(강한 넉백+기절)가 발동합니다.",
	},
	"milkring": {
		"id": "milkring",
		"display_name": "밀쿠",
		"enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 124.0,
			"patrol_speed_min": 76.0,
			"patrol_speed_max": 144.0,
			"catch_width": 98.0,
			"catch_height": 48.0,
			"defense_rate": 0.24,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/milkring/milkring_companion_25f.png",
			"companion_strike": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/milkring/milkring_companion_25f.png",
			"companion_cast": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/milkring/milkring_companion_25f.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/milkring/milkring_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/milkring/milkring_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/milkring/milkring_cutin_dismiss_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/milkring/milkring_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/milkring/milkring_companion_click_reaction_anim.png",
		},
		"visual_layout": {
			"companion_walk_draw_size": 104.0,
			"companion_strike_draw_size": 104.0,
			"companion_cast_draw_size": 104.0,
		},
		"active_skill_pool": [
			{
				"id": "milkring_milk_production",
				"runtime_kind": "milk_production",
				"name": "백유영약",
				"description": "밀쿠가 3초 동안 우유병을 제조합니다. 우유병은 성급에 따라 플레이어 몸집과 이미지 크기를 12~20% 키우며, 2성부터는 생산마다 30% 확률로 우유병 대신 치즈가 나옵니다. 치즈는 크기 증가에 더해 기력 구슬도 함께 회복합니다.",
				"cooldown": 50.0,
				"cooldown_by_level": [50.0, 44.28, 37.0],
				"windup_seconds": 3.0,
				"paddle_scale_multiplier_by_level": [1.12, 1.1552, 1.20],
				"cheese_chance_by_level": [0.0, 0.30, 0.30],
				"card_texture_path": "res://assets/sprites/lingpet/milkring_milk_production_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/milkring_milk_production_skill_icon_hwangyeok_v2.png",
			},
			{
				"id": "milkring_milk_shot",
				"runtime_kind": "milk_shot",
				"name": "백유연포",
				"description": "밀쿠가 보스를 향해 빠른 우유 투사체를 연속 발사합니다. 맞은 보스는 성급에 따라 0.3~0.7초 기절하고, 호란의 단총통 기준 넉백 8~16을 받습니다. 2성부터는 발사마다 30% 확률로 일반 사격 대신 메가 우유 난사가 나갑니다.",
				"cooldown": 30.0,
				"cooldown_by_level": [30.0, 25.6, 20.0],
				"windup_seconds": 0.0,
				"stun_duration_seconds_by_level": [0.3, 0.476, 0.7],
				"knockback_power_by_level": [8.0, 11.52, 16.0],
				"projectile_count_by_level": [8, 10, 12],
				"fire_duration_seconds_by_level": [0.8, 1.02, 1.3],
				"mega_chance_by_level": [0.0, 0.30, 0.30],
				"mega_projectile_count_by_level": [0, 30, 50],
				"mega_duration_seconds_by_level": [0.0, 1.0, 1.5],
				"card_texture_path": "res://assets/sprites/lingpet/milkring_milk_shot_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/milkring_milk_shot_skill_icon_hwangyeok_v2.png",
			},
		],
		"effect_text": "공을 직접 받아치면 기력 +40 / 백유영약은 50/44.28/37초마다 우유병(크기 증가)을 제조하고 2성부터는 30% 확률로 치즈(크기 증가+기력 회복)가 대신 나옵니다. 백유연포는 30/25.6/20초마다 보스를 향해 우유 투사체를 발사하며, 2성부터는 30% 확률로 메가 우유 난사가 나갑니다.",
		"concept_art_path": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/milkring/milkring_cutin_art.png",
		"concept_magenta_source_path": "res://assets/sprites/lingpet/milkring_futuristic_milk_blaster_concept_imagegen_v5_magenta_source.png",
		"note": "Milkring has two active skill candidates: Milk Production uses the milk_production runtime, and Milk Shot uses the milk_shot projectile runtime.",
	},
	"volty": {
		"id": "volty",
		"display_name": "볼탄",
		"enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 162.0,
			"patrol_speed_min": 108.0,
			"patrol_speed_max": 216.0,
			"catch_width": 94.0,
			"catch_height": 48.0,
			"defense_rate": 0.16,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/volty/volty_companion_25f.png",
			"companion_strike": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/volty/volty_companion_25f.png",
			"companion_cast": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/volty/volty_companion_25f.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/volty/volty_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/volty/volty_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/volty/volty_cutin_dismiss_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/volty/volty_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/volty/volty_companion_click_reaction_anim.png",
		},
		"visual_layout": {
			"companion_walk_draw_size": 104.0,
			"companion_strike_draw_size": 104.0,
			"companion_cast_draw_size": 104.0,
		},
		"active_skill_pool": [
			{
				"id": "volty_bomb_surprise",
				"runtime_kind": "bomb_surprise",
				"name": "벽력화탄",
				"description": "볼탄이 시한폭탄을 공에 부착합니다. 폭탄은 공과 양쪽 진영 사이를 오가다가 폭발하며, 플레이어 쪽에서는 약한 스턴과 넉백, 상대 쪽에서는 강한 스턴과 넉백을 일으킵니다. 성급이 오를수록 상대 폭발의 스턴과 넉백이 강해지고, 자폭 시 받는 피해는 줄며, 쿨타임도 짧아집니다. 2성부터는 자폭 직전 일정 확률로 폭탄이 상대에게 날아가 대신 폭발하며, 성급이 오를수록 이 확률이 높아집니다.",
				"cooldown": 60.0,
				"cooldown_by_level": [60.0, 52.08, 42.0],
				"windup_seconds": 0.45,
				"card_texture_path": "res://assets/sprites/lingpet/volty_bomb_surprise_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/volty_bomb_surprise_skill_icon_hwangyeok_v2.png",
			},
			{
				"id": "volty_gatling_burst",
				"runtime_kind": "gatling_burst",
				"name": "벽력연환포",
				"description": "볼탄이 개틀링 탱크로 변신해 1초 동안 전개한 뒤 3초 동안 상대를 향해 난사합니다. 맞은 대상은 호란의 연발 화기와 같은 짧은 스턴과 넉백을 받습니다.",
				"cooldown": 50.0,
				"windup_seconds": 0.0,
				"card_texture_path": "res://assets/sprites/lingpet/volty_gatling_burst_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/volty_gatling_burst_skill_icon_hwangyeok_v2.png",
			},
		],
		"effect_text": "공을 직접 받아치면 기력 +40 / 벽력화탄은 60~42초마다 공에 시한폭탄을 붙여 상대 쪽 폭발 시 강한 스턴+넉백, 플레이어 쪽 폭발 시 약한 스턴+넉백을 일으킵니다. 성급에 따라 상대 폭발은 강해지고 자폭 피해는 줄며, 2성부터는 자폭 직전 일정 확률로 폭탄이 상대에게 날아가 대신 폭발하고 성급이 오를수록 그 확률이 높아집니다.",
		"concept_art_path": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/volty/volty_cutin_art.png",
		"concept_magenta_source_path": "res://assets/sprites/lingpet/volty_cutin_art_magenta_source.png",
		"note": "Volty Bomb Surprise ports the original Android bomb-surprise ball attachment and side-based weak/strong stun plus knockback behavior to the lingpet runtime.",
	},
	"lumion": {
		"id": "lumion",
		"display_name": "벼락여우",
		"enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 132.0,
			"patrol_speed_min": 82.0,
			"patrol_speed_max": 156.0,
			"catch_width": 96.0,
			"catch_height": 48.0,
			"defense_rate": 0.26,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_idle": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lumion/lumion_companion_25f.png",
			"companion_move_left": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lumion/lumion_companion_move_left_25f.png",
			"companion_move_right": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lumion/lumion_companion_move_right_25f.png",
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lumion/lumion_companion_move_right_25f.png",
			"companion_strike": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lumion/lumion_companion_25f.png",
			"companion_cast": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lumion/lumion_companion_25f.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lumion/lumion_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lumion/lumion_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lumion/lumion_cutin_dismiss_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lumion/lumion_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lumion/lumion_companion_click_reaction_anim.png",
		},
		"visual_layout": {
			"cutin_anim_view_h_ratio": 0.68,
			"cutin_dismiss_view_h_ratio": 0.68,
			"click_reaction_draw_size": 83.2,
			"companion_walk_draw_size": 104.0,
			"companion_strike_draw_size": 104.0,
			"companion_cast_draw_size": 104.0,
		},
		"active_skill_pool": [
			{
				"id": "lumion_thunder_orb",
				"runtime_kind": "thunder_orb",
				"name": "뇌령주",
				"description": "벼락여우가 일직선 번개 구체를 발사합니다. 뇌구는 처음 빠르게 날아간 뒤 점점 느려지고, 상대 진영에서 폭발해 전기 스파크에 닿은 보스를 감전시킵니다. 2성부터는 감전이 풀린 뒤 폭발 자리 주변에 미니 스파크가 0.3초 간격으로 튀어(2성 3회·3성 5회), 근처에 남은 보스가 닿으면 0.5초 추가 감전됩니다.",
				"cooldown": 25.0,
				"windup_seconds": 0.55,
				"stun_duration_seconds": 1.4,
				"stun_duration_seconds_by_level": [0.8, 1.152, 1.6],
				"explosion_radius": 170.0,
				"explosion_radius_by_level": [136.0, 150.96, 170.0],
				"card_texture_path": "res://assets/sprites/lingpet/lumion_thunder_orb_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/lumion_thunder_orb_skill_icon_hwangyeok_v2.png",
			},
			{
				"id": "lumion_solar_bolt",
				"runtime_kind": "solar_bolt",
				"name": "천뢰반격",
				"description": "하강하는 공이 플레이어가 막기 어려운 궤도에 들어오면 벼락여우가 낙뢰를 내려 공을 보스 쪽으로 되받아칩니다. 속도는 보존되며, 2성부터 후속 낙뢰가 발동할 수 있습니다.",
				"cooldown": 22.0,
				"windup_seconds": 0.0,
				"refire_chance_pct": 50.0,
				"card_texture_path": "res://assets/sprites/lingpet/lumion_solar_bolt_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/lumion_solar_bolt_skill_icon_hwangyeok_v2.png",
			},
		],
		"effect_text": "공을 직접 받아치면 기력 +40 / 뇌령주는 25초마다 일직선으로 발사되어 상대 진영에서 폭발하고 닿은 보스를 0.8~1.6초(성급별) 감전시킵니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.",
		"concept_art_path": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/lumion/lumion_cutin_art.png",
		"concept_magenta_source_path": "res://assets/sprites/lingpet/lumion_cutin_art_magenta_source.png",
		"note": "Lumion companion visuals and Thunder Orb skill card/icon are live. Dedicated egg art is still pending; the active-skill runtime is wired with Horus-style straight-line deceleration, explosion, and electric stun.",
	},
	"orbi": {
		"id": "orbi",
		"display_name": "세라비",
		"enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 176.0,
			"patrol_speed_min": 118.0,
			"patrol_speed_max": 228.0,
			"catch_width": 88.0,
			"catch_height": 50.0,
			"defense_rate": 0.14,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_idle": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orbi/orbi_companion_25f.png",
			"companion_move_left": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orbi/orbi_companion_move_left_25f.png",
			"companion_move_right": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orbi/orbi_companion_move_right_25f.png",
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orbi/orbi_companion_25f.png",
			"companion_strike": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orbi/orbi_companion_25f.png",
			"companion_cast": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orbi/orbi_companion_25f.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orbi/orbi_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orbi/orbi_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orbi/orbi_click_reaction_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orbi/orbi_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orbi/orbi_companion_click_reaction_anim.png",
		},
		"visual_layout": {
			"companion_walk_draw_size": 104.0,
			"companion_strike_draw_size": 104.0,
			"companion_cast_draw_size": 104.0,
		},
		"active_skill_pool": [
			{
				"id": "orbi_gravity_accel",
				"runtime_kind": "gravity_accel",
				"name": "지맥역류",
				"description": "세라비가 시공의 힘으로 중력을 왜곡해 공을 보스 진영 쪽으로 끌어올립니다. 성급이 높을수록 중력이 강해지고 지속 시간도 길어집니다.",
				"cooldown": 20.0,
				"windup_seconds": 0.6,
				"duration_seconds_by_level": [2.0, 2.88, 4.0],
				"gravity_strength_by_level": [28.8, 41.472, 57.6],
				"card_texture_path": "res://assets/sprites/lingpet/orbi_gravity_accel_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/orbi_gravity_accel_skill_icon_hwangyeok_v2.png",
			},
			{
				"id": "orbi_dwarf_magic",
				"runtime_kind": "dwarf_magic",
				"name": "축신주",
				"description": "세라비가 신비로운 보라색 빛가루 마법을 보스에게 쏘아 올립니다. 명중하면 보스 몸집이 작아지고 이동 속도가 느려져 공을 막기 어려워집니다. 성급이 높을수록 투사체가 더 빠르고 유도가 강해지며, 보스를 더 작게·더 오래(약 2.4~4초)·더 느리게 만듭니다.",
				"cooldown": 21.6,
				"windup_seconds": 0.5,
				"shrink_scale_by_level": [0.70, 0.612, 0.50],
				"shrink_duration_by_level": [2.4, 3.104, 4.0],
				"boss_slow_multiplier_by_level": [0.65, 0.562, 0.45],
				"proj_speed_by_level": [416.0, 514.56, 640.0],
				"proj_homing_by_level": [2.4, 3.456, 4.8],
				"card_texture_path": "res://assets/sprites/lingpet/orbi_dwarf_magic_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/orbi_dwarf_magic_skill_icon_hwangyeok_v2.png",
			},
		],
		"effect_text": "공을 직접 받아치면 기력 +40 / 지맥역류 또는 축신주 중 획득 시 선택된 액티브를 자동 사용합니다(성급↑ = 효과↑·지속↑). 패시브 효과는 획득 시 공용 풀에서 결정됩니다.",
		"concept_art_path": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orbi/orbi_cutin_art.png",
		"concept_magenta_source_path": "res://assets/sprites/lingpet/orbi_cutin_art_magenta_source.png",
		"note": "Serabi companion/cut-in/click visuals are live. Active skill pool ports the original PingFighter chronos (Kireuke) two hero skills (downtown/hero_skills.py): 지맥역류 / Geomantic Reversal (GravityControl) pulls the ball UP toward the boss goal (gravity_strength_by_level / duration_seconds_by_level), and 축신주 / Shrinking Curse (DwarfMagic) fires a homing purple light-dust projectile that, on boss hit, shrinks the boss paddle (collision + render, centered) AND slows boss movement for a level-scaled hold (shrink_scale_by_level / shrink_duration_by_level / boss_slow_multiplier_by_level). The second active unlocks through 수호령강화 like other dual-skill pets. Both active skills now use dedicated, visually distinct card/icon art: Geomantic Reversal reads as a ball-lifting geomantic well, while Shrinking Curse reads as a purple light-dust curse bolt. Dedicated egg, cast sheet, and dismiss sheet are still pending; catalog temporarily reuses the shared egg, strike art for cast, and cut-in animation for dismiss.",
	},
	"red_dragon": {
		"id": "red_dragon",
		"display_name": "파루키라스",
		"motion_style": "sortie_flight",
		"enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 168.0,
			"patrol_speed_min": 112.0,
			"patrol_speed_max": 224.0,
			"catch_width": 92.0,
			"catch_height": 50.0,
			# Flight-style lingpet (sortie_flight): defense intercept is patrol-only, so
			# this stays 0 — a nonzero value would be dead data that only misleads the UI.
			"defense_rate": 0.0,
			# appearance_rate (출현율) shortens the hidden wait between sorties.
			"appearance_rate": 0.30,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/red_dragon/red_dragon_companion_25f.png",
			"companion_strike": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/red_dragon/red_dragon_companion_25f.png",
			"companion_cast": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/red_dragon/red_dragon_companion_25f.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/red_dragon/red_dragon_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/red_dragon/red_dragon_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/red_dragon/red_dragon_cutin_dismiss_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/red_dragon/red_dragon_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/red_dragon/red_dragon_companion_click_reaction_anim.png",
		},
		"visual_layout": {
			"companion_walk_draw_size": 83.2,
			"companion_strike_draw_size": 83.2,
			"companion_cast_draw_size": 83.2,
			"companion_wing_flap_max_speed_ratio": 0.55,
			"cutin_anim_view_h_ratio": 0.568,
			"cutin_dismiss_view_h_ratio": 0.568,
			"click_reaction_draw_size": 64.0,
		},
		"active_skill_pool": [
			{
				"id": "red_dragon_dragon_breath",
				"runtime_kind": "dragon_breath",
				"name": "용염토식",
				"description": "파루키라스가 용의 화염을 뿜어 공을 타격하고 가속시킵니다. 사라진 불꽃은 짧은 화염 지대를 남겨 보스를 둔화시키고 바깥으로 밀어냅니다.",
				"cooldown": 40.0,
				"windup_seconds": 0.65,
				"card_texture_path": "res://assets/sprites/lingpet/red_dragon_dragon_breath_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/red_dragon_dragon_breath_skill_icon_hwangyeok_v2.png",
			},
			{
				"id": "red_dragon_dragon_wing",
				"runtime_kind": "dragon_wing",
				"name": "비룡풍진",
				"description": "파루키라스가 거대한 날갯짓으로 2.5초 동안 좌우 횡풍과 완만한 상승풍을 일으킵니다. 공은 회오리에 감긴 듯 빙글빙글 휩쓸리며 보스 쪽으로 떠밀려 가고, 날아가는 용 그림자가 닿으면 보스 방향으로 되받아칩니다.",
				"cooldown": 15.0,
				"windup_seconds": 0.45,
				"card_texture_path": "res://assets/sprites/lingpet/red_dragon_dragon_wing_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/red_dragon_dragon_wing_skill_icon_hwangyeok_v2.png",
			},
		],
		"effect_text": "공을 직접 받아치면 기력 +40 / 획득 시 용염토식 또는 비룡풍진 중 하나를 액티브 스킬로 얻습니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.",
		"concept_art_path": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/red_dragon/red_dragon_cutin_art.png",
		"concept_magenta_source_path": "res://assets/sprites/lingpet/red_dragon_lingpet_live2d_front_redesign_imagegen_v6_magenta_source.png",
		"companion_sd_source_path": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/red_dragon/red_dragon_companion_25f.png",
		"note": "Red Dragon has a dedicated rear-three-quarter SD wing-flap sheet for sortie_flight movement, acquisition cut-in/dismiss sheets, a dedicated click_reaction_anim, and Dragon Breath / Dragon Wing active runtimes ported from the original Ignis hero skill kit.",
	},
	"baekrin": {
		"id": "baekrin",
		"display_name": "백린",
		"enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_types": ["smasher", "viper", "soldier"],
		},
		# 백린의 탑승 프레젠테이션은 탈것 M 베이스 + 캐릭터별 N 착석 시트의
		# 공용 합성 모델이다. 현재는 한미량/세린/호란 3명만 readiness 를 통과한다.
		"mount_presentation_model": "topdown",
		# S1 정적 정면 프레젠테이션 (2026-08-04 사용자 확정): 동적 cutin/click 완성이
		# 아니다. 획득 등장·퇴장·정보창은 전부 cutin_art 정적 원화 폴백. 정면 동적
		# 계열(cutin_anim 8×4·32f / click 98f)은 후속 슬라이스로 이월(생성 경로 전
		# 기각 — docs/lingpet_mokrin_runtime_kind_registration_matrix.md 2026-08-04).
		"front_presentation_model": "static",
		"stats": {
			# S1 보수 기준선 = 코요라(지상 순찰 펫) 미러 — 기획 확정 수치 부재.
			# P0 "추가 전투 보너스 없음"에 맞춘 베이스라인이며 밸런스 튜닝은 후속.
			"patrol_speed_default": 168.0,
			"patrol_speed_min": 108.0,
			"patrol_speed_max": 222.0,
			"catch_width": 88.0,
			"catch_height": 52.0,
			"defense_rate": 0.16,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			# S1 후면 = 승인 idle 1장(v1 f1 exact crop) + 정적 별칭 5키. 실제
			# locomotion/strike 시트는 후속 슬라이스 (matrix rev12 §S1 계약:
			# _move_right 네이티브 생성 → _move_left per-cell 미러).
			"companion_idle": "res://assets/sprites/lingpet/baekrin_companion_idle.png",
			"companion_move_left": "res://assets/sprites/lingpet/baekrin_companion_idle.png",
			"companion_move_right": "res://assets/sprites/lingpet/baekrin_companion_idle.png",
			"companion_walk": "res://assets/sprites/lingpet/baekrin_companion_idle.png",
			"companion_strike": "res://assets/sprites/lingpet/baekrin_companion_idle.png",
			"companion_cast": "res://assets/sprites/lingpet/baekrin_companion_idle.png",
			"companion_puppet_control": "res://assets/sprites/lingpet/baekrin_mokrin_transform_6x2_12f.png",
			# S3 탑다운 탑승 M(빈안장 베이스). 캐릭터별 N 착석 시트와 합성한다.
			"companion_mount_base": "res://assets/sprites/lingpet/baekrin_companion_mount_base_topdown_v1.png",
			"cutin_art": "res://assets/sprites/lingpet/baekrin_cutin_art.png",
			# 동적 정면 3키 + companion_click_reaction_anim은 정의 금지(static 모델
			# 검증이 fail-closed로 막는다) — 소비자 그리드 하드코딩 오슬라이스 방지.
		},
		"visual_layout": {
			# 별칭 5키 + idle 전부 1×1·1f 메타 명시 — 메타 누락 시 기본 그리드로
			# 오슬라이스된다 (matrix rev12 §S1).
			"companion_idle_cols": 1.0,
			"companion_idle_rows": 1.0,
			"companion_idle_frame_count": 1.0,
			"companion_move_left_cols": 1.0,
			"companion_move_left_rows": 1.0,
			"companion_move_left_frame_count": 1.0,
			"companion_move_right_cols": 1.0,
			"companion_move_right_rows": 1.0,
			"companion_move_right_frame_count": 1.0,
			"companion_walk_cols": 1.0,
			"companion_walk_rows": 1.0,
			"companion_walk_frame_count": 1.0,
			"companion_strike_cols": 1.0,
			"companion_strike_rows": 1.0,
			"companion_strike_frame_count": 1.0,
			"companion_cast_cols": 1.0,
			"companion_cast_rows": 1.0,
			"companion_cast_frame_count": 1.0,
			"companion_walk_draw_size": 92.0,
			"companion_strike_draw_size": 92.0,
			"companion_cast_draw_size": 92.0,
			# D5a: 목린변신 시트 그리드 (6×2·12f, 512셀 — f1→f12 0.60초 진행 후 f12 홀드)
			"companion_puppet_control_cols": 6.0,
			"companion_puppet_control_rows": 2.0,
			"companion_puppet_control_frame_count": 12.0,
			"companion_puppet_control_draw_size": 92.0,
			# D5c: 변신 시트 y 오프셋 델타 — CAST(-12)와 WALK(-6) 기준선 6px 팝 흡수
			"companion_puppet_control_y_offset_delta": 6.0,
			# S3-b M 베이스 6키(§A-1 필수 4 + §B-2 안장 소켓 2). 소켓은 셀-로컬 px
			# 이고 정의는 "감청 패드 가로중앙 × (패드∪연결된 금 프레임) 어셈블리
			# 하단" 이다 — 검증기 tools/verify_baekrin_mount_base_asset.py 가
			# 후보에서 기계 추출한 값(256, 508)을 그대로 옮겼다.
			"companion_mount_base_cols": 1.0,
			"companion_mount_base_rows": 1.0,
			"companion_mount_base_frame_count": 1.0,
			# 80 = 2026-08-18 실전 화면 피드백 반영값. 직전 175 대비 선형 크기를
			# 45.7%로 낮춰 약 2.19배 작게 표시한다. N 라이더 크기·소켓은 유지해
			# 플레이어 가독성은 보존한다. 불투명 폭 379/512 기준 화면 폭은 약 59px다.
			"companion_mount_base_draw_size": 80.0,
			"companion_mount_base_saddle_x": 256.0,
			"companion_mount_base_saddle_y": 508.0,
		},
		"active_skill_pool": [
			# 첫 항목은 자동형 목린변신, 둘째는 자유 토글형 백린의안장이다.
			{
				"id": "baekrin_mokrin_transform",
				"runtime_kind": "mokrin_transform",
				"name": "목린변신",
				"description": "백린이 5초 동안 목린으로 변신해 신령환처럼 공을 자동으로 막습니다. 가드에 성공할 때마다 공의 공격 속도가 15% 증가합니다.",
				"cooldown": 40.0,
				"transform_duration": 5.0,
				"companion_skill_flash_style": "mokrin_ink",
				"card_texture_path": "res://assets/sprites/lingpet/baekrin_mokrin_transform_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/baekrin_mokrin_transform_skill_icon_hwangyeok_v2.png",
			},
			# 장착 자체가 탑승 자격인 interaction_permit. 쿨다운/자동 발동 없이
			# 백린 가까이에서 우클릭할 때마다 자유롭게 타고 내린다.
			{
				"id": "baekrin_saddle",
				"runtime_kind": "interaction_permit",
				"activation_model": "interaction_permit",
				"name": "백린의안장",
				"description": "백린 가까이에서 우클릭해 자유롭게 타고 내립니다. 탑승 중 이동 속도는 8로 고정되고 방향 전환이 둔해지며, 수호령 지속시간이 2배 빠르게 소모됩니다.",
				"cooldown": 0.0,
				"card_texture_path": "",
				"icon_texture_path": "res://assets/sprites/lingpet/baekrin_saddle_skill_icon_hwangyeok_v2.png",
			},
		],
		"effect_text": "공을 직접 받아치면 기력 +40 / 목린변신과 백린의안장을 액티브 스킬로 얻습니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.",
		"concept_art_path": "res://assets/sprites/lingpet/baekrin_cutin_art.png",
		"note": "Baekrin ships with the S1 static front presentation (front_presentation_model=static): acquisition entry/dismiss and the info panel all use the static cutin_art; the dynamic 8x4/32f cut-in and 14x7/98f click Live2D are deferred to a follow-up slice. Rear SD companion rendering uses the approved single-frame idle aliased across move/walk/strike/cast with explicit 1x1/1f grid meta. The topdown mount composes a reusable mount base with character-specific seated rider art; Han Miryang, Serin, and Horan are the initial supported riders.",
	},
	"koyora": {
		"id": "koyora",
		"display_name": "살각시",
		"enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 168.0,
			"patrol_speed_min": 108.0,
			"patrol_speed_max": 222.0,
			"catch_width": 88.0,
			"catch_height": 52.0,
			"defense_rate": 0.16,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_idle": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_companion_25f.png",
			"companion_move_left": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_companion_move_left_25f.png",
			"companion_move_right": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_companion_move_right_25f.png",
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_companion_25f.png",
			"companion_strike": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_companion_25f.png",
			"companion_cast": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_companion_25f.png",
			"companion_puppet_control": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_companion_25f.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_click_reaction_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_companion_click_reaction_anim.png",
		},
		"visual_layout": {
			"cutin_anim_view_h_ratio": 0.62,
			"cutin_dismiss_view_h_ratio": 0.56,
			"cutin_dismiss_seconds": 4.25,
			"cutin_dismiss_action_portion": 0.86,
			"cutin_dismiss_fade_start": 0.70,
			"click_reaction_draw_size": 84.0,
			"companion_walk_draw_size": 92.0,
			"companion_strike_draw_size": 92.0,
			"companion_cast_draw_size": 92.0,
			"companion_puppet_control_draw_size": 112.0,
		},
		"active_skill_pool": [
			{
				"id": "koyora_puppet_control",
				"runtime_kind": "puppet_grab",
				"name": "홍사조종술",
				"description": "분홍 인형실을 빠르게 던져 락온된 보스를 살각시 앞까지 끌어당겨 뽀뽀한 뒤 제자리로 돌려놓습니다. 조종 중 줄이 공에 닿으면 줄이 끊기고 보스가 즉시 원래 위치로 되돌아갑니다. 줄이 도착하기 전에 보스가 락온 지점을 벗어나면 MISS. 2성부터 MISS 시 50% 확률로 0.5초 뒤 1회 재발사하고, 3성에서는 이 재시도를 최대 2회까지 이어갑니다.",
				"cooldown": 25.0,
				"windup_seconds": 0.8,
				"card_texture_path": "res://assets/sprites/lingpet/koyora_puppet_control_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/koyora_puppet_control_skill_icon_hwangyeok_v2.png",
			},
			{
				"id": "koyora_doll_curse",
				"runtime_kind": "doll_curse",
				"name": "목우저주진",
				"description": "살각시가 플레이어 쪽 좌우에 줄에 묶인 목각 저주 인형을 내려보냅니다. 인형은 등대처럼 흔들리는 빛을 위로 쏘며, 빛은 성급에 따라 35~95% 확률로 보스를 유도하고 고성급일수록 더 집중적으로 비춥니다. 빛에 닿고 있는 동안만 보스가 혼란에 빠집니다. 하강하는 공이 인형에 맞으면 공은 위로 튕기고 해당 인형은 파괴됩니다.",
				"cooldown": 30.0,
				"windup_seconds": 0.5,
				"beam_homing_chance_pct_by_level": [35.0, 61.4, 95.0],
				"card_texture_path": "res://assets/sprites/lingpet/koyora_doll_curse_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/koyora_doll_curse_skill_icon_hwangyeok_v2.png",
			},
		],
		"effect_text": "공을 직접 받아치면 기력 +40 / 획득 시 홍사조종술 또는 목우저주진 중 하나를 액티브 스킬로 얻습니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.",
		"concept_art_path": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/koyora/koyora_cutin_art.png",
		"concept_magenta_source_path": "res://assets/sprites/lingpet/puppet_miko_ringpet_cutin_art_imagegen_v3_magenta_source.png",
		"note": "Koyora is a live hatch-pool pet sharing the common resonance egg art. Puppet Control and Doll Curse now use dedicated skill-card/icon art. Acquisition cut-in uses the 4x4 / 16-frame AutoSprite sheet; acquisition click-dismiss and character-info click use the full 14x7 / 98-frame click Live2D sheet; in-battle companion click uses the downscaled 14x7 / 98-frame 128px companion sheet. In-game SD companion rendering uses dedicated rear-view idle, move-left, move-right, and strike 5x5 / 25-frame sheets.",
	},
	"nekuring": {
		"id": "nekuring",
		"display_name": "네쿠링",
		"enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 150.0,
			"patrol_speed_min": 96.0,
			"patrol_speed_max": 204.0,
			"catch_width": 88.0,
			"catch_height": 52.0,
			"defense_rate": 0.14,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_idle": "res://assets/sprites/lingpet/nekuring_companion_idle.png",
			"companion_move_left": "res://assets/sprites/lingpet/nekuring_companion_move_left.png",
			"companion_move_right": "res://assets/sprites/lingpet/nekuring_companion_move_right.png",
			"companion_walk": "res://assets/sprites/lingpet/nekuring_companion_idle.png",
			"companion_strike": "res://assets/sprites/lingpet/nekuring_companion_strike.png",
			"companion_cast": "res://assets/sprites/lingpet/nekuring_companion_idle.png",
			"cutin_art": "res://assets/sprites/lingpet/nekuring_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/nekuring_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/nekuring_cutin_dismiss_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/nekuring_click_live2d_pingpong_98f.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/nekuring_companion_click_reaction_98f.png",
		},
		"visual_layout": {
			"cutin_anim_view_h_ratio": 0.56,
			"cutin_dismiss_view_h_ratio": 0.56,
			"cutin_dismiss_seconds": 3.75,
			"cutin_dismiss_action_portion": 0.90,
			"cutin_dismiss_fade_start": 0.82,
			"click_reaction_draw_size": 73.6,
			"companion_walk_draw_size": 92.0,
			"companion_strike_draw_size": 92.0,
			"companion_cast_draw_size": 92.0,
		},
		"active_skill_pool": [
			{
				"id": "nekuring_skeleton_archer",
				"runtime_kind": "skeleton_archer",
				"name": "백골궁수진",
				"description": "네쿠링이 플레이어 진영에 백골궁수진을 펼칩니다. 성급이 오를수록 화살 발사 간격이 짧아지며, 2성부터 황금 궁수가 나타나 3발을 동시에 쏠 수 있습니다. 3성은 30% 확률로 궁수 2마리를 소환합니다.",
				"cooldown": 18.25,
				"windup_seconds": 0.45,
				"arrow_draw_time_by_level": [1.00, 0.8592, 0.68],
				"arrow_cooldown_min_by_level": [1.56, 1.2168, 0.78],
				"arrow_cooldown_max_by_level": [4.68, 3.6504, 2.34],
				"golden_chance_pct_by_level": [0.0, 20.0, 30.0],
				"bonus_summon_chance_pct_by_level": [0.0, 0.0, 30.0],
				"card_texture_path": "res://assets/sprites/lingpet/nekuring_skeleton_archer_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/nekuring_skeleton_archer_skill_icon_imagegen_v1.png",
			},
			{
				"id": "nekuring_bone_barrier",
				"runtime_kind": "bone_barrier",
				"name": "백골호신진",
				"description": "네쿠링이 플레이어 진영에 백골호신진을 펼칩니다. 성급이 오를수록 호신진 폭이 넓어지며, 2성부터 20%/40% 확률로 호신진을 1개 더 설치합니다.",
				"cooldown": 21.0,
				"windup_seconds": 0.0,
				"build_time": 3.0,
				"barrier_width": 72.0,
				"barrier_width_by_level": [72.0, 93.12, 120.0],
				"barrier_height": 12.0,
				"bonus_barrier_chance_pct": 0.0,
				"bonus_barrier_chance_pct_by_level": [0.0, 20.0, 40.0],
				"card_texture_path": "res://assets/sprites/lingpet/nekuring_bone_barrier_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/nekuring_bone_barrier_skill_icon_imagegen_v1.png",
			},
		],
		"effect_text": "공을 직접 받아치면 기력 +40 / 획득 시 백골궁수진 또는 백골호신진 중 하나를 액티브 스킬로 얻습니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.",
		"concept_art_path": "res://assets/sprites/lingpet/nekuring_cutin_art.png",
		"concept_magenta_source_path": "res://assets/sprites/lingpet/nekuring_cutin_art_magenta_source.png",
		"note": "Nekuring is a live hatch-pool pet sharing the common resonance egg art. Baekgol Archer Formation and Baekgol Guardian Formation use dedicated Hwangyeokjeon-style skill-card/icon art while retaining their compatibility ids. Acquisition cut-in uses the 4x4 / 16-frame AutoSprite sheet; acquisition click-dismiss and character-info click use the full 14x7 / 98-frame click Live2D sheet; in-battle companion click uses the downscaled 14x7 / 98-frame 128px companion sheet; in-game SD companion rendering uses the ringpart-matched rear idle 5x5 / 25-frame sheet, Maribo-style rear-3/4 move-left and move-right 5x5 / 25-frame sheets, and a dedicated rear staff-strike 5x5 / 25-frame sheet.",
	},
	"monkeyring": {
		"id": "monkeyring",
		"display_name": "빠나몽",
		"enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 170.0,
			"patrol_speed_min": 112.0,
			"patrol_speed_max": 232.0,
			"catch_width": 90.0,
			"catch_height": 54.0,
			"defense_rate": 0.16,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_idle": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/monkeyring/monkeyring_companion_25f.png",
			"companion_move_left": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/monkeyring/monkeyring_companion_25f.png",
			"companion_move_right": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/monkeyring/monkeyring_companion_25f.png",
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/monkeyring/monkeyring_companion_25f.png",
			"companion_strike": "res://assets/sprites/lingpet/monkeyring_companion_strike.png",
			"companion_cast": "res://assets/sprites/lingpet/monkeyring_companion_wild_roar_cast.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/monkeyring/monkeyring_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/monkeyring/monkeyring_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/monkeyring/monkeyring_click_reaction_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/monkeyring/monkeyring_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/monkeyring/monkeyring_companion_click_reaction_anim.png",
		},
		"visual_layout": {
			"cutin_anim_view_h_ratio": 0.58,
			"cutin_dismiss_view_h_ratio": 0.58,
			"cutin_dismiss_seconds": 4.0,
			"cutin_dismiss_action_portion": 0.92,
			"cutin_dismiss_fade_start": 0.82,
			"click_reaction_draw_size": 74.0,
			"companion_click_reaction_frame_interval": 0.05,
			"companion_click_reaction_frame_blend_alpha": 0.38,
			"panel_live2d_frame_blend_alpha": 0.38,
			"companion_walk_draw_size": 92.0,
			"companion_strike_draw_size": 92.0,
			"companion_cast_draw_size": 92.0,
		},
		"active_skill_pool": [
			{
				"id": "monkeyring_banana_slice",
				"runtime_kind": "banana_slice",
				"name": "파초미끄럼",
				"description": "빠나몽이 배 주머니에서 바나나를 꺼내 보스 진영 바닥에 던집니다. 성급이 오르면 바나나가 두 개로 늘고 더 멀리 미끄러집니다.",
				"cooldown": 18.0,
				"windup_seconds": 0.45,
				"banana_count_by_level": [1, 2, 2],
				"slip_seconds_by_level": [0.45, 0.604, 0.80],
				"slip_speed_by_level": [15.0, 17.2, 20.0],
				"card_texture_path": "res://assets/sprites/lingpet/monkeyring_banana_slice_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/monkeyring_banana_slice_skill_icon_hwangyeok_v2.png",
			},
			{
				"id": "monkeyring_wild_roar",
				"runtime_kind": "wild_roar",
				"name": "산왕호령",
				"description": "빠나몽이 산왕호령으로 접근하는 공을 위쪽으로 튕겨냅니다. 성급이 오르면 포효 반경과 순간 반사 배율이 커집니다.",
				"cooldown": 27.0,
				"windup_seconds": 0.0,
				"roar_radius_by_level": [180.0, 211.68, 252.0],
				"ball_boost_by_level": [2.6, 3.04, 3.6],
				"card_texture_path": "res://assets/sprites/lingpet/monkeyring_wild_roar_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/monkeyring_wild_roar_skill_icon_hwangyeok_v2.png",
			},
		],
		"effect_text": "공을 직접 받아치면 기력 +40 / 획득 시 파초미끄럼 또는 산왕호령 중 하나를 액티브 스킬로 얻습니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.",
		"concept_art_path": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/monkeyring/monkeyring_cutin_art.png",
		"concept_green_source_path": "res://assets/sprites/lingpet/monkey_lingpet_banana_pouch_tailtip_concept_imagegen_v1_green_source.png",
		"note": "Monkeyring is a live hatch-pool pet sharing the common resonance egg art. Banana Slice ports Monkey King's original banana throw/slip skill into the lingpet active-skill runtime, with the compressed 3-star rank restoring the legacy 0.80s ceiling. Acquisition cut-in uses the 4x4 / 16-frame AutoSprite sheet; acquisition click-dismiss and character-info click use the full 14x7 / 98-frame click Live2D sheet; in-battle companion click uses the downscaled 14x7 / 98-frame 128px companion sheet. In-game SD companion rendering uses a rear-view idle breathing 5x5 / 25-frame sheet, Maribo-style rear-3Q move-left and move-right 5x5 / 25-frame sheets, a dedicated rear tail-slap strike 5x5 / 25-frame sheet, and a Wild Roar rear cast 5x5 / 25-frame sheet.",
	},
	"rabi": {
		"id": "rabi",
		"display_name": "모락모랑",
		"motion_style": "free_flight",
		"enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 168.0,
			"patrol_speed_min": 108.0,
			"patrol_speed_max": 222.0,
			"catch_width": 90.0,
			"catch_height": 50.0,
			# Flight-style lingpet (free_flight): defense intercept is patrol-only, so
			# this stays 0 — a nonzero value would be dead data that only misleads the UI.
			"defense_rate": 0.0,
			# appearance_rate (출현율) shortens the ghost's hidden wait between blinks.
			"appearance_rate": 0.30,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rabi/rabi_companion_25f.png",
			"companion_strike": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rabi/rabi_companion_25f.png",
			"companion_cast": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rabi/rabi_companion_25f.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rabi/rabi_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rabi/rabi_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rabi/rabi_click_reaction_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rabi/rabi_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rabi/rabi_companion_click_reaction_anim.png",
		},
		"visual_layout": {
			"cutin_anim_view_h_ratio": 0.62,
			"cutin_dismiss_view_h_ratio": 0.62,
			"cutin_dismiss_seconds": 3.35,
			"cutin_dismiss_action_portion": 0.92,
			"cutin_dismiss_fade_start": 0.82,
			"click_reaction_draw_size": 64.0,
			"companion_walk_draw_size": 92.0,
			"companion_strike_draw_size": 92.0,
			"companion_cast_draw_size": 92.0,
		},
		"active_skill_pool": [
			{
				"id": "rabi_soul_clone",
				"runtime_kind": "soul_clone",
				"name": "혼령분신술",
				"description": "모락모랑의 혼령분신술로 분신을 소환합니다. 2성부터 2마리, 3성부터 3마리가 나타나고 성급이 오를수록 지속시간도 늘어납니다. 분신은 플레이어 진영을 자유롭게 떠다니며 공을 몸으로 튕겨냅니다.",
				"cooldown": 55.0,
				"windup_seconds": 0.8,
				"clone_count_by_level": [1, 2, 3],
				"duration_seconds_by_level": [15.0, 17.2, 20.0],
				"card_texture_path": "res://assets/sprites/lingpet/rabi_soul_clone_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/rabi_soul_clone_skill_icon_hwangyeok_v2.png",
			},
			{
				"id": "rabi_ghost_summon",
				"runtime_kind": "ghost_summon",
				"name": "쌍혼소환",
				"description": "모락모랑이 맵 중앙에 유령 분신 2개를 소환하여 공을 삼킨 뒤 상대 방향으로 다시 쏘아냅니다.",
				"cooldown": 40.0,
				"windup_seconds": 1.0,
				"card_texture_path": "res://assets/sprites/lingpet/rabi_ghost_summon_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/rabi_ghost_summon_skill_icon_hwangyeok_v2.png",
			},
		],
		"effect_text": "공을 직접 받아치면 기력 +40 / 획득 시 혼령분신술 또는 쌍혼소환 중 하나를 액티브 스킬로 얻습니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.",
		"concept_art_path": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rabi/rabi_cutin_art.png",
		"concept_magenta_source_path": "res://assets/sprites/lingpet/rabi_cutin_art_sd_identity_v2_magenta_source.png",
		"note": "Rabi is a live hatch-pool pet sharing the common resonance egg art. Soul Clone and Ghost Summon now use dedicated skill-card/icon art. Static Live2D source art and the 32-frame acquisition cut-in now use the v3 clean alpha-matte variants that remove connected dark cutout artifacts around the face/body while preserving the accepted SD identity with large ear/wing side appendages. The acquisition click-dismiss cut-in reuses the dedicated 98-frame full-size click Live2D sheet, while in-game companion click uses the downscaled Rabi click-reaction sheet. In-game companion walk/strike/cast currently share the dedicated 25-frame rear-view SD flight movement loop, and the active runtime ports Banshee's Ghost Summon at a 40-second cooldown.",
	},
	"onimaru": {
		"id": "onimaru",
		"display_name": "방망깨비",
		"enabled": true,
		"debug_enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 166.0,
			"patrol_speed_min": 108.0,
			"patrol_speed_max": 222.0,
			"catch_width": 88.0,
			"catch_height": 52.0,
			"defense_rate": 0.16,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_idle": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_companion_25f.png",
			"companion_move_left": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_companion_move_left_25f.png",
			"companion_move_right": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_companion_move_right_25f.png",
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_companion_move_right_25f.png",
			"companion_strike": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_companion_25f.png",
			"companion_cast": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_companion_25f.png",
			"companion_carry": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_companion_25f.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_click_reaction_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_companion_click_reaction_anim.png",
		},
		"visual_layout": {
			"cutin_anim_view_h_ratio": 0.66,
			"cutin_dismiss_view_h_ratio": 0.66,
			"cutin_dismiss_seconds": 3.35,
			"cutin_dismiss_action_portion": 0.92,
			"cutin_dismiss_fade_start": 0.82,
			"click_reaction_draw_size": 82.0,
			"companion_walk_draw_size": 92.0,
			"companion_strike_draw_size": 92.0,
			"companion_cast_draw_size": 92.0,
		},
		"active_skill": {
			"id": "onimaru_headbutt",
			"runtime_kind": "headbutt",
			"name": "귀각충",
			"description": "방망깨비가 시전 순간의 상대 위치로 돌진해 그 자리에 뿔을 박는 단일 박치기입니다. 보스가 착지 전 그 자리를 벗어나면 빈 벽을 들이받고, 충격 폭발 반경 안에 남아 있으면 기절시킵니다. 성급이 오를수록 착지 충격 폭발과 스턴 적용 반경이 함께 넓어지고(약 80→160px), 적중한 상대의 기절 시간이 2.0초→3.5초로 늘어납니다. 단, 박치기 직후 방망깨비 자신도 잠시 행동불능에 빠지는데, 이 자기 기절은 성급이 오를수록 5.0초→2.0초로 짧아집니다.",
			"cooldown": 30.0,
			"windup_seconds": 0.45,
			# Onimaru port of the arena-hero HornCharge: a single committed headbutt
			# (no Lunabi-style combo / random mega). It locks the cast-time boss spot,
			# so the boss can dodge by leaving the blast radius before impact. Leveling:
			# slam_radius (BOTH the visible explosion AND the stun catch zone) widens
			# 80->160px, boss stun grows, self-stun shrinks. ground_slam adds the HornCharge
			# feel: earthquake screen shake + heavy slam sound + shockwave VFX on impact,
			# then a recoil back to the launch lane. dash_radius drives the dash-trail glow.
			"disable_moving_miss": 1.0,
			"ground_slam": 1.0,
			"headbutt_count_by_level": [1, 1, 1],
			# Knockback PARITY with the arena HornCharge: the base skill KNOCKBACK_VELOCITY
			# (13.0, shared with Lunabi) x 5.6 = 72.8 px/frame, matching the Python original's
			# fixed 73 px/frame (downtown/hero_skills.py:4586, itself 104 x 0.7). This rockets
			# the boss across the field into the wall like the original, instead of the old
			# 13 x 1.25 = 16.25 px/frame (~170px) generic-hit shove. Flat across levels because
			# the original HornCharge knockback is a fixed value, not level-scaled. Onimaru-only
			# lever (Lunabi keeps its default KNOCKBACK_SCALE_BY_LEVEL).
			"knockback_scale_by_level": [5.6, 5.6, 5.6],
			"mega_chance_by_level": [0.0, 0.0, 0.0],
			"dash_radius_by_level": [31.0, 40.24, 52.0],
			"slam_radius_by_level": [80.0, 115.2, 160.0],
			"hit_stun_seconds_by_level": [2.0, 2.66, 3.5],
			"self_stun_seconds_by_level": [5.0, 3.68, 2.0],
			# Dedicated debug-only card/icon art. Keep enabled=false until normal release.
			"card_texture_path": "res://assets/sprites/lingpet/onimaru_headbutt_skillcard_imagegen_v1.png",
			"icon_texture_path": "res://assets/sprites/lingpet/onimaru_headbutt_skill_icon_hwangyeok_v2.png",
		},
		"effect_text": "공을 직접 받아치면 기력 +40 / 귀각충: 30초마다 시전 순간의 상대 위치로 돌진해 뿔을 박는 단일 박치기입니다. 보스가 그 자리에 남아 있으면 기절하고, 벗어나면 빈 벽 충돌만 발생합니다. 성급이 오를수록 도달·명중 범위와 상대 기절(2.0~3.5초)이 커지고 자기 기절(5.0~2.0초)은 짧아집니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.",
		"concept_art_path": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/onimaru/onimaru_cutin_art.png",
		"concept_magenta_source_path": "res://assets/sprites/lingpet/onimaru_lingpet_live2d_anchor_v2_amber_magenta_source.png",
		"note": "Onimaru is debug-only and uses the accepted v2 transparent Live2D anchor recolored to the amber/gold first-choice ring-part gem palette as the source for a dedicated AutoSprite-derived 8x4 / 32-frame acquisition Live2D loop, a dedicated identity-locked standing companion idle sheet, a dedicated AutoSprite left/right companion movement pair, a dedicated AutoSprite-derived kanabo strike sheet aligned to the runtime impact frame, and a dedicated AutoSprite-derived 14x7 click reaction sheet shared by acquisition dismiss and panel click. The click sheet uses the grip-fix retime that removes early frames where the kanabo reads as dropped, with a downscaled companion click sheet for battle. Dedicated Headbutt card/icon art is accepted. Onimaru was promoted to the production hatch pool (enabled:true) on 2026-07-04, keeping debug_enabled:true for F7 quick-select; pending in-game pixel/feel QA.",
	},
	"rahoset": {
		"id": "rahoset",
		"display_name": "라호세트",
		"motion_style": "sortie_flight",
		"enabled": true,
		"debug_enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 168.0,
			"patrol_speed_min": 112.0,
			"patrol_speed_max": 224.0,
			"catch_width": 92.0,
			"catch_height": 50.0,
			# Flight-style lingpet (sortie_flight): defense intercept is patrol-only,
			# so this stays 0 and the F7 slider routes to appearance_rate instead.
			"defense_rate": 0.0,
			"appearance_rate": 0.30,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_idle": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rahoset/rahoset_companion_25f.png",
			"companion_move_left": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rahoset/rahoset_companion_25f.png",
			"companion_move_right": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rahoset/rahoset_companion_25f.png",
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rahoset/rahoset_companion_25f.png",
			"companion_strike": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rahoset/rahoset_companion_25f.png",
			"companion_cast": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rahoset/rahoset_companion_25f.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rahoset/rahoset_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rahoset/rahoset_cutin_anim.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rahoset/rahoset_click_reaction_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rahoset/rahoset_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rahoset/rahoset_companion_click_reaction_anim.png",
		},
		"visual_layout": {
			"cutin_anim_view_h_ratio": 0.66,
			"cutin_dismiss_view_h_ratio": 0.66,
			"cutin_dismiss_seconds": 3.35,
			"cutin_dismiss_action_portion": 0.86,
			"cutin_dismiss_fade_start": 0.72,
			"click_reaction_draw_size": 82.0,
			"companion_walk_draw_size": 92.0,
			"companion_strike_draw_size": 92.0,
			"companion_cast_draw_size": 92.0,
		},
		"active_skill": {
			"id": "rahoset_sand_prison",
			"runtime_kind": "sand_prison",
			"name": "황사진옥",
			"description": "라호세트가 보스 주위에 황사진옥을 세웁니다. 생성 시간은 1성 1.5초에서 3성 0.7초로 짧아지고, 생성 중 보스가 진옥 밖으로 빠져나가면 MISS가 되어 진옥이 모래바람에 쓸려 사라집니다. 붙잡히면 감금 시간이 1성 2.3초에서 3성 4초까지 늘어나며 보스의 좌우 이동 범위가 진옥 안으로 제한됩니다. 2성은 30%로 1회, 3성은 50%로 최대 2회 다시 소환합니다.",
			"cooldown": 30.0,
			"cooldown_by_level": [30.0, 30.0, 30.0],
			"windup_seconds": 0.4,
			"windup_seconds_by_level": [0.4, 0.4, 0.4],
			"card_texture_path": "res://assets/sprites/lingpet/rahoset_sand_prison_skillcard_imagegen_v1.png",
			"icon_texture_path": "res://assets/sprites/lingpet/rahoset_sand_prison_skill_icon_hwangyeok_v2.png",
		},
		"effect_text": "공을 직접 받아치면 기력 +40 / 황사진옥: 30초마다 보스 주위에 진옥을 세웁니다. 생성(1성 1.5초~3성 0.7초) 중 보스가 빠져나가면 MISS, 붙잡히면 감금(1성 2.3초~3성 4초) 동안 좌우 이동이 진옥 안으로 제한됩니다. 2성은 30%로 1회, 3성은 50%로 최대 2회 다시 소환합니다. 패시브 효과는 획득 시 공용 풀에서 결정됩니다.",
		"concept_art_path": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/rahoset/rahoset_cutin_art.png",
		"concept_magenta_source_path": "res://assets/sprites/lingpet/rahoset_lingpet_live2d_anchor_v1_magenta_source.png",
		"note": "Rahoset is debug-only. The Sand Prison active-skill runtime shipped 2026-07-02 (lingpet_sand_prison_skill + host/dispatcher wiring, sealed by lingpet_sand_prison_skill_smoke); dedicated Sand Prison card/icon art is now accepted for debug-only use. In-game companion sheets are now REAR-VIEW (뒷모습): companion_idle/move/walk/cast use rahoset_companion_rear_hover_25f (custom AutoSprite strict-back-view wing-flap hover), companion_strike uses rahoset_companion_rear_strike_25f (rear forward dive, wings sweep, impact remapped to animator cell 22). This replaces the earlier front-hover placeholder (superseded/removed) so the flight pet faces away like the other pets. Acquisition/click/panel playback still use the AutoSprite-derived staff-action transition sheet (frame 0 matches the acquisition hover angle, then eases into the raised-staff open-wing action pose). Rahoset was promoted to the production hatch pool (enabled:true) on 2026-07-04, keeping debug_enabled:true for F7 quick-select; pending in-game pixel/feel QA.",
	},
	"orosha": {
		"id": "orosha",
		"display_name": "오로샤",
		"motion_style": "patrol",
		"enabled": true,
		"debug_enabled": true,
		"hatch_weight": 1.0,
		"required_hits": 1,
		"unlock": {
			"league_mode": "junior",
			"character_type": "smasher",
		},
		"stats": {
			"patrol_speed_default": 172.0,
			"patrol_speed_min": 112.0,
			"patrol_speed_max": 232.0,
			"catch_width": 96.0,
			"catch_height": 54.0,
			# Ground patrol lingpet: defense intercept uses the normal patrol path.
			"defense_rate": 0.16,
			"hit_gauge_gain": 40.0,
			"gauge_gain_bonus_pct": 0.0,
		},
		"visuals": {
			"egg": SHARED_GUARDIAN_SPIRIT_EGG_PATH,
			"egg_crack_1": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_1_PATH,
			"egg_crack_2": SHARED_GUARDIAN_SPIRIT_EGG_CRACK_2_PATH,
			"companion_idle": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_companion_25f.png",
			"companion_move_left": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_companion_move_48f.png",
			"companion_move_right": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_companion_move_48f.png",
			"companion_walk": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_companion_move_48f.png",
			"companion_distance_roll_source": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_companion_round_roll_source.png",
			"companion_strike": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_companion_25f.png",
			"companion_cast": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_companion_25f.png",
			"companion_star_coil_bind": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_companion_star_coil_bind_16f.png",
			"cutin_art": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_cutin_art.png",
			"cutin_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_cutin_anim.png",
			"cutin_vfx_anim": "res://assets/sprites/lingpet/orosha_acquire_vfx_autosprite_16f.png",
			"cutin_dismiss_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_click_reaction_anim.png",
			"click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_click_reaction_anim.png",
			"companion_click_reaction_anim": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_companion_click_reaction_anim.png",
		},
		"visual_layout": {
			"cutin_anim_view_h_ratio": 0.66,
			"cutin_vfx_cols": 4.0,
			"cutin_vfx_rows": 4.0,
			"cutin_vfx_frame_count": 16.0,
			"cutin_vfx_fps": 16.0,
			"cutin_vfx_view_h_ratio": 1.05,
			"cutin_vfx_alpha": 0.82,
			"cutin_dismiss_view_h_ratio": 0.66,
			"cutin_dismiss_seconds": 3.35,
			"cutin_dismiss_action_portion": 0.86,
			"cutin_dismiss_fade_start": 0.72,
			"click_reaction_draw_size": 84.0,
			"companion_walk_draw_size": 98.0,
			"companion_distance_roll_enabled": 1.0,
			"companion_distance_roll_radius": 49.0,
			"companion_distance_roll_stop_deceleration": 16.0,
			"companion_distance_roll_max_angular_velocity": 6.0,
			"companion_star_coil_bind_cols": 4.0,
			"companion_star_coil_bind_rows": 4.0,
			"companion_star_coil_bind_frame_count": 16.0,
			"companion_star_coil_bind_draw_size": 150.0,
			"companion_stop_freeze_move_frame": 1.0,
			"companion_move_left_cols": 8.0,
			"companion_move_left_rows": 6.0,
			"companion_move_left_frame_count": 48.0,
			"companion_move_right_cols": 8.0,
			"companion_move_right_rows": 6.0,
			"companion_move_right_frame_count": 48.0,
			"companion_walk_cols": 8.0,
			"companion_walk_rows": 6.0,
			"companion_walk_frame_count": 48.0,
			"companion_strike_draw_size": 98.0,
			"companion_cast_draw_size": 98.0,
		},
		"active_skill_pool": [
			{
				"id": "orosha_star_coil",
				"runtime_kind": "star_coil",
				"name": "별똬리",
				"description": "오로샤가 가까운 벽을 굴러 올라가 보스를 별자리 고리로 휘감아 1.5~3.5초 동안 이동 속도를 60% 늦춥니다. 둔화가 끝나면 반대편 벽으로 굴러 내려옵니다.",
				"cooldown": 40.0,
				"cooldown_by_level": [40.0, 35.6, 30.0],
				"windup_seconds": 0.3,
				"slow_duration": 1.5,
				"slow_duration_by_level": [1.5, 2.38, 3.5],
				"slow_multiplier": 0.4,
				"card_texture_path": "res://assets/sprites/lingpet/orosha_star_coil_skillcard_imagegen_v1.png",
				"icon_texture_path": "res://assets/sprites/lingpet/orosha_star_coil_skill_icon_hwangyeok_v2.png",
				"motion_hint": "patrol_auto_boss_slow",
				"how_to_use": "랠리 중 자동 발동합니다. 공 하강 조건 없이 보스에게 둔화를 겁니다.",
			},
		],
		"effect_text": "오로샤는 가까운 벽을 타고 올라가 보스를 별자리 고리뱀으로 휘감는 별똬리를 자동 발동합니다. 보스 위치는 고정하지 않고 이동 속도만 잠시 늦춥니다.",
		"concept_art_path": "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/orosha/orosha_cutin_art.png",
		"concept_magenta_source_path": "res://assets/sprites/lingpet/orosha_lingpet_live2d_anchor_v1_magenta_source.png",
		"note": "Orosha is a live hatch-pool pet with accepted Star Coil card/icon assets, audio hooks, and final hatch-pool QA. Orosha is a grounded rolling-hoop pet: companion movement uses an AutoSprite-generated complete circular hoop redraw as a distance-based full runtime roll with a short visual deceleration coast on stop, avoiding the lumpy full rotation from the non-circular rear-view source art; the native left/right 8x6 / 48-frame AutoSprite ground-roll sheets remain as fallback assets. Star Coil is a patrol-auto boss slow skill that keeps boss movement AI authoritative and writes only live slow flags. Acquisition uses the rigid v2 AutoSprite Live2D sheet that avoids face-only rotation plus a separate AutoSprite VFX layer, and click/dismiss/panel playback uses the rolling-hoop AutoSprite sheet.",
	},
}


static func get_default_pet_id() -> String:
	return DEFAULT_PET_ID


static func has_pet(pet_id: String) -> bool:
	return is_pet_available_for_runtime_from_entries(PETS, pet_id)


static func get_pet_ids(include_disabled: bool = false) -> Array[String]:
	var result: Array[String] = []
	for pet_id in PETS.keys():
		var entry: Variant = PETS.get(pet_id, {})
		if include_disabled or (entry is Dictionary and _is_entry_enabled(entry as Dictionary)):
			result.append(str(pet_id))
	return result


static func get_debug_pet_ids() -> Array[String]:
	var result: Array[String] = []
	for pet_id in PETS.keys():
		var entry: Variant = PETS.get(pet_id, {})
		if entry is Dictionary and (_is_entry_enabled(entry as Dictionary) or _is_entry_debug_enabled(entry as Dictionary)):
			result.append(str(pet_id))
	return result


static func is_pet_enabled(pet_id: String) -> bool:
	return is_pet_enabled_from_entries(PETS, pet_id)


static func is_pet_enabled_from_entries(entries: Dictionary, pet_id: String) -> bool:
	var normalized := _normalize_pet_id(pet_id)
	var entry: Variant = _get_entry_from_entries(entries, normalized)
	return entry is Dictionary and _is_entry_enabled(entry as Dictionary)


static func is_pet_available_for_runtime_from_entries(entries: Dictionary, pet_id: String) -> bool:
	var normalized := _normalize_pet_id(pet_id)
	var entry: Variant = _get_entry_from_entries(entries, normalized)
	return entry is Dictionary and (
		_is_entry_enabled(entry as Dictionary)
		or _is_entry_debug_enabled(entry as Dictionary)
	)


static func is_pet_debug_enabled(pet_id: String) -> bool:
	var normalized := _normalize_pet_id(pet_id)
	var entry: Variant = _get_entry_from_entries(PETS, normalized)
	return entry is Dictionary and _is_entry_debug_enabled(entry as Dictionary)


static func get_entry(pet_id: String) -> Dictionary:
	# Public, mutation-safe entry accessor: returns a deep copy so external
	# callers can store / mutate freely. Hot read-only getters must NOT use this
	# -- they go through _get_entry_ref() to avoid a full PETS-entry deep copy on
	# every per-frame draw/update call (see the perf note on _get_entry_ref).
	return _get_entry_ref(pet_id).duplicate(true)


# Read-only, non-copying entry accessor for per-frame hot paths. The companion
# draw/update loop resolves visuals, layout, stats, display name, and the active
# skill pool every frame; routing those through the deep-copying get_entry()
# duplicated the (large, multi-skill) PETS entry dozens of times per frame.
# Callers here only READ from the returned dict (or duplicate downstream via
# _normalize_skill_pool / _apply_skill_level_values), so sharing the const ref
# is safe. Do NOT mutate the returned dictionary.
static func _get_entry_ref(pet_id: String) -> Dictionary:
	var normalized := _normalize_pet_id(pet_id)
	if PETS.has(normalized):
		return PETS[normalized] as Dictionary
	return PETS[DEFAULT_PET_ID] as Dictionary


static func is_front_presentation_static(pet_id: String) -> bool:
	# S1 정적 정면 모델 여부. 획득 오버레이의 per-frame draw 경로에서 호출되므로
	# 딥카피 없는 _get_entry_ref를 쓴다 (per-frame catalog lookup trap).
	return str(_get_entry_ref(pet_id).get(FRONT_PRESENTATION_MODEL_KEY, FRONT_PRESENTATION_DYNAMIC)) == FRONT_PRESENTATION_STATIC


# 탑다운 골격 씰이 결손/오류 모델을 독립 검증할 때 쓰는 테스트 전용 오버라이드.
# 프로덕션 엔트리는 mount_presentation_model 로 직접 활성화한다.
static var _mount_presentation_test_overrides: Dictionary = {}


static func set_mount_presentation_override_for_tests(pet_id: String, model: String, base_path: String, visual_layout: Dictionary = {}) -> void:
	# visual_layout 은 MOUNT_TOPDOWN_REQUIRED_LAYOUT_KEYS 6값을 공급하는 통로다.
	# 런타임이 결손 레이아웃을 fail-closed 로 거부하므로(§B-2), 골격 씰도 실제
	# M 규격(그리드·draw_size)과 안장 소켓을 그대로 넣어야 그림이 성립한다.
	_mount_presentation_test_overrides[_normalize_pet_id(pet_id)] = {
		"model": model,
		"base_path": base_path,
		"visual_layout": visual_layout.duplicate(true),
	}


static func clear_mount_presentation_test_overrides() -> void:
	_mount_presentation_test_overrides.clear()


static func is_mount_presentation_topdown(pet_id: String) -> bool:
	# S3-a 탑다운 렌더 모델 여부. 매 프레임 탑승 게이트에서 호출되므로 딥카피 없는
	# _get_entry_ref 를 쓴다. 미선언(현행 목말/일반)은 false.
	if not _mount_presentation_test_overrides.is_empty():
		var override: Variant = _mount_presentation_test_overrides.get(_normalize_pet_id(pet_id), null)
		if override is Dictionary:
			return str((override as Dictionary).get("model", "")) == MOUNT_PRESENTATION_TOPDOWN
	return str(_get_entry_ref(pet_id).get(MOUNT_PRESENTATION_MODEL_KEY, "")) == MOUNT_PRESENTATION_TOPDOWN


static func get_display_name(pet_id: String) -> String:
	return str(_get_entry_ref(pet_id).get("display_name", _normalize_pet_id(pet_id)))


static func get_required_hits(pet_id: String, fallback: int = 1) -> int:
	return max(1, int(_get_entry_ref(pet_id).get("required_hits", fallback)))


static func get_stat(pet_id: String, stat_name: String, fallback: float = 0.0) -> float:
	var stats: Variant = _get_entry_ref(pet_id).get("stats", {})
	if stats is Dictionary:
		return float((stats as Dictionary).get(stat_name, fallback))
	return fallback


static func get_visual_layout_value(pet_id: String, layout_key: String, fallback: float = 0.0) -> float:
	# 테스트 오버라이드 훅(8-10). 프로덕션에서는 is_empty() 한 번 외에 무비용이다.
	#
	# ⚠️ 오버라이드에 visual_layout 이 있으면 **M 레이아웃의 전부**다 — 없는 키는
	# shipped 엔트리로 폴백하지 않고 fallback 인자를 돌려준다. 부분 상속을 허용하면
	# "키 결손" 축을 만들 수 없다: 출하 백린이 6키를 갖게 된 뒤로는 오버라이드에서
	# 키를 지워도 shipped 값이 그대로 새어 들어와 fail-closed 레그가 통과해버린다.
	if not _mount_presentation_test_overrides.is_empty() and layout_key.begins_with(MOUNT_BASE_VISUAL_KEY):
		var override: Variant = _mount_presentation_test_overrides.get(_normalize_pet_id(pet_id), null)
		if override is Dictionary:
			var layout_override: Variant = (override as Dictionary).get("visual_layout", {})
			if layout_override is Dictionary and not (layout_override as Dictionary).is_empty():
				var layout_dict: Dictionary = layout_override
				return float(layout_dict[layout_key]) if layout_dict.has(layout_key) else fallback
	var visual_layout: Variant = _get_entry_ref(pet_id).get("visual_layout", {})
	if visual_layout is Dictionary:
		return float((visual_layout as Dictionary).get(layout_key, fallback))
	return fallback


static func clamp_skill_level(level: int) -> int:
	# Raw/base ownership boundary. Do not use this for effective ranks.
	return clampi(level, SKILL_LEVEL_MIN, SKILL_LEVEL_MAX)


static func normalize_effective_skill_level(level: int) -> int:
	return maxi(SKILL_LEVEL_MIN, level)


static func resolve_level_array_value(
	values: Array,
	level: int,
	fallback: Variant = 0.0,
	extrapolate_numeric: bool = true,
	numeric_floor: Variant = null
) -> Variant:
	if values.is_empty():
		return fallback
	var effective_level := normalize_effective_skill_level(level)
	if effective_level <= values.size():
		return values[effective_level - 1]
	var last_value: Variant = values[values.size() - 1]
	if not extrapolate_numeric or values.size() < SKILL_LEVEL_MAX:
		return last_value
	var first_value: Variant = values[0]
	# Integer tables encode counts, unlocks, and other structural milestones.
	# They keep the legacy 5-star endpoint after authored rank 3. Float lanes
	# continue with the legacy one-rank slope so an effective 4+ bonus remains
	# meaningful, matching the player-Mugong overcap contract.
	if first_value is int and last_value is int:
		return last_value
	if not (first_value is float or first_value is int):
		return last_value
	if not (last_value is float or last_value is int):
		return last_value
	# Repeated endpoints encode authored milestone/step lanes (for example a
	# probability that unlocks at rank 2 and stays flat at rank 3). They hold the
	# endpoint instead of acquiring an accidental continuous overflow slope.
	var previous_value: Variant = values[values.size() - 2]
	if (
		(previous_value is float or previous_value is int)
		and is_equal_approx(float(previous_value), float(last_value))
	):
		return last_value
	var overflow_steps := effective_level - SKILL_LEVEL_MAX
	var legacy_step := (float(last_value) - float(first_value)) / LEGACY_AUTHORED_LEVEL_SPAN
	var extrapolated := float(last_value) + legacy_step * float(overflow_steps)
	if numeric_floor is float or numeric_floor is int:
		extrapolated = maxf(float(numeric_floor), extrapolated)
	return extrapolated


static func get_skill_level_value(skill_data: Dictionary, effect_key: String, level: int, fallback: float = 0.0) -> float:
	var level_values_key := effect_key + "_by_level"
	var level_values: Variant = skill_data.get(level_values_key, [])
	if level_values is Array and not (level_values as Array).is_empty():
		return float(resolve_level_array_value(
			level_values as Array,
			level,
			fallback,
			true,
			LEVEL_VALUE_NUMERIC_FLOORS.get(effect_key, null)
		))
	return float(skill_data.get(effect_key, fallback))


static func get_active_skill(pet_id: String, skill_id: String = DEFAULT_ACTIVE_SKILL_SENTINEL, level: int = DEFAULT_ACTIVE_SKILL_LEVEL) -> Dictionary:
	level = normalize_effective_skill_level(level)
	var active_pool := get_active_skill_pool(pet_id)
	var normalized_skill_id := _normalize_skill_id(skill_id)
	var allow_primary_fallback := normalized_skill_id == DEFAULT_ACTIVE_SKILL_SENTINEL
	if allow_primary_fallback:
		normalized_skill_id = ""
	if normalized_skill_id != "":
		for skill in active_pool:
			if _normalize_skill_id(str(skill.get("id", ""))) == normalized_skill_id:
				return _apply_active_skill_level(skill, level)
	if allow_primary_fallback and not active_pool.is_empty():
		return _apply_active_skill_level(active_pool[0], level)
	return {}


static func get_active_skill_pool(pet_id: String) -> Array[Dictionary]:
	return _get_active_skill_pool_from_entry(_get_entry_ref(pet_id), true)


static func get_active_skill_entry(skill_id: String) -> Dictionary:
	var normalized := _normalize_skill_id(skill_id)
	if normalized == "":
		return {}
	var skill: Variant = _get_active_skill_id_index().get(normalized, null)
	if skill is Dictionary:
		return (skill as Dictionary).duplicate(true)
	return {}


static func has_active_skill_entry(skill_id: String) -> bool:
	var normalized := _normalize_skill_id(skill_id)
	if normalized == "":
		return false
	return _get_active_skill_id_index().has(normalized)


static func get_active_skill_entry_from_entries(entries: Dictionary, skill_id: String) -> Dictionary:
	var normalized := _normalize_skill_id(skill_id)
	if normalized == "":
		return {}
	for raw_pet_id in entries.keys():
		var entry: Variant = entries.get(raw_pet_id, {})
		if not (entry is Dictionary):
			continue
		for skill in _get_active_skill_pool_from_entry(entry as Dictionary, true):
			if _normalize_skill_id(str(skill.get("id", ""))) == normalized:
				return skill.duplicate(true)
	return {}


static func get_active_skill_runtime_kind(skill_id: String) -> String:
	var skill := get_active_skill_entry(skill_id)
	return str(skill.get("runtime_kind", "")).strip_edges().to_lower()


static func get_active_skill_runtime_kind_from_entries(entries: Dictionary, skill_id: String) -> String:
	var skill := get_active_skill_entry_from_entries(entries, skill_id)
	return str(skill.get("runtime_kind", "")).strip_edges().to_lower()


static func get_visual_path(pet_id: String, visual_key: String) -> String:
	# 8-10 테스트 오버라이드: mount base 키 한정. 프로덕션은 dict 가 비어 있어
	# is_empty() 단락으로 즉시 통과한다(핫패스 무비용 유지).
	if not _mount_presentation_test_overrides.is_empty() and visual_key == MOUNT_BASE_VISUAL_KEY:
		var override: Variant = _mount_presentation_test_overrides.get(_normalize_pet_id(pet_id), null)
		if override is Dictionary:
			return str((override as Dictionary).get("base_path", ""))
	var visuals: Variant = _get_entry_ref(pet_id).get("visuals", {})
	if visuals is Dictionary:
		return str((visuals as Dictionary).get(visual_key, ""))
	return ""


static func get_passive_icon_path(pet_id: String, passive_id: String) -> String:
	var passive_icons: Variant = _get_entry_ref(pet_id).get("passive_icons", {})
	if passive_icons is Dictionary:
		var icon_path := str((passive_icons as Dictionary).get(passive_id, ""))
		if icon_path != "":
			return icon_path
	var passive := get_passive_skill(pet_id, passive_id)
	return str(passive.get("icon_texture_path", ""))


static func get_passive_skill(_pet_id: String, passive_id: String = "", level: int = DEFAULT_PASSIVE_SKILL_LEVEL) -> Dictionary:
	level = normalize_effective_skill_level(level)
	# Resolve a single passive against the common pool. This used to build the
	# WHOLE level-applied pool (one deep copy per passive) just to pick one entry,
	# then re-apply the level a second time -- and get_active_skill() /
	# current_profile call it several times per frame for cooldown/windup/stat
	# scaling, so the discarded copies dominated the companion hot path. Match the
	# raw const pool directly and apply the level exactly once.
	var normalized_passive_id := _normalize_passive_skill_id_alias(passive_id)
	if normalized_passive_id != "":
		for passive in COMMON_PASSIVE_SKILL_POOL:
			if _normalize_skill_id(str((passive as Dictionary).get("id", ""))) == normalized_passive_id:
				return _apply_skill_level_values(passive as Dictionary, level)
	if not COMMON_PASSIVE_SKILL_POOL.is_empty():
		return _apply_skill_level_values(COMMON_PASSIVE_SKILL_POOL[0] as Dictionary, level)
	return {}


static func get_passive_skill_pool(_pet_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for passive in COMMON_PASSIVE_SKILL_POOL:
		result.append(_apply_skill_level_values(passive, DEFAULT_PASSIVE_SKILL_LEVEL))
	return result


static func get_passive_skill_entry(passive_id: String) -> Dictionary:
	var normalized := _normalize_passive_skill_id_alias(passive_id)
	if normalized == "":
		return {}
	for passive in get_passive_skill_pool(DEFAULT_PET_ID):
		if _normalize_skill_id(str(passive.get("id", ""))) == normalized:
			return passive.duplicate(true)
	return {}


static func pick_skill_loadout(pet_id: String, rng: RandomNumberGenerator = null) -> Dictionary:
	var roll_rng: RandomNumberGenerator = rng
	if roll_rng == null:
		roll_rng = RandomNumberGenerator.new()
		roll_rng.randomize()
	var active_skill := get_active_skill(pet_id)
	var active_id := str(active_skill.get("id", "")).strip_edges()
	var active_level := _roll_hatch_skill_level(roll_rng) if active_id != "" else 0
	# Hatch passive identity is randomly drawn from the shared common passive pool so a
	# A hatched pet no longer always starts on pool[0] (기맥공명). Passives added to
	# COMMON_PASSIVE_SKILL_POOL later join the draw automatically. Roll the identity first,
	# then its level, mirroring the active id-then-level shape above.
	var passive_id := _roll_hatch_passive_id(roll_rng)
	var passive_level := _roll_hatch_skill_level(roll_rng) if passive_id != "" else 0
	if _normalize_pet_id(pet_id) == "baekrin":
		# 백린의 두 액티브는 서로 다른 슬롯 계약이다. 자동형 목린변신과
		# interaction_permit 안장을 처음부터 함께 지급한다.
		active_level = maxi(active_level, DEFAULT_ACTIVE_SKILL_LEVEL)
		return {
			"active_skill_id": "baekrin_mokrin_transform",
			"active_skill_level": active_level,
			"active_slot_count": MAX_ACTIVE_SLOT_COUNT,
			"active_skill_ids": ["baekrin_mokrin_transform", "baekrin_saddle"],
			"active_skill_levels": {
				"baekrin_mokrin_transform": active_level,
				"baekrin_saddle": DEFAULT_ACTIVE_SKILL_LEVEL,
			},
			"passive_skill_id": passive_id if passive_level > 0 else "",
			"passive_skill_level": passive_level,
			"passive_slot_count": DEFAULT_PASSIVE_SLOT_COUNT if passive_level > 0 else 0,
			"passive_skill_ids": [passive_id] if passive_level > 0 else [],
			"passive_skill_levels": {passive_id: passive_level} if passive_level > 0 else {},
		}
	return {
		"active_skill_id": active_id if active_level > 0 else "",
		"active_skill_level": active_level,
		"active_slot_count": DEFAULT_ACTIVE_SLOT_COUNT if active_level > 0 else 0,
		"active_skill_ids": [active_id] if active_level > 0 else [],
		"active_skill_levels": {active_id: active_level} if active_level > 0 else {},
		"passive_skill_id": passive_id if passive_level > 0 else "",
		"passive_skill_level": passive_level,
		"passive_slot_count": DEFAULT_PASSIVE_SLOT_COUNT if passive_level > 0 else 0,
		"passive_skill_ids": [passive_id] if passive_level > 0 else [],
		"passive_skill_levels": {passive_id: passive_level} if passive_level > 0 else {},
	}


static func build_empty_loadout(_pet_id: String = "") -> Dictionary:
	return {
		"active_skill_id": "",
		"active_skill_level": 0,
		"active_slot_count": 0,
		"active_skill_ids": [],
		"active_skill_levels": {},
		"passive_skill_id": "",
		"passive_skill_level": 0,
		"passive_slot_count": 0,
		"passive_skill_ids": [],
		"passive_skill_levels": {},
	}


static func build_default_loadout(pet_id: String) -> Dictionary:
	var active_skill := get_active_skill(pet_id)
	var passive_skill := get_passive_skill(pet_id)
	var passive_id := str(passive_skill.get("id", ""))
	if _normalize_pet_id(pet_id) == "baekrin":
		return {
			"active_skill_id": "baekrin_mokrin_transform",
			"active_skill_level": DEFAULT_ACTIVE_SKILL_LEVEL,
			"active_slot_count": MAX_ACTIVE_SLOT_COUNT,
			"active_skill_ids": ["baekrin_mokrin_transform", "baekrin_saddle"],
			"active_skill_levels": {
				"baekrin_mokrin_transform": DEFAULT_ACTIVE_SKILL_LEVEL,
				"baekrin_saddle": DEFAULT_ACTIVE_SKILL_LEVEL,
			},
			"passive_skill_id": passive_id,
			"passive_skill_level": DEFAULT_PASSIVE_SKILL_LEVEL,
			"passive_slot_count": DEFAULT_PASSIVE_SLOT_COUNT,
			"passive_skill_ids": [passive_id] if passive_id != "" else [],
			"passive_skill_levels": {passive_id: DEFAULT_PASSIVE_SKILL_LEVEL} if passive_id != "" else {},
		}
	return {
		"active_skill_id": str(active_skill.get("id", "")),
		"active_skill_level": DEFAULT_ACTIVE_SKILL_LEVEL,
		"active_slot_count": DEFAULT_ACTIVE_SLOT_COUNT,
		"active_skill_ids": [str(active_skill.get("id", ""))] if str(active_skill.get("id", "")) != "" else [],
		"active_skill_levels": {str(active_skill.get("id", "")): DEFAULT_ACTIVE_SKILL_LEVEL} if str(active_skill.get("id", "")) != "" else {},
		"passive_skill_id": passive_id,
		"passive_skill_level": DEFAULT_PASSIVE_SKILL_LEVEL,
		"passive_slot_count": DEFAULT_PASSIVE_SLOT_COUNT,
		"passive_skill_ids": [passive_id] if passive_id != "" else [],
		"passive_skill_levels": {passive_id: DEFAULT_PASSIVE_SKILL_LEVEL} if passive_id != "" else {},
	}


static func _roll_hatch_skill_level(rng: RandomNumberGenerator) -> int:
	return clampi(rng.randi_range(0, 3), 0, 3)


static func _roll_hatch_passive_id(rng: RandomNumberGenerator) -> String:
	# Uniformly pick one passive from the shared common pool for a hatch roll. The pool is
	# pet-agnostic (every lingpet shares COMMON_PASSIVE_SKILL_POOL), so this scales with any
	# future passive added to that list without further wiring. Returns "" only for the
	# defensive empty-pool case; the caller then treats the passive channel as absent.
	if COMMON_PASSIVE_SKILL_POOL.is_empty():
		return ""
	var index := rng.randi_range(0, COMMON_PASSIVE_SKILL_POOL.size() - 1)
	return str((COMMON_PASSIVE_SKILL_POOL[index] as Dictionary).get("id", "")).strip_edges()


static func is_interaction_permit_skill_data(skill_data: Dictionary) -> bool:
	return str(skill_data.get(ACTIVATION_MODEL_KEY, ACTIVATION_MODEL_LAUNCH)).strip_edges() == ACTIVATION_MODEL_INTERACTION_PERMIT


# per-frame 소비자용 O(1) 판정 (공유 쿨다운 면역 동기화 등) — 인덱스 참조를
# 읽기만 하고 딥카피하지 않는다 (per-frame catalog lookup trap).
static func is_interaction_permit_skill_id(skill_id: String) -> bool:
	var normalized := _normalize_skill_id(skill_id)
	if normalized == "":
		return false
	var skill: Variant = _get_active_skill_id_index().get(normalized, null)
	if skill is Dictionary:
		return is_interaction_permit_skill_data(skill as Dictionary)
	return false


# 획득 노출용 풀: 부화 롤·기본 로드아웃·후보/교체 오퍼·디버그 일반 후보는 이
# 헬퍼를 써야 한다. acquisition_locked 스킬은 제외되지만, 명시 장착 정규화
# (normalize_active_skill_id)는 전체 풀을 계속 본다 — 정의와 노출의 분리.
static func get_acquirable_active_skill_pool(pet_id: String) -> Array[Dictionary]:
	var acquirable: Array[Dictionary] = []
	for skill in get_active_skill_pool(pet_id):
		if bool(skill.get(ACQUISITION_LOCKED_KEY, false)):
			continue
		acquirable.append(skill)
	return acquirable


static func normalize_active_skill_id(pet_id: String, skill_id: String) -> String:
	var normalized := _normalize_skill_id(skill_id)
	if normalized == "":
		return ""
	for skill in get_active_skill_pool(pet_id):
		if _normalize_skill_id(str(skill.get("id", ""))) == normalized:
			return str(skill.get("id", "")).strip_edges()
	return ""


static func normalize_passive_skill_id(pet_id: String, passive_id: String) -> String:
	var normalized := _normalize_passive_skill_id_alias(passive_id)
	if normalized == "":
		return ""
	for passive in get_passive_skill_pool(pet_id):
		if _normalize_skill_id(str(passive.get("id", ""))) == normalized:
			return str(passive.get("id", "")).strip_edges()
	return ""


static func get_effect_text(pet_id: String) -> String:
	return str(_get_entry_ref(pet_id).get("effect_text", ""))


static func get_motion_style(pet_id: String) -> String:
	return str(_get_entry_ref(pet_id).get("motion_style", "patrol")).strip_edges().to_lower()


static func validate_catalog(require_existing_files: bool = false) -> Array[String]:
	return validate_entries(PETS, require_existing_files)


static func validate_entries(entries: Dictionary, require_existing_files: bool = false) -> Array[String]:
	var issues: Array[String] = []
	var seen_ids := {}
	_validate_passive_skill_pool("common_passive_skill_pool", get_passive_skill_pool(DEFAULT_PET_ID), issues, require_existing_files)
	for raw_pet_id in entries.keys():
		var pet_id := _normalize_pet_id(str(raw_pet_id))
		var entry: Variant = entries.get(raw_pet_id, {})
		if pet_id == "":
			issues.append("entry key is empty")
			continue
		if bool(seen_ids.get(pet_id, false)):
			issues.append("%s: duplicate normalized pet id" % pet_id)
		seen_ids[pet_id] = true
		if not (entry is Dictionary):
			issues.append("%s: entry must be a Dictionary" % pet_id)
			continue
		issues.append_array(validate_entry(pet_id, entry as Dictionary, require_existing_files))
	return issues


static func validate_entry(pet_id: String, entry: Dictionary, require_existing_files: bool = false) -> Array[String]:
	var issues: Array[String] = []
	var normalized := _normalize_pet_id(pet_id)
	var entry_id := _normalize_pet_id(str(entry.get("id", "")))
	if entry_id == "":
		issues.append("%s: missing id" % normalized)
	elif entry_id != normalized:
		issues.append("%s: id mismatch (%s)" % [normalized, entry_id])
	if str(entry.get("display_name", "")).strip_edges() == "":
		issues.append("%s: missing display_name" % normalized)
	if float(entry.get("hatch_weight", 0.0)) <= 0.0:
		issues.append("%s: hatch_weight must be > 0" % normalized)
	if int(entry.get("required_hits", 0)) < 1:
		issues.append("%s: required_hits must be >= 1" % normalized)
	var unlock: Variant = entry.get("unlock", {})
	if not (unlock is Dictionary):
		issues.append("%s: unlock must be a Dictionary" % normalized)
	if not _is_entry_enabled(entry):
		return issues
	_validate_required_stats(normalized, entry, issues)
	_validate_required_visuals(normalized, entry, issues, require_existing_files)
	_validate_active_skill(normalized, entry, issues, require_existing_files)
	_validate_passive_icons(normalized, entry, issues, require_existing_files)
	_validate_passive_skills(normalized, entry, issues, require_existing_files)
	if str(entry.get("effect_text", "")).strip_edges() == "":
		issues.append("%s: missing effect_text" % normalized)
	return issues


static func _validate_required_stats(pet_id: String, entry: Dictionary, issues: Array[String]) -> void:
	var stats: Variant = entry.get("stats", {})
	if not (stats is Dictionary):
		issues.append("%s: stats must be a Dictionary" % pet_id)
		return
	var stats_data: Dictionary = stats as Dictionary
	for key in REQUIRED_STAT_KEYS:
		if not stats_data.has(key):
			issues.append("%s: missing stats.%s" % [pet_id, str(key)])
	if float(stats_data.get("patrol_speed_default", 0.0)) <= 0.0:
		issues.append("%s: stats.patrol_speed_default must be > 0" % pet_id)
	if float(stats_data.get("patrol_speed_min", 0.0)) <= 0.0:
		issues.append("%s: stats.patrol_speed_min must be > 0" % pet_id)
	if float(stats_data.get("patrol_speed_max", 0.0)) < float(stats_data.get("patrol_speed_min", 0.0)):
		issues.append("%s: stats.patrol_speed_max must be >= stats.patrol_speed_min" % pet_id)
	if float(stats_data.get("catch_width", 0.0)) <= 0.0 or float(stats_data.get("catch_height", 0.0)) <= 0.0:
		issues.append("%s: stats.catch_width/height must be > 0" % pet_id)
	var defense_rate := float(stats_data.get("defense_rate", 0.0))
	if defense_rate < 0.0 or defense_rate > 1.0:
		issues.append("%s: stats.defense_rate must be 0..1" % pet_id)


static func _validate_required_visuals(pet_id: String, entry: Dictionary, issues: Array[String], require_existing_files: bool) -> void:
	var visuals: Variant = entry.get("visuals", {})
	if not (visuals is Dictionary):
		issues.append("%s: visuals must be a Dictionary" % pet_id)
		return
	var visuals_data: Dictionary = visuals as Dictionary
	var front_model := str(entry.get(FRONT_PRESENTATION_MODEL_KEY, FRONT_PRESENTATION_DYNAMIC)).strip_edges()
	if front_model != FRONT_PRESENTATION_DYNAMIC and front_model != FRONT_PRESENTATION_STATIC:
		issues.append("%s: unknown %s '%s'" % [pet_id, FRONT_PRESENTATION_MODEL_KEY, front_model])
	var static_front := front_model == FRONT_PRESENTATION_STATIC
	for key in REQUIRED_VISUAL_KEYS:
		if static_front and DYNAMIC_FRONT_VISUAL_KEYS.has(key):
			continue
		var path := str(visuals_data.get(key, "")).strip_edges()
		if path == "":
			issues.append("%s: missing visuals.%s" % [pet_id, str(key)])
		elif require_existing_files and not _texture_resource_exists(path):
			issues.append("%s: missing visual file %s" % [pet_id, path])
	if static_front:
		# 정적 모델 fail-closed: 동적 그리드 소비자용 키를 정의하면 위장이므로 실패.
		for key in STATIC_FRONT_FORBIDDEN_VISUAL_KEYS:
			if str(visuals_data.get(key, "")).strip_edges() != "":
				issues.append("%s: static front model must not define visuals.%s (하드코딩 그리드 소비자 오슬라이스 위장 금지)" % [pet_id, str(key)])
	_validate_mount_presentation(pet_id, entry, visuals_data, issues, require_existing_files)


# S3-a §A-1: 탑다운 탑승 렌더 모델의 조건부 필수 검증. 기준은 안장 게이트 맵이
# 아니라 이 명시 필드다(게이트 자격 축과 렌더 구도 축의 분리 — 맵 기준이면 맵에
# 이미 있는 온이마루가 즉시 RED). 미선언 = 검증 无, "topdown" = 베이스 키 + 레이아웃
# 6값 필수, 그 외 문자열 = 거부(front_presentation_model 선례).
static func _validate_mount_presentation(pet_id: String, entry: Dictionary, visuals_data: Dictionary, issues: Array[String], require_existing_files: bool) -> void:
	var raw_model: Variant = entry.get(MOUNT_PRESENTATION_MODEL_KEY, null)
	if raw_model == null:
		return
	var model := str(raw_model).strip_edges()
	if model != MOUNT_PRESENTATION_TOPDOWN:
		issues.append("%s: unknown %s '%s'" % [pet_id, MOUNT_PRESENTATION_MODEL_KEY, model])
		return
	var base_path := str(visuals_data.get(MOUNT_BASE_VISUAL_KEY, "")).strip_edges()
	if base_path == "":
		issues.append("%s: mount model 'topdown' requires visuals.%s" % [pet_id, MOUNT_BASE_VISUAL_KEY])
	elif require_existing_files and not _texture_resource_exists(base_path):
		issues.append("%s: missing visual file %s" % [pet_id, base_path])
	var layout: Variant = entry.get("visual_layout", {})
	var layout_data: Dictionary = layout as Dictionary if layout is Dictionary else {}
	for layout_key in MOUNT_TOPDOWN_REQUIRED_LAYOUT_KEYS:
		if not layout_data.has(layout_key):
			issues.append("%s: mount model 'topdown' requires visual_layout.%s (누락 시 5×5/25 오슬라이스·소켓 미정렬)" % [pet_id, str(layout_key)])
	# 존재만으론 부족하다 — cols=0, 음수 frame_count, 문자열 draw_size 도 존재
	# 검사는 통과한다. 값 정합까지 본다(visual_layout 은 float 전용 계약).
	var cols := _mount_layout_number(layout_data, "companion_mount_base_cols", pet_id, issues)
	var rows := _mount_layout_number(layout_data, "companion_mount_base_rows", pet_id, issues)
	var frame_count := _mount_layout_number(layout_data, "companion_mount_base_frame_count", pet_id, issues)
	if not is_nan(cols) and (cols < 1.0 or absf(cols - roundf(cols)) > 0.001):
		issues.append("%s: visual_layout.companion_mount_base_cols must be a positive integer (got %s)" % [pet_id, str(cols)])
	if not is_nan(rows) and (rows < 1.0 or absf(rows - roundf(rows)) > 0.001):
		issues.append("%s: visual_layout.companion_mount_base_rows must be a positive integer (got %s)" % [pet_id, str(rows)])
	if not is_nan(frame_count):
		if frame_count < 1.0 or absf(frame_count - roundf(frame_count)) > 0.001:
			issues.append("%s: visual_layout.companion_mount_base_frame_count must be a positive integer (got %s)" % [pet_id, str(frame_count)])
		elif not is_nan(cols) and not is_nan(rows) and cols >= 1.0 and rows >= 1.0 and frame_count > cols * rows:
			issues.append("%s: companion_mount_base_frame_count %s exceeds grid capacity %sx%s" % [pet_id, str(frame_count), str(cols), str(rows)])
	var draw_size := _mount_layout_number(layout_data, "companion_mount_base_draw_size", pet_id, issues)
	if not is_nan(draw_size) and draw_size <= 0.0:
		issues.append("%s: visual_layout.companion_mount_base_draw_size must be > 0 (got %s)" % [pet_id, str(draw_size)])
	for saddle_key in ["companion_mount_base_saddle_x", "companion_mount_base_saddle_y"]:
		# 비유한 거부는 _mount_layout_number 가 공통 수행한다(중복 진단 없음).
		_mount_layout_number(layout_data, str(saddle_key), pet_id, issues)


# 레이아웃 값이 숫자 타입인지 검사하고 float 로 돌려준다. 숫자가 아니면 이슈를
# 남기고 NaN(후속 범위 검사 스킵 마커) 반환. 키 부재도 NaN — 부재 이슈는 필수
# 키 루프가 이미 남겼으므로 여기서 중복 보고하지 않는다.
static func _mount_layout_number(layout_data: Dictionary, key: String, pet_id: String, issues: Array[String]) -> float:
	if not layout_data.has(key):
		return NAN
	var value: Variant = layout_data.get(key)
	if not (value is float or value is int):
		issues.append("%s: visual_layout.%s must be a number (visual_layout is float-only; got %s)" % [pet_id, key, type_string(typeof(value))])
		return NAN
	var as_float := float(value)
	if not is_finite(as_float):
		# NaN 만 거부하면 INF 가 샌다: 정수 판정식은 INF-INF=NaN 이라 실패 조건이
		# false 가 되고, draw_size 는 <= 0 이 false 다. 비유한 값은 공통 거부한다.
		issues.append("%s: visual_layout.%s must be finite (got %s)" % [pet_id, key, str(as_float)])
		return NAN
	return as_float


static func _validate_active_skill(pet_id: String, entry: Dictionary, issues: Array[String], require_existing_files: bool) -> void:
	var skill: Variant = entry.get("active_skill", {})
	var configured_pool := _get_configured_active_skill_pool_from_entry(entry)
	if configured_pool.is_empty():
		if not (skill is Dictionary):
			issues.append("%s: active_skill must be a Dictionary" % pet_id)
			return
		_validate_active_skill_data(pet_id, "active_skill", skill as Dictionary, issues, require_existing_files)
		return
	for i in range(configured_pool.size()):
		_validate_active_skill_data(pet_id, "active_skill_pool[%d]" % i, configured_pool[i], issues, require_existing_files)


static func _validate_active_skill_data(pet_id: String, label: String, skill_data: Dictionary, issues: Array[String], require_existing_files: bool) -> void:
	var activation_model := str(skill_data.get(ACTIVATION_MODEL_KEY, ACTIVATION_MODEL_LAUNCH)).strip_edges()
	if activation_model != ACTIVATION_MODEL_LAUNCH and activation_model != ACTIVATION_MODEL_INTERACTION_PERMIT:
		issues.append("%s: %s has unknown activation_model '%s'" % [pet_id, label, activation_model])
	var is_permit := activation_model == ACTIVATION_MODEL_INTERACTION_PERMIT
	for key in REQUIRED_ACTIVE_SKILL_KEYS:
		if is_permit and (str(key) == "cooldown" or str(key) == "card_texture_path"):
			continue
		if str(skill_data.get(key, "")).strip_edges() == "":
			issues.append("%s: missing %s.%s" % [pet_id, label, str(key)])
	if is_permit:
		# permit은 쿨다운 개념이 없다 — 값이 있으면 레일/툴팁이 거짓 쿨타임을
		# 그리게 되므로 검증 실패로 막는다 (slice_plan §2-3).
		if float(skill_data.get("cooldown", 0.0)) > 0.0:
			issues.append("%s: %s is an interaction_permit and must not declare cooldown > 0" % [pet_id, label])
	elif float(skill_data.get("cooldown", 0.0)) <= 0.0:
		issues.append("%s: %s.cooldown must be > 0" % [pet_id, label])
	if skill_data.has("windup_seconds") and float(skill_data.get("windup_seconds", 0.0)) < 0.0:
		issues.append("%s: %s.windup_seconds must be >= 0" % [pet_id, label])
	var card_path := str(skill_data.get("card_texture_path", "")).strip_edges()
	if card_path != "" and require_existing_files and not _texture_resource_exists(card_path):
		issues.append("%s: missing skill-card file %s" % [pet_id, card_path])
	var icon_path := str(skill_data.get("icon_texture_path", "")).strip_edges()
	if icon_path != "" and require_existing_files and not _texture_resource_exists(icon_path):
		issues.append("%s: missing active skill icon file %s" % [pet_id, icon_path])


static func _validate_passive_icons(pet_id: String, entry: Dictionary, issues: Array[String], require_existing_files: bool) -> void:
	var passive_icons: Variant = entry.get("passive_icons", {})
	if passive_icons == null:
		return
	if not (passive_icons is Dictionary):
		issues.append("%s: passive_icons must be a Dictionary" % pet_id)
		return
	for raw_key in (passive_icons as Dictionary).keys():
		var icon_key := str(raw_key).strip_edges()
		var path := str((passive_icons as Dictionary).get(raw_key, "")).strip_edges()
		if icon_key == "":
			issues.append("%s: passive_icons has an empty key" % pet_id)
		if path == "":
			issues.append("%s: missing passive icon path for %s" % [pet_id, icon_key])
		elif require_existing_files and not _texture_resource_exists(path):
			issues.append("%s: missing passive icon file %s" % [pet_id, path])


static func _validate_passive_skills(pet_id: String, entry: Dictionary, issues: Array[String], require_existing_files: bool) -> void:
	var passive_pool := _get_passive_skill_pool_from_entry(entry)
	if passive_pool.is_empty():
		return
	_validate_passive_skill_pool("%s.passive_skill_pool" % pet_id, passive_pool, issues, require_existing_files)


static func _validate_passive_skill_pool(label: String, passive_pool: Array[Dictionary], issues: Array[String], require_existing_files: bool) -> void:
	var seen_ids := {}
	for i in range(passive_pool.size()):
		var passive := passive_pool[i]
		var passive_id := _normalize_skill_id(str(passive.get("id", "")))
		for key in REQUIRED_PASSIVE_SKILL_KEYS:
			if str(passive.get(key, "")).strip_edges() == "":
				issues.append("%s: missing [%d].%s" % [label, i, str(key)])
		if passive_id != "":
			if bool(seen_ids.get(passive_id, false)):
				issues.append("%s: duplicate passive skill id %s" % [label, passive_id])
			seen_ids[passive_id] = true
		var icon_path := str(passive.get("icon_texture_path", "")).strip_edges()
		if icon_path != "" and require_existing_files and not _texture_resource_exists(icon_path):
			issues.append("%s: missing passive skill icon file %s" % [label, icon_path])
		if passive.has("gauge_gain_bonus_pct") and float(passive.get("gauge_gain_bonus_pct", 0.0)) < 0.0:
			issues.append("%s[%d].gauge_gain_bonus_pct must be >= 0" % [label, i])
		if passive.has("player_speed_bonus_pct") and float(passive.get("player_speed_bonus_pct", 0.0)) < 0.0:
			issues.append("%s[%d].player_speed_bonus_pct must be >= 0" % [label, i])


static func _texture_resource_exists(path: String) -> bool:
	return ProjectResourceLoader.texture_resource_exists(path)


static func get_hatch_candidates(context: Dictionary, owned_pet_ids: Array) -> Array[String]:
	return get_hatch_candidates_from_entries(PETS, context, owned_pet_ids)


static func get_hatch_candidates_from_entries(entries: Dictionary, context: Dictionary, owned_pet_ids: Array) -> Array[String]:
	var owned_lookup := {}
	for raw_id in owned_pet_ids:
		var owned_id := _normalize_pet_id(str(raw_id))
		if owned_id != "":
			owned_lookup[owned_id] = true
	var result: Array[String] = []
	for raw_pet_id in entries.keys():
		var pet_id := _normalize_pet_id(str(raw_pet_id))
		var entry: Variant = entries.get(raw_pet_id, {})
		if (
			pet_id != ""
			and entry is Dictionary
			and _is_entry_enabled(entry as Dictionary)
			and not bool(owned_lookup.get(pet_id, false))
			and _matches_unlock(entry as Dictionary, context)
		):
			result.append(pet_id)
	return result


static func pick_hatch_pet_id(context: Dictionary, owned_pet_ids: Array, rng: RandomNumberGenerator = null) -> String:
	return pick_hatch_pet_id_from_entries(PETS, context, owned_pet_ids, rng)


static func pick_hatch_pet_id_from_entries(entries: Dictionary, context: Dictionary, owned_pet_ids: Array, rng: RandomNumberGenerator = null) -> String:
	var candidates := get_hatch_candidates_from_entries(entries, context, owned_pet_ids)
	if candidates.is_empty():
		return ""
	var total_weight := 0.0
	for pet_id in candidates:
		total_weight += _get_entry_weight(entries, pet_id)
	if total_weight <= 0.0:
		return candidates[0]
	var roll := (rng.randf() if rng != null else randf()) * total_weight
	for pet_id in candidates:
		roll -= _get_entry_weight(entries, pet_id)
		if roll <= 0.0:
			return pet_id
	return candidates[candidates.size() - 1]


static func _get_entry_weight(entries: Dictionary, pet_id: String) -> float:
	var normalized := _normalize_pet_id(pet_id)
	var entry: Variant = _get_entry_from_entries(entries, normalized)
	if entry is Dictionary:
		return maxf(0.0, float((entry as Dictionary).get("hatch_weight", 1.0)))
	return 0.0


static func _get_active_skill_id_index() -> Dictionary:
	if not _active_skill_id_index_ready:
		_active_skill_id_index = _build_active_skill_id_index()
		_active_skill_id_index_ready = true
	return _active_skill_id_index


static func _build_active_skill_id_index() -> Dictionary:
	var index: Dictionary = {}
	for raw_pet_id in PETS.keys():
		var entry: Variant = PETS.get(raw_pet_id, {})
		if not (entry is Dictionary):
			continue
		var pet_entry := entry as Dictionary
		var active_pool: Variant = pet_entry.get("active_skill_pool", pet_entry.get("active_skills", []))
		var has_configured_pool := _append_active_skill_index_entries(active_pool, index)
		if not has_configured_pool:
			_append_active_skill_index_entries(pet_entry.get("active_skill", {}), index)
	return index


static func _append_active_skill_index_entries(value: Variant, index: Dictionary) -> bool:
	var saw_skill := false
	if value is Array:
		for raw_skill in (value as Array):
			if raw_skill is Dictionary:
				saw_skill = true
				_append_active_skill_index_entry(raw_skill as Dictionary, index)
	elif value is Dictionary:
		saw_skill = true
		_append_active_skill_index_entry(value as Dictionary, index)
	return saw_skill


static func _append_active_skill_index_entry(skill: Dictionary, index: Dictionary) -> void:
	var normalized := _normalize_skill_id(str(skill.get("id", "")))
	if normalized == "" or index.has(normalized):
		return
	index[normalized] = skill


static func _get_entry_from_entries(entries: Dictionary, pet_id: String) -> Variant:
	var normalized := _normalize_pet_id(pet_id)
	var entry: Variant = entries.get(normalized, null)
	if entry is Dictionary:
		return entry
	for raw_pet_id in entries.keys():
		if _normalize_pet_id(str(raw_pet_id)) == normalized:
			return entries.get(raw_pet_id, null)
	return null


static func _is_entry_enabled(entry: Dictionary) -> bool:
	return bool(entry.get("enabled", true))


static func _is_entry_debug_enabled(entry: Dictionary) -> bool:
	return bool(entry.get("debug_enabled", false))


static func _get_active_skill_pool_from_entry(entry: Dictionary, include_primary_fallback: bool) -> Array[Dictionary]:
	var pool := _get_configured_active_skill_pool_from_entry(entry)
	if not pool.is_empty() or not include_primary_fallback:
		return pool
	var skill: Variant = entry.get("active_skill", {})
	return _normalize_skill_pool(skill)


static func _get_configured_active_skill_pool_from_entry(entry: Dictionary) -> Array[Dictionary]:
	var active_pool: Variant = entry.get("active_skill_pool", entry.get("active_skills", []))
	return _normalize_skill_pool(active_pool)


static func _get_passive_skill_pool_from_entry(entry: Dictionary) -> Array[Dictionary]:
	return _normalize_skill_pool(entry.get("passive_skill_pool", entry.get("passive_skills", [])))


static func _apply_active_skill_level(skill_data: Dictionary, level: int) -> Dictionary:
	var result := _apply_skill_level_values(skill_data, level)
	var normalized_level := normalize_effective_skill_level(level)
	var base_cooldown := float(result.get("cooldown", 0.0))
	var level_cooldown_reduction_pct := _get_array_level_value(ACTIVE_COOLDOWN_REDUCTION_PCT_BY_LEVEL, normalized_level, 0.0)
	var has_explicit_cooldown_by_level := skill_data.has("cooldown_by_level")
	result["active_skill_level_cooldown_reduction_pct"] = 0.0 if has_explicit_cooldown_by_level else level_cooldown_reduction_pct
	result["cooldown_by_level_authoritative"] = has_explicit_cooldown_by_level
	if base_cooldown > 0.0 and level_cooldown_reduction_pct > 0.0 and not has_explicit_cooldown_by_level:
		result["base_cooldown"] = base_cooldown
		result["cooldown"] = base_cooldown * maxf(0.10, 1.0 - level_cooldown_reduction_pct / 100.0)
	var base_windup := float(result.get("windup_seconds", 0.0))
	var level_windup_reduction_pct := _get_array_level_value(ACTIVE_WINDUP_REDUCTION_PCT_BY_LEVEL, normalized_level, 0.0)
	var has_explicit_windup_by_level := skill_data.has("windup_seconds_by_level")
	result["active_skill_level_windup_reduction_pct"] = 0.0 if has_explicit_windup_by_level else level_windup_reduction_pct
	result["windup_seconds_by_level_authoritative"] = has_explicit_windup_by_level
	if base_windup > 0.0 and level_windup_reduction_pct > 0.0 and not has_explicit_windup_by_level:
		result["base_windup_seconds"] = base_windup
		result["windup_seconds"] = base_windup * maxf(0.10, 1.0 - level_windup_reduction_pct / 100.0)
	return result


static func _apply_skill_level_values(skill_data: Dictionary, level: int) -> Dictionary:
	var result := skill_data.duplicate(true)
	var normalized_level := normalize_effective_skill_level(level)
	result["level"] = normalized_level
	result["max_level"] = SKILL_LEVEL_MAX
	result["level_label"] = LanguageSettings.format_guardian_skill_level(normalized_level)
	for raw_key in skill_data.keys():
		var key_text := str(raw_key)
		if not key_text.ends_with("_by_level"):
			continue
		var base_key := key_text.substr(0, key_text.length() - String("_by_level").length())
		result[base_key] = get_skill_level_value(skill_data, base_key, normalized_level, float(result.get(base_key, 0.0)))
	return result


static func _get_array_level_value(values: Array, level: int, fallback: float = 0.0) -> float:
	return float(resolve_level_array_value(values, level, fallback))


static func _normalize_passive_skill_id_alias(passive_id: String) -> String:
	var normalized := _normalize_skill_id(passive_id)
	if normalized == "":
		return ""
	return str(LEGACY_PASSIVE_ID_ALIASES.get(normalized, normalized))


static func _normalize_skill_pool(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if value is Array:
		for raw_skill in (value as Array):
			if raw_skill is Dictionary:
				result.append((raw_skill as Dictionary).duplicate(true))
	elif value is Dictionary:
		result.append((value as Dictionary).duplicate(true))
	return result


static func _pick_skill_from_pool(pool: Array[Dictionary], rng: RandomNumberGenerator = null) -> Dictionary:
	if pool.is_empty():
		return {}
	if pool.size() == 1:
		return pool[0].duplicate(true)
	var index := 0
	if rng != null:
		index = rng.randi_range(0, pool.size() - 1)
	else:
		index = randi_range(0, pool.size() - 1)
	return pool[index].duplicate(true)


static func _matches_unlock(entry: Dictionary, context: Dictionary) -> bool:
	var unlock: Variant = entry.get("unlock", {})
	if not (unlock is Dictionary):
		return true
	var unlock_data: Dictionary = unlock as Dictionary
	var required_league := str(unlock_data.get("league_mode", "")).strip_edges().to_lower()
	var context_league := _normalize_league_mode(str(context.get("league_mode", "")))
	if required_league != "" and context_league != required_league:
		# 리미트는 별도 해금 트랙이 없는 champion 동치 티어 (세이브 스키마 무변 정책).
		if not (required_league == "champion" and context_league == "limit"):
			return false
	var required_character := str(unlock_data.get("character_type", "")).strip_edges().to_lower()
	if required_character != "" and _normalize_character_type(str(context.get("character_type", ""))) != required_character:
		return false
	var required_characters: Variant = unlock_data.get("character_types", [])
	if required_characters is Array and not (required_characters as Array).is_empty():
		var normalized_context_character := _normalize_character_type(str(context.get("character_type", "")))
		var character_allowed := false
		for candidate in required_characters as Array:
			if _normalize_character_type(str(candidate)) == normalized_context_character:
				character_allowed = true
				break
		if not character_allowed:
			return false
	return true


static func _normalize_pet_id(value: String) -> String:
	return value.strip_edges().to_lower()


static func _normalize_skill_id(value: String) -> String:
	return value.strip_edges().to_lower()


static func _normalize_league_mode(value: String) -> String:
	var normalized := value.strip_edges().to_lower().replace(" ", "").replace("-", "").replace("_", "")
	if normalized in ["junior", "juniorleague", "주니어", "주니어리그"]:
		return "junior"
	if normalized in ["limit", "limitleague", "리미트", "리미트리그"]:
		return "limit"
	return normalized


static func _normalize_character_type(value: String) -> String:
	var normalized := value.strip_edges().to_lower()
	if normalized in ["mika", "미카", "한미량", "smasher", "스매셔"]:
		return "smasher"
	return normalized
