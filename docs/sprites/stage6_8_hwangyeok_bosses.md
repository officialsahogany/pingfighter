# Floors 6-8 — 환격전 boss redesign (돌무지 장군 · 묵선 · 우두옥졸)

Decided 2026-09-25: the user accepted concept C for each floor and the names below. Runtime variant ids,
module keys and file names of the stage scripts stay as compatibility identifiers (`tetriser`, `akamu_rigo`,
`minotaur`); only the art, the sheet paths and (in a later batch) the display names change.

| Floor | Runtime variant | New boss | Identity lock |
|---|---|---|---|
| 6 | `tetriser` | 돌무지 장군 (서낭당 돌탑 요괴) | stacked mossy stones, flat stone cap head with an amber eye slit, straw rope belts with muted five-colour strips and red peppers, stone-block arms and short legs |
| 7 | `akamu_rigo` | 묵선 (표창 흑의 자객) | black layered robe, crimson sash, black lower-face veil, black high ponytail with a long crimson ribbon, dark iron war fan |
| 8 | `minotaur` | 우두옥졸 (저승 소머리 옥졸) | dark ox head, curved horns, brass nose ring, small black cylindrical cap with red tassels, black vest over red sleeves, red rope belt, long spear |

## Runtime contract

- Sheets live in `godot/assets/sprites/bosses/stage6_dolmuji/`, `stage7_mukseon/`, `stage8_udu_okjol/`.
  The per-folder `*_assets_manifest.json` records the AutoSprite character, front pose, spritesheet ids,
  frame picks, the fixed transform and SHA-256 of every runtime PNG.
- Every sheet is 4x2, 8 frames, 384 px cells: the legacy 256 body cell plus a 64 px margin on each side.
  Body size and feet line match the old 256 cells; the margin keeps dust, rays, fan flicks and lunges from
  being clipped at the cell edge. Renderers draw the full cell into the body rect grown by 64/256 per side
  (1.5x, same centre) and clone/ghost consumers use only the inner 256 body region.
- One fixed scale/offset per boss (measured on idle frame 0) is applied to every frame of every state.
  Frames 0, 2, ..., 14 of the 16-frame AutoSprite clips are used. Alpha below 32 is cleared.
- Imports are VRAM compressed (high quality), no mipmaps.
- Dash sheets are one-shot lunges (stand, lunge, stand); while a dash lasts the renderer loops only the
  lunge frames (`DASH_LOOP_FRAMES` in each boss renderer).
- Floor 6 uses one direction-neutral walk (front stomp) and one dash (front lunge). Floors 7 and 8 use
  native left/right walk and dash sheets. Floor 8 left walk/dash were generated moving right from the
  mirrored front pose and mirrored back per cell, so the spear stays in the idle hand.
- Floor 8 had no stage runtime prewarm, so its boss renderer never loaded any sheet and always drew the code
  placeholder. `battle_boot_resource_prewarm_controller` now warms the floor 8 pillar background, actor,
  pillar scene and skill HUD, one module per loading step.
- The floor 7 prebattle video shows the old red-haired ninja, so it is off
  (`PREBATTLE_VIDEO_ENABLED := false`) until a 묵선 video exists; its lifecycle seal turns it back on with
  `debug_video_enabled_override`.

## Still to redesign

Display names and boss skill names, boss skill cards, floor 6/8 pillar and floor 8 centre-field art,
the floor 6 tetromino/cube and floor 7 shuriken/clone procedural visuals, and the legacy result-screen
victory/defeat sheets.
