# 배치 F 확장 S5~7 — 측정 준비 및 차단 보고

**요청 전체는 미완료다. BEFORE 0/9레그, 링 진단 0/6레그, 진입 0/12레그,
수리 교차 0쌍, AFTER 0/9레그다. 성능 수리와 수치 조건 충족을 선언하지 않는다.**
현재 변경은 읽기 전용 소스 감사기, S5~7 두 방식 집계기, 오프라인 반례 검증과
이 보고서다. 생산 `.gd` 파일은 변경하지 않았다.

사용자가 9/8 저녁까지 부재라는 지시에 따라 질문하지 않고 가능한 준비와
읽기 검증을 진행했다. 단독 레인 부재를 다른 Godot 프로세스 종료나
동시 성능 측정으로 우회하지 않았다. 측정 대기열을 실행한 백그라운드 작업은 없다.

## 기준과 작업 경계

- 지시문: [S5~7 핸드오프](stutter_audit_0902_s5_s7_gate_extension_codex_handoff.md).
- 시작 HEAD: `9a2e1c9bda8a229265b95f48c9c756089bed38e9`, 사용자 지정과 일치.
- 격리 브랜치: `codex/stutter-s57-9a2e1c9bd-20260907`.
- 편집 트리: `D:/codex_tmp/bosspong_stutter_s57_9a2e1c9bd`, sparse, worktree lock 설정.
- 공유 게이트: `D:/codex_tmp/bosspong_g_gate_4e6817c99`.
- 외부 증거: `D:/tmp/stutter_audit_0902/s57_9a2e1c9bd_20260907`.
- 경로·SHA256·검증 종료값: [준비 영수증](stutter_audit_0902_s5_s7_preparation_receipt_20260907.json).
- 본 트리 편집·스테이징·착지·푸시, 두 번째 풀 게이트 생성, 공유 오버레이 삭제,
  임포트, 사용자/타세션 Godot 종료를 수행하지 않았다. 토큰 창도 열지 않았다.

## 실제 차단 증거

2026-09-07 19:24 이후 프로세스 재확인에서 편집기 PID `42000`이 유지됐다.
타세션 스모크의 PID와 명령줄은 변했고, 일부 관측에는 나이틀리 경로의
Godot 자식과 별도 headless-load도 포함됐다. 이 프로세스들을 고장이나
정지 상태라고 단정하지 않았다. 명령줄 원문은 `environment_01.json`과
표준 래퍼가 남긴 `preflight_processes.json`에 보존했다.

19:35:20 KST 기록에서 D: 여유 공간은 **164,178,034,688 bytes**,
Godot는 5개, `LANE_BUSY.flag`는 없었다. 이는 실행 중 디스크 최솟값이 아닌
준비 시점의 한 표본이다. 플래그 부재만으로 단독 조건이 충족되는 것은 아니다.

03:00 예약 검사는 기존 `nightly_measurement_gate.ps1`의 생산 검사 함수를
호출했다. 당일 `LAST_RESULT.txt`와 실제 로그 끝의 요약이 일치하고
활성 나이틀리 호스트가 없어 `allowed=true`였다. 결과는 FAIL이지만
종료 영수증 존재 여부와 구분했다. **이 허용은 Godot 단독 조건을 대신하지 않는다.**

19:37:31 KST, 공유 게이트의 실제 `run_stutter_f_probe.ps1`을
`-Probe battle -RequireExclusive -PreflightOnly`로 실행했다. 새 게임은
시작하지 않았고, 래퍼 exit는 **3**이었다.

```text
STUTTER_F_WAIT companion_processes=3 pids=42000,28020,35588
STUTTER_F_BLOCKED exit=3 reason=exclusive_environment_required output=D:\codex_tmp\bosspong_g_gate_4e6817c99\godot\.godot\codex_captures\stutter_f_probe_battle_19860_20260907103731334
```

`exclusive_preflight_01.log/json`에 래퍼 출력과 종료값을 보존했다.
이는 측정 전 환경 차단이며 게임 수리의 RED나 성능 실패 레그가 아니다.
소스가 다른 게이트에서 실행한 사전검사이므로 후보 런타임 검증으로도 세지 않는다.

## 공유 게이트 소스 감사

19:37:41 KST `source_verified_02.json`은 Godot 경로의 두 커밋 합집합
**13,366개 경로**를 확인했다. 검사 전후 게이트 HEAD는
`dad7875e880ac5977cdcd09e0ed25236294a483b`, index 변경 0,
검사 중 크기/수정시각 변화 0이다.

| 비교 대상 | 정확한 blob | 줄바꿈만 차이 | 정확한 LFS 실체 | 내용 차이 | 추가 | 누락 |
|---|---:|---:|---:|---:|---:|---:|
| 현재 게이트 `dad7875e8` | 11,103 | 212 | 2,048 | 0 | 0 | 0 |
| 요청 BEFORE `9a2e1c9bd` | 11,072 | 209 | 2,048 | 33 | 1 | 3 |

현재 게이트에 없는 3경로는 요청 HEAD에 새로 생긴 경로다. 위 표 첫 행의
모수에는 그 부재 3경로를 포함하지 않는다. 내용 차이는 두 **커밋 사이의 차이**이며
타세션이 만든 미커밋 런타임 오버레이 33개라는 뜻이 아니다.

현재 HEAD에 대한 추적 Godot 소스 오버레이는 0이었다. 추적 소스에 연결된
생성 `.gd.uid` 41개와 별도 미추적 `.import` 37개를 목록으로 보존했다.
후자의 생성 주체는 확인하지 못했으므로 자동 삭제·정규화하지 않았다.
감사 JSON의 `untracked_foreign_paths`는 소유권 미확인 목록이라는 보수적
분류이며, 타세션의 수동 편집을 입증하는 용어가 아니다.

`LEGENDARY_ITEM_TEMPLATE.md`의 Git M은 별도 diff에서 줄바꿈 차이였고
그대로 보존했다. 감사기는 `godot/` 밖 전체 파일이나 `.godot` 캐시의
유효성까지 인증하지 않는다. 공유 게이트 HEAD/소스는 이번 작업에서 바꾸지 않았다.

따라서 **현재 게이트를 요청 HEAD의 BEFORE로 부르는 것은 불가**하다.
재개 시 독점권을 확보하고 최신 오버레이를 다시 대조한 뒤, 정확한 경로별 패치와
SHA 매니페스트로 기준을 고정해야 한다. 실제 오버레이가 있으면 지시문대로
대기·기록하며 별도 풀 게이트를 만들지 않는다.

## 준비 중 확인한 계측 공백

| 항목 | 생산/하네스 경로 | 현재 확인과 다음 조건 |
|---|---|---|
| 실제 랠리 | `stutter_f_battle_perf_probe._measure_steady()` | 반복 SPACE와 점수 초기화는 있지만 결과에 `serve_pulses`만 저장. 이것만으로 실제 랠리를 증명할 수 없다. 각 층에서 실제 공 활성·접촉 또는 유효 리플레이 표본을 먼저 확인한다. |
| S5 서브 대기 | `_measure_serve_guard()`, `_clear_diagnostic_snapshot()` | 기존 S5 검증은 서브 대기와 유효 리플레이를 구분한다. steady의 대기를 강제 해제하거나 무기록 clear로 통과시키지 않는다. |
| S5~7 스킬 이벤트 | `battle_perf_event_trace.gd`, stage5/6/7 소유 모듈 | 기존 boss_cast `emit(11, …)` 생산 호출은 S1~4에 있으며 S5~7에는 없다. 이벤트 공백을 시전 없음으로 해석 금지. BEFORE 뒤 링 진단에 앞서 실제 승인된 시전 지점에 계측을 보강해야 한다. |
| S7 영상 범위 | 프로브 `_run()`의 playable 이후 `EventTrace.attach()` | steady 링은 부트 영상 종료 뒤 시작된다. steady 링 두 레그만으로 영상 진입 전량표를 만들 수 없다. 별도 6→7 전환 링을 함께 보존해야 한다. |
| S7 영상→랜딩 | `battle_scene_stage_intro_flow_lifecycle.begin_stage_landing_intro()` → `stage7_akamu_prebattle_presentation.begin_video()` → `stage_landing_intro.begin()` | 영상 갱신 라벨은 `process.intro.stage7_akamu_video_update`. 현재 링 EVENT_NAMES에는 영상 이벤트가 없다. 실제 영상 시작/종료·랜딩 경계와 첫 표시를 보강해 별표를 달아야 한다. |

S7 영상 소유자의 `prewarm_assets_step()`은 threaded 요청/회수,
`prewarm_runtime_nodes_step()`은 host 준비를 맡는다. 준비 경로 존재만으로
첫 디코드·GPU 표시 비용이 제거됐다고 보지 않는다. 이 경로와 S5 홍련폭염,
S6 하위 스킬 상태, S7 clone/cloud/shuriken/superspeed 진입점은 조사 후보이며
**상위 군집이나 지배 원인으로 확정하지 않았다**.

BEFORE → 링 주인 분석 → 수리 순서를 보존하기 위해 생산 스킬/영상 계측과
프리웜 이관은 아직 적용하지 않았다. GRT-003/042/043/066을 읽었으며,
실측 없이 프리웜을 추가하거나 연출·FPS·물리 틱·패턴을 바꾸지 않았다.

## 집계기와 검증

- `godot/tools/inspect_stutter_s57_gate.py`: 현재/요청 커밋과 파일의 Git blob,
  LFS SHA256·크기, 줄바꿈을 구분한다. 경로별 SHA256과 미확인 파일을 보존하며
  HEAD 이동·index 갱신·파일 교체·레인 획득을 수행하지 않는다.
- `godot/tools/analyze_stutter_s57.py`: 기존 F matrix manifest와 원본
  `run.json`, `battle.json`, `godot.log`, 래퍼 로그를 다시 읽는다.
  로그의 실제 CanonicalBegin/End로 구간을 자르며 n<100 제외 창에서도
  ≥250ms 비용을 별도로 찾고 중첩 라벨은 같은 창으로 합친다.
- (가)는 정수 비율로 레그별 `<15%`, (나)는 실제 3레그 합산 `<15%`와
  각 레그 `≤25%`를 판정한다. **이번 핸드오프에는 177창 강제 조건이 없으므로**
  실제 합산을 사용하고 177 일치 여부는 별도 필드로 남긴다. 누락 창을 채우지 않는다.
- 합격 명칭은 제공하지 않는다. 소스·레인·실제 랠리·픽셀·인과성 검증은 별도다.
  환경 무효/미종료 레그는 행을 보존하고 해당 3레그 세트를 완전하다고 판정하지 않는다.

| 검증 | 결과와 의미 |
|---|---|
| 오프라인 반례 12개 | `test_stutter_s57_analysis.py`, exit 0, `Ran 12 tests … OK` |
| 종료 줄 제거·링 ON·companion 삽입·디스크 영수증 제거·launch 누락 | 각각 집계 대상 부적격으로 판정. Godot 런타임 수리 RED가 아닌 파서의 반례다. |
| 15% 경계·25% 경계·반올림·실제176창·중복/누락 레그 | 두 판정식의 경계 결과와 분모 보존 확인 |
| 기존 S4 실제 원본 교차 | exit 0, `2/176`, 전투 ≥250ms 창 `0/1/0`, 전체 `0/2/0` 재현. `historical_s4_parser_crosscheck.json`에 보존; S57 BEFORE로 사용 금지. |
| S4 manifest를 S57 CLI에 투입하는 역검증 | exit 2, `S1-S4 observations cannot fill S5-S7 legs`; 결과 파일 미생성 |
| 표준 독점 사전검사 | exit 3, `STUTTER_F_BLOCKED … exclusive_environment_required` |
| Godot smoke / warning / headless-load / Vulkan | 이번 후보는 생산 `.gd` 변경이 없고, S57 런타임 측정·수리 게이트는 미실행. Python 검증을 그 대체 근거로 쓰지 않는다. |

## 요청 표의 현재 상태

| 층 | BEFORE 정본 | 링 ON 전량표 | 진입 첫5초 두 쌍 | AFTER (가) | AFTER (나) | F8 |
|---|---|---|---|---|---|---|
| S5 | 0/3, 미측정 | 0/2, 미수집 | 4→5: 0/4 | 미판정 | 미판정 | 미판정 |
| S6 | 0/3, 미측정 | 0/2, 미수집 | 5→6: 0/4 | 미판정 | 미판정 | 미판정 |
| S7 | 0/3, 미측정 | 0/2, 영상 별표 미수집 | 6→7: 0/4 | 미판정 | 미판정 | 미판정 |

수리별 교차표는 행이 없다. 원인 군집·수리·역픽스처를 실측하지 않았으므로
임의의 원인 라벨, 성능 수치, GREEN을 만들지 않는다.

실제 로드아웃 근사는 현재 steady에 복합 로드아웃 입력이 없어서 미실행이다.
기존 item/transition 모드는 단일 아이템 또는 `--pet` 수호령을 준비할 수 있지만
실판 수준의 동시 아이템·퍽·수호령 상태를 steady에 적용하지 않는다.
필요 항목은 명시적 아이템 목록/장착 슬롯, 퍽 ID·실효 레벨, 수호령 종류·레벨·스킬,
한 번의 준비 완료 경계와 적용 결과 스냅샷이다. 임의 구성으로 정본을 대체하지 않는다.

## 재개 순서와 보수적 가정

1. 실제 Godot 0, 타소유 플래그 없음, 직전 세트 반환 뒤 최소10분,
   당일 나이틀리 종료 영수증 조건을 함께 확인한다. 직전 F 세션의
   `manage_stage_lane.ps1`과 `lane_reacquire_after.json`을 참고하되 소유자 파일을
   덮어쓰지 않고 이번 증거 디렉터리에 자기 토큰/반환 영수증을 둔다.
2. 공유 게이트의 현재 HEAD·index·미추적/미커밋 파일을 다시 확인한다.
   토큰 확보 뒤에도 소스와 companion을 재검사한다. 다른 오버레이는 삭제하지 않는다.
   03:00 전에 세트를 끝낼 수 없는 예약은 열지 않는다.
3. 각 층의 실제 랠리 확인을 먼저 수행한다. 하네스 보정이 필요하면 조건을
   새로 고정하고 세 층의 BEFORE를 같은 하네스로 시작한다.
4. BEFORE S5→S6→S7 각 120초×3. 진입 목표 S5→S6→S7 각 4회
   (두 쌍, first5s physics/draw max). 각 세트 종료 후 자기 플래그 반환·10분 해제.
5. 계측 보강의 양성/음성 증거를 확인하고 링 ON S5→S6→S7 각 120초×2 이상.
   6→7 전환 링의 영상 구간은 steady와 별도 표로 보존한다.
6. 더블링 전량표의 단일 관측 주인, tick 수, 이벤트, 앞선 정지와 뒤의 catch-up을
   대조한다. 이벤트 결정성/주기성/잡음은 근거가 있는 범위만 판정한다.
7. 상위 군집별 생산 소유자 수리, 역픽스처 RED, B1/A1/B2/A2 교차.
   smoke·warning·load·diff·실제 Vulkan 픽셀/연출·RNG/패턴 동일성 확인.
8. 최종 소스로 AFTER S5→S6→S7 각120초×3을 수집하고 두 방식/F8를 병기한다.
   후보 브랜치 커밋까지가 작업 범위이며 최종 수용·착지는 관제탑 소관이다.

확정: 기준/게이트 차이, 현재 환경 차단, 계측 공백, 오프라인 도구 검증.
유예: 실제 로드아웃 복합 픽스처.
차단: 단독 BEFORE 진입.
미검증: S5~7 런타임 성능 전체, 스킬 인과성, 영상 첫 표시, 프리웜 수리,
교차·AFTER·F8·실제 Vulkan 수용.
