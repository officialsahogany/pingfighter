# N1 — I/O 조회 경로 교체 검증

정본: [N1 인계서](measurement_io_counter_periodic_timeout_n1_codex_handoff.md).
후보 브랜치 `codex/n1-io-counter-20260910`, 기준
`cb5d28ad78250c6a8c8c7a0b04943a67d02a27ff`.
편집 트리 `D:/codex_tmp/bosspong_n1_io_counter_cb5d28ad7`.
착지는 관제탑 소유다. 본 트리의 소스, 기존 M1 증거, 레인 토큰은 변경하지 않았다.

최종 후보는 **35분 5초·1,029조회·조회 실패 0건**을 충족했다.
동시 기존 WMI 조회는 199회 중 같은 주기로 2회 실패했다. 관련 씰과 headless load도
통과했다. 정확한 966초 유발 주체는 아래와 같이 미확정으로 남긴다.

## 변경과 정책

`stutter_f_external_io_guard.ps1`의 `Win32_PerfFormattedData_PerfProc_Process`
조회를 `stutter_f_native_io.cs`의 Win32 경로로 교체했다.
`CreateToolhelp32Snapshot`으로 `git.exe`/`git-lfs.exe`를 찾고,
`OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION)`·`GetProcessTimes`·
`GetProcessIoCounters`로 같은 프로세스의 읽기/쓰기 누적 바이트를 1초 간격으로 읽는다.
차분을 실제 단조 시계 경과 시간으로 나눈다. 종료 중인 프로세스는 보유한 핸들로
최종 계수를 읽고, 관측 중 태어난 프로세스는 생성 시각과 누적 계수로 계산한다.
원래 열었던 핸들이 PID 재사용에 의한 계수 혼합을 막는다.

기존 `IODataBytesPersec`의 의미는 읽기+쓰기 바이트/초다. `OtherBytes`는 더하지 않는다.
디스크 외 파이프·네트워크·장치의 논리 I/O도 포함하는 원래 의미를 유지한다.
[Microsoft의 기존 계수 정의](https://learn.microsoft.com/en-us/previous-versions/aa394323(v=vs.85)),
[GetProcessIoCounters API](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-getprocessiocounters).

WMI의 성능 인스턴스 공급자는 PDH를 사용한다. 새 생산 경로는 WMI/PDH를 호출하지 않는다.
[Microsoft의 WMI 성능 공급자 구조](https://learn.microsoft.com/en-us/windows/win32/wmisdk/performance-libraries-and-wmi).

- 프로세스별 **33,554,432 B/s 이상**이면 RED. 합산 임계값으로 바꾸지 않았다.
- 콜드 컴파일을 포함한 조회 예산은 **3,000ms**다. 시간 초과·읽기 실패·불완전한
  프로세스 열거·계수 역행은 오류로 남고 RED다. 중단되지 않은 이전 조회가 있으면
  새 작업을 쌓지 않고 RED로 거부한다. 재시도로 실패를 숨기지 않는다.
- `run_stutter_m1_stage.ps1`와 `run_stutter_f_probe.ps1`는 기준 커밋 대비 변경하지 않았다.
  레그마다 30초 연속 안정, 실행 중 조회, 실행 전/중/후 오류에 따른 차단·폐기를 유지한다.
- `ProcessRows`는 기존 숫자 픽스처 인터페이스다. 실제 측정 호출은 이 인자를 넘기지 않는다.
  새 오류/시간 초과 주입은 테스트 프로세스 안에서만 사용하며 환경변수 우회가 없다.
- `backend_sha256`, 실제 읽기/쓰기 차분, 관측 간격, PID 생성 시각을 원본 표본에 추가했다.
  카운터 조회 성공과 임계 초과에 의한 RED는 별도로 기록한다.
- 소스 읽기·해시·컴파일은 스크립트 로드 후 최초 조회에서만 한다. 이후에는 이미 검증한
  불변 컴파일 타입을 사용한다. 매회 파일을 여는 초기 후보의 취약점을 제거했으며,
  초기화/네이티브 수집 시간과 실패 단계도 기록한다. 초기화 시간이 예산을 소진하면 RED다.
  캐시하는 것은 코드 검증 상태이며, 프로세스 목록과 누적 I/O 계수는 매번 새로 수집한다.

표본 사이에 생성과 종료가 모두 끝나는 극단적으로 짧은 프로세스를 전수 추적하는
이벤트 감시기는 아니다. 기존 조회와 마찬가지로 표본 기반 Git/LFS 감시이며,
범위 밖 프로세스나 모든 디스크 경합의 검출을 주장하지 않는다.

## 주기의 정체: 정확한 유발 주체는 미확정

확인된 동반 현상은 **WMI/PDH 성능 조회와 BITS 서비스 초기화**다.
2026-09-09 19:30~23:10의 WMI 이벤트 중 해당 쿼리 취소 11건 모두에,
BITS 작업 목록 초기화(Event 306)가 2.678~2.866초 앞서 있었다.
같은 시점 System 7040에는 BITS 시작 유형 변경이 기록되고, 다수 구간에서
그 직후 같은 WMI 호스트 PID 41556의 `WMIProv` 시작(Event 5857)이 기록된다.
WMI 5858의 `0x80041032`는 클라이언트가 제한 시간 뒤 취소한 결과이며 원인 이름이 아니다.

| BITS 초기화(KST) | 해당 WMI 조회 오류(KST) | 차이(초) |
|---|---|---:|
| 20:23:25.563 | 20:23:28.430 | 2.866 |
| 20:39:30.894 | 20:39:33.714 | 2.820 |
| 20:55:38.438 | 20:55:41.248 | 2.811 |
| 21:11:44.732 | 21:11:47.555 | 2.823 |
| 21:27:52.296 | 21:27:55.112 | 2.816 |
| 21:43:58.251 | 21:44:01.106 | 2.854 |
| 22:00:07.377 | 22:00:10.202 | 2.825 |
| 22:16:20.716 | 22:16:23.558 | 2.841 |
| 22:32:30.241 | 22:32:33.080 | 2.840 |
| 22:48:38.522 | 22:48:41.378 | 2.856 |

실제 등록에서 `WmiPerfClass.UnloadTimeout=900초`, BITS 성능 DLL
`bitsperf.dll`의 `PerfMon_Open`/`PerfMon_Collect`를 확인했다.
15분 공급자 갱신과 이후 조회 시점이 주기를 만들 수 있다는 가설은 이 관측과 맞지만,
추가 약 66초의 정확한 타이머, 호출 스택, BITS를 시작시킨 주체까지 입증하지 못했다.
따라서 “966초 예약 작업을 특정했다” 또는 “BITS가 확정 원인이다”로 승격하지 않는다.

Defender 기록은 매시 30분의 상태 보고이며 관측한 실패 주기와 다르다.
Windows Update 이벤트는 일부 시점에만 겹쳤다. TaskScheduler Operational 로그는
비활성화되어 과거 실행 이력으로 특정 작업을 배제할 수 없다. 서비스·등록·백신 설정을
바꾸거나 카운터를 재구축하지 않았다.

원본: `D:/tmp/stutter_audit_0902/n1_20260910/` 아래
`WMI-Activity_Operational_historical.json`, `Bits-Client_Operational_historical.json`,
`System_historical.json`, `historical_correlation.json`, `provider_registration.json`.
이벤트 원본의 URL 등은 보고 본문으로 옮기지 않았다.

## 기존 값과 대조

NUL 장치에 64KiB 단위로 쓰는 자체 소유 `git-lfs.exe` 픽스처를 사용했다.
실제 파일 대량 쓰기 없이 프로세스 I/O 계수를 발생시켰다. 8·48MiB/s 각 6회,
같은 PID를 새 조회와 기존 WMI 조회로 순차 관측했다. 두 조회의 시간창은 다르므로
순간값의 비트 동일성을 요구하는 실험은 아니다.

| 설정 | 새 경로 평균(B/s) | 기존 경로 평균(B/s) | 표본별 최대 상대 차이 | 해당 PID의 판정 일치 |
|---|---:|---:|---:|---:|
| 8MiB/s | 8,403,365 | 8,470,635 | 4.651% | 6/6 GREEN |
| 48MiB/s | 50,196,446 | 51,170,028 | 3.283% | 6/6 RED |

12쌍 모두 양쪽 조회 오류 0건. 상대 차이는 기존 값을 분모로 계산했다.
원본 `value_comparison.jsonl`, 재계산 `comparison_summary.json`, 실행 소스
`compare_paths.ps1`·`io_fixture.cs`·`analyze_evidence.py`를 같은 증거 폴더에 남겼다.

## 씰과 역검증

기존 CI/pre-push 공통 진입점 `tests/stutter_f_external_io_guard.ps1`이 새 네이티브
씰을 호출한다. CI와 pre-push 목록을 서로 다르게 늘리지 않았다.

| 검사 | 실제 관측과 결과 |
|---|---|
| 기존 숫자 계약 | 5 checks, wrapper exit 0 |
| 최종 네이티브/생산 소비자 | 22 checks, wrapper exit 0 |
| 32MiB/s 경계 | 33,554,431 GREEN, 33,554,432 RED; 읽기+쓰기 차분과 실제 간격 검사 |
| 실제 API 오류 | `GetProcessIoCounters(handle=0)` 실패가 `sample.error`와 레그 오염으로 전파 |
| 실제 지연 | 5초 대기 수집기를 3초에서 중단, 최종 관측 3,006.1ms, RED |
| 오류 무시 역레그 | `Native failure was admitted`, wrapper exit 1(예상 RED) |
| 64MiB/s 완화 역레그 | `Exact 32MiB/s must be RED`, wrapper exit 1(예상 RED) |
| 원복 정레그 | 최종 실제 네이티브 조회 회복, 1,056.5ms, 실제 프로세스 0에서 GREEN |
| 재조회 파일 읽기 | 파일 읽기를 강제로 실패시켜도 정상 재조회는 읽기 횟수 0, 초기화 0.128ms, 네이티브 수집 1,037.9ms로 성공 |
| 매회 읽기 역레그 | 읽기 횟수 1 및 실제 강제 읽기 오류 관측, `Warm query must not reopen its source file`, wrapper exit 1 |
| 생산 레그 거부 | 실제 AST에서 실행 전/중/후 거부문을 실행해 오류 레그 차단/폐기 확인 |
| 실제 30초 시계 | 23 checks, exit 0. 첫 레그 30.082초; 두 번째 레그는 중간 API 오류 후 다시 안정 시간을 쌓아 50.051초. 이후 변경하지 않은 생산 소비자의 시간 검증은 이 원본을 재사용 |
| 프로세스 종료 | 보유 핸들에서 최종 쓰기 차분 589,824 B, 1.0098초 관측 |
| 프로세스 생성 | 관측 중 태어난 PID의 0.7170초 생존 구간 및 실제 누적 바이트 관측 |

실제 저부하/프로세스 0 상태의 GREEN은 연속 관측 원본에도 보존한다.
외부 Git 부하로 인한 RED를 정상 조회 GREEN으로 바꿔 보고하지 않는다.
테스트 오류 주입은 실카운터 오류·3초 시간축·원시 숫자 변화를 검사하며,
판정 불리언 하나만 만들어 통과시키지 않는다.

## 연속 관측 및 실행 환경

새 생산 소스 SHA-256:
`690DF12A26D59AEC3BCF3932608436B09DD080CC301ED6DF5E1DBA76EB5A2F05`.
`observe_stutter_f_native_io.ps1`은 첫 콜드 조회부터 전량을 JSONL에 남기며,
오류 표본을 삭제하거나 관측을 재시작해 숨기지 않는다. BelowNormal로 실행한다.

첫 시도는 **불합격**이다. `native_48628_20260910_032433.jsonl`의 912표본,
1,873.8초 중 03:49:56(6,100.8ms), 03:50:07(3,012.5ms) 두 조회가 실패했다.
오류를 그대로 보존하고 해당 관측만 종료했다. 원본·당시 소스·실패 receipt는
`attempt1_sources/`, `attempt1_failed_receipt.json`, `attempt1_observation_summary.json`에 있다.
첫 시도는 35분 수용 근거로 사용하지 않는다.

이후 코드 검토에서 발견한 매회 소스 파일 읽기를 제거했다. 강제 파일 읽기 실패로
해당 취약점을 역검증했지만, 첫 시도 원본은 단계별 시간이 없어 실제 두 지연의 위치를
사후 확정할 수 없다. 제거한 취약점과 관측된 두 실패의 인과관계를 확정했다고 쓰지 않는다.

수정된 가드 SHA-256:
`91471418C28498D34BA589745B77C7987C6CB000EFC58992350810D82F89E5CD`.
관측: 2026-09-10 **03:58:25.324~04:33:30.470 KST**, 2,105.145초.
원본 `native_51792_20260910_035825.jsonl`과 동명 `.receipt.json`.
이 관측은 시작/종료의 C# 및 PowerShell 가드 해시 동일성도 검사한다.
동시 기존 조회는 `legacy_45292_20260910_035930.jsonl`에 독립 기록한다.

| 최종 관측 항목 | 결과 |
|---|---:|
| 실제 조회 표본 범위 | 2,104.049초(35분 이상) |
| 조회 수 / 조회 실패 | 1,029 / **0** |
| p50 / p99 / 최대 지연 | 1,036.879 / 1,051.562 / **1,183.861ms** |
| 반복 조회 초기화 최대 | 0.919ms |
| 조회 시작 사이 최대 간격 | 2.227초 |
| 정상 조회 GREEN | 825 |
| 실제 Git/LFS 고부하 RED | 204(조회 자체는 성공) |
| 원본 전량의 임계값 / 예산 | 33,554,432 B/s / 3,000ms |
| 시작/종료 소스 동일성 | true |
| 관측기 wrapper | exit 0, `N1_NATIVE_OBSERVATION: ok` |

| 같은 시간창의 기존 WMI 실패(KST) | 기존 지연(ms) | 겹친 새 조회(ms) | 새 게이트 판정 |
|---|---:|---|---|
| 04:05:08.989 | 3,027.644 | 1,027.674 / 1,034.803 | GREEN / GREEN |
| 04:21:16.173 | 3,025.206 | 1,032.447 / 1,030.342 | 고부하 RED / 고부하 RED |

두 WMI 실패 간격은 967.183초이며, 모두 BITS `Stopped → StartPending`이었다.
두 번째 시간창에서 새 계수기는 실제 고부하를 읽었으므로 측정을 허용하지 않았다.
조회 생존과 레그 입장 허용을 혼동하지 않는다. 재계산과 시간창 결합은
`final_observation_summary.json`에, 해당 이벤트는 `*_final_observation.json`에 보존했다.
환경은 Windows 11 Home 10.0.26200이다.

이전 비교용 기존 경로 관측도 `legacy_44744_20260910_031637.jsonl`에 보존했다.
207조회·2,200.8초에 실패 3건: 03:16:37(3,071.2ms), 03:32:50(3,014.7ms),
03:49:02(3,019.4ms), 모두 BITS `Stopped → StartPending`이었다.

## 격리와 추가 게이트

D: 전체 트리 복사는 80GiB 보존선 검사에서 차단되어 수행하지 않았다.
tools/docs만의 작은 트리를 별도 예산으로 만들었으며 보존선을 낮추지 않았다.
Godot 실행용 트리는 E:에 같은 기준 커밋으로 별도 생성한다:
`E:/codex_tmp/bosspong_n1_validation_cb5d28ad7`.
소스+기존 import 캐시 예상 65,539,827,303 B, 준비 후 예상 여유
448,356,129,177 B로 동일한 80GiB 보존선 검사를 통과했다.
원본 프로젝트·캐시는 읽기만 하며 새 headless import는 실행하지 않는다.
캐시 복사는 03:56:22의 게임/창 또는 레인 감지로 자기 복사 프로세스만 자동 중단했다.
불완전한 파일을 명시적으로 다시 복사하고, 이후에는 재시작 가능한 복사와 실행 중 감시를
사용했다. 다른 세션의 프로세스·잠금·본 트리 소스는 변경하지 않았다.

접촉 `.gd` 파일은 0개이므로 접촉 GDScript 경고 검사 대상은 없다.
접촉 PowerShell 4개 파일의 파싱 오류 0건, 실제 C# 컴파일 및 관련 씰 통과.
E: 검증 트리의 scenes/scripts/project 설정은 기준 커밋 대비 변경 없음으로 확인했다.
후보 도구 5개 중 C#·관측기·새 씰은 바이트 동일하고, 기존 PowerShell 2개는 CRLF/LF만
다르다. 정규화 문자열 전량 대조 및 양쪽 원시 해시는 `runtime_source_receipt.json`에 있다.

**Headless load 통과**: `headless_load_42488.log`, `N1_HEADLESS_WRAPPER_EXIT=0`,
`[ApplicationQuitCoordinator] graceful headless shutdown complete`,
`Godot headless load check passed.`. 기존 캐시의 물리 복사만 사용했고 headless import는
실행하지 않았다. 복사 완료 원본은 `runtime_cache_resume_51256_2.log`(실패 0, exit 1은
Robocopy의 정상 복사 코드), `runtime_preparation.json`이다.

최종 `git diff --check`는 exit 0이다. 편집 트리에서 위 후보 5개 도구와 이 보고서만
커밋하며, E: 트리는 같은 도구를 적용한 별도 실행 검증 증거로 보존한다.

재현 진입점:

```powershell
powershell -NoProfile -File godot/tools/tests/stutter_f_external_io_guard.ps1
powershell -NoProfile -File godot/tools/tests/stutter_f_native_io_guard.ps1 -ReverseIgnoreErrors
powershell -NoProfile -File godot/tools/tests/stutter_f_native_io_guard.ps1 -ReverseThreshold
powershell -NoProfile -File godot/tools/tests/stutter_f_native_io_guard.ps1 -ReverseWarmRead
powershell -NoProfile -File godot/tools/tests/stutter_f_native_io_guard.ps1 -AdmissionTiming
powershell -NoProfile -File godot/tools/observe_stutter_f_native_io.ps1 -OutputDirectory D:/tmp/stutter_audit_0902/n1_recheck -DurationSeconds 2105
```

역레그 세 개의 exit 1은 기대한 실패다. 일반 씰은 exit 0 및 최종 `ok`를 모두 요구한다.
관측은 각 조회의 성공/실패와 실제 고부하 RED를 구분하며, 실패한 시도를 삭제하지 않는다.
