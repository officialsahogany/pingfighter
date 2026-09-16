# 풀블리드 세로 띠 그레이드 이어붙임(PW-10 E) + 탑 등정 종료 화면 풀블리드(PW-11) 지시문 (2026-09-16)

사용자 실플레이 10차(서브모니터 2400x1500 전체화면, 16:10): (1) "여전히 하단에 공백이 있음", (2) "등정 종료 화면은 이전 UI
(구슬이 가까이 있고 하단에 액티브 아이템 슬롯이 있음)".

## 격리 조항 (필수)

격리 트리에서 작업, 브랜치 커밋 SHA 보고, 본 트리(D:/main/bosspong) 편집 금지, 착지는 관제탑. 커밋 메시지 `-F <파일>`,
꼬리 `Co-Authored-By: Claude Opus 5 (1M context) <noreply@anthropic.com>`. 이 두 항목은 현재 다른 세션 WIP 파일에 걸쳐
있으므로(아래 소유 표), **그 파일을 쥔 세션이** 자기 WIP 위에서 처리한다.

| 항목 | 파일 | 현재 상태 |
|---|---|---|
| PW-10 E | `godot/scripts/stages/stage1/stage1_playfield_renderer.gd`, `godot/scripts/stages/common/wide_floor_extension.gd` | 본 트리 M (코덱스 WIP: 산적 지도 바닥·잔상 벽 슬라이드·760 가드) |
| PW-10 E | `godot/scripts/stages/stage2/stage2_playfield_renderer.gd`, stage3/4/7 플레이필드 렌더러 | 클린(2·3·4·7 은 같은 규칙 적용) |
| PW-11 | `godot/scripts/tower_ascent/tower_ascent_flow_renderer.gd` | 본 트리 M (god 파일 분할 WIP) |
| PW-11 | `godot/scripts/core/battle_playfield_width_policy.gd`, `godot/scripts/tower_ascent/tower_ascent_settlement_renderer.gd`, `godot/scripts/core/battle_scene_drawer.gd` | 클린 |

## PW-10 E: 세로 레터박스 띠가 "공백"으로 보이는 진짜 원인

PW-10 D(`c9770056c`) 는 띠를 바닥 아트의 가장자리 rows 로 채웠고 픽셀로 채워진 것은 확인된다. 그러나 **필드 위에 덮이는
그레이드 패스(비네트·무드 그레이드·먹·분위기·레이지 틴트)는 `Rect2(0, 0, width, height)` 필드 사각형에만 그려져** 띠에는
안 덮인다. 그래서 띠는 "원본 아트 밝기", 필드 가장자리는 "비네트로 어두워진 밝기"가 되어 경계선이 생긴다.

측정(본 트리 HEAD, 1594x996 1층 서브 캡처 `stage1_full_bleed_vulkan_qa.ps1 -Resolutions 1594x996 -Stages 1`):
필드 바닥 rows(y 900~930) 평균 RGB ≈ (20, 20, 21), 띠 rows(y 946~990) ≈ (42, 37, 31). 2층은 아트 자체가 어두워 차이가 작지만
같은 구조다. 2400x1500·2560x1600 도 동일.

### 계약 (씰이 문장 그대로 검증)

1. 띠(위·아래)는 필드 가장자리와 **같은 그레이드**를 받는다. 구현 택1:
   (a) 그레이드 패스들의 사각형을 `Rect2(0, -band_above, width, height + band_above + band_below)` 로 확장
       (`WideFloor.vertical_band_field_px(context)` 로 band 계산, 풀블리드일 때만; 760 레거시는 무변).
       1층: `_draw_stage1_floor_vignette`(링 inset 기준을 확장 rect 로), `_draw_stage1_mood_grade`, `_draw_stage1_cyberpunk_atmosphere`,
       `_draw_stadium_electric_flow`/`_draw_grid_particles` 는 필드 안 유지 가능. 2층: `_draw_rage_tint`, 비네트/무드가 있으면 동일.
       3·4·7층: 각자의 전체 필드 오버레이 동일 규칙.
   (b) 또는 `wide_floor_extension.draw_vertical_bands` 가 띠를 그린 직후 띠 위에 "가장자리 그레이드 스트립"(필드 가장자리
       rows 의 비네트 감쇠를 흉내 낸 세로 그라디언트, 바깥으로 갈수록 더 어둡게)을 덮는다. (a) 가 정확하고 (b) 는 근사.
2. 판정: 풀블리드 1594x996(또는 2400x1500)에서 띠 rows 평균 밝기와 필드 마지막 16 rows 평균 밝기 차 ≤ 4/255, 그리고 띠는
   필드보다 밝지 않다. 760x750 창(레거시)은 픽셀 무변(기존 캡처와 diff 0).
3. 씰: `wide_floor_extension_smoke`(있음)에 "그레이드 확장 사각형" 레그 + 1·2층 렌더러 fake 캔버스 rect 기록으로 오버레이
   rect 가 띠를 포함하는지. Vulkan QA: `stage1_full_bleed_vulkan_qa.ps1 -Resolutions 1594x996,2400x1500 -Stages 1,2` 캡처 비교.

## PW-11: 탑 등정 종료(RUN_SETTLEMENT) 화면이 옛 760 레이아웃으로 돌아가는 문제

`battle_playfield_width_policy.sync_frame` 은 탑 국면이 `COMBAT / MAP_TRANSITION / ROUTE_AIM` 일 때만 1334, 그 외(RUN_SETTLEMENT,
ENDING_CHOICE, FAKE_ENDING_TEASER, GAUNTLET_TRANSITION, NODE_MODAL)는 760 으로 되돌린다. 그래서 등정 종료 화면에서 필러 HUD 가
레거시 배치(구슬 밀집, 하단 액티브 아이템 슬롯)로 바뀌고 좌우에 필러 아트가 나온다.

### 계약

1. 탑 비전투 국면 중 **전투 화면 위에 그려지는 국면**(RUN_SETTLEMENT, ENDING_CHOICE, FAKE_ENDING_TEASER, GAUNTLET_TRANSITION)은
   전투와 같은 폭(`width_for_stage`)을 유지한다. MAP_OVERLAY 는 기존 유지, NODE_MODAL 은 사용자 결정 D1(가정: 유지=760 안 함,
   즉 이것도 전투 폭; 노드 모달 렌더러가 760 기준이면 중앙 정렬로 대응).
2. `tower_ascent_settlement_renderer` 는 760x750 저작 패널이다. 폭이 1334 면 어둡게 덮는 사각형은 전 폭(`Rect2(0,0,width,750)`),
   패널·레이아웃 박스·히트 rect 는 `(width - 760) / 2` 만큼 x 오프셋(마우스 히트도 같은 오프셋). `draw(canvas)` 시그니처에
   폭이 없으므로 `prepare(model)` 의 model 에 `field_width` 를 싣거나 `set_field_width()` 를 추가하고, 호출자
   (`tower_ascent_flow_renderer._draw_run_settlement`, WIP 파일) 가 `PlayfieldWidthPolicy.get_width(owner)` 를 넘긴다.
3. 확인 버튼 히트/키 입력(`battle_scene_input_controller` 의 RUN_SETTLEMENT 처리)이 오프셋된 rect 를 쓰는지 확인.
4. 씰: `tower_settlement_dashboard` 계열 스모크에 "폭 1334 에서 패널 x = 287, 히트 rect 동일 오프셋, 760 에서 0" 레그 +
   `wide_context_width_audit_smoke` 에 RUN_SETTLEMENT 폭 유지 레그. Vulkan 캡처: 2020x1246 등정 종료 화면 1장(풀블리드 HUD
   + 중앙 패널).

## 결정 항목

- D1 NODE_MODAL(NPC 노드 대화/선택) 도 전투 폭 유지할지. 가정 = 유지(전투 폭). 노드 모달 렌더러가 760 기준이면 PW-11 과 같은
  중앙 오프셋 적용.
- D2 PW-10 E 구현 (a) 정확 확장 / (b) 근사 스트립. 가정 = (a).
