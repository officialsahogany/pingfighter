# 빙혼비격 순간이동 앵커 파리티 수리 보고

작성: 2026-09-01
기준선: `b3d5c358dc307bd7727ac8772e2fd2ea48a191b9` (`da0d66cc1` 이후 작업 시작 시 최신 HEAD)
격리 브랜치: `codex/ghost-shot-anchor-parity-gs-20260901`

## 결론

GS-1~GS-3을 구현했다.

- 최종 순간이동의 기준점을 Godot `boss_pos.x`(패들 좌상단)에서 실제 보스 패들 중심으로 복원했다.
- 최종 공 중심 clamp를 `[35, 725]`에서 원본 계약인 `[BALL_RADIUS, WIDTH - BALL_RADIUS]`, 즉 `[14.3, 745.7]`로 복원했다.
- 공 업데이트 실경로를 통과하는 회귀 테스트를 추가하고, 수정 전 RED와 수정 후 GREEN을 확보했다.
- 현행 보스 AI를 포함한 가드율을 리그·대쉬·clamp 여부별로 다시 측정했다. 전체 가드율보다 화면 끝 clamp 표본의 가드율이 훨씬 높아 사용자 체감 80%를 설명한다. 이는 이번 좌표 파리티 수리와 별도의 밸런스 결정 대상으로 남겼다.

## GS-1: 중심 앵커 복원

생산 호출 경로는 다음과 같다.

`BallUpdateController.update()` → `BallFrameMotionController.apply_power_motion()` → `SmasherPowerSmashMotionController.apply_motion()` → `SmasherPowerSmashState.apply_ghost_shot_motion()` → `SmasherGhostShotState._schedule_final_teleport()`

`battle_update_boss_ai_context_builder.gd`와 충돌 경로에서 `boss_pos`는 패들 좌상단 좌표이며, 보스 중심은 `boss_pos.x + boss_paddle_width * 0.5`로 계산한다. 이에 맞춰 공 경로가 실시간 `boss_paddle_width`를 전달하고, 최종 순간이동 오너가 중심을 복원해 `±250~400px` 오프셋을 적용하도록 수정했다.

fallback도 같은 좌표 의미를 갖도록 `100px` 기본 패들의 좌상단 `x=330`으로 통일했다. 따라서 fallback의 중심도 `x=380`이다.

관련 설계 문서와 Git 이력을 대조했으며, 좌상단 앵커를 의도한 Godot 전용 결정은 발견되지 않았다. 원본 `pingfighter.py` Phase 3과 과거 고스트샷 이력은 `BOSS.centerx` 기준이다.

## GS-2: clamp 복원

`[35, 725]`를 의도한 별도 설계 결정도 발견되지 않았다. 공의 중심이 화면 안에 남는 원본 경계 `[14.3, 745.7]`로 복원했다.

이 변경은 화면 가장자리에서 허용되는 순간이동 범위를 넓히지만, 보스가 이미 끝쪽에 있을 때 `±250~400px` 원시 목표가 경계를 넘으면 실제 중심 상대 거리는 여전히 clamp 때문에 짧아질 수 있다. 이는 원본과 동일한 경계 동작이다.

## GS-3: 생산 경로 회귀 봉인

추가 테스트: `godot/tests/smasher_ghost_shot_teleport_anchor_smoke.gd`

테스트는 보조 함수만 직접 호출하지 않고 실제 공 업데이트 경로를 통해 최종 예약을 만든다. 좌·우 일반 표본과 좌·우 clamp 표본을 모두 고정 시드로 통과한다.

수정 전 RED:

- 우측 일반 표본: 기대 `659.654`, 실제 `609.654`; 보스 중심 상대 거리 `229.654px`로 최소 `250px` 위반
- 좌측 일반 표본: 기대 `101.199`, 실제 `51.199`
- 우측 clamp 표본: 기대 `745.700`, 실제 `711.454`
- 좌측 clamp 표본: 기대 `14.300`, 실제 `35.000`
- wrapper 결과: `PASS=0 FAIL=1 TOTAL=1`

수정 후 GREEN:

- 일반 표본 중심 상대 거리: 우측 `279.654px`, 좌측 `278.801px`
- 좌·우 `BALL_RADIUS` clamp 표본 모두 통과
- 신규 회귀 + 기존 ghost-shot motion-skip 묶음: `PASS=2 FAIL=0 TOTAL=2`

신규 smoke는 `.github/workflows/godot-ci.yml`과 `godot/tools/run_pre_push_checks.ps1`에 같은 위치와 순서로 등록했다. 양쪽 focused 목록은 `308 → 309`개이며 harness lockstep 검증을 통과했다.

## 가드율 재측정

재현 도구: `godot/tools/ghost_shot_guard_rate_probe.gd`

측정 조건:

- Stage 1 달지, 챔피언·극한·초월, 대쉬 ON/OFF
- 조합당 400회, 총 2,400회, 고정 시드
- 실제 프레임 순서인 보스 AI → 공 업데이트 순서
- `BallUpdateController`를 통한 빙혼비격 전체 2.6초 퍼포먼스 구간과 최종 180ms 순간이동 대기 포함
- 소유 연출 구간은 점수/스테이지 충돌로 표본이 중단되지 않도록 무충돌 motion stepper를 사용하되, 최종 발사 위치·속도는 생산 ghost-shot 경로가 생성
- 최종 비행은 실제 `BossAiState.update()`와 `BallMotionStepper` 충돌 판정 사용
- `clamp=yes`는 최종 목표가 정확히 `14.3` 또는 `745.7`에 걸린 표본

| 리그 | 대쉬 | 전체 | clamp 없음 | clamp 발생 |
|---|---:|---:|---:|---:|
| 챔피언 | ON | 52.3% (209/400) | 32.6% (74/227) | 78.0% (135/173) |
| 챔피언 | OFF | 33.3% (133/400) | 12.8% (29/227) | 60.1% (104/173) |
| 극한 | ON | 59.0% (236/400) | 38.5% (89/231) | 87.0% (147/169) |
| 극한 | OFF | 39.3% (157/400) | 19.8% (46/232) | 66.1% (111/168) |
| 초월 | ON | 64.0% (256/400) | 47.0% (110/234) | 88.0% (146/166) |
| 초월 | OFF | 41.3% (165/400) | 23.8% (56/235) | 66.1% (109/165) |

해석:

- 중심 앵커 회귀는 확정 결함이었고 수리됐다.
- 대쉬 ON은 전체 가드율을 약 `19.0~22.7%p` 높인다.
- 사용자 체감 약 80%는 clamp 발생 표본에서 실제로 재현된다. 대쉬 ON clamp 표본은 `78~88%`다.
- clamp 자체는 원본 경계 계약이므로 이 슬라이스에서 좁히거나 대쉬/읽기 실패 확률을 조정하지 않았다. 추가 완화가 필요하면 최종 목표 분포, 대쉬 반응, 또는 clamp 표본의 최소 실거리 중 무엇을 바꿀지 별도 밸런스 결정이 필요하다.

격리 기준선의 `boss_ai_state.gd`에는 본 트리의 미커밋 WIP(`+245/-9`)가 포함되지 않았다. 따라서 위 수치는 이번 후보 기준선에서의 재현 결과이며, 그 WIP가 착지하면 동일 프로브로 다시 측정해야 한다.

## 검증

- focused production smoke: GREEN, `2/2`
- touched GDScript warning scan: GREEN, `4/4`, 경고 없음
- agent harness / CI-pre-push lockstep: GREEN
- headless load: 최초 격리 캐시에 동일 해시 폰트 import 산출물이 없어 환경 RED; 원본 폰트와 `.import` SHA-256 일치를 확인한 뒤 해당 `.fontdata` 두 개만 격리 캐시에 보충하여 GREEN
- `git diff --check`: GREEN

표현/UI/에셋 변경은 없으므로 windowed 시각 승인 대상은 아니다.
