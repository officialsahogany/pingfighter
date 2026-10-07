extends RefCounted

# Stage 1 boss = Dalji, high-frame sheets in the run sheet's design (HF-D4,
# 2026-10-04; every motion starts from the run character's own standing frame). The
# run pair and the spinning-top sheet stay HF-D2 v2 (native frames). Grids (columns
# x rows, frames) are declared in stage1_dalji_highframe_renderer MOTION_GRIDS and
# the file names; 320 px cells, one feet point per cell.
# The run pair is a right run plus its per-cell mirror, never a runtime flip.
# The victory highlight replay slices the run keys through its Dalji branch.
const DALJI_BOSS_WALK_LEFT_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_walk_left_hf_v2_6x8.png"
const DALJI_BOSS_WALK_RIGHT_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_walk_right_hf_v2_6x8.png"
const DALJI_BOSS_IDLE_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_idle_hf_v4_4x7.png"
# Ball contact. It feeds boss_attack_sheet, so it stays non-square: a square
# atlas would switch the shared contact clock to 16 x 0.045 s.
const DALJI_BOSS_ATTACK_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_hit_hf_v4_4x6.png"
const DALJI_BOSS_DASH_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_dash_right_hf_v4_3x6.png"
const DALJI_BOSS_DASH_LEFT_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_dash_left_hf_v4_3x6.png"
const DALJI_BOSS_TURN_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_turn_hf_v4_3x4.png"
# Continue-screen silhouette: Stage 1 slices boss_victory_sheet as a 4x2 grid.
const DALJI_BOSS_VICTORY_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_victory_portal_hf_v4_4x2.png"
const DALJI_BOSS_VICTORY_REACTION_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_victory_hf_v4_4x6.png"
const DALJI_BOSS_VICTORY_LOOP_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_victory_loop_hf_v4_4x7.png"
const DALJI_BOSS_DEFEAT_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_defeat_hf_v4_3x4.png"
const DALJI_BOSS_DEFEAT_SLUMP_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_defeat_slump_hf_v4_3x5.png"
const DALJI_BOSS_DEFEAT_LOOP_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_defeat_loop_hf_v4_4x7.png"
const DALJI_BOSS_STUN_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_stun_hf_v4_4x7.png"
const DALJI_BOSS_WHIP_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_whip_hf_v4_3x4.png"
const DALJI_BOSS_PAENGI_TOP_WHIP_PATH := "res://assets/sprites/stage1/dalji/dalji_boss_paengi_hf_v2_4x8.png"

# Stage 1 boss variant = Gaksital, the painted chibi mask dancer in high-frame
# sheets (2026-10-07, docs/sprites/stage1_gaksital.md). Grids (columns x rows,
# frames) are declared in stage1_gaksital_highframe_renderer MOTION_GRIDS and the
# file names; 320 px cells, one feet point per cell. One frontal walk serves
# both directions; never a runtime flip.
const GAKSITAL_BOSS_WALK_PATH := "res://assets/sprites/stage1/gaksital/gaksital_walk_chibi_hf_v1_4x6.png"
const GAKSITAL_BOSS_WALK_LEFT_PATH := GAKSITAL_BOSS_WALK_PATH
const GAKSITAL_BOSS_WALK_RIGHT_PATH := GAKSITAL_BOSS_WALK_PATH
const GAKSITAL_BOSS_IDLE_PATH := "res://assets/sprites/stage1/gaksital/gaksital_idle_chibi_hf_v1_4x5.png"
# Ball contact. It feeds boss_attack_sheet, so it stays non-square: a square
# atlas would switch the shared contact clock to 16 x 0.045 s.
const GAKSITAL_BOSS_ATTACK_PATH := "res://assets/sprites/stage1/gaksital/gaksital_hit_chibi_hf_v1_4x7.png"
const GAKSITAL_BOSS_DASH_PATH := "res://assets/sprites/stage1/gaksital/gaksital_dash_right_chibi_hf_v1_3x5.png"
const GAKSITAL_BOSS_DASH_LEFT_PATH := "res://assets/sprites/stage1/gaksital/gaksital_dash_left_chibi_hf_v1_4x5.png"
const GAKSITAL_BOSS_TURN_PATH := "res://assets/sprites/stage1/gaksital/gaksital_turn_chibi_hf_v1_4x6.png"
const GAKSITAL_BOSS_STUN_PATH := "res://assets/sprites/stage1/gaksital/gaksital_stun_chibi_hf_v1_5x9.png"
# Continue-screen silhouette: Stage 1 slices boss_victory_sheet as a 4x2 grid.
const GAKSITAL_BOSS_VICTORY_PATH := "res://assets/sprites/stage1/gaksital/gaksital_victory_portal_chibi_hf_v1_4x2.png"
const GAKSITAL_BOSS_VICTORY_REACTION_PATH := "res://assets/sprites/stage1/gaksital/gaksital_victory_chibi_hf_v1_4x8.png"
const GAKSITAL_BOSS_VICTORY_LOOP_PATH := "res://assets/sprites/stage1/gaksital/gaksital_victory_loop_chibi_hf_v1_6x7.png"
const GAKSITAL_BOSS_DEFEAT_PATH := "res://assets/sprites/stage1/gaksital/gaksital_defeat_chibi_hf_v1_5x8.png"
const GAKSITAL_BOSS_DEFEAT_SLUMP_PATH := "res://assets/sprites/stage1/gaksital/gaksital_defeat_slump_chibi_hf_v1_4x7.png"
const GAKSITAL_BOSS_DEFEAT_LOOP_PATH := "res://assets/sprites/stage1/gaksital/gaksital_defeat_loop_chibi_hf_v1_6x6.png"
const GAKSITAL_BOSS_FAN_THROW_PATH := "res://assets/sprites/stage1/gaksital/gaksital_fan_throw_chibi_hf_v1_5x8.png"
const GAKSITAL_BOSS_FAN_WIND_PATH := "res://assets/sprites/stage1/gaksital/gaksital_fan_wind_chibi_hf_v1_6x8.png"
const GAKSITAL_FAN_PROJECTILE_PATH := "res://assets/sprites/stage1/gaksital/gaksital_fan_projectile_imagegen_v1.png"
const GAKSITAL_FAN_WIND_SHEET_PATH := "res://assets/sprites/stage1/gaksital/gaksital_fan_wind_vortex_16f_autosprite_v1.png"

# Stage 1 boss variant = Pododaejang, the painted chibi chief constable in
# high-frame sheets (2026-10-08, docs/sprites/stage1_pododaejang.md). Grids
# (columns x rows, frames) are declared in stage1_pododaejang_highframe_renderer
# MOTION_GRIDS and the file names; 320 px cells, one feet point per cell. One
# frontal walk serves both directions; never a runtime flip.
const PODODAEJANG_BOSS_WALK_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_walk_chibi_hf_v1_4x7.png"
const PODODAEJANG_BOSS_IDLE_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_idle_chibi_hf_v1_4x5.png"
# Ball contact (the open-palm push). It feeds boss_attack_sheet, so it stays
# non-square: a square atlas would switch the shared contact clock to 16 x 0.045 s.
const PODODAEJANG_BOSS_ATTACK_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_hit_chibi_hf_v1_4x7.png"
const PODODAEJANG_BOSS_DASH_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_dash_right_chibi_hf_v1_4x6.png"
const PODODAEJANG_BOSS_DASH_LEFT_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_dash_left_chibi_hf_v1_4x4.png"
const PODODAEJANG_BOSS_TURN_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_turn_chibi_hf_v1_5x5.png"
const PODODAEJANG_BOSS_STUN_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_stun_chibi_hf_v1_6x8.png"
# Continue-screen silhouette: Stage 1 slices boss_victory_sheet as a 4x2 grid.
const PODODAEJANG_BOSS_VICTORY_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_victory_portal_chibi_hf_v1_4x2.png"
const PODODAEJANG_BOSS_VICTORY_REACTION_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_victory_chibi_hf_v1_4x7.png"
const PODODAEJANG_BOSS_VICTORY_LOOP_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_victory_loop_chibi_hf_v1_6x7.png"
const PODODAEJANG_BOSS_DEFEAT_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_defeat_chibi_hf_v1_4x6.png"
const PODODAEJANG_BOSS_DEFEAT_SLUMP_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_defeat_slump_chibi_hf_v1_4x6.png"
const PODODAEJANG_BOSS_DEFEAT_LOOP_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_defeat_loop_chibi_hf_v1_4x5.png"
const PODODAEJANG_BOSS_ROPE_THROW_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_rope_throw_chibi_hf_v1_4x7.png"
const PODODAEJANG_BOSS_ROPE_HAUL_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_rope_haul_chibi_hf_v1_4x8.png"
const PODODAEJANG_BOSS_SUMMON_PATH := "res://assets/sprites/stage1/pododaejang/pododaejang_summon_chibi_hf_v1_5x7.png"
const PODODAEJANG_POJOL_PATROL_WALK_PATH := "res://assets/sprites/stage1/pojol/pojol_patrol_walk_8f_autosprite_v1_pro.png"
# Victory sheets that are not on the continue screen's stage grid (a 4x2 portal
# on Stage 1), keyed by path: (columns, rows, frames). None today: Pododaejang's
# 3x3 jump needed one until his 2026-10-08 redo shipped a 4x2 portal.
const CONTINUE_VICTORY_SHEET_GRIDS := {}

# Stage 2 boss body art is the accepted alligator-general sheet set (restored
# 2026-09-12 by user decision). The Cheongringwi v10 4x2 sheets stay on disk
# under stage2/cheongringwi/ but are not the runtime owner.
const STAGE2_BOSS_SCALE_WARD_PATH := "res://assets/sprites/stage2/boss_stage2_speed_imagegen_v4.png"
const STAGE2_BOSS_WALK_LEFT_PATH := "res://assets/sprites/stage2/stage2_boss_run_left_angled_autosprite_v1_16f.png"
const STAGE2_BOSS_WALK_RIGHT_PATH := "res://assets/sprites/stage2/stage2_boss_run_right_angled_autosprite_v1_16f.png"
const STAGE2_BOSS_IDLE_PATH := "res://assets/sprites/stage2/stage2_boss_idle_combat_breath_autosprite_v2_8f.png"
const STAGE2_BOSS_ATTACK_PATH := "res://assets/sprites/stage2/stage2_boss_attack_front_paddle_autosprite_v1_16f.png"
const STAGE2_BOSS_QUAKE_STOMP_PATH := "res://assets/sprites/stage2/stage2_boss_jungle_quake_stomp_autosprite_v1_16f.png"
const STAGE2_BOSS_VICTORY_PATH := "res://assets/sprites/stage2/stage2_boss_victory_hop_autosprite_v1_64f.png"
const STAGE2_BOSS_DEFEAT_PATH := "res://assets/sprites/stage2/stage2_boss_defeat_collapse_autosprite_v1_64f.png"

# Compatibility constant names are retained for loaders and stage routing; the
# player-facing Stage 3 boss is Hwanmyo Yeonmyo (high-frame v1 sheets). The
# attack sheet stays non-square so the shared ball-contact clock keeps 8 steps of
# 0.075 s, and the victory sheet is the 4x2 defeat-continue portal
# (stage3_yeonmyo_highframe_sprite_smoke).
const STAGE3_MENHERA_BOSS_WALK_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_walk_right_highframe_v1_4x6.png"
const STAGE3_MENHERA_BOSS_ATTACK_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_attack_highframe_v1_4x7.png"
const STAGE3_MENHERA_BOSS_DASH_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_dash_right_highframe_v1_5x5.png"
const STAGE3_MENHERA_BOSS_VICTORY_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_victory_portal_highframe_v1_4x2.png"
const STAGE3_MENHERA_BOSS_DEFEAT_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_defeat_highframe_v1_4x6.png"

const STAGE4_PONK_BOSS_VICTORY_PATH := "res://assets/sprites/stage4/stage4_ponk_boss_victory.png"

const STAGE5_HONGRYUN_BOSS_SHEET_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_walk_lively_v3_4x6.png"
const STAGE5_HONGRYUN_BOSS_HIT_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_hit_lively_v3_3x6.png"
const STAGE5_HONGRYUN_BOSS_ATTACK_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_attack_lively_v3_4x6.png"
const STAGE5_HONGRYUN_BOSS_DASH_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_dash_right_lively_v3_4x4.png"
const STAGE5_HONGRYUN_BOSS_TURN_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_turn_lively_v3_4x4.png"
# The defeat-continue screen loops this sheet as the boss's victory silhouette
# (the battle laugh loop at the 4x2 / 384px portal handoff size).
const STAGE5_HONGRYUN_BOSS_VICTORY_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_victory_portal_lively_v3_4x2.png"

# 돌무지 장군 칠한 치비 고프레임(2026-10-05): 웃음 반복 8장을 4x2 / 384 로 줄인 이어하기 포털(4층 이상 인계 크기 계약).
const STAGE6_TETRISER_BOSS_VICTORY_PATH := "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_victory_portal_chibi_hf_v2_4x2.png"
# 묵선 칠한 치비 고프레임(2026-10-05): 웃음 반복 8장을 4x2 / 384 로 줄인 이어하기 포털(4층 이상 인계 크기 계약).
const STAGE7_MUKSEON_BOSS_VICTORY_PATH := "res://assets/sprites/bosses/stage7_mukseon/mukseon_victory_portal_chibi_hf_v2_4x2.png"
