# P1 프레임 비용 게이트 — 3축 잠정 승인, score 보류 후보

## 관제탑 잠정 상한 확정 (2026-09-11, 아래 이전 상태보다 우선)

승인값은 playfield **3.170ms**, S7 pillar total **2.040ms**, flow **3.19ms (coarse)**다.
고정 S7 smasher O, Forward+ 3840x2160, `tower_s7_real_checkpoint_v1` 하네스에만 귀속한다.
flow는 기존 최소 2.188582ms보다 약 1ms 높은 coarse 상한이며 +0.5ms 검출 보장이 아니다.
score_event_sum은 지연 캡처가 무라벨이라 비용 범위를 덮지 못한다. **null 유지**,
S5 자동저장 잔여 수리 후 재고한다. 기존 score 라벨 관측값/체크포인트 기능 증거는 계속 출력한다.

기존 하네스 3회 산포와 독립 재측정 1회를 보존했다. 새 레그는 flow=3.043100,
playfield=3.150126, stage7.pillar.total=2.028891ms로 세 승인값 안에 있다.
경합 표본 34/46, M1 포함 23창, durable 완료 23회다. 실행기 exit 0과 소스 전후 검증 및
18:24:27.184 KST 소유 반납을 확인했다. 승인 상한의 잔여 여유는 playfield 0.019874ms,
pillar 0.011109ms로 작으며 앞으로의 무오탐을 보장하는 결과는 아니다.

run7 원본 395창 중 M1 포함 192창은 S1~S4 viper 실판이다. 각 층 flow는
3.405704/3.276380/3.294008/3.530821ms로 하네스 coarse 상한을 넘는다.
playfield는 2.570175/2.744938/3.385723/3.214200ms다. S7 pillar는 미관측.
따라서 run7 전체를 승인 상한으로 통과했다고 주장하지 않고 적용 범위 차이를 귀속 주석으로 남긴다.
로그 SHA256 및 재측정 경로는 policy.attribution, 상세 수치는
`C:/codex_gate_trees/frame_cost_p1_evidence_20260911/provisional_confirmation/run7_attribution.json`에 있다.
run7의 실행 HEAD는 이 로그만으로 검증하지 않았다.

판정은 승인된 세 축과 보류 score를 분리한다. 정상 strict admission 후 세 축을 통과하면
`PASS_PARTIAL / exit 0 / coverage_complete=false`이며 score를 통과로 취급하지 않는다.
활성 축 초과는 RED/exit 1, 승인 없는 null 축은 여전히 BLOCKED/exit 2다.
경합 관측 재검토용 기존 분석기 `--frame-cost-review`는 strict M3의 거부 사유를 유지하며
`OBSERVED_WITHIN_CAPS_PARTIAL / exit 2` 또는 `OBSERVED_OVER_CAP / exit 1`을 출력한다.
이 옵션은 CI의 strict admission을 우회하거나 자동 성능 PASS를 발행하지 않는다.
현재 새 레그는 전자이며, score 합계 10.140825ms는 null 보류 축으로 그대로 남아 있다.

잠정 상한은 관제탑 지시값 그대로 기록했다. run7 혼합 층 데이터를 하네스 모집단에 합치거나,
관측이 불리하다는 이유로 상한을 추가 인상하지 않았다. CI/pre-push/nightly 호출 락스텝은 유지한다.
아래 스케줄러 배정 미완료 경계도 유지하며, 이 후보는 자동 성능 CI 전체 GREEN을 의미하지 않는다.

## 2026-09-11 관제탑 후속 지시 (아래 초기 계약보다 우선)

- 첫 창은 회귀가 들어 있는 `78f24f557e74e7e23202c82ec281eca4866f7995` 기준의
  반복 산포 관측이다. 수리 전 비용을 상한으로 승인하지 않는다. 상한은 null 유지.
- 레그 내부 M1 창 평균은 유지한다. 레그 간 추정값은 평균이 아니라 **최솟값**.
  표본 표준편차와 범위는 산포 기술값이며 참값 추정에 평균을 사용하지 않는다.
- 경합은 제거를 기다리지 않고 함께 관측한다. 첫 창은 임시 레인 확장과
  M3 실행기의 `-P1DispersionObservation`으로 기록했다. 공유 레인 확장은 후속 범위
  검토에서 제거했다. 향후 경합 창 발급은 N3/관제탑 소유이며 P1은 발급 정책을 변경하지 않는다.
  기존 관리자는 P1 경합 receipt를 발급하지 않으므로 다음 관측 실행은 그 연동 전까지 차단된다.
  토큰 소유권/나이틀리 예약/소스 동결/120초/M1 창 분류는 보존한다.
  기존 엄격 M3 판정은 결과에 별도로 남기며 P1 관측을 canonical GREEN으로 바꾸지 않는다.
- 레그별 companion process 및 외부 I/O 표본/초과 노출을 보존한다. 동일 소스의
  모든 완료 레그를 보고하고, 유리한 레그만 숨겨 선택하지 않는다.
- 경합이 단방향으로 비용을 올린다는 사용자 측정 가정 아래 최솟값을 사용한다.
  표본 최솟값은 실측 하한 관측치이며 무경합 절대 참값을 보장하는 증명은 아니다.
- 수리가 착지한 후 관제탑의 두 번째 창에서 상한을 확정한다. 보존한 첫 창의
  현재 HEAD 값이 그 상한을 넘는지 같은 판정 경로로 재평가하여 실제 역레그로 쓴다.
- 첫 창은 득점 라벨 재고 차이를 숨기지 않고 레그별로 출력한다. 분기 라벨의
  존재 차이가 합계 산포에 기여할 수 있으므로 두 번째 창의 비교에서 확인한다.

기준 HEAD: `127f8260b6bfecbf8bacb1e46ecd25471d22d6fb`.
관제탑이 측정 창과 상한을 확정하기 전에는 성능 PASS를 발행하지 않는다.
프리웜/로딩 등록과 오늘 회귀의 생산 코드 수리는 이 후보에 포함하지 않는다.

## 실행과 판정 소유자

2026-09-11 구현 갱신: dde2ea8b5 위 P1은 `-P1CheckpointContext` → 기존 F
`--p1-checkpoint-context`를 통해 유효 S7 탑 노드와 실제 durable 기준본을 구성한다.
P1 게이트/경합 관측은 이 맥락을 사용하며, 구간 내 durable-to-serve 3경계 이상 및
실제 세대 증가/종료 배출을 요구한다. 비용 창 정의는 M1 그대로다. 일반 M3 O 로그와
탑 맥락 P1은 같은 측정 모집단으로 섞지 않는다. 새 상한은 관제탑 측정 창 이후에 제안한다.

기존 `godot/tools/run_stutter_m3_leg.ps1`의 P1 진입점과
`godot/tools/analyze_stutter_m3.py`의 P1 판정을 재사용한다.
M3의 O 팔, S7, D 프로필(Forward+ 3840×2160 전체화면), 120초 한 레그다.
측정 창/소스 동결/우선순위/외부 I/O/로드아웃 확인은 기존 M3→M1 경로다.
상한 보정은 같은 조건의 독립 레그 3개 이상으로 수행하며, 매 CI 실행에서
보정 레그를 반복하지 않는다. 단일 레그의 총 wrapper 경과시간은 별도 보고한다.

`m1_window_classification.classify_window`의 combat 창만 사용한다.
INCLUDED_CONTAMINATED라는 CSV proxy도 M1 그대로 유지하며, 외부 경합 판정과
혼동하지 않는다. 레그 admission은 기존 M3/M1 판정을 모두 통과해야 한다.
라벨별 평균은 `analyze_stutter_m1.means`의 window_mean_ms 그대로 사용한다.

| 축 | 집계 |
|---|---|
| flow_update | physics.update_driver.flow_update의 창 평균 |
| playfield | draw.scene.playfield의 창 평균 |
| score_event_sum | physics.score_event.* 라벨별 창 평균의 합 |
| stageN.pillar.total | 측정 층의 total 라벨 창 평균; 자식 HUD를 재합산하지 않음 |

득점 합계에는 중첩 라벨이 포함된다. 부모 driver와 자식 controller를 더한
**라벨 비용 지수**이며, 순수 wall time이나 프레임당 독립 실행시간의 합이 아니다.
구성 라벨별 n/관측 창/누락 창/평균과 부모 두 경로의 합도 별도 출력한다.
어제 0.41ms와의 비교는 동일 라벨 구성 확인이 선행되어야 한다.
득점이 하나도 관측되지 않았거나 필수 부모 라벨이 없으면 INVALID다.
정규 축 및 pillar total은 모든 유효 전투 창에 있어야 한다.
S7 한 레그로 다른 층의 실행을 인증하지 않는다. 분석기는 관측 층을 명시한다.

## 상한 승인

상한 파일은 관제탑 확정 전 null로 남긴다. 임의 상한, 무한대, NaN,
불리언 상한 및 미승인 정책은 PASS를 만들 수 없다.
어제 참고값(flow 2.823, playfield 2.756, score 0.41, pillar 0.29ms)은
P1 고정 하네스의 실측 3회를 대신하지 않는다.
M3 O2−O1 0.424481379ms는 두 레그의 차이이며 표준편차가 아니다.

보정 보고는 원본 manifest/소스/조건/유효 창 수 및 각 레그의 축 값을
보존하고, 최소/최대/범위/평균/표본 표준편차를 제시한다.
상한 후보는 정상 관측 최대와 +0.5ms 회귀 분리 가능성을 함께 제시한다.
정상 산포와 회귀 분포가 겹치면 확실히 잡는다고 주장하지 않는다.
상한을 올리는 커밋에는 실측 원본 해시, 이전/새 값, 사유, 관제탑 승인을
함께 넣어야 한다. 상한 파일만 바꾸어 회귀를 숨기지 않는다.

## 미완료 경계

실측 3회, 관제탑 상한 확정, 실제 비용 역레그 및 전체 실행시간 증거가
완성되기 전에는 이 후보를 착지 가능한 GREEN으로 보고하지 않는다.
분석기 fixture RED는 판정 경로 증거이고 GPU 실행 성능 증거가 아니다.
CI/나이틀리의 GPU·레인 배정이 준비되지 않았으면 BLOCKED이며 skip/PASS가 아니다.

## 실행 연결 (아직 배정되지 않음)

CI, pre-push, nightly는 동일한 `run_stutter_m3_leg.ps1 -FrameCostGate`를
호출한다. `PINGFIGHTER_P1_RUN_CONFIG`는 스케줄러가 만든 JSON의 절대 경로다.
이 파일은 project_path, evidence_root, source_receipt, contract_path, tag를
지닌다. project_path는 해당 CI checkout/nightly snapshot과 정확히 일치해야
하며 source_receipt는 그 트리에서 기존 `stutter_m3_source.py freeze`로 만든다.
evidence_root에는 기존 레인 관리자가 발급한 lane_owner.json이 있어야 한다.
기존 M3 contract_path는 로드아웃 원본과 해시를 가진다. 새 설정은 명령문이나
대체 실행기를 받지 않는다. 매번 새 tag/manifest/result를 사용한다.

측정용 커맨드(관제탑이 창 배정 및 소스 동결한 뒤):

```powershell
./godot/tools/run_stutter_m3_leg.ps1 -FrameCostGate -FrameCostRunConfig <배정된-설정.json>
py -3.12 godot/tools/analyze_stutter_m3.py <기본1_manifest.json> <기본2_manifest.json> <기본3_manifest.json> --contract <M3-contract.json> --output <새-산포.json> --frame-cost-calibrate
```

보정 레그 자체는 기존 `-Arm O -Leg 1|2|3` 진입점으로 수집한다.
보정 출력 exit 2 / CALIBRATION_ONLY는 의도된 미승인 상태다.
CI의 현재 windows-latest와 로컬 나이틀리에는 이 설정/레인/동일 GPU 조건을
제공하는 스케줄러 연결이 없다. 나이틀리 예약은 M3 측정과도 상호 배제된다.
**현재 등록은 차단을 숨기지 않는 미완성 연결이며, 작동하는 자동 성능 CI로
인증하지 않는다.** 레인 규약을 바꾸지 않고 실행 가능한 배정 방식을 관제탑이
확정한 뒤 실측해야 한다. 현재 파일 그대로 착지하면 미배정 게이트는 실패한다.
