# Stage 1 Dalji Sprite Notes

This is the compact per-boss runtime contract for Stage 1 Dalji in the
current Godot project, 환격전. The long provenance and
generation history lives in `docs/sprites/legacy_accepted_sheet_archive.md`;
new runtime work should start here plus
`docs/sprites/boss_sprite_runtime_contract.md`.

## Asset Set

The current live Godot project is repo-local, so active runtime PNGs live
directly under `godot/assets/sprites/stage1/dalji/`. Python source assets
under `assets/` are frozen PingFighter reference / parity inputs, not the
current runtime target.

### Battle sheets (HF-D4 run-design high-frame, active since 2026-10-04)

One Dalji, the run sheet's (user 2026-10-04: the 9/27 sheets do not agree with each
other, "옛9/27의 시트 자체가 통일성이없음. 캐릭터의 아이덴티티가 조금씩 달라짐", and "이동할때
시트 디자인을 기준으로 해야할거같음"): brown top bun, small round black cap, white hair
ribbons, red hibiscus, black jeogori with a yellow collar and red-yellow sleeve trim, white
sleeves, red sash, white trousers, brown shoes, hip drum. Every new motion descends from
the run character's own base image (the walk reference of AutoSprite character
`cmosppixk00388czerl48g9uq`, the v15 run's source), never from a redrawn pose: that image
was uploaded unchanged, one take let her stop and stand, and every motion starts from that
take's last native frame, the standing pose in the same drawing (turbo,
`turboMode: first_frame`, `raw_prompt`, the uploaded frame as the first and, for loops and
returns, the last frame). The stun loop, the point-won loop, the match-lost slump and the
sulk loop start from the previous take's last native frame, so each hand-over stays on one
pose. The run (v15 take) and the spinning-top whip (v2 paengi video) are kept from HF-D2.
`godot/tools/prepare_stage1_dalji_highframe_sprites.py` (v4) draws every new take through
one camera, because every take keeps the standing frame's framing: the walk reference pose
(450 native px) at the run's in-game body height (96 canvas px), the standing head's centre
on the feet x and the standing feet line on the ground; every cell puts the feet on
(160, 261.25) of its 320 px cell. Loops keep every picked frame; one-shots drop render
holds. No colour grade. Grids are declared in `stage1_dalji_highframe_renderer.gd`
`MOTION_GRIDS`, in the file names and in
`docs/art_candidates/dalji_highframe_canon_20261004/dalji_highframe_runtime_manifest_v4.json`
(the run and paengi rows repeat the v2 manifest). Every sheet imports VRAM-compressed
(BPTC, no mipmaps) and is read through `ProjectResourceLoader.load_imported_texture` /
`_imported_texture_spec`.

| Pose | Runtime asset (`godot/assets/sprites/stage1/dalji/`) | Grid (cols x rows, cells) | Start and native frames kept (24 fps) |
|---|---|---|---|
| Run right | `dalji_boss_walk_right_hf_v2_6x8.png` | 6x8, 47 | kept from HF-D2: v15 take 0-2 step 2, 3-47 |
| Run left | `dalji_boss_walk_left_hf_v2_6x8.png` | 6x8, 47 | per-cell mirror of the right run |
| Idle | `dalji_boss_idle_hf_v4_4x7.png` | 4x7, 28 | standing frame: 0-54 step 2 |
| Ball contact | `dalji_boss_hit_hf_v4_4x6.png` | 4x6, 23 | standing frame, picked for timing (holds kept): 6-14 step 2 (raise), 22-30 step 2 (hold), 31-39 (fast swing, shout, burst, sparks), 40-46 step 2 (settle); the HF-D3 power strike the user asked for ("팔을 위로 올렸다가 빠르게 내리치면서 힘차게 공격하는듯한 표정"), burst mid-sheet |
| Dash right | `dalji_boss_dash_right_hf_v4_3x6.png` | 3x6, 18 | standing frame: 6-40 step 2, heel puffs removed |
| Dash left | `dalji_boss_dash_left_hf_v4_3x6.png` | 3x6, 18 | standing frame: 10, 12 and 14-31 without holds (the take dashes back right after 31; 13 smears), heel puffs removed |
| Turn | `dalji_boss_turn_hf_v4_3x4.png` | 3x4, 12 | standing frame: the first of the take's three twirls, 0-13 without holds |
| Stun | `dalji_boss_stun_hf_v4_4x7.png` | 4x7, 28 | the dizzy take's native 55 (blue face, spiral eyes): 0-54 step 2 |
| Sangmo whip | `dalji_boss_whip_hf_v4_3x4.png` | 3x4, 12 | standing frame: the second turn (ribbon disk open), 45 down to 24 without holds, so she turns front, right, back, left like the old sheet |
| Paengi top-whip | `dalji_boss_paengi_hf_v2_4x8.png` | 4x8, 32 | kept from HF-D2: the v2 sheet's 32 cells re-cut from the native video |
| Point won, reaction | `dalji_boss_victory_hf_v4_4x6.png` | 4x6, 23 | standing frame: 1-55 step 2 without holds, ends on the V-sign |
| Point won, loop | `dalji_boss_victory_loop_hf_v4_4x7.png` | 4x7, 28 | the reaction's native 55: 0-54 step 2 |
| Point lost, reaction | `dalji_boss_defeat_hf_v4_3x4.png` | 3x4, 12 | standing frame: 1-55 step 2 without holds (startle with yellow shock marks, pout), ends standing |
| Match lost, slump | `dalji_boss_defeat_slump_hf_v4_3x5.png` | 3x5, 13 | the reaction's native 55: 1-55 step 2 without holds, kneels crying |
| Match lost, sulk loop | `dalji_boss_defeat_loop_hf_v4_4x7.png` | 4x7, 28 | the slump's native 55: 0-54 step 2 |
| Continue-screen silhouette | `dalji_boss_victory_portal_hf_v4_4x2.png` | 4x2, cells 288x384 | 8 cells of the point-won loop |

The 16 sheets hold 39.3 M texels, 37.5 MiB as BPTC. The HF-D3 old-art sheets
(branch `claude/dalji-highframe-oldart-20261004`) were never landed; this change
replaces the HF-D2 sheets of the same 12 poses, which HF-D3 had removed in its
branch. The sheets before HF-D stay on disk as listed below.

### Legacy battle sheets and result-screen assets

The battle rows below are the sheets before HF-D. They stay on disk for
rollback and comparison but are no longer loaded. The result-screen rows are
unchanged and still active where they say so.

| State | Legacy Python reference asset | Godot asset | Layout |
|---|---|---|---|
| Walk left (pre-HF-D, not loaded) | `assets/dalji_boss_walk_left.png` | `godot/assets/sprites/stage1/dalji/dalji_boss_run_left_16f_fullkeypose_autosprite_v15.png` | 1376x1536, 4x4, cell 344x384, 16 frames |
| Walk right (pre-HF-D, not loaded) | `assets/dalji_boss_walk_right.png` | `godot/assets/sprites/stage1/dalji/dalji_boss_run_right_16f_fullkeypose_autosprite_v15.png` | 1376x1536, 4x4, cell 344x384, 16 frames |
| Idle (pre-HF-D, not loaded) | `assets/dalji_boss_idle.png` | `godot/assets/sprites/stage1/dalji/dalji_boss_idle.png` | 1536x1024, 4x2, cell 384x512 |
| Attack / ball contact (pre-HF-D, not loaded) | `assets/dalji_boss_attack.png` | `godot/assets/sprites/stage1/dalji/dalji_boss_attack.png` | 1536x1024, 4x2, cell 384x512 |
| Dash (pre-HF-D, not loaded) | `assets/dalji_boss_dash.png` | `godot/assets/sprites/stage1/dalji/dalji_boss_dash.png` | 1536x1024, 4x2, cell 384x512 |
| Turn (pre-HF-D, not loaded) | `assets/dalji_boss_turn.png` | `godot/assets/sprites/stage1/dalji/dalji_boss_turn.png` | 1536x1024, 4x2, cell 384x512 |
| Victory (pre-HF-D, not loaded) | `assets/dalji_boss_victory.png` | `godot/assets/sprites/stage1/dalji/dalji_boss_victory.png` | 1536x1024, 4x2, cell 384x512 |
| Defeat (pre-HF-D, not loaded) | `assets/dalji_boss_defeat.png` | `godot/assets/sprites/stage1/dalji/dalji_boss_defeat.png` | 1536x1024, 4x2, cell 384x512 |
| Result-screen defeat cutscene loop legacy runtime | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_defeat_cutscene_loop_64f_autosprite_v1_512.png` | 4096x4096, 8x8, cell 512x512, 64 frames |
| Result-screen defeat cutscene loop legacy master | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_defeat_cutscene_loop_64f_autosprite_v1.png` | 8192x8192, 8x8, cell 1024x1024, 64 frames |
| Result-screen defeat cutscene Live2D hires | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_defeat_cutscene_live2d_hires_64f_autosprite_v2.png` | 8192x8192, 8x8, cell 1024x1024, 64 frames, 32 px safe margin |
| Result-screen defeat cutscene Live2D hires sharp | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_defeat_cutscene_live2d_hires_64f_autosprite_v2_sharp.png` | 8192x8192, 8x8, cell 1024x1024, 64 frames, v2 alpha/safe margin plus RGB presentation sharpening |
| Result-screen defeat cutscene Live2D hires v3 | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_defeat_cutscene_live2d_hires_64f_autosprite_v3.png` | 8192x8192, 8x8, cell 1024x1024, 64 frames, 48 px safe margin |
| Result-screen defeat cutscene Live2D hires v3 sharp | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_defeat_cutscene_live2d_hires_64f_autosprite_v3_sharp.png` | 8192x8192, 8x8, cell 1024x1024, 64 frames, v3 alpha/safe margin plus RGB presentation sharpening |
| Result-screen defeat cutscene Live2D hires v3 matte-clean | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_defeat_cutscene_live2d_hires_64f_autosprite_v3_sharp_matteclean.png` | 8192x8192, 8x8, cell 1024x1024, 64 frames, v3 sharp plus edge RGB bleed / faint alpha dust cleanup |
| Result-screen defeat cutscene Live2D clean v4 | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_defeat_cutscene_live2d_clean_98f_autosprite_v4.png` | 14336x7168, 14x7, cell 1024x1024, 98 frames, fresh 49+49 AutoSprite ultra-bg loops, 52 px safe margin, matte cleanup |
| Result-screen defeat cutscene Live2D clean-anchor v5 | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_defeat_cutscene_live2d_clean_anchor_98f_autosprite_v5.png` | 14336x7168, 14x7, cell 1024x1024, 98 frames, fresh uploaded clean imagegen anchor, 49+49 AutoSprite ultra-bg loops, source-frame margins preserved |
| Result-screen defeat cutscene Live2D clean-anchor pingpong v6 | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_defeat_cutscene_live2d_clean_anchor_pingpong_98f_autosprite_v6.png` | 14336x7168, 14x7, cell 1024x1024, 98 frames, v5 frames 0-48 then 48-0 return, exact loop seam |
| Result-screen click cry Live2D pingpong v1 | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_click_cry_dont_talk_live2d_pingpong_98f_autosprite_v1.png` | 14336x7168, 14x7, cell 1024x1024, 98 frames, 49-frame AutoSprite click reaction where Dalji cries / mouths "말걸지마~" plus 48-0 deterministic return, legacy reference due face-side blue matte/color drift |
| Result-screen click cry Live2D face-fill v4 | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_click_cry_dont_talk_live2d_facefill_pingpong_98f_autosprite_v4.png` | 14336x7168, 14x7, cell 1024x1024, 98 frames, legacy click reaction, v1 motion with deterministic face-right cyan matte / tear color cleanup and exact loop seam |
| Result-screen click cry Live2D tear-clean v5 | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_click_cry_dont_talk_live2d_tearclean_pingpong_98f_autosprite_v5.png` | 14336x7168, 14x7, cell 1024x1024, 98 frames, legacy click reaction, v4 motion plus stronger under-eye blue/cyan tear-lane cleanup and exact loop seam |
| Result-screen click cry Live2D remake v6 | n/a | `godot/assets/sprites/stage1/dalji/dalji_result_click_cry_dont_talk_live2d_remake_pingpong_98f_autosprite_v6.png` | 14336x7168, 14x7, cell 1024x1024, 98 frames, active runtime click reaction, fresh AutoSprite remake from the clean-anchor character, no baked text/speech bubble, white/clear tear cleanup, exact loop seam |
| Result-screen click cry voice v1 | n/a | `godot/assets/sounds/voice/dalji_result_click_cry_aaang_v1.wav` | 2.27 sec mono 44.1 kHz PCM WAV, legacy Korean SAPI source "아아아앙..." with light pitch / tremolo / echo / fade processing |
| Result-screen click dont-touch voice v1 | n/a | `godot/assets/sounds/voice/dalji_result_click_dont_touch_sad_v1.wav` | 1.24 sec mono 44.1 kHz PCM WAV, legacy sad Korean SAPI source "건들지마..." with lower pitch / tremolo / echo / fade processing |
| Result-screen click dont-touch high voice v2 | n/a | `godot/assets/sounds/voice/dalji_result_click_dont_touch_high_v2.wav` | 0.93 sec mono 44.1 kHz PCM WAV, legacy high-tone game/anime-style Korean SAPI source "건들지마..." with pitch-up / tremolo / light echo / fade processing |
| Result-screen click tang + dont-touch voice v3 | n/a | `godot/assets/sounds/voice/dalji_result_click_tang_dont_touch_high_v3.wav` | 1.30 sec mono 44.1 kHz PCM WAV, legacy one-shot `탕!` trim from `gunshot.wav` followed by the high-tone `건들지마...` voice |
| Result-screen click supplied defeat voice | n/a | `godot/voice/dalzidefeat.mp3` | 1.07 sec mono 44.1 kHz MP3, active user-supplied Dalji click voice |
| Stun (pre-HF-D, not loaded) | `assets/dalji_boss_stun.png` | `godot/assets/sprites/stage1/dalji/dalji_boss_stun.png` | 1536x1024, 4x2, cell 384x512 |
| Whip yaw skill (pre-HF-D, not loaded) | `assets/dalji_boss_whip.png` | `godot/assets/sprites/stage1/dalji/dalji_boss_whip.png` | 1536x1024, 4x2, cell 384x512 |
| Paengi top-whip strike (pre-HF-D, not loaded) | `assets/dalji_boss_paengi.png` | `godot/assets/sprites/stage1/dalji/dalji_boss_paengi.png` | 1536x1024, 4x2, cell 384x512 |
| Paengi top-whip strike v1 (pre-HF-D, not loaded) | reference-only Python source unchanged | `godot/assets/sprites/stage1/dalji/dalji_boss_paengi_top_whip_32f_autosprite_v1.png` | 4096x2048, 8x4, cell 512x512, 32 frames |
| Paengi top-whip strike v2 (pre-HF-D, not loaded) | reference-only Python source unchanged | `godot/assets/sprites/stage1/dalji/dalji_boss_paengi_top_whip_32f_autosprite_v2.png` | 4096x2048, 8x4, cell 512x512, 32 frames, AutoSprite turbo regen, early crack at frame ~8 |

## Runtime Identity

- Stage 1 boss display name: `달지` / Dalji. `풍악보이` is a legacy name and
  should not be used for new Godot labels or comments.
- Dalji's run is the current per-boss exception to the default
  front-biased walk policy: she runs sideways. The right run is authored and
  the left run is its baked per-cell mirror; never flip the atlas at runtime.
- Dalji's design is the run sheet's (user 2026-10-04: "이동할때 시트 디자인을
  기준으로 해야할거같음"); the 9/27 battle sheets drift from it and from each other
  and are not an identity anchor. Start future takes from the HF-D4 standing
  frame (`canon_stand` native 55) or a later take's last frame, uploaded
  unchanged on white, never from a redrawn pose (that drifted the face and outfit
  in HF-D2). The start characters and takes are listed in
  `docs/art_candidates/dalji_highframe_canon_20261004/README.md`; the v15 run and
  the v2 paengi keep their own shipped takes.

## Legacy Python Runtime Mapping

This section is a frozen PingFighter reference for parity checks only. The
Python runtime used `entities/stage1_boss_sprite.py` and the Stage 1 branch
in `pingfighter.py`; do not edit those files for current work unless the
user explicitly asks for original PingFighter source changes.

| Gameplay state | Python path |
|---|---|
| Walk / idle / attack / turn | `stage1_boss_sprite.get_current_frame(...)` |
| Anticipatory ball contact | `stage1_boss_sprite.trigger_attack(...)`; F5 should align near predicted contact |
| Dash | `stage1_boss_sprite.get_dash_frame(...)` while `boss_dashing` |
| Whip yaw | `stage1_boss_sprite.get_whip_frame(...)` while `whip_active` |
| Paengi strike | `stage1_boss_sprite.get_paengi_frame(...)` while `whip_animation_timer > 0` |
| Stun | `stage1_boss_sprite.get_stun_frame(...)` while `boss_stunned_timer > 0` |
| Victory | `stage1_boss_sprite.get_victory_frame(...)` after boss win |
| Defeat | `stage1_boss_sprite.get_defeat_frame(...)` after boss loss |

Legacy Python conceptual priority:

```text
defeat > victory > stun > dash > paengi > whip > walk/attack/turn > idle
```

## Godot Runtime Mapping

Current Godot Stage 1 is the active implementation target. The live Godot
project is repo-local at `godot/project.godot`.

Current keys:

| Godot key | Dalji asset | Meaning |
|---|---|---|
| `boss_walk_left_sheet` | `dalji_boss_walk_left_hf_v2_6x8.png` | left run (baked mirror) |
| `boss_walk_right_sheet` | `dalji_boss_walk_right_hf_v2_6x8.png` | right run |
| `boss_idle_sheet` | `dalji_boss_idle_hf_v4_4x7.png` | stationary idle loop |
| `boss_attack_sheet` | `dalji_boss_hit_hf_v4_4x6.png` | ball contact |
| `boss_dash_sheet` | `dalji_boss_dash_right_hf_v4_3x6.png` | emergency dash to the right |
| `boss_dalji_dash_left_sheet` | `dalji_boss_dash_left_hf_v4_3x6.png` | emergency dash to the left (own take, no flip) |
| `boss_turn_sheet` | `dalji_boss_turn_hf_v4_3x4.png` | direction-change twirl |
| `boss_stun_sheet` | `dalji_boss_stun_hf_v4_4x7.png` | every real stun and the post-whip daze |
| `boss_whip_sheet` | `dalji_boss_whip_hf_v4_3x4.png` | sangmo whip cast |
| `boss_paengi_top_whip_sheet` | `dalji_boss_paengi_hf_v2_4x8.png` | spinning-top whip cast |
| `boss_dalji_victory_reaction_sheet` | `dalji_boss_victory_hf_v4_4x6.png` | point won, jump and V-sign |
| `boss_dalji_victory_loop_sheet` | `dalji_boss_victory_loop_hf_v4_4x7.png` | point won, keeps celebrating |
| `boss_dalji_defeat_reaction_sheet` | `dalji_boss_defeat_hf_v4_3x4.png` | point lost, startle, stamp and pout |
| `boss_dalji_defeat_slump_sheet` | `dalji_boss_defeat_slump_hf_v4_3x5.png` | match lost, kneels down crying |
| `boss_dalji_defeat_loop_sheet` | `dalji_boss_defeat_loop_hf_v4_4x7.png` | match lost, sobs on her knees |
| `boss_victory_sheet` | `dalji_boss_victory_portal_hf_v4_4x2.png` | continue-screen silhouette (4x2 portal slicing) |
| `boss_defeat_sheet` | `dalji_boss_defeat_hf_v4_3x4.png` | result cache alias of the point-lost reaction |
| `boss_sprite_sheet` | `dalji_boss_walk_right_hf_v2_6x8.png` | legacy `boss_has_sprite` compatibility |
| `boss_hit_sprite_sheet` | `dalji_boss_hit_hf_v4_4x6.png` | legacy compatibility for ball contact |

Important: in Godot, `boss_hit_sprite_sheet` means "boss hit the ball,"
not "boss got hit." It must stay mapped to the contact sheet, never stun.
The contact sheet must stay non-square: `boss_attack_sheet` drives the shared
contact clock, and a square atlas of 512 px or more switches it to
16 x 0.045 s. The `boss_dalji_*` keys are cleared with the other boss keys,
so a Gaksital or Pododaejang entry never keeps Dalji sheets.

The high-frame renderer (`stage1_dalji_highframe_renderer.gd`) reads its
sheets from the `ProjectResourceLoader` cache by path; the Dalji battle specs
make them resident at stage entry and draw never loads. The victory
highlight replay slices the run keys through its own Dalji branch
(`victory_highlight_actor_resolver.gd` `_resolve_dalji`), because the shared
walk contract (16 cells, 4 columns) would cut the 6x8 run.

Current Godot renderer priority:

```text
defeat > victory > stun (central status, Ragnarok, electric, item) > post-whip daze > dash > paengi top-whip > sangmo whip > ball contact > turn > run > idle
```

Current Godot animation timing (HF-D):

- One geometry for every pose: each 320 px cell draws at 150x150 canvas px
  with the anchor feet 70 px below the legacy 96x112 visual centre (boss
  centre plus `boss_visual_center_y_offset` and the post-whip bob). The
  shadow, EMP / hologram overlays and the stun stars follow a 96x112 body
  rect placed on those feet.
- Loops run on the renderer's own clock at the speed AutoSprite rendered
  them: run 47 cells per 48/24 s, idle, stun, point-won loop and sulk loop
  28 cells each per 55/24 s.
  The shared counters (`boss_sprite_frame`, `boss_idle_frame`, ...) belong to
  every boss and only seed fallbacks.
- One-shots pick a cell from progress: ball contact from the shared 8 steps
  of 0.075 s plus the renderer clock inside each step (an anticipated strike
  may start mid-way), dash from `boss_dash_progress`, paengi from
  `stage1_spinning_top_whip_timer` (else the shared 32-step frame), sangmo
  whip from `boss_whip_deactivation_angle_degrees` (one full turn per sheet
  loop), post-whip daze from its 8 published steps plus the renderer clock.
- A held reversal (0.08 s) plays the 0.44 s twirl with a 4 px hop; a
  reversal hidden by a stun, result, dash, skill or ball contact re-faces
  silently.
- `boss_actor_animation_state.gd` still predicts upward ball approaches and
  starts the contact before the ball arrives with the Python 16/12/8/4-frame
  start windows; the real paddle bounce is the fallback and must not restart
  an anticipated contact.
- `boss_ai_state.gd` owns the Stage 1 emergency dash lifecycle: one token,
  Python-style close-ball trigger tests, 40 px/frame dash speed, 316.8 px
  max distance, 40-55 sec base recharge, and 0.60 sec post-dash recovery.
- The spinning-top cast plays one `PER_HIT_WHIP_FRAMES` (36) whip cycle per
  top (2 normal / 4 enraged). `stage1_dalji_spinning_top_renderer.gd`
  anchors the procedural cord at `Stage1DaljiHighframeRenderer.paengi_stick_tip`,
  the switch tip of the drawn paengi cell (`PAENGI_STICK_TIP_POINTS`: where the
  drawn lash leaves the switch, measured on the packed cells: the raised handle's
  cap, then where the lash meets her body, then the stick end on the chest line),
  through the same feet and scale. The tops park at chin height of this sprite and
  the cord bows up, so the first whip (the side the art swings to) is sealed to
  stay off her face; the second whip's windup still crosses her head. The 32
  paengi cells are the v2 sheet's cells, so the shared 32-step frame maps one to
  one.

Results start in every round-score scoreboard window: player scoring triggers
Dalji's defeat reaction and boss scoring her victory, including tied-score
transitions where the score alone cannot name the scoring side. A won point
plays the cheer once (1.44 s) and keeps celebrating on
the loop, whose first cell is the cheer's last pose. A lost point pouts and
stamps but stays standing for the whole scoreboard. Only the longer
match-end victory loot phase runs past the scoreboard (1.80 s), where Dalji
kneels down crying (1.44 s) and then sobs on a loop. The defeat continue screen
slices `boss_victory_sheet` as its 4x2 portal.

The result-screen defeat cutscene loop is a separate larger presentation
asset for the future victory/reward/settlement scene. It must not replace the
round-score `boss_defeat_sheet`. The active match-clear result scene
(`scenes/stage_clear_result.tscn` +
`scripts/ui/stage_clear_result_scene.gd`) uses the Live2D clean-anchor
pingpong v6 sheet. The v5 source starts from a new imagegen clean cutout anchor
(`dalji_result_defeat_clean_anchor_imagegen_v2.png`) centered on a square
transparent canvas and uploaded as its own AutoSprite character
(`cmoy31zgz005ii79yc7iya8wl`). Two fresh AutoSprite legendary 49-frame
cutscene loops with `ultra` background removal are combined into one
98-frame runtime sheet and lightly presentation-sharpened / edge-cleaned
for large result-screen placement. The v6 runtime sheet supersedes the direct
A+B v5 timeline by preserving the first 49-frame clean-anchor motion as the
forward half and using frames 48-0 as the second 49-frame return half. This
keeps the requested 49+49 structure while guaranteeing exact seam closure:
frame 48 equals frame 49, and frame 97 equals frame 0.
AutoSprite returned a 49-frame source loop even when 64 frames were requested;
the checked-in 64-frame sheets expand that AutoSprite-derived timeline by
deterministic frame duplication. The v3 runtime sheet applies a centered
48 px transparent safe-margin pass so Dalji's extended right shoe and toe no
longer sit on the source-cell edge during settlement-screen placement. The
sharp sibling preserves that alpha and safe-margin layout while applying only
RGB contrast/color micro-boost and unsharp masking. The v4 98-frame sheet
uses the same cleanup family while starting from new AutoSprite `ultra`
background-removal output. The v5 sheet supersedes v4 because its AutoSprite
character is built from the cleaner imagegen anchor instead of the older
character identity: source frames already keep at least ~100 px horizontal
and ~210 px vertical transparent margins, then the final pass drops
near-invisible alpha dust and bleeds nearby subject RGB into transparent /
soft-edge pixels to reduce dirty matte halos around Dalji's head ornaments,
tassels, and hair during linear-filtered scene rendering. The v6 sheet keeps
those cleaned v5 frames but replaces the second independently generated
49-frame half with a deterministic reverse return to remove the visible loop
break. The older v1 512 px, v1 1024 px, v2, v3, v4, and direct A+B v5 sheets
remain legacy references.

The Stage 1 player result poses mirror the same scoreboard window contract:
player scoring triggers Smasher victory, and boss scoring triggers Smasher
defeat. These are round-result poses, not match-end-only poses, so they must
not be gated on `pending_game_reset`. Current Smasher victory is a
full-helmet 64-frame runtime sheet (`8` columns, 160 px cells, 0.020s per
frame); keep the helmet sealed throughout the celebration unless the character
direction is explicitly changed again. Current Smasher defeat remains a
16-frame 4x4 sheet.

The result-screen Dalji click reaction is a separate optional interaction
sheet, not the default settlement idle loop. `stage_clear_result_scene.gd`
plays the active remake v6 sheet once when the player clicks Dalji, shows the
dialogue line `건들지마`, plays the supplied `voice/dalzidefeat.mp3`,
then returns to the base defeat loop. Runtime
entry / exit must not hard-cut between sheets: the scene freezes the current
base Live2D frame, crossfades into the click reaction, then crossfades out
through the base neutral frame and resyncs the base loop to frame 0. It uses
the same clean-anchor AutoSprite character (`cmoy31zgz005ii79yc7iya8wl`) and
source spritesheet `cmoy5gzyj0001bvpf3qs201q6`, with the runtime timeline
assembled as frames 0-48 forward and 48-0 return for a 98-frame sheet. No
audio was generated, so voice playback should be wired separately if needed.
The older v1/v4/v5 click motion is preserved as reference only. Active remake
v6 comes from a fresh AutoSprite 49-frame source (`cmoyasa8r00605wy690977ukh`;
job `wf_2fd43dec-c361-419e-9208-a0e5ffc3c5d0`) after rejecting an earlier
remake candidate (`cmoyambhu00lamumy763zzdl0`) because it baked a speech
bubble/text into the sheet. The v6 final pass warms/desaturates the tear lanes
so the in-game click reaction keeps white/clear tears instead of blue/cyan
breakage. QC for v6: transparent corners, no edge-touch frames, minimum
margins `[104, 169, 99, 214]`, `frame48 == frame49`, `frame97 == frame0`, and
remaining cyan-candidate pixels in the face cleanup region `[0, 0]`.
The click voice is loaded through `ProjectResourceLoader.load_audio_stream()`
and replayed from the start on accepted Dalji clicks; if the result scene has
not entered the tree yet, playback is deferred so smoke tests and preview
instantiation cannot hit an early audio-node error.

Current Smasher left/right movement uses full-helmet 8-frame runtime sheets
(`4x2`, 160 px cells, 0.050s per frame). The active runtime pair is restored to
the original pre-AutoSprite left subculture movement sheet:
`smasher_subculture_left_walk_sheet.png`. The right movement sheet intentionally
uses a horizontal mirror of that same left sheet,
`smasher_subculture_left_walk_sheet_mirrored_right.png`, so left / right share
the same compact rear-view hoverboard strafe rhythm, fixed head / feet height,
small board yaw / roll, planted feet, and visible short rear jet flame. Future
replacement attempts should still start from AutoSprite output, but do not ship
synthetic board-sway, row-warp, rotation, deformation, or procedural motion
effects as the final movement source unless explicitly accepted. Keep the
movement frame count, 4-column grid, and playback cadence in sync across update
context, draw context, renderer source-rect calculation, dash afterimages, and
the resource smoke.

Current Smasher stationary idle uses
`smasher_idle_back_sheet_16f.png` (`4x4`, 160 px cells, 0.15s per frame). In
Godot, both `player_idle_back_sheet` and the fallback
`player_idle_sprite_texture` must resolve to this same full-helmet standing
sheet so older direct-read paths cannot show `smasher_idle_strip.png` or the
obsolete `smasher_idle_front_breath_8f_autosprite_v1.png` by accident. The
actor renderer applies the existing procedural idle-breath scale and Y-offset
on top of this sheet. If this idle sheet changes, update the primary idle path,
fallback idle path, frame count, grid rows / columns, animation cadence,
draw-context priority, and resource smoke together.

Standing-sheet vocabulary: for Smasher player runtime work, "standing",
"idle", "가만히 있을 때", and "스탠딩 시트" all mean this stationary idle
runtime sheet. Do not treat standing as a separate concept-art surface,
round-result pose, card preview, or old front-facing placeholder unless the
task explicitly says so.

## Regression Checks

Before claiming Dalji sprite work is done:

- Search for `풍악보이`, `Pungakboy`, and `pungak` in active Godot scripts;
  only legacy backup files should retain those names.
- Search for `boss_hit_sprite_sheet`; confirm it maps to attack, not stun.
- Confirm `boss_stun_sheet` exists separately if stun assets are loaded.
- Confirm anticipated attack and exact-contact fallback do not double-fire
  or restart the sheet from F1 at contact.
- Headless-load the repo-local live Godot project at `godot/project.godot`.
- Run `stage1_dalji_highframe_sprite_smoke.gd` (grids, imported residency,
  specs, priority, clocks, results, turn, geometry, cord anchor and its
  face clearance, variant isolation, no load in draw), `stage1_dalji_result_sprite_smoke.gd` and the
  Dalji leg of `victory_highlight_replay_smoke.gd`.
- Regenerating a pose goes through
  `godot/tools/prepare_stage1_dalji_highframe_sprites.py` and its manifest;
  update `MOTION_GRIDS`, the file-name grid and the paengi switch tips
  together.
- For Godot, run a resource smoke that loads:
  `boss_walk_left_sheet`, `boss_walk_right_sheet`, `boss_idle_sheet`,
  `boss_attack_sheet`, `boss_dash_sheet`, `boss_victory_sheet`,
  `boss_defeat_sheet`, and `boss_stun_sheet`.
- For Godot player result poses, confirm `player_victory_sheet` and
  `player_defeat_sheet` load, and that `last_scoring_side == "player"`
  activates Smasher victory while `last_scoring_side == "boss"` activates
  Smasher defeat even when `pending_game_reset` is false.
- If the Smasher victory frame count changes, update the Godot context frame
  count, grid column count, smoke-test texture size, and playback cadence
  together. The current 64-frame victory sheet is timed to fit inside the
  round-score scoreboard window.
- If the Smasher directional walk frame count changes, update the walk sheet
  paths, update-context frame count and cadence, draw-context grid metadata,
  player renderer, dash afterimage source rects, and smoke-test texture size
  together.
- If the Smasher stationary idle sheet changes, update the idle sheet path,
  fallback idle path, update-context frame count and cadence, draw-context
  grid rows / columns, actor-renderer sheet detection, draw-context priority,
  renderer source-rect logic, and smoke-test texture size together. Search for
  `player_idle_back_sheet`, `player_idle_sprite_texture`,
  `smasher_idle_strip`, and the obsolete
  `smasher_idle_front_breath_8f_autosprite_v1`; only documented backup files
  should retain old idle source names. Confirm "standing" and "가만히 있을 때"
  requests resolve to this same active idle path rather than a card preview,
  result pose, concept image, or legacy fallback sheet.
- If Dalji's boss skill-card HUD size changes, update
  `godot/scripts/stages/common/boss_skill_card_hud_spec.gd` and every
  stage boss skill-card renderer that consumes it. The current official
  Godot boss skill-card contract is Dalji's compact size: base pillar width
  `80`, card base `33.6x9.0`, min rect `24x10`, gap `2`, right margin `3`,
  and left-pillar Y margin `5`.
- If a future live project is moved outside the repo again, verify
  mirror/live hashes for every edited `.gd` file and every copied Dalji PNG.
