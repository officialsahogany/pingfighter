# 회귀수리 0903 R5 — HEAD-RED 372건 근본원인 진단과 배치 색인

- 발행: 관제탑 2026-09-03. 기준 HEAD `804be130d`.
- 입력: `docs/regression_baseline_0903_head_measurement_report.md`(R2 격리 측정, HEAD `a040e5a05`).
- 방법: 372건을 18개 수리 레인으로 나눠 레인당 진단 1 + 적대적 검증 1, 총 36에이전트 병렬.
  에이전트는 읽기 전용 정적 고고학만 수행했다(Godot 실행·파일 편집 금지).
- 산출: 145클러스터가 372건 중 365건을 덮는다. 클러스터 전량은
  `docs/regression_baseline_0903_evidence/r5_head_red_clusters.csv`.

## 결론 — 코드가 아니라 착지 규율의 문제다

| 분류 | 클러스터 | 테스트 | 비중 |
|---|---:|---:|---:|
| 반쪽-랜딩 슬라이스 | 60 | 175 | 47% |
| 구식 테스트 | 65 | 154 | 41% |
| 진성 회귀 | 10 | 13 | 3.5% |
| 미상 | 4 | 12 | 3% |
| 자산 공백 | 3 | 5 | 1% |
| 이미 수리됨(R1) | 3 | 6 | 1.5% |

**진성 회귀는 13건뿐이다.** 나머지는 커밋된 트리가 그 트리에 없는 심볼을 참조하거나(반쪽-랜딩),
커밋된 씰이 이미 바뀐 계약을 붙잡고 있어서(구식 테스트) 생긴다.

### 유입 경로

좁은 제목을 단 대량 커밋 2건이 소비자·씰만 착지시키고 소유자를 남겼다.

| 커밋 | 날짜 | 제목 성격 | 파일 | scripts | tests |
|---|---|---|---:|---:|---:|
| `c2cc477a6` | 8/17 | "퍽 WIP 통합 스냅샷 착지" | 1,076 | 286 | 168 |
| `ee86a6e41` | 7/25 | 볼 가속 상수 1줄 수정 | 477 | 99 | 105 |

기존 방어선 `docs/untracked_reference_gap_audit.md` 는 `res://` 경로 리터럴만 본다. 이번 사고는
메서드·상수·시그니처 수준이라 그 감사를 통과했다. R5-F 가 그 공백을 메운다.

## 최대 단일 레버

| 착지 후보 | 해소되는 HEAD-RED |
|---|---:|
| `godot/scripts/stages/stage2/stage2_*_state.gd` 6종 (+테스트 16) | 26 |
| `godot/scripts/core/battle_scene_frame_controller.gd` 3-way 재구성 | 13 |
| `godot/scripts/characters/commando_supply_drop_state.gd` 1파일 | 13 |
| 탑 등정 수직 슬라이스 테스트 하네스 1건 | 약 37 |
| 결과화면 핸들러 레지스트리 씰 재작성 | 14 |

## 배치

| 배치 | 우선 | 성격 | 대상 |
|---|---|---|---:|
| [R5-A](regression_repair_0903_r5a_half_landed_group1_codex_handoff.md) | P0 | 반쪽-랜딩 착지 검증 (검증 확정) | 50 |
| [R5-B](regression_repair_0903_r5b_half_landed_group2_codex_handoff.md) | P0 | 반쪽-랜딩 착지 검증 (재현 선행) | 38 |
| [R5-C](regression_repair_0903_r5c_tower_slice_fixture_codex_handoff.md) | P1 | 탑 슬라이스 게이트 공용 하네스 | 약 37 |
| [R5-D](regression_repair_0903_r5d_stale_seal_rewrite_codex_handoff.md) | P1 | 구식 소스-문자열 씰 재작성 | 21 |
| [R5-E](regression_repair_0903_r5e_rebalance_stale_tests_codex_handoff.md) | P1 | 3성 개편·리브랜드 기대값 갱신 | 약 33 |
| [R5-F](regression_repair_0903_r5f_symbol_integrity_gate_codex_handoff.md) | P0 | 재발 방지 심볼 무결성 게이트 | 도구 |

여섯 배치는 파일 교집합이 거의 없어 병행 가능하다. 예외는 `sage_ring_port_smoke.gd` 와
`transcendent_crown_port_smoke.gd`(R5-B·R5-C 공유), 스테이지2 디렉터리(R5-A·R5-D 공유)다.
공유분은 선행 배치 착지 후 재실행으로 최종 판정한다.

## R6 로 미루는 것

- **진성 회귀 13건.** R5-A~E 착지 뒤 재측정해야 실제 잔여가 확정된다.
- **미상 12건.** 두 트리에서 동일하게 실패하며 원인 미귀속.
- **자산 공백 5건.** 미추적 참조 공백 5건 중 4건은 R5-B 계열로 흡수될 수 있다.
- **`angel_blessing_catalog_smoke` 신화 퍽 13 vs 14** — 설계 판정이라 R5-E 에서 조사만 한다.
- **`runtime_perk_icon_renderer.gd` 은퇴 아이콘 경로 재추가** — 검증자가 "의도적·문서화됨" 으로 판정했다.
  되돌리기 지시가 아니라 사용자 결정 요청 대상이다.
- **매달리는 테스트 4건.** 무한 정지가 아니라 가드 상한 2만 회 루프다. R4 의 300초 상한이 이미 봉쇄하지만
  가드 값 자체를 줄여야 한다.

## 검증자가 잡은 진단 오류

적대적 검증 18건이 전량 회신했고, 그중 1건 `refuted`, 6건 `reclassify`, 25건 `confirmed` 이다.
개별 정정 사항은 클러스터 CSV 의 `verify_verdict` 열과 각 배치 지시문 본문에 반영했다. 대표 3건.

- `plaza_academy_menu_smoke.gd` 를 탑 슬라이스 클러스터에 넣은 것은 오탐이다(R5-C 에서 재판정).
- `chosik_slot_full_swap_offer_smoke.gd` 의 착지 경로는 무효다. 그 파일은 클린이라 착지할 것이 없다.
- `runtime_perk_icon_renderer.gd` 의 은퇴 경로 재추가는 근거 주석과 함께 의도적으로 이뤄졌다.
  "실수로 되살아났다" 는 진단은 기각됐다.
