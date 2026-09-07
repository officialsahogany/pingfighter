# 지시문 불씨 배치 1 rev1 — 착지 검수 결함 3건 + 배치 2 통합 배선 + 코덱스 리뷰 필수 보완 3건 (Codex)

발행: 관제탑 2026-09-07. 대상: `codex/ember-run-life-rules-20260907` tip `c14b40e36`(기준 1bf183cbc). 관제탑 검수(나이틀리 클린 스냅샷에 HEAD 드리프트 +
후보 오버레이, 씰 31종 + 접촉 .gd 92 경고 0) 결과 **26 GREEN / RED 5** 중 2건(`tower_ascent_rest_node_smoke`, `tower_reward_pick_upgrade_rework_smoke`)은 기준 HEAD
에서도 동일 재현(선재)이고, **3건은 후보 결함** 이다. 같은 브랜치 위에 rev1 커밋으로 고쳐 보고한다. 본 트리 편집·통합·푸시 금지.
현재 본 트리 HEAD 는 `9a2e1c9bd`(C rev1 `60f54f491` 포함). 기준은 유지해도 되나 아래 2번은 C rev1 이 바꾼 씰과 얽히므로 **HEAD 를 브랜치에 병합하거나 최소한
`tower_ascent_vertical_slice_smoke.gd` 는 HEAD 본을 기준으로** 고친다.

## 결함 1 — `is_match_won()` 게이트 없는 호출이 테스트 페이크에서 런타임 오류
- `battle_scene_match_flow_driver.gd:226, :385, :494` 가 `scoreboard_state.is_match_won()` 를 `has_method` 없이 호출. 후보 자신의
  `tests/victory_highlight_replay_smoke.gd` `FakeScoreboard`(:71) 에 메서드가 없어 `_try_start_victory_loot_phase:494` 에서 "Nonexistent function" → RED
  (README 는 `FakeScoreState` 만 보완했다). HEAD 의 `tests/tower_ascent_vertical_slice_smoke.gd` `FakeScoreboard`(:118, C rev1) 도 같은 이유로 RED.
- 수리: 생산 경로는 그대로 두고(스코어보드 상태는 항상 메서드를 가진다) **테스트 페이크에 `is_match_won()`(과 필요 시 `get_win_goal()`) 추가**.
  `rg "class Fake.*Score" godot/tests` 로 스코어보드/점수 페이크 전수를 훑어 같은 누락을 한 번에 닫는다. 생산 코드에 `has_method` 게이트를 추가해 숨기지 않는다.

## 결함 2 — `export_economy()` 확장으로 `tower_ascent_run_state_smoke` 정확 등식 RED
- 후보가 `export_economy()` 에 불씨 필드 9개를 추가했는데 씰(:28-36 "run economy must clamp negative inputs without inventing another currency")은 미갱신.
- 수리: 씰을 갱신하되 의도를 유지한다 — 금화/무혼/보석/기원 키는 정확 등식, 불씨 키는 **기본값(7/7·빈 이력·0)** 을 명시 단언. "새 통화를 지어내지 않는다"는
  기존 단언은 불씨 키를 허용 목록에 넣은 형태로 남긴다.

## 결함 3 — 배치 2 통합 배선 누락(드로우 deps)
- 배치 2(`claude/ember-round-presentation-20260907` @ 0871ec0b5)는 `deps.get("ember_run_life_state")` 로 드로우 deps 에서 읽는다(`battle_playfield_overlay_drawer.gd`
  → `EmberRoundPresentation.draw_overlay(canvas, w, h, draw_context, draw_deps)`). 배치 1 은 `battle_draw_scene_context.gd` 의 두 빌더(:57 부근, :115 부근)에
  `"ember_run_life_state": _get_instance(registry, "ember_run_life_state")` 를 넣지 않았다 → 두 배치를 합쳐도 연출이 조용히 draw 0.
- 수리: 두 빌더에 키 추가. 그 빌더의 `get_instance` 키가 프리웜 키 목록과 1:1 이어야 하는 씰이 있으면(`battle_scene_update_prewarm_plan` 의 draw/effects 키 세트,
  `stutter_b_boot_warmup_smoke`) 목록도 동반(GRT-042, 41619c086 회귀 교훈). 씰: 실제 `battle_draw_scene_context` 빌더 결과에 키가 존재·비null(불씨 모드)임을 단언.
- 계약 확정(배치 2 회신 반영): 정산 이력 API 이름은 `get_ember_history()` 로 고정. 0 도달 홀드 상한 900ms 유지(배치 2 는 총 880ms 로 맞춤).

## 함께 처리
- README 의 "F 수정5·R1 착지 뒤" 조건: 관제탑이 착지 순서를 결정한다. rev1 은 순서와 무관하게 준비하되, HEAD 를 병합했다면 `battle_scene_match_event_driver.gd:350`
  reset 순서 근처의 승리 후처리 헝크를 다시 대조해 보고.
- 본 트리 워킹 3-way 에서 충돌이 나는 4파일(`battle_loading_screen_renderer.gd`, `loading_cameo_catalog.gd` — 타 세션 `tip_grip_style` WIP 와 인자 목록 겹침,
  `tower_ascent_flow_renderer.gd` 픽업 비주얼 WIP, `tests/match_flow_driver_smoke.gd` — WIP 가 `FakeTowerScoreboardState` 141줄 삭제)은 관제탑이 착지 때 푼다. 후보는
  변경 최소화만: 로딩 팁/카메오 인자 추가는 **키워드 사전 인자 1개** 로 바꿔 위치 인자 충돌을 피할 수 있으면 그렇게.
- 신규 .gd 의 `.uid` 형제 파일이 없으면 에디터 포커스 재임포트로 생성해 함께 커밋(헤드리스는 생성하지 않음).

## 코덱스 착지 전 리뷰(9/8, `docs/ember_run_life_codex_review_handoff.md`) 필수 보완 — 관제탑 채택
판정 "착지 보류". 동의 4건(판정 일원화·층 전환 이력+단조 층값·승자의 여유 예약·컨티뉴 차단)은 그대로.

### 4. [P1] 저장 스모크 회귀 2건 + 전체 FlowOwner 스냅샷 왕복
- `tests/tower_ascent_snapshot_recovery_smoke.gd:164`, `tests/tower_event_combat_lifecycle_smoke.gd:247` — 기준 PASS / 후보 기본값(불씨 on) FAIL / 플래그 off PASS.
  둘 다 CI 등록 씰. 원인은 보석 컨티뉴 기대. **기존 단언은 플래그 off 픽스처로 보존하고 불씨 on 레그를 추가**한다(단언 삭제 금지).
- 신규 `ember_run_life_rules_smoke.gd:303/322` 는 RunState 만 복원한다. **지도 전환·노드 모달·정산·이벤트 전투** 네 경계 각각에서
  `export_persistable_snapshot → 새 FlowOwner.restore_snapshot → 진행 재개` 를 검증: 현재치·최대치·게임플레이 층값·층 전환 지급 이력·카드 구매 횟수/이력 유지,
  층 +2 재지급 없음. ROUTE_AIM 스냅샷은 저장 불가 경계이므로 대상이 아니다.

### 5. [P2] 2불씨 보스의 페이즈 종료 정책
- 환산은 맞다(2불씨: 기존 임계 3 = 첫 득점, 4/6/7 = 종료 득점). 그러나 `stage2_arachne_boss_state.gd:226` 은 종료 득점에도 `rage_pending` 을 예약하고
  `stage4_ponk_runtime_coordinator.gd:121` 은 종료 여부를 전달하지 않는다. **정책 확정: 종료 득점(승리 확정 득점)에서는 새 페이즈 예약·실행 금지.**
  보스별 표(README GRT-053 절)에 "종료 우선 / 예약 허용 여부" 열을 추가하고 소비자에 반영. 수치 재튜닝은 계속 보류.
- 씰: 2불씨 보스에서 마지막 득점 → 결과 화면 → 다음 전투까지 pending 페이즈·FX 정리 검증(현재는 3불씨 퐁크 맵·아카무만, `ember_run_life_rules_smoke.gd:220`).

### 6. HEAD 병합 (R1 착지됨, F 수정5 미착지)
- 본 트리 HEAD `b1aa3b84a`: **R1 은 착지**(`e0eeeba2a` 지도 생성 7단계 분할·청사진 캐시, `58f9d9568` 도구), **F 수정5(`dad7875e8`)는 미착지**. 후보 경로와 HEAD 드리프트
  8건: `tower_ascent_map_generator.gd`·`tower_reward_pick_state.gd`·`tower_ascent_flow_renderer.gd`·`tower_ascent_flow_map_progress.gd`·CI·pre-push·원장·아키텍처.
- rev1 은 **HEAD 를 브랜치에 병합한 뒤** 작업한다(`git merge` 는 격리 브랜치 안에서만; reset/checkout 금지). `seed_node_embers()`(`map_generator.gd:242`)는
  **R1 realm 분리 후, 청사진 캐시 공개 전** 으로 이관하고, R1 캐시 입력(`:72`)에 불씨 플래그를 넣어 on/off 결과 혼용을 막는다. 캐시 반환 때마다 재배정 금지
  (노드 `boss_ember` 는 생성 시 1회 고정).
- F 수정5 와의 충돌은 `godot/tools/run_stutter_f_probe.ps1` 한 곳: rev1 은 `-SamplesOnly` 와 `--ember-rules` 옵션이 **둘 다 살아남는 형태** 로 인자 처리를 정리하고
  레인 검사 중복을 없앤다(F 수정5 착지 시 관제탑이 3-way). driver 의 round restart 헝크와 불씨 승리 질의 3헝크는 직접 충돌 없음 확인됨.
- 병합 후 재검: 3:4 승리 → 보상 카드 → 다음 전투, 층 +2, 지도 불씨 고정, R1 게이트(지도 생성·청사진 캐시 씰)와 CI/pre-push 락스텝.

## 보고
결함 3건 + 보완 3건의 씰 라인(정/역), 페이크 전수 목록, 프리웜 키 동등 씰 라인, 네 저장 경계 왕복 라인, 보스별 종료 정책 표, R1 병합 후 게이트, rev1 tip SHA·접촉 경로.
선재 RED 2건은 그대로 분리 기록.
