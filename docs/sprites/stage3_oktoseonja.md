# 옥토선자 Godot 스프라이트 (v4 칠한 치비 고프레임 세트, 2026-09-28)

Compatibility route: Stage 3 / `alice` / `floor_03_alice`. The player-facing
name remains 옥토선자. Source candidate:
`docs/art_candidates/oktoseonja_highframe_20260927` (HF-O). The user chose the
painted chibi style at gate A on 2026-09-28. The dot-style v3 high-frame set
(`oktoseonja_lively_20260926`, 9/27) and the 9/13 seven-sheet v1 set were never
landed and are superseded; neither runtime folder is loaded.

## Atlas and identity contract

Runtime root: `godot/assets/sprites/stage3/oktoseonja/v4_painted/`.
Every sheet uses 320x320 cells cut from the 768 px AutoSprite camera by one
scale factor. The grid is declared per motion in `MOTION_GRIDS` of the renderer
and in the pack manifest
(`docs/art_candidates/oktoseonja_highframe_20260927/oktoseonja_highframe_runtime_manifest_v4.json`),
never inferred from the texture size.

Every take starts from the painted chibi front-step anchor (AutoSprite character
`cmujkgc8500068ew26zkc0mh3`, pose `cmujkh0200013ozqjbcbi5dkc`) or from a key pose
of the same character in the same camera (stun `cmuk3zd5u001kn6dc8fsi27pd`,
laugh `cmuk3zdm5001on6dcga2be6yl`, sulk `cmuk3zei00003dhfbyv16gq9a`). Frames come
only from the full-frame RGBA re-export (`regenerate_spritesheet`, MAX frames,
no compression, 56 frames at 24 fps); the default 32-frame export is a 256-colour
palette PNG and is never a frame source.

`godot/tools/prepare_stage3_oktoseonja_highframe_sprites.py` keeps every
distinct frame of each chosen window, scales every cell by one factor, feathers
the cell edge, lowers key-pose takes onto the anchor's feet line (`fixed`,
`ramp` or `per_frame` ground modes), applies the readability grade below and
rebuilds the sheets byte for byte. It refuses palette sources and any source
frame or packed cell under 2,000 distinct colours
(`godot/tools/boss_sheet_color_gate.py`); the packed cells measure 11,775 or
more.

Readability grade (user, 2026-09-28: 어두운 돌바닥에서 남색 치마와 윤곽이 읽히도록
대비를 원화보다 조금 진하게): unsharp mask radius 3 px amount 0.65, contrast 1.12,
saturation 1.15, navy lift 0.16 and a soft ink rim (4.5 px, strength 0.62,
RGB 26/22/34), applied on the 768 px camera before the downscale. Before/after:
`oktoseonja_grade_before_after_board_v1.png` in the candidate folder.

| Motion | Grid (cols, rows, cells) | Native frames (24 fps take) | Selection / timing |
| --- | --- | --- | --- |
| walk | 4x6, 22 | bunny hop 4-25 | Alice loop clock, 0.92 s cycle |
| idle | 4x7, 27 | 8-34 | Alice loop clock, 1.125 s cycle |
| turn | 4x5, 19 | twirl 3-39 (every 2nd) | Travel held 0.08 s against the facing, one twirl over 0.44 s |
| hit | 4x8, 31 | mirror strike 5-35 | Continuous `boss_hit_progress` over the shared swing; the flash is cell 15 at progress 0.5 |
| mirror_cast | 4x7, 27 | 3-15, 17-41 (every 4th), 43-55 (every 2nd) | 경화수월 activation over the 0.85 s banner |
| rabbit_cast | 4x7, 26 | 11, 13, 15, 16-38 | 옥토비탄 windup (0.5 s); the last cell is the jade burst peak, the launch moment |
| dash_left | 4x7, 26 | 9-12, 21-41 (every 2nd), 42-52 | `boss_dash_progress`; edge-cut 13-16 and smear 18-20 left out |
| dash_right | 4x6, 24 | 5-8, 10, 12, 14, 16, 17, 20, 21, 23, 25, 27, 28-34, 36, 38, 40 | `boss_dash_progress`; streak frames 9, 18, 19 left out |
| stun | 5x8, 38 | X-eye key pose take 3-40 | Alice stun clock, 1.30 s cycle |
| victory | 5x7, 34 | burst 2-35 | Once over 1.44 s from the result start |
| victory_loop | 5x8, 39 | laugh key pose take 5-43 | 1.625 s cycle after the burst |
| defeat | 3x5, 14 | slump take 9-22 | Once over 0.60 s, holds the standing droop |
| defeat_slump | 3x5, 14 | same take 33-46 | Loot phase only: once over 0.60 s from `SCOREBOARD_TOTAL_DURATION + 0.05` |
| defeat_loop | 4x5, 20 | sulk key pose take 10-48 (every 2nd) | 1.625 s cycle after the slump |

361 cells in 14 sheets. Priority: defeat > victory > stun > dash > rabbit_cast >
mirror_cast > hit > turn > walk > idle. Stun outranks every combat pose; only
the result reactions come first. Skill casts start from a boss hit, so they
outrank the plain contact swing. The bronze moon mirror stays in her anatomical
right hand (viewer-left) in every sheet; nothing is mirrored at runtime.

All cells reuse one 131x131 draw rectangle and source ground anchor
`(161.25, 272.5)` in 320 px cell space. Home ground is boss position +
`(paddle_width/2, hitbox_height/2 + 104)`. Neutral visible height is about 96
game pixels including the long ears.

Scoreboard clearance: the top scoreboard band ends at game y 44 (its gold frame
at screen y 115 of the 1920x1080 capture). The feet sit 10 px lower than the
v3 set, so the highest walking-hop cell puts the ear tips at game y 48.1
(measured in the F5 Vulkan capture; design value 47.7). Status rings move onto
her crown through the variant renderer's overlay offset
(`status_overlay_y_offset()`, 46 px), so the stun stars start at game y 51.8,
also below the band.

## Result reactions (Stage 5 Hongryun v3 contract)

- Point won: the burst plays once over 1.44 s, then the laugh loops.
- Point lost: she stays standing; the reaction ends with the scoreboard
  (1.75 s). Only the match-end loot phase runs past
  `SCOREBOARD_TOTAL_DURATION + 0.05`, where she sits down and then sulks on a
  loop.
- The result clock is `boss_result_elapsed` when a result owner publishes it,
  otherwise the renderer's fallback clock. HEAD has no publisher, so the
  fallback runs: it restarts whenever a result begins, advances at most 0.1 s
  per draw and ignores soul-snapshot draws.

## Runtime ownership and loading budget

- `stage3_alice_boss_state.gd` owns the walk/idle/stun/turn clocks during the
  existing physics update and resets them at round cleanup. It publishes
  elapsed time or progress only (`oktoseonja_loop_motion`,
  `oktoseonja_loop_elapsed`, `oktoseonja_stun_elapsed`,
  `oktoseonja_turn_active`/`_progress`, `oktoseonja_facing`,
  `oktoseonja_mirror_cast_progress`) through the existing
  `stage3_boss_variant_skill_state.gd` proxy and stage draw context.
- `boss_actor_animation_state.gd` publishes `boss_hit_progress`, a continuous
  0..1 through the shared contact swing (step length and count as last run),
  so a high-frame sheet does not stop on eight cells. Other bosses may read it.
- The shared contact clock class comes from the Stage 3 attack sheet
  (`battle_update_effects_sprite_context_builder.gd`): 8 steps of 0.075 s while
  that sheet is not a square atlas of 512 px or more. The Oktoseonja sheets
  never enter the shared attack or `boss_victory_sheet` keys.
- `stage3_oktoseonja_sprite_renderer.gd` owns the textures, the declared grids,
  pose priority, the fixed draw transform and the result fallback clock.
- `stage3_variant_boss_renderer.gd` prewarms one sheet per existing loading
  step after the 포웅귀 FX ladder and dispatches the Alice body to the sprite
  renderer once `is_ready()`. Its legacy ellipse body remains the
  missing-resource fallback.
- The normal stage entry reaches it through
  `battle_boot_resource_prewarm_controller.prewarm_stage3_playfield_resources_step`.
  The F5 debug picker skips that warmup, so its Stage 3 branch prewarms the
  actor, pillar background and skill HUD owners before the first Stage 3 frame
  (measured 1.35 s synchronous in the debug route).

Sheets load through `ProjectResourceLoader.load_imported_texture`, never
`load_texture`: in a development run `load_texture` decodes the source PNG into
an uncompressed `ImageTexture` (four times the VRAM; Hongryun measured
112.5 MB, fix `7f99f3f10`). The atlases import as VRAM-compressed BPTC/ASTC
without mipmaps (the Stage 5 Hongryun v3 `[params]`). No loading, image scans,
trimming, texture creation, or atlas-region allocation happens in the draw path.

VRAM: the 14 sheets hold 38,605,528 bytes of BPTC (38.6 MB). For comparison:
the unlanded v3 set 30,966,332 bytes, the unlanded 9/13 v1 set 58,720,256 bytes
(lossless import, uncompressed RGBA8 in VRAM), Hongryun v3 28.1 MB. Like the
포웅귀 FX textures, the sheets load on every Stage 3 entry whatever the variant
and stay in the loader cache afterwards.

## Focused verification

- `tests/stage3_oktoseonja_sprite_smoke.gd`: production variant state and
  facade prewarm, idle/walk clocks, the held-reversal twirl with short-flip and
  first-step negatives, mirror/rabbit casts from production state, continuous
  hit progress landing the contact apex on the flash cell, stun keys and
  priority, result reactions on published and fallback clocks, every declared
  cell reachable (361), one draw transform, scoreboard clearance and stun ring
  placement, the Stage 3 contact clock class, imported sheets (never an
  `ImageTexture`), round reset, other-variant isolation and the F5 picker
  prewarm.
- Existing `tests/stage3_alice_boss_port_smoke.gd`: gameplay route regression.
- `tools/run_stage3_oktoseonja_sprite_visual_qa.ps1`: real 1920x1080 Vulkan
  production-facade capture of all 14 motions / 361 cells, home scale, soul
  body route and missing-texture reverse comparison.
  `-RevertSpriteFixture` must fail the bitmap pixel gate.
