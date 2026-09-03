# 지시문 — 노드 경로 공 발사: 하단 wrap **무제한** (W6 부활 · AD-2 제거)

발행: 2026-09-03 관제탑. 격리 브랜치에서 작업하라. 본 트리 편집·통합·푸시 금지.
보고 후 대기.

## 판정 이력 (중요 — 이 순서를 뒤집지 마라)

1. 2026-08-25 지시문 W6 — 피드백6 원문 4항. 공이 아래로 빠지면 같은 x 로
   천장 재진입. `docs/feedback7_route_aim_ball_wrap_codex_handoff.md`
2. 2026-08-26 W6-확정 B안 — wrap + 비행 예산 6초 + 회수 예고. 미구현으로 남음.
   `docs/feedback7_route_aim_ball_wrap_decision_codex_handoff.md`
3. 2026-09-01 피드백17 AD-2 — 피드백17 원문 16항. 후방 이탈 시 랜덤 노드 선택.
   착지 완료. `docs/feedback17_ad_leftovers_codex_handoff.md`
4. 2026-09-03 건의문서 전수 감사에서 1·3이 충돌함을 확인.
5. **2026-09-03 사용자 최종 확정 — 아래가 유일한 유효 사양이다.**
   - wrap 을 **채택**한다.
   - AD-2(랜덤 노드 자동 선택)를 **제거**한다.
   - 비행 예산·자동 회수는 **두지 않는다**(B안의 6초 예산 폐기). **무제한**이다.

## 확정 사양

> 공이 하단으로 빠지면 같은 x 에서 천장으로 재진입해 계속 흐른다.
> 라운드는 **오직 노드 아이콘 명중으로만** 끝난다. 시간 제한도, 자동 선택도 없다.

의도: 화면 아래위가 이어진 느낌. 패들을 놓쳐도 흐름이 끊기지 않고, 플레이어는
다음 하강에서 패들로 각도를 다시 만들 수 있다.

## 계약

### C1. 하단 wrap (라이브 경로)

`godot/scripts/tower_ascent/tower_ascent_route_serve_runtime.gd:443-448`
현재 `"boss_scored"` 분기가 `finish_selection()` + `STATUS_BACK_EXIT` 를 반환한다.
이를 wrap 으로 대체한다.

- `current.y = BattleSceneConfig.HEIGHT` 를 넘은 프레임에서 `current.y` 를
  `_ball_radius()` 로 재배치한다.
- **x 는 건드리지 마라.** 이탈 지점의 x 를 그대로 쓴다.
- **속도 벡터를 그대로 보존한다.** `velocity.y` 반전 금지, 재정규화 금지,
  감속·가속 금지. 바로 위 `"player_scored"`(천장 반사, :435-442)를 복사하지 마라 —
  그쪽은 반사라서 `absf` + `_normalize_route_bounce_velocity` 를 쓴다. wrap 은 반사가
  아니다.
- `STATUS_FLIGHT` 를 반환한다. `finish_selection()` 을 부르지 마라.
- 벽 타격 SFX(`_play_route_wall_hit`)를 **재생하지 마라.** 아무것도 안 부딪혔다.
  전용 wrap 큐 사운드는 이번 범위 밖이다.

### C2. 픽스처 경로 락스텝

`같은 파일:487-490` 의 `if _fixture_ball_position.y > BattleSceneConfig.HEIGHT:`
분기도 **동일 규칙으로** 바꾼다. 두 경로 중 하나만 고치면 씰이 생산 궤적을 조용히
안 덮는다(이 저장소의 2경로 트랩). 라이브와 픽스처가 같은 헬퍼를 소비하게 만들어라.

### C3. 천장·좌우벽·패들은 그대로

- 천장 반사(:435-442), 좌우벽 반사(:400-411), 패들 반사(:412-433)는 손대지 마라.
- 하단만 wrap 이다.

### C4. AD-2 제거

아래를 전부 제거한다. 죽은 코드로 남기지 마라.

- `tower_ascent_route_back_exit_policy.gd` — 파일 전체가 사문화된다.
- `tower_ascent_flow_map_progress.gd:4` 의 preload
- `tower_ascent_flow_map_progress.gd:645-646` 의 `STATUS_BACK_EXIT` 분기
- `tower_ascent_flow_map_progress.gd:649` `_select_route_target_after_back_exit()`
- `tower_ascent_route_serve_runtime.gd:24` `const STATUS_BACK_EXIT`
  — 상수까지 지워서 남은 소비자가 컴파일 단계에서 드러나게 하라.
- 후방 이탈 관련 플레이어 문구가 로컬라이제이션에 있으면 7언어 전부 제거.

### C5. 픽업 재획득 금지 확인

wrap 으로 같은 필드를 여러 번 지나므로 무혼·금화 픽업이 재획득되지 않는지
확인하라. `_find_hit_pickup_ids` 소비 처리가 이미 1회성이면 그 사실을 근거와 함께
보고하고, 아니면 1회성으로 만들어라.

## 조사 후 보고 (구현 전)

`_normalize_route_bounce_velocity`(:621-626)는 속도 **크기만** 고정하고
최소 수평 성분 클램프가 없다. 따라서 vx 가 0 에 가까운 궤적은 노드가 없는 세로
통로를 영원히 돌 수 있다.

완화 수단이 이미 둘 있다.
- 플레이어 패들이 접촉 비율로 각도를 바꿀 수 있다(:412-433).
- 바람이 매 프레임 vx 를 누적시킨다(:378-382, 발생 확률 40%).

**측정해서 보고하라.** 바람 없음 + 플레이어 무개입 조건에서 수직 고착이 실제로
발생하는지, 발생한다면 몇 초 만에 벗어나는지. 최소 |vx| 클램프가 필요하다는 결론이
나오면 수치를 제안만 하고 **구현 전에 중단 보고**하라. 사용자 확정 사항이다.

## 씰

신설:
1. **wrap 연속성** — 하단 이탈 프레임에서 x 보존, y == 반지름, 속도 벡터 동일,
   상태 == `STATUS_FLIGHT`. 라이브·픽스처 양쪽.
2. **종료 단일 경로** — 노드 명중(`STATUS_HIT`) 외에 라운드를 끝내는 경로가
   없음을 단언. N 프레임 무개입 비행이 계속 `STATUS_FLIGHT` 인 레그 포함.
3. **RNG 불소비** — 후방 이탈 노드 선택 RNG 가 사라졌으므로 이 경로에서
   게임플레이 RNG 가 돌지 않음을 차분 시드로 단언.
4. **역방향 RED** — wrap 을 끄면 1·2 가 실패해야 한다. 공허 GREEN 금지.

갱신·제거:
- `tests/tower_ascent_route_serve_smoke.gd:1072, 1088, 1915-1917, 1932, 1981`
  — 구 계약 단언("a bottom-out behind the player must emit the rear-exit boundary")
  이 살아 있다. 지우지 말고 **wrap 단언으로 교체**하라.
- `tests/tower_route_wind_and_pickup_smoke.gd:183, 918-939`
- `tests/feedback17_ad_leftovers_smoke.gd:20, 38-40, 148, 233, 263`
  — AD-2 씰 전량. AD-1(검은 박스 제거) 레그는 살려라.

CI 락스텝 목록을 함께 갱신하라. 스모크 파일을 지우면 등재 목록도 같이 지워야 한다.

## 검증 게이트

1. 포커스 스모크 + 역방향 RED. 래퍼 종료 코드와 종단 라인을 근거로 제시하라.
2. `godot/` 에서 `./tools/run_headless_load_check.ps1`
3. `.gd` 편집 후 `./tools/run_warning_scan.ps1 -Paths` 로 접촉 파일 증명
4. `git diff --check`
5. **실창 확인** — 노드 경로 화면에서 공을 일부러 흘려보내 천장 재진입을
   눈으로 확인하고 캡처를 첨부하라. 구조 GREEN 은 픽셀 증명이 아니다.

## 금지

- 비행 예산·타임아웃·자동 회수 신설 금지. `TEMP_ROUTE_AIM_FLIGHT_BUDGET_SEC`
  같은 상수를 만들지 마라.
- 랜덤·최근접 노드 자동 선택 부활 금지.
- wrap 시 속도 재정규화·감속·각도 보정 금지(최소 |vx| 클램프는 위 보고 후 별건).
- 본 트리 편집·푸시·통합 금지.
