# DC-1 이중 촉매 무혼 비용 감액 후보 보고서

- 기준선: `d29d8843f48f311a6f1b4e823ed558323dd41d7f`. 착수 때 확인한 본 트리 최신 HEAD이며, 지시문의 이전 기준선보다 사용자의 최신 지시를 우선했습니다.
- 격리 브랜치: `codex/dc1-muhon-cost-20260913`
- 격리 작업 트리: `E:/codex_tmp/bosspong_dc1_d29d8843f_20260913`
- 구현 커밋: `a2e7c744a5a73cb30e551f9563382cc4c4ce4abf`
- 이 보고서와 증거, 비무혼 이벤트의 기존 가부를 유지하는 마지막 1행 보완은 바로 다음 인계 커밋에 포함됩니다. 최종 인계 SHA는 응답에 보고하며, 착지 범위는 기준선 이후 두 커밋 전체입니다.
- 상태: **격리 후보, 관제탑 착지 대기**. 본 트리 파일 편집, 통합, 푸시를 하지 않았습니다.

## 변경 계약

이중 촉매를 보유한 동안 모든 무혼 지출에 상시 -1을 적용하며 0 아래로 내려가지 않습니다.
단일 수치는 `perk_fusion_muhon_cost_policy.gd`에 있고, 런타임 보유 목록을 통해
`runtime_perk_state.get_effective_muhon_cost`로 투영합니다. 보유 목록의 중복은 중첩 감액하지 않습니다.

표시, 구매 가능 여부, 거래는 플로우의 `_get_effective_muhon_cost`를 사용합니다.
보상 구매 API는 감액 전 목록가를 받습니다. 합일은 보물지도 감액 후 이중 촉매 감액을 적용하며,
기존 삼재개문 면제는 감액 후 양수 비용에만 적용됩니다. 기록에는 감액 전 `base_cost`,
실제 지출 `cost`, 면제 전 감액 합계 `muhon_cost_reduction`을 남깁니다.

다음 합일 +15%p 장전, 소비, 결과 필드, 체크포인트 매니페스트 필드를 제거했습니다.
구 저장의 `next_fusion_dual_catalyst` 키는 무시합니다. 확률은 보유 여부와 무관하게
20/10/70이며 빈 풀은 90/10/0입니다. 합일 안정화의 일회성 토큰, 희귀 풀, 이름, 아이콘은 유지했습니다.

KO detail과 7개 언어의 기존 짧은 설명을 갱신했습니다. 지정 EN 긴 설명은 카탈로그
`detail_en`에 보존하며, 기존 화면 설명 API에는 지정된 EN 짧은 설명이 노출됩니다.
`docs/perk_fusion_system_plan.md`와 소유권 문서를 갱신했고 역사적 feedback12 문서는 수정하지 않았습니다.

## 무혼 지출 감사

| 경로 | 실제 연결 및 검증 |
| --- | --- |
| 무공 업그레이드 | 원가 3, 4 → 보유 시 2, 3. 보상 모델과 실제 플로우 거래, 잔액 및 세 기록 필드 일치 |
| 보상 카드 | 무공 2→1, 초식 4→3, 새로고침 1→0, 가방 확장 2→1, 활주 3→2. 구매·교체·새로고침·외부 모달 완료가 원가를 거래 소유자에게 전달 |
| 합일 카드 | 원가 3에 보물지도 감액과 촉매 감액 합산, 바닥 0. 동일 화면에서 보물지도를 얻은 뒤 즉시 견적·가부·결제 갱신 |
| 능력치 수련 | 첫 비용 1→0, 다음 2→1. 무혼 0에서 첫 버튼 활성, 준비 및 거래 성공, 차감 0. 삼재개문 롤 스냅샷 불변, waived=false |
| 수련장 무공 비용 상수 | `TEMP_PHASE_C_TRAINING_MUGONG_COST`는 `tower_ascent_tuning.gd:272` 선언 1건만 존재하며 소비자가 없습니다. 가상의 구매 경로를 만들지 않았습니다 |
| 수호령 샘 기도 | 기본 0/2/4 → 0/1/3. 액션 숫자·문구·가부 및 실제 기도 거래 검증 |
| 수호령 샘 강화 | 강화 횟수 기반 원가에서 -1. 액션 숫자·문구·가부 검증, 실제 실행은 재생성한 액션의 동일 payload 비용으로 결제 |
| 타락승 초식 | 4→3. 액션 표시·가부·실제 거래 검증. 초식 교체 확정도 동일 감액 헬퍼 연결 |
| 스크립트 이벤트 | 실제 파일 `tower_scripted_event_catalog.gd`에서 muhon 검색 0건(exit 1). 현재 유료 비용은 gold 1000. 미래 무혼 비용의 표시·가부·거래는 헬퍼를 경유하도록 연결, 존재하지 않는 무혼 이벤트는 DC-1 거래 씰 대상에서 제외 |

`rg -n cost_muhon godot/scripts -g '*.gd'`의 전수 결과는
[cost_muhon_emitters.txt](qa_evidence/dual_catalyst_muhon_cost_20260913/cost_muhon_emitters.txt)에 있습니다.

| 발행자 또는 소비자 | 판정 |
| --- | --- |
| flow_economy_progress:1238 | 감액된 수련 비용 발행 |
| guardian_spring_node:645, 998 | 감액된 기도/강화 비용 발행 |
| guardian_spring_node:699 | 첫 방문 스포일러 마스킹용 0, 기존 표시 계약 유지 |
| fallen_monk_node:470 | 감액된 초식 비용 발행 |
| scripted_event_node:580 | 효과 적용 후 비용의 숫자 필드 발행 |
| node_modal_state:2620 | 공급받은 숫자를 복사하는 공용 정규화 소비자 |
| flow_renderer:8273~8278, 8345~8379 | 캠프파이어/공용 버튼 소비자. 별도 지출 발행자가 아님. rest 공급자는 기존 무료 문구와 빈 costs 사전 |
| runtime_perk_overlay_renderer:8960~8965 | 수련 액션 비용 소비자 |
| muhon_cost_glyph:8 | 주석만 일치. 양수 비용의 기존 렌더 경로 유지 |

0 비용은 수호령 샘의 기존 무료 문구 또는 공용 정규화의 빈 문구를 사용합니다.
수련 스모크는 `normalize_node_choice_cost_text`가 무료 수련 비용을 빈 문자열로 접는 것까지 확인합니다.

## 검증 결과

모든 실행은 Godot 4.6.2 저장소 래퍼로 수행했습니다. during-play 허용, BelowNormal 우선순위,
프로세스별 고유 로그를 사용했습니다. 본 트리의 에디터를 종료하지 않았고 `--import`를 실행하지 않았습니다.

| 게이트 | 실제 종료 | 결과 및 종료줄 |
| --- | --- | --- |
| 필수·갱신 씰 12개 | 0 | `Smoke summary: PASS=12 FAIL=0 TOTAL=12`, `All Godot smoke tests passed.` |
| 보조 노드/면제 회귀 6개 | 0 | `Smoke summary: PASS=6 FAIL=0 TOTAL=6` |
| DC-1 제품 경로 | 0 | `DC1 checks=176 failures=0`, `perk_fusion_dual_catalyst_muhon_cost_smoke: ok` |
| 의도적 RED | 1 | 정책 상수 1→0 임시 패치. `DC1 checks=171 failures=50`, `perk_fusion_dual_catalyst_muhon_cost_smoke: RED`, `PASS=0 FAIL=1 TOTAL=1` |
| 상수 1 복원 | 0 | 환경변수 없이 필수 12개 재실행 PASS. 최종 제품 상수는 1 |
| 마지막 이벤트 범위 보완 | 0 | DC-1 및 이벤트 씰 2개 PASS, 이벤트 스크립트 경고 0. 추가 가부 검사 조건을 muhon 키가 있는 비용으로 한정하여 기존 골드 이벤트 동작 보존 |
| headless load | 0 | 마지막 이벤트 보완 뒤에도 재실행 PASS. `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.` |
| 접촉 .gd 경고 검사 | 0 | 29개 검사, GDScript 경고 0. 이후 수정된 테스트 및 복원 정책 2개 재검사도 0 |
| Vulkan 실창 | 0 | `DC1 Vulkan captures=3 size=2020x1246 content_scale=DISABLED`, `DC1 Vulkan visual QA passed.` |
| harness | 0 | 격리 트리의 ignored skill mirror 생성 후 `agent harness verification: ok` |
| immutable focused inventory | 0 | tests=501, missing=5, allowed=5, new=0, stale=0, errors=0 |
| diff check | 0 | 구현 및 최종 문서 경로의 공백 오류 없음 |

필수 12개: dual_catalyst_muhon_cost, outcome_rules, result_builder, state, dowsing_goggles_bonus,
byproduct_catalog, runtime_perk_fusion_modal_integration, tower_ascent_taiji_elder_node,
tower_reward_runtime_mutations, tower_combat_checkpoint, feedback19_cd2_rare_ascension_icon_wiring,
treasure_map_fusion_cost. 파일 이름의 `_smoke.gd` 접미사는 생략했습니다.

보조 6개: tower_ascent_training_node, tower_training_timing_judgment,
tower_ascent_guardian_spring_node, tower_ascent_fallen_monk_node,
feedback19_cd_samjaegaemun_muhon_waiver, tower_ascent_scripted_event.

RED는 보유 상태의 보상 가격, 실제 결제 및 기록, 첫 수련 활성/거래, 기도/강화/초식 비용까지
실패시켰습니다. 일부 정상 처리 후 검증이 건너뛰어져 총 검증 수가 176에서 171로 줄었습니다.
별도 제품 환경변수 우회는 추가하지 않았습니다.

## 기준선 실패 및 환경 복구

초기 보조 회귀 래퍼는 12 PASS/4 FAIL, 종료 1이었습니다. 격리 트리의 추적 중인 제품·테스트
변경을 임시 역패치하여 `git diff --numstat -- godot/scripts godot/tests`가 빈 상태인 것을 확인하고,
동일 4개를 기준선에서 실행했습니다. 4개 모두 실패를 재현한 뒤 후보 패치를 복원했습니다.

- 카탈로그 씰은 실제 15개 풀에 대해 옛 14개 개수를 기대했습니다. 풀 데이터는 그대로 두고
  필수 씰의 개수 기대를 15/12/14로 맞췄습니다.
- 다우징/보물지도 문구 씰은 이미 `fine_print`로 옮겨진 내용을 `detail`에서 찾고 있었습니다.
  현재 설명 필드를 검사하도록 씰을 정정했습니다.
- 보물지도 테스트의 가짜 플로우와 실제 플로우 fixture는 새 원가 입력 계약과 런타임 registry를
  반영했습니다. 실제 제품 가격 결정을 모사하는 가짜 플로우도 이를 적용하며 최종 씰 PASS입니다.
- `tower_reward_pick_upgrade_rework_smoke.gd`의 3개 실패(유효 경지 비교 카드,
  전체 경지 3열 배열, 새로고침 후 Vision의 원래 보스 burn identity)는 기준선/후보에서 동일합니다.
  이 배치에서 해당 제품/UI와 씰을 변경하지 않았습니다. **이 확장 씰은 baseline RED로 남습니다.**

초기 캐시 미완성 오류는 후보 전용으로 source/.import 해시가 일치하는 캐시를 복사하여 해소했습니다.
약 3.69 GiB이며 선언 예산 12 GiB 이내입니다. 누락된 nekuring cutin도 기존 다른 트리에서
source/.import 해시가 일치하는 821398-byte 캐시만 읽어 복사했습니다. 어떤 캐시도 커밋하지 않습니다.
Vulkan 최종 로그에는 비동기 prewarm 지연 경고가 남지만 serious error는 0이며,
이는 프레임 성능 측정 또는 전체 아트 품질 승인 자료가 아닙니다. 전체 nightly는 실행하지 않았습니다.

## 실창 증거와 락스텝

- [upgrade_owned.png](qa_evidence/dual_catalyst_muhon_cost_20260913/upgrade_owned.png):
  실제 보상 업그레이드 렌더러, 비용 숫자 2.
- [upgrade_unowned.png](qa_evidence/dual_catalyst_muhon_cost_20260913/upgrade_unowned.png):
  같은 화면 미보유 대조, 비용 숫자 3.
- [training_owned_free.png](qa_evidence/dual_catalyst_muhon_cost_20260913/training_owned_free.png):
  무혼 잔액 0, 첫 수련 활성, 비용 문구 없음.

세 장 모두 2020×1246 Vulkan 실창입니다. 기준선 업그레이드 버튼은 비용을
`강화 비용: 무혼 N` 텍스트로 그리는 기존 UI이며 그 비용 숫자를 확인했습니다.
보유/미보유 두 이미지의 차이는 비용 숫자 영역 (1427,1160)~(1435,1170)에만 있습니다.
캡처 도구는 실제 모델/렌더러를 사용하며 입력 상태는 고정 fixture입니다.

CI와 pre-push에 `res://tests/perk_fusion_dual_catalyst_muhon_cost_smoke.gd`를 각각
카탈로그 씰 다음에 정확히 1회 추가했습니다. 두 목록은 **501/501 순서까지 일치**합니다.
[락스텝 diff](qa_evidence/dual_catalyst_muhon_cost_20260913/lockstep_diff.txt)와
[immutable inventory](qa_evidence/dual_catalyst_muhon_cost_20260913/inventory.txt)에 증거를 보존했습니다.
기존 allowlist 5건에는 손대지 않았습니다.

[증거 manifest](qa_evidence/dual_catalyst_muhon_cost_20260913/manifest.json)에 캡처/래퍼 로그 해시가 있습니다.
`required_final.txt`, `additional_final.txt`, `intentional_red.txt`, `headless_load.txt`,
`warning*.txt`, `visual_final.txt`, `baseline_smokes.txt`에 관측한 래퍼 종료 코드와 출력을 함께 보존했습니다. 텍스트 증거는 UTF-8/LF로 변환하고 줄 끝 공백만 정규화했습니다. 마지막 로드 재검사는 `headless_load_final.txt`입니다.
