# 옛 제관 이벤트 제거 결과

2026-09-07. 브랜치: `codex/remove-old-priest-event-20260907`.
기준: 인계서 발행 커밋의 부모 `6ad514bd3c914fbb4fed6f951bad4d4997a5e6d8`.
격리 트리: `D:/codex_tmp/bosspong_remove_old_priest_6ad514bd3`.
본 트리 편집·통합·푸시는 하지 않았다. 최종 tip SHA는 커밋 후 응답에 기재한다.

## 변경 결과

생산 대사 이벤트 카탈로그를 비우고 물음표 풀은 휴식·태극 노인 2종으로 정리했다.
휴식과 태극 노인의 생산 대사·선택지·효과는 변경하지 않았다.
공용 이벤트 런타임과 5종 씰은 유지하고, 기존 태극 노인 번역을 쓰는 테스트 전용 기술자를 주입한다.
테스트용 풀 어댑터는 실제 태극 노인 선택 결과만 공용 이벤트 경로로 보내며 생산 풀에는 등록되지 않는다.

| 소유 파일 | 기준 버전 제거 위치 | 후보 위치 및 결과 |
|---|---|---|
| `godot/scripts/tower_ascent/tower_scripted_event_catalog.gd` | 65–226, 이벤트 기술자 | [64행](../godot/scripts/tower_ascent/tower_scripted_event_catalog.gd#L64), 생산 기술자 0개 |
| `godot/scripts/tower_ascent/tower_ascent_question_node_pool.gd` | 25–32, 풀 등록 | [3행](../godot/scripts/tower_ascent/tower_ascent_question_node_pool.gd#L3), v3 / v1·v2·v3 복원 |
| `godot/scripts/tower_ascent/tower_noncombat_node_background_catalog.gd` | 12–14, 58–62, 절차 경로·등록 | [22행](../godot/scripts/tower_ascent/tower_noncombat_node_background_catalog.gd#L22), 해당 배경 제거 |
| `godot/scripts/tower_ascent/tower_ascent_node_modal_localization.gd` | 7개 언어의 해당 접두사 항목 | [182행](../godot/scripts/tower_ascent/tower_ascent_node_modal_localization.gd#L182), 35개 고유 키 × 7언어 = 245항목 삭제 |
| `godot/scripts/tower_ascent/tower_ascent_flow_economy_progress.gd` | 106–109, 131, 자국 인수·보상 분기·조회 | [103행](../godot/scripts/tower_ascent/tower_ascent_flow_economy_progress.gd#L103), `max(0, player_score - boss_score)` 단일식 |
| `godot/scripts/tower_ascent/tower_ascent_scripted_event_node.gd` | 별도 자국 전용 필드 없음 | [479행](../godot/scripts/tower_ascent/tower_ascent_scripted_event_node.gd#L479), 제거된 기술자의 방문·이력 함께 폐기 |
| `godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd` | 제거된 모달 저장본의 재진입 소비 경로 | [189행](../godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd#L189), 같은 지도 노드에서 이동 재개 |

자국은 전용 런 상태 필드가 아니라 기술자의 최종 선택 효과가 공용 이력에 기록하던 값이었다.
그 생산자와 보상 소비 분기를 모두 제거했으며, 구 저장본의 해당 방문·이력도 폐기한다.
공용 이력·조건 평가 API는 다른 이벤트의 공유 계약이므로 유지했다.
별도 비트맵이나 이벤트 ID 전용 절차 드로어 분기는 없었다. 공유 초상·그림자 드로어는 유지했다.

풀 복원은 미등록 소비 ID와 해결 기록을 버리고, 남은 해결 기록의 generation을 순서대로 정규화한다.
구 3종 풀의 소진 상태도 현행 2종 크기에 맞춰 복원한다.
등록된 ID의 중복, 잘못된 모달 종류, 세대 순서 등 기존 유효성 검사는 유지한다.
제거된 이벤트 화면에서 저장된 전체 런은 추가 지급·비용 없이 이동 화면으로 돌아간다.
이동 화면은 원래 저장 불가 구간이므로, 다음 MAP_TRANSITION에서 재저장·재복원을 검증했다.
그 마지막 이동 검사는 테스트 전용 비행의 바람을 차분한 상태로 고정한다. 바람 궤적 검증을 주장하지 않는다.

## 실행한 씰과 검사 수

숫자는 `_expect`의 실제 실행 횟수다. 기준 소스를 임시 패치로 적용해 5종을 실행한 후
후보를 다시 적용했다. Git reset/checkout/stash는 사용하지 않았다.

| 공용 씰 | 변경 전 | 변경 후 | 감소량 |
|---|---:|---:|---:|
| `tower_ascent_scripted_event_smoke` | 134 | 157 | 0 (+23) |
| `tower_scripted_event_currency_fx_smoke` | 51 | 51 | 0 |
| `tower_scripted_event_dialogue_line_smoke` | 41 | 41 | 0 |
| `tower_event_combat_lifecycle_smoke` | 70 | 70 | 0 |
| `tower_scripted_event_shadow_portrait_smoke` | 98 | 98 | 0 |
| 합계 | 394 | 417 | 0 (+23) |

- 복원 호환·2종 소진 씰: [544행](../godot/tests/tower_ascent_scripted_event_smoke.gd#L544).
  v2 소비 ID 단독 잔존, v2 해결 기록 포함 소진 상태, v1 호환, v3 왕복, 알려진 중복 ID 거부,
  3·4·5번째 물음표의 휴식 폴백, 제거된 방문·이력 폐기를 검사한다.
- 전체 런 복원 씰: [601행](../godot/tests/tower_ascent_scripted_event_smoke.gd#L601).
  실제 지도 이동 → 저장본의 제거 이벤트 모달 재현 → 복원 → 같은 노드 이동 재개 →
  다음 안정 구간 저장·복원, 재화 불변을 검사한다.
- 역방향: 풀 복원의 미등록 소비 ID `continue`를 임시 `return false`로 바꾸면
  래퍼 exit 1, `PASS=0 FAIL=1 TOTAL=1`. v2 복원 2종 및 전체 런 복원이 실패했다.
  원복 후 래퍼 exit 0, `PASS=1 FAIL=0 TOTAL=1`, 검사 157회 GREEN.
- 풀 파일의 역방향 전·원복 후 SHA256:
  `B6BDB08825FF915140098E466058B61FDCEDB076F2A7571D521A676ECC9E59C6`.

최종 확장 스모크는 위 5종에 `tower_ascent_question_node_pool_smoke`,
`tower_event_encounter_registry_smoke`, `tower_event_encounter_display_name_smoke`,
`ui007_node_modal_unified_button_smoke`, `stage_debug_picker_npc_tab_smoke`를 더해
래퍼 exit 0, `Smoke summary: PASS=10 FAIL=0 TOTAL=10`,
`All Godot smoke tests passed.`를 확인했다.
디버그 NPC 검사는 현행 6개 진입·복귀, 풀 미소비, RNG·이동 이력 불변을 통과했다.

## 표준 게이트와 증거

| 게이트 | 결과 | 보존 로그 |
|---|---|---|
| 변경 전 공용 5종 | PASS=5, exit 0 | `D:/codex_tmp/old_priest_baseline_smokes.log` |
| 최종 확장 10종 | PASS=10, exit 0 | `D:/codex_tmp/old_priest_final_smokes.log` |
| 미등록 ID 폐기 제거 RED | FAIL=1, exit 1 | `D:/codex_tmp/old_priest_removed_discard_red.log` |
| 원복 GREEN | PASS=1, exit 0 | `D:/codex_tmp/old_priest_restored_green.log` |
| 접촉 GDScript 경고 | 20/20, 경고 0, exit 0 | `D:/codex_tmp/old_priest_warning_final.log` |
| headless load | graceful shutdown terminal, exit 0 | `D:/codex_tmp/old_priest_headless_load.log` |
| 실제 windowed Vulkan | 760×750, 캡처 12개, exit 0 | `D:/codex_tmp/old_priest_vulkan_final.log` |
| 하네스 검증기 | `agent harness verification: ok`, exit 0 | `D:/codex_tmp/old_priest_harness_final.log` |
| diff 검사 | `git diff --check`, exit 0 | 최종 작업 로그 |
| 제거된 이벤트 ID 검색 | scripts·tests·tools·docs 전체 0건 | `rg` exit 1 (일치 없음) |
| CI/pre-push | 양쪽 목록 변경 0 | `.github/workflows/godot-ci.yml`, `godot/tools/run_pre_push_checks.ps1` |

캡처 폴더: `godot/.godot/codex_captures/tower_scripted_event/`.
태극 노인 번역을 주입한 공용 이벤트 모달·초상·그림자·재화 효과 경로의 QA이며,
태극 노인의 기존 전용 이벤트를 새 콘텐츠로 변환한 것이 아니다.
캡처 픽셀 검사와 도입·최종 선택·그림자 캡처의 직접 확인을 수행했다.
생성 캐시와 캡처는 커밋하지 않는다.

준비 과정에서 소스·임포트 설정이 일치하는 캐시 2,324개와 아티팩트 2,596개를 사용했다.
첫 editor import는 접촉 경로의 타입 선언 수정 전 오류와 기준 버전의
`lingpet_mokrin_transform_registration_smoke`, `smasher_void_phantom_smoke`
컴파일 오류를 함께 보고했다. 접촉 오류는 수정했고 최종 20개 경고 검사와 load는 GREEN이다.
위 두 비접촉 테스트, 전체 경고 검사, 전체 nightly 및 전체 게임 플레이는 이번 승인 범위의 검증 결과가 아니다.

원장·아키텍처·저작 문서·관련 인계/결과 문서의 옛 이벤트 참조를 정리했다.
`docs/untracked_reference_gap_audit.md`에는 해당 이벤트 참조가 없어 무변경이다.
불씨 런타임, 기회 보석 런타임, 새 NPC, GRT, CI/pre-push 목록은 변경하지 않았다.

## 접촉 경로

```text
docs/ember_run_life_design.md
docs/feedback23_b_debug_pickers_codex_handoff.md
docs/feedback23_b_debug_pickers_report.md
docs/godot_module_ownership_ledger.md
docs/godot_port_architecture.md
docs/old_priest_event_removal_codex_report.md
docs/tower_scripted_event_authoring.md
docs/ui007_rev1_node_modal_flat_buttons_to_unified_codex_handoff.md
godot/scripts/tower_ascent/tower_ascent_flow_economy_progress.gd
godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd
godot/scripts/tower_ascent/tower_ascent_node_modal_localization.gd
godot/scripts/tower_ascent/tower_ascent_question_node_pool.gd
godot/scripts/tower_ascent/tower_ascent_scripted_event_node.gd
godot/scripts/tower_ascent/tower_noncombat_node_background_catalog.gd
godot/scripts/tower_ascent/tower_scripted_event_catalog.gd
godot/tests/support/tower_scripted_event_test_fixture.gd
godot/tests/support/tower_scripted_event_test_fixture.gd.uid
godot/tests/tower_ascent_question_node_pool_smoke.gd
godot/tests/tower_ascent_scripted_event_smoke.gd
godot/tests/tower_event_combat_lifecycle_smoke.gd
godot/tests/tower_event_encounter_display_name_smoke.gd
godot/tests/tower_event_encounter_registry_smoke.gd
godot/tests/tower_event_encounter_test_fixture.gd
godot/tests/tower_scripted_event_currency_fx_smoke.gd
godot/tests/tower_scripted_event_dialogue_line_smoke.gd
godot/tests/tower_scripted_event_shadow_portrait_smoke.gd
godot/tests/ui007_node_modal_unified_button_smoke.gd
godot/tools/feedback23_a_visual_qa.gd
godot/tools/run_tower_scripted_event_visual_qa.ps1
godot/tools/tower_scripted_event_visual_qa.gd
```
