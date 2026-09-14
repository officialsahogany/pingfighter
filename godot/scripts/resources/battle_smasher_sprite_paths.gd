extends RefCounted

const PLAYER_SPRITE_PATH := "res://assets/sprites/smasher_walk_strip.png"
# NR-ART-1 rev4 (8a41acf5e), approved 2026-09-14: native pixel idle/walk
# with the fuller cloud. Dash retains its existing sheet and timing.
const PLAYER_WALK_LEFT_SPRITE_PATH := "res://assets/sprites/smasher/hanmiryang_pixel_left_v2_4x2_160.png"
const PLAYER_WALK_RIGHT_SPRITE_PATH := "res://assets/sprites/smasher/hanmiryang_pixel_right_v2_4x2_160.png"
const PLAYER_DASH_LEFT_SPRITE_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_dash_left_autosprite_v1_mirror_4x2_160_clean.png"
const PLAYER_DASH_RIGHT_SPRITE_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_dash_right_autosprite_v1_4x2_160_clean.png"
const SMASHER_IDLE_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_pixel_idle_v2_4x2_160.png"
const PLAYER_IDLE_SPRITE_PATH := SMASHER_IDLE_SHEET_PATH
const SMASHER_DEBUG_PADDLE_OVERLAY_SHEET_PATH := "res://assets/sprites/characters/smasher/customization_debug/smasher_debug_paddle_overlay_sheet.png"
const SMASHER_VICTORY_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_victory_dance_49f_7x7_160.png"
const SMASHER_WHEEL_BODY_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_pungun_cheonseonmu_spin_16f_4x4_160.png"
const SMASHER_DEFEAT_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_defeat_sad_sit_16f_4x4_160.png"
const PLAYER_HIT_SPRITE_PATH := "res://assets/sprites/smasher_hit_pose.png"
const PLAYER_HIT_LEFT_STRIP_PATH := "res://assets/sprites/smasher_hit_left_strip.png"
const PLAYER_HIT_RIGHT_STRIP_PATH := "res://assets/sprites/smasher_hit_right_strip.png"

# Smasher directional attack sheets: 4x4 grids, 16 frames, cell 160x160.
# Native pixel shield/racket pair; only the approved cloud pixels changed.
const SMASHER_ATTACK_LEFT_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_pixel_attack_left_v3_4x4_160.png"
const SMASHER_ATTACK_RIGHT_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_pixel_attack_right_v4_4x4_160.png"

# Legacy fallback: 4x2 grid, 8 frames, cell 344x384.
const SMASHER_ATTACK_SHEET_PATH := "res://assets/sprites/smasher/smasher_attack_sheet.png"
