# 피드백24 배치 A 구현·검증

기준선: 작업 시작 시 최신 HEAD `ed6d56923`. 격리 브랜치: `codex/fb24-a-numbers-20260911`.
작업 트리: `C:/codex_gate_trees/fb24_a_numbers_20260911`.
본 트리의 파일 편집·통합·푸시는 하지 않았다. 이 문서를 포함하는 격리 커밋이 검토 후보이며, main 반영을 뜻하지 않는다.

## 변경과 생산 경로

| 항목 | 변경 | 소유자·확인한 소비 경로 |
|---|---|---|
| A1 | 강자의 여유 및 지정된 7개 언어 이름 | `ember_localization.gd` → 보상 오퍼·렌더러. Godot 내 이전 7개 명칭 검색 0건 |
| A2 | 런 구매 비용 1/2/3/4/5 | `tower_ascent_flow_map_progress.get_reward_pick_context`가 구매 횟수 전달 → `tower_reward_pick_offer_builder` → 기존 reward_pick_cost 결제·표시·삼재개문 면제 경로. 5회 구매 후 오퍼 없음; 구매 2 저장·복원 후 실제 빌더 비용 3 |
| A3 | 체력 수련 10종 +50%, 수납 1 유지; 성공 비용 1/2/3/... | `physique_training_catalog`, `tower_ascent_tuning` → 경제 진행·수련 카드·능력 적용. 99개 표시/적용 행렬, 소수 표기, 포화·천장, 실제 수련 비용 및 저장 왕복 확인 |
| A4 | 비각축기 50/100/170%, 초과 레벨당 +35%p | `runtime_perk_progression`·카탈로그 → `mythic_item_knee_pads_runtime`. Lv.4=205%. +35는 인계문 제안값이며 조정 가능한 데이터 |
| A5 | 휴식 시 초당 최대 생명력의 1%, 기본 완충 100초 | `lingpet_duration_state.advance_pool`. 소환 중 소모, 재소환 30% 문턱 및 기존 회복 배율 유지 |
| A6 | 팔자윷 획득 회수·저장 정화, 파일 보존 | 카탈로그 deny → 필드/Pandora/뽑기·크레인 후보; 상점 가격/저장 재고·디버그 제거. 슬롯 인덱스 유지한 빈 슬롯 복원. v1 전투 체크포인트 주사위 필드는 읽되 적용하지 않고 초기화. 두 모달 진입 차단 |
| A7 | 불씨 모드 승리 무혼 = boss_max | `tower_ascent_flow_economy_progress.apply_victory_margin_reward` → 잔액·보상 화면 행·기록. `amount`와 `boss_ember_total` 기록. 비불씨 점수 차 식은 그대로 |

A3 값: 회기보 6, 수세결 9, 비천보 4.5, 유운보 4.5, 철심공 7.5, 철산공 3,
태허심법 45, 격기심법 10.5, 순환결 10.5, 조식심법 4.5. 수납은 1, 무공 수련 비용은 2 유지.

A4 실제 타격 검증 중 기준선에 존재하지 않는 `apply_gold_digger_gauge_bonus` 호출을 발견했다.
금광부의 현재 금화 보너스와 관계없는 죽은 기력 호출 1줄을 무릎보호대 소유자에서 제거해 실 타격 경로를 복구했다.
다른 모듈의 같은 이름 호출은 이번 변경 범위 밖이다.

A7의 `get_clear_bonus/clear_bonus_for` 티어 함수는 삭제했다.
`entry_ember_max`는 `tower_combat_score_checkpoint.gd`의 v1 체크포인트 소비가 남아 있어 호환 필드로 유지했다.

## 회복 시간

회복 배율 1, 시작 생명력 0, 휴식 상태에서 실제 `advance_pool` 호출로 확인했다.
100초는 인계문 제안 기준이며 모든 최대치에서 동일하다. 배율 2에서는 50초다.

| 최대 생명력 | 초당 회복 | 완충 시간 |
|---:|---:|---:|
| 35 | 0.35 | 100초 |
| 50 | 0.50 | 100초 |
| 60 | 0.60 | 100초 |
| 150 | 1.50 | 100초 |
| 200 | 2.00 | 100초 |

## 검증 결과

최종 집계는 아래 증거 파일의 터미널 행과 래퍼 종료 코드로 판정한다.
보존 로그는 UTF-8로 옮기고 행 끝 공백만 정리했다. 원본 로그는 `C:/codex_gate_trees/fb24_a_*.log`에 남아 있다.

- 관련 최종 스모크 23개: `PASS=23 FAIL=0 TOTAL=23`, 래퍼 종료 0 ([전체 로그](qa_evidence/feedback24_a_20260911/final_smoke.txt)).
- 저장 복원 후 A2 실제 오퍼 비용 검사 추가 실행: `PASS=1 FAIL=0 TOTAL=1`, 종료 0 ([로그](qa_evidence/feedback24_a_20260911/saved_offer.txt)).
- 변경 GDScript 36개 경고: 종료 0, 경고 없음. 이후 추가한 저장 오퍼 검사 1파일도 재검사 종료 0 ([36개](qa_evidence/feedback24_a_20260911/warning.txt), [추가 검사](qa_evidence/feedback24_a_20260911/warning_saved_offer.txt)).
- 헤드리스 로드: `Godot headless load check passed.`, 종료 0 ([로그](qa_evidence/feedback24_a_20260911/load.txt)).
- CI/pre-push 스모크 목록: 각각 464개, 차이 0. 새 배치 씰을 양쪽에 추가했고 기존 씰은 삭제하지 않았다. 전체 CI·nightly를 실행했다는 의미는 아니다.
- `git diff --check`: 종료 0.

### 항목별 역방향 검증

각 변조는 격리 트리에서 단독 적용했다. 각 RED 래퍼 종료 1과 `PASS=0 FAIL=1 TOTAL=1`,
복원 후 GREEN 종료 0과 `PASS=1 FAIL=0 TOTAL=1`을 확인했다.
증거 디렉터리의 `reverse_A1.txt`~`reverse_A7.txt`, `green_A1.txt`~`green_A7.txt`에 보존했다.

| 항목 | 변조 | 의도한 실패 |
|---|---|---|
| A1 | 영어 이름만 Victor's Respite로 복구 | en 이름 불일치 |
| A2 | 오퍼 비용 리터럴 2 | 구매 0/2/3/4회 비용 불일치 |
| A3 | 성공 비용 STEP=2 | 성공 1~4회 비용 불일치 |
| A4 | 18/41/70, 초과 +12.5 | Lv.1~4 불일치 |
| A5 | 절대량 초당 1/3 복구 | 최대치별 같은 비율·100초 완충·배율 검사 실패 |
| A6 | deny에서 제외하고 필드 후보 복구 | 카탈로그·필드/Pandora·뽑기·저장 상점·구 모달 진입 실패 |
| A7 | 이전 실점 티어 식 복구 | boss_max=3, 실점=4/입장 최대=7 사례에서 보상 2; 신규 기대 3 및 잔액·표시·기록 실패 |

### 실 렌더

두 래퍼 모두 Vulkan 모바일 렌더러, 실제 창 캡처, 종료 0.
캡처 PNG는 2020×1246이며 뷰어에서 글자·하단 비용·소수 표기를 확인했다.

- [A2 두 번째 구매 비용](qa_evidence/feedback24_a_20260911/a2_second_offer_muhon_2.png): 실제 오퍼 빌더와 보상 렌더러를 사용한 fixture. 강자의 여유 하단 “무혼 2”. 다른 카드 카탈로그는 테스트 fixture이므로 전체 게임 미술 승인 증거로 확장하지 않는다. [래퍼 로그](qa_evidence/feedback24_a_20260911/visual_a2.txt)
- [A3 수련 카드](qa_evidence/feedback24_a_20260911/a3_training_numbers.png): 기존 수련 QA의 실제 화면. 태허 45/최대 67.5, 유운·비천 4.5/최대 6.8, 철산 3/최대 4.5 및 1무혼 비용. [래퍼 로그](qa_evidence/feedback24_a_20260911/visual_a3.txt)

## 별도 기준선 RED·범위 제한

- `active_item_hq_icon_collection_smoke`: 배치 후보에서 팔자윷 회수 검사는 통과하지만 숙련 영약·우유·치즈 3종 아이콘 비교 5건 실패.
  관련 카탈로그와 검사 파일을 HEAD 원본으로 되돌린 상태(`git diff --exit-code` 0)에서도 같은 5건이 발생했다.
  원본 검증 후 배치 변경은 복원했다. 기준선 래퍼 종료 1, `PASS=0 FAIL=1 TOTAL=1` ([기준선 로그](qa_evidence/feedback24_a_20260911/icon_baseline.txt)).
- 하네스 검증: 생성된 ignored 스킬 미러 동기화 후에도 2건, 종료 1 ([로그](qa_evidence/feedback24_a_20260911/harness.txt)).
  기준 HEAD에 `tools/remove_completed_agent_worktree.ps1`가 없으며,
  변경하지 않은 `docs/agent_operating_posture.md`에 `docs/agent_storage_lifecycle.md` 경로가 없다.
  검증기와 이 입력은 이번 diff에 없고, 배치 A와 별도로 남겼다.
- 잔존 주사위 패들 효과 검사 fixture의 부트 반복 한도 32가 현재 준비 사다리보다 짧아 발생한 실패는
  테스트 한도를 256으로 늘려 해결했다. 실제 완료 플래그·중복 호스트·재부트 검사는 유지한다.
- 전투 체크포인트 검사는 실제 디스크 저장/재시작을 포함한다. 로그의 의도적 timeout·write failure는 실패 모달의 음성 검사이며 terminal failure와 구분한다.
- 독점 성능 측정과 전체 nightly는 미실행. 다른 세션의 LANE_BUSY 소유권을 건드리지 않았고, 허용된 래퍼의 BelowNormal/고유 로그 경로를 사용했다.
- 캐시는 소스 및 .import 일치 검증 후 격리 트리에만 복사했다. 실행 중인 사용자 게임·에디터를 종료하거나 headless import하지 않았다.

## 팔자윷 참조와 변경 경로

[전수 참조 분류](feedback24_a_mystic_dice_reference_audit.md): 기준선 실측 80파일
(인계문 78과 차이). 런타임·호환 28, 표시·캡처 16, 획득·오퍼 정책 8, 씰 28.
모듈·렌더러·아이콘·CATALOG_ORDER는 보존했으며 2단계 삭제는 수행하지 않았다.

정확한 변경 경로는 동봉한 [allowlist](qa_evidence/feedback24_a_20260911/changed_paths.txt)에 기록한다.
