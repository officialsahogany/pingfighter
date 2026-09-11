# 탑 NPC 노드 상단 띠 후보 검증

브랜치: `codex/ember-top-bar-node-modal-20260912`

기준: `f1b8c9a656943e4580d347a42b9d481ad99fee23` (`4843f5800`의 후손)

격리 경로: `C:/codex_gate_trees/ember_top_bar_node_modal_20260912`

상태: 구현 및 자기 브랜치 보존 후보. 본 트리 편집·통합·푸시 없음.

## 동작과 소유 경계

전투 종료로 점수와 전투 불씨 상태가 reset된 `NODE_MODAL`에서도 현재 런의
불씨를 읽어 c07 띠를 유지한다. 플레이어는 실제 런 current/max, 보스는
숫자 없는 빈 창과 슬롯 0개다. 모닥불의 생산 `execute_node_action("rest:rest")`
처리로 4→6이 되면 같은 호스트가 정확히 한 번 재발행한다.

명판이 없는 760×750 및 명판 충돌 경로는 기존 inside 통화 레이아웃을 같은
리테인드 호스트에서 그린다. 필러의 해당 통화 호출은 0회다. 각 모달 자체가
원래 표시하던 잔액/구매 UI는 수정하지 않았다. 보상·퍽 선택은 계속 숨기고
외부 로딩 숨김도 우선한다. 지도·비탑 캠페인 표시 동작은 유지한다.

`ember_run_life_state.gd`, `match_score_state.gd`, `tower_ascent_run_state.gd`,
`tower_ascent_rest_node.gd`, `tower_ascent_flow_renderer.gd`,
`tower_ascent_node_modal_state.gd`의 기준 대비 diff exit는 **0**이다.

## 변경 파일별 이유

| 파일 | 이유 |
|---|---|
| `godot/scripts/hud/ember_run_hud_projection.gd` | 활성 NODE_MODAL과 불씨 플래그를 확인하고 이미 시작된 런의 값을 읽는 표시 전용 객체. draw에서 생성하지 않음 |
| `godot/scripts/resources/gameplay_core_module_catalog.gd` | `ember_run_hud_projection` 등록 |
| `godot/scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd` | 전투 투영이 없을 때 런 투영 선택, c07 경로와 보스 공백 값(-1), NODE_MODAL 표시 허용 |
| `godot/scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd` | 새 객체 프리웜, 노드 통화 전달, inside 중복 드로우 억제 |
| `godot/scripts/hud/scoreboard_top_mini_renderer.gd` | 호스트에서 inside 통화도 기존 렌더러에 위임 |
| `godot/scripts/hud/scoreboard_renderer.gd` | inside 통화 경로를 리테인드 키에 포함 |
| `godot/scripts/hud/scoreboard_top_mini_digit_atlas_renderer.gd` | 음수 표시 값은 빈 글리프 배열/0회 드로우, 실제 0은 그대로 1글리프 |
| `godot/scripts/hud/scoreboard_top_mini_text_renderer.gd` | 동일한 공백 계약을 세그먼트 폴백에도 적용, 듀스 소비처에도 안전 |
| `godot/tests/ember_top_mini_row_smoke.gd` | NODE_MODAL 가시성 씰을 표시 계약으로 전환 |
| `godot/tests/scoreboard_top_mini_retained_host_smoke.gd` | NODE_MODAL 표시와 외부 로딩 숨김/복귀 합성 검증 |
| `godot/tests/ember_top_bar_node_modal_smoke.gd` | 런·공백·정화·통화·명판 충돌·선택 숨김·비탑 역경로 66개 검사 |
| `.github/workflows/godot-ci.yml`, `godot/tools/run_pre_push_checks.ps1` | 신규 씰을 양쪽 focused 목록에 함께 등록 |
| `godot/tools/ember_top_bar_node_modal_visual_qa.gd` | 생산 flow/action/fullscreen renderer와 실제 리테인드 자식의 Vulkan 캡처 |
| `godot/tools/run_ember_top_bar_node_modal_qa.ps1` | AllowDuringPlay/BelowNormal/고유 로그/별도 APPDATA/finally 복구 및 역방향 실행 |
| `godot/tools/analyze_ember_top_bar_node_modal_qa.py` | HUD·제목 제거 대조 캡처로 픽셀 수와 가림 범위 계측 |
| `docs/godot_port_architecture.md`, `docs/godot_module_ownership_ledger.md` | 표시 어댑터와 통화 드로우 소유권 기록 |
| 이 증거 폴더 | 캡처·픽셀 수치·원시 게이트 로그와 실행 결과 보존 |

## 검증 결과

전체 지정 스모크 최종 결과: **PASS=10 FAIL=2 TOTAL=12, wrapper exit 1**.
`feedback24_b_bugfix`는 미준비 `tower_spring_palm_touch.wav`,
`ui007_node_modal_unified_button`은 미준비 승인 버튼 텍스처로 환경 RED다.
원시 집계는 [smoke_final.log](smoke_final.log), 각 게이트 exit는
[gate_results.json](gate_results.json)에 보존했다. 첫 실행은 9/12였고, 지도
아이콘을 준비한 뒤 map-hint 씰(109 checks)은 통과했다. 신규 씰은 66 checks GREEN이다.
보존 로그는 내용/진단을 유지하면서 UTF-8/LF 및 줄 끝 공백만 정규화했다.

- 정방향: `NODE_MODAL_SEALS run=PASS blank_glyphs=0 right_row_draw=0 heal_redraw=1 currency_host=1 currency_pillar=0 choices=HIDDEN campaign=UNCHANGED`.
- 역방향: 새 표시 객체만 레지스트리에서 빼는 test fixture. 생산 점수 reset은 유지.
  `ember_mode=false player=0 boss=0`; **FAILED checks=66 failures=23**, engine/wrapper **exit 1**.
  `NODE_MODAL_COUNTERPROOF intentional RED: disabled projection exposes legacy 0|0`.
- 경고: 변경 `.gd` 12개, `Godot warning scan passed with no GDScript warnings.`, **exit 0**.
- Vulkan: **20 node/resolution cases**, 정화 전후 4쌍, `ember_top_bar_node_modal_visual_qa: ok captures=20`, engine/wrapper **exit 0**.
- 픽셀 분석: `NODE_MODAL_PIXEL_QA PASS cases=20`, **exit 0**.
- 보호 소유자 diff 및 `git diff --check`: **exit 0**.
- CI/pre-push 불변 Git tree inventory: **488 tests, missing=5 allowed=5 new=0 stale=0 errors=0, exit 0**.
  신규 씰을 실제 staged tree에 포함한 뒤 양쪽 목록과 파일 존재를 검사했다.
  기존 허용 누락 5개를 새 테스트 통과로 세지 않는다. [inventory.log](inventory.log)
- 전체 headless load: 엔진 **exit 0**이지만 리소스/컴파일 오류 때문에 wrapper **exit 1**.
  첫 원인: sparse 트리에 아직 없는 `res://assets/ui/main_menu/main_menu_ink_cloud_mask.tres`.
  이 자원은 기준 HEAD에 존재한다. 본 후보의 코드 결함으로 분류하지 않으며,
  headless load GREEN을 주장하지 않는다.
- nightly 전체 suite는 실행하지 않았다.

Vulkan 캡처는 실제 창의 Vulkan 장치에서 SubViewport를 지정 해상도로 렌더했다.
생산 flow의 노드 모달/배경/동작과 battle fullscreen draw 진입을 사용하며,
런·노드 진입 상태만 fixture로 준비했다. 전체 게임을 수동 순회한 증거는 아니다.
제목 없는 대조 캡처에만 model의 title을 지운다. 생산 코드/레이아웃 변경은 없다.

## Z-order 및 정화 픽셀 증거

- [1080p 5종 상단](1920x1080_top_contact.png), [760×750 5종 상단](760x750_top_contact.png)
- 모닥불 1080p: [4 불씨](1920x1080_rest_hud.png), [정화 후 6](1920x1080_rest_healed.png), [호스트 숨김 대조](1920x1080_rest_no_hud.png)
- 모닥불 760×750: [4 불씨와 inside 통화](760x750_rest_hud.png), [정화 후 6](760x750_rest_healed.png), [호스트 숨김 대조](760x750_rest_no_hud.png)
- [실행 수신값](capture_receipts.json), [픽셀 지표](pixel_metrics.json)

부모가 `_draw_tower_ascent_fullscreen_map`을 필러 뒤에 그린 같은 프레임에
자식 `TopMiniScoreboardRetainedHost`의 픽셀이 보인다. `z_index=0`을 유지했다.
호스트 숨김 대조와 비교한 띠 기여 픽셀은 1080p에서 노드별 56,485~58,500개,
760×750에서 23,005~23,336개다. 숫자/통화를 부모에 다시 그리는 우회는 없다.

## 제목 가림 — 보고만, 위치 수정 없음

표의 값은 **가려진 제목 픽셀의 bounding box 폭×높이 px (실제 픽셀 수)**다.
HUD 없는 화면에서 제목만 제거한 대조로 글자 마스크를 얻고, 띠를 표시했을 때
색이 달라진 제목 픽셀을 센다. RGB 채널 차이 임계값은 4/255이며 안티앨리어싱과
제목 외곽선도 포함한다. 빈 bounding box는 0으로 표기한다.

| 노드 | 1920×1080 | 2560×1440 | 3440×1440 |
|---|---:|---:|---:|
| 모닥불 | 0 (0) | 0 (0) | 0 (0) |
| 상점 | 58×7 (191) | 77×8 (288) | 77×8 (288) |
| 수련장 | 94×2 (25) | 128×4 (121) | 128×4 (121) |
| 수호의 샘터 | 172×5 (223) | 232×6 (291) | 232×6 (291) |
| 파계승/행자 | 72×2 (30) | 99×4 (97) | 99×4 (97) |

`[Medium·후속 후보]` 네 종류의 제목 상단이 일부 가려진다. 제목 위치 이동은
핸드오프 범위 밖이므로 관제탑 결정 대상으로 남긴다. 상점/샘터의 기존 모달
잔액 UI와 추가 상단 통화가 함께 나타나는 것도 기존 모달 레이아웃을 보존한 결과다.

## 격리와 저장 공간

전체 checkout preflight는 **exit 1**: 예상 21,107,488,850 bytes가 80GiB reserve를
침범했다. 새 no-checkout 브랜치에서 코드 중심 sparse 트리와 필요한 기존 자원만
준비했다. 750,000,000 bytes 한도 preflight는 **Allowed=true**, 잔여 예상
86,041,897,088 bytes로 통과했다. LFS/source 및 `.import` 내용이 일치하는 donor
캐시만 복사했고 본 트리 캐시에는 쓰지 않았다. foreign lane flag는 건드리지 않았다.

검증 중 C: 여유가 약 86.8GB에서 52.7GB로 줄어 추가 자산 복사가 80GiB 규칙에
차단됐다. 그 시점 작업 cache는 약 47MB, 캡처 폴더는 약 152MB였다. 부족한
검증 자원에 대한 30MiB 한정 예외 승인을 비동기로 요청했다. 승인 전에는
해당 복사를 진행하지 않는다. 기존 트리/다른 세션/게임/에디터를 제거·종료하지 않았다.

두 기존 font는 Git의 LFS clean-filter 때문에 status에 나타날 수 있으나,
실제 파일 bytes는 기준 blob과 같다. 이 경로들은 커밋 allowlist에 포함하지 않는다.
브랜치와 worktree는 관제탑 검토를 위해 보존한다.
