# 32스레드 CPU 측정 도구 1단계 결과

2026-10-16. 읽는 사람: 사용자와 Claude 관제탑.
지시문: `D:/tmp/goal_cpu32_measure.md`.

**판정: 도구 구현·관련 시험 완료, 시범은 A형 차단, 전체 하네스는 기존 2건 C형 차단.
리뷰용 격리 커밋이며 착지하지 않았다.** 시범 성능 수치나 반대 CCD 동등성은 확보하지 못했다.
지시문 §4의 ‘기록된 막힘은 끝난 항목’ 규칙을 적용하며, 이 보고서는 성능 승인서가 아니다.

- 브랜치: `codex/measurement-cpu32-20261016`
- 작업 공간: `E:/codex_tmp/bosspong_cpu32_20261016`
- 기준 HEAD: `9f7b94ebe97261505e6652d53b1a20f7b16bee67`
- 보고서 포함 최종 커밋 SHA는 제출 응답과 이 브랜치의 `git log -1`로 확인한다.
- 본 트리 `D:/main/bosspong` 편집·착지·푸시 없음. 원래 WIP는 가져와 커밋하지 않았다.
- BIOS, Process Lasso, 전력 제한, 타 세션 affinity, SK2 도구, 예산 JSON 변경 없음.
- 확인 하드웨어: Ryzen 9 9950X3D, 16코어/32논리. 설정은 사용자가 선언한 현재 상태이며
  firmware 설정을 직접 검증한 것은 아니다.

## 완료 조건 대조

| 항목 | 결과 | 증거/제한 |
|---|---|---|
| 1. % 기반 판정 전수 목록 | 완료 | 아래 감사 표와 외부 원본 검색 로그 |
| 2. 진입 ≤1.6, 표본 cores/논리 수/% | 통과 | 결정·Win32 수집·실제 러너 fixture 시험 |
| 3. 실플레이 ≥4.0, 32논리/옛 로그 | 통과 | Python 44개 시험, 반대 구현은 exit 1 |
| 4. 대상/부모 affinity와 집합 안팎 | 통과 | 실제 native 수집 + 결정 fixture + 러너 JSON |
| 5. inherit 유지/게임 중 명시 0~15 거부 | R1 수정 후 통과 | 실제 러너의 플레이 중 상속·명시 거부, 수정 전 실패 반증 포함 |
| 6. 동등성 도구/시범 | A형 차단 기록 | 합성 부하 실행·정리 시험 성공. 시범 안정 대기 중 SK2 측정 발견 |
| 7. 문서·시험·diff | 관련 5묶음 통과 | 전체 하네스의 기존 2건은 C형 별도 기록. diff 깨끗함 |
| 8. 보고서 격리 커밋 | 제출 커밋에 포함 | 착지는 관제탑 담당 |

## 바뀐 판정과 유지한 의미

진입은 `other_cpu_cores = (시스템 busy CPU초 - 엔진 CPU초) / 경과초` ≤1.6,
외부 I/O ≤10MiB/s다. 32논리에서 **2.4 CPU초/초는 옛 공식 7.5%로 quiet였지만 새 공식은
contended**다. 실플레이는 관측한 Godot 외 프로세스 CPU초 합/경과초 ≥4.0이며 32논리 12.5%가
그 경계다. 평균과 200ms 목표 최고값 모두 cores를 기록하고 옛 %는 보고용으로 보존한다.

옛 로그는 명시적 cores가 우선이다. cores 필드가 없고 논리 수가 있으면 `% × 수 / 100`,
둘 다 없으면 CPU `UNOBSERVED`다. 명시적 null은 추정으로 메우지 않는다. 과거 16/현재 32를
임의 대입하지 않는다. 옛 `%` CPU calibration은 무시하며 disk/GPU 축은 유지한다.
기존 기록의 ALL 통계는 유지하되 옛 NON_CONTENDED 모집단과 새 모집단의 일치를 주장하지 않는다.

정의 변경 전후 ‘조용함/경합’ 분류끼리 직접 비교하지 말고 CPU초/초 원값을 비교한다.
진입 이력 키에는 정의 버전·요청/실제 마스크·논리 수를 추가했다. `read_mib`와 예산은 불변이다.
예산 파일의 HEAD/작업 파일 Git blob은 모두 `53f16cf258fe711225e4f8751a6fb136887d5537`이다.

## % 기반 판정 감사 목록

`godot/tools`의 `.ps1`/`.py` 전체(후보 503파일)에서 `cpu_pct`, `cpu_percent`,
`CpuPercent`, `CpuPct`, `ProcessorCount`, `NumberOfLogicalProcessors`, CPU와 %/percent/pct,
threshold/limit/비교식 조합을 검색하고 호출자를 확인했다. 본 트리의 추가 WIP도 읽기 검색했다.
관련 문서는 `git grep ... HEAD -- 'docs/*.md'`로 sparse 밖의 추적 문서까지 확인했다.
아래 코드 행은 리뷰 전 후보 `4d584fcdd` 기준, ‘원문’ 행은 기준 HEAD 기준이다.

| 위치 | 이전 용도 | 조치/유지 이유 |
|---|---|---|
| `entry_loading_budget_core.ps1:31` / `:38` / `:44` | 평균 other CPU ≤10% | ≤1.6 cores로 변경 |
| `run_entry_loading_budget.ps1:308` | %로 quiet 호출 | cores 인수로 변경 |
| `entry_loading_budget_core.ps1:506` / `:527` | 시스템 CPU % 계산·출력 | 보고만 유지, `:528` cores·`:529` 논리 수 추가 |
| `analyze_live_play.py:43` / `:44` / `:83` / `:94` | 평균 ≥25%, calibration peak % | 평균 ≥4.0, peak cores로 변경 |
| `analyze_live_play.py:269` / `:323` / `:341` / `:382` | sidecar·calibration·구간 정렬 | 기록된 논리 수 변환, 모르는 값 null, 평균/최고값 각 단위 유지 |
| `calibrate_live_play_contention.py:23` / `:43` | 청정 최고 %의 nextafter 경계 | 공유 축을 cores로 전환, 출력 schema 2; 이번에 실제 교정은 하지 않음 |
| `live_play_contention.ps1:36` / `:173` / `:176` | 평균/최고 % 수집 | 옛 값은 보고만, CPU초/초를 직접 추가 |
| `live_play_contention.ps1:31` / `:39` / `:42` | 상위 프로세스 정렬, 귀속 안 된 CPU % | 경합 판정 아님. 같은 표본 내 순위·보고로 유지 |
| `analyze_live_play.py:298` / `:304` / `:308` | % 범위·타입 검사 | 입력 데이터 유효성 검사이지 경합 기준이 아니므로 유지 |
| `entry_loading_budget_core.ps1:246` / `:250` | quiet CPU 예산·이력 대비 변화 % | 머신 사용률이 아닌 측정값 비율이므로 유지. 이력 정의 키 분리 |
| `run_stutter_f_editor_observer.ps1:105` / `:108` | core/machine CPU % 출력 | editor observer 보고값이며 판정 없음; 원 코드 유지 |
| `tests/verify_entry_loading_budget.ps1:40` / `:44` | 10% quiet 경계 fixture | 1.6 경계·32논리 2.4의 반대 방향 사례로 변경 |
| `tests/test_analyze_live_play.py` CPU·calibration·옛 기록 시험 | 25% fixture 기대값 | 기록된 16논리 fixture, 32논리 경계, 논리 수 없는 옛 파일 UNOBSERVED로 변경 |
| `docs/entry_loading_budget.md:53` | 원문 10% 정의 | 현재 정의로 수정 |
| `docs/live_play_report_d2_validation.md` 원문 `:232`, `:243`, `:369`, `:448`, `:460` | % 수집, 25%·최고값 calibration | 첫머리에 현재 정의를 명시. rev별 당시 실측/검증 원문은 이력으로 유지 |
| `docs/stutter_audit_0902_f_rev5_followup_20260907.md:1068` | 과거 전체 CPU 25% 관측 | 판정 기준이 아닌 과거 사실이므로 유지 |

파일명은 모두 `godot/tools/` 기준이며 문서 행만 `docs/` 기준이다.
새 결정 경로에 남은 머신 % 기반 CPU 경합 판정은 발견하지 못했다. GPU %와 disk 지표는 대상이 아니다.
원 검색 결과: `E:/codex_tmp/cpu32_evidence_20261016/audit_tools_candidate.txt`, `audit_docs_head.txt`.

## 코어 지정·간섭 분해·보호

`-MeasureCpuSet inherit`는 부모 마스크를 그대로 받으며 setter를 호출하지 않는다.
명시 마스크는 직접 띄운 launcher와 부모 PID/생성 시각을 확인한 엔진 자식에만 적용한다.
외부 프로세스의 실제 부모 PID를 인수로 주어도 현재 실행기 자식 계열이 아니면 거부한다.
따옴표로 전달된 `"--headless"`도 플레이로 오인하지 않음을 추가로 검증했다.
측정 confirm ACK 전에 실제 적용값을 검증하며, 실행 중 바뀌면 무효다. 부모/다른 프로세스는 변경하지 않는다.
첫 프로세스 명령부터 제한하는 suspended-start 방식은 아니며 시작 직후 준비 구간이 포함될 수 있다.

사용자 대화형 환격전/Godot나 `F:\sk2kor*` AboveNormal 게임이 있을 때 0~15를 포함한 **명시 마스크만**
거부한다. R1 리뷰로 `inherit`까지 막던 회귀를 고쳤다. 기본값은 플레이 중에도 기존 BelowNormal 실행과
부모 마스크 상속을 유지하고, `playing_at_launch`/`play_process_ids`를 기록한다. 실제 CCD 체류율은 측정하지 않았다.

언어 독립 native 프로세서 시간으로 집합 안 busy 합에서 대상 CPU초만 빼고, 밖은 busy 합을 기록한다.
커널/DPC/인터럽트도 포함하는 잔여 부하 추정이며 per-process scheduler trace는 아니다.
샘플 경계 오차의 음수는 0으로 제한한다. PID·생성시각·마스크·논리 수 변화는 분해를 무효로 한다.
직접 수집한 부모/자식 상속 마스크는 `0xFFFFFFFF`, 논리 수 32였고 명시 자식 마스크 `0x10000`도 확인했다.
자세한 계약/재실행법: [CPU 집합 측정 레인](measurement_cpu32_lane.md).

## 시범과 차단 증거

실행 명령: `run_cpu32_equivalence.ps1 -ProjectPath D:/LingpiaHeadCheck/head/godot
-LaneToolsPath D:/main/bosspong/godot/tools -EvidenceRoot E:/codex_tmp/cpu32_evidence_20261016/pilot2
-Rounds 5 -LegTimeoutSec 180`.
HEAD 검사 사본은 기준 HEAD와 같고 별도 사용자 폴더·로그를 쓰도록 계획했다. 본 트리 실행/편집은 하지 않았다.

계획은 A / 반대 CCD / AA / 같은 CCD의 5라운드 회전(20레그), 측정 `0xFFFF`,
반대 부하 `0xFFFF0000`, 부하 16스레드·Normal·최대1200초·finally 정리다.
시범은 **현재 설정(BIOS 기본·Process Lasso 없음·현재 전력 상한) 한정**이다.

| 조건 | 계획 수 | 유효 수 | CPU/벽시계/frames 중앙값·범위 |
|---|---:|---:|---|
| quiet A | 5 | 0 | 관측 불가 |
| quiet AA | 5 | 0 | 관측 불가 |
| 반대 CCD 부하 | 5 | 0 | 관측 불가 |
| 같은 CCD 반증 부하 | 5 | 0 | 관측 불가 |

**A형:** 2026-10-16 15:24:40 KST(06:24:40Z), 안정 대기 중 SK2 경로의
`candidate.exe` PID 47016 발견. 엔진/합성 부하를 시작하지 않고 exit 3으로 중단했다.
종료 줄: `CPU32_EQUIVALENCE exit=3 status=BLOCKED evidence=E:/codex_tmp/cpu32_evidence_20261016/pilot2`.
후속 확인에도 SK2 portable v11 QA 3개(PID 54644/56184/58796)가 있었으며 종료하지 않았다.
자기 레인은 정상 반납했다. `pilot2/result.json` SHA256:
`703d5e78779763ea3db3550a46a29bb4e874e7f362917934d5198dfa85d4b0e5`.

첫 시도 `pilot1`은 중첩 러너 호출의 외부 I/O guard 판독 실패로 레그가 무효였고 수치가 없다.
표준 helper의 script 상태를 별도 모듈에 고정하고 원 I/O 표본을 보존하도록 보완했다.
두 번째 시도에서는 실제 I/O 조회가 정상이고 다른 SK2 실행으로 차단됐다. 첫 시도도 삭제하지 않았다.

실험 도구 자체는 5라운드·A/AA 순서/통계/미관측 역방향 시험을 통과했다. 실제 1스레드/단일 CPU
부하 worker의 readiness·마스크·Normal·실패 경로 후 정리도 시험했다. 이 작은 worker 시험은
동등성 시범이나 16스레드 성능 데이터가 아니다.

## 시험 영수증

리뷰 전 묶음: `godot/tools/tests/run_measurement_cpu32_tests.ps1`
`-EvidenceRoot E:/codex_tmp/cpu32_evidence_20261016/tests_final2`, **exit 0**.
마지막 줄: `MEASUREMENT_CPU32_TESTS exit=0 suites=5 evidence=E:/codex_tmp/cpu32_evidence_20261016/tests_final2`.

| 래퍼/시험 | exit | 마지막 출력 |
|---|---:|---|
| `verify_entry_loading_budget.ps1` | 0 | `entry loading budget verification: ok` |
| `verify_measurement_cpu.ps1` | 0 | `MEASUREMENT_CPU_TESTS exit=0` |
| `verify_entry_cpu_runner.ps1` | 0 | `ENTRY_CPU_RUNNER_TESTS exit=0 native_fixture_only=true` |
| `verify_cpu32_experiment.ps1 -PlanOnly` | 0 | `CPU32_EXPERIMENT_PLAN_TESTS exit=0 native_worker=not_run` |
| `test_analyze_live_play.py` | 0 | `LIVE_PLAY_REPORT_TESTS exit=0 tests=44 failures=0 errors=0` |
| `verify_cpu32_experiment.ps1 -LaneToolsPath D:/main/bosspong/godot/tools` 초기 실제 worker 시험 | 0 | `CPU32_EXPERIMENT_TESTS exit=0` |
| 메모리 안 CPU 경계를 4→8로 바꾼 반증 | 1(기대) | `CPU32_REVERSE_EXPECTED_FAILURE exit=1` |
| PowerShell 구문 검사 | 0 | `CPU32_PS_PARSE_OK` |
| `git diff --check` | 0 | 출력 없음 |

`tests_final2/results.json` SHA256 `9ad2ead9e6b023006ac4de11dc164de09c681b7c742eb8478bb611086222ee4b`.
실제 worker 영수증은 `%TEMP%/cpu32_test_5d24964e82eb4f75b34401cc3fbe727a`에 있다.
진입 러너 시험은 잠드는 native fixture가 실제 실행기의 marker handshake·출력·마스크 경로를 통과하고,
잘못된 마스크는 시작 전 거부됨을 검증했다. Godot 로딩 성능 수치로 사용하지 않았다.
Python 시험은 4초 native observer 수집과 실제 보고서 wrapper도 실행한다.

**C형 전체 하네스:** `tools/verify_agent_harness.ps1` exit 1.
최종 오류 `Agent harness verification failed with 2 issue(s)`;
마지막 비어 있지 않은 줄 `+ FullyQualifiedErrorId : Agent harness verification failed with 2 issue(s)`.
`harness2.log` SHA256 `fb6f69ff1b76caa57d8076246af4b3971c82e8a6fec4b36d3b9202c31682e16c`.

1. 기준 HEAD의 `docs/sprites/stage1_gaksital.md`가 현재 제품명 선언 조건을 충족하지 않는다.
2. whole-tree 검색 hook 시험이 E: 격리 경로에서 `/d/main` 판정 기대와 불일치한다(2개 시험 실패).

해당 문서·hook·hook 시험·하네스 검사기는 HEAD와 작업 파일 blob이 동일하다. 이번 변경으로
통과시키려고 고치거나 검사를 약화하지 않았다. 초기 sparse 누락은 필요한 텍스트를 실물화한 후
재검사하여 제거했고, 위 2건만 남았다. 스킬 mirror는 격리 폴더에서 표준 생성기로 생성·검증했다.
Godot runtime/리소스/렌더링은 바꾸지 않았으므로 운영 자세 문서의 실행 도구 검증 경로를 적용했다.
headless 게임 로드·Vulkan·GDScript 경고 검사를 완료했다고 주장하지 않는다.

## 리뷰 R1 수정·R2 채택 (2026-10-16 후속)

리뷰 원문: `D:/tmp/goal_cpu32_measure_REVIEW.md`. 사용자 요청에 따라 같은 브랜치에서
R1을 고치고 R2를 실험 해석에만 채택했다. 리뷰 전 tip은 `4d584fcdd08ce0ab7ca496737c3776495b6478de`다.

**R1.** 상속 모드의 플레이 중 거부를 제거하고, 실제 실행 직전 플레이 여부/PID를 레그 JSON과
요약·이력에 기록한다. 명시 마스크 보호는 유지한다. 소유한 대기용 native 프로세스의 Godot 이름을
실제 프로세스 검색으로 감지하게 한 뒤, 생산 진입 러너를 실행했다. 게임·합성 부하는 실행하지 않았다.

| 조건 | 수정 전 | 수정 후 |
|---|---|---|
| 플레이 감지 + `inherit` | 러너 레그 거부, 새 회귀 시험 exit 1 | 레그 `ok=true`, 부모/실제 모두 `0xFFFFFFFF`, 시험 exit 0 |
| 플레이 감지 + 명시 `0xFFFF` | 보호 거부 유지 대상 | 레그 `ok=false`, 적용 마스크 null, 시작 전 플레이 보호 거부 |
| 플레이 상태 기록 | 없음 | 두 경우 `playing_at_launch=true`, 소유한 fixture PID 58348 기록 |

수정 전 반증은 `review_r1_red/stderr.log`에 `R1 inherit while playing failed`와 실제
`User_is_playing` 거부 사유를 남겼다. 당시 생산 helper는 수정하지 않은 리뷰 전 코드다.
stderr SHA256: `ba63c5ee125727ad623d3b9aa7440103e7aca83b3657b01e3fe271e438d11289`.
수정 후 레그·요약 JSON 사본은 `review_followup/playing_inherit_*`, `playing_0xFFFF_*`에 있다.

**R2.** `experiment_admission`은 명시 마스크면 집합 안 다른 CPU초/초 ≤1.6 및 외부 I/O
≤10MiB/s, `inherit`면 전역 기준을 쓴다. A/AA/반대 CCD만 조용함을 요구하고, 같은 CCD는
유효한 원값으로 반증한다. 비교 지표는 `cpu_seconds`, `wall_seconds`, `frames`다. 기존 전역
`contention`과 quiet 필드는 보존한다. 입장 거부 수·이유와 누락을 남기고, 좋은 회차만 골라
동등성이 관측됐다고 처리하지 않는다. 실험 정의 채택과 성능 동등성 승인은 별개다.

시험에는 전역 16/집합 안 1인 반대 CCD의 입장, 1.6·10 경계와 초과, 미관측·NaN·무한·음수·
누락, inherit의 전역 경합, A/AA의 경합 거부, 같은 CCD의 quiet null 상태에서 원값 사용,
무효 반증·원값 누락·좋은 5회 뒤 거부된 6회가 포함된다. CPU/벽시계/frames 모두 같은 규칙으로 검증했다.
진입 예산 판정 함수와 예산 JSON은 이 후속에서 변경하지 않았다. 레인 완화도 없다.

후속 최종 묶음: `godot/tools/tests/run_measurement_cpu32_tests.ps1`
`-EvidenceRoot E:/codex_tmp/cpu32_evidence_20261016/review_tests1`, **exit 0, 5묶음 모두 통과**.
위 영수증 표의 5묶음 종료 줄과 같으며 Python은 44개 통과했다. 마지막 줄:
`MEASUREMENT_CPU32_TESTS exit=0 suites=5 evidence=E:/codex_tmp/cpu32_evidence_20261016/review_tests1`.
`review_tests1/results.json` SHA256는 `9ad2ead9e6b023006ac4de11dc164de09c681b7c742eb8478bb611086222ee4b`다.
이 JSON은 묶음별 exit/종료 줄을 담으므로 이전 성공 묶음과 해시가 같다. 개별 로그·fixture JSON은 별도 보존한다.
수정 PowerShell 구문 검사는 `CPU32_REVIEW_PS_PARSE_OK`, `git diff --check`는 exit 0이다.
기존 하네스 실패 2건은 재실행하거나 관련 없는 파일을 수정하지 않았다.

**시범 재측정은 하지 않았다.** 2026-10-16 21:58:34 KST 읽기 점검에서 SK2
`7k2-commander-name-20261016-85ba7b8e0c70.exe` PID 54892가 감지됐다. A형 조건이므로
새 엔진·부하를 띄우지 않았다. 기본 경로의 표준 레인 소유권 helper도 아직 없으며, 이 의존성은
실험 도구에만 해당한다. 일반 진입 러너의 `Assert-MeasurementLaneFree`는 기준 HEAD에 있다.
상태 영수증 `review_followup/status.json` SHA256:
`6b86a05aab4db670c79bfb3f1ec82d19d94c4abdc195560ffd4bd806c1ef66bf`.
위 후속 증거의 상대 경로 기준은 `E:/codex_tmp/cpu32_evidence_20261016/`다.

진입 예산 문서에 실행 중 1초마다 레인 점유를 확인하는 동작도 추가했다. 변경은 기존 20경로 중
10경로에 한정되며, 본 트리의 해당 경로는 읽기 점검에서 깨끗했고 HEAD는 기준 SHA와 같았다.
본 트리 편집·착지·푸시 없이 관제탑의 추가분 리뷰를 기다린다.

## 착지 전 결정과 의존성

- **D형 의존성:** 표준 `measurement_lane_ownership.ps1`은 본 트리의 미추적 WIP이고 HEAD에는 없다.
  시범은 `-LaneToolsPath`로 읽기 전용 사용했으며 helper를 이 커밋에 복사하지 않았다.
  기본 경로에서 독립 실행하려면 관제탑이 해당 표준 도구를 먼저 또는 함께 착지해야 한다.
- **R2 결정 완료:** 사용자 승인으로 실험의 명시 마스크는 집합 안 다른 CPU초/초 ≤1.6 및
  외부 I/O ≤10MiB/s를 입장 조건으로 삼는다. `inherit`는 전역 기준, 같은 CCD 반증은 유효 원값만
  요구한다. 비교는 CPU·벽시계·frames 원값이다. 예산 판정과 공유 레인 정책은 유지했다.
- 다른 측정이 없는 시간에 같은 시범을 다시 실행해야 한다. 반대 CCD가 A/AA 전체 범위 안이고
  같은 CCD 중앙값이 A/AA 최대보다 큰지 지표별로 기록하는 사전 규칙이며 자동 승인하지 않는다.
- 전체 하네스의 기존 실패 처리와 실제 Godot 성능 시범은 착지 관제에서 분리해 판단한다.
  최종 CPU 설정 후 예산을 재검토하는 일은 이번 범위 밖이다.

## 변경 파일

- 문서: `docs/entry_loading_budget.md`, `docs/live_play_report_d2_validation.md`,
  `docs/measurement_cpu32_lane.md`, 이 보고서.
- 기존 도구: `godot/tools/entry_loading_budget_core.ps1`, `run_entry_loading_budget.ps1`,
  `live_play_contention.ps1`, `run_live_play_report.ps1`, `analyze_live_play.py`, `calibrate_live_play_contention.py`.
- 새 도구: `godot/tools/measurement_cpu.ps1`, `measurement_cpu_experiment.ps1`,
  `measurement_cpu_load.ps1`, `run_cpu32_equivalence.ps1`.
- 시험: `godot/tools/tests/verify_entry_loading_budget.ps1`, `test_analyze_live_play.py`,
  `verify_measurement_cpu.ps1`, `verify_entry_cpu_runner.ps1`, `verify_cpu32_experiment.ps1`,
  `run_measurement_cpu32_tests.ps1`.

본 트리와 HEAD 사본의 HEAD는 종료 점검에서도 기준 SHA와 같았다. 변경 대상 본 트리 파일의
scoped status도 깨끗했다. D: 공간 예산 거부 후 E:에서 예산 검사를 통과한 sparse worktree를
사용했고, 후보 폴더는 리뷰 보존 상태로 잠근다. 착지와 이후 폴더 정리는 관제탑이 맡는다.
