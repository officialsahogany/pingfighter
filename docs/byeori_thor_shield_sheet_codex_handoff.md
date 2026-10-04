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

## 11. 무제한 토르 실드와 가드 중 활주 금지 (2026-10-04, 사용자 요청)

- 요청: "토르쉴드를 활성화 한상태에서는 활주를 사용할 수 없음", "원본은 토르쉴드 게이지가 있고 토르쉴드활성화도중
  공에 1번맞을때마다 게이지가 1개씩 줄어들고 게이지가없으면 자동으로 토르쉴드가 비활성화가 되는데 환격전에서는
  그런게이지가 없고 무제한으로 토르쉴드를 사용할 수 있게 해줘".
- 무제한: 원본은 내구도 5칸이 있어 보스 공을 막을 때마다(0.5초 간격, 플레이어가 마지막으로 친 공은 제외) 1칸씩
  줄고, 0이 되면 강제로 접히고, 접힌 채 6초마다 1칸 회복하기 전에는 펼치기를 거부했다. 환격전은 이 게이지를 두지
  않는다. 막기 반응(효과음, 충격 맥동, 넉백 억제, 기력 +60)은 그대로이고 0.5초 간격 섬광은 맞은 느낌으로만 남는다.
  `umbrella_gauge`는 소유자 필드와 탑 체크포인트 호환용으로 늘 5에 고정된다. 옛 체크포인트가 낮은 값을 되살려도
  다음 틱에 5로 돌아가 판에 금이 그려지지 않는다.
- 활주 금지: 원본은 실드를 펼치는 순간부터 접기가 끝날 때까지 `down_pressed`를 지워(`umbrella_lock_active`,
  `umbrella_action_block`) S+방향 활주가 서지 않는다. 벼리 컨트롤러는 실드가 올라와 있는 동안(`blocks_dash()`,
  펼치는 중·가드·스윙·접는 중) 공용 컨트롤러에 넘기는 활주 입력 통로(`dash_input_reader`)만 막힌 리더로 바꾼다.
  호출자 deps는 건드리지 않고 그 호출용 얕은 사본에만 넣는다. 스윙(공격+방향)은 그대로 된다. 센서 자동 활주는 이미
  실드 상태에서 막혀 있다(`is_sensor_umbrella_blocked`). 접기가 끝난 프레임부터는 누르고 있던 S+방향으로 바로
  활주한다(원본과 같음).

## 12. 가드 걷기 시트 요청 (2026-10-04, Codex 생성 대기)

- 요청: "토르쉴드를 활성화 한상태에서 벼리의 이동시트가 없음 (벼리는 가만히있는데 움직이는게 어색함) 무거운 방패를
  위로 짊어진상태에서 천천히 걸음을 옮기는 시트가 필요함".
- 지금: 가드 중에는 25% 속도로 움직이는데 몸은 들기 v8 15칸 한 장이라 선 채로 미끄러진다.
- 만들 것(4절 7번): `byeori_guard_walk_left_v1_4x2_160_clean.png`, `byeori_guard_walk_right_v1_4x2_160_clean.png`.
  각 4×2 8칸, 160×160 칸, 좌에서 우·위에서 아래 순서, 7칸에서 0칸으로 끊김 없이 이어지는 반복.
- 동작: 뒷모습. 무거운 방패를 양팔로 머리 위에 수평으로 받친 채(망치 자루가 방패 오른쪽 가장자리 밑을 받침, 들기
  v8 13~15칸과 같은 손·방패 자세) 무릎을 굽히고 무겁고 느리게 게걸음한다. 8칸에 두 걸음: 가는 쪽 발을 옆으로
  내딛고 반대 발을 끌어 붙이며, 몸무게가 딛는 발 쪽으로 살짝 실린다. 왼쪽 시트는 화면 왼쪽으로, 오른쪽 시트는
  화면 오른쪽으로 간다. 좌우 반전으로 만들지 않는다(망치는 늘 오른손, 방패는 왼팔).
- 고정 계약(런타임 판이 칠한 방패 위 가드 자리에 그려지므로, 칠한 방패가 흔들리면 판과 손이 떨어진다):
  - 모든 칸의 칠한 방패 중심이 들기 v8 15칸과 같은 칸 좌표 (67, 32.5)에서 ±2px, 기울기 1.3°에서 ±3°.
  - 몸 크기와 발 기준선은 `byeori_idle_v2`와 같다(발 알파 아랫줄 ±1px). 몸이 위아래로 출렁이는 폭은 2px 이하.
  - 칸 가장자리에 아무것도 닿지 않는다. 얼굴, 검은 땋은 머리, 청록 머리띠, 옷, 등롱 망치, 방패는 기존 벼리와 같다.
- 기준 그림: 들기 v8 15칸(정체성·자세·크기)과 `byeori_walk_left/right_dense`(발 박자). 화풍은
  `docs/art/art_direction.md`. 6절 프롬프트의 화풍·인물·시점 문단을 그대로 쓰고 동작 문단만 아래로 바꾼다
  (오른쪽 시트는 LEFT를 RIGHT로).

```text
Create exactly 8 equal cells arranged in a 4x2 sprite sheet, read left-to-right and top-to-bottom,
one seamless looping walk cycle seen from BEHIND: she sidesteps slowly to the LEFT of the screen
while holding her heavy shield flat and level high above her head with BOTH arms, the hammer shaft
in her right hand bracing the shield's right rim from below, the same overhead guard pose as the last
frame of her shield-lift sheet. Heavy, deliberate steps with knees bent: the leading foot steps out
sideways, the trailing foot drags in, two steps per loop, her weight shifting onto the stepping foot.
The shield and both hands stay at the same height and position in every frame; only the legs, hips,
and the hem of her clothes move.
Leave generous flat chroma-key margin on all four sides of every cell.
No part of the shield, hammer, hair, or body may touch or cross any cell edge.
```

### 12.1 완료 조건 (전부 충족해야 끝)

1. 두 시트를 생성하고 원본(크로마)과 누끼본을 버전 파일명으로 격리 브랜치의
   `art_sources/byeori_guard_walk_20261004/`에 보존한다(이 폴더는 exclude 대상이라 `git add -f`).
2. 칸마다 칠한 방패 중심·기울기, 발 알파 아랫줄, 몸 알파 상자를 재는 스크립트와 표를 같은 폴더에 남긴다.
   고정 계약을 벗어나는 칸이 있으면 다시 만든다.
3. 게임 크기(128px) 비교 보드: 실제 전투 배경 위에 들기 v8 15칸(가드 정지)과 가드 걷기 좌·우 8칸을 나란히 두고,
   가드 자리(패들 윗변 −76px)에 판(`byeori_thor_plate_autosprite_v1_512x192_clean.png`, 420×100 그리기)을 합성한
   줄도 둔다. 미리보기 폴더를 탐색기로 연다.
4. 사용자 수락 전에는 `godot/` 아래에 배치하지 않는다. 격리 브랜치에 커밋해 SHA를 보고하고 본 트리는 편집하지
   않는다. 수락 뒤 배치, 런타임 분기(가드 중 움직일 때만 이 시트, 멈추면 15칸), 착지는 관제탑이 한다.

막히면 분류(A 생성 품질 / B 정체성 / C 런타임 / D 환경 / E 사용자 결정)해 기록하고 다음 항목으로 넘어간다.
기록된 막힘은 끝난 항목으로 친다.

### 12.2 검토 결과와 다시 요청 (2026-10-04, 사용자 "오른쪽만 다시 + 테두리 정리")

검토 대상은 Codex `2902a59a1`(브랜치 `codex/byeori-guard-walk-20261004`)이다. 12절 고정 계약은 16칸 모두 통과했고
관제탑 독립 재측정도 같다: 상체(방패·팔·머리)는 들기 v8 15칸과 1~2px 차이라 가드 정지와 걷기 사이 전환이 튀지 않고,
발 알파>80 아랫줄은 152~153, 칸 가장자리에 닿는 칸이 없다.

- 왼쪽 v1 모양 수락: 무릎을 굽혀 낮고 넓게 섰다가 뒷발을 끌어 모으는 묵직한 게걸음이 요청과 맞다.
- 오른쪽 v1 모양 기각: 다리를 곧게 편 A자로 벌렸다 모아 왼쪽과 걸음 느낌이 다르다. 가드 중에는 좌우를 계속 오가므로
  바로 티가 난다. 측정: 다리 띠(칸 y 108~159)에서 알파>80 픽셀 평균 x를 반올림한 열의 알파>80 마지막 행(치마 가운데
  아래 끝)이 왼쪽 v1은 모은 칸 129, 넓은 칸(2·6칸) 135로 6px 내려가는데, 오른쪽 v1은 모든 칸이 127~129다.
- 테두리: 두 시트 모두 반투명 가장자리에 자홍 크로마(원본 키 약 (247, 1, 253))가 섞여 어두운 바닥에서 연보라 테두리가
  보인다. 반투명 픽셀(0<알파<255)의 평균 자홍 초과 (R+B)/2−G 가 14.3·14.6으로, 승격된 들기 v8(1.7)·걷기 dense(−0.3)보다
  높다. 불투명 경계 픽셀은 1.7~2.1로 정상이다.

다시 할 것:

1. 오른쪽 v2(새 생성): 왼쪽 v1의 다리 동작을 거울로 옮긴 박자와 자세. 0칸 모음(가드 정지와 같은 다리), 1칸 오른발을
   무릎 굽혀 오른쪽으로 내딛음, 2칸 무릎을 굽힌 낮고 넓은 자세(엉덩이가 내려감), 3칸 몸이 오른발 위로 옮겨 가고 왼발이
   왼쪽에 남아 끌려 옴, 4칸 모음, 5~7칸 반복. 발은 바닥에 붙어 미끄러지듯 움직이고 높이 들기·차기·잔상·발밑 효과는 없다.
   좌우 반전, 다리 붙여넣기, 부위 워핑은 하지 않는다. 12절 고정 계약은 그대로다.
   - 자체 검사: 위 측정으로 넓게 선 칸(2·6칸)의 치마 가운데 아래 끝이 모은 칸(0·4칸)보다 4px 이상 낮다. 다리 띠 알파>80
     가로 범위가 1칸에서 오른쪽으로, 3칸에서 왼쪽으로 넓어진다(왼쪽 v1의 거울: 1칸 53~96으로 왼쪽, 3칸 58~115로 오른쪽).
   - 참고: 왼쪽 v1은 `sequence_retry/left` 문구로 나왔다. 같은 문구의 오른쪽판(`right_sequence_v3`)은 발을 높이 들고
     잔상이 생겼고, "No squats"를 넣은 재시도(`right_grounded_v4`)는 다리를 편 A자가 됐다. 무릎을 굽힌 낮은 자세와 발이
     바닥에 붙어 있음을 명시하고 쪼그리기 금지 문구는 빼라.
2. 테두리 정리(왼쪽 v1 모양, 오른쪽 v2 둘 다): 반투명 픽셀(0<알파<255)의 RGB만 고친다. 알파 채널과 불투명 픽셀은 바이트
   그대로다. 방법은 자유(예: 키 색 분리 F=(C−(1−α)K)/α, 알파가 낮아 불안정한 픽셀은 가장 가까운 불투명 픽셀 색).
   기준: 반투명 픽셀 평균 자홍 초과 3 이하, 알파>10 이면서 R>G+25 이고 B>G+25 인 픽셀 0개, 밝은(#ECECE6)·어두운
   (#181E22) 배경 4배 확대와 실제 바닥 위 4K 화면 크기(칸 160px을 약 368px로)에서 연보라 테두리가 보이지 않는다.
3. 파일: `byeori_guard_walk_left_v2_4x2_160_clean.png`(왼쪽 v1 모양 + 테두리 정리),
   `byeori_guard_walk_right_v2_4x2_160_clean.png`(새 오른쪽 + 테두리 정리). v1 파일은 지우지 않는다.

#### 12.2.1 완료 조건 (전부 충족해야 끝)

1. 12.1의 1~3과 같은 산출(원본, 누끼본, 측정표와 스크립트, 비교 보드)에 4K 화면 크기 반복 GIF(왼쪽 v2, 가드 정지,
   오른쪽 v2를 나란히, 칸당 200ms)를 더한다.
2. 위 자체 검사 수치(치마 가운데 아래 끝, 다리 띠 가로 범위, 반투명 자홍 초과, 보라 픽셀 수, 알파·불투명 바이트 비교)를
   표로 남긴다.
3. 같은 브랜치 `codex/byeori-guard-walk-20261004`에 이어서 커밋해 SHA를 보고한다. 본 트리는 편집하지 않고, 사용자 수락
   전에는 `godot/` 아래에 배치하지 않는다. 수락 뒤 배치, 런타임 분기, 착지는 관제탑이 한다.

막히면 분류(A 생성 품질 / B 정체성 / C 런타임 / D 환경 / E 사용자 결정)해 기록하고 다음 항목으로 넘어간다.
기록된 막힘은 끝난 항목으로 친다.

### 12.3 승격 기록 (2026-10-04, 사용자 수락 "수락, 승격·연결")

- 수락 후보: Codex `fdde4576f`(브랜치 `codex/byeori-guard-walk-20261004`, `art_sources/byeori_guard_walk_20261004/`과
  `v2/`). 왼쪽은 v1 모양에 반투명 테두리 색만 정리한 v2, 오른쪽은 새로 만든 v2(원본 `right_v2_c` 0·11·13·15·24·35·37·39칸,
  넓은 자세 하강 4px·가장 깊은 3·7칸 6px). 관제탑 재검: 정리 범위는 반투명 픽셀 RGB 뿐(알파·불투명·투명 바이트 동일),
  반투명 자홍 초과 1.08·1.54, 보라 픽셀 0.
- 배치(`godot/assets/sprites/characters/blacksmith/`): `byeori_guard_walk_left_v2_4x2_160_clean.png`,
  `byeori_guard_walk_right_v2_4x2_160_clean.png`. 에디터 포커스 임포트, 형제 시트와 같은 무손실·밉맵 없음.
- 연결: 경로 `BLACKSMITH_PLAYER_GUARD_WALK_LEFT/RIGHT_SHEET_PATH`, `battle_resources` 벼리 텍스처 목록(부팅·전환 프리웜과
  동기 로드가 같은 목록). 문맥 빌더 `blacksmith_guard_walk_ready` = 실드를 다 펼침(`blacksmith_umbrella_deployed`)이고 접는
  중·스윙 중이 아니며 두 시트가 있음. 렌더러는 들기 분기 안에서 `player_move_active` 이고 준비됐으면 이동 방향 시트를 그리고,
  칸은 일반 걷기 거리계 `player_sprite_frame`(칸당 18px, 가드 25% 속도에서 약 0.2초)로 8칸 반복한다. 멈추면 들기 15칸.
  덧그림 동작 id 는 `thor_shield_walk`(앵커 없음, 들기 칸 번호와 섞이지 않음).
- 몸 여백 표 `player_sprite_body_insets.gd`: 생성기를 다시 돌려 두 시트 행만 넣었다.

## 13. 스윙 판정 = 기울어진 판 그대로 (2026-10-04, 사용자 지적)

- 지적: "토르쉴드펼쳤을땐 괜찮은데, 스윙으로 휘두를때 타격범위가 급 커짐".
- 원인: 공 판정이 기울어진 판을 감싸는 축 정렬 상자(AABB)였다. 판이 420px 로 길어서 스윙 때 64°까지 기울면 상자가
  약 289×463px 로 부풀어, 판 위아래 빈 모서리에서도 공이 맞고 공이 그 상자 꼭대기로 옮겨졌다. 펼친 가드(기울기 0)는
  상자가 곧 판이라 문제가 없었다.
- 고침: 실드 상태가 그림과 같은 회전 상자(중심, 긴 축, 반길이·보이는 반두께)를 함께 내보내고
  (`blacksmith_thor_shield_box_*`), 공 감지기는 AABB 를 1차 거름망으로만 쓰고 공 사각형과 회전 상자를 분리축으로
  판정한다. 맞으면 공을 그 x 에서의 실제 판 윗면 위에 놓는다(맞은 사각형의 윗변 = 판 윗면). 판이 평평하면 결과가
  예전과 바이트까지 같다. 판 그림의 보이는 띠(192px 중 30~162행)는 가운데라 상자 중심이 그림 중심과 같다.
- 원본도 우산 판정을 그림 픽셀에서 뽑은 방향·길이·두께의 회전 상자로 했다(`blacksmith_umbrella_hitbox_direction`).

## 14. 큰 판 아래 작은 방패 지우기 (2026-10-04, 사용자 지적, Codex 대기)

- 지적: "벼리가 토르쉴드를 활성화할때 망치는 괜찮은데, '기존의 방패가 커져서 대형 방패를 양손으로 받친다'라는
  설정인데 지금 시트를 보면 기존의 작은 방패가 위에 올려져있고 그 위에 대형방패가 있음".
- 설정(고정): 토르 실드의 큰 판은 왼팔의 작은 방패가 커진 것이다. 판이 펼쳐진 뒤에는 작은 방패를 따로 그리지 않고,
  두 손(왼손 손바닥, 오른손이 쥔 망치 자루)이 큰 판 아랫면을 받친다. 망치(자루·등롱 머리)는 지금 그대로 둔다.
- 지금: 들기 v8 7~15칸과 가드 걷기 v2 좌·우 16칸 모두 머리 위에 작은 방패(뾰족한 판, 가운데 파란 문양)를 망치와
  이어 가로로 들고 있다(15칸 기준 머리 위 띠 칸 y 21~59, 방패 본체 대략 21~43). 런타임 큰 판은 가드 자리(패들 윗변
  −76px)에 그려지고 아랫단이 칸 y 약 30.5 라서 작은 방패 위에 얹혀 보인다. 0~6칸은 작은 방패를 들어 올리는 동작이고
  런타임 판이 그 위에서 자라기 시작하므로(펼침 비율 0.35 = 5칸부터) 그대로 둔다.

만들 것(새로 생성하지 말고 수락된 칸을 고친다. 정체성·동작·크기·발 기준선 유지):

1. `byeori_deploy_v9_4x4_160_clean.png`: 0~6칸은 v8 과 바이트 동일. 7~15칸은 작은 방패 픽셀만 지운다. 망치, 두 팔,
   머리, 땋은 머리, 몸은 그대로다. 방패에 가려졌던 손가락이나 망치 자루 끝이 드러나면 그 부분만 자연스럽게 채운다
   (왼손은 손바닥이 위를 향해 무언가 넓은 것을 받치는 모양).
2. `byeori_guard_walk_left_v3_4x2_160_clean.png`, `byeori_guard_walk_right_v3_4x2_160_clean.png`: v2 에서 같은 방식으로
   작은 방패만 지운다. 다리 움직임과 테두리 정리(12.2절)는 그대로다.
3. 바뀐 픽셀은 머리 위 방패 영역과 그 가장자리에만 있어야 한다. 칸마다 바뀐 픽셀 마스크와 그 상자를 남긴다.

측정·보고: 칸마다 손 윗줄(왼손 손끝과 오른손이 쥔 자루의 알파>80 가장 위 행, 칸 px)을 재서 표로 남기고, 런타임 판
아랫단(칸 y 30.5)과의 차이를 적는다. 판 자리 조정(`DEPLOY_SHEET_POSE_PROFILES` 의 `guard_seat`)은 수락 뒤 관제탑이
런타임에서 한다.

### 14.1 완료 조건 (전부 충족해야 끝)

1. 세 시트와 원본(v8·v2), 바뀐 픽셀 마스크, 측정표, 스크립트를 격리 브랜치의
   `art_sources/byeori_thor_small_shield_removal_20261004/`에 `git add -f` 로 커밋한다.
2. 자체 검사: 들기 0~6칸 바이트 동일, 바뀐 픽셀이 머리 위 띠(칸 y 0~62) 밖에 없음, 칸 가장자리 비접촉, 반투명 픽셀
   평균 자홍 초과 3 이하·보라 픽셀 0(12.2절 기준). 수치를 표로 남긴다.
3. 비교 보드: 게임 크기(128px)와 4K 화면 크기(칸 160px 을 약 368px)에서 지금(v8 15칸·v2)과 새(v9 15칸·v3)를 나란히,
   가드 자리(패들 윗변 −76px)에 판(`byeori_thor_plate_autosprite_v1_512x192_clean.png`, 420×100 그리기)을 합성한 줄
   포함. 들기 0~15칸 재생 GIF(칸당 44ms, 몸만)와 판을 합성한 가드 걷기 GIF. 미리보기 폴더를 탐색기로 연다.
   펼치는 동안 판이 자라는 모습은 수락 뒤 관제탑이 제품 렌더러로 확인한다.
4. 사용자 수락 전에는 `godot/` 아래에 배치하지 않는다. 격리 브랜치에 커밋해 SHA 를 보고하고 본 트리는 편집하지
   않는다. 수락 뒤 배치, 판 자리 조정, 착지는 관제탑이 한다.

막히면 분류(A 생성 품질 / B 정체성 / C 런타임 / D 환경 / E 사용자 결정)해 기록하고 다음 항목으로 넘어간다.
기록된 막힘은 끝난 항목으로 친다.

### 14.2 승격 기록 (2026-10-04, 사용자 수락 "좋다")

- 수락 후보: Codex `d55f3f181`(첫 제출 `13d1ea217` + 손끝 보완·판 7px 하강, 사용자 지적 "손과 방패 사이 공백이있어서
  붕떠보임" 반영). 관제탑 재검: 들기 0~6칸 v8 과 바이트 동일, 7~15칸·걷기 16칸은 머리 위 띠(칸 x 25~107, y 18~45)
  안에서만 바뀜(작은 방패 알파 약 1,050픽셀 제거), 반투명 자홍 초과 1.3~2.0·보라 0.
- 배치: `byeori_deploy_v9_4x4_160_clean.png`, `byeori_guard_walk_left_v3_4x2_160_clean.png`,
  `byeori_guard_walk_right_v3_4x2_160_clean.png`(v8·v2 파일은 지우지 않음). 에디터 포커스 임포트, 형제 시트와 같은 설정.
- 연결: 경로 세 개를 새 파일로 바꾸고 `DEPLOY_SHEET_POSE_PROFILES` 에 v9 행을 더했다. 중심·기울기는 v8 과 같고
  `guard_seat` = (72.5, −3.75) 칸 px 라서 다 펼친 판이 패들 윗변 −69px(예전 −76px 보다 7px 아래)에 앉아 손 위에 얹힌다.
  판정 상자도 같은 계산이라 함께 7px 내려간다. 몸 여백 표는 생성기로 다시 만들어 v8·v2 행을 v9·v3 행으로 바꿨다.

## 15. 이름 벼락방패, 스윙 돌진 1.3배 (2026-10-05, 사용자 결정)

- 이름: 플레이어에게 보이는 "토르 실드"를 **벼락방패**로 통일한다(사용자 "벼락방패 좋네"). 캐릭터 선택 한국어
  문구는 이미 벼락방패였고, 로딩 팁 7개 언어와 캐릭터 소개 번역(영·중·일·서·포·러)을 맞췄다: Lightning Shield /
  闪电盾 / 稲妻の盾 / Escudo Relámpago / Escudo Relâmpago / Щит молний. 영어 Thunderbolt 와 중국어 霹雳 는 이미
  벽력 계열(벽력격·벽력유성·벽력추진)의 번역이라 겹치지 않게 피했다. 코드·파일 식별자(`thor_shield`,
  `blacksmith_umbrella_*`)는 호환을 위해 그대로 둔다.
- 스윙 돌진: "벼락방패 스윙할때 순간 앞으로 튀어나가는 속도와 거리를 30%더". 원본 프레임 표에서 앞으로 나가는
  구간(가속, 돌진, 미끄러짐)만 같은 프레임 수 그대로 속도 1.3배(`SWING_FORWARD_BOOST`). 미끄러짐 멈춤 속도도 같은
  배율이라 시간표(뒷걸음 0.38초, 돌진 0.5초째, 미끄러짐 0.7초째, 후딜 끝 1.55초)는 원본과 같고, 뒷걸음
  −34.5px 도 그대로다. 최고 속도 38.9 → 50.6px/프레임(60fps), 앞으로 나가는 거리 272.0 → 353.7px, 총 이동
  237.5 → 319.2px.

## 16. 판 손잡이 지움 (2026-10-05, 사용자 결정)

- 판을 7px 내려 손 위에 얹은 뒤(14절) 판 가운데 아래 금색 손잡이 원이 벼리 머리 쪽진 부분에 닿았다. 예전 우산
  손잡이의 흔적이라 물었고 사용자 "지워뿌라". 같은 그리기 함수(`_draw_integrated_thor_shield_handle`)가 그리던 판 뒤
  막대, 판 위 금색 원, 손 위치 작은 금색 점을 모두 지웠다. 벼리는 판을 두 손으로 받친다.
- 그 원 자리를 정하던 `grip_anchor` 값도 지웠다(쓰는 곳이 손잡이 그리기와 스모크의 거리 단언뿐이었다).
  `hand_anchor` 는 판 중심과 포즈 캡처 도구가 쓰므로 그대로다.

## 17. 펼치는 동안에도 막기 (2026-10-05, 사용자 결정)

- 사용자 "벼락방패를 활성화하는순간 방패를 펼칠떄도 방패가 공과 타격이 되게해줘 (원본 핑파이터가 이랬었음)".
- 실측(실제 상태 + 공 충돌 감지기, 공을 위에서 똑바로 떨어뜨림): 방패 없이 몸이 막는 폭은 x 295~465. 누른 직후
  0~0.1초는 판이 몸 옆에 작게 접혀 있어(상자 96x63, 패들 높이) 315~395 만 막혔고, 0.15~0.25초도 295~425 였다.
  가드 중엔 몸이 판정에서 빠지므로, 공이 오기 직전에 방패를 켜면 그냥 맞았을 공을 오히려 놓쳤다.
- 원본은 umbrella_guard_active 가 켜지는 프레임부터 패들 폭의 약 1.5배 가드 사각형(머리 위~패들 위)으로 막았다.
- 고침: 펼침·접힘 애니메이션이 도는 동안(umbrella_anim_timer > 0) 상태가 `blacksmith_thor_shield_body_guard` 를
  내고, 감지기는 판에 안 맞은 공이 몸(패들 판정 사각형)에 닿으면 방패 막기로 처리한다(패들과 같은 위치·폭으로
  각도, 기력 +60·막기 효과, 공은 패들 윗변 위에 놓임). 다 펼친 뒤에는 예전처럼 판만 막는다.

## 18. 무혼이 벼락방패에 튕긴다 (2026-10-05, 사용자 결정)

- 사용자 "벼락방패 활성화중에 무혼이 벼락방패 방패 위로 떨어지면 방패에 닿아서 물리적으로 튕겨나가게해줘 ( 벼리가
  벼락방패를 비활성화하고 무혼을 획득할 수 있도록)".
- 전: 무혼(스타포인트 드롭) 획득은 패들 사각형만 보고 판은 무시해, 방패를 든 채로도 판을 뚫고 떨어진 무혼을 먹었다.
- 판 모양: 판 PNG 알파(>128) 실측으로 가운데 장식 위아래 66px, 끝으로 갈수록 0 인 렌즈다(`PLATE_HALF_THICKNESS_TEXTURE_PX`,
  16px 간격 33점, 좌우 차 1px 이내). 공 판정 상자(판 최대 두께의 직사각형)를 그대로 쓰면 무혼이 가운데에서 몇 px 옆만
  가도 그림 위 허공에 떠 멈췄다(실창 캡처 7~9px, 끝쪽 최대 30px).
- 고침: 실드 상태 `get_pickup_plate_box(context)` 가 가드 중(펼치기~접기 끝)에만 공 상자 + 그려진 판 길이를 따라 41점의
  렌즈 반두께(`half_thickness_profile`, 5조각 늘림 그대로 매핑)를 낸다. 7개 스테이지 무혼 소유자가 갱신마다 한 번
  `StarpointDropMotionState.resolve_shield_plate(context, deps)` 로 받아 `update_drop` 에 넘기고, 닿은 무혼은 판 면의
  법선(경사 포함)으로 밀려나며 들어오는 속도만 반발 0.55(HUD 튕김과 같음)로 반사된다. 볼록한 윗면이라 무혼은 통통 튀다
  끝 쪽으로 굴러떨어진다. 먹으려면 닿기 전에 방패를 내린다. 수명(10초)·바닥 소멸은 그대로.
- 수호령이 물어 오는 무혼(배달)과 판 아래 틈으로 옆에서 들어온 무혼은 예전처럼 먹는다.

## 19. 스윙 순간속도 1.5배, 최종거리 1.2배 (2026-10-05, 사용자 결정)

- 사용자 "벼락방패 스윙 순간속도 50%증가 , 최종거리 20%증가" (15절의 1.3배 기준).
- 가속·돌진(튀어나가는 구간)만 원본 대비 1.95배(=1.3x1.5, `SWING_BURST_BOOST`): 최고 속도 50.6 → 75.8px/프레임(60fps).
- 미끄러짐은 원본 프레임 수(21)를 그대로 두고 시작 속도를 풀어 총 이동이 383px(=319.2x1.2, `SWING_TOTAL_TRAVEL`)이
  되게 했다(미끄러짐 시작 19.2 → 11.2px/프레임). 뒷걸음 −34.5px·1.55초 시간표는 그대로. 더 세게 튀어나가고 짧게 멈춘다.

## 20. 판이 천천히 자연스럽게 펼쳐진다 (2026-10-05, 사용자 결정)

- 사용자 "토르쉴드를 펼칠때 원본처럼 접은상태에서 말아올리면서 돌리면서 자연스럽게 실제로 펼치는듯한 연출이 필요함.
  지금은 너무 갑자기 빠르게 펼쳐지는 느낌".
- 원인: 판 펼침 정도(spread)에 ease-out-back 을 써서 펼침 구간(0.245~0.70초) 시작 기울기가 4.7배였다. 폭이 첫 0.1초에
  112 → 약 370px 로 튀고(60fps 한 프레임에 최대 56px), 불투명도·기울기·올라감도 같은 값에 묶여 한꺼번에 몰렸다. 원본은
  폭·두께·기울기가 open_amount 에 직선이었다(폭 80+260·open, 기울기 (1−open)^0.6×75°).
- 고침: spread = smoothstep(open_amount) 로 판이 펼침 구간 전체에 걸쳐 넓어지고, 손 위에서 올라가고, 수평으로 돈다
  (프레임당 최대 17.8px). 불투명도는 spread 에서 떼어, 들기 시트의 작은 방패가 사라지는 7칸(open ratio 6.5/15)에서
  완전히 불투명해지게(`PLATE_SOLID_OPEN_AMOUNT`) 했다. 접을 때는 같은 곡선을 거꾸로 탄다. 판정 상자와 무혼 판은 같은
  metrics 라 함께 천천히 넓어지고, 그동안 몸은 17절대로 공을 막는다.
