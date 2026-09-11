# 2026-09-11 프레임 비용 회귀 수리 — 불씨 상시 줄 · 자동저장 전투 체크포인트

관제탑: `bosspong-c4`. 발행 2026-09-11.
두 절은 서로 다른 파일을 고치므로 **동시에 진행해도 충돌하지 않는다.** 각 절의 소유 세션이 맡는다.

## 무슨 일이 있었나

사용자 실플레이 대조에서 같은 조건(스매셔 · 수호령 없음 · 1~3층)의 더블링이
**5.11% 에서 27.68% 로 다섯 배** 올랐다. 어제 로그와 오늘 로그를 창 단위로 분류해
라벨별 평균을 비교한 결과다.

| 라벨 | 어제 | 오늘 | 증가 |
|---|---:|---:|---:|
| `physics.score_event.match_flow_driver` | 0.264 | 1.437ms | **+1.17** |
| `physics.score_event.match_flow.controller` | 0.149 | 1.260ms | **+1.11** |
| `stage1.pillar.total` | 0.286 | 0.900ms | +0.61 |
| `stage1.pillar.hud_scene` | 0.242 | 0.769ms | +0.53 |
| `stage1.pillar.post_active_hud` | 0.185 | 0.517ms | +0.33 |
| `physics.update_driver.flow_update` | 2.823 | 3.359ms | +0.54 |
| `draw.shell.total` | 6.319 | 6.882ms | +0.56 |

증거 로그는 `D:/tmp/live_play_20260910_loadout/` 의 `run4_s5.log`(어제)와
`run6_postfix.log`(오늘)다. 비교 도구는 같은 폴더의 `label_cost.py` 다.

같은 날 배치 M4 가 수호령 상시 비용에서 0.5ms 를 깎았는데 이 둘이 1.7ms 를 도로 얹었다.

**두 기능 다 기능 씰·경고 스캔·headless load 를 통과했다.** 게이트에 프레임 비용 축이 없어서다.
그 구멍은 배치 P1 이 따로 막는다. 이 문서는 이미 난 회귀를 되돌리는 것이 목적이다.

## 절 1 — 불씨 상단 상시 줄 (`6feda4fe5`)

**지점.** `godot/scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd:558` 이
매 그리기마다 `_build_ember_hud_context(registry)` 를 호출해 컨텍스트를 만들고 병합한다.
그 안에서 `ember_score_display.cached_projection(registry, score)` 를 탄다.

**등재된 함정.** `GRT-043` 이 정확히 이 형태를 경고한다 — 비용 = 단가 × 유병률이며,
가시성 게이트를 넓히면 per-frame 비용을 재평가해야 한다.

**수리 방향.**
- 불씨 컨텍스트를 매 프레임 만들지 말고 **점수가 바뀔 때만 갱신해 캐시**하라.
- 정상 상태에서 픽셀이 불변인 부분은 **리테인드 자식 CanvasItem 으로 빼고 상태 키로 게이팅**하라.
- 표시 자체를 없애라는 것이 아니다. 사용자가 요청한 기능이므로 **보이는 결과는 동일해야 한다.**

**검증.** 수리 전후로 `stage1.pillar.hud_scene` · `stage1.pillar.total` ·
`stage1.pillar.post_active_hud` 를 같은 라벨로 재서 보고하라. 표시가 동일한지 실창 캡처로 확인하라.

## 절 2 — 자동저장 전투 체크포인트 (S5)

**지점.** 체크포인트 게이트가 득점 경로에 있다.
`godot/scripts/core/battle_scene_match_event_driver.gd` (226, 297~299, 382~383행 부근)와
`godot/scripts/hud/scoreboard_state.gd` (148~149행, `combat_checkpoint_gate.filter_result`).

**증상.** 득점 처리가 0.264 에서 1.437ms 로 다섯 배 이상 비싸졌다. 득점은 자주 일어나고,
득점 프레임에 1.2ms 가 얹히면 그 프레임이 그대로 더블링으로 잡힌다.

**수리 방향.**
- **직렬화와 디스크 쓰기를 득점 프레임 밖으로** 미뤄라. 득점 시점에는 스칼라 기록만 남긴다.
- 이미 비동기 워커가 있으니 **요청 발행 자체도 프레임 밖으로** 뺄 수 있는지 보라.
- 저장 기능을 없애라는 것이 아니다. **저장은 그대로 일어나야 하고** 비용만 프레임에서 걷어낸다.
- 기존 계약을 깨지 마라. 저장 실패 시 다음 서브를 잠그는 동작과 세대 barrier 는 유지한다.

**검증.** 수리 전후로 `physics.score_event.match_flow_driver` 와
`physics.score_event.match_flow.controller` 를 같은 라벨로 재서 보고하라.
저장이 여전히 일어나고 복원이 되는지 기존 씰로 확인하라.

## 공통

- 격리 브랜치로 작업하고 **본 트리는 편집하지 마라.** 착지는 관제탑이 한다.
- 게이트는 접촉 파일 경고 스캔, headless load, 관련 씰, `git diff --check` 다.
- 프레임 비용 재측정에 레인이 필요하면 **먼저 관제탑에 알려라.** 시점은 관제탑이 잡는다.
- 지표 정의와 창 분류는 배치 M1 이 확정한 것을 그대로 쓴다. 새로 만들지 마라.
- 단일 레그 수치를 확정값으로 쓰지 마라. 관측된 레그 간 편차가 0.424ms 다.
