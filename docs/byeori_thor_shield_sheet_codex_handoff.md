# 벼리 토르 실드 전투 시트 — Codex 인계 (2026-09-28)

작성: Claude (동작 설계·프롬프트·손 위치 기준표 계약). 생성·누끼·배치·임포트·경로 교체: Codex.
분업 근거: CLAUDE.md "Claude / Codex delivery split"(2026-09-04 사용자 결정), 이번 사용자 선택
"새 벼리 시트 제작(권장)".

## 1. 사용자 요구

> 토르쉴드를 활성화/비활성화할때 방패를 양팔 위로 번쩍 올렸다가, 다시 접을때랑, 토르쉴드를
> 활성화했을 때 타격판정이 변경되는점. 그런것들이 모두 유기적으로 자연스럽게 연결되면서
> 스프라이트 시트들과도 조화를 이루어야해 (2026-09-27)

현재 전투 시트는 모두 옛 메이드풍 코하쿠(갈색 머리)이고, 토르 실드 시트
(`blacksmith_thor_shield_overhead_autosprite_v3_hybrid_4x4_160_clean.png`)는 **한 팔**로 방패를 드는
16프레임뿐이다. 새 시트는 승인된 새 벼리 디자인으로 만든다.

## 2. 이미 착지된 런타임 (이 문서와 같은 커밋)

- 원본 PingFighter 토르 실드 규칙 이식: ↑ 펼치기·접기 0.7초(원본 선형 진행, 앞 45% 들어올림·35%부터
  판 펼침), 가드 이동 25%, 가드 중 반대 입력은 보통 감속으로 멈춘 뒤 반전, 스윙은 공격키를 누르고
  있기만 해도 발동(원본 `space_pressed_raw`), 스윙 입력 10프레임 버퍼, 스윙 흐름 1.55초
  (준비 0.5초 동안 약 34px 뒷걸음 → 돌진 0.2초 → 미끄러짐 → 후딜 0.5초, 원본 총 이동 237.5px),
  흐름 중 재스윙·접기 금지.
- 가드 중(펼치는 중·펼침·접는 중) 공 판정은 방패 판정으로 **교체**된다. 패들 몸통은 따로 맞지 않는다.
- 스윙 연출: 준비 단계에 누른 방향 반대로 당겼다가 누른 쪽으로 쓸어 넘기는 한 곡선, 끝나면 가드 자세로
  서서히 복귀.
- 가드 중에는 타격 동작(공이 다가올 때 미리 시작 + 접촉 순간)이 시작되지 않고, 렌더러는 가드 시트를
  타격 시트보다 우선한다(원본도 우산 자세가 타격 그리기보다 먼저).
- 토르 실드 판은 시트 속 **칠한 방패** 위에서 시작해 펴질수록 가드 자리로 옮겨 간다. 프레임별 칠한 방패
  위치는 `godot/scripts/characters/blacksmith_thor_shield_state.gd`의 `DEPLOY_SHEET_POSE_PROFILES`
  (시트 경로 키, 160px 칸 좌표)가 가진다. 판정도 같은 계산을 따른다.
- QA 도구: `godot/tools/run_blacksmith_thor_shield_pose_capture.ps1`
  (제품 렌더러로 들기·가드·스윙·접기 12장면을 그리고 판정 사각형 표시, 창 모드 Vulkan).

## 3. 새 시트가 맞춰야 할 런타임 계약

| 항목 | 값 |
|---|---|
| 칸 | 160×160, 4×4=16칸, 좌→우·위→아래 |
| 게임 표시 | 128×128(패들 배율 곱), 스프라이트 바닥 = 패들 바닥 + 12px |
| 시점 | 뒷모습(플레이어가 화면 위쪽 보스를 향함), 기존 벼리 전투 시트와 같은 시점 |
| 들기 시트 재생 | 표시 프레임 = round(펼침 비율 × 15), 펼침 0.7초 선형. 접기는 같은 프레임 역재생 |
| 들어올림 / 판 펼침 | 비율 0~0.45(프레임 0~7)에 방패가 머리 위로, 0.35~1.0(프레임 5~15)에 판이 펼쳐짐 |
| 가드·스윙 중 몸 | 마지막 프레임(15)을 유지. 2차 시트가 오기 전까지 스윙 중에도 15 |
| 칠한 방패 | 모든 프레임에 벼리 방패를 그린다. 런타임 판이 그 위에서 자라난다 |
| 기준표 | 수락된 들기 시트마다 프레임별 칠한 방패 중심(칸 px) 16개를 측정해 등록. 머리 위 최종 방패가 기존 가드 자리와 다르면 선택 키 `guard_seat`(칸 px)로 지정 |

가드 판정 높이(가드 판 중심 ≈ 패들 윗변 − 76px)는 게임 감각 값이다. `guard_seat`를 지정하면 이 높이가
±10px 안에 들어오게 그림을 맞추거나 사용자에게 먼저 묻는다.

## 4. 시트 목록

전투 중 디자인이 섞이지 않도록 **평상시 쓰는 시트는 한 번에 교체**한다.

필수(1차, 동시 교체 세트):
1. 대기(뒷모습) 4×2 8f — 새 디자인 스케일·정체성 기준. 왼손 방패(평소 크기), 오른손 등롱 망치.
2. 걷기 좌/우 4×2 — 기존 `blacksmith_sprint_dash_*_25deg` 규약.
3. 대쉬(슬라이드 태클) 좌/우 4×2 — 기존 `blacksmith_dash_slide_tackle_rear_*_hold_v4` 규약.
4. 타격 좌(방패 밀치기)/우(망치 내려찍기) 4×4 16f — 기존 `blacksmith_attack_*_v2/v4_16f` 규약·임팩트 프레임.
5. **토르 실드 들기 4×4 16f**(아래 5절).
6. **토르 실드 판 텍스처** 512×192 투명 PNG — 벼리 방패 디자인 언어(청록 칠, 금테, 가운데 파란 삼태극)의
   넓은 가로 판. 알파 bbox를 기록한다(런타임 `INTEGRATED_STRETCH_VISIBLE_HEIGHT_RATIO` = 보이는 높이/192).

2차(선택, 런타임 분기 추가 필요):
7. 가드 걷기 좌/우 4×2 — 방패를 머리 위로 든 채 25% 속도로 게걸음.
8. 스윙 좌/우 4×4 16f — 0~7 준비(허리를 비틀어 반대쪽으로 당기며 뒤로 반 걸음), 8~15 휘두름(누른 쪽으로
   몸을 틀며 돌진). 런타임 프레임 = floor(스윙 진행도 × 15).
9. 승리·패배 49f — 기존 `blacksmith_victory/defeat_rear_autosprite_v1_49f_7x7` 규약.

## 5. 토르 실드 들기 16f 동작 설계 ("양팔로 번쩍")

| 프레임 | 동작 |
|---|---|
| 0 | 대기 0프레임과 같은 자세(대기에서 끊김 없이 진입) |
| 1–2 | 예비 동작: 무릎을 살짝 굽히고 방패 팔을 몸 쪽으로 당긴다 |
| 3–6 | 양팔이 올라간다: 왼팔이 방패를 옆에서 어깨 위로 들어 올리고, 망치를 쥔 오른손도 올라와 망치 자루로 방패 오른쪽 가장자리를 받친다 |
| 7–9 | 번쩍: 양팔을 쭉 뻗어 방패를 머리 위에 **수평**으로, 머리 중심 위에 올린다(망치 자루가 방패 밑을 가로질러 받침) |
| 10–12 | 살짝 넘쳤다 자리 잡기: 2~3px 더 올랐다가 내려앉고 무릎을 다시 조금 굽힌다 |
| 13–15 | 유지: 가드 자세. 15가 가드·스윙 동안 계속 쓰이므로 흔들림 없이 안정적으로 |

- 머리 위 방패(7~15)는 머리 위로 들어도 머리 윗부분이 가려지지 않게 머리 위쪽에 둔다.
- 방패·망치·몸통 크기는 대기 시트와 같다(스킬 8.1 스케일 잠금). 칸 가장자리에 닿지 않게 여백을 둔다.

## 6. AutoSprite 프롬프트 (들기 시트)

```text
Stylized hand-painted 2D game art for a Korean Joseon folklore fantasy world.
Soft painterly texture with slight watercolor-like softness, large color masses,
simple light and shadow shapes, softly blended shading, clean readable silhouettes,
restrained decorative curves and simplified detail. Gameplay readability first.
Muted natural colors with controlled warm gold and teal accents.
No photoreal textures, plastic 3D gloss, neon rims, harsh cell shading, dense microdetail.

Character: Byeori, the young blacksmith girl from the approved reference — black hair in a long
braid with a teal headband, teal and white layered outfit with gold trim, a hexagonal lantern
hammer in her right hand, a teal-and-gold kite shield with a blue triskelion emblem on her left arm.
Same face, hair, outfit, hammer, and shield design in every frame.

View: seen from BEHIND (her back to the camera, facing up the screen), small chibi battle sprite,
same body size, baseline, and proportions as her idle sheet. Head, torso, and pelvis stay the same size
in all frames.

Create exactly 16 equal cells arranged in a 4x4 sprite sheet, read left-to-right and top-to-bottom,
one continuous motion: she lifts her shield overhead with BOTH arms.
Frames 1-3: idle stance, then a small anticipation dip, shield arm tucked in.
Frames 4-7: both arms rise; the left arm raises the shield past her shoulder while her right hand,
still holding the hammer, comes up and braces the shield's right rim with the hammer shaft.
Frames 8-10: arms fully extended, the shield held flat and level high above the center of her head.
Frames 11-13: a small overshoot upward, then settle, knees slightly bent.
Frames 14-16: steady hold of the overhead guard pose, nearly identical frames.
Leave generous transparent or flat chroma-key margin on all four sides of every cell.
No part of the shield, hammer, hair, or body may touch or cross any cell edge.
```

## 7. 완료 조건 (전부 충족해야 끝)

1. 4절 1차 세트를 AutoSprite로 생성하고 원본과 누끼본을 버전 파일명으로 보존한다. 모든 칸을 게임 크기로
   확대해 가장자리 잘림·스케일 흔들림·중심 흔들림이 없음을 확인한다.
2. 비교 보드(옛 코하쿠 대 새 벼리, 게임 크기)를 만들어 미리보기 폴더를 탐색기로 열고 **사용자 수락을 받은
   뒤에만** 승격한다.
3. 수락된 PNG를 `godot/assets/sprites/characters/blacksmith/`에 배치하고(에디터 포커스 재임포트, 헤드리스
   import 금지), `battle_blacksmith_sprite_paths.gd` 경로 상수와 프리웜 스펙을 새 파일로 바꾼다.
   옛 파일은 지우지 않는다.
4. 새 들기 시트의 프레임별 칠한 방패 중심 16개를 측정(측정 스크립트·근거 첨부)해
   `DEPLOY_SHEET_POSE_PROFILES`에 **새 경로 행을 추가**한다(옛 행 유지). 판 텍스처 알파 bbox가 바뀌면
   `INTEGRATED_STRETCH_VISIBLE_HEIGHT_RATIO`도 갱신한다.
5. `run_blacksmith_thor_shield_pose_capture.ps1` 캡처에서 12장면 모두 판이 칠한 방패 위에서 시작해
   가드 자리로 이어지고, 판정(빨강)이 판을 따르는지 확인해 캡처를 첨부한다.
6. `blacksmith_thor_shield_runtime_smoke`, `blacksmith_player_sprite_port_smoke`,
   `character_swap_texture_reload_smoke` GREEN(종단선 포함), 경고 스캔, 헤드리스 로드, `git diff --check`.
7. 격리 브랜치에 커밋해 SHA를 보고한다. 본 트리는 편집하지 않고, 착지는 관제탑(Claude)이 한다.

막히면 분류(A 생성 품질 / B 정체성 / C 런타임 / D 환경 / E 사용자 결정)해 기록하고 다음 항목으로 넘어간다.
기록된 막힘은 끝난 항목으로 친다.

## 8. 승격 기록 (2026-09-28, 사용자 수락)

- 수락: 사용자 "수락, 전부 승격". Codex 후보 `172154f96`(대기·걷기·대쉬·타격 7장 + 판)과 들기 v8
  `00e0632b6`(1~6칸 새 동작, 0·7~15칸은 v7 픽셀 그대로). 원본과 측정 근거는 Codex 브랜치
  `codex/byeori-thor-sheets-20260928`의 `art_sources/byeori_battle_20260928/`에 있다.
- 배치(`godot/assets/sprites/characters/blacksmith/`, 옛 파일은 지우지 않음):
  `byeori_idle_v2_4x2_160_clean.png`, `byeori_walk_left_dense_4x2_160_clean.png`,
  `byeori_walk_right_dense_4x2_160_clean.png`, `byeori_dash_left_v1_4x2_160_clean.png`,
  `byeori_dash_right_v1_4x2_160_clean.png`, `byeori_attack_left_v3_4x4_160_clean.png`,
  `byeori_attack_right_v3_4x4_160_clean.png`, `byeori_deploy_v8_4x4_160_clean.png`,
  `byeori_thor_plate_autosprite_v1_512x192_clean.png`. 승리·패배 49f는 2026-10-04에 교체했다(9절).
- 기준표: `DEPLOY_SHEET_POSE_PROFILES`에 v8 행을 추가했다(옛 행 유지). 새 선택 키 `shield_tilts`
  (프레임별 도, 오른쪽 끝이 올라가면 양수)로 접힌 판이 칠한 방패의 기울기를 따른다. 키가 없는 시트는
  예전처럼 고정 75도다. `guard_seat`는 두지 않았다: v8 15칸의 칠한 방패 중심은 패들 윗변 −40px로
  옛 시트와 같은 높이이고, 판은 기존 가드 자리(패들 윗변 −76px)로 옮겨 가 판 아랫단이 칠한 방패 위에 얹힌다.
- 대쉬: 새 대쉬 시트는 앞 칸이 선 자세라, 공용 걷기 시계로 반복하면 대쉬 도중 서 있는 자세가 깜빡인다.
  벼리도 "시작 → 홀드" 계약(0→7, 대쉬 시간의 40% 안에 홀드)에 넣어 후딜에는 선 자세로 되감긴다
  (`stage1_player_sprite_renderer.gd`).
- 판 텍스처의 보이는 높이는 옛 판과 같은 132/192라 `INTEGRATED_STRETCH_VISIBLE_HEIGHT_RATIO`는 그대로다.
- 몸 여백 표 `player_sprite_body_insets.gd`를 재생성했고(벼리 행만 바뀜), 생성기 건너뛰기 목록의 판 경로를 바꿨다.

## 9. 승리·패배 승격 기록 (2026-10-04, 사용자 수락)

- 수락: 사용자 "승리·패배 수락, 스턴은 정리 후". Codex 후보 `d2e8d9ad6`(브랜치
  `codex/byeori-results-stun-20260928`, `art_sources/byeori_results_20260928/`).
- 배치: `byeori_victory_v1_49f_7x7_160_clean.png`, `byeori_defeat_v1_49f_7x7_160_clean.png`
  (옛 코하쿠 파일 유지). 49f·7열 계약과 칸 크기는 그대로다.
- 재생: 승리는 20ms 간격으로 49칸을 돌고 끝칸(선 자세)을 유지한다. 패배는 점수 하나를 잃을 때
  (일반 점수판 경로) 0~15칸만 쓰므로 선 자세이고, 판이 끝날 때(`defeat_continue_revival_beat_state`)
  90ms 간격 49칸을 돌아 17칸부터 주저앉는다.
- 스턴 8f는 별 뒤 회색 얼룩을 정리한 stun_v2(`b07c1fc27`, 알파만 2,288픽셀 0, RGB 무변경)로 들어왔다.
  `byeori_stun_v2_8f_4x2_160_clean.png`, 80ms×8 반복. 문맥 빌더의 `blacksmith_stun_sheet_active`
  (스턴 중이고 토르 실드를 펼치지 않았고 승패 화면이 아님) 하나로 렌더러가 고른다. 시트 속 별은 게임
  크기에서 점처럼 작아 공용 스턴 별 오버레이는 다른 캐릭터처럼 그대로 둔다. 실드를 펼친 채 스턴되면 가드 자세가 이긴다.

## 10. 펼친 판 크기 변경 (2026-10-04, 사용자 요청)

- 요청: "토르쉴드 활성화시 좀더 방패가 세로길이가 짧고 가로길이가 좀더 넓직하게(타격면적도 실제로 더 늘어나게)".
- 펼친 판 310×122(보이는 310×84) → 420×100(보이는 420×68.8): 가로 +35%(양쪽 55px씩), 세로 −18%, 판정 면적 +11%.
  판정 사각형은 같은 계산에서 나오므로 그림과 판정이 함께 바뀐다. 판 중심 높이(패들 윗변 −76px)는 그대로다.
- 판 그림은 5조각으로 그린다: 양끝 장식(0~144px)과 가운데 삼태극(184~328px)은 그림 비율을 지키고 민무늬 띠
  (144~184px, 328~368px)만 늘어나 문양이 찌그러지지 않는다. 판 그림을 바꾸면 이 경계를 다시 재야 한다.
