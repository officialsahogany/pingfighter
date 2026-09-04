# EI-2 활주구슬 HUD 아틀라스 승격 기록

상태: **c02 아트 승인, EI-2 전용 런타임 승격 후보**.

- 기준 HEAD: `0bbf89f58d3730d577959b53b1c39f1a1adaf58b`
- 격리 브랜치: `codex/backlog-ei2-dash-orb-20260904`
- 생성기: Codex 내장 imagegen (`precise-object-edit`)
- 관제탑 승인: 2026-09-04
- EI-1 자산·배선은 이 후보에 포함하지 않는다.

## 승인 자산

- 생성 원본: `source/dash_orb_hud_state_atlas_imagegen_c02_source.png`
- 알파 정리본: `source/dash_orb_hud_state_atlas_imagegen_c02_alpha.png`
- 승인 후보: `candidate/dash_orb_hud_state_atlas_imagegen_c02_720x480.png`
- 110px 암색 필러 미리보기: `qa/dash_orb_hud_c02_110px_x2_dark_pillar_preview.png`
- 런타임: `godot/assets/sprites/orbs/dash_orb_hud_state_atlas_imagegen_v1.png`

## 명시적 자산 계약

| 항목 | 값 |
|---|---:|
| Grid | `3 x 2` |
| Frames | `6` |
| Cell | `240 x 240` |
| Atlas | `720 x 480` RGBA |
| Layout diameter | `110 px` (`ORB_RADIUS_BASE = 55.0`, unchanged) |
| Atlas draw diameter | `181 px` at base scale |
| Runtime visible diameter | `163.7..164.8 px` (legacy v3 frame: `164.2 px`) |

## EI-2 rev1 measured window and diameter contract

Measurements use the accepted runtime PNG bytes (SHA-256
`1A7E3153E9E7645E0D5A9ADF09328F9C4E092077DB1EA22819A38874AA9C18FE`).
The alpha bounds use alpha `> 2/255`. Every cell keeps radius 70px as the common
clear face before the coloured ring rise and has a peak at source radius
75..77px. The existing polygon glass highlight can extend beyond its nominal
radius, so runtime reserves a 5px source-space guard and uses 65px as the safe
content radius. This follows the rev1 direction to reduce the window radius
rather than split or rebake the approved cell.

| Cell | Alpha bbox | Clear face | Safe content | Inner-ring peak |
|---|---:|---:|---:|---:|
| Player ready | `217 x 220` | `70 px` | `65 px` | `76..77 px` |
| Player exhausted | `216 x 220` | `70 px` | `65 px` | `76..77 px` |
| Player blocked | `216 x 220` | `70 px` | `65 px` | `76..77 px` |
| Boss ready | `215 x 220` | `70 px` | `65 px` | `75..76 px` |
| Boss exhausted | `215 x 220` | `70 px` | `65 px` | `76..77 px` |
| Boss blocked | `214 x 220` | `70 px` | `65 px` | `75..76 px` |

The old v3 frame alpha bbox is `200 x 202` and its draw diameter is `196px`,
so its mean visible diameter is `164.2px`. Scaling the atlas cell to `181px`
compensates its transparent margin and yields a mean visible diameter of
`163.7..164.8px`. The guarded content radius is
`65 / 120 * (181 / 110) = 0.89129` times the unchanged layout radius; runtime
uses `STATE_ATLAS_INNER_WINDOW_RATIO` from
`pillar_dash_orb_body_renderer.gd` for liquid, dividers, glass, and bell
placement. The approved atlas bytes are not rebaked.

셀 매핑은 이미지 치수로 추론하지 않는다.

| 행 / 열 | 0: 충전 | 1: 소진 | 2: 차단 |
|---|---|---|---|
| 0: Player | 금·주황 충전 | 금·주황 소진 | 금·주황 감광 + X |
| 1: Boss | 자색 충전 | 자색 소진 | 자색 감광 + X |

아틀라스가 유효할 때 차단 셀이 X와 감광을 전담하며 기존 절차 tint를 겹치지
않는다. 텍스처 부재 또는 계약 치수 불일치 때만 기존 절차 body/frame/tint
폴백을 사용한다. 패들 상대 HUD 앵커와 `ORB_RADIUS_BASE`는 변경하지 않는다.

## 승인된 c02 편집 프롬프트

```text
Use case: precise-object-edit
Asset type: transparent 3x2 game HUD state atlas for 환격전 dash-orb chrome
Input image: Image 1 is the edit target and composition/style reference.
Primary request: Revise this exact six-orb atlas while preserving its 3 columns x 2 rows layout. Top row remains the player orange/cinnabar family; bottom row remains the boss violet/amethyst family. Columns remain READY, EXHAUSTED, BLOCKED from left to right.
Required changes only:
1) Make the BLOCKED state unmistakable: add one bold centered X-shaped lockout mark inside the circular inner face of both right-column orbs. The X must be readable instantly when the orb is displayed at 110px. Use two broad dark-charcoal diagonal bands with a restrained family-colored edge; do not let the X extend beyond the inner face or alter the outer circular silhouette.
2) Reduce the decorative outer ring thickness by roughly 35 percent in every cell and expand the usable circular inner face/gauge area accordingly.
State contrast: READY is brightest and energized; EXHAUSTED is clearly dimmer but has no X and no slash; BLOCKED is dimmest and has the X. Each of the three states must be distinguishable by shape as well as value.
Invariants: keep all six orb centers aligned to equal 3x2 cells; keep identical outer diameter and anchor; preserve circular silhouette; preserve the original Korean-fantasy lacquer/aged-brass/jewel material language; retain transparent background and generous transparent separation; no panel connecting the orbs.
Constraints: exactly six orbs, no text, no letters, no numbers, no icons beyond the X lockout mark, no characters, no gameplay screenshot, no watermark, no logo, no square backing plates, no cast shadows, no floor plane.
```
