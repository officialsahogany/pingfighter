# M5 후보 검증 보고서 — 성능 수용 대기

기능 스모크 `PASS=4 FAIL=0 TOTAL=4`, 실행 프로세스 exit **0**.
신규 씰 두 개의 역방향은 각각 `PASS=0 FAIL=1`, exit **1**로 예상한 결함을 탐지했다.
최종 headless load와 변경 GDScript 경고 검사는 exit **0**.
성능 A/B는 **0/3쌍**, `performance_accepted=false`다.

## 후보 위치와 변경

- 작업트리: `E:/codex_tmp/bosspong_m5_sync_17b5f0210`
- 브랜치: `codex/m5-mythic-sync-20260911`
- 기준/후보 HEAD: `17b5f0210c9a51a42245f89e1b257b06c34ee79e`
- 미커밋 19경로 후보. 실제 index에는 변경을 넣지 않았다. 본 트리 파일 편집,
  병합, 커밋, push는 수행하지 않았다. 작업 중 다른 세션의 main HEAD 이동은 별개다.

기준 커밋은 이미 F4 transient 경로를 포함한다. M5는 12개 계열의 입력 변경을
getter 호출 전에 판별하고, 바뀐 계열을 투영한 뒤 변경된 owner 필드만 쓴다.
활성화/모달의 full sync는 진입·구성 변경 경계에 유지하고 안정 프레임의 반복을 줄인다.
라그나로크 단독 경로는 두 boolean만 검사한다. 여섯 gold-award adapter는
Script/method 공용 arity 캐시를 사용한다. 생산 owner와 계약은
[동기화 계약](stutter_m5_owner_sync_contract.md), architecture와 ownership ledger에 기록했다.

장착·해제·획득·restore·reset의 명시적 full sync, snapshot 키 집합,
owner 교체·무효화, 중첩 배열 같은 크기 변경과 마지막 원소 제거를 보존했다.
공개 값의 정밀도와 갱신 주기를 낮추지 않았다.

## 검증과 실제 경계

증거 루트: `D:/tmp/stutter_audit_0902/m5_sync_20260911`.

| 검사 | 결과 / 실제 exit | 증거 |
| --- | --- | --- |
| M5 sync, M5 arity, 기존 F4, round-start | PASS 4 / FAIL 0, exit 0 | `focused_final_v3.log` |
| sync 역방향 | 의도적 RED, exit 1 | `reverse_sync_final_v2.log` |
| arity 역방향 | 의도적 RED, exit 1 | `reverse_arity_final.log` |
| 변경 GDScript 13개 | 경고 없음, exit 0 | `warning_final.log` |
| 마지막 게이트/모달 테스트 수정 | 2개 재검사 경고 없음, exit 0 | `warning_gate_modal.log` |
| 전체 headless load | PASS, exit 0 | `headless_load_v6.log` |
| harness verifier | 기준 커밋 문제 2개, exit 1 | `harness_verify_v2.log` |
| CI/pre-push 작업 파일 목록 | 순서 포함 469개 일치, 중복 없음 | `candidate_manifest.json` |
| 범위 diff / 패치 역적용 검사 | exit 0 / exit 0 | `candidate_manifest.json` |
| 성능 3쌍, Vulkan 성능 재현, nightly | 미실행 | 수용 미완료 |

sync 역방향은 실제 게이트가 timer `9` 변경을 건너뛰어 `10`을 남기는 결함을
차등 검사로 탐지한다. arity 역방향은 공용 캐시를 꺼서 metadata 조회가
`2 → 36`으로 증가하는 것을 탐지한다. 실제 RuntimePerkState를 대상으로 한
여섯 adapter의 단일 조회 씰도 RED가 된다. 역방향 환경은 `finally`에서 복구했고,
그 뒤 최신 네 개 스모크가 모두 GREEN이었다. wrapper의 실제 프로세스 exit와
집계 및 `All Godot smoke tests passed.`를 함께 확인했다.

모달과 라그나로크 단독 scope가 겹칠 때 초기 후보의 분기 순서가 달랐던 문제도
교차 조건 씰로 확인했다(`modal_ragnarok_before_fix.log`, exit 1).
기존 라그나로크 우선순위를 마지막 프레임까지 보존하도록 수정했고,
최종 GREEN에는 이 동시 활성화/종료 검사가 포함된다.

headless v1~v4의 누락 리소스/MT-B 마스크 오류는 격리 트리 materialization 문제였다.
기준 커밋의 원본·import 설정과 일치하는 소량 리소스 및 파생 캐시만 준비해 v5/v6가 통과했다.
v6에는 누락된 `penguin_logo_wave.png` 경고 하나가 남는다. 전체 리소스 또는 렌더
수용을 이 통과로 대체하지 않는다. headless `--import`나 전체 캐시 복사는 하지 않았다.

harness 두 오류는 기준 HEAD에도 `tools/remove_completed_agent_worktree.ps1`이 없고,
`agent_operating_posture.md`에 storage lifecycle 연결이 없는 것에 대응한다.
새 씰 목록의 불일치가 아니다. skill mirror는 64파일 생성·검증이 통과했다.
새 테스트가 미추적이므로 committed inventory 검증은 아직 수행하지 않았다.

## 성능 판정에 남은 일

관리자 발급 레인 토큰 파일·허용 시간과 run7 원본 로그/로드아웃이 제공되지 않았다.
레인 acquire/release 및 토큰 생성 없이 대기한다. 입력 확인 전 임의 helper benchmark를
run7 수용 결과로 대체하지 않았다. 사용자가 제시한 825µs와 0.445ms는 재측정하지 않았다.

계약에 A→B, B→A, A→B 세 쌍, 레그별 min-of-5, 모든 원시 반복과 무효 시도 보존,
동일 loadout/renderer/display/source 및 경합 판정을 사전 고정했다. 각 유효 쌍의 B에서
mythic sync ≤0.2ms, air_strike ≤0.1ms를 확인해야 한다. 현재 입력 배열 비교 비용이
남아 있으므로 목표 달성을 주장하지 않는다. arity의 첫 cache miss 비용도 남으며,
같은 Script 리소스의 in-place reload에는 명시적 invalidate/clear가 필요하다.

초기 전체 checkout은 저장 공간 예산 때문에 중단하고 source 중심 격리 트리로 전환했다.
소량의 검증용 의존성 복구는 완료했지만 실제 run7 렌더 재현에 필요한 추가 리소스는
대상을 확인하고 저장 공간 예산을 다시 검사해야 한다. 현재 트리의 작업 외
materialization 상태를 M5 소스 변경으로 취급하거나 broad-stage하면 안 된다.

## 보존 패키지

`owned_paths.json`의 정확한 19경로를 `m5_candidate_final.patch`와
`candidate_manifest.json`에 보존했다. 각 파일과 패치의 SHA-256, 기준 HEAD,
index 무변경, 목록 검사, 패치 역적용 검사를 기록한다. 실제 staging이나 commit은 하지 않는다.
초기의 `m5_pending_tracked_edits.patch`와 `prepare_m5_patch.py`는 최종 수정 전 자료로,
최종 패키지에 의해 대체되었다. 이전 실패/역방향 로그는 삭제하지 않는다.
