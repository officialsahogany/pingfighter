# 빙혼비격 최종 발사 읽기실패 구현 보고

작성: 2026-09-01
기준선: `468d488f495c7d6f63542f742c1416cf52a67818` (`1a66842fa` 이후 작업 시작 시 최신 HEAD)
격리 브랜치: `codex/ghost-shot-read-failure-rf-20260901`

## 결론

RF-1~RF-3을 구현했다.

- 실제 `fire_on_arrive` 최종 발사 완료 프레임에서만 단조 이벤트 serial을 한 번 발행한다.
- 이벤트와 확률은 빙혼비격 전용 namespace를 쓰고, 회피 기하·흠칫·매 프레임 도달성 재검증·하강/리셋 만료는 기존 킥 read-failure 레일을 재사용한다.
- 같은 실패 예측 `future_x`가 일반 이동뿐 아니라 `BossAiState._try_start_boss_dash()`의 `predicted_target_x`에도 전달된다.
- RF-2 최초값이 목표를 넘어서 전용 확률 상수만 한 번 조정했다. 최종값은 주니어 `0.00`, 챔피언 `0.65`, 극한 `0.90`, 초월 `1.00`이다.
- 최종 2,400회 재계측에서 대시 ON 전체 가드율은 모두 45% 이하, clamp 표본은 모두 60% 이하가 됐다.

## RF-1: production event와 기존 레일 재사용

production 호출 경로는 다음과 같다.

`BallUpdateController.update()` → `BallFrameMotionController.apply_power_motion()` → `SmasherPowerSmashMotionController.apply_motion()` → `SmasherPowerSmashState.apply_ghost_shot_motion()`

`apply_ghost_shot_motion()`의 `finish_power_motion=true`는 실제 최종 `fire_on_arrive` 도착에서만 나온다. 이 지점에서 `ghost_shot_read_event_id`를 증가시키고, `BattleUpdateBossAiContextBuilder`가 다음 보스 업데이트 context에 serial과 리그별 전용 확률을 싣는다. 연출용 시간 이동은 `fire_on_arrive=false`이므로 이벤트를 발행하지 않는다.

`BossAiPredictionState`는 킥 serial과 별도로 빙혼비격 serial을 소비한다. 기회가 성립하면 기존 레일의 실제 보스 이동 시뮬레이션, hitbox 여유, 회피 방향/오프셋, 흠칫, 궤도 변경 시 매 프레임 재검증을 그대로 사용한다. 하강, 서브 대기, 비활성 공, 리셋 경로에서는 기존 `acknowledge_kick_read_events()` 만료 계약이 두 serial을 함께 확인한다. serial은 라운드 리셋에서 되감지 않아 이전 라운드 값이 새 이벤트로 오인되는 ABA를 막는다.

`BossAiState.update()`에서 read-failure가 적용된 단일 `future_x`를 먼저 만든 뒤 같은 값을 대시 후보 함수와 일반 이동 resolver에 전달한다. production-path 스모크의 포착 subclass는 대시 판정 자체를 바꾸지 않고 `super` 호출 직전 인자만 기록했다. 실패 오프셋을 따른 대시 후보 좌표를 11프레임에서 확인했다.

## RF-2: 동일 조건 재계측

도구: `godot/tools/ghost_shot_guard_rate_probe.gd`

공통 조건:

- Stage 1 달지, 챔피언/극한/초월, 대시 ON/OFF
- 조합당 400회, 총 2,400회, 고정 seed
- production 프레임 순서인 보스 AI → 공 업데이트
- 빙혼비격 전체 2.6초 연출과 최종 180ms 시간 이동 대기 포함
- 최종 비행은 실제 `BossAiState.update()`와 `BallMotionStepper` 충돌 판정
- `clamp=yes`는 최종 목표가 정확히 `14.3` 또는 `745.7`인 표본

### 최초값 계측

최초 전용 확률은 인계서 값인 챔피언 `0.12`, 극한 `0.30`, 초월 `0.25`였다.

| 리그 | 대시 | 표본 | 가드 | 대시 시작 | read-failure |
|---|---:|---:|---:|---:|---:|
| 챔피언 | ON | 전체 | 48.3% (193/400) | 60.3% | 10.0% |
| 챔피언 | ON | clamp 없음 | 28.6% (65/227) | 73.6% | 12.8% |
| 챔피언 | ON | clamp 발생 | 74.0% (128/173) | 42.8% | 6.4% |
| 챔피언 | OFF | 전체 | 30.8% (123/400) | 0.0% | 9.8% |
| 챔피언 | OFF | clamp 없음 | 11.0% (25/227) | 0.0% | 12.3% |
| 챔피언 | OFF | clamp 발생 | 56.6% (98/173) | 0.0% | 6.4% |
| 극한 | ON | 전체 | 50.0% (200/400) | 52.8% | 24.8% |
| 극한 | ON | clamp 없음 | 30.7% (71/231) | 67.5% | 27.7% |
| 극한 | ON | clamp 발생 | 76.3% (129/169) | 32.5% | 20.7% |
| 극한 | OFF | 전체 | 35.0% (140/400) | 0.0% | 24.5% |
| 극한 | OFF | clamp 없음 | 15.5% (36/232) | 0.0% | 27.2% |
| 극한 | OFF | clamp 발생 | 61.9% (104/168) | 0.0% | 20.8% |
| 초월 | ON | 전체 | 56.0% (224/400) | 57.0% | 18.8% |
| 초월 | ON | clamp 없음 | 38.0% (89/234) | 71.4% | 24.4% |
| 초월 | ON | clamp 발생 | 81.3% (135/166) | 36.7% | 10.8% |
| 초월 | OFF | 전체 | 37.0% (148/400) | 0.0% | 18.5% |
| 초월 | OFF | clamp 없음 | 18.3% (43/235) | 0.0% | 23.8% |
| 초월 | OFF | clamp 발생 | 63.6% (105/165) | 0.0% | 10.9% |

대시 ON의 전체와 clamp 표본이 세 리그 모두 목표를 넘었다. 기존 무개입 계측과 최초 read-failure 발생 수를 대조해 전용 확률 상수만 `0.65 / 0.90 / 1.00`으로 한 번 조정했다. 이벤트, 오프셋, 도달성, 보스 이동, 대시 메커니즘은 바꾸지 않았다.

### 최종 재계측

| 리그 | 대시 | 표본 | 가드 | 대시 시작 | read-failure |
|---|---:|---:|---:|---:|---:|
| 챔피언 | ON | 전체 | **32.5% (130/400)** | 27.5% | 55.5% |
| 챔피언 | ON | clamp 없음 | 14.1% (32/227) | 31.7% | 64.3% |
| 챔피언 | ON | clamp 발생 | **56.6% (98/173)** | 22.0% | 43.9% |
| 챔피언 | OFF | 전체 | 24.0% (96/400) | 0.0% | 55.5% |
| 챔피언 | OFF | clamp 없음 | 7.0% (16/227) | 0.0% | 64.3% |
| 챔피언 | OFF | clamp 발생 | 46.2% (80/173) | 0.0% | 43.9% |
| 극한 | ON | 전체 | **25.0% (100/400)** | 7.8% | 77.5% |
| 극한 | ON | clamp 없음 | 8.2% (19/231) | 10.4% | 88.3% |
| 극한 | ON | clamp 발생 | **47.9% (81/169)** | 4.1% | 62.7% |
| 극한 | OFF | 전체 | 23.5% (94/400) | 0.0% | 77.3% |
| 극한 | OFF | clamp 없음 | 6.5% (15/232) | 0.0% | 87.9% |
| 극한 | OFF | clamp 발생 | 47.0% (79/168) | 0.0% | 62.5% |
| 초월 | ON | 전체 | **25.8% (103/400)** | 1.8% | 83.0% |
| 초월 | ON | clamp 없음 | 5.6% (13/234) | 1.3% | 97.4% |
| 초월 | ON | clamp 발생 | **54.2% (90/166)** | 2.4% | 62.7% |
| 초월 | OFF | 전체 | 26.0% (104/400) | 0.0% | 83.3% |
| 초월 | OFF | clamp 없음 | 5.5% (13/235) | 0.0% | 97.9% |
| 초월 | OFF | clamp 발생 | 55.2% (91/165) | 0.0% | 62.4% |

판정 대상인 대시 ON 결과는 세 리그 모두 전체 `≤45%`, clamp `≤60%`를 만족한다.

## RF-3: RED/GREEN과 회귀 씰

추가 테스트: `godot/tests/smasher_ghost_shot_read_failure_smoke.gd`

구현 전 RED:

- 리그별 전용 context key가 없었다.
- 실제 최종 발사 뒤 이벤트 serial이 `0`에 머물고 read-failure가 발동하지 않았다.
- 확률 `1.0` 반증 표본이 `misses=0/0`, `clamp_reachable=0`이었다.
- 대시 실패 예측 좌표 포착이 `0`이었다.
- wrapper: `PASS=0 FAIL=1 TOTAL=1`

후보의 production observer 호출 한 줄을 임시 제거한 역방향 RED도 같은 신규 smoke로 확인했다. `misses=0/0`, `clamp_reachable=0`, 대시 후보 `0`, wrapper `PASS=0 FAIL=1 TOTAL=1`이었고 호출을 복원한 뒤 아래 GREEN을 다시 받았다.

구현 후 GREEN:

- 실제 최종 발사 이벤트 변화 `1회`; 연출 시간 이동과 후속 프레임 추가 발행 없음
- 같은 serial 후속 프레임에서 흠칫 값이 재설정되지 않고 단조 감소
- 라운드 reset이 발사 serial을 되감지 않으며, 비활성 공 만료 뒤 같은 serial은 다음 일반 상승 공에서 재발동하지 않음
- 궤도를 보스 코앞의 도달 불가 조건으로 바꾸면 매 프레임 재검증이 활성 latch 해제
- 주니어는 실제 serial을 발행/소비하되 전용 확률 `0`으로 strict no-op
- 확률 `1.0`: 실제 충돌 판정에서 도달 가능한 `7/7` 모두 미스, clamp 표본 `3` 포함
- read-failure 적용 뒤 대시 후보 `predicted_x`가 실패 오프셋을 따른 프레임 `11`
- 신규 smoke 및 기존 킥/빙혼비격 앵커 smoke: GREEN

신규 smoke는 CI와 pre-push focused 목록의 같은 위치에 등록해 `309 → 310`으로 맞췄다.

## 검증

- focused production smokes: GREEN
- touched GDScript warning scan: GREEN, 경고 없음
- agent harness / CI-pre-push lockstep: GREEN
- headless load: 새 격리 캐시에 같은 해시의 두 폰트 `.fontdata`가 없어 최초 환경 RED; 원본 폰트와 `.import` sidecar SHA-256 일치를 확인하고 해당 task-local cache 파일만 보충한 뒤 GREEN
- `git diff --check`: GREEN
- 화면/UI/자산 변경이 없으므로 windowed 시각 승인은 대상 아님
