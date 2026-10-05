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

Floors 7 (Mukseon) and 6 (Dolmuji) were redrawn on 2026-10-05 as painted chibi high-frame sets under the
boss standard (`docs/art/art_direction.md` "보스 캐릭터 기준"). Their runtime contracts are now
`docs/sprites/stage7_mukseon.md` and `docs/sprites/stage6_dolmuji.md`; the 4x2 / 384 px rules below describe
the 2026-09-25 sets that floor 8 still uses.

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

## Names (5a5e7a39e)

Display names 돌무지 장군 / 묵선 / 우두옥졸 appear in the tower registry, scoreboard, serve banner, boss
skill panels and defeat settlement, with rows in all seven locales. The old-name rows stay so tower records
saved with the old names still translate. Floor 6 skills became 낙석, 돌방패, 돌담 and 천하대장군; floors 7
and 8 already had fitting names.

## Floor 6 stone visuals

`stage6_tetriser_stone_texture_cache.gd` bakes eleven fixed-seed fragments, one per step of the playfield
renderer prewarm chain: four stone cell variants, a guard slab, wall fieldstone, a cube face, crack light,
a soft glow, a dust puff and a ring. Draw paths only peek. The playfield renderer draws falling stones,
guard slabs, stone walls, dust debris and a light ring from them and tints each piece with a faint stone hue
taken from its old piece colour, so shapes stay distinguishable without neon. Giant stones glow with ember
light instead of an orange border. The central cube is a glowing stone: textured four-point faces lit from
the front top-left, crack light on the camera-facing faces, a warmer tint as the ball passes through, and a
soft gold zone ring in place of the blue line. The laser and Crystal Shield keep their fx hosts.
Seal: `stage6_dolmuji_stone_render_smoke` (headless legs plus a windowed pixel leg with a neon control patch).

## Floor 7 ink clones

The shadow clones, the escape decoy (formerly a hologram) and the escape and superspeed afterimages keep their
fx host and shaders, but they no longer tear, colour-split, scan, sweep, flicker or show interference noise:
the common uniform bundle carries zeros and no channel raises them again. Clone, decoy and escape bodies are
ink shadows with a crimson rim (the colour of 묵선's sash) and burn away from the top along a crimson edge;
golden clones stay gold. The renderer's code fallback uses the same ink and crimson palette. Seal:
`stage7_akamu_afterimage_hologram_fx_smoke` checks that the decoy carries zero tear, scan and split, an ink
tint and a crimson rim.

The Superspeed (극정호신) dash trail is a subtle dark-purple ink, not a golden additive light (user, 2026-10-05:
"too much, make it a subtle dark purple"; the original Python trail was a dark purple ghost too). The wake quad
and the time-axis ribbon use the MIX body shader with a dark-purple tint; the afterimage silhouettes are dark
purple with a soft violet rim; the motes are a few faint violet specks. Every layer sits on the boss body-centre
line from `stage7_akamu_geometry_state.body_center()`, and the wake and ribbon heads stay behind the body so
the ink never paints over 묵선. The streak fragment fades to zero on its top and bottom rows. Seal:
`stage7_akamu_superspeed_ink_trail_smoke` (production state and renderer path, 760 and 1334).

## Still to redesign

Boss skill cards (floors 6, 7 and 8), floor 6/8 pillar and floor 8 centre-field art, the neon trim lines in
the floor 7 background art, the floor 6 Crystal Shield crystals, the floor 7 wind aura (cyan) and cloud cast
circles (violet), and the legacy result-screen victory/defeat sheets.
