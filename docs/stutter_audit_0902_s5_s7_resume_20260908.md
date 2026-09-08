# 배치 F 확장 S5~7 — 2026-09-08 재개 기록

BEFORE 정본 9레그·진입 12레그, 정식 링 12레그의 전량 표,
logger 콜백 조회 수리의 역반증·교차 2쌍, S5 금화 HUD 추가 진입과
AFTER 정본 9레그의 두 방식 판정을 완료했다. S5·S6는 두 방식과 F8의 수치 조건을
충족했다. S7은 (가) 미충족, (나)와 F8 수치 조건 충족이다. 최종 수용과 착지는 관제탑에 남긴다.
입증한 수리는 LOG ON 콜백 조회의 국소 비용 제거이며, 전체 프레임 개선과 추가 프리웜
이관 효과는 미확정이다. 근거가 부족한 프리웜 변경은 유예했다.
사용자 06:33 에디터 종료 통보 이후 재개했다. 질문 대신 아래 보수적 가정을 적용한다.

## 고정 소스와 보존 범위

- 원래 기준: `9a2e1c9bda8a229265b95f48c9c756089bed38e9`.
- 편집 트리: `D:\codex_tmp\bosspong_stutter_s57_9a2e1c9bd`.
- 후보 브랜치: `codex/stutter-s57-9a2e1c9bd-20260907`.
- 재개 시 후보 HEAD: `e948b85a990ae2a6c5686bdd8b85c042a26d3db6`.
  이 커밋은 분석 도구와 준비 기록만 추가했다. production runtime은 원래 기준과 같다.
- BEFORE 측정 게이트 HEAD: `45146fbd575c467c73eff342bf9801bf36f0da36`.
  레인/세트 실행기·분석기·배포 프로세스 검사만 추가한 준비 커밋이다.
  production `.gd`는 `9a2e1c9bd` 기준을 유지했다.
- 공유 게이트: `D:\codex_tmp\bosspong_g_gate_4e6817c99`.
  재개 시 HEAD는 F 수정5 후보 `dad7875e880ac5977cdcd09e0ed25236294a483b`였다.
  자기 토큰 확보 전에는 게이트 파일·HEAD를 바꾸지 않는다.
- 본 트리 편집·통합·푸시·다른 세션 종료·추가 풀 게이트 생성은 하지 않았다.
  후보 커밋의 착지는 관제탑이 담당한다.

증거 루트: `D:\tmp\stutter_audit_0902\s57_resume_20260908`.
`source_before_sync.json`은 Godot 경로 합집합 13,369개를 원본 blob/LFS 실물 SHA로 검사했다.
당시 tracked runtime overlay와 staged 변경은 0이었다. 기존 untracked 78개는
41개 `.gd.uid`와 37개 `.import`였으며, 모두 실제 tracked source와 연결됨을 검증했다.
`preserved_metadata_baseline.json`에 원본 해시를 고정하고 파일 자체는 보존한다.
소스 교체로 `.gd` 내용이 달라져도 UID 파일은 같은 바이트를 유지한다.
기존 `.import`는 연결된 자산 원본 해시까지 같아야 허용한다.

`gate_before_source_sync.zip`, `gate_sync.patch`, `gate_sync_manifest.json`은
두 커밋 사이 58개 경로의 교체 준비물이다. 적용 전 원본 SHA와 타세션 오버레이를
다시 확인하고, 적용 후 목표 SHA가 맞을 때만 index와 detached HEAD를 갱신한다.
LFS 실물의 Git diff 표시만으로 오버레이를 판정하지 않는다.
원본 전체 해시와 `source_snapshot_stats.json`의 파일 식별 정보를 함께 검사한다.
배포 이름 검사 보완을 포함한 준비 커밋 뒤에는 `gate_sync_v2`의 갱신된 소스
매니페스트를 사용한다. 최초 준비물은 미적용 이력으로 보존한다.

08:03:26 자기 토큰 확보 후 `gate_sync_v2`의 63개 경로를 적용했다.
기존 metadata 78개를 그대로 보존했고, 전체 13,372개 tracked Godot 경로에서
exact blob 11,112 / EOL-only 212 / LFS 실물 일치 2,048, staged/overlay/측정 중 변경 0이었다.
`source_before_s5_01.json`의 `source_exact=false`는 기존 untracked `.import` 37개 때문이다.
`admit_pinned_source.py`가 원본 자산 SHA와 metadata 78개를 재대조한
`source_admitted_before_s5_01.json`을 별도 생성했다. 원본 감사 결과는 수정하지 않았다.
각 레그 전후에는 HEAD/index, 모든 파일의 존재/크기/mtime, 코드와 metadata SHA를 검사한다.
자산의 크기 또는 mtime이 달라지면 해당 자산 SHA도 재검사한다.
실행기의 실제 SHA와 감사 도구 SHA는 각각 manifest/receipt에 고정했다.

## 레인과 무인 진행 가정

1. 에디터 종료 통보는 단독 측정 허가와 구분한다. 모든 Godot 프로세스 0,
   플래그 없음, 나이틀리 종료, 해제 후 10분, 추가 30초 정숙을 확인한 뒤 토큰을 얻는다.
2. 토큰은 `LANE_BUSY.flag`와 자기 evidence의 owner 파일에 기록한다.
   각 실행 셸에 `PINGFIGHTER_MEASUREMENT_LANE_TOKEN`을 설정한다.
   자기 토큰과 일치할 때만 창 종료 시 플래그를 삭제한다.
3. 스테이지 세트 종료·실패 뒤 10분 해제한다. 03:00을 넘길 새 세트/레그는 시작하지 않는다.
   `LAST_RESULT`와 종료 로그, 실행 중인 나이틀리 host를 모두 검사한다.
4. 최초 관찰 나이틀리는 03:27:30에 종료했고 `RESULT=FAIL STAGE=symbol-integrity`였다.
   이는 성능 결과가 아니다. 이후 나이틀리 검증 fixture host도 보수적으로 예약 중으로 취급한다.
5. 다른 세션의 headless smoke·warning/load·Vulkan QA도 companion이다.
   레인 대기 기록은 `before_s5_01_admission_wait.jsonl`에 명령줄을 포함한다.
   토큰 이전의 이 프로세스들은 **대기 사유**이며 침입 레그로 세지 않는다.
   `run_stutter_f_probe.ps1`의 기존 `Godot*` 전용 검색은 배포 실행 파일명을 놓친다.
   레인/세트/표준 probe의 동일 검색에 `DiskHearts*`, `Lingpia*`, `PingFighter*`를 추가했다.
   production `.gd` 변경 없이 모든 BEFORE/AFTER에 같은 환경 검사를 적용한다.
6. 실행 중 침입은 표준 wrapper의 `companion_during` 명령줄과 함께 해당 레그를 무효로 보존한다.
   타세션 프로세스를 종료하지 않는다. 측정 source가 달라져도 레그를 무효로 처리한다.
7. 기본 smasher 반복 서브 픽스처를 먼저 짧은 별도 링 레그로 확인한다.
   production 서브 이벤트(9)와 실제 접촉 이벤트(10)가 모두 없으면 정본으로 진행하지 않는다.
   파일럿 성공 후 같은 스테이지 창에서 fresh process 정본 3레그를 실행한다.
8. 판정에는 고정된 177창을 요구하지 않고 실제 유효 창 수를 쓴다.
   가: 각 레그 모두 `<15%`. 나: 합산 `<15%`, 개별 `≤25%`. F8은 전투 안
   `≥250ms` 컴포넌트 창 0을 별도로 판정한다. 최종 수용 선언은 하지 않는다.

## 오프라인 검증

- 기존 S57 수치 분석 반증 12개: PASS.
- 링 분석 반증 7개: PASS. 정확한 27,776µs 경계, 0-call cell 누락,
  이벤트/틱 누락·오연결, 종료 fence 누락, 서브만 있고 접촉 없음,
  영상 구간 누락, 디스크 기록 누락, companion 오염을 검증했다.
  frame/tick 개수·합산 시간·첫 tick ID도 대조한다. 전체 19개 결과는
  `offline_analysis_tests.log`에 보존했다.
- PowerShell 레인/세트 실행기: 구문 검사 PASS. 실제 토큰 확보·반납과 세트 실행은 S5에서 확인했다.
- 배포 이름 검사: 서명된 `cmd.exe` 복사본을 `DiskHearts_s57_guard_fixture.exe` 이름으로
  잠깐 실행했다(Godot/GPU 실행 아님). 실제 production 검사 함수를 호출한 대조에서
  기존 필터 탐지 0, 새 필터 탐지 1을 확인했다. fixture는 스스로 종료했다.
  `export_guard_counterexample.json`에 PID·명령줄·SHA를 기록했다.
  실제 혼잡 상태 `-RequireExclusive -PreflightOnly`도 `STUTTER_F_BLOCKED exit=3`으로
  새 Godot를 시작하지 않았다(`export_guard_busy_preflight.log`).
- 표준 headless load wrapper: exit 0, `graceful headless shutdown complete`,
  `Godot headless load check passed.` (`preparation_headless_load.log`).
  게이트 교체 전 `dad7875e8`의 일반 기능 검증이며 동시 프로세스가 있었다.
  정본 성능이나 교체 후 target 소스의 로드 검증으로 사용하지 않는다.
- 교체 후 target headless load도 exit 0, `graceful headless shutdown complete`,
  `Godot headless load check passed.`를 확인했다(`target_headless_load.log`).
- 실제 레인 확보·반납과 정본 실행은 S5에서 확인했다. 10:33 분석기 추가 반증은
  자식 wrapper가 성공해도 세트의 후속 소스 검사/해제 실패 또는 미완료 상태이면
  레그를 무효화한다. 전체 오프라인 반증 20개 PASS. 실제 S5 세트 exit는 0이다.
- 과거 S3 링 재검산: 8,643프레임, 더블링 0, production 서브 24·접촉 46.
- 과거 S4 링 재검산: 8,596프레임, 더블링 전량 8행, production 서브 16·접촉 53.
  두 보관 gzip 모두 압축 해제 SHA와 원래 바이트 수가 보관 receipt와 일치했다.
  `historical_trace_integrity.json`과 `parser_historical_*_complete.*`에 증거를 보존했다.
  **분석기 재검산 전용이며 S5~7 성능 근거에 합치지 않는다.**

링 표의 `owner_label`은 명시한 shell/집계 라벨을 제외한 뒤 가장 큰 관측 라벨 1개다.
계측되지 않은 하위 호출이 포함될 수 있으므로 leaf나 근본원인이라고 단정하지 않는다.
tick 수·tick별 측정·이벤트·engine delta·
wall time·shell 밖 시간을 남겨 선행 정지와 catch-up을 분리해 교차 실험한다.
S7 steady 링은 부트 영상 전체를 입증하지 못하므로 별도 진입 기록과 영상 구간 표기를 요구한다.

## 실행 결과

### S5 BEFORE (원래 production 기준)

파일럿 `pilot_s5_01`은 30초/2,163프레임, production 서브 7·접촉 8로
실제 랠리를 확인했다. 별도 Vulkan Mobile 760×750 캡처도 확인했다.
기록 없는 서브 대기 강제 클리어는 추가하지 않았다.

정본 `before_s5_01`은 08:10:38~08:19:17, fresh process 3×120초,
LOG+SAMPLES ON / DETAIL+RING OFF / BelowNormal / companion 0이다.
세 wrapper와 engine 모두 exit 0 및 정상 terminal line을 확인했고 세트 exit도 0이다.
`before_s5_01_comparison_v2.json`은 원본 run/battle/log 및 분석기·입력 manifest SHA를 포함한다.
최초 `before_s5_01_comparison.json`도 덮어쓰지 않고 보존했다.
당시 S6/S7 미완료 비교 CLI는 exit 3이었다. 이후 9레그를 묶은 최종 BEFORE 비교는 exit 0이다.

| 레그 | 더블링/유효 창 | 비율 | ≥250ms 전투/전체 로그 창 | D: 시작/종료/관측 최소(bytes) | companion |
|---|---:|---:|---:|---|---:|
| S5-1 | 6/59 | 10.17% | 0/2 | 110835531776 / 110803419136 / 110803025920 | 0 |
| S5-2 | 6/59 | 10.17% | 0/2 | 110802501632 / 110780874752 / 110780612608 | 0 |
| S5-3 | 0/59 | 0.00% | 0/1 | 110780219392 / 110758854656 / 110758854656 | 0 |
| S5 합산 | 12/177 | 6.78% | 0/5 | 각 run의 before_launch/running/after_exit 표본 | 0 |

S5 BEFORE는 (가)·(나) 및 F8 관측 창의 **수치 조건 충족**이다.
이는 BEFORE 수치이며 수리 효과나 최종 수용을 의미하지 않는다.
파일럿 더블링 0과 정본의 창별 더블링 결과는 다른 구간·계측 설정이다.
08:19:17.759에 자기 플래그를 삭제했고 Godot 0을 확인했다.
재확보 허용 시각은 08:29:17.759였다(`before_s5_01_window_end.json`).
10:32 재개 시 S6 대기 감시를 시작했고 타세션 F 수정5의 토큰 확보를 관찰했다.
해당 플래그는 보존하며 기다린다. 측정 전 대기이므로 침입 레그로 세지 않는다.

### S6 BEFORE (동일한 원래 production 기준)

S6 토큰 창은 11:05:58.748에 확보했다. `pilot_s6_01`은 30초/2,162프레임에서
production 서브 6·접촉 13, 더블링 프레임 0을 기록했다. 실제 Vulkan Mobile
760×750 캡처에서 테트리서·공·플레이어와 랠리 장면도 확인했다.
같은 창의 `before_s6_01` 정본은 fresh process 3×120초로 실행했으며,
세 wrapper·engine 및 세트 exit 0, companion 0, 소스 전후 검사 정상이다.

| 레그 | 더블링/유효 창 | 비율 | ≥250ms 전투/전체 로그 창 | D: 시작/종료/관측 최소(bytes) | companion |
|---|---:|---:|---:|---|---:|
| S6-1 | 0/59 | 0.00% | 0/0 | 99079684096 / 99058450432 / 99058450432 | 0 |
| S6-2 | 0/59 | 0.00% | 0/0 | 99057664000 / 99035774976 / 99035774976 | 0 |
| S6-3 | 0/59 | 0.00% | 0/1 | 99035119616 / 99013754880 / 99013754880 | 0 |
| S6 합산 | 0/177 | 0.00% | 0/1 | 각 run의 before_launch/running/after_exit 표본 | 0 |

S6 BEFORE는 (가)·(나) 및 F8 관측 창의 **수치 조건 충족**이다.
`before_s5_s6_comparison.json`에 S5/S6의 동일 source bundle과 원본 SHA를 묶었다.
S7이 미완료이므로 전체 비교 exit는 3이다. 11:16:58.095에 Godot 0으로 토큰을
해제했으며, S7 재확보 가능 시각은 11:26:58.095다(`pilot_s6_01_window_end.json`).

### S7 BEFORE (동일한 원래 production 기준)

S7 토큰 창은 11:27:47.853에 확보했다. `pilot_s7_01`은 30초/2,159프레임에서
production 서브 9·접촉 9, 더블링 프레임 0을 기록했다. Vulkan Mobile 760×750
캡처에서 아카무·분신과 점수판도 확인했다. 같은 창의 정본 `before_s7_01`은
11:31:34~11:40:18 fresh process 3×120초, 세 wrapper·engine 및 세트 exit 0,
companion 0, 전후 소스 검사 정상이다.

| 레그 | 더블링/유효 창 | 비율 | ≥250ms 전투/전체 로그 창 | D: 시작/종료/관측 최소(bytes) | companion |
|---|---:|---:|---:|---|---:|
| S7-1 | 1/59 | 1.69% | 0/4 | 98800238592 / 97179140096 / 97179140096 | 0 |
| S7-2 | 12/59 | 20.34% | 0/0 | 97178353664 / 96772947968 / 96772947968 | 0 |
| S7-3 | 0/59 | 0.00% | 0/0 | 96772292608 / 96750534656 / 96750534656 | 0 |
| S7 합산 | 13/177 | 7.34% | 0/4 | 각 run의 before_launch/running/after_exit 표본 | 0 |

`before_s5_s7_comparison.json`과 `.log`는 전체 9레그, 원본 SHA, 동일 source bundle을
검증했으며 CLI exit 0이다. 11:40:28.052에 Godot 0으로 자기 토큰을 삭제했다.

| BEFORE 판정 | (가) 모든 레그 <15% | (나) 합산 <15%, 개별 ≤25% | F8 전투 ≥250ms 창 0 |
|---|---|---|---|
| S5 | 수치 조건 충족 | 수치 조건 충족 | 수치 조건 충족 |
| S6 | 수치 조건 충족 | 수치 조건 충족 | 수치 조건 충족 |
| S7 | 미충족: 2레그 20.34% | 수치 조건 충족 | 수치 조건 충족 |

S7 첫 두 레그에서 D: 여유 공간이 약 1.621GB/0.405GB 감소했으나 각 case 폴더는
약 7.65MB/7.74MB였다. 관측된 Godot 침입은 없으며 D: 최소는 약 96.8GB다.
별도 디스크 사용 가능성을 기록하되 원인 프로세스를 특정하거나 레그를 임의로 제외하지 않는다.
기존 MemoryTelemetry를 재분석한 `before_memory_context.json`에서 전체 9레그의
가용 RAM 최저는 약 10.3~11.4GiB, 레그 내 commit limit 변화는 모두 0이었다.
이는 메모리/호스트 문맥이며 더블링의 원인 판정이나 새 배제 기준이 아니다.
정본 2초 창의 각 label max는 같은 프레임 값이 아니므로 합산하거나 인과로 해석하지 않는다.
S5 12개·S7 13개 더블링 창 후보는 `before_s5_01_doubled_window_candidates.json`,
`before_s7_01_window_candidates.json`에 보존했다.

`before_component_windows/component_label_windows.csv`는 원본 로그 SHA와 정본
시작/종료 경계를 다시 확인한 **≥250ms 컴포넌트 전량 83행 / 고유 10창**이다.
모두 정본 시작 이전이며 정본 전투 안과 종료 이후에는 0창이다.
중첩 label-window 행을 서로 다른 정지나 프레임으로 세지 않는다.

| 레그·로그 행 | shell process max(ms) | 같은 창에서 관측한 세부 라벨 max(ms) |
|---|---:|---|
| S5-1 · 43 | 391.028 | match-deps finalize의 stage5 actor lookup 379.045 |
| S5-1 · 71 | 311.532 | stage-runtime weather 304.204 |
| S5-2 · 13 | 275.704 | intro 269.677; 더 세부의 ≥250ms 라벨 없음 |
| S5-2 · 60 | 370.873 | match-deps finalize의 stage5 actor lookup 358.610 |
| S5-3 · 59 | 323.248 | match-deps finalize의 stage5 actor lookup 311.072 |
| S6-3 · 33 | 291.384 | boot step 13 batch-detail 291.214 |
| S7-1 · 30 | 285.267 | battle-resources script wait 284.637 |
| S7-1 · 41 | 334.884 | boot step 13 batch-detail 334.722 |
| S7-1 · 77 | 492.369 | boot step 15 batch-detail 492.188 |
| S7-1 · 86 | 312.616 | stage-runtime weather 307.750 |

batch-detail 라벨 문자열은 단계 시작 시 문맥을 담으므로 해당 문자열의 마지막
모듈 하나가 전 비용을 소유한다고 단정하지 않는다. 이 표는 컴포넌트 창의 관측값이며
정식 링의 개별 프레임 주인 표나 진입 프리웜 수리 효과를 대신하지 않는다.

진입 반복 측정, 정식 링 ON 전량 표, 수리별 역픽스처·교차 2쌍,
AFTER 두 방식 판정은 아래 S57-4에 기록했다. fresh process는 매번 새 실행과 별도 user data를
뜻하며, 공유 import/OS/GPU 캐시를 삭제해 만들었다는 의미는 아니다.

### 4→5 BEFORE 진입 반복

`before_entry_s5_01`은 11:51:01.886 토큰 확보, 11:56:19.742 해제,
4레그 모두 wrapper/engine/set exit 0, companion 0이다. 첫 5초 samples의 호출별
physics/draw max를 기본 값으로 쓰며, 링의 프레임별 physics 합계도 함께 남긴다.
후자는 catch-up tick 여러 개가 합쳐질 수 있어 단일 physics 호출 값과 구분한다.

| 레그 | 전환 wall(s) | 첫 5초 physics 호출 max(ms) | draw 호출 max(ms) | 프레임 physics 합계 max(ms) |
|---|---:|---:|---:|---:|
| 4→5 B1 | 9.225 | 7.004 | 10.189 | 11.843 |
| 4→5 B2 | 8.864 | 6.122 | 12.110 | 6.122 |
| 4→5 B3 | 8.942 | 8.106 | 11.833 | 14.240 |
| 4→5 B4 | 9.287 | 6.550 | 10.378 | 6.550 |

`before_entry_s5_01_leg{1..4}.json/.csv`에 연속 링을 재검산했다. 전환 포함 더블링
프레임은 각각 22/14/17/24행이며, 벽시계 ≥250ms 프레임은 모두 0이다.
기존 링에는 전환 로딩 라벨이 없어서 21/13/16/23행은 `unmeasured`다. 원본
`transition_samples`에는 예를 들어 B1의 `stage5_hongryun_pillar_scene_drawer`
프리웜 단일 호출 max 71.076ms가 보이지만, 이 창별 max로 개별 프레임의 주인을
소급해서 채우지 않는다. 정식 진입 링은 실제 production 프리웜 계획의 라벨을 담는다.

### 5→6 BEFORE 진입 반복

`before_entry_s6_01`은 12:10:12.006 토큰 확보, 12:15:50.123 해제,
4레그 모두 wrapper/engine/set exit 0, companion 0이다. Vulkan Mobile 760×750
캡처에서 테트리서·공·마리보 유지와 실제 진입 후 전투 화면을 확인했다.
다음 재확보 가능 시각은 12:25:50.123이다.

| 레그 | 전환 wall(s) | 첫 5초 physics 호출 max(ms) | draw 호출 max(ms) | 프레임 physics 합계 max(ms) |
|---|---:|---:|---:|---:|
| 5→6 B1 | 8.520 | 6.930 | 9.526 | 12.891 |
| 5→6 B2 | 8.330 | 7.050 | 8.827 | 11.012 |
| 5→6 B3 | 8.417 | 5.490 | 8.675 | 5.490 |
| 5→6 B4 | 8.336 | 8.070 | 10.353 | 13.013 |

`before_entry_s6_01_leg{1..4}.json/.csv`는 전환 포함 더블링 9/3/5/5행,
벽시계 ≥250ms 프레임 모두 0, 각 레그 첫 5초 서브 1·접촉 2를 기록했다.
모든 더블링 행은 기존 링의 전환 로딩 라벨 부재로 `unmeasured`다.
`before_entry_s5_01_summary.json`, `before_entry_s6_01_summary.json`은 각 manifest와
battle/링 분석의 SHA를 고정하고 호출별 max와 프레임별 physics 합계를 구분한다.

### 6→7 BEFORE 진입 반복

`before_entry_s7_01`은 12:27:16.164 토큰 확보, 12:33:17.933 해제,
4레그 모두 wrapper/engine/set exit 0, companion 0이다. Vulkan Mobile 760×750
캡처에서 아카무·공·마리보와 진입 후 전투 화면을 확인했다.

| 레그 | 전환 wall(s) | 첫 5초 physics 호출 max(ms) | draw 호출 max(ms) | 프레임 physics 합계 max(ms) |
|---|---:|---:|---:|---:|
| 6→7 B1 | 21.143 | 7.245 | 8.850 | 9.234 |
| 6→7 B2 | 20.900 | 6.571 | 8.685 | 6.571 |
| 6→7 B3 | 20.873 | 6.742 | 9.423 | 6.742 |
| 6→7 B4 | 20.868 | 5.542 | 8.881 | 5.542 |

`before_entry_s7_01_leg{1..4}.json/.csv`는 전환 포함 더블링 8/5/6/6행,
벽시계 ≥250ms 프레임 모두 0, 첫 5초 서브 각 1회·접촉 1/1/2/2회를 기록했다.
기존 링의 로딩 라벨 부재로 7/5/6/5행은 `unmeasured`다.
`before_entry_s7_01_summary.json`에 원본과 분석 SHA를 고정했다.
기준 소스에는 영상 이벤트 18이 없으므로 영상 구간은 **미계측**으로 유지한다.
전환 wall에 영상이 포함된다는 production 경로만으로 개별 프레임에 별표를 소급하지 않는다.

`continue_before_sequence.ps1`는 `before_canonical_and_entry_collection_complete`,
exit 0 및 caller priority 복원으로 종료했다. BEFORE 정본 9개와 진입 12개 레그에
관측된 Godot 침입은 없었다. 다음 토큰 재확보는 12:43:17.933 이후다.
이후 정식 링 실행기는 같은 층의 steady 2레그와 entry 2레그를 한 세트로 묶고,
세트 종료 후 10분 해제한다. 새 실행 전후 untracked 소스 집합도 pinned metadata와 대조한다.

### BEFORE 완료 뒤 적용한 진단 계측 (성능 수리와 구분)

10:47 이후 격리 편집 트리에 다음 계측을 준비했고 BEFORE 전체 완료 뒤에만
공유 게이트에 적용했다. BEFORE 원본은 별도로 보관했다. 성능 수리로 집계하지 않는다.

- production 보스 시전 이벤트 14종: S5 501~503, S6 601~605, S7 701~706.
- 영상 이벤트 18: player 시작 직전 param 1, fade와 stop 완료 뒤 0, 시작 실패 -1.
  영상 별표는 실제 시작/완료 이벤트가 transition~playable 안에 짝을 이룰 때만 허용한다.
  메타데이터만 있거나 시작 실패·완료 누락이면 영상 증거는 RED다.
- VFX 이벤트 15: S5 burst 5501, S6 debris batch/EMP 5601/5602, S7 clone batch 5701.
  기존 impact/ball payload 이벤트도 유지한다. 개별 장식 입자 전부를 의미하지 않는다.
- S6/S7 actor의 playfield/player/boss/firearm 비용을 기존 S5와 같은 호출 경계에서 계측한다.
  렌더링 호출 순서와 입력은 유지한다.
- 링의 기존 160개 라벨 상한을 유지하며 capture 전에 S2~4 전용 상세를 현재 층 라벨로
  교체한다. `stage1.pillar_ui`는 상위 층도 쓰는 공용 HUD이므로 유지한다.
  하위 context 라벨과 중복되는 `context.build_all`만 제외하며, 예상 수는 S5 160, S6 132, S7 139다.
- 진입 링은 이미 생성된 production 프리웜 owner의 실제 step 이름을 capture 전에 읽는다.
  steady 전용 player/ball physics leaf 상세 일부를 교체하며, 프레임/tick 총시간과
  공용 HUD·현재 층 actor/pillar는 유지한다. 예상 수는 S5 156, S6 150, S7 158이다.
  프리웜 owner가 없으면 계측 실패로 멈추며 새 owner를 몰래 생성하지 않는다.
- 기존 S7 영상 QA wrapper에 누락된 `-AllowDuringPlay` 선언, 레인 launch 검사,
  BelowNormal 상속/복원, timestamp/PID 고유 로그와 명시적 Vulkan Mobile 옵션을
  보완했다. 영상 픽셀 QA는 측정 링과 다른 실행으로 분리하며 아래 실제 실행을 통과했다.
- `stutter_s57_trace_contract_probe.gd`는 실제 production 활성화, 중복/거절 이벤트,
  detached trace, 영상 player mock의 시작/종료 순서를 확인한다. 실제 영상 디코딩은
  별도 Vulkan 실행으로 확인한다. 실제 Godot 계약 검사와 제거/복원 반증은 아래와 같다.
- 영상 이벤트 실패와 stage/loading 집계 라벨 오귀속 반증을 포함한 Python 오프라인
  22개 검사는 PASS다(`offline_analysis_tests_v4.log`).
- 기존 로컬 gdtoolkit 4.5.0 파서로 변경 GDScript 18개 syntax-only PASS
  (`pending_instrumentation_syntax_1106.json`, 각 파일 SHA 포함).
  Godot 타입 검사·warning scan·실행 스모크·Vulkan 검증의 대체물이 아니다.
  공용 Stage1 HUD 라벨 보존 수정 뒤 `pending_instrumentation_syntax_1121.json`에서
  변경된 두 도구를 재파싱했고 나머지 16개 SHA도 일치했다. 최종 Godot 검증은 별도다.
  진입 라벨 추가 후 `pending_instrumentation_syntax_1202.json`도 18개 syntax-only PASS다.

`continue_before_sequence.ps1`는 S6 파일럿의 정상 종료와 랠리 증명을
확인한 뒤 S6 정본 → S7 파일럿/정본 → S5/S6/S7 진입 각 4레그를 직렬 실행했다.
각 세트의 토큰·10분 해제·침입·소스 확인은 동일 실행기가 담당한다.
실패 시 해당 증거를 보존하고 자동 후속 세트는 중단한다.
진입 측정은 기존 `--mode=transition`을 그대로 사용한다. 전환 전 실제 maribo를
grant/activate하고, target playable 뒤 첫 5초는 추가 서브 입력 없이 관찰한다.
이 조건은 기본 로드아웃 steady 정본 및 S57-5 실판 근사와 구분해 보고한다.
BEFORE 각 4레그는 동일 소스의 반복 측정이다. 수리 전후 B1/A1/B2/A2 인과 교차
2쌍으로 세지 않으며, 해당 수리가 생기면 별도로 교차 측정한다.
대기 중 F 수정5 준비 세션은 10:58:56에 임포트 오류로 종료했고, 이후 Loading I
export 세션이 다른 토큰을 확보했다. 두 세션의 명령줄은 S6 admission 로그에 남겼다.
이들은 S6 측정 시작 전의 점유이며, S5 측정 실패나 S6 침입 레그로 집계하지 않는다.

### 계측 소스 적용·기능 검증 증거

12:54:19.612에 `instrumentation_validate_01` 자기 토큰을 확보했다. 앞선
Loading I export 점유는 admission 명령줄로 보존했으며 측정 침입으로 세지 않았다.
`before_archive_v1`에 파일럿 3·정본 9·진입 12 case를 9개 ZIP으로 보관했고,
압축 내 모든 원본 파일을 다시 읽어 SHA를 검증했다. 원본 변경은 0이다.

`instrumentation_overlay_v2`의 26개 경로는 전체 기존 소스와 metadata 78개를
재검사한 뒤 적용했다. 최초 preparation manifest의 `applied=false`는 준비 시점
기록이며 실제 적용 검사는 같은 폴더의 `guard_verify_*.json`으로 구분한다.
이후 trace fixture 보완과 기존 영상 테스트 보완은 v3 이후 manifest로 갱신한다.
기존 metadata 파일은 삭제하거나 재생성하지 않았다.

- `instrumentation_green_01_trace`: exit 1. 테스트가 gauge 0에서 guard를
  기대해 602 이벤트가 없었다. production 활성화 조건은 그대로 두고 fixture에
  gauge 0 거절/50 성공을 명시했다. `instrumentation_green_02_trace`: exit 0.
- 실제 S5 fire-machine 503 emit을 게이트에서 제거한
  `instrumentation_reverse_01_trace`: exit 1, 해당 활성화 누락을 검출했다.
  `finally`에서 원래 emit을 복원한 `instrumentation_restored_01_trace`: exit 0.
  세 stage의 steady/entry 라벨 수 160/156, 132/150, 139/158을 실제 Godot에서 확인했다.
- `instrumentation_final_01_smokes`: PASS 5 / FAIL 3 / TOTAL 8, wrapper exit 1.
  S5 MVP/round-boundary, S6 state/visual-prewarm, S7 slice4는 통과했다.
  S7 slice2는 VenomMist/Plasma slow/gauge 즉시 반영 기대 6개, slice3는
  `bounce_auxiliary_boss_paddle` 부재 2개, video는 mock cache API와 옛 BGM
  workstep 9 가정이 실패했다. 개별 `ok`만으로 wrapper 실패를 숨기지 않았다.
- `instrumentation_baseline_counterproof_01`: production 계측 15개 파일을
  원본 바이트로 되돌린 임시 반증에서도 동일한 3개 스모크가 PASS 0 / FAIL 3,
  wrapper exit 1이었다. reverse/restore patch와 SHA를 보존하고 `finally`에서
  계측을 정확히 복원했다. slice2/3는 **기존 실패**로 분리하며 이번 작업에서 수리하지 않는다.
- 기존 video 테스트만 production 경로에 맞췄다. RegistryProbe는 생성 없는
  `get_cached_instance`를 제공하고, BGM prime step 9 다음의 실제 재생 step 10을
  검사한다. 영상의 gate/전환/BGM 동작은 바꾸지 않았다.
- `instrumentation_video_02_video`: wrapper exit 0, FFmpeg 전체 영상·음성 decode,
  video contract/live-frame/battle-initialize headless 3개와 Vulkan Mobile 760×750 통과.
  실제 캡처에서 영상·아카무·하단 안내와 검은 외부 영역을 확인했다. 자연 종료 9.912초,
  frame signatures 3, outside RGB 0, metrics `result=PASS`다. 논리 viewport는
  2020×1993이고 framebuffer는 760×750이므로 양쪽 크기를 그대로 기록한다.
  `instrumentation_video_02_archive`에 PNG/metrics를 별도 보관하고 SHA를 재검증했다.
- `instrumentation_final_02_warnings`: 변경 GDScript 19개, wrapper exit 0,
  `Godot warning scan passed with no GDScript warnings.`
- `instrumentation_final_02_load`: wrapper exit 0, graceful shutdown과
  `Godot headless load check passed.`. 모든 검증 셸은 자기 토큰과 BelowNormal을
  설정하고 priority/env를 복원했다. 이 결과는 기능 검증이며 성능 판정이 아니다.

이 기능 검증 시점에는 정식 링/수리 교차/AFTER가 미완료였다. 이후 계측 커밋을
고정하고 전체 소스를 다시 승인한 뒤 아래 정식 링 측정으로 진행했다.

계측 후보는 `21a79339c9e758dd4b1389ed27ce758cad50c6a7`로 커밋했다.
`instrumentation_overlay_v4/guard_pin_*.json`에서 27개 전체 차이 경로와
metadata 78개를 검증한 뒤 공유 게이트의 index/detached HEAD만 후보로 맞췄다.
`source_ring_instrumentation_01.json`은 tracked 13,374개 중 exact blob 11,114,
EOL-only 212, LFS 실물 2,048, tracked overlay/staged/감사 중 변경 0을 확인했다.
기존 metadata를 재대조한 `source_admitted_ring_instrumentation_01.json`을
정식 링 입력으로 쓴다. 본 트리 착지는 하지 않았다.

실제 세트 실행기의 `Assert-S57Sources` 함수를 추출해 임시 자기 `.gd` 1개를
추가한 반증은 `Gate untracked source set changed`로 거절했고, 그 파일만 삭제한
복원 검사는 통과했다(`source_set_guard_negative.json`, `_restored.json`).
이 반증에서 Godot는 실행하지 않았다. 13:22:06.772 Godot 0에서 자기 토큰을
삭제했으며 다음 확보 허용은 13:32:06.772다. `ring_sequence_driver.json`이
S5→S6→S7 순서로 steady 2×120초+entry 2개, 세트 사이 10분 해제를 담당한다.

### S5 정식 링 전량 표와 군집 (계측 커밋 21a79339c)

`ring_s5_01` 창은 13:32:41.865~13:41:22.282, steady 2×120초와 entry 2개다.
네 wrapper/engine 및 set exit 0, companion 0, 전후 소스 검사 정상이다.
`ring_s5_01_analysis/stage5_leg{1,2,entry1,entry2}.csv`는 더블링 전량이며,
같은 이름 JSON에 프레임/틱/이벤트 대조·라벨·원본 SHA와 이벤트 타임라인을 보존했다.

| 레그 | 프레임 수 | 더블링 전량 행 | 실제 서브/접촉 | 시전 관측 |
|---|---:|---:|---:|---|
| steady 1 | 8,643 | 0 | 22/47 | fireball 12, inferno 1 |
| steady 2 | 8,643 | 0 | 24/47 | fireball 11, inferno 1 |
| entry 1 | 986 | 15 | 첫 5초 1/1 | 첫 5초 시전 0 |
| entry 2 | 975 | 15 | 첫 5초 1/2 | 첫 5초 시전 0 |

두 steady에는 log_flush 59회씩이 있었지만 더블링 군집이 없었다. fire-machine
시전은 관측되지 않았다. 따라서 모든 S5 기술의 무정지나 BEFORE 편차의 원인까지
입증했다고 확대하지 않는다. 첫 steady의 실제 fireball/inferno 최초 시전 frame
904/5874는 delta 각 13.888ms였다(`ring_s5_steady1_firstcasts.json`, 앞뒤 2프레임 포함).
Vulkan 760×750 캡처에서 홍련·플레이어·공과 실제 전투 화면을 확인했다.

진입 30행의 관측 주인은 pillar 프리웜 step 15가 25행(12/13), reset-match
step 2가 각 1행, 첫 post-active-HUD가 각 1행, 첫 부분 경계 unmeasured 1행이다.
pillar 프리웜의 peak는 70.320/72.580ms이며 이미 진입 로딩 구간에서 실행된다.
2~3.8초에 반복되는 준비 작업 군집으로, 전투 첫 시전 cold 생성과 구분한다.
reset-match step 2는 39.568/36.000ms다. 각 frame의 2~5 physics ticks는
이전/같은 로딩 정지 뒤의 catch-up이며 별도의 최초 정지 원인으로 세지 않는다.

첫 post-active-HUD 프레임은 전환 기준 5.072441/4.920907초, delta
49.349/44.590ms, wall 49.612/44.844ms다. 최대 관측 라벨은 post-active-HUD
6.624/6.104ms이며, 첫 leg의 하위 gold HUD 합계는 6.163ms였다.
shell 밖 시간 40.286/35.596ms를 해당 6ms 라벨이나 GPU/셰이더에 단정 귀속하지 않는다.
`ring_s5_entry1_neighborhood.json`은 frame 15/246/337과 앞뒤 두 프레임의
**모든 관측 컴포넌트**를 보존한다. 이 잔여의 인과 수리는 아직 미검증이다.

| 진입 레그 | 첫 5초 physics 호출 max(ms) | draw 호출 max(ms) | physics 프레임 합계 max(ms) | 첫 5초 더블링 |
|---|---:|---:|---:|---:|
| entry 1 | 5.714 | 7.568 | 5.780 | 0 |
| entry 2 | 5.179 | 6.640 | 5.179 | 0 |

steady/entry 모두 wall ≥250ms 프레임은 0이다. 수리 전후 교차는 아직 아니다.
13:41:22.282에 자기 토큰을 삭제했으며 S6 재확보는 13:51:22.282 이후다.

### S6 정식 링 전량 표와 군집 (계측 커밋 21a79339c)

`ring_s6_01` 창은 13:56:46.968~14:04:45.258이다. 네 wrapper/engine 및
set exit 0, 외부 Godot companion 0, 소스 검사 정상이다. 이전 창의 10분 해제와
타 세션 종료를 모두 기다린 뒤 확보했다. 전량 CSV/JSON은
`ring_s6_01_analysis/stage6_leg{1,2,entry1,entry2}`에 보존했다.

| 레그 | 프레임 수 | 더블링 전량 행 | 실제 서브/접촉 | 시전 관측 |
|---|---:|---:|---:|---|
| steady 1 | 8,643 | 0 | 23/47 | tetromino 14, guard 18, wall 3, super 8 |
| steady 2 | 8,641 | 0 | 19/58 | tetromino 13, guard 18, wall 3, super 6 |
| entry 1 | 956 | 5 | 첫 5초 1/2 | 첫 5초 시전 0 |
| entry 2 | 955 | 4 | 첫 5초 1/2 | 첫 5초 시전 0 |

steady의 EMP ripple은 6/5회, debris batch는 37/28회, log_flush는 각각
59회다. shield 활성화는 관측되지 않았다. entry의 `companion_contact` 각 1회는
게임 안의 접촉 이벤트이며 외부 Godot 프로세스 침입을 뜻하지 않는다.
S5 entry 및 S6 steady/entry Vulkan 760×750 PNG를 열어 실제 보스·플레이어·공·HUD를
확인했다. S5 entry 캡처 시점에는 점수판이 표시되어 있었고 서브/접촉 증거는
별도의 이벤트 기록에 있다.

진입 9행은 모두 playable 이전이다. 첫 부분 경계 unmeasured 2행, reset-match
step 2가 2행, transition step 3이 1행, stage6 actor prewarm step 14가 2행,
stage6 pillar prewarm step 15가 2행이다. actor 프레임 wall은 45.513/45.800ms,
pillar 프레임 wall은 43.918/44.302ms다. 이들은 이미 로딩 중 실행되므로
전투 첫 시전에서 새로 발견한 누락 프리웜으로 분류하지 않는다. 초기 경계의
delta 50.634/30.031ms는 부분 wall 0.757/0.561ms와 다르며 관측 주인이 없다.

| 진입 레그 | 전환→playable(s) | 첫 5초 physics 호출 max(ms) | draw 호출 max(ms) | physics 프레임 합계 max(ms) | 첫 5초 더블링 |
|---|---:|---:|---:|---:|---:|
| entry 1 | 8.338811 | 5.024 | 8.213 | 5.024 | 0 |
| entry 2 | 8.317324 | 6.298 | 8.201 | 6.298 | 0 |

네 레그 모두 wall ≥250ms 프레임 0이다. 14:04:45.258에 자기 토큰을 삭제했고
다음 S7 창은 14:14:45.258 이후다. 14:06 이후의 타 세션 토큰/프로세스는
해제 시간 중 정상 점유이며 완료한 S6 레그의 침입으로 소급 처리하지 않는다.

### S7 정식 링과 12레그 전량 통합 (계측 커밋 21a79339c)

`ring_s7_01` 창은 14:22:47.419~14:31:27.814다. 전투 2×120초 및 진입 2개
wrapper/engine/set exit 0, 외부 Godot 0, 소스 검사 정상이다. S6 해제 이후
타 세션 점유 종료까지 기다렸다. `ring_sequence_driver.json`의 최종 상태는
`ring_collection_complete`, exit 0, priority 복원 true다.

| 레그 | 프레임 수 | 더블링 전량 행 | 실제 서브/접촉 | 시전 관측 |
|---|---:|---:|---:|---|
| steady 1 | 8,595 | 5 | 29/43 | clone 7, shuriken 7, cloud 3 |
| steady 2 | 8,611 | 7 | 33/27 | clone 5, shuriken 5, cloud 3 |
| entry 1 | 1,853 | 5 | 첫 5초 1/2 | 첫 5초 시전 0 |
| entry 2 | 1,859 | 4 | 첫 5초 1/1 | 첫 5초 시전 0 |

steady에는 clone entity batch 7/5회, log_flush 각 59회가 있다. awakening,
escape, superspeed는 관측되지 않았다. 12개 전투 더블링 행 중 11개는 같은 프레임에
log_flush가 있으며 최대 관측 라벨은 `diagnostic.logger.gap` 7.310~8.127ms다.
발생 시각은 leg 1의 24.100728/48.141440/80.229680/110.319173/112.326164초,
leg 2의 48.181685/54.205527/60.243016/64.255872/78.313662/108.406583초다.
이는 2초 출력 기회 중 일부에 연결되는 **주기성 관측**이다. 12행 모두 앞선 100ms
안에 보스 최초 시전이 없었다. 이벤트 결정적 보스 콜드 생성으로 판정하지 않는다.

`ring_s7_steady1_logger_neighborhood.json`에서 frame 1730/3457의 logger 전체는
13.599/14.363ms, gap.nodes는 4.617/4.957ms, gap.hot은 2.573/2.702ms다.
node reporter가 매 flush마다 스크립트별 메서드 목록을 다시 만드는 경로를 우선
조사한다. 이 값은 중첩 라벨이므로 서로 더하지 않는다. 나머지 leg 2 frame 6666은
92.941778초, delta 29.303ms, wall 15.093ms, physics.callback.effects 합계
1.435ms/호출 peak 0.726ms, 이벤트 0이다. 이것을 effects의 29ms 단일 정지나
순수 잡음으로 확정하지 않으며 잔여 미귀속으로 남긴다.

| 진입 레그 | 영상 실제 구간(s, 전환 기준) | 전환→playable(s) | 첫 5초 physics 호출 max(ms) | draw 호출 max(ms) | physics 프레임 합계 max(ms) | 첫 5초 더블링 |
|---|---|---:|---:|---:|---:|---:|
| entry 1 | 4.308254~14.836423* | 20.898041 | 6.905 | 9.794 | 13.689 | 0 |
| entry 2 | 4.290995~14.818613* | 20.882360 | 6.141 | 8.496 | 6.141 | 0 |

별표는 production event 18의 시작/종료와 **프레임 시간 구간이 겹치는 경우**다.
entry 1 frame 1063(14.874003초)의 wall 40.326ms가 영상 종료 경계와 겹쳐
유일한 `entry_video*` 행이다. video_update는 2.593ms인 반면 intro 합계는
38.554ms여서 전체를 디코드 비용으로 귀속하지 않는다. 주변 전량 컴포넌트는
`ring_s7_entry1_video_end_neighborhood.json`에 있다. 두 레그 모두 첫 영상
프레임 자체의 더블링은 관측되지 않았다. 나머지 진입 행은 초기 부분 경계 2개,
이미 로딩 중인 actor 프리웜 4개, pillar 프리웜 2개다.
S7 전투/진입 Vulkan 760×750 캡처에서 아카무·플레이어·공·HUD를 확인했다.
네 레그 모두 wall ≥250ms 프레임 0이며, 영상 실제 decode/render 검증은 앞의
`instrumentation_video_02_video`와 함께 보존한다.

전량 통합 결과는 `ring_full_v1/all_doubling_frames.csv` **60행(영상 별표 1행)**,
`ring_full_v1/summary.json` **12개 유효 case**다. 0행인 S5/S6 steady도 case와
원본 SHA를 남겼다. 모든 행에 레그 내 시각, 관측 주인 하나, tick 수와 각 tick,
실제 게임 이벤트 및 직전 100ms 이벤트가 있다. 샘플링해서 일부 행을 뺀 표가 아니다.
원본 `ring_s{5,6,7}_01_analysis`의 전체 JSON/CSV와 manifest SHA를 대조했고
분석/통합 exit 0이다. 링 ON 값은 정본 AFTER 수용 수치가 아니다.
같은 60행을 후보의 [전량 프레임 표](stutter_audit_0902_s5_s7_ring_frames_20260908.csv)에
보존했다. CSV 필드 전체를 원본과 대조해 데이터 일치를 확인했다.

14:31:27.814에 자기 토큰을 삭제했으며 다음 확보는 14:41:27.814 이후다.
추가 계측은 원래 21a79339c 링과 다른 소스/프로필로 기록한다. 상위 전투 군집이
S7 logger로 확인되어 이를 S5 금화 HUD 잔여보다 먼저 조사했다. 이 시점에는 수리
교차와 AFTER가 미완료였으며, 보스 콜드 생성·GPU 컴파일 원인은 미확정이다.

### 추가 계측 기능 검증

`followup_validate_01` 창은 14:42:03.005에 확보했다. 원래 링 12레그는
`ring_archive_v1`의 3개 ZIP으로 별도 보존하고 모든 멤버 SHA를 재검증했다.
raw 1,124,441,948 bytes, ZIP 195,654,979 bytes, source mutations 0이다.
선언한 6개 파일 외 전체 소스와 기존 metadata 78개를 재대조한 뒤
추가 계측을 적용했다. `entry_followup_detail_v2`는 금화 HUD 준비/제출과
영상→랜딩 경계의 기존 라벨을 보강하며 entry 라벨 수는 158/152/160,
steady는 160/132/139다. 금화 세부 계측은 DETAIL ON에만 전달한다.

`followup_green_01`: trace contract와 기존 gold HUD/경량 골드 프리웜/
pillar scene prewarm 4개 PASS, wrapper exit 0. 선언 조회 조사 fixture는
네이티브 노드, 콜백 없는 스크립트, process/physics 콜백, 상속, 비활성 상태에서
기존 메서드 목록과 `Node.has_method`의 판정이 같음을 확인했다.
이는 아직 node reporter 수리나 성능 효과의 증거가 아니다.

실제 gold HUD logger 전달 한 줄을 제거한 `followup_reverse_01_trace`는
`production gold HUD lost detail logger`로 wrapper exit 1 RED였다.
`finally`에서 정확히 복원한 `followup_final_01_trace`는 wrapper exit 0,
변경 21 GDScript warning scan은 경고 0/exit 0, headless load는 정상 종료와
`Godot headless load check passed.`/exit 0이다. 각 셸의 토큰·BelowNormal·복원을
검증했다. 이 추가 계측 검증은 아래 수리 교차 및 정본 AFTER보다 먼저 수행했다.

### S7 주기 logger 수리 후보와 기능 반증

추가 계측은 `e3fadf0f1854036bccfeb155b37c6538acec7189`로 독립 커밋했고
`source_admitted_followup_01.json`으로 게이트 전체 소스를 다시 고정했다.
그 다음 `battle_perf_process_node_reporter._script_defines_callback`만 수리했다.
매 로그 출력에서 두 콜백의 선언을 직접 조회하여 전체 메서드 사전 목록 생성을
제거한다. 캐시는 기존처럼 한 번의 동기 순회 안에서만 재사용하므로 다음 출력은
현재 노드 활성 상태와 교체된 스크립트를 다시 본다. 전체 트리 순회, 카운트,
라벨 제한, stale loading host 처리, 출력 형식과 출력 주기는 유지했다.

`STUTTER_S57_CALLBACK_QUERY_REVERSE=1`은 정확히 이 수리 전의 스크립트당
한 번 목록 생성 경로만 복원한다. 기존 F 수정4 역옵션과 구분하여 display 재사용이나
다른 수리를 함께 뒤집지 않는다. 실행기는 S7 4×120초의 B1/A1/B2/A2에서만
교차 옵션을 허용하고 각 레그의 환경과 engine 결과에 역옵션을 기록한다.
정본은 이 옵션을 0으로 고정하며, 분석기도 역옵션 1을 정본에서 거절한다.

`callback_green_01`은 logger/trace/EMP 소비자 스모크 PASS 3, wrapper exit 0.
기존 출력과 바이트 단위 동등성, 현재 활성 상태 및 스크립트 교체를 확인했다.
`callback_reverse_01`은 실제 역옵션 1에서
`periodic callback queries must not materialize script method lists`로
logger 계약 RED, PASS 2 / FAIL 1 / wrapper exit 1이었다.
역옵션을 0으로 복원한 `callback_restored_01`은 PASS 3 / wrapper exit 0이다.
`callback_final_01` warning scan은 변경 GDScript 23개 경고 0/exit 0,
headless load도 정상 종료/exit 0이다. 정본 역옵션 혼입 거절을 포함한 오프라인
분석 반증 23개와 교차 실행기 PowerShell 문법 검사가 통과했다.

교차 수집 전 비교 기준은 각 쌍의 **모든 로그 출력**에 대한 gap.nodes 및 logger
전체 median/p95/max, 로그 이벤트 수, 더블링 전량 행과 ≥250ms 프레임이다.
큰 프레임만 골라 비용을 비교하지 않는다. 이 수리는 LOG ON 진단 비용의 후보이며
보스 연출/FPS/물리/시전 패턴이나 일반 실플레이의 개선으로 확대하지 않는다.
진입 준비로 옮길 보스 콜드 생성/시트/GPU 원인은 현재까지 미확정이다.

### 첫 교차 세트의 프로필 메타데이터 오류

logger 수리는 `81bc91e90c2ed26fd49724a8507238e6e1a56a87`로 커밋했다.
`callback_cross_s7_01`의 B1/A1/B2/A2 및 진입 2개는 모두 wrapper/engine/set
exit 0, 침입 0, 소스 검사 정상이었으며 15:14:36.763에 Godot 0에서 자기 토큰을
삭제했다. 다음 확보는 15:24:36.763 이후다.

그러나 후속 분석의 엄격 프로필 검사가 첫 레그에서 실패했다. 추가 계측의
프로필 이름 대입이 transition 분기 밖에 있어 steady의 실제 구성 뒤에도
`entry_followup_detail_v2`라는 이름으로 덮어썼다. 실제 구성 호출은 steady에
`S57TraceProfile.build`, transition에 `build_entry`였고, 이 오류는 원래
21a79339c의 정식 링 12레그에는 없다. B/A engine 역옵션 1/0/1/0 및 기존
F 수정4 역옵션 0은 확인했지만, **이번 교차를 수리 확정 근거로 사용하지 않는다.**

`callback_cross_s7_01_analysis`의 실패 상태와 6개 원자료를 보존한다.
대입을 transition 분기 안으로 옮기는 기록 수정만 적용하고, 경고/로드 검증과
소스 고정 뒤 새 태그로 B1/A1/B2/A2를 재수집했다. 재측정의 profile 이름과
프레임 라벨을 모두 확인한 결과는 아래 별도 교차 표에 있다.

메타데이터 수정 창 `trace_metadata_01`은 15:25:08.955에 확보했다.
두 경로 외 전체 소스/metadata 78개를 재검증했고 `metadata_final_01`의
trace contract, 23 GDScript 경고 0, headless load 정상 종료가 모두 wrapper
exit 0이다. 실제 새 steady 결과의 이름과 라벨도 재수집 분석에서 확인했다.
첫 세트의 이름이 올바른 진입 2개만 별도 엄격 검사한
`callback_cross_s7_01_entry_subset`은 160개 실제 라벨과 영상 이벤트 쌍을
대조해 exit 0이었다. 각 더블링 4행은 초기 부분 경계 1+actor 프리웜 2+
pillar 프리웜 1이며 영상 더블링은 0/0이다. 첫 5초 physics 호출 max는
6.274/5.651ms, draw는 7.547/8.341ms다. 이 진입 자료를 첫 교차 4레그의
수리 성능 확정으로 바꾸지 않는다.

### S7 콜백 조회 교차 재측정: 국소 비용 감소, 전체 프레임 개선 미확정

메타데이터 수정 커밋 `3a3701446405bd62d38acfccec877ecf3f0690f0`과
`source_admitted_metadata_01.json`을 고정한 `callback_cross_s7_02`는
B1/A1/B2/A2 각각 fresh 120초다. 실제 engine profile은 모두
`stage_detail_v1`, 새 query 역옵션은 1/0/1/0, 기존 F 수정4 logger 역옵션은
모두 0이다. 각 wrapper/engine/set exit 0, companion 0, 전후 소스 검사 정상이다.
15:47:28.634에 자기 토큰을 삭제했으며 다음 확보는 15:57:28.634 이후다.

`callback_cross_s7_02_analysis`는 실제 프레임·tick·이벤트와 139개 라벨을
엄격 대조해 4개 case 모두 exit 0이다. `callback_cross_s7_02_flushes`는
각 59회, 총 **236회 모든 flush**를 CSV로 보존했다. 아래 median/p95/max는
ms 단위이며 p95는 nearest-rank다. 누락된 nodes 호출은 없었다.

| 레그 | query 역옵션 | nodes median/p95/max | logger 전체 median/p95/max | 전체/flush 더블링 프레임 | wall ≥250ms |
|---|---:|---|---|---:|---:|
| B1 | 1 | 2.343 / 4.066 / 4.958 | 7.185 / 10.225 / 13.808 | 14 / 3 | 0 |
| A1 | 0 | 0.801 / 1.532 / 1.625 | 6.339 / 11.376 / 16.733 | 86 / 8 | 0 |
| B2 | 1 | 2.620 / 4.815 / 5.084 | 8.001 / 13.343 / 14.511 | 82 / 9 | 0 |
| A2 | 0 | 0.798 / 1.404 / 1.487 | 5.515 / 9.294 / 11.214 | 7 / 3 | 0 |

두 쌍에서 nodes의 median/p95/max가 모두 감소했다. median 감소는
1.542/1.822ms이며 실제 메서드 목록 생성 제거의 국소 비용 효과와 일치한다.
그러나 첫 쌍은 logger 전체 p95/max가 1.151/2.925ms 증가했고 전체 더블링도
14→86으로 늘었다. 두 번째 쌍의 전체 더블링은 82→7이다. **전체 프레임
개선의 일관된 인과 증거로 승격하지 않는다.** 느린 A1/B2도 유효 레그로 유지한다.
전량 더블링 189행에는 HUD·physics 관측 라벨도 분산되어 있으며, 가장 큰
관측 라벨을 배타적 원인이나 OS/GPU 정지 원인으로 해석하지 않는다.
예를 들어 A1 frame 3631은 wall 67.602ms, physics 4tick 합계 28.433ms,
draw 17.490ms, shell 밖 20.671ms다. 최대 단일 관측 라벨 gap 7.726ms로
67.602ms 전체를 설명할 수 없다. frame 6590 역시 physics 4tick 합계
28.998ms 중 ball.controller 합계 4.395ms/호출 peak 1.383ms다.
physics catch-up 합계와 단일 호출 비용을 구분한다.

기능 반증은 앞의 실제 역옵션 RED와 복원 GREEN이다. 수리 범위는 LOG ON
진단의 callback declaration 조회이며 보스 첫 사용을 프리웜으로 옮긴 수리가 아니다.
S5 HUD 잔여·영상 종료 경계는 추가 관측으로 귀속을 확인하고, 입증되지 않은
콜드 생성/셰이더 원인에 대한 선제 프리웜 변경은 보수적으로 유예한다.
A2의 실제 Vulkan 캡처도 확인했다. 링 성능 수치는 정본 AFTER 판정과 분리한다.

`callback_cross_s7_02_context.json`의 메모리 표본에서 가용 RAM 최저는
B1/A1/B2/A2 각각 6,222/4,518/3,315/5,009MiB다. commit limit 변화는 모두
0이며 B2의 pages_output/sec 최대는 175,193이었다. 다른 프로세스 식별이나
개별 프레임과의 인과는 이 표본으로 확인하지 못했다. 느린 레그를 환경 실패로
재분류하지 않으며 D: 전후/최저 표본·engine 메타데이터·원본 SHA를 함께 보존한다.

교차 표와 원래 링 전량 CSV는 문서 커밋 `682bf24ea8ef644a62b4c9392011cd41b0418ccb`에
보존했다. 이 문서 전용 커밋을 측정 게이트에 적용하지 않아 이후 측정 소스는
`3a3701446`과 동일한 receipt를 유지한다.

`callback_archive_v1`은 첫 교차 6개 case와 재측정 4개 case를 ZIP 두 개로
보존하고 모든 멤버 SHA를 재검증했다. wrapper 완료와 분석 적격성은 다르므로
첫 세트의 잘못 명명된 steady 4개를 유효 수리 교차로 복권하지 않는다.
이 보존은 측정 창 밖의 읽기 전용 작업이다. BelowNormal로 실행하며 4MiB 읽기마다
Windows 프로세스 목록에서 Godot/배포 게임 이름이 없는지 검사했다. 나타나면
중단하도록 구성했고 실제 archive exit 0, caller priority 복원 true였다.
원본·공유 flag 변경은 0이다.

S5 추가 진입 대기 중에는 자기 창 종료 뒤 생성된 타세션 플래그를 보존했다.
16:12:14의 잠깐 해제 후 30초 정숙 전에 다시 생성됐고, 16:17:45 확인에서
16:12:47 생성된 빈 파일이었다. 빈 내용만으로 소유권이나 삭제 권한을 추정하지
않는다. `lane_wait_context_1617.json`과 자동 대기 JSONL에 기록했다.
일반 wrapper의 4시간 stale 예외도 이 시각에는 해당하지 않는다.
16:45:48 재확인에서는 flag가 16:22:44에 기록된 32바이트 파일로 바뀌어 있었다.
빈 플래그가 계속 유지된 것으로 소급 가정하지 않는다. 게이트 HEAD는 여전히
`3a3701446`이며, 소스 전체 재검사는 자기 창 확보 뒤 수행한다.
16:53:21/16:53:53에는 flag 없음, 타세션 Godot console 25408/GUI 34492가
관측됐다. `D:\tmp\release_j1_62b38fdd6\static_fixture`의
`res://tests/release_parser_compatibility_smoke.gd` headless 실행이었으며,
실제 양쪽 전체 명령줄과 부모 PID는 `gold_detail_s5_01_admission_wait.jsonl`에
보존했다. 16:54:24에는 Godot 0/flag 있음으로 바뀌었다. 자기 레그 시작 전의
정상 대기 사유이므로 완료한 교차에 대한 침입이나 무효 사유로 소급하지 않는다.

### S5 금화 HUD 추가 진입: 세부 비용과 미귀속 시간

`gold_detail_s5_01`은 16:59:24.599 단독 토큰 확보 뒤 실행했다. 두 레그
wrapper/engine/set exit 0, companion 0, 전후 소스 검사 정상이다. 실제
프로필은 `entry_followup_detail_v2` 158개 라벨, query 역옵션 0이다.
`gold_detail_s5_01_analysis`의 프레임·tick·이벤트 전량 대조도 exit 0이다.
17:10:10.000에 Godot 0에서 자기 토큰을 삭제했으며 다음 확보는 17:20:10 이후다.

| 레그 | 전환→playable(s) | 전환 전체 더블링 / 첫 플레이 5초 | 첫 5초 physics 호출 max(ms) | draw 호출 max(ms) | physics 프레임 합계 max(ms) | 첫 5초 서브/접촉 |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 10.793033 | 35 / 0 | 6.399 | 11.445 | 6.399 | 1 / 2 |
| 2 | 9.771214 | 32 / 3 | 9.831 | 13.151 | 17.896 | 1 / 1 |

두 레그의 wall ≥250ms 프레임은 0이다. 레그 1은 모든 더블링이 플레이 시작
전이며, 레그 2의 나머지 29행도 플레이 시작 전이다. 이미 로딩 단계에 있는
pillar 프리웜이 19/18행이고, 이 단계의 최대 wall은 175.255/121.457ms다.
이 관측을 보스 첫 시전 콜드 생성으로 바꾸지 않는다.

| 레그/프레임 | 전환 기준(s) | wall(ms) | 금화 prepare 합계 / 호출 peak(ms) | submit 합계 / 호출 peak(ms) | shell 밖(ms) |
|---|---:|---:|---|---|---:|
| 1 / 379 | 6.809732 | 68.178 | 2.970 / 2.909 | 2.958 / 2.953 | 57.477 |
| 2 / 351 | 5.783213 | 51.696 | 2.838 / 2.753 | 2.718 / 2.711 | 39.939 |

첫 금화 프레임에는 두 호출이 있으며, 다음 프레임 prepare/submit은 각각
0.064/0.007ms와 0.120/0.011ms다. 첫 호출의 국소 비용은 관측됐지만 금화
세부 합계 약 5.928/5.556ms로 전체 지연을 설명할 수 없다. 큰 미귀속 시간을
폰트 GPU 업로드·셰이더·OS 지연으로 단정하지 않는다. 두 HUD 프레임 모두
playable 약 4초 전 진입 구간이며, 프리웜 이관의 효과를 주장할 교차 증거는 없다.
`gold_detail_s5_01_leg{1,2}_neighborhood.json`에 주변 모든 컴포넌트를 남겼다.

레그 2의 플레이 중 3행(frame 970~972)은 두 physics tick과 draw가 함께
늘어난 구간이다. 최대 관측 라벨 `physics.callback.lingpet.update`의 프레임
합계는 2.740/2.836/2.096ms, 단일 호출 peak는 1.638/1.447/1.147ms여서
전체 24.556~30.483ms wall의 단일 원인으로 귀속하지 않는다. 이 세 행도
전량 표에서 제외하지 않았다. 실제 760×750 Vulkan `entry_5sec.png`에서
홍련·플레이어·공·HUD를 확인했다.

`gold_detail_s5_01_context.json`의 D: 전후/최저 bytes는 레그 1
20,143,013,888 / 16,996,892,672 / 16,943,022,080, 레그 2
11,016,208,384 / 9,896,853,504 / 9,808,248,832다. 자기 case 크기는
31,624,738 / 30,476,760 bytes여서 수 GB 감소의 전체 원인을 설명하지 못한다.
가용 RAM 최저는 6,627/6,179MiB, commit limit 변화는 모두 0이다.
17:16:07 D: 여유는 11,237,457,920 bytes로 다시 늘었다. 다른 세션의 저장
활동이나 개별 프레임 인과는 미확정이며, 유효 레그를 사후 환경 실패로 바꾸지 않는다.

보수적 결정: 현재 입증된 수리는 logger 콜백 조회의 국소 비용 제거로 유지한다.
첫 시전/시트/셰이더의 단일 소유 원인이 입증되지 않아 추가 프리웜 변경은
유예하고, 동일 소스 `3a3701446`으로 정본 AFTER S5~7 각 3레그를 진행한다.

금화 추가 진입 원본도 `gold_archive_v1`에 보관했다. 2026-09-08
17:48:14.194~17:48:21.737, 자기 AFTER S5 창 확보 후 첫 Godot 실행 전의
유휴 구간에서 650회 프로세스 확인을 거쳤다. raw 62,101,498 bytes,
ZIP 14,627,607 bytes, 모든 ZIP member SHA 검증 및 archive exit 0이다.
소스/레인 플래그 변경은 0이며 원본은 보존했다. archive SHA-256은
`f89b6cfca6189f094feda258cdeb6ef8fc95e065630e96f88a090639754d5e8d`다.

## S57-4 AFTER 정본 진행 기록

최초 `after_final_01`은 17:26:32 토큰 생성 직후의 재확인에서 Godot가 나타나
`Companion appeared during token acquisition`으로 거절됐다. 측정 레그 **0개**,
set/sequence exit 1이며 유효 성능값은 없다. 자기 임시 토큰과 일치하는 플래그만
삭제했고 17:36:32.480까지 10분 해제를 기록했다. caller priority 복원은 true다.

확보 직후 실패 분기는 프로세스 명령줄 배열을 저장하기 전에 예외를 던져,
그 순간의 명령줄은 복원하지 못했다. 이를 측정 중 침입 레그나 다른 관측의
프로세스로 채워 넣지 않는다. 직전 비어 있지 않은 17:24:58 대기 표본은
console 29384/GUI 46748의 `D:\claude_tmp\bosspong_v4_field_9f7bcf023\godot`
`res://tools/status_effect_field_visual_qa.gd` Vulkan 실행이었고, 양쪽 전체 명령줄은
`after_final_01_s5_admission_wait.jsonl`에 있다. 이 표본과 17:26:32 경합의
동일성은 미확정이다. **[Medium·후속 후보] 확보 실패 분기의 명령줄 영속 기록**은
측정 레그 중 wrapper의 기존 intrusion 기록과 별도 보완 대상이다.

원 시도와 실패 영수증은 그대로 보존하고 `after_final_02`로 자동 재시도했다.
런타임 수리·측정 옵션·소스 receipt는 동일하다. 확보 대기/실패에 성능 분모를 부여하지 않는다.

### 2026-09-09 재개: 중단된 AFTER 세트와 재수집

`after_final_02_s5`는 9/8 17:47:19.017에 창을 확보했다. 첫 두 레그는
각각 17:51:04.843/17:53:58.216에 wrapper exit 0으로 종료했고 companion은 0이다.
세 번째 레그는 17:54:20.364에 시작됐으나 로그는 부트 중인 17:54:30에서 끊겼다.
세 번째 case에는 `run.json`·`battle.json`·정본 종료 라인이 없고, manifest의
해당 `wrapper_exit`와 세트 `exit_code`는 null이다. sequence도 `running`,
`sets=[]`에 머물러 있어 정상 종료 영수증으로 취급할 수 없다.

9/9 01:41 재확인에서 이전 실행기와 해당 Godot 프로세스는 없었다.
tool session 68849도 복구되지 않았다. 종료 원인·정확한 종료 시각·마지막 창
해제 시각은 미확정이다. 에디터 침입이나 OS 중단으로 단정하지 않으며,
나중 시점 프로세스를 과거 침입 명령줄로 소급하지 않는다. 기존 raw/manifest/
sequence는 수정하지 않고 보존한다. 두 정상 종료 레그도 세트 후속 검사와
해제 증거가 없어 **정본 판정에서 세트 전체를 제외**한다. 기존 분석기에 실제
중단 manifest를 입력한 `after_final_02_rejected_20260909.{json,log}`는 exit 3,
세 레그 모두 `performance_eligible=false`다. 관측 창을 최종 분모에 합치지 않는다.
첫 두 레그의 관측값은 각각 0/59였지만, 좋은 값이라는 이유로 세트 종료
요건을 완화하지 않았다. 재개 시점 프로세스/나이틀리 상태와 원 영수증 SHA는
`after_interruption_recovery_20260909_0146.json`에 별도 기록했다.

01:41:32 현재 Godot는 메인 에디터 PID 40468, 부모 27172 하나였으며 명령줄은 다음과 같다.

```text
C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64.exe --path D:/main/bosspong/godot --editor
```

01:41의 32바이트 플래그는 01:40:20에 갱신됐고 이전 자기 토큰과 달라 보존했다.
01:44:56 재확인에서는 플래그가 없었으며 이 세션이 삭제한 것은 아니다.
이 에디터는 새 확보 전 대기 사유이며 과거 측정 침입의 증거가 아니다.
`after_final_03` 실행기는 01:42:39부터 같은 `source_admitted_metadata_01.json`과
런타임 HEAD `3a3701446`으로 S5부터 새 3레그 세트를 기다렸다. 새 세트도
전체 소스/토큰/companion/디스크 사전 검사를 통과해야 시작하도록 유지했고,
03:00에 걸릴 예약과 당일 나이틀리 완료 전에는 측정하지 않았다. 이전 단계의
runtime 검증은 변경이 없어 재사용했으며, 이후 완료 결과는 다음 절에 기록했다.

### AFTER 완료와 두 방식 판정 (2026-09-09)

`after_final_03`는 S5·S6·S7 각 3레그를 모두 완료했다. 세트 실행기의 실제
자식 exit는 sequence에 각각 0으로 남았고, 최종 sequence도
`after_collection_complete`/exit 0/priority 복원 true, 종료 04:12:04.291이다.
기존 tool session 51048의 stdout은 05:41 재개 시 다시 가져올 수 없었지만,
이번에는 세트 종료 manifest·창 해제 영수증·9개의 wrapper/engine 종료 라인이
모두 존재한다. 이전 중단 세트의 null 영수증을 보정한 것이 아니다.

측정 소스는 세트 모두 `3a3701446405bd62d38acfccec877ecf3f0690f0`이며,
`source_admitted_metadata_01.json`과 소스 파일 목록·해시·메모리 계측 옵션이
동일하다. 각 레그 전후의 HEAD/index/소스 검사를 통과한 세트 exit 0을 확인했다.
실제 9레그의 LOG+SAMPLES ON, DETAIL/RING OFF, query 및 기존 수리 역옵션 0,
120초·760×750·Vulkan Mobile·BelowNormal과 기본 smasher 반복 서브 fixture를
대조했다. 세트 또는 레그를 결과가 느리다는 이유로 다시 수집하지 않았다.

| 창 | 확보 KST | 해제 KST | 다음 확보 하한 KST | 해제 때 Godot / 자기 flag 삭제 |
|---|---|---|---|---|
| S5 | 03:00:49.886 | 03:12:11.162 | 03:22:11.162 | 0 / true |
| S6 | 03:23:24.559 | 03:32:54.592 | 03:42:54.592 | 0 / true |
| S7 | 03:58:41.539 | 04:12:02.132 | 04:22:02.132 | 0 / true |

모든 창은 30초 이상 정숙 후 자기 토큰으로 확보했고, 스테이지 사이 해제는
10분 이상이다. 03:00~당일 나이틀리 종료 사이에는 측정하지 않았다.
9/9 나이틀리는 03:00:13.794에 `RESULT=FAIL STAGE=storage-lifecycle EXIT=1`로
종료했으며, `LAST_RESULT`와 대응 로그의 terminal summary를 확인한 후 S5를
확보했다. 오류는 `verify_storage_cleanup.ps1: New reference did not protect cache`,
snapshot HEAD `a4b89184b1da330fed2234d6355257bb2653804a`다.
이 종료 영수증은 예약 해제 근거이며 전체 nightly PASS나 후보 회귀 판정이 아니다.
실제 9레그의 companion before/during은 모두 0으로, 무효화할 측정 중 침입은 없다.
확보 전 타세션 명령줄은 각 `after_final_03_s{5,6,7}_admission_wait.jsonl`에 보존했다.

`after_s5_s7_comparison.json/.log`는 분석기 exit 0,
`S57_COMPARISON_END decision=numeric_conditions_only`다.
아래 D: 전후는 세트 실행기의 wrapper 전후 값, 최저는 실행 중 표본이다.
따라서 wrapper 종료 뒤 로그 기록으로 실행 후 값이 표본 최저보다 작을 수 있다.

| AFTER 레그 | 더블링 / 유효 창 | 비율 | 전투 / 전체 로그 ≥250ms 창 | companion |
|---|---:|---:|---:|---:|
| S5-1 | 1 / 59 | 1.69492% | 0 / 2 | 0 |
| S5-2 | 1 / 59 | 1.69492% | 0 / 1 | 0 |
| S5-3 | 1 / 59 | 1.69492% | 0 / 2 | 0 |
| S6-1 | 0 / 59 | 0.00000% | 0 / 2 | 0 |
| S6-2 | 0 / 59 | 0.00000% | 0 / 1 | 0 |
| S6-3 | 0 / 59 | 0.00000% | 0 / 0 | 0 |
| S7-1 | 1 / 59 | 1.69492% | 0 / 4 | 0 |
| S7-2 | 1 / 59 | 1.69492% | 0 / 1 | 0 |
| S7-3 | 10 / 58 | 17.24138% | 0 / 7 | 0 |

| 층 | BEFORE 합산 | AFTER 합산 | AFTER (가) 각 레그 <15% | AFTER (나) 합산 <15%·각 ≤25% | AFTER F8 |
|---|---:|---:|---|---|---|
| S5 | 12/177 (6.77966%) | 3/177 (1.69492%) | 수치 조건 충족 | 수치 조건 충족 | 수치 조건 충족 |
| S6 | 0/177 (0.00000%) | 0/177 (0.00000%) | 수치 조건 충족 | 수치 조건 충족 | 수치 조건 충족 |
| S7 | 13/177 (7.34463%) | 12/176 (6.81818%) | 미충족 | 수치 조건 충족 | 수치 조건 충족 |

| AFTER 레그 | D: 실행 전 bytes | 실행 후 bytes | 실행 표본 최저 bytes | RAM 표본 최저 MiB |
|---|---:|---:|---:|---:|
| S5-1 | 36,752,982,016 | 36,694,786,048 | 36,694,917,120 | 10,228 |
| S5-2 | 36,695,703,552 | 36,673,421,312 | 36,673,552,384 | 9,658 |
| S5-3 | 36,673,421,312 | 36,641,439,744 | 36,522,819,584 | 9,421 |
| S6-1 | 36,631,871,488 | 36,609,851,392 | 36,609,982,464 | 9,944 |
| S6-2 | 36,609,851,392 | 36,587,831,296 | 36,587,307,008 | 9,797 |
| S6-3 | 36,587,831,296 | 36,566,073,344 | 36,566,204,416 | 10,004 |
| S7-1 | 36,269,457,408 | 36,323,065,856 | 36,246,781,952 | 10,010 |
| S7-2 | 36,310,220,800 | 36,247,830,528 | 36,162,502,656 | 10,219 |
| S7-3 | 36,246,126,592 | 36,230,922,240 | 36,147,429,376 | 8,046 |

S7 세 번째 레그의 17.24138% 때문에 (가)는 미충족이다. (나)는 실제 합산
12/176=6.81818%, 모든 개별 레그가 25% 이하라 수치 조건을 충족한다.
BEFORE에서도 S7은 (가) 미충족/(나) 충족이었다. 이 AFTER 관측만으로 전체
프레임 개선이나 최종 수용을 선언하지 않는다. F8은 세 층 모두 전투 중
관측 컴포넌트 ≥250ms 창 0이다.

S7-3 로그 554행의 `00.playfield_frame_total n=80` 창 하나는 기존 `n≥100`
규칙에 미달해 정본 더블링 분모에서 제외됐다. 해당 창의 process delta max는
**97.983ms**이고 playfield max는 14.667ms다. 이 지연을 없었던 것으로
취급하지 않으며, 부적격 표본을 177번째 유효 창으로 채우지 않는다.
F8 컴포넌트 검사는 이 창을 포함한 전투 구간 전체에서 수행했다.
다른 8레그의 제외 창은 0이다.

`after_s5_s7_context.json`은 9레그의 D:/메모리/engine 역옵션/companion/원본 SHA를
보존한다. 모든 레그에서 commit limit 변화와 관측 page output 최대는 0이었다.
S7-3의 RAM 최저 8,046MiB와 부트 지연만으로 OS나 다른 프로세스의 인과를
단정하지 않는다. 세 층 각각 마지막 레그의 원본 `final.png`를 열어 실제
760×750 Vulkan 보스·플레이어·공·HUD를 확인했다. `serve_pulses`는 입력 시도
횟수이며 실제 production 서브 횟수로 바꾸지 않는다.

### AFTER 부트·인트로 포함 ≥250ms 창과 한계

전체 로그에서는 S5 5개, S6 3개, S7 12개, 총 **20개 창**이 관측됐다.
모두 canonical begin 이전이고 전투 안/종료 뒤는 0이다. 겹치는 컴포넌트까지
166개 label-window hit를 [전량 컴포넌트 CSV](stutter_audit_0902_s5_s7_after_component_windows_20260909.csv)에
보존했다. `after_component_windows/summary.json`은 구간 경계와 원본 SHA를 고정하며,
검산 terminal은 `S57_COMPONENT_WINDOWS_OK cases=9 unique_windows=20 label_hits=166 canonical_combat_hits=0`이다.

BEFORE 전체 로그 10개 창에 비해 AFTER는 20개로 늘었다. 대표 큰 관측은
S6-1의 update-runtime 준비 문맥 651.656ms, S7-3의 draw-runtime 준비 문맥
`15_modules_draw_runtime.22_stage2_pillar_background` 1,326.646ms,
weather 단계 619.459ms, PSO prewarmer 호출 max 364.985ms다.
S7-3의 부트→playable은 55.451806초로 같은 AFTER S7-1/2의
41.339960/40.324590초보다 길었다. 이 값들을 F8 전투 0으로 덮지 않는다.

위 batch-detail 문자열은 비동기 준비를 관찰한 문맥일 수 있으며 배타적 실행
소유자나 원인이라는 증거는 아니다. 중첩된 shell/intro/batch maxima는 서로
더하지 않는다. 동일 시점 교차로 부트 인과를 분리하지 않았으므로 logger 수리의
부트 회귀 또는 GPU 컴파일 원인으로 확정하지 않는다. **부트 지연 증가와
S7 레그별 미충족은 남은 성능 위험**으로 관제탑에 전달한다.

### 원본 보관과 최종 인계 경계

`after_archive_v1`의 3개 ZIP에는 9개 case와 원 set manifest를 보관했다.
raw 합계 69,205,715 bytes, ZIP 합계 41,194,082 bytes이며 모든 member SHA를
다시 읽어 검증했다. 05:42:56.983~05:43:17.849, BelowNormal·2,296회 유휴
프로세스 확인, `S57_IDLE_ARCHIVE_END exit=0 sets=3`, caller priority 복원 true다.
원본·소스·레인 flag 변경은 0이다. BEFORE·정식 링·첫/재교차·금화 추가 진입의
앞서 검증된 보관물도 유지한다.

- **확정:** 정본 BEFORE/AFTER와 두 방식 판정, 정식 링 60행(영상 별표 1행),
  유효 추가 진단 264행, LOG ON 콜백 조회의 국소 비용 감소와 역반증/교차 2쌍.
- **유예:** 단일 원인이 입증되지 않은 보스 첫 사용·시트·셰이더·금화 폰트의
  추가 프리웜 이관. S7 레그별 조건과 부트 지연은 수용 판단에 남긴다.
- **미검증:** 전체 프레임 개선의 일관된 인과, 실제 아이템·수호령·퍽 동시
  로드아웃 성능. 후자는 아래 기존 fixture 한계와 필요한 항목으로 인계한다.
- **기능 검증:** runtime `3a3701446`의 trace PASS=1 FAIL=0, 변경 GDScript
  23개 warning scan 경고 0, graceful headless load exit 0을 재사용한다.
  terminal은 `All Godot smoke tests passed.`,
  `Godot warning scan passed with no GDScript warnings.`,
  `Godot headless load check passed.`다. 기존 S7 slice2/3 baseline 실패는
  앞 절과 동일하게 남으며 전체 suite GREEN으로 바꾸지 않는다.
- **후보와 착지:** 최종 판정 추가는 문서/CSV만 변경한다. 관련 데이터 대조와
  `git diff --check`를 수행하고 exact path만 격리 브랜치에 커밋한다.
  runtime 검증 뒤 .gd 변경이 없어 문서 변경만으로 Godot 검증을 반복하지 않는다.
  공유 gate의 측정 HEAD는 `3a3701446`으로 유지하고 본 트리 통합·푸시·트리
  삭제는 하지 않는다. 최종 수용과 착지는 관제탑이 담당한다.

### 추가 링 진단 전량 표 보존

원래 정식 링의 60행 표와 별도로,
[추가 진단 전량 CSV](stutter_audit_0902_s5_s7_followup_frames_20260909.csv)에
유효 추가 진단 8개 case의 264행을 보존했다. `followup_tables_v1/summary.json`은
원 manifest/분석 JSON/개별 CSV의 SHA와 case별 원본 영수증 SHA를 고정한다.
현재 `battle.json`·`run.json`·`godot.log`를 다시 대조했고, 표의 행 수·프레임 ID
유일성·실제 프로필·역옵션·wrapper/engine exit·companion도 일치했다.

| 추가 진단 | case 수 | 더블링 전량 행 | 측정 소스 |
|---|---:|---:|---|
| S7 콜백 조회 교차 B1/A1/B2/A2 | 4 | 189 | `3a3701446` |
| 첫 교차의 메타데이터가 유효한 S7 진입 부분 | 2 | 8 | `81bc91e90` |
| S5 금화 HUD 세부 진입 | 2 | 67 | `3a3701446` |

보충 표에는 `evidence_scope`·소스 SHA·실제 프로필·콜백 query 역옵션을 함께
적어 서로 다른 진단 목적을 구분한다. 잘못 명명된 첫 교차 steady 4개는 포함하지
않는다. S7 추가 진입 두 레그의 실제 영상 구간과 겹친 더블링은 0이므로
보충 표의 `entry_video*`는 0행이다. 원 정식 링 표의 별표 1행은 그대로 유지한다.
S7 진입 부분의 원 CSV에는 직전 100ms/첫 시전 열이 없어 그 칸은 공란이며,
이벤트가 없었다는 의미가 아니다. 이 표들을 정본 더블링 창의 분모에 합치지 않는다.

## S57-5 기존 실판 근사 픽스처 범위

고정 소스의 `stutter_f_battle_perf_probe.gd`에서 steady는 기본 반복 서브이며,
`--item`의 실제 획득/사용은 item 모드, `--pet`의 실제 활성화는 transition/clear 경로에 있다.
기존 Guardian 시각 QA는 수호령 프로필/능력치 표시를 검증하며, converted-level microbench는
고정 perk 사전의 leaf 호출 비용을 재는 도구다. 아이템·수호령·퍽을 함께 적용한
S5~7의 120초 실판 근사 전투 프리셋은 확인하지 못했다.

필요한 픽스처 항목은 다음과 같다.

- 장착·소유 상태를 구분한 패시브/액티브 아이템 목록과 강화/품질 값의 production grant.
- 활성 수호령·기술 로드아웃·레벨·강화·지속시간을 고정하고 전투/점수 리셋 뒤에도 확인하는 설정.
- 실제 perk 획득·레벨·유효 레벨·융합 상태를 함께 적용하는 설정과 측정 직전 상태 영수증.
- 120초 전투에서 서브·아이템·수호령 기술이 실제 실행됐다는 이벤트 기록과 사용 입력 일정.

이 항목 때문에 새 실판 성능값을 만들지 않으며, 기본 정본/링 진단 결과와 구분한다.
