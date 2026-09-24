extends RefCounted

const COMMANDO_PLAYER_IDLE_SHEET_PATH := "res://assets/sprites/characters/commando/commando_subculture_idle_sheet.png"
const COMMANDO_PLAYER_WALK_LEFT_SHEET_PATH := "res://assets/sprites/characters/commando/commando_subculture_left_walk_sheet.png"
const COMMANDO_PLAYER_WALK_RIGHT_SHEET_PATH := "res://assets/sprites/characters/commando/commando_subculture_right_walk_sheet.png"
const COMMANDO_PLAYER_WALK_BACK_SHEET_PATH := "res://assets/sprites/characters/commando/commando_subculture_back_walk_sheet.png"
const COMMANDO_PLAYER_BASE_GRIP_IDLE_BACK_SHEET_PATH := "res://assets/sprites/characters/commando/base_grip/commando_base_grip_idle_back_gemini_v1.png"
const COMMANDO_PLAYER_BASE_GRIP_WALK_LEFT_SHEET_PATH := "res://assets/sprites/characters/commando/base_grip/commando_base_grip_walk_left_gemini_v1.png"
const COMMANDO_PLAYER_BASE_GRIP_WALK_RIGHT_SHEET_PATH := "res://assets/sprites/characters/commando/base_grip/commando_base_grip_walk_right_gemini_v1.png"

# 호란 회화 재정렬 + 트윈스틱 조준(2026-09-22, 사용자 결정: 세린·한미량과 같은 AutoSprite 치비
# 뒷모습 계열, 화기를 들면 항상 마우스를 따라 조준, 이동 중에도 조준 자세). 몸 시트는 전부
# 빈 그립(무기 없음)이고 무기는 오버레이 한 장을 그립 앵커에서 조준 각으로 돌려 얹는다
# (commando_aim_anchor_table). 조준 띠 left/center/right × 대기/걷기(좌/우) = 9시트.
const COMMANDO_PLAYER_AIM_IDLE_LEFT_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_aim_idle_left_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_AIM_IDLE_CENTER_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_aim_idle_center_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_AIM_IDLE_RIGHT_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_aim_idle_right_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_AIM_WALK_LEFT_LEFT_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_aim_walk_left_left_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_AIM_WALK_LEFT_CENTER_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_aim_walk_left_center_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_AIM_WALK_LEFT_RIGHT_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_aim_walk_left_right_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_AIM_WALK_RIGHT_LEFT_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_aim_walk_right_left_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_AIM_WALK_RIGHT_CENTER_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_aim_walk_right_center_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_AIM_WALK_RIGHT_RIGHT_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_aim_walk_right_right_p2p_v1_4x2_160.png"
# 활주 = 빈손 사냥꾼 스프린트 런지(진입 3 + 홀드 5), 후딜 복귀 = 런지 → 조준 자세.
const COMMANDO_PLAYER_DASH_LEFT_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_dash_sprint_left_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_DASH_RIGHT_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_dash_sprint_right_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_DASH_RECOVER_LEFT_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_dash_recover_left_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_DASH_RECOVER_RIGHT_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_dash_recover_right_p2p_v1_4x2_160.png"
# 공 타격 = 빈손 곤봉 스윙(조준 자세 → 우측 하단 강타 → 복귀), 임팩트 프레임 2. 좌측 타격은 미러.
const COMMANDO_PLAYER_CLUB_STRIKE_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_attack_club_strike_p2p_v1_4x2_160.png"
# 수련장 사격(사용자 2026-09-24): 오른쪽을 향해 양손으로 단총통을 겨눈 옆모습(AutoSprite p2p, 같은 치비 계열 배율).
# 0번 칸 = 조준(수련장 대기), 1번 칸 = 발사, 2~5번 칸 = 반동으로 총구가 들렸다 내려옴, 6~15번 칸 = 다시 겨눔.
# 4x4 16프레임, 160 칸. 총구 입 = 칸 (124, 90) (tower_training_strike_presentation_state.COMMANDO_MUZZLE_CELL_POINT).
const COMMANDO_PLAYER_TRAINING_AIM_FIRE_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_side_training_aim_fire_right_p2p_v1_4x4_160.png"
# 임시 무기 오버레이: AutoSprite 조준 포즈에서 잘라낸 단총통(위를 향함, 코덱스 리디자인 전까지).
const COMMANDO_WEAPON_AIM_HAND_CANNON_PATH := "res://assets/sprites/characters/commando/painted/commando_weapon_aim_hand_cannon_v1.png"
const COMMANDO_WEAPON_AIM_DAN_CHONGTONG_PATH := "res://assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_dan_chongtong_v1.png"
const COMMANDO_WEAPON_AIM_SAMAN_SOKCHONG_PATH := "res://assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_saman_sokchong_v1.png"
const COMMANDO_WEAPON_AIM_YEONJU_CHONGTONG_PATH := "res://assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_yeonju_chongtong_v1.png"
const COMMANDO_WEAPON_AIM_TUMANG_CHONGTONG_PATH := "res://assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_tumang_chongtong_v1.png"
const COMMANDO_WEAPON_AIM_SINGI_HWAJEON_PATH := "res://assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_singi_hwajeon_v1.png"
const COMMANDO_WEAPON_AIM_BYEOKRYEOK_WANGU_PATH := "res://assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_byeokryeok_wangu_v1.png"
const COMMANDO_WEAPON_AIM_JILLYEO_POTONG_PATH := "res://assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_jillyeo_potong_v1.png"
const COMMANDO_WEAPON_AIM_HWAJO_ROE_PATH := "res://assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_hwajo_roe_v1.png"

# 트윈스틱 조준 무기 오버레이 등록부: 텍스처 키 -> 경로. 로더(battle_resources)가 이 사전을
# 그대로 돌며 스펙을 만들고, `commando_aim_anchor_table.WEAPON_OVERLAYS` 의 `texture_key` 가
# 여기 키를 가리킨다. 환격전 화기 리디자인(코덱스 imagegen)이 들어오면 **이 사전에 한 줄씩만
# 추가**하면 로더·프리웜은 손대지 않아도 된다. 없는 파일을 등재하면 부트 로드가 매번 실패하니
# (GRT-004) 아트가 실제로 들어온 뒤에 등재한다. 씰: commando_twin_stick_aim_smoke.
const COMMANDO_WEAPON_AIM_OVERLAY_PATHS := {
	"commando_weapon_aim_hand_cannon": COMMANDO_WEAPON_AIM_HAND_CANNON_PATH,
	"commando_weapon_aim_dan_chongtong": COMMANDO_WEAPON_AIM_DAN_CHONGTONG_PATH,
	"commando_weapon_aim_saman_sokchong": COMMANDO_WEAPON_AIM_SAMAN_SOKCHONG_PATH,
	"commando_weapon_aim_yeonju_chongtong": COMMANDO_WEAPON_AIM_YEONJU_CHONGTONG_PATH,
	"commando_weapon_aim_tumang_chongtong": COMMANDO_WEAPON_AIM_TUMANG_CHONGTONG_PATH,
	"commando_weapon_aim_singi_hwajeon": COMMANDO_WEAPON_AIM_SINGI_HWAJEON_PATH,
	"commando_weapon_aim_byeokryeok_wangu": COMMANDO_WEAPON_AIM_BYEOKRYEOK_WANGU_PATH,
	"commando_weapon_aim_jillyeo_potong": COMMANDO_WEAPON_AIM_JILLYEO_POTONG_PATH,
	"commando_weapon_aim_hwajo_roe": COMMANDO_WEAPON_AIM_HWAJO_ROE_PATH,
}

# Commando weapon-action sheets are 4x2 grids. They appear only during the
# matching firing / placement / control trigger windows.
const COMMANDO_PLAYER_PISTOL_FIRE_SHEET_PATH := "res://assets/sprites/characters/commando/commando_subculture_pistol_fire_sheet.png"
const COMMANDO_PLAYER_AK47_FIRE_SHEET_PATH := "res://assets/sprites/characters/commando/commando_subculture_ak47_fire_sheet.png"
const COMMANDO_PLAYER_BAZOOKA_FIRE_SHEET_PATH := "res://assets/sprites/characters/commando/commando_subculture_bazooka_fire_sheet.png"
const COMMANDO_PLAYER_NET_GUN_FIRE_SHEET_PATH := "res://assets/sprites/characters/commando/commando_subculture_net_gun_fire_sheet.png"
const COMMANDO_PLAYER_BOWLING_TRAP_PLACE_SHEET_PATH := "res://assets/sprites/characters/commando/commando_subculture_bowling_trap_place_sheet.png"
const COMMANDO_PLAYER_SUICIDE_DRONE_CONTROL_SHEET_PATH := "res://assets/sprites/characters/commando/commando_subculture_suicide_drone_control_sheet.png"
const COMMANDO_PLAYER_ATTACK_SHEET_PATH := "res://assets/sprites/characters/commando/commando_subculture_attack_sheet.png"
# 회화 재정렬 2차(2026-09-23): 옛 무전·승리·패배 시트는 은퇴한 옛 캐릭터(흰 트윈테일·베레모)를 그렸다.
# 무전 호출 = 뿔피리(보급·재장약·신기화전 호출 공용, 110ms 8프레임 반복), 승리 = 정면 환호, 패배 = 뒷모습 무릎.
const COMMANDO_PLAYER_RADIO_CALL_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_horn_call_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_VICTORY_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_front_victory_p2p_v1_4x2_160.png"
const COMMANDO_PLAYER_DEFEAT_SHEET_PATH := "res://assets/sprites/characters/commando/painted/horan_rear_defeat_p2p_v1_4x2_160.png"

const COMMANDO_WEAPON_OVERLAY_AK47_PATH := "res://assets/sprites/characters/commando/weapons/commando_weapon_overlay_ak47.png"
const COMMANDO_WEAPON_OVERLAY_BAZOOKA_PATH := "res://assets/sprites/characters/commando/weapons/commando_weapon_overlay_bazooka.png"
const COMMANDO_WEAPON_OVERLAY_NET_GUN_PATH := "res://assets/sprites/characters/commando/weapons/commando_weapon_overlay_net_gun.png"
const COMMANDO_WEAPON_OVERLAY_BOWLING_TRAP_PATH := "res://assets/sprites/characters/commando/weapons/commando_weapon_overlay_bowling_trap.png"
const COMMANDO_WEAPON_OVERLAY_SUICIDE_DRONE_PATH := "res://assets/sprites/characters/commando/weapons/commando_weapon_overlay_suicide_drone.png"

const COMMANDO_WEAPON_B2_PISTOL_PATH := "res://assets/sprites/characters/commando/weapons_b2/commando_weapon_b2_pistol.png"
const COMMANDO_WEAPON_B2_AK47_PATH := "res://assets/sprites/characters/commando/weapons_b2/commando_weapon_b2_ak47.png"
const COMMANDO_WEAPON_B2_BAZOOKA_PATH := "res://assets/sprites/characters/commando/weapons_b2/commando_weapon_b2_bazooka.png"
const COMMANDO_WEAPON_B2_NET_GUN_PATH := "res://assets/sprites/characters/commando/weapons_b2/commando_weapon_b2_net_gun.png"
const COMMANDO_WEAPON_B2_BOWLING_TRAP_PATH := "res://assets/sprites/characters/commando/weapons_b2/commando_weapon_b2_bowling_trap.png"
const COMMANDO_WEAPON_B2_SUICIDE_DRONE_PATH := "res://assets/sprites/characters/commando/weapons_b2/commando_weapon_b2_suicide_drone.png"

const COMMANDO_WEAPON_B2V2_PISTOL_PATH := "res://assets/sprites/characters/commando/weapons_b2_perspective/commando_weapon_b2v2_pistol.png"
const COMMANDO_WEAPON_B2V2_AK47_PATH := "res://assets/sprites/characters/commando/weapons_b2_perspective/commando_weapon_b2v2_ak47.png"
const COMMANDO_WEAPON_B2V2_BAZOOKA_PATH := "res://assets/sprites/characters/commando/weapons_b2_perspective/commando_weapon_b2v2_bazooka.png"
const COMMANDO_WEAPON_B2V2_NET_GUN_PATH := "res://assets/sprites/characters/commando/weapons_b2_perspective/commando_weapon_b2v2_net_gun.png"
const COMMANDO_WEAPON_B2V2_BOWLING_TRAP_PATH := "res://assets/sprites/characters/commando/weapons_b2_perspective/commando_weapon_b2v2_bowling_trap.png"
const COMMANDO_WEAPON_B2V2_SUICIDE_DRONE_PATH := "res://assets/sprites/characters/commando/weapons_b2_perspective/commando_weapon_b2v2_suicide_drone.png"
