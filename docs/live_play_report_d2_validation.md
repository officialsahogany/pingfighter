# D2 실판 판정 도구와 재현 영수증

## 2026-10-16 CPU32 후보 정의

이하 rev별 표와 25% 설명은 당시 기록이다. 새 분석기는 평균
`external_cpu_cores`(관측한 Godot 외 CPU초 합/경과초) **≥4.0**으로 경합을 판정한다.
32스레드에서는 12.5%가 4.0이며, 25%를 그대로 쓰지 않는다. 짧은 최고값 calibration도
`external_cpu_peak_cores`로 변경했다. 옛 퍼센트 CPU calibration은 무시하며 disk/GPU 축은 유지한다.
새 collector는 표본마다 `logical_processors`와 cores를 기록하고 옛 %는 보고용으로 보존한다.
옛 로그에 cores도 논리 수도 없으면 CPU는 UNOBSERVED다. 논리 수가 있으면
`% × 논리 수 / 100`으로 변환한다. 정의가 다른 ‘조용함/경합’ 분류끼리 비교하지 말고 원값을 비교한다.

`run_live_play_report.ps1 -Watch -MeasureProcessId <엔진 PID>`는 읽기 전용으로
대상·부모 마스크와 CPU 집합 안팎 간섭을 추가한다. 대상 affinity를 변경하지 않는다.
진입 실행기의 `-MeasureCpuSet`, 시범 방법과 제한은 [CPU 집합 측정 레인](measurement_cpu32_lane.md)을 따른다.
`read_mib` 정의/예산에는 영향이 없다. 기존 실측 기록을 새 하드웨어의 보정 기준으로 채택하지 않는다.

기준 커밋 `f20f9080b845e69adf6b47625c7a01138229d7c7`, 격리 브랜치
`codex/d2-live-report-20260912`. 본 트리 편집·착지·푸시는 하지 않았다.
사용자의 **Godot 미실행** 지시가 핸드오프의 런타임 검사 목록에 우선한다.
Python/PowerShell 실행 증거와 Godot 미검증을 구분한다.

## 실행

```powershell
# 활성 로그를 먼저 새 폴더에 복사한다. 이전 동일 캐릭터 집합 보고서가 있으면 자동 대조한다.
./godot/tools/run_live_play_report.ps1
./godot/tools/run_live_play_report.ps1 -Log D:/tmp/rotated.log -Baseline D:/tmp/previous.log
# 자동 대조를 생략하려면 -NoBaseline. 기본 출력 루트는 D:/tmp/live_play_reports.

# 분석기 직접 실행은 이미 복사한 로그에 사용한다.
py -3 -B godot/tools/analyze_live_play.py D:/tmp/snapshot/godot.log --json
py -3 -B godot/tools/tests/test_analyze_live_play.py
py -3 -B godot/tools/tests/test_analyze_live_play.py --reverse-fixture
py -3 -B godot/tools/tests/test_analyze_live_play.py --reference-dir D:/tmp/live_play_reports/d2_validation_20260912_035540
```

래퍼는 `yyyyMMdd_HHmmss` 폴더에 `godot.log`, 선택적 `baseline.log`, 정책 사본,
`report.json`, `report.txt`, `snapshot.json`을 남긴다. 같은 초에 충돌하면 GUID
접미사를 붙인다. 원본 로그는 읽기 위한 복사 이외에 접근하지 않는다. 기본 기준선은
이번 호출 전에 만들어진, **전체 캐릭터 집합이 같은** 직전 정상 파싱 보고서의
사본이며, SHA256 불일치는 오류다. 정책 FAIL 보고서도 유효한 기준선이다.

마지막 줄은 `LIVE_PLAY_REPORT exit=<n> report=<경로>`다.
종료 0은 모든 정책 PASS/UNOBSERVED, 1은 하나 이상의 정책 FAIL, 2는 입력·파싱·출력 오류다.
정책은 파일의 `checks`와 `<`, `<=`, `==` 연산으로 평가한다.
그룹 내 알려진 FAIL이 UNOBSERVED보다 우선한다. 관측 누락을 PASS나 0으로 만들지 않는다.

## 집계 계약과 핸드오프 수치의 서로 다른 모집단

정본 `canonical_by_stage` / `canonical_by_character`는 항상
`00.playfield_frame_total n >= 100`, 메타 8종 중 `max > 1000us` 창 제외,
`process.shell.delta max >= 27776us`를 사용한다. 정지급은 유효 창의 shell max
`>=60000us`다. `low_n_windows`와 playfield 라벨 자체가 없는 창은 따로 표시한다.
flow/playfield 평균과 정본 라벨 Δ는 관측한 창들의 avg 산술평균이며 n 가중치를 쓰지 않는다.
정본 Δ는 같은 스테이지/캐릭터의 **각 라벨 관측 창이 양쪽 모두 50개 이상**일 때만 출력한다.
rev1은 기존 7종에 `35.tower_ascent_flow`를 추가했다. 플레이필드 패스에서 그리는
등정 종료 대시보드도 전투 모집단에서 제외하며, 정확히 1000us인 창은 유지한다.
아래 표는 D2 최초 실로그의 보존된 기대값이며 rev1에서 수정하지 않는다.

핸드오프의 정본 전체 스테이지 수치는 이 규칙과 일치하지만, 캐릭터별 예시와
`+1.38ms` 대조는 다른 필터였다. 로그에서 다음 산식을 재현했다.

| 예시 | 재현 모집단 | 결과 |
|---|---|---|
| run8_2029 viper S1 | n>=100, 메타·득점 모두 포함 | 93창, 37 더블링, 39.7849% |
| run9a viper S1 | n>=100, 득점만 제외, 메타 포함 | 181창, 25 더블링, 13.8122% |
| run10 smasher S1 | n>=100, 득점만 제외, 메타 포함 | 113창, 66 더블링, 58.4071% |
| run9a 제어기 합 | 두 라벨 avg 합계를 위 181창 전체로 나눔 | 648.569613us |
| run10 - run8 smasher S1 | n>=100, 득점만 제외, 메타 포함 | battle_scene +1381.102us, playfield +839.318us, pillar.hud_scene +439.932us |

따라서 `historical_by_character` 두 모집단과 `historical_delta`를 별도로 제공한다.
과거 산식의 제어기 합/Δ는 **라벨이 없는 창까지 분모에 포함**해 비용을 희석한다.
관측 창 수와 분모를 함께 노출하며, 라벨이 전체 모집단에서 없으면 null/UNOBSERVED다.
이 값은 재현 대조용이며 **정본·정책 판정에는 사용하지 않는다**.
동일한 자료의 정본 run9a viper S1은 145창/10 더블링/6.8966%,
두 제어기를 함께 관측한 123창의 avg 합은 985.228455us다.
정본 run10 - run8 smasher S1 Δ는 각각 +1067.705/+703.148/+448.674us다.

득점 집계는 controller 라벨이 관측된 모든 창을 포함한다(메타·n<100도 포함).
잔여는 각 창의 `process.shell.delta max - process.shell.total max - physics.shell.total max - draw.shell.total max`다.
이는 동일 프레임의 비용 분해가 아니며 음수도 보존한다. 더블링 최대 라벨 귀속 역시
창 단위 동반 관측이다. 총계·shell·오케스트레이션·playfield 총계를 제외하고
max 동률은 라벨 사전순으로 하나만 선택한다.

로딩 영수증은 session/character/stage가 일치하는 다음 첫 정본 창에 연결한다.
새 로딩 진입이나 새 세션을 넘겨 빌리지 않으며, 첫 창에 프리웜 라벨이 없으면
나중 창의 값을 대입하지 않는다. 제공된 네 로그에서는 첫 정본 창의 해당 라벨이
모두 미관측이었다. 그러므로 P2의 첫 창 항목은 UNOBSERVED이며, run8_current는
별도의 득점 threaded 영수증 1건으로 P2 FAIL이다.

## 실로그 결과

원본 `D:/tmp/live_play_20260910_loadout/`의 네 파일을 먼저
`D:/tmp/live_play_reports/d2_validation_20260912_035540/`로 복사했다.
이후 검증과 래퍼 호출은 사본만 사용했다.

| 사본 | 정본 스테이지별 더블링 | 득점 창/더블링 | 득점 threaded>0 | 래퍼 보고서 폴더 |
|---|---|---|---|---|
| run8_2029.log | S1 45/230 = 19.57%, S2 9/80 = 11.25% | 47/7 | 0 | `D:/tmp/live_play_reports/20260912_041457` |
| run9a_0218.log | S1 10/145 = 6.90%, S2 3/73 = 4.11%, S3 22/45 = 48.89%, S4 11/108 = 10.19% | 67/12 | 0 | `D:/tmp/live_play_reports/20260912_041458` |
| run10_hanmiryang.log | S1 39/67 = 58.21%, S2 49/67 = 73.13% | 20/13 | 0 | `D:/tmp/live_play_reports/20260912_041459` |
| run8_current.log | S1 30/77 = 38.96%, S2 8/14 = 57.14% | 15/8 | **1** | `D:/tmp/live_play_reports/20260912_041500` |

네 래퍼 모두 실제 프로세스 종료와 마지막 줄이 **exit=1**이었다(정책 위반 검출).
검증 도구 오류나 파싱 오류가 아니다.

| 로그 | P2 | S5 | M6 | M7 | M5 |
|---|---|---|---|---|---|
| run8_2029 | UNOBSERVED | PASS | FAIL | FAIL | FAIL |
| run9a | UNOBSERVED | PASS | FAIL | FAIL | PASS |
| run10 | UNOBSERVED | FAIL | FAIL | UNOBSERVED | UNOBSERVED |
| run8_current | FAIL | FAIL | FAIL | FAIL | FAIL |

`reference_check.txt`의 `LIVE_PLAY_REFERENCE_CHECK exit=0 checks=28`로 위 정본·보조 모집단·Δ·영수증·시간을 검증했다.
전체 5.08~17.68MB 로그 4개의 분석 시간은 각각 0.4471/0.5100/0.5088/0.1901초였다.
반복 중 좋은 값만 선택하지 않았다. 파일별 SHA256:

```text
run8_2029        b2988ff48568cc1757e083f46fb5c3dc55e69f2131a9478eaa4aef665644568f
run9a_0218       92959255011ab237a68754cd97f0938f9bf639990045158f27f367f3ffe28958
run10_hanmiryang 5dc3b86101033cb9379c93eac89fb3345030843afc167799c5a0e7196d49e0fa
run8_current    29cdad152f82af9b55674597154f792b8aee12175917bc89294241f60f42862e
```

## 로드아웃과 검증 경계

기존 owner/call path `battle_scene_stage_intro_flow_lifecycle.begin_ball_spawn_intro`
→ `battle_perf_logger.log_battle_entry_loadout` → `battle_perf_loadout_snapshot.build`를 유지한다.
새 키는 `equipped_mythic_ids`, `owned_passive_ids`, `guardian_summary`, `effective_perk_levels`다.
아이템 분류는 런타임 카탈로그 type/rarity를 따르며 **soul_burst는 passive**다.
신화 장착은 장착 플래그 또는 `_equipped_slot`을 사용한다. 수호령은 현재 id와
두 액티브·두 패시브 스킬의 유효 레벨을 표시한다. 존재하지 않는 단일 수호령 레벨을 만들지 않는다.
퍽은 보너스·융합을 반영하는 production accessor를 호출한다.
기존 로드아웃 키·compatibility id·진입 1회 계측 소유권은 유지한다.

Python 씰 20개는 `LIVE_PLAY_REPORT_TESTS exit=0 tests=20 failures=0 errors=0`으로 통과했다.
임계값 양방향, 메타 7종, 잔여 누락/음수, 영수증 경계,
Δ 49/50창·정렬·역방향, 정책 경계, 원본 보존, 래퍼 종료 0/1/2,
동일 캐릭터 기준선·충돌 회피, CI/pre-push 등재를 검사한다.
27,777us로 바꾼 `--reverse-fixture`는 **의도한 exit=1**이다.
P1 기존 Python 14개 검사도 통과했다.
CI/pre-push focused 목록은 483/483으로 일치한다. 이것은 Godot smoke 실행 결과가 아니다.
하네스는 sparse 입력 문서를 추가 실물화한 뒤
`agent harness verification: ok`, 실제 종료 코드 0이었다.

실제 아이템/퍽/수호령 런타임 객체를 사용하는 기존
`battle_perf_loadout_entry_smoke.gd`를 확장하고 CI/pre-push에 함께 등재했다.
장착/보유, 유효 Lv7→Lv5, 수호령 id/스킬 레벨, 빈 배열·재진입 역방향을 단언한다.
그러나 **Godot smoke, 접촉 .gd warning scan, headless load는 사용자 지시로 미실행**이다.
Python 소스 계약 검사나 실로그 재현을 이 런타임 씰의 통과로 취급하지 않는다.
이번 후보는 이 명시된 런타임 검증 경계를 포함해 관제탑 검토 대상으로 전달한다.

## D2 rev1 소스 수정 (2026-09-12)

최초 D2는 `2b92f9743`으로 착지됐다. rev1은 현재 HEAD
`41d2a11e28c5e2d5da5a77bbf4a534f2c2d0eefe`에서 별도 브랜치로 작업했다.
`mythic_item_runtime.catalog`는 null로 시작해 프로덕션 초기화에서 주입된다.
런타임 객체만 직접 만든 씰은 이 초기화를 거치지 않았으므로, 아이템 생성 전에
`MythicItemCatalog.new()`를 주입하도록 수정했다.

Python 씰은 21개 통과(exit=0). `35.tower_ascent_flow`를 메타 목록에서 제거한
역방향은 1001us 창을 잘못 포함해 실패(exit=1)했다. 기존 기대값 표는 보존했고
`git diff --check`도 통과했다. 에셋·캐시를 준비하거나 Godot을 실행하지 않았다.
런타임 씰은 관제탑이 착지 후 전체 에셋이 있는 본 트리에서 수행한다.
앞서 보고된 `Nonexistent function 'new' in base 'GDScript'`는 발생 스크립트·행과
선행 파싱 오류가 제공되지 않아 원인 및 해소 여부를 확인하지 못했다.

## D2 rev2 계수 라벨 호환 (2026-09-12)

기준 HEAD `bfa46e3c83786db1562db915d41168e825c5990a`, 격리 브랜치
`codex/d2-rev2-20260912`. 위 기존 기대값 표는 변경하지 않았다.
`battle_perf_logger.record_retained_frame`은 HUD 프레임마다 두 비용과 두 계수를
같은 n으로 기록한다. `_build_sample_summary`의 `sum=<정수> max=<정수> n=<정수>`는
별도 `CounterSample`로 파싱해 us 라벨의 귀속·Δ·정책에 섞이지 않게 했다.
미지/깨진 개별 항목은 건별 `UNKNOWN_LABEL` 경고와 원문·행·세션·스테이지를 남기고
뒤의 정상 항목도 읽는다. 현재/기준선 경고를 JSON과 텍스트에 각각 표시한다.
헤더·영수증 JSON 파손과 정상 형식 라벨의 중복은 계속 파싱 오류다.

새 **리테인드 HUD 계수** 절은 정본 전투 창(n≥100, 메타 8종 max>1000us 제외)을
스테이지별로 집계한다. inline/static 각각 `sum(계수.sum)/sum(계수.n)`을 사용한다.
분모는 해당 라벨이 관측한 HUD 프레임이며, playfield n과 로그 경계에서 다를 수 있다.
`inline_n`/`static_n`, 합, 최대, 관측 창 수도 함께 표시한다.
`retained.total+submit avg`는 같은 창에서 두 n이 같은 양수일 때만
`sum((total.avg+submit.avg)*n)/sum(n)`으로 계산한다.
n=0·누락을 0으로 대체하지 않고 비용의 n 불일치 창 수도 표시한다.
양수 n에서 실제 측정된 0은 유효하다. 기존 비용 집계의 창 평균 방식은 유지한다.

실로그는 먼저
`D:/tmp/live_play_reports/d2_rev2_validation_20260912_101524/run13_0929_godot.log`로
복사했다(4,941,826 bytes,
SHA256 `ddf2c907d6dae7bed6651063116addabac5669b85718e088f1353c7e54d75715`).
수정 전 같은 사본은 10행 `malformed or duplicate sample label`로 exit=2였다.
수정 후 표준 래퍼가 이 사본을 다시 복사한 최종 보고서는
`D:/tmp/live_play_reports/20260912_102136/report.json` 및 `report.txt`다.
직전 스키마 열 이름 정리 전 실행도 `20260912_102006`에 보존했다.

| 스테이지 | 전투 창 | HUD n | inline 합 / n | static redraw 합 / n | total+submit avg |
|---|---:|---:|---:|---:|---:|
| S1 | 60 | 7,634 | 2,131 / 7,634 = 0.2791459261 | 2,409 / 7,634 = 0.3155619597 | 1,031.858541us |

두 계수와 비용 모두 60창에서 관측됐고 비용 n 불일치 창은 0이다.
분리한 정규식/산식으로 사본을 재계산해 위 합·분모·비용이 일치함을 확인했다.
`UNKNOWN_LABEL=0`. 정책은 P2 UNOBSERVED, S5 FAIL, M6 PASS, M7 FAIL, M5 FAIL이다.
실제 래퍼 종료 코드는 1이고 마지막 줄은
`LIVE_PLAY_REPORT exit=1 report=D:\tmp\live_play_reports\20260912_102136`이다.
이는 정책 위반 검출이며 파싱 실패(exit=2)가 아니다.

검증: `py -3 -B godot/tools/tests/test_analyze_live_play.py`의
`LIVE_PLAY_REPORT_TESTS exit=0 tests=25 failures=0 errors=0`.
새 씰은 계수 정방향 파싱·타이밍 통계 격리, 스테이지/전투 창 필터,
프레임 가중·미관측/0·분모 불일치, 깨진 항목 경고/계속 읽기 및 CLI exit=0을 검사한다.
계수 정규식을 메모리에서 `(?!)`로 바꾼 역방향은
`LIVE_PLAY_COUNTER_REVERSE exit=1 tests=1 failures=1 errors=0`으로 실패했다.
CI/pre-push는 기존 Python 씰 진입점을 각각 1회 호출하며 해당 락스텝 검사도 통과했다.
`git diff --check` exit=0. 본 트리 파일 수정, 에셋·캐시 준비, Godot 실행은 없었다.

## D2 rev3 간섭 사이드카 (2026-09-12)

기준 HEAD `17989c564b923ef09ce8ce920c9d55247d85682c`, 격리 브랜치
`codex/d2-rev3-20260912`. 소스 전용 트리에서 작업했다.
`battle_perf_logger.maybe_log`의 `[BattlePerf-Samples]` 출력에
`wall=%.6f;` 항목 하나를 추가했다. 값은 `Time.get_unix_time_from_system()`의
Unix UTC 초이며, 분석기는 비용·계수와 별도 시각 종류로 파싱한다.

플레이 중 실행 예시(godot 디렉터리 기준):

```powershell
./tools/run_live_play_report.ps1 -Watch -WatchSeconds 120 -NoBaseline
```

`-WatchSeconds`를 생략하면 계속 수집한다. 시작 줄에 출력된 보고서 폴더의
`STOP_WATCH` 파일을 만들면 수집을 끝내고 최종 보고서를 작성한다.
`-StopFile <경로>`로 중지 파일 위치를 지정할 수도 있다.
`-Log`·`-Baseline`·`-ReportRoot`는 기존과 같고 마지막 줄은 계속
`LIVE_PLAY_REPORT exit=<n> report=<경로>`다.
Ctrl+C 강제 취소 대신 시간 제한/중지 파일을 사용해야 최종 보고서까지 완료된다.

래퍼는 먼저 로그를 고유 폴더에 복사한다. `live_play_contention.ps1`이 2초 주기로
`contention.jsonl`을 flush하고, 종료 때 로그를 다시 복사한 뒤 사본만 분석한다.
일반 모드도 원본 폴더의 사이드카를 먼저 복사한다. 기준선 사이드카는
`baseline.contention.jsonl`로 복사해 현재 세션의 CPU를 기준선에 붙이지 않는다.
분석 입력에 포함된 사이드카 경로로 보고서를 덮어쓰는 것도 거부한다.

사이드카는 실제 구간 `start_wall`/`wall`, 전체 `total_cpu_pct`, CPU 상위 5개
`top_processes`(pid/name/cpu_pct/godot), Godot 외 **전체 관측 프로세스** 합
`external_cpu_pct`를 담는다. CPU%는 전체 논리 CPU 용량을 100%로 정규화한다.
전체 CPU는 [GetSystemTimes](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-getsystemtimes)의
kernel+user에서 idle을 빼며, 프로세스는 누적 CPU 초의 차분을 같은 용량으로 나눈다.
Godot 이름은 `Godot`, `Godot_*`/`Godot.*`/`Godot-*`, `pingfighter`를 제외한다.
PID와 생성 시각으로 프로세스를 구분한다. 보호 프로세스 및 두 관측 사이에
시작/종료한 프로세스의 CPU가 누락될 수 있으므로 unreadable/new/exited 수와
전체 CPU 중 프로세스에 귀속되지 않은 `unattributed_cpu_pct`를 함께 보존한다.
외부 CPU는 관측 가능한 프로세스 합이며 완전한 OS 스케줄링 추적은 아니다.
수집기는 BelowNormal을 확인하고 종료 시 호출자 우선순위를 복원한다.

정렬은 로그의 `[wall-2, wall]`과 사이드카 구간의 겹친 길이를 가중치로 사용한다.
2초 전부 관측됐을 때 외부 CPU 평균 ≥25%이면 `CONTENDED`, 미만이면
`NON_CONTENDED`다. 파일 순서 대신 시각으로 정렬한다. wall·사이드카 누락이나
관측 공백은 `UNOBSERVED`이며 가까운 다른 시각을 빌리지 않는다.
잘못된 사이드카 구간/중복 구간은 파싱 오류로 처리한다.
창별 **외부 CPU%** 표와 정본 더블링의 **ALL / NON_CONTENDED** 두 줄을 출력한다.
JSON의 기존 정본 행은 ALL이며 `non_contended` 하위 행과 간섭/미관측 창 수가 추가됐다.

정책은 **NON_CONTENDED만** 사용한다. 득점 영수증은 같은 세션의 다음 sample flush에
귀속한다. 첫 prewarm 창이 간섭이면 나중 창으로 대체하지 않는다.
기존 역사 대조·득점 진단·귀속·Δ는 전체 창을 보존한다.
위 rev2까지의 기대값/정책 표는 당시 검증 기록이다. wall/CPU가 없는 과거 로그도
전체 수치는 그대로지만 rev3 정책은 UNOBSERVED가 된다. 로컬 과거 로그 씰의 P2 기대만
이 명시된 모집단 변경에 맞췄으며 양성 영수증 1건 자체는 계속 검사한다.

검증 결과:

- `LIVE_PLAY_REPORT_TESTS exit=0 tests=29 failures=0 errors=0`.
  시각 정/역·겹침 가중·관측 공백·25/24.999% 경계, CONTENDED 분리,
  정책/영수증 제외, 기준선 분리, Windows CPU 산식·실수집·중지 파일,
  원본 보존 및 CI/pre-push 기존 진입점 락스텝을 검사했다.
- 임계값을 메모리에서 25.001로 바꾼 역방향은
  `LIVE_PLAY_CONTENTION_REVERSE exit=1 tests=1 failures=1 errors=0`이었다.
- 기존 실로그 사본 대조: `LIVE_PLAY_REFERENCE_CHECK exit=0 checks=28`.
- 실제 Windows CPU 수집 + 수집 중 추가한 합성 로그의 통합 검증:
  `D:/tmp/live_play_reports/20260912_135530/`, 사이드카 4행, 두 로그 창 모두
  2초 완전 관측(외부 CPU 16.1940%, 9.7594%), 래퍼 실제 exit=0 및 마지막 줄 확인.
  이것은 합성 로그/실제 CPU 검증이며 게임 플레이 성능 증거가 아니다.
- 개발 중 CPU 정수 반올림과 로컬 날짜 변환의 9시간 오프셋을 발견·수정했다.
  오프셋 실패 수집 `20260912_135423`도 보존했다. 관련 산식/Unix 시각 씰을 추가했다.
- `git diff --check` exit=0. 본 트리 파일 편집, 에셋/캐시 준비, Godot 실행은 없었다.
  로거의 실제 엔진 출력은 전체 에셋 트리에서 후속 실판으로 확인해야 한다.

## D2 rev3.1 사이드카 부재 폴백 (2026-09-12)

기준 HEAD `bab97586e96a22c5cefabc41e7e1ced124d4e06b`, 격리 브랜치
`codex/d2-rev3-1-20260912`. rev3의 관측 부재 정책을 다음과 같이 변경했다.

| CPU 관측 | 정책 모집단 | 표기 |
|---|---|---|
| 사이드카가 있고 외부 CPU까지 정렬된 창 ≥1개 | NON_CONTENDED | CONTENTION=VERIFIED |
| 사이드카 없음, 또는 정렬된 창 0개 | ALL | CONTENTION=UNVERIFIED |

빈 사이드카, wall 누락, 시각 불일치, 2초 미만 부분 관측만 있는 경우도
UNVERIFIED다. 모든 정렬 창이 CONTENDED인 경우는 VERIFIED를 유지하고
NON_CONTENDED 모집단이 비어 있으므로 해당 정책은 UNOBSERVED다.
폴백은 CPU 입장 조건만 바꾼다. 정본 n/메타 제외와 득점 scope 조건은 유지하며,
P2 영수증/첫 prewarm도 ALL 기준으로 돌아간다. 진단 표의 미관측 CPU 값을
비간섭이나 0으로 바꾸지는 않는다.

JSON `policy_admission`에 contention/population/aligned_windows를 기록한다.
텍스트 정책 절 머리는 `Policy decisions: CONTENTION=... population=...`이며,
래퍼 마지막 줄은 `LIVE_PLAY_REPORT exit=<n> CONTENTION=<상태> report=<폴더>`다.
`snapshot.json`에도 같은 admission 정보를 보존한다.

실로그 `run15_1254_godot.log`는 먼저
`D:/tmp/live_play_reports/d2_rev3_1_validation_20260912_142539/`로 복사했다.
11,119,384 bytes, SHA256
`06db328ac623aa908616acddf0ab718fa6f6e167f75dde059569adbd38a4a480`.
수정 전 같은 사본은 CPU 미관측으로 정책을 제외해 exit=0이었다.
수정 후 표준 래퍼의 최종 사본/보고서는
`D:/tmp/live_play_reports/20260912_142809/`이며 사본 byte/hash 일치를 확인했다.
사이드카 없음, 정렬 창 0개, 정책 모집단 ALL. P2 UNOBSERVED, S5 FAIL,
M6 PASS, M7 FAIL, M5 FAIL이었다. 실제 프로세스 exit=1과 마지막 줄:

```text
LIVE_PLAY_REPORT exit=1 CONTENTION=UNVERIFIED report=D:\tmp\live_play_reports\20260912_142809
```

Python 씰은 `LIVE_PLAY_REPORT_TESTS exit=0 tests=30 failures=0 errors=0`.
같은 로그의 사이드카 유/무에 따른 정책 PASS/FAIL 및 JSON·정책 절·래퍼 표기를
정/역으로 검사했다. 정렬 0개 변형과 모든 창 간섭인 경우도 검사한다.
메모리에서 NON_CONTENDED를 강제해 폴백을 제거한 역방향은
`LIVE_PLAY_FALLBACK_REVERSE exit=1 tests=1 failures=5 errors=0`이었다.
기존 실로그 대조는 `LIVE_PLAY_REFERENCE_CHECK exit=0 checks=28`이며,
run8_current P2의 ALL 기대값 FAIL을 복원했다. CI/pre-push의 동일 씰 진입점
검사와 `git diff --check`도 통과했다. 본 트리 편집, 에셋/캐시 준비,
Godot 실행은 없었다.

## 부트 마커 시간 추가 (2026-09-13)

기준 HEAD `6da66f10d3d9ca03b72e08a1324ba2c7fbe19769`, 격리 브랜치
`codex/d2-boot-20260913`. 기존 `battle_perf_boot_markers.gd`의 출력은
`[BattlePerf-Boot] wall=<초> phase=<단계> ticks_usec=<정수> owner=<정수>`다.
`battle_scene_ready_lifecycle`이 begin을, `battle_spawn_overlay_draw_coordinator`가
first_battle_frame을 기록한다. 이번 변경은 분석기와 씰·문서에만 있다.

보고서 상단(세션 신원 표 앞)에 **부트 시간 (초)** 절을 추가했다.
JSON `boot`에는 status/marker_count/observed_boots/boots를 넣으며,
각 boots 행은 session/owner, `boot_seconds`, 계산 시계 `clock`, status/reason,
원본 begin/first_battle_frame 마커와 `wall_seconds` 차이를 보존한다.
같은 세션·owner의 begin 이후 first_battle_frame만 한 번 연결한다.
두 ticks_usec이 있으면 `(끝 ticks - 시작 ticks) / 1,000,000`으로 계산해
벽시계 보정의 영향을 피하고, ticks가 없는 이전 형식은 wall 차이로 계산한다.
누락·역순·음수 시간은 UNOBSERVED다. 반복 begin은 이전 begin을 미완료로 남기고,
완료한 begin을 중복 first_battle_frame에 재사용하지 않는다.
이 값은 마커 begin부터 첫 전투 프레임까지이며 프로세스 실행 이전 구간을 포함하지 않는다.
CPU 간섭 입장 조건이나 기존 정책 판정에는 영향을 주지 않는다.

검증: `LIVE_PLAY_REPORT_TESTS exit=0 tests=34 failures=0 errors=0`.
정확한 초 환산·JSON/상단 표·정책 불변, 세션/owner 경계·누락·중복·역순,
ticks 우선·wall 폴백·벽시계 역행·0초·잘못된 마커를 검사했다.
세션/owner 경계를 메모리에서 제거한 역방향은
`LIVE_PLAY_BOOT_REVERSE exit=1 tests=1 failures=1 errors=0`으로 실패했다.
CI/pre-push는 기존 Python 씰 진입점에 이 검사를 포함한다.

표준 래퍼 합성 마커 검증 `D:/tmp/live_play_reports/20260913_105240/`는
1,000,000→4,250,000 ticks_usec 쌍을 **3.250000초**로 표시하고,
JSON boot_seconds=3.25, 실제 wrapper exit=0이었다.
실사용 로그는 먼저 `D:/tmp/live_play_reports/d2_boot_validation_20260913_104843/godot.log`로
복사했다. 이 사본에는 부트 마커가 없어 `20260913_105241` 보고서는
부트 UNOBSERVED, wrapper exit=0이었다. 합성 시간을 실판 측정으로 취급하지 않는다.
`git diff --check` 통과. 본 트리 파일 편집·Godot 실행·에셋/캐시 준비는 없었다.

## D2 rev4 간섭 세 축 (2026-09-13)

기준 HEAD `dd5549bbf9941de38168344e0263a66e26092850`, 격리 브랜치
`codex/d2-rev4-20260913`. 수집·정렬·판정·교정 기능을 추가했다.
**지정 두 과거 판으로 실제 임계값을 교정하는 항목은 미완료**다. 두 사이드카에는
2초 CPU 평균만 있으며 새 세 축은 기록되지 않았다. 아래 `UNOBSERVED` 영수증을
실제 교정 성공이나 청정 판의 비간섭 인증으로 해석하면 안 된다.

`-Watch`의 schema 2 사이드카는 기존 2초 CPU 평균/상위 5개 프로세스를 유지하고
다음 관측을 추가한다.

| 필드 | 관측 |
|---|---|
| `external_cpu_peak_pct` | 200ms 목표 주기 하위 샘플의 Godot 외 CPU 최댓값 |
| `cpu_subsamples` | 각 하위 샘플의 실제 start_wall/wall/elapsed_seconds/외부 CPU |
| `disk_read_bytes_sec`, `disk_write_bytes_sec`, `disk_bytes_sec` | PhysicalDisk(_Total)의 읽기/쓰기 및 합계 B/s; 모든 프로세스와 커널의 실제 디스크 I/O |
| `gpu_engine_pct` | `\GPU Engine(*)\Utilization Percentage`의 유효 엔진 합; 100% 상한 없음 |
| `device_samples` | 디스크/GPU 카운터의 실제 구간과 값 |

디스크는 네트워크 등의 비디스크 I/O도 포함하는 Process I/O 카운터로 대체하지 않는다.
[Get-Counter](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-counter?view=powershell-7.5)는
별도 PowerShell runspace에서 1초 주기로 읽어 200ms CPU 루프를 막지 않는다.
CPU는 native GetProcessTimes 차분을 사용한다. 구간이 400ms를 넘긴 하위 샘플이나
시계 불일치는 미관측이다. GPU/디스크 카운터 부재·오류·초기 관측 부족은 null로
보존하고 보고서에는 UNOBSERVED로 표시한다. 수집기는 BelowNormal을 유지한다.

디바이스 카운터는 비동기로 도착한다. 사이드카 상위 디스크/GPU 요약 값의 구간은
`device_summary_start_wall`/`device_summary_wall`이며 CPU 행 구간과 다를 수 있다.
분석기는 상위 요약 대신 `device_samples`의 시각으로 로그 `[wall-2, wall]`에 정렬한다.
CPU는 겹치는 하위 샘플의 최댓값, 디스크/GPU는 구간 길이 가중 평균이다.
각 축에 2초 전체 관측을 요구하고 공백을 0으로 메우지 않는다.

세 축 중 **관측값 ≥ 교정 임계값인 축이 하나라도 있으면 CONTENDED**이며,
보고서 JSON/텍스트에 세 축과 `triggers`를 함께 기록한다.
NON_CONTENDED는 세 축 모두 관측되고 교정된 경우만 가능하다. GPU 미관측 중에도
관측된 다른 축의 임계 초과는 CONTENDED로 판정한다. 분류 가능한 창이 0개면
rev3.1의 ALL/CONTENTION=UNVERIFIED 정책 폴백을 사용한다. 기존 schema 1의 CPU
평균을 새 200ms 최댓값으로 바꾸지 않는다. `cpu_unobserved_windows`는 JSON 호환을
위해 이름을 유지하며 이제 세 축 판정 UNOBSERVED 창 수다.

`calibrate_live_play_contention.py`는 양쪽 판의 모든 BattlePerf 창을 사용한다.
청정 오검출 0건 조건은 메타·n<100 창까지 포함하며 정본 전투 창만 골라 임계를 낮추지 않는다.
축별 임계는 `nextafter(청정 창 최댓값, +infinity)`로, `>=` 비교에서 청정 창을
하나도 제외하지 않는 가장 작은 표현 가능한 실수다. 이상치를 제거하지 않는다.
청정 창 관측이 빠진 축은 임계를 null로 남긴다. 양쪽 세 축 관측이 완전하고 간섭 판에서
1창 이상 검출되면 CALIBRATED/exit=0, 구별되지 않으면 INSEPARABLE/exit=2,
관측이 부족하면 UNOBSERVED/exit=2다. 결과 JSON에는 축별 관측 수·최댓값·임계,
분류 수와 로그/사이드카 SHA256을 보존한다.

```powershell
# 새 청정/간섭 판을 Watch로 수집한 뒤, 각 보고서 폴더의 사본으로 교정한다.
py -3 -B godot/tools/calibrate_live_play_contention.py --clean D:/tmp/clean/godot.log --contended D:/tmp/contended/godot.log --output D:/tmp/contention_policy.json
./godot/tools/run_live_play_report.ps1 -Watch -ContentionPolicy D:/tmp/contention_policy.json
```

GPU/디스크 초기 카운터와 마지막 전투 창을 덮을 수 있도록 플레이 전부터 수집하고
플레이 종료 뒤에도 여유 구간을 기록한다. 교정 JSON은 `-ContentionPolicy`로 지정하거나
입력 로그 옆 `contention_policy.json`으로 둔다. 래퍼는 분석 전에 이를 새 보고서 폴더에
복사하며, 기준선의 교정 파일은 `baseline.contention_policy.json`으로 분리한다.
분석기 직접 실행 옵션은 `--contention-policy`다.

지정 입력을 먼저 `D:/tmp/live_play_reports/d2_rev4_validation_20260913_210249/`로
복사한 뒤 검증했다. 양쪽 사이드카는 각각 300행이며 세 축 필드가 전혀 없다.

| 원래 보고서 | 전체 교정 창 / 정본 전투 창 | 새 축별 관측 창 | 정본 더블링 |
|---|---|---|---|
| `20260912_144237` 간섭 | 255 / 90 | CPU peak / disk / GPU 모두 0 | S1 19/55, S2 11/35 |
| `20260913_000716` 청정 | 198 / 71 | CPU peak / disk / GPU 모두 0 | S1 0/55, S2 0/16 |

`requested_pair_calibration.json`은 **exit=2 status=UNOBSERVED, 임계 3개 null**이다.
동일 검증 폴더의 `reports/20260913_212544`, `reports/20260913_212545`에서
표준 래퍼의 사본 byte 일치와 마지막 줄 **exit=1 CONTENTION=UNVERIFIED**를 확인했다.
간섭 판은 M7/M5 FAIL, 청정 판은 M7 비용 조건 FAIL이며 더블링은 0건이다.
이는 파싱 오류가 아니다. 새 축을 기록한 두 판이 있어야 실제 임계 교정을 완료할 수 있다.

검증은 기존 CI/pre-push의 동일 `test_analyze_live_play.py` 진입점에 포함된다.
Python 씰 40개와 기존 실로그 대조 28개가 통과했다. 세 축 각각의 경계 정/역,
분리 계수/정책, 하위 샘플 시각 정/역·공백, GPU 합계/부재, 최소 임계의 바로 아래 값,
교정 불가/미분리, 교정 사본 분리, Windows 실제 수집을 검사한다.
옛 CPU 평균 전용 판정을 메모리에서 복원한 역방향은 failures=4, 최소 임계를
최댓값으로 내린 역방향은 failures=1로 의도한 exit=1이었다.
`native_probe.jsonl`의 실제 8초 수집은 4행/행당 10개 CPU 하위 샘플과 디스크/GPU를
기록했다. 이는 수집 기능 증거이며 청정/간섭 게임 판의 교정 자료가 아니다.
본 트리 파일 편집·에셋 준비·Godot 실행은 없었다.

## D2 rev4.1 기본 CPU 판정 복원 (2026-09-13)

반송 후보 `540490d85`에서 `codex/d2-rev4-1-20260913`으로 분기했다.
rev4가 새 세 축의 교정을 NON_CONTENDED의 필수 조건으로 만들어, 교정 파일이 없는
schema 1 사이드카까지 정렬 0창/UNVERIFIED로 바꾼 회귀를 고쳤다.
이 절의 규칙이 위 rev4의 교정 전 판정 설명을 대체한다.

- **레거시 2초 `external_cpu_pct >= 25%` 판정을 항상 기본값으로 사용한다.**
  평균이 완전히 정렬되면 교정 파일 또는 새 축이 없어도 rev3.1과 같이 판정한다.
- 교정 JSON에 유효 임계가 있는 새 축만 판정에 추가한다. 그중 하나라도 관측값이
  임계 이상이면 CONTENDED다. 일부 축이 없거나 임계가 null이면 해당 축을 건너뛰고
  레거시 CPU 판정을 유지한다. 새 축이 레거시 CPU의 간섭을 취소할 수는 없다.
- 보고서의 교정되지 않은 축은 JSON null/텍스트 UNOBSERVED다. 원시 새 관측은
  사이드카와 분석기 Window에 보존되어 교정 전에 수집한 로그로도 교정할 수 있다.
- 레거시 CPU가 미관측이면 기존 ALL/UNVERIFIED 폴백을 유지한다. 단, 교정된 새 축의
  초과를 관측하면 CONTENDED이고, 새 세 축 모두 완전히 관측되어 임계 미만이면
  NON_CONTENDED로 판정할 수 있다. 관측 공백을 0으로 바꾸지 않는다.

보고서 머리의 세 번째 줄에 `Contention calibration file: <사용한 파일 경로>`를
표시한다. 파일이 없으면 `UNOBSERVED (legacy external_cpu_pct >=25% default)`다.
JSON 경로는 `contention.calibration.source.path`에 보존되며 래퍼 실행 시 분석에
실제로 사용한 보고서 폴더의 교정 사본을 가리킨다.

실제 새 축 교정은 **새 세 축이 기록된 청정·간섭 두 판을 확보한 뒤** 실행한다.
위 `calibrate_live_play_contention.py --clean ... --contended ... --output ...`
명령으로 파일을 만들고, `-ContentionPolicy` / `--contention-policy`로 적용한다.
고정 레거시 CPU 기준을 넘는 청정 창이 있으면 교정으로 숨길 수 없으므로 교정기는
INSEPARABLE을 반환한다. 교정 전후 CLI→JSON→머리 경로→정책 전환은 합성 새 축
픽스처로 검사했다. 과거 두 판의 새 축을 추정하거나 실제 교정 완료로 주장하지 않는다.

원본을 먼저 `D:/tmp/live_play_reports/d2_rev4_1_validation_20260913_214543/`로
복사했다. 두 사본의 표준 래퍼 출력은 각각 `reports/20260913_215045`와
`reports/20260913_215046`이다. 둘 다 실제 **exit=1 CONTENTION=VERIFIED**이며,
정책 FAIL은 원래 rev3.1 보고서와 같다.

| 판 | aligned_windows | 정본 ALL 더블링 | NON_CONTENDED 더블링 |
|---|---|---|---|
| `20260912_144237` | 255 | S1 19/55, S2 11/35 | S1 10/34 (29.4118%), S2 11/34 (32.3529%) |
| `20260913_000716` | 198 | S1 0/55, S2 0/16 | S1 0/55, S2 0/16 |

실로그 전체의 창별 판정 453개, stage/character 정본 표, 정책 전체가 이전 보고서와
일치하며 복사 전후 로그·사이드카 바이트도 일치한다.
`tests/fixtures/legacy_contention_runs.json`은 같은 두 판에서 추출한 시각·n·shell max·
메타 max와 CPU 구간을 보존한다. 원본 SHA256과 기준 구현 커밋을 포함하고,
개별 창 판정/모집단/더블링 기대값은 기존 보고서와 교차 확인했다.
이를 기존 CI/pre-push Python 씰에서 검사하므로 로컬 실로그 경로 없이도 재현한다.
교정 파일 없음/빈 임계/부분 임계/새 축 없는 로그를 각각 검사한다.
반송 후보의 판정 메서드를 메모리에서 복원한 역방향은 8분기 모두 실패했다.
최종 씰은 `LIVE_PLAY_REPORT_TESTS exit=0 tests=43 failures=0 errors=0`,
기존 실로그 대조는 `LIVE_PLAY_REFERENCE_CHECK exit=0 checks=28`이며
`git diff --check`도 통과했다. CI/pre-push는 기존 동일 씰 진입점을 유지한다.
Godot·에셋 준비·본 트리 편집 없이 Python 씰과 실로그/차분 검증만 수행했다.
