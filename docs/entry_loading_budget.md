# 진입 로딩 예산 (entry loading budget)

전투 진입 로딩이 기능 추가 때마다 늘어나지 않게 막는 검사다. 측정 도구, 판정 규칙, 예산을
바꾸는 절차를 이 문서가 정한다. 사용자 결정 2026-10-04 "시작하자"(1단계: 진입 시간 자동 측정과
예산 검사 재정의).

## 왜 필요한가

진입 로딩(캐릭터 선택 확정부터 전투 준비 완료까지)은 6월 최적화 직후 9초, 7/2 19.5초, 9/28 20초였다.
10/3~10/4 실플레이 4판에서는 55~85초(메인 스레드 작업 42~51초)였다. 구조 원인은 넷이다.

1. 끊김을 없애는 방법(GRT-003, GRT-042)이 사실상 "로딩 화면에서 미리 데우기" 하나뿐이다. 기능이
   늘면 로딩도 그만큼 는다.
2. 나중 사건에만 쓰는 것(넘침 선택, 신화 연출, 결과 화면, 디버그 메뉴)도 진입 때 데운다.
3. 절차 텍스처를 디스크에 저장하지 않고 실행할 때마다 다시 굽는다.
4. 예전 검사 `loading_i_budget_tripwire_smoke`는 등록 개수 상한이라 기능 커밋마다 상한을 올려 통과시켰다
   (스크립트 338→365, 오디오 214→234, 텍스처 59→71). 단계 17 대부분의 비용은 아예 세지 않는다.

이 검사는 4번을 고친다. 개수가 아니라 실제 비용을 재고, 상한은 사용자 승인으로만 올린다.
1~3번(로딩 자체를 줄이는 일)은 2·3단계 작업이다.

## 무엇을 재나

측정 구간은 **캐릭터 선택 확정 → 부팅 워밍업 완료**다. 실제 캐릭터 선택 화면, 실제 확정, 실제 전투
부팅 경로를 지나는 생산 프로브(`godot/tools/stutter_g_loading_probe.gd`)를 쓴다. 프로브는 확정과
워밍업 완료 순간에 신호 파일을 쓰고 러너가 확인할 때까지 잠든다. 그래서 러너가 엔진 프로세스의
계수기를 정확히 그 두 순간에 읽는다.

고정 조건(`godot/tools/entry_loading_budget.json`의 `fixture`): 스매셔, 1층, 챔피언, 메뉴 대기 1초,
새 저장(빈 사용자 데이터), 헤드리스, 3회, 탑 지도 시드 `460283828`(1층 첫 보스 포도대장).

시드를 고정하는 이유(2026-10-07): 탑 지도 시드가 1층 첫 보스를 정하고, 보스마다 읽는 시트가 다르다.
시드를 고정하기 전에는 회차마다 확정이 시드를 새로 굴려서, 같은 트리에서도 첫 보스에 따라 읽기량이 달랐다
(각시 약 830MiB, 달지 약 865MiB, 포도대장 약 910MiB). 3회 중앙값이 보스 조합에 따라 30MiB쯤
흔들렸다. 포도대장은 가장 무거운 진입이라 최악의 경우를 지킨다.

- 프로브는 확정 직후 `GameSelectionState.debug_set_tower_map_seed`로 러너가 준 시드를 건다
  (`STUTTER_G_TOWER_MAP_SEED`). 전투는 장면이 바뀐 뒤에 시드를 읽는다.
- 러너는 각 회차 로그의 `floor1_identity map_seed=... opening_variant=...` 줄을 확인한다. 시드나 첫
  보스가 다르면(고정이 빠졌거나 보스 표가 바뀐 경우) 그 회차는 무효다.
- 이력 비교 키에 시드가 들어간다. 고정 전 기록이나 다른 시드의 기록과는 비교하지 않는다.
- `-TowerMapSeed 0`은 생산과 같은 무작위 굴림으로 돌린다(진단용, 첫 보스 확인 없음).
  다른 보스를 재려면 `-TowerMapSeed <시드> -ExpectOpeningVariant <보스>`를 준다.

| 지표 | 뜻 | 판정 |
|---|---|---|
| `read_mib` | 엔진 프로세스가 구간 동안 읽은 바이트 | **항상 판정.** 같은 트리면 회차 간 1% 안팎으로 일정하다 |
| `quiet_cpu_seconds` | 조용한 회차의 엔진 CPU 시간 중앙값 | 조용한 회차가 2번 이상일 때만 판정 |
| `quiet_wall_seconds` | 조용한 회차의 벽시계 중앙값 | 조용한 회차가 2번 이상일 때만 판정 |
| `cpu_seconds` (main / workers) | 모든 회차의 CPU, 메인 스레드와 작업 스레드로 분해 | 참고값 |
| `wall_seconds`, `step_work_seconds`, `frames` | 벽시계, 메인 스레드 단계 작업, 프레임 수 | 참고값 |

조용한 회차란 `other_cpu_cores`(다른 CPU초/경과초)가 **1.6 이하**이면서 다른 프로세스
입출력이 초당 10MiB 이하인 회차다. 16스레드 시절 10%의 의미를 고정했으며, 32스레드에서
2.4 CPU초/초는 옛 공식 7.5%와 달리 경합이다. `other_cpu_pct`는 보고용으로만 남기고
표본마다 `logical_processors`를 기록한다. 수가 없는 옛 로그는 새 quiet 분류로 재해석하지 않는다.
정의 전후의 분류끼리 비교하지 말고 CPU초/초 원값을 비교한다. `read_mib`와 예산은 그대로다.
`-MeasureCpuSet inherit|0x마스크`, 부모/대상 마스크·안팎 간섭, 시범 방법과 한계는
[CPU 집합 측정 레인](measurement_cpu32_lane.md)을 따른다.
이 PC는 여러 세션이 디스크와 CPU를 함께 쓴다. 같은 트리에서도 CPU 총량이 72초와 130초, 메인 스레드
단계 작업이 28초와 54초로 흔들렸다(2026-10-04 실측). 기다리는 동안 그리는 빈 프레임 비용과 선점이
섞이기 때문이다. 흔들리는 값으로 판정하면 오탐이 반복되므로, 경합 중 CPU와 벽시계는 기록만 한다.

헤드리스는 GPU 업로드와 셰이더 컴파일을 재지 않는다. 그 비용은 `-Vulkan`으로 따로 잰다.
큰 텍스처는 파일도 크므로 `read_mib`에는 잡힌다.

## 판정

| 판정 | 뜻 | 러너 종료 코드 |
|---|---|---|
| GREEN | 판정한 지표가 모두 상한 안이다 | 0 |
| WARN | 승인 당시 기준값과 상한 사이 여유의 절반을 넘게 썼다 | 0 |
| RED | 한 지표라도 상한을 넘었다 | 1 |
| UNBUDGETED | 상한이 아직 없다. 측정값과 권장 상한을 출력한다 | 0 |
| INCOMPLETE | 유효 회차가 min(2, 회차 수)보다 적다 | 3 |

WARN은 상한을 채운 착지가 경고를 받게 하려는 장치다. 상한에 딱 붙은 값은 다음 무고한 착지에서
터진다(예전 오디오 214/214 사례).

GDScript 오류(SCRIPT ERROR, Invalid call 등)가 난 회차는 무효다. 준비 단계 일부가 건너뛰어져 로딩이
거짓으로 빨라 보일 수 있기 때문이다. 헤드리스 전용 엔진 오류(가짜 렌더러 텍스처 경합 등)는 회차를
무효로 하지 않고 개수와 첫 줄을 기록한다. 걸러 내지 않는다(GRT-005).

## 예산을 바꾸는 규칙

- **처음 상한:** HEAD 검사 레인의 첫 측정이 나오면 사용자가 확인하고 승인한다. 기준값(`baseline`)은 그
  측정값, 상한(`budgets`)은 기준값 × (1 + `noise_margin`)이다. 승인 전까지는 UNBUDGETED다.
  - 2026-10-05 첫 상한은 예외로 정했다. 편집기가 열려 있어 레인이 돌지 못해, 사용자 승인("지금 이 수치로
    승인")으로 사설 HEAD 사본(dd2d8822e, 자산·임포트 캐시는 본 트리 정션) 헤드리스 3회의 중앙값
    1938.8MiB 를 기준으로, 2036MiB 를 상한으로 걸었다. 세 회차 모두 경합이라 CPU·벽시계 상한은 비워 둔다.
    레인 첫 측정이 나오면 대조하고, 차이가 소음 여유(5%)를 넘으면 기준을 다시 승인받는다.
  - 이 기준에는 HEAD 에만 남은 수호령 알 컷인 전체 예열(약 1GB)이 들어 있다. 플레이 빌드(본 트리)는 미커밋
    Max194 정지화 분기 덕에 약 0.8GB 만 읽는다. Max194 를 그 분기 없이 착지하면 이 상한이 RED 로 막고,
    분기와 함께 착지하면 `improved=` 가 떠서 같은 착지에서 기준과 상한을 내린다.
- **상한 올리기:** 사용자 승인이 있어야 한다. `ledger`에 날짜, 바뀐 값, 근거 측정(HEAD, 회차),
  승인 문구를 적는다. 기능 착지 커밋이 이 파일을 함께 고치면 리뷰에서 바로 보인다.
- **개선 반영:** 판정 줄에 `improved=`가 뜨면 같은 착지에서 기준값과 상한을 내린다. 내리지 않으면
  나중 작업이 줄인 만큼을 조용히 다시 채운다.
- **새 기능:** 진입 경로(부팅 워밍업, 단계 17 스테이지 런타임 프리웜)에 일을 더하는 작업은 착지 전에
  수동 측정을 돌려 `read_mib`와 `quiet_cpu_seconds` 변화를 보고서에 적는다.

## 실행

수동(작업 트리 측정, 헤드리스 3회, 결과는 `%LOCALAPPDATA%\LingpiaEntryLoading\`):

```powershell
cd godot
./tools/run_entry_loading_budget.ps1                 # 스매셔, 헤드리스, 3회
./tools/run_entry_loading_budget.ps1 -Vulkan -Legs 1  # 창을 띄워 렌더러 비용까지
```

판정 줄 예시:

```text
ENTRY_LOADING_BUDGET verdict=GREEN read=1160MiB/1218MiB(95%) quiet_cpu=na quiet_wall=na cpu=69.6s(main=41.0s,workers=28.7s) wall=93.6s step_work=26.2s legs=3/3 quiet=0 vs=15da728f1 read+0.4% quiet_cpu+na% ...
```

`ENTRY_LOADING_TOP` 줄은 중앙값 회차에서 메인 스레드 작업을 가장 많이 쓴 단계를 보여 준다.

읽은 바이트가 늘었을 때 어떤 파일 때문인지 보려면 `-ReadSet`을 붙인다. Godot를 `--verbose`로 띄워
측정 구간에 로드된 파일과 디스크 크기를 회차 폴더의 `read_set.tsv`로 남기고, `ENTRY_LOADING_READ` 줄로
큰 순서대로 보여 준다. 임포트된 자원은 원본 줄에 `.import` 크기만, `.godot/imported` 줄에 실제 데이터 크기를 붙인다.
`coverage`는 목록 합계 ÷ 실측 읽기 바이트다. 리소스 로더 밖의 읽기(사용자 데이터, 엔진 내부 파일)는 목록에 없다.
상세 로그가 시간을 바꾸므로 기록에 `observer=verbose`가 붙고, 일반 측정 이력과 비교하지 않는다.

```powershell
./tools/run_entry_loading_budget.ps1 -Legs 1 -ReadSet
```

러너는 표준 래퍼 규칙을 따른다. `-AllowDuringPlay`로 BelowNormal에서 돌고, 측정 레인 플래그를 존중하고,
회차마다 사용자 데이터를 격리하고, `finally`에서 우선순위를 되돌린다. 본 트리에
`battle_perf_log.flag` 같은 관측 플래그가 있으면 기록에 `observer=`가 붙는다. 이력 비교는 같은
관측 조건끼리만 한다.

실행 전과 실행 중 1초마다 레인 점유를 확인하며, 다른 소유자가 레인을 잡으면 회차를 중단한다.
기본 `-MeasureCpuSet inherit`는 플레이 중에도 부모 마스크를 유지하고 플레이 감지 여부/PID만
기록한다. 플레이 중 논리 0~15를 지정하는 명시 마스크만 거부한다. 명시 마스크에서도 이 러너의
예산 판정은 전역 CPU 기준이다. 별도 CPU32 실험의 집합 안 조용함은 예산 판정에 사용하지 않는다.

자동(HEAD 검사 레인): `run_head_full_check.ps1`이 로드 검사 다음, 스모크 앞에 `entry-loading`
단계로 미러(HEAD)를 잰다. 결과는 `LAST_RESULT.txt`의 `ENTRY_LOADING=` 필드와
`%LOCALAPPDATA%\LingpiaNightlySmoke\ENTRY_LOADING_HISTORY.jsonl`에 남는다. 보고 전용이라 RED여도
스모크 판정은 바뀌지 않는다. 판정 줄의 `vs=`는 직전 HEAD 측정과의 차이다. 직전 HEAD 이후 들어온
커밋 범위가 원인 후보다.

실플레이 로그(사용자가 실제로 겪은 로딩, 저장 데이터와 경합 포함):

```powershell
py -3 godot/tools/analyze_entry_loading_log.py              # 가장 최근 godot.log
py -3 godot/tools/analyze_entry_loading_log.py <로그 경로들>
```

`battle_perf_log.flag`와 `battle_perf_samples.flag`가 켜진 판에서만 나온다. 진입마다 벽시계(2초 해상도),
메인 스레드 작업, 원인 단계를 출력한다.

## 장착 컷인 예열 후보 측정 (2026-10-04)

기준 `0d2449a6f5b51c187cd20a5da5cc6123b5ddda63`과
`codex/cutin-equipped-prewarm-20261004` 후보를 같은 격리 트리
`F:/codex_tmp/bosspong_cutin_equipped_20261004`에서 비교했다.
각 회차는 새 프로세스·새 사용자 데이터, 챔피언 Stage 1, 대기 1초,
헤드리스 `-Legs 1 -ReadSet`이며 관측 플래그는 모두 `verbose`다.

| 대상 | `read_mib` | `cpu_seconds` | `quiet_cpu_seconds` | 벽시계 초 |
|---|---:|---:|---|---:|
| 스매셔 변경 전 | 2273.804 | 32.672 | NA | 126.787 |
| 스매셔 변경 후 | 1943.675 | 79.125 | NA | 140.833 |
| 세린 변경 후 | 1824.617 | 42.797 | NA | 138.911 |

스매셔의 프로세스 실측 읽기는 **330.129MiB, 14.519% 감소**했다.
변경 후 ReadSet에서 빙혼비격·허공잔영·풍운천선무 페이지와 대체 시트는
모두 0건이며, 천뢰격은 4페이지만 남고 v2 대체 시트는 빠졌다.
세린 기본 진입의 팬텀킥 페이지와 대체 시트도 0건이다.
컷인 CTEX 목록 합계의 348MiB 감소와 프로세스 실측 감소량은 별도 지표다.

세 회차 모두 유효(`ok=true`, 엔진 오류 0, 래퍼 exit 0)하지만
`contention=contended`, `quiet=0`이다. 특히 스매셔의 원시 CPU 값은
증가했으므로 CPU·벽시계 개선을 주장하지 않는다. C 환경: 경합 없는 CPU
인과 측정은 미확인이다. 기준 예산은 아직 승인 전 `UNBUDGETED`이며
`entry_loading_budget.json`의 상한을 신설하거나 올리지 않았다.

증거 루트: `F:/codex_tmp/cutin_equipped_evidence_20261004/`.
각 폴더의 `summary.json`, `wrapper.log`, `leg1/read_set.tsv`를 보존한다.

- 변경 전: `baseline-smasher__65948_20261004073310932`
- 변경 후 스매셔: `after-smasher__58656_20261004073703368`
- 변경 후 세린: `after-viper__75064_20261004074129607`
- 집계: `cutin_readset_comparison.json`

구현·회귀·첫 발동 캡처는 [후보 검증 기록](entry_loading_cutin_equipped_prewarm_result.md)에 정리한다.
후보 착지는 관제탑이 담당한다.

## 예전 등록 개수 검사와의 관계

`loading_i_budget_tripwire_smoke`(스크립트·오디오·전환 텍스처 등록 개수)는 CI에 남는다. 다만 진입 시간의
판정 근거가 아니다. 그 상한을 올릴 때도 이 검사의 판정 줄을 근거로 함께 적는다.

## 파일

| 파일 | 역할 |
|---|---|
| `godot/tools/run_entry_loading_budget.ps1` | 측정 러너(회차 실행, 계수기 읽기, 판정, 이력) |
| `godot/tools/entry_loading_budget_core.ps1` | 판정 함수와 Win32 계수기(Godot 없이 시험 가능) |
| `godot/tools/entry_loading_budget.json` | 고정 조건, 소음 여유, 기준값, 상한, 변경 기록 |
| `godot/tools/tests/verify_entry_loading_budget.ps1` | 판정 규칙 봉인(Godot 없음) |
| `godot/tools/analyze_entry_loading_log.py` | 실플레이 로그 분석기(`--self-test` 포함) |
| `godot/tools/stutter_g_loading_probe.gd` | 생산 경로 프로브(`STUTTER_G_MARKER_HANDSHAKE=1`일 때 신호 파일 교환과 `ENTRY_LOADING_WINDOW` 구간 표시) |
