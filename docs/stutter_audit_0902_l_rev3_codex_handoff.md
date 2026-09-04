# 지시문 끊김조사 0902 배치 L 수정 3차 — 실판정 첫 판이 **유휴 초과분에 버퍼를 다 뺏겨** 무효가 됐다

발행: 2026-09-04 관제탑. 수정 2차 후보 `cb7547802` 는 **착지**했다(`4d7abaa39`). 그 뒤 관제탑이 본 트리에
`godot/live_gate.flag` 를 만들고 무경합 베이스라인을 설치한 뒤(H=42,725.9ms, tip `a213c10dd`, 4레그 경합 0)
사용자가 **에디터 F5 실판 1회**를 수행했다. 계측은 처음으로 실제 사용자 세션에서 완주했고 5개 경계가
전부 순서대로 찍혔다. 그런데 판정은 `invalid` 이고, 그 중 하나는 **게이트 자신의 수집 설계 결함**이다.

기준선은 이 문서 착지 커밋 이후 최신 HEAD. 새 격리 워크트리(브랜치 `codex/stutter-l-rev3-<HEAD>`).
**본 트리 편집·통합·푸시 금지. 사용자 실창·에디터 종료 금지.**

## 0. 실판 증거 (원본 로그: `D:\tmp\stutter_audit_0902\live_gate_run_20260904_020003\godot.log`)

환경 전제는 **전부 통과**했다. 이 부분은 수정 1·2차가 제대로 작동했다는 뜻이므로 건드리지 마라.

```
cap:72 mode:72_FPS vsync:off refresh:143.999Hz driver:vulkan
flags live_gate:true 자산:true editor_f5:true contention_union:0
경계 5/5 = charselect_idle_begin,selection_confirm,boot_warmup_finished,battle_playable,first_score
```

모집단 실측:

| 모집단 | n | total | p95 | max | >50 | >100 | >250 |
|---|---|---|---|---|---|---|---|
| charselect_idle | 4,311 | 60,000.9ms | 13.923 | **116.385** | 2 | 1 | 0 |
| charselect_idle_interaction | 11 | 158.3ms | 14.712 | 14.712 | 0 | 0 | 0 |
| **charselect_idle_overflow** | **26,370** | **366,226.6ms** | 13.893 | 17.701 | 0 | 0 | 0 |
| selection_to_warmup | 2,076 | 33,045.4ms | 27.304 | 117.543 | 37 | 15 | **0** |
| warmup_to_playable | **0** | 0 | - | - | - | - | - |
| playable_to_first_score | **0** | 0 | - | - | - | - | - |
| battle_first_3s | **0** | 0 | - | - | - | - | - |

`4,311 + 11 + 26,370 + 2,076 = 32,768 = FRAME_CAPACITY`. 정확히 꽉 찼다.

판정: `invalid=["tip_changed_during_measurement","frame_capacity_exhausted","headless_baseline_invalid",
"population_n_a:warmup_to_playable","population_n_a:playable_to_first_score","population_n_a:battle_first_3s",
"battle_window_under_3s"] fail=["charselect_idle_over_50ms"] borderline=["loading_absolute"]`
(로딩 36,140.064ms / 절대선 40,000ms).

## 1. 요구

### R1 — 채점하지 않는 모집단이 채점 모집단의 자리를 먹어서는 안 된다 (차단급)

`battle_perf_live_gate.gd` `FRAME_CAPACITY := 32_768` 은 **전 모집단 공용 선착순**이다.
`_record_frame()` 은 `charselect_idle_overflow` 프레임도 그대로 배열에 적재한다. 사용자가 유휴를 60초보다
오래 두면(이번엔 366초, 26,370프레임) 판정에 쓰이지도 않는 초과분이 버퍼의 80%를 먹고, 정작 채점 대상인
`warmup_to_playable`·`playable_to_first_score`·`battle_first_3s` 가 **한 프레임도 기록되지 않은 채**
`population_n_a` 로 무효가 된다. 사용자는 8분을 들여 한 판을 했고 판정은 나오지 않았다.

이 결함은 **사용자가 규정대로 행동해도 발생한다.** 지시문 어디에도 "유휴는 60초만" 이라는 상한이 없고,
게이트도 60초 충족을 알려 주지 않는다. 오래 기다릴수록 판정 가능성이 떨어지는 계측은 계약 위반이다.

**요구:**
- 채점 모집단(`REQUIRED_POPULATIONS` 5종)의 기록 용량을 **비채점 모집단**(`charselect_idle_overflow`,
  `charselect_idle_interaction`)이 잠식하지 못하게 하라. 예약 용량, 모집단별 링, 또는 초과분은 카운터와
  top-N 만 유지하고 per-frame 적재를 하지 않는 방식 중 하나를 골라라. 선택 근거를 문서에 남겨라.
- 초과분의 보고값(현재 `idle_collection.overflow_frames`/`overflow_ms`, 요약 06행)은 지금 정밀도를
  유지하라. 초과분이 조용히 사라지는 것은 답이 아니다.
- 여전히 진짜로 용량이 부족할 수 있다. 그때는 **어느 모집단이 굶었는지** 를 사유에 실어라
  (`frame_capacity_exhausted:<population>`). 비채점 모집단만 잘렸다면 `invalid` 이 아니라 정보성으로
  낮춰라. 채점 모집단이 잘렸다면 지금처럼 `invalid` 이 맞다.

**씰:** 유휴 60초 + 초과 6분 + 로딩 33초 + 전투 3초 이상을 재현하는 프레임 픽스처에서 5개 채점 모집단이
전부 `measured` 로 남는 레그. 같은 픽스처를 현행 코드에 넣으면 `population_n_a` 3건이 나오는 **역 RED**
레그를 반드시 동반하라. 오늘의 실판 JSON을 픽스처 근거로 써도 된다.

### R2 — 60초 충족을 사용자에게 알려라 (HIGH)

게이트는 `_idle_measured_elapsed_usec >= IDLE_REQUIRED_USEC` 를 내부적으로만 안다. 사용자는 언제 확정을
눌러도 되는지 알 수 없어 과다 대기하거나(이번 사고) 미달로 `invalid` 을 받는다.

**요구:** 유휴 요건이 충족되는 그 프레임에 로그 한 줄을 찍어라(예:
`[LiveGate] charselect idle requirement met: 60,000ms — 확정 진행 가능`). 판정에 영향이 없어야 하고,
그 줄을 만드는 비용이 유휴 프레임을 때려서는 안 된다(문자열은 상수, 할당 금지). 씰: 요건 충족 프레임
번호와 로그 발행이 1회뿐임을 단언.

### R3 — 유휴 실패를 **지목 가능하게** 만들어라 (HIGH)

이번 판의 유일한 `fail` 은 `charselect_idle_over_50ms` 이고, 문제 프레임은 116.385ms·58.486ms 두 개다.
그런데 `top_frames[0].labels` 가 **빈 배열**이다. `LABEL_PREFIXES` 가 `startup.`·`process.intro.`·
`process.shell.`·`physics.*`·`draw.` 로 전투 셸 전용이라 캐릭터 선택 화면 프레임에는 라벨이 하나도 안
붙는다. 즉 게이트는 "여기서 튀었다" 까지만 말하고 **누가 튀게 했는지는 못 말한다**. 반대로 초과분 6분은
max 17.701ms 로 완전히 평탄하므로, 이 두 프레임은 **유휴 첫 60초 안**에서 났다는 사실만 확정된다.

**요구:**
- 캐릭터 선택 소유자 경로에 게이트가 읽을 수 있는 라벨을 붙여라(최소한 화면 `_process`/`_draw`,
  배경 프리웜 스텝, 초상/보이스 스트리밍, 프리뷰 원샷). 라벨 접두사를 늘리든 캐릭터 선택 전용 접두사를
  추가하든 소유자 문서에 기록하라.
- 유휴 top-N 프레임에 **유휴 시작 이후 경과 시각**(ms)을 실어라. "첫 60초 안 어디" 가 판독의 핵심이다.
- 게이트 자신의 프로세스 프로브가 그 프레임을 만든 것이 아님을 이번 로그로 확인하고, 확인 방법을
  회신에 적어라(수정 2차 R1 이 프로브를 유휴 창 밖으로 옮겼다는 전제의 실증).

### R4 — tip 이 바뀌면 **무엇이 바뀌었는지** 한 줄로 보여라 (MEDIUM)

이번 판은 플레이 도중 타세션이 커밋해 `a213c10dd → 28c16e12c` 로 움직였고, 그래서
`tip_changed_during_measurement` 와 `headless_baseline_invalid` 이 동시에 떴다. **엄격함은 유지하라.**
다만 지금은 JSON을 파싱해야 두 tip 을 볼 수 있다. 10줄 요약(05행)에 baseline tip / 첫 경계 tip / 요약 tip
세 값을 함께 찍어 판독자가 즉시 원인을 알게 하라. 병렬 세션이 정상 운영인 저장소이므로, 재시도 비용을
줄이는 것이 목적이다.

## 2. 하지 말 것

- 환경 전제(무경합·editor_f5·72캡·vsync off·Vulkan·자산 실체) 완화 금지. 이번 판에서 전부 정상 작동했다.
- 판정 임계값(유휴 p95 17ms/>50 0건, 워밍업 max 500ms/>250 2건/>1s 0건, 전투 첫 3초 >100ms 0건,
  로딩 min(1.5H, 40s)) 변경 금지.
- `charselect_idle` 60초 요건 완화 금지. 문제는 요건이 아니라 초과분 수집이다.
- 본 트리 `godot/live_gate.flag`, `godot/.tmp/live_gate_headless_baseline.json` 은 관제탑 소유다. 후보가
  만들거나 지우지 마라.

## 3. 게이트와 회신

- 신규/변경 `.gd` 경고 스캔, 헤드리스 로드, `git diff --check`, 락스텝(CI/pre-push) 유지.
- `stutter_l_live_gate_smoke.gd` 확장(R1 역 RED 레그 필수), `stutter_b_boot_warmup_smoke.gd` 회귀 GREEN.
- 변경 함수·상수를 `tests/` 에서 grep 해 형제 오너 스모크를 전수 실행하고 결과를 표로 회신하라.
  (수정 4차 반송 사유가 이것이었다.)
- 무경합 단독 측정은 관제탑이 착지 시 수행한다. 경합 중이면 그대로 측정하고 표에 동반 프로세스를 적어라.
- 회신에 R1 설계 선택 근거, R3 라벨 소유자 목록, 실판 JSON 픽스처 경로를 포함하라.

## 4. 참고 — 이번 판이 실제로 보여 준 성과

무효 판정과 별개로, 배치 B~C 캠페인의 목표는 실기기에서 확인됐다.

- 로딩 구간 2,076프레임에 **250ms 초과 0건**, 최대 117.543ms. 조사 시작 시점의 1~5초 단일 정지는 사라졌다.
- 유휴는 p50 13.888 / p95 13.923 으로 72fps 프레임 예산에 붙어 평탄하고, 초과 6분 구간은 max 17.701ms.
- 남은 실측 과제는 두 가지다. 유휴 첫 60초의 튐 2건(R3 로 지목 가능하게 만든다)과 로딩 총시간
  36,140ms(절대선 40,000ms 대비 borderline). 후자는 최종 리뷰 결정 A 의 "실창에서 총시간만 실패하면
  배치 E 를 연다" 조건에 해당하므로, 다음 유효 판정 전까지 배치 E 는 열지 않는다.

## 5. 추가 증거 — 실판 2차(2026-09-04 02:27 세션)와 신규 요구 R5

사용자가 같은 플래그 상태에서 한 판을 더 했다(현재 `godot.log`, 백업
`D:\tmp\stutter_audit_0902\live_gate_run2.json.txt`). 이번엔 유휴를 10.3초만 두어 `charselect_idle_under_60s`
로 무효지만, **버퍼가 남아 채점 모집단 5종이 전부 기록됐다.** R1 의 진단이 맞다는 반대편 증거다.

| 모집단 | n | total | max | >100 | >250 |
|---|---|---|---|---|---|
| charselect_idle | 654 | 9,248.1ms | 116.167 | 2 | 0 |
| selection_to_warmup | 4,192 | 69,559.7ms | 123.231 | 36 | **0** |
| warmup_to_playable | 1,514 | 21,753.0ms | 118.804 | 6 | **0** |
| battle_first_3s | 208 | 3,004.0ms | 112.106 | 1 | **0** |

경계 시각(mono): 유휴 시작 91.45s → 확정 101.71s → 워밍업 완료 177.31s → 플레이 가능 199.13s →
첫 득점 204.73s. **확정에서 플레이 가능까지 97.4초.**

### R5 — 경합을 두 순간이 아니라 창 전체에서 재라 (HIGH)

04행은 `contention_union:0` 을 보고했지만, 관제탑의 독립 감시 로그는 같은 세션의 로딩 직전
(02:27:45)에 비에디터 Godot **3개**를 봤다. 게이트는 첫 경계와 요약 두 순간만 표본한다. 그 사이
5분짜리 로딩 창 전체가 경합에 노출돼도 판정문은 "무경합" 이라고 적힌다. 실제로 1차 판(36.1초)과
2차 판(75.6초)의 로딩 총시간이 **2배 넘게** 갈렸고, 지금 계측으로는 그 차이가 경합 때문인지 코드
때문인지 가를 수 없다.

**요구:** 경계마다(최소 5개 경계 각각) 프로세스 표본을 남기고, 판정문에는 창 전체의 **최대·합집합**을
싣라. 표본 비용이 판정 프레임을 때리지 않아야 한다(비동기 유지, 유휴 창 규칙은 수정 2차 R1 그대로).
씰: 경계 사이에 경합이 들어왔다 빠지는 픽스처에서 union 이 0 이 아님을 단언.

### R6 — tip 이동을 **HEAD 동일성**이 아니라 **측정 경로 변화**로 판정하라 (HIGH)

실판 3판 모두 플레이 도중 타세션 커밋으로 HEAD 가 움직여 `headless_baseline_invalid` 이 떴다
(1차 `a213c10dd→28c16e12c`, 3차 `8d25e5fe4→436e6b503`). 이 저장소는 병렬 배치가 상시 착지하므로
3분짜리 실판 동안 HEAD 가 고정될 것을 기대할 수 없다. 3차 판은 `fail=[]` 이었는데도 문서 커밋
때문에 무효가 됐다.

**요구:** 베이스라인 핀을 HEAD 해시가 아니라 **측정에 영향을 주는 트리 상태**로 바꿔라. 예를 들어
`godot/` 서브트리 해시, 또는 런타임 경로 매니페스트(`godot/scripts`, `godot/assets`, `godot/scenes`,
`godot/project.godot`)의 해시를 베이스라인과 판정 시점에 각각 계산해 비교하라. 그 해시가 같으면
`docs/` 만 바뀐 드리프트는 **유효**로 유지하고, 요약에 `tip_drift_docs_only` 를 정보로 남겨라.
해시가 다르면 지금처럼 `invalid` 이 맞다. 씰: 문서만 바뀐 드리프트에서 유효 유지, 스크립트가 바뀐
드리프트에서 무효 유지, 두 레그를 모두 걸어라.

### R7 — 헤드리스 프로브가 로딩 페이싱과 싸우지 않게 하라 (HIGH, 배치 E 수정1 착지 `bd89c816c` 이후 추가)

`tools/battle_perf_live_gate_headless_probe.gd` 는 `_on_process_frame` 마다 `Engine.max_fps = 72` 로
되돌린다. 배치 E 수정1 의 `battle_loading_frame_pacing_controller.gd` 는 로딩 중 240 으로 올리고
`maintain_loading_pacing()` 으로 매 스텝 재주장한다. 두 코드가 한 프레임 안에서 번갈아 쓰기 때문에
헤드리스 결과는 어느 쪽이 마지막에 썼는지에 따라 흔들린다(관제탑 측정: 같은 tip 4레그에서
프레임당 9.8~10.5ms 로 72 캡을 넘어섰지만 벽시계는 오히려 늘어난 레그 존재). 따라서 현재 프로브는
E 수정1 의 효과를 재지도, 부재를 증명하지도 못한다.

**요구:** 프로브의 캡 핀은 **로딩 페이싱이 비활성일 때만** 적용하라(페이싱 컨트롤러 `is_active()`
를 셸에서 조회하거나, 페이싱이 끝난 뒤에만 72 핀 재개). 두 비교 레그(off/on, reverse/candidate)는
같은 규칙을 따라야 한다. 베이스라인 JSON에 `loading_pacing_observed`(로딩 중 관측된 max_fps 최댓값)를
남겨 판독자가 페이싱이 실제로 적용됐는지 알 수 있게 하라. 씰: 페이싱 활성 구간에서 프로브가 캡을
덮어쓰지 않음을 단언, 비활성 구간에서는 72 핀이 유지됨을 단언.
