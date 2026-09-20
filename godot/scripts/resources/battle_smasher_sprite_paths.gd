extends RefCounted

const PLAYER_SPRITE_PATH := "res://assets/sprites/smasher_walk_strip.png"
# Painted realign (2026-09-19, art_direction 9/17): every core sheet comes from
# the one AutoSprite character "HanMiryang Rear Cloud Stand v5" so idle / walk /
# dash / attack read as one soft hand-painted family. Body 104px, baseline y=129.
# Walk is a sustained lean glide loop, native left/right (never mirrored);
# frames advance per travelled px (GRT-012), so the loop is a bob, not a step.
const PLAYER_WALK_LEFT_SPRITE_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_walk_left_lean_p2p_v2_4x2_160.png"
const PLAYER_WALK_RIGHT_SPRITE_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_walk_right_lean_p2p_v2_4x2_160.png"
# 활주 = 구름 서핑 돌진(2026-09-20 사용자 선택 2번): 좌=방패 앞세움, 우=법구 앞세움(방패 왼팔 계약 유지), 미러 아님.
const PLAYER_DASH_LEFT_SPRITE_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_dash_surf_left_p2p_v1_4x2_160.png"
const PLAYER_DASH_RIGHT_SPRITE_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_dash_surf_right_p2p_v1_4x2_160.png"
# 활주 후딜 복귀 시트(2026-09-20 사용자: "대시 후 복귀 동작을 하나 제작"): 서핑 홀드 포즈 → 정면 서기 앵커 p2p 8f.
# 후딜(dash_recovering) 동안 0→7 순재생. 좌/우 각각 저작, 미러 아님.
const PLAYER_DASH_RECOVER_LEFT_SPRITE_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_dash_recover_left_p2p_v1_4x2_160.png"
const PLAYER_DASH_RECOVER_RIGHT_SPRITE_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_dash_recover_right_p2p_v1_4x2_160.png"
const SMASHER_IDLE_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_idle_autosprite_v1_4x2_160_clean.png"
const PLAYER_IDLE_SPRITE_PATH := SMASHER_IDLE_SHEET_PATH
const SMASHER_DEBUG_PADDLE_OVERLAY_SHEET_PATH := "res://assets/sprites/characters/smasher/customization_debug/smasher_debug_paddle_overlay_sheet.png"
const SMASHER_VICTORY_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_victory_dance_49f_7x7_160.png"
const SMASHER_WHEEL_BODY_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_pungun_cheonseonmu_spin_16f_4x4_160.png"
const SMASHER_DEFEAT_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_defeat_sad_sit_16f_4x4_160.png"
const PLAYER_HIT_SPRITE_PATH := "res://assets/sprites/smasher_hit_pose.png"
const PLAYER_HIT_LEFT_STRIP_PATH := "res://assets/sprites/smasher_hit_left_strip.png"
const PLAYER_HIT_RIGHT_STRIP_PATH := "res://assets/sprites/smasher_hit_right_strip.png"

# Smasher directional attack sheets: 4x4 grids, 16 frames, cell 160x160.
# Painted pose-to-pose pair: contact left of center is the left-hand shield
# thrust (peak f6..f8, held to f12); center / right contacts are the overhead
# beopgu chop (lowest point f7, held f8..f9). Independently authored, no flip.
const SMASHER_ATTACK_LEFT_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_attack_left_shield_bash_p2p_v1_4x4_160.png"
const SMASHER_ATTACK_RIGHT_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_attack_right_beopgu_smash_p2p_v1_4x4_160.png"

# Legacy fallback: 4x2 grid, 8 frames, cell 344x384.
const SMASHER_ATTACK_SHEET_PATH := "res://assets/sprites/smasher/smasher_attack_sheet.png"
