# 불씨 배치 3 후보 검증

불씨 모드 전광판·미니 전광판과 결과·정산 숫자를 잔량 투영에 연결하고, 전투 재화 HUD에 현재/최대 불씨 칸을 추가했다. 배치 1 규칙과 배치 2 라운드 애니메이션은 변경하지 않았다. 격리 후보이며 본 트리 통합·푸시는 하지 않는다.

## 기준과 작업 트리

- 기준: `5144e98a422f5f5169ab85c1ed40424fddea2b9c`.
- 브랜치: `codex/ember-scoreboard-currency-20260908`. 후보 tip은 이 보고서를 포함한 커밋이며 최종 응답에 SHA를 기록한다.
- 재사용: `D:/codex_tmp/bosspong_fb23_perf_r1_91f719e5e`, 사용자가 승인한 작업 트리 절차.
- 이전 브랜치 `codex/fb23-perf-r1-91f719e5e-20260907`의 tip `9fbdb1a3bcd2b31e435e66a0220d3ab605e82463` 보존.
- 시작 시 index 0건. 기존 바이너리/LFS 상태 1,992건과 미추적 `.uid/.import` 91건은 커밋 대상에서 제외. 새 임포터·캐시 시딩·추가 작업 트리 삭제 없음.
- lifecycle: `D:/tmp/ember_batch3_20260909/lifecycle`, owner `codex-ember-batch3-20260909`.

## 구현 경로

`configure_ember_battle`은 기존 stage-transition reset 이후 생명 투영을 전광판에 연결한다. 득실점은 기존 `match_score_event_controller.handle_score_event`가 처리하고, 새 display getter는 매번 `ember_run_life_state.player_current/boss_current`를 읽는다. 별도의 잔량 차감 산식은 없다. 미니 전광판과 HUD도 같은 투영을 읽으며 HUD만 투영 부재 시 캐시된 런의 `get_ember/get_ember_max`를 사용한다.

표시 모드는 `ember_score_display.is_ember_mode`에서 질의한다. 누적 getter·원점수 snapshot은 판정과 평가 계약을 유지하고, 결과 화면에는 기존 reward snapshot의 `display_player_score/display_boss_score`만 추가한다. 예를 들어 원점수 3:4 승리의 결과 표시는 3:0이며 평가 입력은 3:4이다.

HUD는 기존 크기·폰트 맞춤·간격을 재사용한다. 세 칸이 왼쪽 기둥에 들어가지 않으면 플레이필드 내부 폭으로 옮겨 함께 맞춘다. `EmberPresentationTextureCache.get_texture("flame")`는 `has_method`로 확인한 뒤 캐시만 읽으며, 콜드 캐시에서는 숫자만 그린다.

## 정방향·역방향과 게이트

| 검사 | 실제 결과 | 증거 |
|---|---|---|
| 신규 생산 경로 씰 | `ember_scoreboard_currency_smoke: ok checks=151`; wrapper exit 0, PASS=1 FAIL=0 | [최종 정방향](focused_green.txt) |
| 전광판 누적값 복귀 | 표시 getter 두 개를 원점수로 임시 변경. 투영 불일치 27건, engine/wrapper exit 1, PASS=0 FAIL=1 | [전광판 RED](reverse_board.txt) |
| 세 번째 HUD 칸 제거 | Ember 레이아웃 분기만 임시 비활성. 칸·겹침 실패 18건, engine/wrapper exit 1, PASS=0 FAIL=1 | [HUD RED](reverse_hud.txt) |
| 필수 기존 회귀 14개 | 재화 HUD 3/3, `scoreboard_*_smoke` 10/11. 나머지 1개는 아래 기준 코드 실패 | [전체 회귀](regressions.txt) |
| 추가 회귀 6개 | 불씨 규칙·배치 2 표현·결과 runtime context·결과 scroll helper 4개 통과. 나머지 2개는 아래 기준 코드 실패 | [전체 회귀](regressions.txt) |
| 전체 회귀 wrapper | exit 1, `Smoke summary: PASS=17 FAIL=3 TOTAL=20` | [전체 회귀](regressions.txt) |
| 접촉 .gd 경고 | 15 scripts, 경고 없음, wrapper exit 0. 최종 QA 도구 변경 후 1 script 추가 통과 | [15개](warnings.txt), [최종 QA](warnings_qa_final.txt) |
| headless load | wrapper exit 0, `Godot headless load check passed.` | [로드](headless_load.txt) |
| 7점제 HUD 보존 | off/키 부재 레이아웃 직렬화 동일. 기존 6개 함수 본문은 Ember-on 분기 제거 시 기준과 동일 | [기준 본문 대조](legacy_body_identity.txt), [실행 씰](focused_green.txt) |
| CI/pre-push·diff | 신규 씰 양쪽 1회 등재, 접촉 경로 diff check 통과 | [최종 정적 검사](final_checks.txt) |
| Vulkan | 760×750·2020×1246 각각 10장, engine/wrapper exit 0, BelowNormal | [760](vulkan_760x750.txt), [2020](vulkan_2020x1246.txt) |

역방향 및 기준 코드 재현은 격리 트리의 자기 변경 헌크만 `apply_patch`로 임시 제거/복원했다. 기준 재현 직전 `git diff --exit-code -- godot/scripts`로 기준과 동일함을 확인했다. 복원 후 runtime diff 전체가 이전 후보와 정확히 같은지 확인하고 신규 151개 씰을 다시 통과했다. 기존 테스트 파일은 변경하지 않았다.

### 기준 코드에서도 재현된 실패 3개

[기준 재실행](baseline_recheck.txt): `PASS=0 FAIL=3 TOTAL=3`, wrapper exit 1. 아래 항목 때문에 전체 회귀를 GREEN으로 보고하지 않는다.

| 테스트 | 후보 및 기준 결과 | 범위 판단 |
|---|---|---|
| `match_score_event_controller_smoke` | 후보에서 링펫 `score_results[0]` 접근 오류를 엔진 로그로 확인, 300초 timeout. 기준에서도 종료하지 않아 20초 제한으로 실패 | 기존 링펫 점수 훅/fixture 불일치. 기준 handler에도 링펫 통지 호출 없음. 이번 변경의 scoreboard sync와 무관 |
| `stage_clear_result_show_flow_handler_smoke` | `FakeRegistry.get_instance` 부재, 이어지는 show-state 기대 실패. 양쪽 engine exit 1 | 기준 `build_show_state`의 기존 20행에서 발생. 이번 추가 필드에 도달하기 전 실패 |
| `scoreboard_hwangyeokjeon_scroll_smoke` | 캐릭터 이름 3건, 고해상도 atlas prewarm 1건, 캐릭터 초상 prewarm 5건 기대 실패. 양쪽 engine exit 1 | 기존 헤더/리소스 prewarm 계약. 이 배치에서는 해당 소유자와 테스트를 변경하지 않음 |

전체 nightly·full warning scan·독점 성능 실험은 실행하지 않았다. 배치 2 smoke의 timing 출력은 기능 회귀 실행의 부수 출력이며 성능 인수 근거로 사용하지 않는다.

## get_player_points / get_boss_points 전수 분류

`rg -l 'get_player_points|get_boss_points' godot/scripts -g '*.gd'` 결과는 API 소유자 포함 10파일(소비자 9파일)이다. 다음 경로는 `godot/scripts/` 기준이다.

| 파일 | 표시/판정 구분과 처리 |
|---|---|
| `hud/scoreboard_state.gd` | 누적 API 소유자. 기존 getter 유지, 표시용 getter 별도 추가 |
| `hud/scoreboard_overlay_renderer.gd` | 점수 패널에만 표시 getter 적용. 라운드 번호는 누적 합, 득 인장·강조는 실제 득점자, 승리 연출은 기존 outcome 우선 계약 유지 |
| `core/stage_clear_result_runtime_context_data.gd` | 평가/보상 원점수 유지, 표시 필드 추가. 비불씨 호환 fallback은 기존 누적값 |
| `core/defeat_settlement_screen.gd` | 최종 스코어는 잔량 snapshot. 7점제 fallback은 누적값 유지 |
| `tower_ascent/tower_ascent_defeat_resolver.gd` | 판정. `is_player_defeated` 우선, 구형 대소/목표 fallback 유지 |
| `core/battle_defeat_flow_resolver.gd` | 판정. 확정 outcome 우선, 구형 원점수 fallback 유지 |
| `core/battle_draw_actor_result_context.gd` | 배우 결과 동작 선택. outcome/득점자 우선, 원점수 비교 fallback 유지 |
| `core/battle_playfield_ball_drawer.gd` | 승리 연출 판정 및 0:0 초기화 감지. 원점수 유지 |
| `core/battle_result_prewarm_frame_coordinator.gd` | 결과 prewarm 승패 선택. outcome 우선/원점수 fallback 유지 |
| `core/battle_scene_match_flow_driver.gd` | 확정 승리 판정 및 원점수 기반 기존 보상/loot 입력. 변경 없음 |

미니 전광판은 위 getter 검색과 별개로 `match_score_state.get_snapshot`를 소비하므로 해당 scene drawer도 투영으로 전환했다. 미니 매치포인트=보스 잔량 1, 위기=플레이어 잔량 1을 검사한다. 양쪽 1일 때의 `is_last_ember_both` 트리거와 배치 2의 아이콘·꺼짐 애니메이션 코드는 유지했다.

## 실창 픽셀 QA와 두 자리 폭

Godot 4.6.2 / Vulkan 1.4.325 / Forward Mobile / NVIDIA GeForce RTX 5070.
실제 production score-event·projection·전광판·mini/pillar drawer·result helper·settlement owner를 사용하는 한정 fixture다. 전투 배경/캐릭터 전체를 실행한 수동 플레이 인수 증거는 아니다. 텍스처 프리웜은 fixture의 첫 렌더 전에 수행하고 HUD draw는 캐시만 조회했다.

초기 760 캡처의 프로젝트 stretch 중복 적용을 발견하여 QA 창 content scale을 실제 창 크기로 일치시킨 뒤 두 해상도 모두 다시 촬영했다. 아래 20장에는 수정 후 결과만 보존한다.

| 상태 | 760×750 | 2020×1246 |
|---|---|---|
| 진입 7:3 | [PNG](captures/start_7_3_760x750.png) | [PNG](captures/start_7_3_2020x1246.png) |
| 실점 6:3 · 보스 득 인장 | [PNG](captures/loss_6_3_760x750.png) | [PNG](captures/loss_6_3_2020x1246.png) |
| 득점 6:2 · 플레이어 득 인장 | [PNG](captures/win_6_2_760x750.png) | [PNG](captures/win_6_2_2020x1246.png) |
| 마지막 불씨 1:1 | [PNG](captures/last_1_1_760x750.png) | [PNG](captures/last_1_1_2020x1246.png) |
| 금화·무혼·불씨 세 칸 | [PNG](captures/currency_three_760x750.png) | [PNG](captures/currency_three_2020x1246.png) |
| 전광판·미니 12:8 · HUD 12/12 | [PNG](captures/double_12_760x750.png) | [PNG](captures/double_12_2020x1246.png) |
| 플래그 off 누적 1:0 | [PNG](captures/legacy_off_760x750.png) | [PNG](captures/legacy_off_2020x1246.png) |
| 아이콘 없음 · 숫자 6/9 | [PNG](captures/cold_icon_760x750.png) | [PNG](captures/cold_icon_2020x1246.png) |
| 결과 3:0 · 평가 원점수 3:4 | [PNG](captures/result_3_0_760x750.png) | [PNG](captures/result_3_0_2020x1246.png) |
| 정산 0:3 | [PNG](captures/settlement_0_3_760x750.png) | [PNG](captures/settlement_0_3_2020x1246.png) |

`battle_view_layout`의 실제 해상도별 render scale, overlay의 실제 board/score layout, mini의 실제 box 높이 제한을 적용한 `12`의 content 폭이다. Vulkan 캡처에서 잘림·겹침도 확인했다.

| 해상도 | 표시 | 숫자 폭 px | 허용 content 폭 px |
|---|---|---:|---:|
| 760×750 | 전광판 | 148.035 | 148.035 |
| 760×750 | 미니 | 27.725 | 35.670 |
| 2020×1246 | 전광판 | 245.819 | 245.819 |
| 2020×1246 | 미니 | 46.737 | 60.129 |

760×750의 불씨 off 캡처에는 기존 두 재화 HUD의 왼쪽 잘림이 보인다. off 모드 본문 보존 조건에 따라 이를 이 배치에서 바꾸지 않았다. 불씨 on 세 칸은 두 해상도와 테스트 폭 320/760/1263에서 fit/비겹침을 통과한다. 전광판 하단의 기존 “보스 불씨 0”은 배치 2의 고정 종료 조건 문구(`ember_localization.finish_rule`)이며 현재치 숫자는 점수 패널에 표시한다.

## 접촉 경로

아래 소스·도구·문서 21개와 이 QA 증거 디렉터리가 커밋 범위다. 기준 캐시·미추적 UID/import 파일은 제외한다. 해시/접촉 목록은 [manifest](manifest.json)에 기록한다.

- [.github/workflows/godot-ci.yml](../../../.github/workflows/godot-ci.yml)
- [docs/ember_run_life_design.md](../../../docs/ember_run_life_design.md)
- [docs/godot_module_ownership_ledger.md](../../../docs/godot_module_ownership_ledger.md)
- [docs/godot_port_architecture.md](../../../docs/godot_port_architecture.md)
- [godot/scripts/core/defeat_settlement_screen.gd](../../../godot/scripts/core/defeat_settlement_screen.gd)
- [godot/scripts/core/match_score_event_controller.gd](../../../godot/scripts/core/match_score_event_controller.gd)
- [godot/scripts/core/stage_clear_result_runtime_context_data.gd](../../../godot/scripts/core/stage_clear_result_runtime_context_data.gd)
- [godot/scripts/core/stage_clear_result_show_state_data.gd](../../../godot/scripts/core/stage_clear_result_show_state_data.gd)
- [godot/scripts/hud/ember_score_display.gd](../../../godot/scripts/hud/ember_score_display.gd)
- [godot/scripts/hud/scoreboard_overlay_renderer.gd](../../../godot/scripts/hud/scoreboard_overlay_renderer.gd)
- [godot/scripts/hud/scoreboard_state.gd](../../../godot/scripts/hud/scoreboard_state.gd)
- [godot/scripts/hud/stage1_pillar_ui_renderer.gd](../../../godot/scripts/hud/stage1_pillar_ui_renderer.gd)
- [godot/scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd](../../../godot/scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd)
- [godot/scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd](../../../godot/scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd)
- [godot/scripts/tower_ascent/tower_ascent_flow_economy_progress.gd](../../../godot/scripts/tower_ascent/tower_ascent_flow_economy_progress.gd)
- [godot/scripts/ui/stage_clear_result_scroll_content_draw_helper.gd](../../../godot/scripts/ui/stage_clear_result_scroll_content_draw_helper.gd)
- [godot/tests/ember_scoreboard_currency_smoke.gd](../../../godot/tests/ember_scoreboard_currency_smoke.gd)
- [godot/tests/support/ember_scoreboard_currency_fixture.gd](../../../godot/tests/support/ember_scoreboard_currency_fixture.gd)
- [godot/tools/ember_scoreboard_currency_visual_qa.gd](../../../godot/tools/ember_scoreboard_currency_visual_qa.gd)
- [godot/tools/run_ember_scoreboard_currency_visual_qa.ps1](../../../godot/tools/run_ember_scoreboard_currency_visual_qa.ps1)
- [godot/tools/run_pre_push_checks.ps1](../../../godot/tools/run_pre_push_checks.ps1)
