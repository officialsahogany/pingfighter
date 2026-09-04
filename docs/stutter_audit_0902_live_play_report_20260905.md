# 끊김조사 0902 — 실플레이 로그 정정 보고서 (2026-09-05, F5 세션 01:26)

관제탑(Claude) 1차 조사 → Codex 리뷰 4건 정정 → 보정 반영본. 이 문서가 해당 세션의 정본 판정이다.

## 판정

**쾌적하지 않음 / 로딩·전환 심각 / 원인 미확정.**

## 측정 조건

- 세션: 에디터 F5(`editor_f5:true`), 캡 72·VSync off·Vulkan·144Hz, 캐릭터 smasher, 스테이지 1→7, 약 36분.
- 로그: `user://logs/godot.log` 복사본을 읽기 전용으로 집계. 실행 중 게임·에디터는 건드리지 않았다.
- LiveGate 는 `headless_baseline_invalid`, `charselect_idle_under_60s` 로 **무효**(수치는 기록용).

## 전투 중 프레임 — 정본 더블링 지표

정본: `docs/frame_budget_72fps_optimization_design.md` §측정 방법.
더블링 = `[BattlePerf-Samples]` 창의 `process.shell.delta max ≥ 27.776ms`, 전투 창 필터 =
`00.playfield_frame_total n ≥ 100`. 완료 게이트 = **스테이지 1~4** 각각 더블링 창 < 15%.

| 스테이지 | 유효 창 | 더블링 창 | 게이트 |
|---|---|---|---|
| 1 | 96 | 18.8% | FAIL |
| 2 | 75 | 28.0% | FAIL |
| 3 | 151 | 61.6% | FAIL |
| 4 | 72 | 93.1% | FAIL |
| 5 | 75 | 74.7% | 동일 기준 확장 적용 시 FAIL |
| 6 | 82 | 85.4% | 동일 기준 확장 적용 시 FAIL |
| 7 | 37 | 94.6% | 동일 기준 확장 적용 시 FAIL |
| 전체 | 588 | 61.2% | — |

폐기된 1차 집계("monitor fps < 60 창 비율" 24%)는 평균 fps 가 단발 끊김을 가려 결론을 뒤집었다.
정본 지표 외의 수치는 정본 기록에 쓰지 않는다.

## 로딩·전환 (증상 확정, 원인 미확정)

- 첫 로딩 132.2초(확정→워밍업 103.0초, 프레임 p50 59ms). E 착지 직후 실판 38.2초 대비 악화.
  23:05 세션은 238초였으나 companion Godot 경합이 있었다.
- 스테이지 4 **진입**(3→4 전환, `current_stage` 는 전환 시작 즉시 다음 스테이지로 바뀐다:
  `battle_scene_match_event_driver.gd` `_begin_stage_transition_loading`) 구간에서 2~10fps 근사 30초,
  최악 프레임 964ms. BattlePerf 창은 가변 길이라 초 단위는 근사.
- 스테이지 7 진입 시 `stage7_akamu_actor_renderer` 프리웜 756ms 단일 프레임.
- 프리웜 슬라이스 96개 합 13.3초(p50 102ms·최대 681ms)는 103초를 설명하지 못한다.

## 원인 귀속 — 현 단계에서 확정한 것 없음

- 외부 CPU 경쟁: 조사 시점 스냅샷(CPU 54%, 누적 CPU 시간)은 과거 스파이크와 시간 정렬이 안 된다.
  Gap class `engine-process`·`monitor-process-lag`, frame-ring `unattributed_residual` 은 중립 구간
  (엔진·렌더 제출·OS 스케줄링 모두 포함). **가능성으로만 유지.**
- 물리 캐치업 나선: 틱 수 증거 없음. 가능성으로만 유지.
- E 수정1(`bd89c816c`): **용의자**. 동일 환경 역검증 전까지 원인으로 쓰지 않는다.

## 추기 (9/5, 배치 F 진행 중 Codex 재검산) — 더블링 지표의 정지 블라인드 스팟

- 정본 재집계 588/360(61.2%) 확인. 관제탑의 컴포넌트 표(배치 F §0)는 전투 창 1,086개 전체 기준이라 정본 모집단과 다르다.
- 6.8초 정지(w110, n=64)·승리연출 1.19초(w138, n=60)·lingpet 595ms(w583, n=93)는 **n<100 필터로 정본 모집단에서 빠진다.**
- `process.shell.delta max` 는 ≈111ms(= `max_physics_steps_per_frame` 8 × 13.89ms)에서 포화한다. w110 의 delta max 는 23ms.
- 따라서 이 문서의 "더블링 61.2%" 는 잦은 작은 더블의 지표이고, 큰 정지는 컴포넌트 max(`physics.items.active_runtime` 6,833ms 등)와
  `[BattlePerf-Boundary] proc=` 으로 따로 봐야 한다. 배치 F F8 에 보완 지표를 요구했다.

## 필요한 증거 (다음 라운드)

1. **E 수정1 역검증**: 새 프로세스·동일 캐시·동일 로드아웃·companion Godot 0 조건에서 순서를 교차한
   반복 측정(제거→유지→유지→제거…). 판정 용어 = **E 제거 시 개선(GREEN), 재활성화 시 악화(RED)**.
   1판 대 1판은 증거가 아니다.
2. **더블링 원인 분류**: 더블링 창의 `process.shell.delta` 를 frame-ring 의 단조시각·frame ID·physics
   tick count 와 연결하고, 같은 시각의 process/draw/physics 및 시스템 경쟁 지표를 정렬해 원인을 분류한다.
   정본 문서가 남긴 "스크립트 합계 ≤ 8.3ms + 로깅 관찰자 효과" 갈래를 먼저 확인한다.
3. **스테이지 4 진입 정지**: 전환 로딩 스텝별 소요와 BootWarmup 슬라이스를 해당 구간에 한정해 추출.
