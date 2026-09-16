# 산적 '화약탄 투척' 폭탄 아이콘 찌그러짐 + 폭발 범위 표시≠적용 수정 (SB-1, Claude 세션 지시문, 2026-09-16)

사용자 실플레이 10차: (1) ??? 노드 산적 전투에서 '화약탄 투척' 발동 시 폭탄(아이템 아이콘) 이 가로로 늘어난 듯 찌그러져
보인다. (2) 폭발 시 스턴+넉백이 화면에 표시된 범위와 다르게 적용된다.

## 격리 조항 (필수)

- 이 스킬의 파일은 **HEAD 에 없는 본 트리 미추적 WIP** 다(9/14 산적 폭탄 레인):
  `godot/scripts/tower_ascent/tower_sanjeok_bomb_state.gd`, `tower_sanjeok_bomb_fx_host.gd`, `tower_sanjeok_bomb_renderer.gd`
  (+ .uid). `tower_sanjeok_combat_state.gd`/`tower_sanjeok_skill_hud_renderer.gd`/`tower_sanjeok_combat_art.gd` 는 추적 파일이지만
  본 트리에서 더티(M). 따라서 묵현 레인과 같은 방식으로 한다: 격리 트리에 (a) 본 트리 사본 스냅샷 커밋(만진 파일 + 파스
  의존 파일, sha256 기록, 착지 대상 아님) → (b) 델타 커밋. 착지는 관제탑이 델타를 본 트리 워킹 사본에 오버레이한다.
- 격리 트리: `C:/codex_gate_trees/fb25_e3_fx_20260913`(WG-S1 착지 완료, 재사용 가능) 또는 `ember_top_hud_consolidation_20260911`.
  `read-tree -u`/checkout/reset/stash 금지. 브랜치 `claude/sanjeok-bomb-scale-20260916`. 본 트리(D:/main/bosspong) 편집 금지.
- 커밋 `-F <파일>`, 꼬리 `Co-Authored-By: Claude Opus 5 (1M context) <noreply@anthropic.com>`.

## 원인 (관제탑 진단, 읽기 전용)

`tower_sanjeok_bomb_fx_host.gd:44-58 sync()`:

```
position = context.get("game_offset", Vector2.ZERO)
var game_size: Vector2 = context.get("game_size", Vector2(760, 750))
scale = game_size / Vector2(760, 750)          # ← 비균일. 1334 풀블리드면 (1.755·s, s)
ScreenClip.apply_clip(layer.material, true, to_pixels * Vector2.ZERO, to_pixels * Vector2(760, 750))
```
그리고 `prepare()` 의 `clip.size = Vector2(760, 750)`. 전장이 1334 폭이면 호스트 전체가 가로 1.755배로 늘어난다. 그래서
(1) 폭탄 투사체(`active_item_throw_grenade_renderer.draw_grenades`, 42px 정사각)와 신관 링이 가로로 찌그러지고,
(2) 폭발 표시(`draw_explosion_zones`, 반지름 133 = 190×0.70)는 가로 1.755배 타원으로 보이는데 실제 판정
(`tower_sanjeok_bomb_state._explode :116`, `_player_center` 와 중심 거리 ≤ 133 원)은 원이라 "표시된 범위와 다르게" 맞는다.
760 창(레거시)에서는 scale=(s,s) 라 증상이 없다 → 풀블리드 착지(PW-9, 9/16) 뒤 드러난 GRT-045/046 부류.

## 계약 (씰이 문장 그대로 검증)

1. 호스트 변환은 균일: `position = game_offset`, `scale = Vector2.ONE * render_scale`(= game_size.y / 750, 또는 context
   `render_scale`). `clip.size = Vector2(width, 750)`, 스크린 클립 사각도 `(0,0)~(width,750)` (width = context["width"]).
   폭 변경(760↔1334) 시 sync 가 갱신한다(변경 시만 대입).
2. 폭탄 투사체·신관 링·폭발 존은 760 창과 1334 창에서 **같은 화면 종횡비(1:1)** 로 그려진다. 씰: 호스트 `scale.x == scale.y`
   (760·1334 두 폭), 클립 rect 폭 == width.
3. 폭발 판정 원(반지름 133, 중심 = 착탄점)과 표시 원(`explosion_zones[].radius`)은 같은 값이며 호스트 변환이 균일하므로
   화면에서도 일치한다. 씰: 원 경계 안(132)에서 스턴+넉백, 밖(134)에서 없음, 좌우·상하 4방향 대칭(가로만 넓어지는 옛 증상 부정).
4. 판정 시점: 현재 착탄 프레임 1회 중심거리 판정(플레이어 폭화탄과 동일). 결정 D1 — 폭발 지속(`GRENADE_EXPLOSION_DURATION_FRAMES`)
   동안 원에 들어오는 플레이어도 맞을지. 가정 = 현행 유지(1회). 바꾸면 존 dict 에 `hit_applied` 플래그로 1회 보장.
5. 스턴 1.2s·넉백(`FIRE_PADDLE_KNOCKBACK_VELOCITY`)·면역 게이트(`player_knockback_immunity`) 무변.

## 게이트

- 새 씰 `tests/tower_sanjeok_bomb_scale_smoke.gd`: 계약 1~3 + 반증 ≥2(비균일 scale 복귀 / 클립 760 고정) RED. 기존
  `tower_sanjeok_*` 씰 재실행(`tower_monkey_combat_smoke` 는 래퍼 타임아웃 기준선 별건).
- 경고 스캔 `-Paths`, 헤드리스, `git diff --check`, CI/pre-push 락스텝(새 씰은 레인 착지 때 동반 — 미추적 WIP 라 지금 CI 에
  넣으면 HEAD 에서 RED. CI 목록 줄은 델타에 포함하되 관제탑이 착지 시점을 판단).
- 실창 Vulkan 캡처: 1334x750(또는 2020x1246) 산적 노드 전투에서 폭탄 비행·폭발 각 1장, 폭발 원의 가로/세로 지름 비 1.00±0.03 을
  픽셀로 판정(옛 코드 1.755). 산적 노드 진입은 `tower_sanjeok_combat_state`/F5 디버그 경로 참고.
- 보고: 계약 행 대조표(파일:줄 + 씰 레그), 가정 D1, 스냅샷 sha256 표, 델타 패치 경로, 커밋 SHA.
