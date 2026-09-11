# 피드백24 배치 B 격리 후보

- 기준: `ed6d56923ef14b10ce2b26196c000889fa803a12` (작업 시작 당시 최신 HEAD).
- 브랜치: `codex/fb24-b-bugfix-20260911`.
- 작업 폴더: `C:/codex_gate_trees/fb24_b_bugfix_20260911`.
- 본 트리 편집·통합·푸시 없음. B2 육안 승인을 포함한 착지는 별도 단계다.

## 구현과 생산 소유자

| 항목 | 변경 | 생산 경로 / 접촉 함수 |
| --- | --- | --- |
| B1 | 경로 불씨 획득 직후 읽기 전용 투영 동기화. 새 슬롯에 150ms 상승 + 300ms 감쇠의 밝기 포락. | `tower_ascent_flow_map_progress._collect_route_pickup_contacts` → `ember_run_life_state.sync`; `ember_round_presentation.clear/update_presentation/_ingest_round`; `ember_top_mini_row_renderer._draw_side` |
| B2 | 위스프 종점을 불꽃 높이의 0.42만큼 올림. 불꽃 바닥과 bloom 위치는 유지. | `tower_ascent_flow_renderer.build_campfire_bitmap_layout/_campfire_wisp_gather_target` |
| B3 | 손바닥 12초 효과음 1회 재생. 기존 취소·리셋 stop 등록 유지. | `game_ui_feedback_audio.CUE_SPECS`; 사운드작업1 S2 계약 정정 |
| B4 | 소환 중에도 잔여량 전달. 몸속은 어두운 바탕+밝은 회복 영역, 활성은 밝은 바탕+상단 소진 그림자. 준비 발광은 몸속에만. | `stage1_pillar_hud_scene_drawer._draw_stage1_pillar_ui`; `stage1_pillar_ui_layout.build_skill_orb_context`; `smasher_skill_orb_slot_renderer.draw/_draw_skill_icon_texture` |
| B5 | 일반 퍽 선택과 실제 탑 승리 보상 동안 미니판 숨김. | `stage1_top_mini_scoreboard_scene_drawer._should_show_top_mini_scoreboard`; `runtime_perk_state.is_choice_active` 및 `victory_loot_phase_state.is_reward_pick_active` |

배치 D와 겹치는 생산 파일은 `stage1_pillar_hud_scene_drawer.gd`의
`_draw_stage1_pillar_ui`의 수호령 슬롯 전달 헝크뿐이다.
`runtime_perk_overlay_renderer.gd`는 편집하지 않았다.
새 텍스처·셰이더·draw 호출을 추가하지 않았다. 픽업 sync는 기존 스칼라/참조만 갱신한다.
기존 드로우/픽업 경로에 이미 있는 Dictionary 생성까지 제거했다는 주장은 아니다.

## 검증

| 게이트 | 실제 결과 |
| --- | --- |
| 정방향 스모크 | `Smoke summary: PASS=10 FAIL=0 TOTAL=10`, `All Godot smoke tests passed.`, 래퍼 exit 0. |
| B1~B5 역방향 | `feedback24_b_reverse_red: PASS=5 FAIL=0 expected_RED=5`, 래퍼 exit 0. 사본 각각 child exit 1. |
| 접촉 `.gd` 경고 스캔 | 18개 고유 경로(16개 스캔 + 변경분 2개 + 상태 패널 1개, QA 도구 중복 포함), 모두 exit 0·경고 0. |
| headless load | `[ApplicationQuitCoordinator] graceful headless shutdown complete`, 래퍼 exit 0. |
| B1/B4/B5 Vulkan | `captures=5 production_route_pickup=1 production_summon=1 victory_reward_mini_hidden=1`, Godot/래퍼 exit 0. |
| B2 Vulkan | `max_wisp_distance=0.008px changed_pixels=1459`, 래퍼 exit 0. |
| 상태 패널 실제 Vulkan | `benefit_before=0 curse_before=0 benefit_after=954 curse_after=2992`, Godot/래퍼 exit 0. headless 스킵을 픽셀 통과로 집계하지 않음. |
| CI/pre-push | 각각 464개, 집합 차이 0. |
| 공백 검사 | `git diff --check` exit 0. |

B1: `route_contact=1 same_frame=5 relight=1 duplicate=0 settled=1`.
760×750 캡처 상단 띠에서 `changed_top_pixels=3593`, 새 불씨와 중앙 숫자 `4→5` 확인.
B3: `loop_disabled=true confirm=true playing_after_length=false`.
B5: `visible_before=1 reward_draw_delta=0 restored=1`; 탑 승리 보상 소유자도 별도 단언.
B2: `gather_target=(380.000,258.177)`, `bloom_anchor=(380.000,301.857)`.
수렴점은 43.68px 상승하고 실제 세 위스프의 최대 오차는 0.008px이다.

새 `feedback24_b_bugfix_smoke`는 실제 `_update_route_serve` 접촉, 중복 획득 방지,
serve-wait 밖 점등/종료, 실제 WAV 재생 종료, retained 미니판 숨김/복원을 검사한다.
기존 R5/N5는 소환·드레인·슬롯 전달·밝기·준비 발광을 검사한다.
DG 씰은 실제 점화 gather/bloom 렌더 영수증으로 0.42 식을 확인한다.

역방향 `run_feedback24_b_reverse_red.ps1`은 `FEEDBACK24_B_REVERSE=B1..B5`로
메모리 사본만 변형한다. sync 삭제 / 수렴 비율 0 / 루프 복원 / 활성 ratio 제거 /
보상 숨김 제거가 각 지정 단언을 실패시켜야 한다. 컴파일 오류·레인 차단은 의도된 RED로 인정하지 않는다.
새 통합 씰은 CI와 pre-push 목록 양쪽에 동일하게 추가했다.

요청된 기존 씰 실행을 위한 테스트 호환 수정도 포함했다. 생산 동작은 바꾸지 않았다.

- `ember_run_life_rules_smoke.TransitionFixture`: 기준 HEAD의 부모는 선택 Dictionary 인자 4개,
  테스트 오버라이드는 3개라 파싱 실패했다. 누락된 선택 인자를 맞춘 뒤 전체 씰 통과.
- `perk_status_panel_render_capture_smoke`: `item_luck` 최대 레벨을 5로 고정한 픽스처를
  현재 카탈로그(3)에서 읽도록 수정. 기존 presenter의 이득 색은 파랑인데 녹색을 찾던
  판별식을 파랑으로 갱신. 동일 장면의 no-hover 음성 대조(0픽셀)는 유지했다.
- N5의 옛 소환 중 fill 제거 단언을 B4 계약으로 교체하고, texture helper의 추가 bool 인자를 반영했다.

초기 레인 차단과 픽스처 오류는 통과로 집계하지 않았다. N5 실행에서 ObjectDB leak 경고,
보상 QA에서 무관한 백린/네쿠린 컷인 threaded-prewarm 대기 경고가 관측됐다.
이 경고를 생산 성능 회귀로 판정하거나 `.gd` 정적 경고와 혼합하지 않았다.
전체 nightly와 전투 성능 측정은 이번 검증 범위가 아니다.

## 캡처

브랜치에 보존한 [캡처 폴더](qa_evidence/feedback24_b_bugfix_20260911/):

- [B1 직전](qa_evidence/feedback24_b_bugfix_20260911/b1_route_before.png), [직후](qa_evidence/feedback24_b_bugfix_20260911/b1_route_after.png): 760×750, 실제 경로 서브 접촉과 미니판.
- [B2 gather 마지막](qa_evidence/feedback24_b_bugfix_20260911/b2_01_gather_last_frame.png), [bloom 첫 프레임](qa_evidence/feedback24_b_bugfix_20260911/b2_02_bloom_first_frame.png), [반투명 겹침](qa_evidence/feedback24_b_bugfix_20260911/b2_03_gather_bloom_half_overlay.png): 760×750.
- [B4 몸속](qa_evidence/feedback24_b_bugfix_20260911/b4_stowed.png), [소환 중](qa_evidence/feedback24_b_bugfix_20260911/b4_summoned.png): 760×750, 실제 수호령 상태와 생산 HUD 전달 후 오브 렌더. 활성 캡처는 초기 소환 유지 쿨다운이 끝난 뒤다.
- [B5 승리 보상](qa_evidence/feedback24_b_bugfix_20260911/b5_victory_reward_2020x1246.png): 2020×1246, 실제 보상 렌더와 미니판 숨김.

캡처는 생산 렌더러를 사용하는 결정적 QA 장면이다. 전체 실플레이 녹화나 성능 인과 증거는 아니다.

## 환경

생성 예산 검사: `AvailableBytes=211337682944`, `EstimatedBytes=61873481319`,
`ReserveBytes=85899345920`, `Allowed=true`.
형제 `ember_top_hud_consolidation_20260911`에서 소스/설정 해시가 일치하는 캐시를 독립 복사:
`CompatibleImports=2388`, `CopiedArtifacts=2658`, `CopiedBytes=12272860258`, `InvalidatedArtifacts=0`.
전체 체크아웃 뒤 최초 상태는 깨끗했다. 체크아웃 시 기존 LFS 형식 경고 366건이 있었으나
관련 원본·설정은 이번 후보에 포함하지 않았다.
