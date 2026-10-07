# Boss Sprite Runtime Contract

This document is the shared runtime vocabulary for boss sprite sheets in
환격전. It exists to keep asset names, gameplay events, and
Godot renderer keys from drifting apart while porting behavior from the
frozen Python/Pygame PingFighter reference.

Current development target: the repo-local Godot project under `godot/`.
The Python/Pygame runtime is reference-only unless the user explicitly asks
for original PingFighter source work.

Authority split:
- Asset generation, prompts, nukki, and sheet QA:
  `.claude/skills/sprite-generation/`.
- Godot runtime integration, performance, and gameplay verification:
  `AGENTS.md`.
- Godot module boundaries and current live-project rules:
  `docs/godot_port_architecture.md`.
- Per-boss accepted sheet notes:
  `docs/sprites/stage1_dalji.md` and future `docs/sprites/stageN_*.md`
  files.

## State Vocabulary

Use the gameplay meaning below when naming runtime keys or wiring event
handlers. Do not infer semantics from a historical variable name alone.

| Runtime state | Gameplay meaning | Normal asset | Trigger owner |
|---|---|---|---|
| `walk_left` | Boss moves left | `[name]_boss_walk_left.png` | movement/facing state |
| `walk_right` | Boss moves right | `[name]_boss_walk_right.png` | movement/facing state |
| `idle` | Boss is stationary and no higher-priority animation is active | `[name]_boss_idle.png` | renderer/animation idle timer |
| `attack` / `ball_contact` | Boss strikes or returns the ball | `[name]_boss_attack.png` | ball-contact prediction and/or paddle-bounce event |
| `dash` | Boss is in a dash/fast slide | `[name]_boss_dash.png` | dash timer/state |
| `turn` | Short facing-change accent | `[name]_boss_turn.png` | facing-edge state |
| `victory` | Boss won the round/game | `[name]_boss_victory.png` | match result flow |
| `defeat` | Boss lost the round/game | `[name]_boss_defeat.png` | match result flow |
| `stun` | Boss is incapacitated/electrocuted/frozen by a real stun source | `[name]_boss_stun.png` | stun timer/status effect |
| `skill:<id>` | Boss-specific skill animation | `[name]_boss_<id>.png` | skill timer/state |

## Hit vs Stun

`hit` is ambiguous and must be treated carefully:

- `boss_hit_sprite_sheet` in older Godot code is a compatibility key for
  **boss ball-contact attack**, meaning "the boss hit the ball."
- It must not be mapped to `[name]_boss_stun.png`.
- Real stun/electrocution must use a separate key/state such as
  `boss_stun_sheet`, `boss_stunned_timer`, or an explicit future Godot
  stun-state context.
- Paddle-bounce handlers should ask for `boss_attack_sheet` first. They
  may fall back to `boss_hit_sprite_sheet` only because older modules use
  that name for ball-contact animation.

Before signing off a boss sprite port, search the current Godot code and,
when doing parity work, the frozen Python reference for:

```text
boss_hit_sprite_sheet
boss_attack_sheet
boss_stun_sheet
boss_stunned_timer
```

Then confirm the ball-contact path selects attack and the stun path selects
stun. This is a required regression check, not a cosmetic naming cleanup.

## Priority Model

When a boss has the full sheet set, use this conceptual priority from
highest to lowest:

```text
defeat > victory > stun > dash > skill-specific > attack > turn > walk > idle
```

Notes:
- Game-end states always win.
- Stun wins over movement and normal attacks because the boss cannot act.
- Dash or boss-specific skill sheets may temporarily override attack if
  that is the shipped gameplay behavior for that boss.
- Attack should be aligned to the gameplay event. For contact strikes with
  visible prep, use a short anticipatory trigger so the impact frame lands
  near ball contact, with a ball-contact fallback when prediction misses.

## Godot Port Keying

Godot modules should prefer explicit texture keys:

| Key | Meaning |
|---|---|
| `boss_walk_left_sheet` | movement-left walk sheet |
| `boss_walk_right_sheet` | movement-right walk sheet |
| `boss_idle_sheet` | idle loop |
| `boss_attack_sheet` | ball-contact attack |
| `boss_victory_sheet` | boss win result animation |
| `boss_defeat_sheet` | boss loss result animation |
| `boss_stun_sheet` | real stun/electrocution loop |
| `boss_hit_sprite_sheet` | legacy compatibility alias for ball-contact attack only |

If a Godot port introduces a real stun renderer, it must read
`boss_stun_sheet` or a clearly named equivalent, not
`boss_hit_sprite_sheet`.

## High-Frame Boss Standard

User decision 2026-10-05: the current battle sheets of Oktoseonja v4
(`d2787c02b`), Hongryun v3 (`932038896`, loader fix `7f99f3f10`) and Yeonmyo
high-frame (`cb0ad4474`) are the boss standard. New bosses and boss redesigns
ship this set, and older 8-frame or realistic-proportion boss sets are
regenerated to it (first: floor 7 Mukseon, `docs/sprites/stage7_mukseon.md`;
then floor 6 Dolmuji, `docs/sprites/stage6_dolmuji.md`; then the tower event
bandit, `docs/sprites/tower_sanjeok.md`; then the Stage 1 Gaksital mask
dancer, `docs/sprites/stage1_gaksital.md`; then the Stage 1 Pododaejang
chief constable, `docs/sprites/stage1_pododaejang.md`).
The art rules (chibi proportions,
frontal one-step anchor pose, readable face, body size range) live in
`docs/art/art_direction.md` ("보스 캐릭터 기준"). The production recipe is §0
of `docs/boss_highframe_claude_directive_2026_09_27.md`.

Motion set (boss-specific cast sheets are added per skill):

| Motion | Playback | Notes |
|---|---|---|
| walk | renderer clock while moving, restarts when the boss stops | face and body keep facing the player; separate left/right sheets only when the art is directional |
| idle | breathing loop | starts and ends on the anchor pose |
| ball contact | `boss_hit_progress`, else the shared 8 steps plus an in-step clock | impact cell on the contact moment |
| skill cast | cast progress | release cell on the projectile or effect spawn |
| dash left / right | dash progress | one sheet per direction |
| turn | 0.44 s twirl after a facing change holds 0.08 s | skipped while dashing, casting or striking |
| stun | loop | X-shaped or swirl eyes, slack open mouth, wobble |
| score won | once, then a laugh loop | |
| score lost | once, ends standing | no sit-down per point |
| match lost (loot phase) | sit down after `SCOREBOARD_TOTAL_DURATION + 0.05`, then a sulk or cry loop | |
| continue portal | 8 cells of the laugh loop, 4x2 at 384 px | defeat-continue projection contract |

A boss whose victory sheet is not yet a portal declares that sheet's
`(columns, rows, frames)` in `BattleBossSpritePaths.CONTINUE_VICTORY_SHEET_GRIDS`;
the continue screen otherwise cuts the stage grid. None needs it today: Stage 1
Pododaejang's 3x3 jump did (the stage cut split his body down the middle) until
his 2026-10-08 redo shipped a 4x2 portal.

Packing and runtime:

- Frames come only from AutoSprite native RGBA (the turbo clip re-exported at
  its full frame count). The default 32-frame export is a 256-colour palette;
  `godot/tools/boss_sheet_color_gate.py` rejects it. Use every distinct frame
  of the chosen native range.
- One camera, one scale and one foot anchor for every cell of every motion
  (reference: 320 px cell = 512 px camera x 5/8). No per-cell recentering.
- Declare `(cols, rows, count)` per motion in the renderer `MOTION_GRIDS` and
  in the manifest. Never infer a grid from the texture size.
- Loops pick cells by cycle time, one-shots by progress. Do not change the
  shared counters (`boss_sprite_frame`, `boss_hit_frame`, `boss_result_frame`).
- Result clock: `boss_result_elapsed` when present, otherwise a renderer clock
  that restarts with each new result.
- Priority: defeat > victory > stun > dash > cast > ball contact > turn > walk
  > idle.
- Load with `ProjectResourceLoader.load_imported_texture`, never
  `load_texture` (it decodes the source PNG uncompressed in dev runs). Import
  as BPTC VRAM without mipmaps. Prewarm one texture per loading step on the
  owning boot or stage-entry path.
- Keep square sheets out of `boss_attack_sheet` / `boss_hit_sprite_sheet`:
  `_is_4x4_boss_attack_sheet` switches the shared contact clock.
- Check scoreboard clearance in a 1920x1080 capture. The head stays below the
  top scoreboard band in every pose.
- The victory highlight replay slices walk sheets with the shared 16-cell grid
  unless `victory_highlight_actor_resolver` has a resolver for the boss. Add
  one when the walk grid changes (`3dd960b15`).

## Verification Checklist

For every boss sprite runtime integration or Godot port:

- Asset paths resolve through the Godot runtime loader (`res://` plus
  `ProjectResourceLoader` where applicable). Use Python `resource_path()`
  only for explicit legacy-source work.
- Every sheet is sliced with its real grid/cell size; do not drop a new
  4x2 sheet onto an old slicer.
- Attack and stun are tested as separate events.
- Stable movement still uses walk sheets, not turn sheets.
- Runtime assets live in the repo-local Godot project. If a future external
  live project is introduced again, restore the mirror/hash-check workflow
  from `docs/godot_port_architecture.md`.
- A headless load check has proven the runtime can load the selected
  textures.
