extends RefCounted

const VIPER_PLAYER_SPRITE_PATH := "res://assets/sprites/viper_walk_strip.png"
const VIPER_PLAYER_IDLE_SPRITE_PATH := "res://assets/sprites/viper_idle_strip.png"
# Painted realign (2026-09-19, art_direction 9/17): idle / run / side-kick /
# up-kick come from one AutoSprite character "Serin Chibi Rear Stand v1"
# (cmu8jwitu0006wlsfvbkaajk8), rear view, soft painted, matching Han Miryang.
# Body 100px, baseline y=152 (feet), linear sampling. Native left/right, no mirror.
const VIPER_PLAYER_IDLE_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_idle_p2p_v2_4x2_160.png"
const VIPER_PLAYER_WALK_LEFT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_run_left_p2p_v1_4x2_160.png"
# 활주(대시) = 축구식 슬라이딩 태클(사용자 2026-09-20). 4x2 8f: 0~3 진입, 4~7 슬라이드, 대시 끝까지 7 홀드.
const VIPER_PLAYER_DASH_LEFT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_dash_slide_left_p2p_v1_4x2_160.png"
const VIPER_PLAYER_DASH_RIGHT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_dash_slide_right_p2p_v1_4x2_160.png"
# 활주 후딜 복귀 시트(2026-09-20 사용자: "세린도 대시 후 복귀 동작"): 슬라이딩 태클 홀드 → 서기 앵커 p2p 8f, 후딜 동안 0→7 순재생.
const VIPER_PLAYER_DASH_RECOVER_LEFT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_dash_recover_left_p2p_v1_4x2_160.png"
const VIPER_PLAYER_DASH_RECOVER_RIGHT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_dash_recover_right_p2p_v1_4x2_160.png"
const VIPER_PLAYER_WALK_RIGHT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_run_right_p2p_v1_4x2_160.png"
const VIPER_PLAYER_ATTACK_LEFT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_attack_left_kick_p2p_v2_4x4_160.png"
const VIPER_PLAYER_ATTACK_RIGHT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_attack_right_kick_p2p_v2_4x4_160.png"
# 칼 휘두르기(월담야습 좌클릭 검기 / 검기파 참격). 기본 타격(발차기) 시트와 같은 4x2 8f 계약,
# player_hit_variant == "viper_slash" 일 때만 기본 타격 시트 대신 쓰인다.
const VIPER_PLAYER_SLASH_LEFT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_slash_left_p2p_v1_4x2_160.png"
const VIPER_PLAYER_SLASH_RIGHT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_slash_right_p2p_v1_4x2_160.png"
const VIPER_PLAYER_WALL_CLING_LEFT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_wall_cling_left_p2p_v1_4x2_160.png"
const VIPER_PLAYER_WALL_CLING_RIGHT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_wall_cling_right_p2p_v1_4x2_160.png"
const VIPER_PLAYER_WALL_FLIGHT_LEFT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_wall_flight_left_p2p_v1_4x2_160.png"
const VIPER_PLAYER_WALL_FLIGHT_RIGHT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_wall_flight_right_p2p_v1_4x2_160.png"
const VIPER_PLAYER_FLYING_KICK_LEFT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_flying_kick_left_p2p_v1_4x2_160.png"
const VIPER_PLAYER_FLYING_KICK_RIGHT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_flying_kick_right_p2p_v1_4x2_160.png"
const VIPER_PLAYER_TUMBLE_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_tumble_p2p_v3_4x2_160.png"
const VIPER_PLAYER_BLADE_FIRE_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_blade_fire_p2p_v2_4x2_160.png"
const VIPER_PLAYER_THROW_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_throw_p2p_v1_4x2_160.png"
const VIPER_PLAYER_HOVER_LEFT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_hover_left_p2p_v2_4x2_160.png"
const VIPER_PLAYER_HOVER_RIGHT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_hover_right_p2p_v1_4x2_160.png"
const VIPER_PLAYER_UP_KICK_LEFT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_up_kick_left_p2p_v1_4x2_160.png"
const VIPER_PLAYER_UP_KICK_RIGHT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_up_kick_right_p2p_v1_4x2_160.png"
const VIPER_PLAYER_STUN_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_stun_p2p_v1_4x2_160.png"
const VIPER_PLAYER_CONFUSION_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_confusion_p2p_v1_4x2_160.png"

# Venom Edge dash sheet: 640x320 PNG, 4x2 grid, 8 frames, cell 160x160.
# Back-view forward-launch with both arm-blades spread wide ("wings out").
# Body size varies per cell to read the depth-into-screen burst toward boss.
# Center-anchor (no foot baseline) since character is fully airborne.
const VIPER_PLAYER_VENOM_EDGE_DASH_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_venom_edge_dash_p2p_v1_4x2_160.png"

# Venom Edge strike sheet: 640x320 PNG, 4x2 grid, 8 frames, cell 160x160.
# Front-view sheet: viper has appeared behind the boss and is turned toward
# the camera/player to slash the boss's eyes from behind. Face, fierce eyes,
# and V-chevron on chest are visible. Cells 4-5 contain the bright cyan X-cut
# afterimage at peak slash. Foot-anchored since the strike is standing.
const VIPER_PLAYER_VENOM_EDGE_STRIKE_SHEET_PATH := "res://assets/sprites/characters/viper/serin_front_venom_edge_strike_p2p_v1_4x2_160.png"

const VIPER_VICTORY_SHEET_PATH := "res://assets/sprites/characters/viper/serin_front_victory_p2p_v1_64f_8x8_160.png"
const VIPER_DEFEAT_SHEET_PATH := "res://assets/sprites/characters/viper/serin_rear_defeat_p2p_v1_64f_8x8_160.png"
const VIPER_PLAYER_HIT_LEFT_STRIP_PATH := "res://assets/sprites/viper_hit_left_strip.png"
const VIPER_PLAYER_HIT_RIGHT_STRIP_PATH := "res://assets/sprites/viper_hit_right_strip.png"
