# 지시문 불씨 배치 3 — 전광판을 불씨 잔량 표시로 + 전투 좌상단 재화 HUD 에 불씨 추가 (Codex)

발행: 관제탑 2026-09-08. 사용자 실플레이 확인(9/8)에서 **기획과 다른 부분 2건**이 나왔다. 배치 1 `7241b944a`(규칙)·배치 2 `23d60619d`(표현) 착지 위에 얹는다.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/ember-scoreboard-currency-20260908`. **금지**: 본 트리 편집·통합·푸시. 자기 브랜치 커밋 후 보고(미검증이어도 커밋).
레인 가드 준수(차단된 씰만 재실행). 새 아트·새 서사 금지.

## 배경 — 관제탑 오독
기획서 3절의 "스코어보드: 현행 LED 유지"를 관제탑이 **"LED 는 라운드 득점을 그대로 누적 표시"** 로 옮겨 적었다. 사용자 원안은 **전광판 틀(LED 크롬)은 그대로 쓰되
표시값을 양쪽 불씨 잔량으로 바꾸는 것**이다. 기획서 3절·7절을 이 지시문 기준으로 정정한다(문서 수정도 이 배치에 포함).

## A. 전광판 = 양쪽 불씨 잔량 (감소 표시)
- 현행: `scoreboard_state.player_points/boss_points` 가 라운드 득점(0→목표)으로 올라간다. `match_score_event_controller.gd:246-258` 이 `scoreboard_state.start(
  player_score, boss_score, ...)` 로 밀어 넣는다.
- 변경(불씨 모드에서만): **왼쪽 = 플레이어 잔여 불씨, 오른쪽 = 보스 잔여 불씨.** 값은
  - 왼쪽 `player_ember_remaining = get_loss_goal() − boss_score`(= 진입 시 내 불씨 − 이번 전투 실점),
  - 오른쪽 `boss_ember_remaining = get_win_goal() − player_score`(= 보스 불씨 − 이번 전투 내 득점).
  이미 `ember_run_life_state.player_current/boss_current` 가 같은 값을 투영하므로 **그 소유자를 정본으로 삼고**, 전광판은 투영을 읽는다(두 벌 계산 금지).
  예: 내 7·보스 3 → `7 : 3`. 내가 라운드 패배 → `6 : 3`. 내가 라운드 승리 → `6 : 2`. 어느 쪽이든 0 이 되면 그 전투 종료.
- 7점제(플래그 off·온라인·연습·F5 직접 진입)는 **현행 누적 표시 그대로**. 분기는 `is_ember_mode()` 질의 한 곳에서.
- 자릿수: 플레이어 최대 12 라 두 자리가 필요하다. 기존 듀스 목표 10 표시 경로가 있으므로 두 자리 렌더는 있으나, **12 까지 잘림·겹침 없이** 나오는지 LED 자리폭·미니 전광판
  둘 다 확인(760×750 과 2020×1246).
- 파생 표시 정정(전부 불씨 모드 기준):
  - 매치포인트/위기 강조 = **상대 잔여 1**(내 위기 = 내 잔여 1). 기존 "목표−1점" 로직 대신 잔량 1 로.
  - `is_last_ember_both()`(양쪽 1) → 기존 연장전 배너·미니 듀스 불꽃(배치 2 가 "마지막 불씨!" 로 재사용) 트리거는 그대로 유지.
  - 승리 인장(`scoreboard_overlay_score_panel_renderer` `_draw_victory_seal`, "승"/"득")과 결과 화면(`stage_clear_result_*`, `defeat_settlement_screen`)에 노출되는
    숫자도 잔량 기준으로. "7:4" 같은 누적 표기가 남지 않게 한다.
  - `battle_playfield_ball_drawer`·`battle_draw_actor_result_context`·`battle_result_prewarm_frame_coordinator` 등 `get_player_points()/get_boss_points()` 소비자 10파일을
    전수 훑어 **"점수 대소" 의미로 쓰는 곳과 "표시" 로 쓰는 곳을 구분**한다. 승패 판정은 이미 `is_match_won()/is_player_defeated()` 로 갔으니 표시만 바꾼다.
- 배치 2 의 라운드 종료 연출(좌우 불씨 아이콘 + 꺼짐 애니메이션)은 **그대로 유지**한다. 전광판은 숫자, 연출은 애니메이션으로 역할이 갈린다.

## B. 전투 좌상단 재화 HUD 에 불씨 추가
- 현행: `stage1_pillar_ui_renderer.build_currency_hud_layout :339` 가 금화(`gold_hud_amount`)와 무혼(`tower_muhon_hud_amount`, `tower_muhon_hud_visible`) 두 칸을 만든다.
- 변경: **세 번째 칸 = 현재 보유 불씨.** 표기 `현재/최대`(예: `7/9`) 또는 아이콘 + 현재치 — 두 칸과 같은 자간·스케일 규칙을 따르고, 좁은 폭에서 기존 두 칸이 밀리거나 겹치지 않게
  `_build_currency_hud_item_size` 계열 축소 규칙을 그대로 태운다. 표시 조건은 **불씨 모드에서만**(7점제에서는 칸 자체가 없어 기존 레이아웃 바이트 동일).
- 아이콘은 배치 2 의 `EmberPresentationTextureCache`(푸른 도깨비불)를 `has_method` 게이트로 재사용한다. 새 비트맵 생성 금지. 캐시 미프리웜이면 숫자만.
- 값은 `ember_run_life_state.player_current/player_max`(없으면 런 상태 `get_ember()/get_ember_max()`). 라이브 동기화는 기존 금화 HUD 와 같은 경로
  (`tower_battle_gold_hud_live_sync_smoke` 가 지키는 계약)를 따른다.

## 씰
- 신규 또는 기존 확장: (a) 불씨 모드에서 전광판 좌/우 값이 `player_current/boss_current` 와 매 프레임 일치, 라운드 패배 → 왼쪽만 −1, 승리 → 오른쪽만 −1
  (b) 플래그 off 에서 기존 누적 표시·듀스 사다리 씰 전부 무변경 통과 (c) 12 까지 두 자리 렌더 폭 안, 미니 전광판 동일 (d) 매치포인트 강조 = 잔량 1
  (e) 결과·정산 화면 숫자가 잔량 (f) 좌상단 HUD 세 칸 레이아웃(불씨 모드 on/off), 좁은 폭 축소, 아이콘 부재 폴백 (g) `get_player_points` 소비자 전수 표.
  역방향: 전광판을 누적 값으로 되돌리면 (a) RED, 좌상단 칸 제거하면 (f) RED.
- 기존 씰 회귀: `ingame_gold_hud_smoke`, `tower_battle_gold_hud_live_sync_smoke`, `tower_currency_display_term_ban_smoke`, `scoreboard_*_smoke` 전부.
- CI/pre-push 등재는 신규 씰이 생길 때만(락스텝).

## QA
- 실창 Vulkan 캡처(760×750·2020×1246): 전투 시작 `7:3`, 내가 한 번 진 뒤 `6:3`, 내가 한 번 이긴 뒤 `6:2`, 마지막 불씨(1:1) 배너, 좌상단 세 칸(금화·무혼·불씨),
  두 자리(12) 표시, 7점제 플래그 off 회귀 1장.
- 표준 게이트: 접촉 .gd 경고 스캔, headless load, diff --check.

## 문서
기획서 `docs/ember_run_life_design.md` 3절 스코어보드 행과 7절을 **"전광판 = 양쪽 불씨 잔량(감소), 라운드 연출은 배치 2 유지"** 로 정정하고, 5절 아래에 좌상단 재화 HUD 항목을 추가한다.

## 범위 밖
불씨 규칙·수치(배치 1), 라운드 종료 연출 자체(배치 2), 지도 상단·노드 배지(배치 2), 새 아이콘 아트, 밸런스 조정.

## 보고
씰 라인(정/역), `get_player_points` 소비자 전수 표(표시 vs 판정), 캡처 7장, 두 자리 렌더 실측, 브랜치 tip SHA·접촉 경로.

## 작업 트리 — 신규 생성 금지, 종료된 트리 재사용 (관제탑 지정 2026-09-08)
디스크 여유가 D: 37GiB 라 저장공간 가드(생성 20.2GiB + 잔여 80GiB)가 신규 격리 트리 생성을 막는다. 아래 트리를 **재사용**한다. 재사용은 생성이 아니므로 가드 대상이 아니고,
12GiB 짜리 임포트 캐시가 이미 데워져 있어 새 트리의 캐시 시딩(1시간+)도 건너뛴다.

- 경로: `D:/codex_tmp/bosspong_fb23_perf_r1_91f719e5e`
- 상태(관제탑 실측 9/8): 작업 종료(FB23 R1 은 본 트리 `e0eeeba2a` 로 착지 완료), dirty 0, 24시간 내 쓰기 0, 미추적 91건은 **전부 `.import`/`.uid` 생성물**(소스 0건).
  기존 브랜치 `codex/fb23-perf-r1-91f719e5e-20260907`(tip `9fbdb1a3b`)는 그대로 보존되므로 커밋 손실이 없다.

절차:
1. 본 트리에서 잠금 해제 — `git -C D:/main/bosspong worktree unlock D:/codex_tmp/bosspong_fb23_perf_r1_91f719e5e` (잠금 사유 문자열은 종료된 세션이 남긴 잔여물이다).
2. 재사용 트리 안에서 새 브랜치 — `git -C D:/codex_tmp/bosspong_fb23_perf_r1_91f719e5e switch -c codex/ember-scoreboard-currency-20260908 5144e98a4`.
   기준 HEAD 는 `4e0caf884` 가 아니라 **현재 본 트리 HEAD `5144e98a4`** 다.
3. 미추적 `.import`/`.uid` 91건은 **지우지 말고 그대로 둔다**(임포트 캐시). `git clean` 금지.
4. 이후는 지시문 본문대로. 본 트리 편집·통합·푸시 금지는 그대로다.
