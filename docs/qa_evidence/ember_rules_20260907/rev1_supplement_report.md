# 불씨 배치 1 rev1 보강 — 검증 기록 및 동시 작업 인계

2026-09-08. 작업 트리 `D:/codex_tmp/bosspong_ember_rules_20260907`.

## 클로드 전달용

```text
[Codex → 관제탑] 불씨 배치 1 rev1 보강
branch: codex/ember-run-life-rules-20260907 / 기존 tip fd1575e7b
b1aa3b84a 병합을 --no-commit으로 준비했고, 결함 1~3 유지 및 보완 4~6을 구현했다.
저장 경계 4종, 종료 득점의 신규 페이즈 금지, R1 realm 분리 후 불씨 배정과 플래그 캐시 키 반영.
검증: 집중 19 PASS, 역검증 3종 RED, 접촉 .gd 37 경고 0, headless load/harness PASS,
CI/pre-push 437개 일치, Vulkan QA 33 PASS·6캡처, SamplesOnly+ember-rules clear PASS.
단, 위 검증 후 같은 트리에 다른 세션의 rev2 수정이 들어와 새 커밋은 아직 하지 않았다.
rev2가 바꾸는 저장/이벤트/보스 종료 경로는 최종 소스로 재검증해야 한다.
본 트리 편집·착지·푸시 없음. 선재 실패와 성능/비주얼 미인증은 아래 별도 기록.
최종 커밋 담당 세션 확인 뒤 병합 커밋 1개로 마무리할 것.
```

## 기준과 현재 경계

- 이 세션 시작 tip: `fd1575e7b4314a0c23cee0d03cf513ba6f079c27`. 결함 1~3은 이 커밋에 이미 들어 있었다.
- 추가 병합 대상: 지시문에 고정된 `b1aa3b84adf9f7c56a4bc9774245d0277c465b70`.
  R1 착지분을 포함한다. 시작 당시 본 트리의 더 최신 `83f1be00b`와 dirty WIP는 가져오지 않았다.
- 충돌 두 파일의 내용은 수리했다: `docs/godot_module_ownership_ledger.md`,
  `godot/scripts/tower_ascent/tower_ascent_map_generator.gd`. 최종 스테이징/병합 커밋은 미실시다.
- F 수정5 `dad7875e8` 전체는 병합하지 않았다. 진단의 `SamplesOnly` 동작만 불씨 인자와 공존시켰다.
- 05:22 KST경 다른 세션의 `ember_rev2_*` 로그와 코드 변경을 발견했다.
  `tower_ascent_flow_ending_progress.gd`의 주입 보석 패배 분기, 저장 스모크 두 개,
  `ember_run_life_rules_smoke.gd`의 결과/다음 전투 소유자 검증이 계속 수정되고 있다.
  해당 변경을 덮어쓰거나 이 세션의 검증 완료 코드로 간주하지 않았다.

## 구현과 씰

| 요청 | 구현/증거 |
|---|---|
| 1. 점수 페이크 | 기존 [전수 목록](rev1_fake_inventory.md) 63개를 재감사해 동일함을 확인. 생산 `battle_scene_match_flow_driver.gd:226`, `:385`, `:494`의 직접 승리 질의 유지. |
| 2. 경제 정확 등식 | `godot/tests/tower_ascent_run_state_smoke.gd:48` 불씨 기본값 9키, `:56` 전체 허용 키. 기존 통화 정확 등식 유지. 게임플레이 층 기본값은 기존 계약대로 1. |
| 3. 배치 2 draw deps | `godot/scripts/core/battle_draw_scene_context.gd:50`, `:107` 같은 live owner. `godot/tests/ember_run_life_rules_smoke.gd:131` full/common 실호출, `:157` 7단계×5캐릭터 프리웜 키 동등. `get_ember_history()` 및 900ms 상한 유지. |
| 4. 전체 저장 왕복 | 두 기존 스모크의 legacy 보석 단언은 플래그 off로 보존. on에서 persistable export → 새 FlowOwner restore → 진행 재개를 추가. 아래 경계 표 참조. |
| 5. 종료 우선 정책 | `godot/scripts/core/match_score_state.gd:158` 공통 종료 질의와 trigger 값 -1. effects 문맥 `godot/scripts/effects/battle_effects_update_controller.gd:404`에서 종료 전달. 수치 환산 자체는 유지. |
| 6. R1/F 공존 | `godot/scripts/tower_ascent/tower_ascent_map_generator.gd:72` 캐시 키에 플래그, `:112` realm 분리, `:121` 1회 배정 후 `:124` 공개. 캐시 반환은 deep copy만 수행. `godot/tests/feedback23_r1_static_cache_smoke.gd:69` on/off/on·7단계·불변 전달 검증. |

결함 1~3의 제거 역검증은 [이전 rev1 보고](rev1_report.md)의 정·역 씰 표에 보존했다.
이번 보강에서는 해당 생산 경로를 다시 실행했다. 페이크 63개는 정적 감사 수이며 전부 실행했다는 뜻은 아니다.

| 저장 경계 | 재개 경로 | 이 세션 최초 검증 데이터 |
|---|---|---|
| MAP_TRANSITION | 새 owner 복원 2회, 실제 `_complete_map_transition()` → 다음 전투 | 현재5/최대8, 층2, 지급이력[2], 카드1회 → 층3 현재7·[2,3], 재지급 없음 |
| NODE_MODAL | 새 owner → 이벤트 선택 → COMBAT | 현재3/최대8, 카드1회·구매이력 유지 |
| 이벤트 COMBAT | 새 owner → 승리 처리 → 원래 NODE_MODAL | 저장된 전투 ID와 불씨 경제 유지 |
| RUN_SETTLEMENT | 새 owner → 정산 확인 → 런 종료 | 현재0/최대8, 컨티뉴 호출 없음 |

위 최초 이벤트 픽스처의 게임플레이 층은 1, 층 지급 이력은 빈 배열이었다.
다른 세션의 후속 rev2는 이벤트 경계에도 [2] 지급 이력과 실제 주입 보석 패배 경로를 보강 중이다.
따라서 최초 19 PASS를 이 후속 변경의 최종 PASS로 재사용하면 안 된다.
`ROUTE_AIM`의 persistable export는 빈 사전임을 별도로 단언했다.

보스별 종료 우선/예약 허용/정리 표는 [README GRT-053](README.md#grt-053--보스-페이즈-환산)에 있다.
이 세션의 최초 phase 씰은 실제 score-event → 점수판 reset → 보스 소유자의 결과 정리 →
동일 소유자 다음 전투 reset의 6경로 및 비종료 양성 대조 3개를 실행했다.
전체 보스의 결과 화면을 각각 렌더링한 증거는 아니다. 이후 rev2의 8경로 씰은 별도 최종 검증 대상이다.

`battle_scene_match_event_driver.gd:350`의 reset → `configure_ember_battle` 순서를 재대조했다.
이 파일과 `battle_scene_match_flow_driver.gd`는 fd1575e7b와 동일하다.
F5-1의 `handle_round_restart`/`_get_match_flow_deps`에는 추가 수정이 없다.
`godot/tools/run_stutter_f_probe.ps1:116`은 SamplesOnly를 처리하고 `:156`의 레인 검사는 1회다.

## 실행 증거와 한계

로그 루트는 위 작업 트리의 `.godot/`이다. 모든 아래 완료 실행은 wrapper 종료 코드를 확인했다.

| 검사 | 결과 | 로그 |
|---|---|---|
| 집중 회귀 | PASS=19 FAIL=0 TOTAL=19, exit 0 | `ember_rev1_supplement_final_smokes.txt` |
| 종료 정책 제거 역검증 | PASS=0 FAIL=1, 오류 12개, exit 1 | `ember_rev1_supplement_red_phase.txt` |
| 저장 층/카드 이력 삭제 역검증 | PASS=0 FAIL=2, 오류 5개, exit 1 | `ember_rev1_supplement_red_restore.txt` |
| 캐시 입력 플래그 상수화 역검증 | PASS=0 FAIL=1, 오류 68개, exit 1 | `ember_rev1_supplement_red_cache.txt` |
| .gd 경고 | 37개, 경고 0, exit 0 | `ember_rev1_supplement_warnings_final.txt` |
| headless load | graceful shutdown terminal, exit 0 | `ember_rev1_supplement_load.txt` |
| 하네스 | agent harness verification: ok, exit 0 | `ember_rev1_supplement_harness.txt` |
| Vulkan 생산 QA | 33/33 accepted, PNG 6개, exit 0 | `ember_rev1_supplement_windowed.txt` |
| SamplesOnly + --ember-rules | 목표4, 최종4:0 승리, ring 비활성, exit 0 | `ember_rev1_supplement_samplesonly.txt` |

역검증 패치는 모두 원복한 뒤 집중 19종을 실행했다. CI/pre-push는 437개가 정확히 일치했다.
전체 CI/nightly 실행 완료를 주장하지 않는다. 소스 동시 변경 이후에는 경고/로드/집중 검증을 갱신해야 한다.

Vulkan 캡처 경로: `godot/.godot/codex_captures/stutter_f_probe_ember_rules_4016_20260907201307661`.
6개 모두 2020×1246이며 직접 열어 확인했다. 3:4 승리 → 보상 카드 입력 구매 → 경로 픽업 →
정화 → 상점 → 다음 층/전투 → 불씨 0 패배·보석3 컨티뉴 차단을 생산 MainScene에서 실행했다.
점수/도착 조건을 주입하는 결정적 QA이며 자연 플레이 전체 런의 균형 검증은 아니다.
승리 초상/큰 점수 공백과 카드·상점 임시 원형 아이콘은 배치 2 미통합 상태로 남는다.
패배 캡처에는 결과 패널과 겹치는 원형 광원 효과도 보인다. 이 캡처만으로 모든 잔류 FX 정리를 승인하지 않는다.

SamplesOnly 실행 경로: `godot/.godot/codex_captures/stutter_f_probe_battle_33772_20260907201905264`.
`run.json`에서 `--ember-rules`, `--samples-only` 동시 전달과 BelowNormal 게이트를 확인했다.
각 실행은 동시 Godot 프로세스 5개/3개가 있었으므로 `performance_accepted=false`.
기존 진단의 spring host 선제 detach 및 `production_shutdown_certified=false`도 유지된다.

선재 RED 두 건은 [이전 rev1 보고](rev1_report.md)의 기준 대조(휴식 40개/업그레이드 3개)를 유지했다.
추가 실행한 `stage4_ponk_illusion_ripple_smoke`도 37개 오류가 나왔으며,
기준 `1bf183cbc` 작업 트리에서 오류 문자열 37개가 정확히 같음을 대조했다.
로그는 `ember_rev1_supplement_phase_initial.txt` 및 기준 트리의
`ember_rev1_supplement_ponk_baseline.txt`. 이 선재 실패는 이번 수리 범위에 포함하지 않았다.

집중 19종의 정확한 목록, 역검증 종료 코드, 실행 인자, 캡처/로그 SHA-256은
[보강 receipt](rev1_supplement_receipt.json)에 보존했다. 이 receipt는 동시 rev2 편집 전의 실행 증거다.
