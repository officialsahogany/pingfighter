# P1 진행 보고 — 실측·자동 배정 미완료

## 잠정 상한 착지 후보 (2026-09-11 18:24 이후, 아래 이전 상태보다 우선)

관제탑 지정 playfield=3.170ms, stage7.pillar.total=2.040ms,
flow_update=3.19ms(coarse)를 policy의 승인된 세 축으로 기록했다.
score_event_sum은 **null**이다. 지연 캡처가 무라벨이라 score 경로 라벨이 그 비용을
포괄하지 못하므로 S5 자동저장 잔여 수리 뒤 재고한다. 전체 비용 승인으로 해석하지 않는다.

새 120초 하네스 확인 레그: M1 포함 23창, durable-to-serve 23회,
실행기 exit 0 / 소스 동결 13699 파일 전후 일치 / 정상 저장 배출.
flow=3.043100, playfield=3.150126, S7 pillar total=2.028891ms로 세 상한 안이다.
score 합계 10.140825ms는 보류 관측값으로 남겼다. 경합 IO 표본 34/46,
실행 시작 동반 Godot 2개, 반납 시 1개였다.
토큰 c338bdbe9d2c41aa8301bc788f2610bf,
경로 D:/tmp/stutter_audit_0902/LANE_BUSY.flag,
획득 18:18:03.362 KST / 반납 18:24:27.184 KST.
중간 커밋 없음. 측정 후에 테스트 기대값 및 귀속 주석을 마무리했다.

증거 `C:/codex_gate_trees/frame_cost_p1_evidence_20260911/provisional_confirmation/`의
`p1_caps_confirmation_manifest.json`, `cap_review.json`, `run7_attribution.json` 참조.
분석 판정은 **OBSERVED_WITHIN_CAPS_PARTIAL / process exit 2**다.
strict M3는 경합/비배타 조건을 계속 거부하며 그 사유를 별도로 보존한다.
새 `--frame-cost-review`는 승인 축 수치 비교를 위한 관측 검토이며 strict CI PASS를 발행하지 않는다.
strict admission을 충족한 실행에서는 세 승인 축 통과 시 `PASS_PARTIAL / exit 0`,
coverage_complete=false와 보류 score 사유를 출력한다. 일반 null 축은 계속 BLOCKED다.

run7 원본은 D:/tmp/live_play_20260910_loadout/run7_verify.log,
SHA256 b9e0056cfde7a6a1f31414bb50cc256b65c64f93aa05553ec6df7d66d58c88da.
395창 중 M1 포함 192창은 S1~S4 viper 실판이다. S7 pillar 표본이 없고
층별 flow는 3.19를 초과한다. 따라서 S7 smasher 하네스 전용 귀속을 policy/contract에 명시했다.
run7 전체가 이 상한을 통과했다거나 실판과 고정 하네스가 같은 부하라고 주장하지 않는다.
상세 층별 수치와 flow coarse 민감도는 contract의 최신 절에 있다.

P1 Python 14 tests / 기존 M1/M3/M4 25 tests 모두 exit 0.
승인된 세 축을 각각 cap+0.001ms로 바꾼 수치 역검증은 해당 축만 초과하며 exit 1.
큰 score 값도 보류 목록에 남고 전체 PASS로 바뀌지 않는 것을 확인했다.
기존 'policy는 모두 null' 테스트는 지시 변경에 맞게 부분 승인/score null 검사로 갱신했다.
이번 변경에 .gd/리소스/프리웜 수정은 없으며 직전 headless/경고 통과 증거를 재사용한다.
diff check exit 0. CI/pre-push/nightly 등록 락스텝 검사는 계속 통과하며,
공유 레인 관리자/캐시 준비기는 dde2ea8b5와 diff 0이다.
자동 CI GPU/레인 배정 미연결은 기존 제한으로 남아 있다. 착지는 관제탑이 한다.

## 관제탑 두 번째 창 실측 결과 (2026-09-11 16:29~16:43, 당시 제안 기록)

**CALIBRATION_ONLY / analyzer 실제 process exit 2 / 유효 3 of 3. 성능 PASS 아님.**
측정한 후보 HEAD는 `ab66e347ca5c9d146a7e48730d5be9a165d93628`, 생산 런타임 기준은
`dde2ea8b557268297821a128352cd12a38b9c2b8`이다. 13699 파일 동결본으로 120초 3회 실행했고,
각 실행기 exit 0, 소스 전후 일치, 실제 durable-to-serve 및 종료 배출 검증을 통과했다.
창 중간 소스 수정/커밋 없음. 상한 policy는 변경하지 않았으며 전부 null이다.
증거 루트: `C:/codex_gate_trees/frame_cost_p1_evidence_20260911/repaired_window2`.
최종 집계: `final_analysis.json`, 실제 process exit 기록에 대응하는 출력은
`final_analysis_console.log`. 첫 집계 three_leg_analysis.json도 보존했다.
콘솔 사유의 'until post-repair second window'는 기존 고정 문구이며, 이 실행 자체가 수리 후
두 번째 창이다. 판정이 CALIBRATION_ONLY인 이유는 상한 승인 전 산포 보고 모드이기 때문이다.

레그 간 추정량은 **최솟값**이다. 아래 각 레그 값은 M1 포함 창의 기존 present-window
평균이며, 레그 간 평균을 참값 추정으로 쓰지 않았다. SD는 표본 산포 기술값이다.

| 축 (ms) | L1 | L2 | L3 | 최소 추정 | max-min | 표본 SD |
|---|---:|---:|---:|---:|---:|---:|
| flow_update | 2.700743 | 2.188582 | 2.414139 | 2.188582 | 0.512161 | 0.256686 |
| draw.scene.playfield | 2.975063 | 2.670464 | 2.823554 | 2.670464 | 0.304599 | 0.152300 |
| score_event_sum | 7.992749 | 5.541223 | 5.528743 | 5.528743 | 2.464006 | 1.419006 |
| stage7.pillar.total | 1.796397 | 1.539618 | 1.679071 | 1.539618 | 0.256779 | 0.128548 |

득점 합계는 중첩 라벨의 합계 지수이며 단일 득점 벽시계 시간이 아니다.
L1/L2에는 audio.round_victory 라벨이 있고 L3에는 없으며 이 재고 차이를 원본에 남겼다.
유효 M1 창은 30/28/28개, 더블링은 30.000/14.286/39.286%다.
durable 완료는 29/32/31회, 최종 저장 generation은 30/33/33이고 세 레그 모두
종료 dirty=false, capture_pending=false, drain_timed_out=false다. L3의 구간 마지막
미완료 득점은 측정 종료 후 배출되어 최종 세대에 포함된다.

### 요청한 동일 라벨 복귀 검증

| 라벨 (ms) | 어제 사용자 실플레이 | 회귀 때 | L1 | L2 | L3 | 이번 최소 |
|---|---:|---:|---:|---:|---:|---:|
| physics.score_event.match_flow_driver | 0.264 | 1.437 | 3.588789 | 2.431318 | 2.411952 | 2.411952 |
| stage1.pillar.hud_scene | 0.242 | 0.769 | 미관측 | 미관측 | 미관측 | 없음 |

득점 driver는 포함 창 중 각각 19/22/21창에서 관측됐다. 최소는 어제의 9.136배,
회귀 때의 1.678배이며 이번 데이터로 어제 수준 복귀를 승인할 수 없다.
이 비교는 사용자 제공 실플레이 기준과 고정 S7 탑 픽스처 간 비교다. 차이를 전부
dde2ea8b5 변경의 인과 효과로 단정하거나 경합만의 영향으로 지우지 않는다.

S7의 라벨은 `stage7.pillar.hud_scene`이며 최소 0.952525ms
(L1/L2/L3=1.130957/0.952525/1.036821)다. 공통 구성 라벨 `stage1.pillar.ui_total`은
1.020797/0.856468/0.933629ms다. 둘 다 요청한 S1 hud_scene과 다른 축이므로 대체하지 않는다.
`stage1_pillar_scene_drawer.gd:92`와 `stage7_akamu_pillar_scene_drawer.gd:100`은 각각
서로 다른 층 라벨을 기록한다. 이번 S7 창으로 S1 통합의 동일 라벨 복귀는 **미검증**이다.
원본 집계: `requested_labels_and_exposure.json`.

### 경합 노출과 레인 영수증

| 레그 | 획득 시 Godot | 실행 시작 동반 Godot | 실행 중 관측 동반 Godot | I/O 노출/표본 | 반납 시 Godot |
|---|---:|---:|---:|---:|---:|
| L1 | 4 | 2 | 2 | 46/50 | 2 |
| L2 | 5 | 3 | 1 | 2/50 | 1 |
| L3 | 3 | 1 | 1 | 0/50 | 1 |

동반 수는 측정 프로세스를 제외한다. 동시 측정 엔진까지 포함하면 실행 중 관측 합계는
각각 3/2/2개다. companion_during은 프로세스별 UTC 기록이며 L1은 93개 초 단위 표본에
PID 12064/35628, L2/L3은 각각 95개 표본에 PID 12064만 있다. 획득 및 시작 순간의
추가 프로세스도 숨기지 않았다. I/O 무노출은 CPU/GPU 무경합 증명이 아니다.
사용자 승인에 따라 조용해질 때까지 기다리거나 다른 프로세스를 종료하지 않았다.

레인 경로 `D:/tmp/stutter_audit_0902/LANE_BUSY.flag`. 공유 관리자는 변경하지 않고,
이번 명시 승인 및 nightly.allowed 확인 후 배타 CreateNew로 토큰을 발급했다.
기존 M3 실행기가 레그마다 정상 반납하므로 동일 승인 창에서 연속 재획득했다.

| 레그 | 토큰 | 획득 KST | 반납 KST |
|---|---|---|---|
| L1 | 9c6207fa47994beb81be905b5334754f | 16:29:00.315 | 16:35:34.326 |
| L2 | 074dabcc93b746a896e58c71b0448a04 | 16:36:24.025 | 16:39:43.145 |
| L3 | b4a73417d8704ddfac7bf85caf15adb1 | 16:40:15.924 | 16:43:43.432 |

### 상한 제안 — 관제탑 확정 전, policy 변경 없음

**전체 상한의 일괄 승인은 보류하는 것이 타당하다.** 득점 동일 라벨의 복귀가 확인되지
않았으며, 지금 큰 값을 그대로 정상 상한으로 승인하면 남은 비용을 고착시킬 수 있다.
기존 분석기의 +0.5ms 검출 가능성 기준으로, 정상 3레그 최대를 포함하면서 최소 추정값보다
0.5ms 느린 레그를 거부하려면 `max <= cap < min + 0.5`여야 한다.

| 축 | 데이터가 허용하는 후보 범위 (ms) | 제안 |
|---|---|---|
| flow_update | 2.700743 <= cap < 2.688582 | 공집합, 확정 보류 |
| playfield | 2.975063 <= cap < 3.170464 | 이 구간을 관제탑 검토 후보로 제시 |
| stage7.pillar.total | 1.796397 <= cap < 2.039618 | 이 구간을 관제탑 검토 후보로 제시 |
| score_event_sum | 7.992749 <= cap < 6.028743 | 공집합, 확정 보류 |

이는 세 표본의 산포와 검출 폭 사이의 가능 범위이며 미래 정상 편차의 신뢰구간은 아니다.
임의의 여유 ms를 덧붙여 단일 상한을 확정하지 않았다. 특히 단일 레그 CI 게이트는
보정의 3회 최솟값 추정과 달라 높은 경합 레그를 만날 수 있다. flow/득점 합계는 현재
산포에서 +0.5ms 검출과 모든 정상 관측 통과를 동시에 만족시키지 못한다.
실제 수리 전 동일 탑 맥락 역레그는 이번 창에서 실행하지 않았으며 이전 무효 3회를
역증거로 재분류하지 않았다. 이번 결과는 정상 탑 체크포인트 실행/3회 산포 확보 증거다.

## dde2ea8b5 재기반 및 탑 맥락 구현 (2026-09-11)

관제탑 후속 지시에 따라 `dde2ea8b557268297821a128352cd12a38b9c2b8` 위로
P1 네 커밋을 재기반했다. 충돌 없음, range-diff 네 항목 모두 `=`.
재기반 직후 HEAD는 `a867a01fd9a34fe4c4daa9be79ea7d37c7e9c5c0`이다.
아래 기존 '수리까지 구현 대기' 상태는 이 구현으로 대체된다. 성능 측정 창은 아직 열지 않았다.

기존 `stutter_f_ember_rules_fixture.gd`에 P1 탑 맥락 설정을 추가했다. 기존 저장 픽스처의
유효한 기준 snapshot과 생성 그래프에서 S7 노드를 찾고, phase/current node/route/encounter를
일치시킨다. 실제 Store.save/load generation을 coordinator가 채택하고 ember 전투를 구성한다.
직접 F S7 진입은 탑 전환 분기를 지나지 않으므로, 기존
`combat_checkpoint_gate.prepare_owners`를 진입 준비에서 재사용한다. owner manifest와
프리웜 등록/목록은 변경하지 않는다. 준비와 기준본 저장은 CanonicalBegin 전에 끝난다.

기존 M3 실행기의 `-P1CheckpointContext`는 F의 `--p1-checkpoint-context`를 전달한다.
P1 게이트와 경합 관측 경로는 이를 자동 사용한다. 기존 M3/M4 기본 실행은 기존 경로를 유지한다.
새 측정 실행기/분석기는 만들지 않았다. F의 일반 `--ember-rules`와 P1 맥락은 혼용을 거부한다.

새 계약에 맞춰 대기 중 capture obligation도 dirty로 취급한다. 측정 준비 중 발생한 득점의
durable 완료를 먼저 기다리고, 측정 중 rearm은 실제 durable 후 다음 서브 직전에만 한다.
실제 durable-to-serve sequence 3개 이상을 요구한다. 분석기는 구간 내
TOWER_COMBAT_DURABLE의 sequence/generation/capture_usec/score_to_release_usec/
gate_added_wait_usec/result를 출력하고 세대 증가 및 서브 기록을 교차 검증한다.
저장 실패/continue-unsaved/누락된 완료 로그는 거부한다. 측정 종료 뒤 source scene을 유지한 채
coordinator.begin_shutdown/advance_shutdown으로 마지막 지연 캡처와 저장을 배출하며,
retirement.json의 dirty=false 및 drain_timed_out=false도 검증한다.

기능 검증은 새 `frame_cost_p1_context_smoke.gd`가 기존 S5 owner harness와 실제 저장 서비스를
사용한다. 생성된 S7 맥락에서 실제 득점 3회 → 세대 2/3/4 → 다음 서브 result=1을 확인했다.
득점 프레임의 요청 수 불변과 다음 프레임 +1을 확인했고, capture 이전 점수 변경 역검증은
`combat_capture_boundary_changed`, dirty=true로 거부됐다. 가짜 durable 영수증은 쓰지 않았다.
종료 직전 같은 프레임의 추가 득점도 실제 종료 배출 경로에서 generation=5, dirty=false로 완료했다.
이것은 생산 score/store/coordinator 기능 증거이며 실제 main 장면 GPU 120초 측정 증거는 아니다.
첫 smoke는 본문 통과 후 fixture 정리 누락으로 wrapper exit 1이었다. owner/flow/registry의
종료 정리를 수정한 뒤 wrapper PASS=1 FAIL=0 / exit 0으로 통과했다.

변경 gd 3파일 warning scan exit 0, headless load wrapper exit 0,
P1 Python 12 tests 및 기존 M1/M3/M4 25 tests exit 0이다. CI/pre-push에 같은 focused smoke를
등록했고 nightly는 기존 전체 *_smoke.gd 탐색으로 포함한다. 전체 CI/nightly 실행은 하지 않았다.
공유 레인 관리자/캐시 준비기는 새 기반 dde2ea8b5와 diff 0이다.

상한은 모두 null. 관제탑 창에서 같은 탑 맥락을 사용해 3회 이상 측정하고,
레그별 경합 노출과 최소값/범위/표본 SD를 보고한 뒤 상한을 제안한다. 레그 간 평균을
참값 추정으로 쓰지 않는다. 수리 전후 비교도 같은 맥락으로 해야 하며 이전 무효 3회는
유효한 역레그로 승격하지 않는다. 새 창 전에는 성능 검증 완료나 상한을 선언하지 않는다.

## 수리 대기 중 탑 런 픽스처 검토 (2026-09-11, 이전 검토 기록)

관제탑 지시에 따라 추가 측정/레인 획득을 하지 않는다. 자동저장 수리 착지와 관제탑의
새 창을 모두 받은 뒤 측정한다. 상한은 null 유지. 아래는 기반 코드의 정적 검토이며
새 픽스처 구현 또는 체크포인트 정상 완료를 실행 검증한 결과가 아니다.

**탑 런 맥락을 갖춘 S7 전투 구성은 기존 경로를 재사용해 구현 가능하다. 단순히
`--ember-rules`를 켜는 것으로는 충분하지 않다.**

- 현재 F 진입은 `stutter_f_battle_perf_probe.gd:304-316`에서 character/league/stage를
  설정하고 main scene을 연다. 유효한 탑 그래프 및 같은 run_id의 durable 기준본까지
  갖췄다는 사전 검증은 없다.
- 기존 `stutter_f_ember_rules_fixture.gd:27`의 prepare는
  `prepare_vertical_slice_combat`와 `configure_ember_battle`을 재사용한다.
  그러나 기본 prepare는 `tower_ascent_flow_map_progress.gd:203` 이후 승리 보상
  transaction도 준비한다. `prepare_new_run_map`은 이 경로를 피하지만 그것만으로
  S7 진입이 되지는 않는다. `_build_generated_graph(_current_stage)`는 stage 인수를
  사용하지 않고 phase 0의 entry_node_id를 택한다(같은 파일:605-621).
- 체크포인트 `resolve_encounter`는 실제 graph/current_node_id/active_phase 또는
  gauntlet 상태에서 보스를 찾는다(`tower_combat_checkpoint.gd:62-94`).
  런 ID나 owner.current_stage만 채우는 것으로는 맥락을 만들 수 없다.
- `_try_submit`은 동일 run_id의 이미 durable한 기준 snapshot을 요구한다
  (`tower_combat_checkpoint_gate.gd:212-225`). 그래프만 만든 뒤 점수를 내면
  다음에는 `combat_durable_base_missing`으로 막힐 수 있다.

최소 구현 방향은 기존 `tests/support/tower_ascent_run_save_fixture.gd`와
`tower_combat_checkpoint_fixture.gd:150-189`의 저장 기준본 생성/검증 절차를 재사용하는 것이다.
후자는 실제 Store.save → load generation → coordinator.adopt_loaded_snapshot,
실제 score 경로 → 실제 durable receipt를 사용한다. 그 테스트의 가짜 Owner나 상태를
직접 durable로 바꾸는 역검증 코드는 측정 픽스처로 가져오지 않는다.
M3/F 실행기와 분석기는 유지하고, 필요 변경은 기존 픽스처의 측정 전 진입 설정에 한정한다.

구현 시 필요한 준비 및 검증 순서는 다음과 같다.
1. 고정 seed의 유효한 저장 snapshot에서 **일반 S7 노드**를 선택하고 실제 encounter의
   stage/variant/boss identity, current_node_id, active_phase, route 상태를 함께 검증한다.
   정상 생성 그래프에 해당 노드가 없으면 선택을 실패 처리하고 존재를 조작하지 않는다.
2. 기존 저장/재개 또는 탑 전투 transition 경로로 실제 main scene에 진입한다.
   owner가 current_scene이고 PHASE_COMBAT이며, scripted-event 제외 분기가 아님을 확인한다.
   원래 wrapper의 레그별 APPDATA/userdata 격리와 실제 TowerRunSaveCoordinator를 그대로 쓴다.
3. 기존 stage-entry가 준비한 owner manifest, score/ember 상태, checkpoint encounter와
   동일 run_id durable 기준본/generation을 측정 전에 검증한다. 누락이면 fail closed한다.
   프리웜 항목을 추가하거나 measured frame에 owner 준비/그래프 생성/기준 저장을 넣지 않는다.
4. 기존 M3 O loadout을 적용한 최종 상태를 확인한 뒤 CanonicalBegin을 연다.
   측정 구간의 실제 득점마다 snapshot capture/request/durable 및 다음 서브 재개를 남긴다.
   durable sequence/generation, score-to-release, 득점 횟수와 flow 창 coverage를 검증한다.
   continue-unsaved, checkpoint off, 모의 receipt는 승인 경로로 사용하지 않는다.
5. 현재 반복 측정의 score rearm은 이전 득점 durable 완료와 다음 랠리 경계 뒤로 제한할
   필요가 있는지 검증한다. 대기 중 score를 바꾸거나 ember를 재충전해 저장 상태를 앞서가지 않는다.

이 구성은 기존 무맥락 M3 O 팔과 **측정 모집단이 달라진다**. 동일 fixture/context를
수리 전후 양쪽에 적용해야 하며 이전 무효 3회를 수리 후 정상 레그와 직접 비교하지 않는다.
M1 창 분류는 변경하지 않는다. 정상 완료로 scoreboard_result 제외 창이 늘 수 있으므로
득점/checkpoint 라벨이 M1 포함 창에 실제로 남는지 함께 확인하고, 전부 제외되면 축 관측 실패로
보고한다. 임의로 제외 창을 다시 포함하거나 다른 비용 지표를 대신 상한으로 쓰지 않는다.

수리 착지 후 바뀐 체크포인트/진입 계약을 다시 확인한 뒤 위 범위를 구현·검증해야 한다.
현재는 검토만 완료했다. 공유 레인 관리자/캐시 준비기와 생산 런타임은 수정하지 않았다.

## 창 구성 대조 및 공유 인프라 범위 정정 (2026-09-11)

**로그로 확인한 원인은 첫 득점의 combat checkpoint 실패 후 물리 진행 차단이다.**
희소 LFS 트리 가설은 배제한다. 아래 모든 집계는 CanonicalBegin/End 사이 120초만 사용했다.
부팅 포함 전체 로그의 창 수와 혼합하지 않았다. 상세 원본 라벨/창별 수치는
`C:/codex_gate_trees/frame_cost_p1_evidence_20260911/current_head_window1/window_comparison.json`에 보존했다.

| 창 구성 | P1 L1 | P1 L2 | P1 L3 | 정상 M3 O1 w4 | 정상 M3 O2 w18 |
|---|---:|---:|---:|---:|---:|
| 측정 전체 창 | 59 | 59 | 59 | 59 | 59 |
| flow_update 존재 창 | 6 | 6 | 6 | 59 | 59 |
| M1 포함 창 | 59 | 59 | 59 | 29 | 30 |
| M1 결과 처리 제외 창 | 0 | 0 | 0 | 30 | 29 |
| 득점 match_flow_driver 존재 창 | 1 | 1 | 1 | 30 | 30 |
| 결과판 frame 그리기 창 | 59 | 59 | 59 | 51 | 48 |
| physics.update_driver.scoreboard_result 존재 창 | 6 | 6 | 6 | 59 | 59 |
| TOWER_COMBAT_SAVE_FAILED | 1 | 1 | 1 | 0 | 0 |

P1의 누락 53창은 세 레그 모두 **측정 창 7~59**다. 그 53창 각각에
`draw.frame.battle_scene`, `draw.scene.playfield`, `process.frame.scoreboard_overlay_update`,
`process.scoreboard_overlay.state_update`, `scoreboard.overlay.frame`,
`scoreboard.overlay.score_panel`이 있다. `process.frame.stage_transition_loading`과
`process.intro.ball_spawn_update`는 0/53이다. 물리 라벨은 shell/frame 비용과
`physics.frame.gate.logo_intro`, `battle_initialized`, `boot_warmup`까지만 있다.
`tower_start_card`, `flow_update`, `scoreboard_result`는 0/53이다.
따라서 전투 진입 실패나 메뉴/로딩 반복이 아니라 **첫 득점 결과판에 머무른 상태**다.
정상 O 팔은 결과판 처리와 다음 랠리를 반복하며 모든 창에서 물리 업데이트가 이어진다.

직접 사건 로그는 세 레그 모두 동일하다:
`TOWER_COMBAT_SAVE_FAILED sequence=1 reason=combat_required_owner_missing budget_usec=10000000 dirty=true`.
L1 godot.log:195, L2:184, L3:186. 마지막 부분 flow 창은 각각 201/190/192행,
첫 완전 누락 창은 205/196/198행이며 마지막은 485/506/479행이다.
정상 O1/O2에는 이 실패 사건이 없다.

생산 경로는 `tower_combat_checkpoint_gate.gd:95-100`의 incomplete checkpoint →
`poll_wait():140-145`의 10초 예산 만료/failed →
`battle_physics_gate_coordinator.gd:36-39`의 save-failure 조기 반환이다.
이는 첫 득점 후 약 10초간 flow가 남다가 7번째 창부터 사라지는 로그 순서와 일치한다.
`combat_required_owner_missing`은 encounter/owners/score 중 하나 이상의 빈 값을 뜻하며,
로그는 셋 중 어느 값인지 기록하지 않는다. 특정 owner 이름까지 확정하지 않는다.
`stutter_f_battle_perf_probe.gd:986-1008`은 서브 대기 입력과 점수 rearm만 수행하며,
이 실패 상태에서 측정 타이머는 계속 간다. 이전 보고의 '직접 상태 증거 없음'은
위 실패 행을 놓친 분석 누락이었다. 저장 실패 사건과 진행 차단은 이제 확인됐다.

M1은 실제 UI 상태 판별기가 아니라 `META_LABELS`의 max >1000us로 제외하는 비용 proxy다.
P1 전체 구간 scoreboard_result max는 L1/L2/L3 22/17/57us이고 누락 53창에서는 라벨 자체가 없다.
반면 정상 O1/O2 max는 4045/4761us라 결과 처리 창 30/29개가 제외된다.
P1 누락 창의 intro max도 663/613/593us로 제외 경계를 넘지 않는다.
M1 분류를 새로 정의하지 않았고, INCLUDED 59를 실제 전투 59로 해석한 보고를 정정한다.

공유 인프라 두 파일의 P1 변경은 모두 제거해 기반 `78f24f557`과 blob 일치를 확인한다.
- `manage_stutter_s57_lane.ps1`: 동반 게임/editor와 30초 quiet 대기를 허용하는
  임시 P1 획득 옵션 및 경합 receipt를 추가했었다. 첫 관측 실행을 위한 정책 확장이며
  비용 씰에 필수인 변경은 아니다. 레인 정책은 N3가 소유하므로 반환했다.
- `prepare_stutter_m3_cache.py`: 기존 M3 전용 대상 allowlist에 P1 트리를 추가하고
  소유 토큰 아래 게임 실행 중 캐시 복사를 허용했었다. 격리 캐시 일회성 준비용이며
  비용 씰 실행 의존성이 아니므로 제거했다. 이미 준비된 캐시와 측정 원본은 삭제하지 않았다.

과거 측정 receipt와 경합 관측 분석은 보존한다. 새로운 P1 경합 레인은 N3/관제탑 발급
연동 전까지 blocked이며, 제거한 옵션을 다시 추가하거나 우회 발급하지 않는다.
본 트리/생산 런타임/프리웜/M1 분류/상한은 변경하지 않는다.

## 첫 창 실제 결과 (2026-09-11, 아래 원인 미확정 기술은 위 정정으로 대체)

집계 **INVALID / exit 1 / eligible 0 of 3**. 각 120초 실행기와 소스 전후 검증은
모두 exit 0이지만, 세 레그 모두 `guardian production updates absent or wrong guardian`으로
기존 admission이 거부했다. 정상 전투 비용 산포 확보는 **미완료**이며 상한은 전부 null이다.
3회라는 횟수만으로 보정을 승인하지 않는다. 현재 값은 향후 실제 역레그의 유효 증거로도
승인할 수 없다. 수리 후 두 번째 창에서 상한 확정 전에 유효한 수리 전 대조군 확보가 필요하다.

고정 production 기준은 `78f24f557e74e7e23202c82ec281eca4866f7995`, 재기반 draft HEAD는
`88b235dd1c642d09dc96627732be6ea9d0a870fb`이다. 측정 중 프리웜/게임 런타임 수정 없음.
`current_head_window1/source_freeze.json`의 13697 파일은 세 레그 모두 전후 일치했다.

아래 ms는 **거부된 레그의 진단 관측치**다. M1 창 분류와 present-window 평균을 그대로
사용했다. 레그 간 평균은 추정량으로 쓰지 않는다. 최솟값도 이 집단에서는 참값 추정이 아니다.

| 축 | L1 | L2 | L3 | 진단 최소 | 범위 | 표본 SD |
|---|---:|---:|---:|---:|---:|---:|
| flow_update | 0.832900 | 0.920200 | 0.758317 | 0.758317 | 0.161883 | 0.081025 |
| draw.scene.playfield | 2.756305 | 3.160192 | 2.673110 | 2.673110 | 0.487081 | 0.260542 |
| score_event_sum | 6.940000 | 6.294000 | 6.817000 | 6.294000 | 0.646000 | 0.343019 |
| stage7.pillar.total | 1.360980 | 1.567808 | 1.355600 | 1.355600 | 0.212208 | 0.120996 |

각 레그 M1 combat 분류 59창 중 flow는 6창에만 있고 53창에서 누락되었다.
playfield/pillar는 59창 모두 있다. 득점 각 라벨은 1창에만 있다.
score_event_sum은 중첩 라벨 합계 지수이며 단일 득점 벽시계 시간과 비교하면 안 된다.
L1 최종 렌더는 첫 득점 0:1 결과판에 머물렀고, 후반 로그는 physics gate의
logo_intro/battle_initialized/boot_warmup까지만 진행했다. guardian update도 첫 창 이후 0이다.
전투 업데이트가 사라진 낮은 비용을 성능 개선으로 오인하지 않는다.
`battle_physics_gate_coordinator.gd`의 이 위치에는 combat-save-failure 조기 반환이 있지만,
그 분기 진입의 직접 상태 증거가 없어 저장 실패를 확정 원인으로 선언하지 않는다.

| 레그 | 경합 IO 노출/전체 샘플 | 반환 시 동반 Godot | 시작 KST | 반환 KST |
|---|---:|---:|---|---|
| L1 | 14/51 | 1 | 13:49:24.957 | 14:02:17.351 |
| L2 | 1/50 | 1 | 14:03:00.317 | 14:06:12.588 |
| L3 | 0/50 | 1 | 14:09:16.053 | 14:12:31.254 |

L1 시작은 캐시 준비 시간을 포함한다. 실제 전투 시간은 각 120초다.
IO 미노출은 CPU/GPU 경합 부재를 보장하지 않으며 editor 동반은 세 레그 모두 기록했다.
사용자 승인 P1 경합 관측 모드는 strict M3 거부 사유를 별도로 남긴다.
게임/에디터를 종료하지 않았고 세 소유 레인은 각각 정상 반환했다.
토큰: L1 `7533f4e26a2c4976a902da8839e55ff7`,
L2 `d71bcf8acffd4a278bc83de744801c9a`, L3 `bb285a3249924b6588dd3b38587c5026`.

원본: `C:/codex_gate_trees/frame_cost_p1_evidence_20260911/current_head_window1/three_leg_analysis.json`.
각 manifest/driver/wrapper/start/end/run receipt 및 최종 PNG는 같은 증거 묶음에서 추적된다.
분석기는 거부 레그에도 `frame_cost_observation`으로 수치와 누락을 노출하며 판정을 완화하지 않는다.
실제 역레그는 **미증명**, 전체 CI/nightly 실행은 **미실행**이다. 세 목록 등록 락스텝은 단위 검사로 확인한다.
최종 P1 11 tests 및 기존 M1/M3/M4 25 tests는 exit 0, 변경 PowerShell 3파일 parse errors 0,
diff check exit 0이다. 기존 headless load 통과 이후 .gd/resource 변경은 없다.

## 후속 지시 진행 (2026-09-11)

초기 9파일은 메시지 파일 `-F` 및 숨김 백그라운드 git 프로세스로
`9fc748b3ea21a354a8e79ffc765471e0e0516973`에 보존했다.
보존 ref: `codex/frame-cost-p1-draft-preserved-20260911`.
본 트리 HEAD `78f24f557e74e7e23202c82ec281eca4866f7995` 위로 재기반했고,
결과는 `88b235dd1c642d09dc96627732be6ea9d0a870fb`다.
`git range-diff`의 단일 커밋 매핑은 `=`이며 3-way 충돌이 없었다.

첫 레인: `D:/tmp/stutter_audit_0902/LANE_BUSY.flag`,
시작 `2026-09-11T13:49:24.9574104+09:00`,
토큰 `7533f4e26a2c4976a902da8839e55ff7`.
획득 시 editor/game 2개를 관측했고 소유 토큰을 유지한다.
이후 변경과 관측 결과는 레인 해제 전 커밋하지 않는다.
상한은 null이며 첫 창에서 확정하지 않는다.

후속 결과는 `C:/codex_gate_trees/frame_cost_p1_evidence_20260911/current_head_window1`
하위에 원본 영수증과 함께 보존한다. 아래는 초기 초안 시점 기록이다.

2026-09-11. **전체 게이트는 미완료다. 착지용 GREEN이 아니다.**

- 브랜치: `codex/frame-cost-p1-20260911`
- 트리: `C:/codex_gate_trees/frame_cost_p1_20260911`
- 기준 HEAD: `127f8260b6bfecbf8bacb1e46ecd25471d22d6fb`
- 미커밋 후보이며 index는 비어 있다. 본 트리 편집/착지/푸시 없음.
- 증거: `C:/codex_gate_trees/frame_cost_p1_evidence_20260911`

## 실행된 검증

| 검사 | 실제 결과 | 한계 |
|---|---|---|
| P1 Python tests | 9건 OK, exit 0 | 수치 파싱·판정·전체 M3/M1 admission fixture 및 등록 검사 |
| 기존 M1/M3/M4 Python tests | 8+7+10건 OK, exit 0 | 기존 분석 계약 회귀 검사 |
| 독립 수치 역픽스처 프로세스 | RED, exit 1 | GPU 전투 실측이 아님; TEST_ONLY 상한 |
| 미배정 실행 진입점 | BLOCKED, exit 2 | 성능 PASS 아님 |
| PowerShell 변경 3파일 구문 | parse errors 0 | 실행 완료 증거 아님 |
| headless load | wrapper exit 0, `Godot headless load check passed.` | 성능 증거 아님 |
| diff check | exit 0 | 전체 변경 경로 대상 |
| agent harness verifier | exit 1, 기준 파일/라우팅 2건 누락 | P1 외 기준 상태 |
| 접촉 .gd 경고 스캔 | 해당 없음 | .gd를 변경하지 않음 |

headless 첫 시도는 fontdata/메뉴 fog import 부재로 wrapper exit 1이었다.
소스와 정규화된 .import 일치를 확인한 5에셋의 독립 캐시만 복사하고,
캐시 SHA256을 대조한 뒤 재실행하여 통과했다. 전체 캐시 공유/복사,
headless import, 사용자 editor 종료는 하지 않았다.
영수증: `cache_five_assets.json`, `headless_load_after_cache.log`.

하네스 mirror는 정식 생성기로 생성했다(64파일 검증 통과). 남은 2건은
기준 HEAD에 `tools/remove_completed_agent_worktree.ps1`가 없고 해당 owner
라우팅도 없는 문제다. `git ls-tree HEAD`에서 부재를 확인했고 P1이 그 파일이나
라우팅을 수정하지 않았다. `harness_after_mirror.log` 참조.

## 수치 역픽스처

| 축 | 정상 입력 ms | 역입력 ms | TEST_ONLY 상한 ms | 결과 |
|---|---:|---:|---:|---|
| flow_update | 2.823 | 3.359 | 3.0 | RED |
| playfield | 2.756 | 2.756 | 3.0 | 유지 |
| score_event_sum | 0.414 | 2.698 | 0.8 | RED |
| stage7.pillar.total | 0.290 | 0.817 | 0.6 | RED |

flow/driver/controller는 핸드오프 값을 logger 형식으로 재구성한 입력이다.
pillar 역입력 0.817은 0.290 + HUD 구성요소 증가량(0.769−0.242)으로 만든
**합성 total**이다. 실제 S7 total 관측값으로 주장하지 않는다.
restore_pending_throw 0.001ms도 합성이다. 이 표의 상한은 단위 테스트의
비교기 동작 검증 전용이며 **P1 상한 제안/확정값이 아니다**.
각 축을 독립적으로 증가시켜 다른 축은 유지되는 RED도 확인했다.
전체 CLI fixture에서는 M3→M1의 admission을 실제 호출한 뒤 flow를
2.823→3.359로 바꿔 exit 0→1을 확인하고, framebuffer 변조는 INVALID로 거부했다.

## 기존 실측 원본 재분석에서 확인한 문제

M3 원본 O1=`m3_O1_retry3_w4_manifest.json`, O2=`m3_O2_dedicated_w18_manifest.json`
(D:/tmp/stutter_audit_0902/m3_loadout_20260910)을 읽기 전용 재분석했다.
이것은 오늘 새로 실행한 2레그가 아니다. 두 레그의 원래 M3/M1 admission은 통과한다.

| 축 | O1 (29 유효 창) | O2 (30 유효 창) |
|---|---:|---:|
| flow_update ms | 1.773459 | 2.197940 |
| playfield ms | 2.141617 | 2.507240 |
| stage7.pillar.total ms | 1.278797 | 1.495913 |
| physics.score_event.* 전체 라벨 합계 ms | 5.705698 | 4.541895 |

두 레그에 `physics.score_event.audio.round_victory`의 관측 여부 차이가 있다.
현재 P1은 서로 다른 득점 라벨 구성을 동일 보정 모집단으로 승인하지 않는다.
재분석 exit 1 / INVALID이며 각 축 값과 라벨 구성은 결과 JSON에 보존했다.
`historical_O1_O2_p1.json` 참조. 자료가 2레그뿐이므로 그 조건도 보정 요건에 미달한다.
핸드오프의 0.41/0.29ms를 이 합계와 S7 total에 직접 대입하면 범위가 달라
정상 레그를 실패시킬 수 있다. 상한은 추정해 넣지 않았다.

## 연결 위치와 남은 일

- CI: `.github/workflows/godot-ci.yml`의 `Frame cost P1` 두 step.
- pre-push: `run_pre_push_checks.ps1`의 같은 수치 검사와 `-FrameCostGate`.
- nightly: `run_nightly_smoke.ps1`의 `frame-cost-p1` 단계.
- 세 곳 모두 동일 기존 실행기와 `test_frame_cost_p1.py`를 호출하는 것을 테스트했다.
  원격 실행이나 nightly 전체 suite 완료를 뜻하지 않는다.

남은 일: 관제탑 측정 창 배정, 회귀 이전 기준 소스·동일 조건 확정,
독립 유효 실측 3회 이상의 산포와 상한 제안, 상한 승인, 실제 비용 역레그,
한 레그 전체 경과시간, 자동 CI/nightly의 GPU·레인 배정 연결 검증이다.
현재 M3 기본 실행은 tower checkpoint 비용 경로의 실행 여부를 P1 증거로
따로 기록하지 않는다. 실제 오늘 회귀 검출을 승인하려면 역레그에서 해당
경로/축이 관측됐음을 증명해야 한다. 단순 수치 fixture로 대체 완료하지 않는다.

실행 계약과 미배정 설정 형식은 `frame_cost_tripwire_p1_contract.md`를 참조한다.
현재 정책 상한은 전부 null이다. 이 상태를 성능 게이트 완료로 착지하지 않는다.
