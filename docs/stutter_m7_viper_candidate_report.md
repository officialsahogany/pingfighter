# M7 후보 — 기능 봉인 통과, 실판 수용 미완료

실판 집계: **`M7_LIVE_AGGREGATE=UNRUN pairs=0/3 exit=2`**.
정상 탑 진입 파일럿 B7은 wrapper/engine exit **0**, 오류 **0**으로 끝났다.
유효 전투 2,493프레임에서 player+ball 합 **1.015165ms/프레임**이므로
**0.5ms 목표를 달성하지 못했다**. 이는 계측 ON 단일 파일럿이며 A/B 수용 증거가 아니다.
더블링은 1/2,493(0.0401%)였지만, 이 수치로 run8의 40%가 개선됐다고 주장하지 않는다.

## 격리 범위

- 기준: `73c911437d0c24c8d14b5be2b46163cafe1285cb`
- 브랜치: `codex/m7-viper-physics-20260911`
- 최초 기능 후보: `1a96ab58d7ff6bcb065024e701dc93903c438442` (15개 경로)
- 작업트리: `C:/codex_gate_trees/m7_viper_73c911437_20260911`
- 증거: `D:/tmp/m7_viper_20260911`
- 추가 생산 계측 및 수집·집계 도구는 같은 브랜치 후속 후보에 보존한다.
- 본 트리 파일 편집·스테이징·병합·push는 하지 않았다. LFS/import 복사본은 커밋에서 제외한다.

## 변경과 실제 비용

전체 스킬 snapshot 대신 7개 입력의 좁은 제트팩 투영을 재사용한다.
공 충돌 투영은 모든 소비 입력을 비교하고, 분신이 있으면 매번 재생성해 중첩 상태 변경을 보존한다.
제트팩 용량 계수는 유효 레벨이 바뀔 때 계산한다. 레벨 조회와 동적 타이머는 계속 실행한다.
스킬 발동 상수 묶음을 재사용하고, 무동작이 입증된 발동 경로는 인자 사전 생성 전에 거른다.
입력·이동·충돌·RNG·오디오/효과 정리는 건너뛰지 않는다. 자세한 입력/소유자는
[계약](stutter_m7_viper_physics_contract.md)에 있다.

실판에서 player deps에는 로거가 없었으므로 PROFILE ON일 때 registry에서 한 번 연결했다.
공유 이동도 `shared.*`로 나눴다. 파일럿 B7의 호출별 진단은 다음과 같다.
이는 유효 전투만의 평균과 모집단이 다르며 부모/자식 비용을 더하면 안 된다.

| 생산 경로 | 관찰 | 의미 |
| --- | --- | --- |
| 공유 이동 → dash update | 약 105us/호출 | 대시 재충전·후딜 계수를 조회하고 토큰/이동 상태를 갱신 |
| 공유 이동 → dash input | 약 11us/호출 | 키 해제, 대시 가능 여부와 비용 검사 |
| 공유 이동 → horizontal movement | 약 8us/호출 | 실제 가속·감속·위치 갱신 |
| Viper 제트팩/스킬 | `jetpack.*`, `skill_runner.*` | 용량, 수직 상태, FX, 입력·각 발동 delegate 분리 |
| 공 컨트롤러 | `ball.context.*`, 기존 `ball.update.*` | 9개 상태 소유자의 투영과 공통 이동 적용·충돌 계산 분리 |
| pre/post wall-leap 관찰자 | `observer.cached_lookup/availability` | 비활성 경로는 이미 즉시 반환; 기존 run8 합계 약 28.55us |

즉 controller 전체를 Viper 전용 정적 재계산으로 볼 수 없다. 공유 대시 계수 및 공통
공 이동/충돌의 잔여 비용은 이번 후보에서 의미를 바꾸는 우회로 줄이지 않았다.
최종 0.5ms 목표를 충족하려면 이 잔여 비용에 대한 추가 개선과 재측정이 필요하다.

## 검증 영수증

| 검사 | 결과 | 로그/증거 |
| --- | --- | --- |
| 최적화 기능 9개, 후보/기준 모드 각각 | PASS 9 / FAIL 0, exit 0 | `focused_final.log`, `focused_baseline.log` |
| stale revision 역방향 | 의도한 충돌 투영 불일치, exit 1 | `reverse_v1.log` |
| 최초 변경 GDScript 9개 / headless load | exit 0 | `warning_final.log`, `load_v2.log` |
| harness / CI·pre-push | exit 0; 477개 순서 일치, M7 1회 | `harness_final.log` |
| 공유 이동 계측 + 당시 live probe 경고 검사 | 2개 무경고, exit 0 | `warning_live_v3.log` |
| 정상 탑 S1 실판 파일럿 | engine/wrapper exit 0, error 0; loadout 시작/종료 동일 | `pilot_B7/` |
| 집계 경계·catch-up·로드아웃/I/O 거부 검사 | 5 tests OK, exit 0 | `test_pair_analyzer.py` |
| 최종 PowerShell 수집 wrapper 문법 | parse error 0 | 외부 검사 출력 |
| 외부 측정 잠금 거부 | exit 1, foreign flag hash 동일, 출력 디렉터리 미생성 | `blocked_admission.log` |
| 최종 live probe 경고/재실행, 3쌍 A/B | 미수행 — 외부 lane | `warning_live_final.log`, `live_pair_aggregate.json` |
| nightly 전체 | 미수행 | focused 검사를 nightly로 대체하지 않음 |

기능·역방향 봉인의 최적화 본문은 이후 변경하지 않았다. 이후 runtime 변경은 PROFILE 전용
로거 연결과 공유 이동 하위 계측이다. B7 뒤에는 수집기의 실제 전투 진입 대기,
UTC 경계/원본 해시 기록, 측정 종료 후 저장 drain, wrapper 정리를 보강했으나
그 최종 수집기 버전의 Godot 실행은 아직 차단 상태다.
기준 wrapper의 기존 8개 테스트는 BASELINE=1로 실행했다. 새 revision 봉인 자체는
테스트 내부에서 최적화 모드를 선택하므로 그 1개를 baseline 분기 검증으로 세지 않는다.

## 남은 실판 수용

run8에서 확인한 표시 조건은 Godot 4.6.2, Forward+ Vulkan/RTX5070,
3840×2160 전체화면, 모니터 144Hz, render/physics 72Hz, vsync off다.
첫 S1 loadout(스킬 4개, `unlock_nerve_strike=1`, 아이템·수호령 없음),
탑 seed `549586487`과 포도대장 정체성을 사용했다. 본 트리의 과거 dirty 아트까지
복제한 것은 아니며, A/B에는 동일한 기준 커밋의 소스/자산만 사용하도록 고정한다.

90초씩 A→B / B→A / A→B, 최소 유효 1,800프레임, 같은 프레임 모집단의
더블링 ≤20%와 controller 합 ≤500us를 모두 요구한다. 호출별 평균도 따로 보고한다.
선택적 M7 하위 계측은 원인 진단에만 켰다. 수용 비교는 양쪽 모두 PROFILE=0이고
기존 생산 로거의 설정·주기는 유지한다. 입장 규칙은 첫 페어 전에
`live_pair_policy.json`에 고정했다. 소스 해시, 로드아웃, 외부 game/editor 및
Git/LFS I/O 관찰과 페어 내 균형을 검사한다. 관찰된 I/O는 물리 디스크 인과 증명이 아니다.

자산 준비는 이제 저장 공간 때문에 막혀 있지 않다. S1 최소 계획의 독립 복사
2,702,551,521 bytes와 추가 preload 8,913,070 bytes는 원본/import/derived 해시를 확인했고
80GiB reserve를 지켰다. 사용자의 editor는 계속 열려 있었으며 headless import는 하지 않았다.

현재 차단은 2026-09-11 22:23:48 KST에 생성된 다른 세션의
`D:/tmp/stutter_audit_0902/LANE_BUSY.flag`다. 소유권을 확인할 수 없는 flag는 제거하거나
우회하지 않는다. lane이 해제된 뒤 최종 수집기 검사와 3쌍 전체를 실행해야 한다.

CLI 오류 B1, 누락 preload B2, direct-scene 진입 B3–B6, 정상 진입 B7을 모두 보존했다.
초기 누락 자산/저장 실패는 수용 가능한 빠른 leg가 아니다. B7의 4K warmup 캡처는
탑 지도이며, 앞선 B5에는 실제 S1 전투 캡처가 있다. 최종 수집기는 전투 진입 이후에
캡처하도록 보강했지만 그 보강분은 아직 실행하지 못했다.
