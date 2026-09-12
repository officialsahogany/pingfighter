# 지시문 불씨 전광판 배치 7-B — 최종 승리: 적 불씨가 1개씩 빠져나와 무혼으로 나열되고, 1개씩 필러 무혼 HUD 로 귀속되며 숫자가 실시간 증가 (Claude 절차 레인)

발행: 관제탑 2026-09-12. 선행 = fb24-E `3fde0dd26`(승리 시 보스 불씨 → 무혼 수렴 `ember_victory_fx_host.gd`) · 무혼 보옥 `f1b8c9a65`+`4fc6ff0de` · 배치 6/v3 `8d93c0ea0`/`510543c37`(불씨 나열 전광판) ·
`5d6d275ca`(소멸 효과음 process 경로).
사용자 요청(9/12, 레퍼런스 그림 첨부): (1) **무혼을 "+3" 숫자 대신 개수만큼 구슬로 각각 표시**하고, (1-b) **적의 불씨가 1개씩 딸려 나와 무혼으로 변환되어 왼쪽부터 차례로 나열**된 뒤,
**다시 1개부터 차례대로 왼쪽 필러 배경 상단의 플레이어 무혼 HUD 에 하나씩 추가**되고, **하나 추가될 때마다 약간의 영롱한 빛이 뿜어져 나오며 무혼 숫자가 실시간으로 증가**한다.
짝 배치 = 7-A(`docs/ember_scoreboard_single_window_codex_handoff.md`, 두루마리 창을 가운데 1개로 — 크롬 v2, Codex). 병행 작업, 착지는 관제탑.
기준 HEAD: 발행 커밋의 부모(`5b3a6ebf7` 이후 최신 HEAD). 브랜치 신규 `claude/ember-victory-muhon-row-20260912`.
워크트리는 **새로 만들지 말고 착지 끝난 트리를 재사용**한다: `C:/codex_gate_trees/fb24_e_fx_20260911`
(`claude/fb24-e-fx-20260911` 은 `3fde0dd26` 으로 착지 완료 · `.godot/imported` 5,085 · 추적 M 367건은 전부 LFS 유령 M(폰트·BGM, 건드리지 말 것) · Godot 미점유, 관제탑 9/12 실측).
그 트리에서 `git switch -c claude/ember-victory-muhon-row-20260912 <기준 HEAD>` 후 작업. switch 가 LFS 유령 M 경로 때문에 거부되면 **discard 금지**, 막힌 경로를 보고. 트리당 Godot 1개.
★ 그 트리 tip 이후 `godot/assets`·`godot/shaders` 변경 경로의 `.import` `dest_files` 를 뽑아 본 트리 `D:/main/bosspong/godot/.godot/imported` 에서 **해당 md5 파일만 robocopy** 로 시딩한다
(에디터가 열려 있으니 본 트리 headless `--import` 금지). 씰·헤드리스 로드는 시딩 없이 먼저 돌려도 된다.
**금지**: 본 트리(`D:/main/bosspong`) 편집·통합·푸시. 자기 브랜치에 **커밋** 후 tip SHA 보고. 레인 플래그(`D:/tmp/stutter_audit_0902/LANE_BUSY.flag`) 있으면 Godot 게이트 대기.
서사·대사·새 문구 신설 금지. **새 비트맵·새 효과음 금지**(절차 조각·기존 베이크·기존 큐만). 이 배치는 Claude 절차 레인이다.

## 레퍼런스 그림(사용자 첨부, 파일 없음 — 말로 고정)

최종 승리 두루마리("제 5합 종료", 세린 / 각시탈, 하단 "불씨" / "보스 불씨 0"). 종이 가운데 **창 하나**(7-A) 안에 **보라 무혼 보옥 3개가 한 줄로 나열**되어 있다 — 각 보옥은 지름이 창 높이의 약 40%,
보옥마다 연보라·분홍의 부드러운 헤일로(종이 위 색 안개, 흰빛 아님)를 두르고, 보옥 사이에 작은 금빛 매듭 장식. **"+3" 같은 숫자는 없다** — 개수가 곧 표시다.
(관제탑 보충) 창 바깥선 비율(두루마리 텍스처 rect 기준, 7-A 실측 전 잠정): x 0.25~0.75, y 0.30~0.68.

## 현재 상태 (기준 HEAD, 관제탑 실측)

- 시작: `battle_scene_match_flow_driver.gd:430-460 _try_start_victory_margin_transform` → 경제 `apply_victory_margin_reward` 가 **이미 무혼을 가산**하고 `record.boss_ember_total`(=`_ember_battle_state.boss_max`) 을 돌려주면
  `scoreboard_state.start_ember_victory_transform(registry, reward, finish_callback)`(:269-292; `count == amount == win_goal` 일 때만) 이 `_ember_victory_fx.begin(count)` 를 부르고
  전광판을 최종 정착 프레임(`timer = SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION`)으로 다시 켠다.
- 진행: `scoreboard_state.update_victory_margin_transform(delta)`(:305-316) 가 `_victory_margin_elapsed` 를 `EmberVictoryFxHost.TOTAL`(2.4) 까지 올리며 `_ember_victory_fx.sample(elapsed, delta)`,
  `CONVERGE_START`(1.7) 에 `_play_victory_margin_reward_audio_once()`, `TOTAL` 에 `_finish_victory_margin_transform_once()`. 스킵 입력 `handle_victory_margin_input`(:318-330) 은 `elapsed = TOTAL` 로 점프.
  변환 중 판 드로어는 건너뛴다(`scoreboard_overlay_renderer.gd:127-129`) — 창 안 내용은 전부 FX 호스트가 그린다.
- HUD 숫자: 필러 `stage1_pillar_hud_scene_drawer.gd:746 _build_tower_muhon_hud_context` 가 런 잔액을 `scoreboard_state.get_ember_victory_display_amount(amount)`(:100-103, **CONVERGE_START 전엔 amount − count**) 로 깎아 넘긴다.
  그림은 `stage1_pillar_ui_renderer.gd:519 _draw_muhon_hud`(아이콘 중심 = `rect.position.x + GOLD_HUD_SIDE_MARGIN*scale + icon_size*0.5`, `rect.center.y + icon_size*0.04`, `icon_size = GOLD_HUD_COIN_SIZE*scale`,
  보옥 반지름 `icon_size*0.44`, `CommonStarpointVisualHost.draw_muhon_fallback`) — rect 는 `build_currency_hud_layout`(:355-436; 좌 필러가 좁거나 `top_bar_currency_inside` 면 플레이필드 안/상단 띠 명판 `muhon_rect`).
  필러 HUD 는 메인 캔버스 즉시 그리기(`battle_scene_pillar_draw_pass.draw_hud_overlay`)이고 FX 호스트는 그 캔버스의 스코프 자식(z_index 80) → 위에 그려진다(캡처로 확인할 것).
- 호스트 `scripts/hud/ember_victory_fx_host.gd`: 부트 프리웜 `prewarm(capacity 16)`(불꽃/헤일로/스파크 조각·무혼 베이크·라이트 셰이더·GPU 꼬리 512), `sync_layout(canvas, offset, size)` 가 화면 픽셀 클립
  `screen_clip_px = Rect2(offset.x, 0, size.x, offset.y+size.y)`(플레이필드 열 + 상단 레터박스 행) 와 `_tails.visibility_rect` 를 같은 rect 로 둔다, `_layout_paths` 가 **상단 띠 보스 줄 소켓**
  (`Row.build_side_layout(board, scale, offset, size, {"boss_max": N, "boss_current": 0}, "boss")`) 을 출발점으로 잡고 `_target = offset + size*0.5` 로 베지어 비행 → 1.7초에 보옥 1개 + "+N" 라벨(52pt) + 섬광.
  씰 `tests/feedback24_e_ember_victory_smoke.gd`(변환 시작/완료/취소/7점제), `tower_battle_muhon_hud_smoke.gd`(HUD 수치 투영), `tower_victory_margin_muhon_reward_smoke.gd`(경제),
  `battle_fx_scope_contract_smoke.gd`/`battle_fx_map_boundary_smoke.gd`(GRT-062 호스트 수명).

## 연출 사양 (N = `boss_ember_total`, 전투 노드 2~3·격노 +1·층 보스 5~8, 용량 16)

타임라인은 호스트 안에서 **N 의 함수**로 계산하고 `static func total_duration(count) -> float` 로 노출한다(`scoreboard_state` 는 `EmberVictoryFxHost.TOTAL` 상수 대신 이 값을 쓴다).

1. **발췌(A)**: `A_START 0.25` 부터 `A_STAGGER 0.16` 간격으로 k 번째(k=0..N−1, 상단 띠 보스 줄 소켓 순서) 꺼진 소켓에서 불씨가 다시 켜지며(0.18초 light) 빠져나와 베지어로 창 안 자기 자리(k 번째, 왼쪽부터)로
   0.42초 비행 → 도착 순간 불꽃이 오므라들며 짧은 백자색 섬광(0.18초) 뒤 **무혼 보옥**(`CommonStarpointVisualHost.peek_orb_texture()`, 지름 `MUHON_ORB_DIAMETER 46*scale`)과 보라 헤일로(기존 `_muhon_halo` 문법, 알파 0.45~0.55)로 바뀐다.
   자리 = 창 안쪽 rect 의 세로 중앙, 그룹 가운데 정렬, 피치 `min(창폭*0.90/N, 46*2.2*scale)`. 보옥 사이 매듭 장식은 선택(절차 조각만; 없어도 통과). **"+N" 라벨은 없앤다**(레퍼런스에 없다).
   창 rect 는 호스트 상수 `WINDOW_RATIO := Rect2(0.25, 0.30, 0.50, 0.38)`(두루마리 rect 기준, 잠정) 로 두고 7-A 실측값은 착지 때 관제탑이 맞춘다 — 상수 한 곳만 바꾸면 되게 만들어라.
2. **정렬 유지(B)**: 마지막 보옥 정착 뒤 0.35초 홀드(헤일로 숨쉬기 ±6%).
3. **귀속(C)**: `C_STAGGER 0.20` 간격으로 **왼쪽 보옥부터** 이탈, 위-왼쪽으로 휘는 아크로 0.48초 비행하며 HUD 아이콘 크기(`icon_size*0.44*2`)까지 축소, **필러 무혼 HUD 아이콘 중심**에 도착.
   도착마다: (a) **영롱한 빛**(GRT-047·"선 금지, 빛으로" 문법): 헤일로 조각 ADD 로 0.35초 동안 보라→청록→금으로 색상 순환하는 방사 발광(반지름 아이콘의 2.2배 → 3.4배, 알파 0.7→0) + `_tails` 로 불티 8개 방사(두 번째 색 램프: 연보라→금),
   외곽선·링 스트로크 금지; (b) HUD 아이콘과 숫자 스케일 펄스 1.0→1.18→1.0(0.25초) — 호스트가 아니라 **필러 드로어가** `scoreboard_state.get_ember_victory_hud_pulse()`(0..1) 를 읽어 그린다;
   (c) **숫자 +1**: `get_ember_victory_display_amount(settled)` = `settled − (N − arrived_count(elapsed))` — 도착 프레임에 정확히 1씩 오른다(단조, 마지막 도착 뒤 = settled);
   (d) 기존 보상 큐 `_play_victory_margin_reward_audio_once()` 는 **첫 도착**에 1회(새 소리 없음, 도착마다 소리 안 냄).
4. **종료**: `total_duration(N) = C_START(N) + (N−1)*C_STAGGER + 0.48 + 0.40`. 기대 ≈ 3.1초(N=3) / ≈ 4.7초(N=8), **상한 5.2초**(넘으면 C_STAGGER 를 줄여 맞추고 보옥은 절대 생략하지 않는다). 끝에 `_finish_victory_margin_transform_once()` 1회.
5. **스킵**(`handle_victory_margin_input`): 전부 도착 상태로 스냅(보옥 모두 HUD 로 흡수, 숫자 = settled, 마지막 발광 1회, 큐 1회), finish 1회.
6. **좌표·클립**: 귀속 비행은 플레이필드 열을 벗어나 좌 필러로 간다 → `sync_layout` 의 `screen_clip_px` 와 `_tails.visibility_rect` 를 **뷰포트 전체 폭**(`Rect2(0, 0, viewport_w, offset.y+size.y)`)으로 넓힌다(GRT-046 문법: 프레임버퍼 px 로 변환).
   목표점은 `stage1_pillar_ui_renderer` 에 **공개 헬퍼** `build_muhon_hud_icon_center(game_offset, game_size, context) -> Vector2` / `build_muhon_hud_icon_radius(...)` 를 두고 `_draw_muhon_hud` 와 **같은 식**을 쓴다(그리는 자리 = 도착 자리, GRT-022).
   HUD 가 플레이필드 안/상단 띠 명판으로 들어간 창(760x750, `top_bar_currency_inside`)도 같은 헬퍼가 그 자리를 준다. `muhon_rect` 가 비면(불씨 모드에서는 없어야 하나 방어) 창 상단 왼쪽 모서리로 귀속하고 펄스 없이 숫자만 올린다(보고에 명시).
   좌표 변환은 호스트 문법 그대로(화면 공간, 물리 보간 OFF). 상단 띠 소켓 출발점 계산은 기존 `_layout_paths` 를 유지.
7. **LOD(UI-004)**: 정적 필러 LOD·고주사율 LOD 에서도 발췌·나열·귀속·숫자 증가는 그대로, 불티·색상 순환만 줄인다(발광 1겹). 캡처 1장은 LOD 강제 상태.
8. **성능**: 리테인드 Sprite2D 만(즉시 드로우 추가 금지), `sample()` 안 할당 0(GRT-003), 노드 수 ≤ 2N+8, N=8 변환 중 process 프레임 호스트 비용 평균 ≤ 0.3ms(BattlePerf 라벨로 실측, A/B = 기존 수렴 연출).

## 씰

- `tests/feedback24_e_ember_victory_smoke.gd`: 기존 레그 GREEN 유지(`TOTAL` 상수 참조를 `total_duration(N)` 으로).
- 신규 `tests/ember_victory_muhon_row_smoke.gd`(N=3, N=8 각각): (a) k 번째 보옥이 `t_k` 에 순서대로 보이고 자리가 창 rect 안·왼쪽→오른쪽 단조; (b) 홀드 구간에 N 개 전부 가시; (c) 이탈 순서 왼쪽부터;
  (d) 도착 좌표가 필러 헬퍼 아이콘 중심 ±2px(2020x1246 레이아웃 픽스처, 그리고 `top_bar_currency_inside` 픽스처 1건); (e) `get_ember_victory_display_amount(settled)` 가 첫 도착 전 `settled−N`, 도착마다 +1, 마지막 뒤 `settled`;
  (f) `get_ember_victory_hud_pulse()` 가 도착 후 0.25초 안에서만 > 0; (g) `total_duration(N) ≤ 5.2`, finish 콜백 정확히 1회, 큐 1회; (h) 스킵 → 스냅 + finish 1회; (i) `tear_down` 뒤 자식 전부 숨김·카운터 0;
  (j) 역방향 RED 1건: 도착 증가를 임시로 끊으면 (e) RED. 진단 출력은 실측값(`EMBER_VICTORY_ROW n=8 total=4.72 arrivals=[...]`). CI·pre-push 락스텝 등재.
- `tests/tower_battle_muhon_hud_smoke.gd`: 변환 중 필러 컨텍스트가 도착마다 오르는 값을 읽는 레그 1건 추가.
- GRT-062: 스코프 계약 씰 2건 GREEN(호스트 등록·경계 정리 무변경 확인).

## 픽셀 QA (실창 Vulkan, 2020x1246 + 760x750)

- `godot/tools/run_ember_scoreboard_flame_panel_qa.ps1 -LiveProbe` 의 `ember_scoreboard_flame_panel_live_probe.gd`(실 MainScene, 득점 주입) 를 본떠 **최종 승리 프로브** `tools/ember_victory_muhon_row_live_probe.gd` 를 만든다:
  `configure_ember_goal(7, 3)` 뒤 실제 득점 이벤트 3회로 승리 → 변환 중 4시점 캡처 = 나열 완료(B) · 귀속 비행 중(보옥이 플레이필드 왼쪽 경계 밖 필러 위에 있는 프레임) · 도착 발광 · 종료.
  N=8 은 픽스처(`configure_ember_goal(7, 8)`)로 1회 더(나열 완료·종료 2장).
- 게이트: (1) 비행 중 캡처에서 플레이필드 x 범위 밖(좌 필러 열)에 보옥 픽셀 > 0 → 클립 확장 증명; (2) 도착 발광 = HUD 아이콘 주위 환형(반지름 1.2~3.0×) **채도 증가 ≥ 0.06**(발광 OFF 대비, GRT-047 문법: 휘도가 아니라 채도);
  (3) 나열 완료 캡처에서 창 안 보옥 N 개 실루엣(보라 채도 픽셀 군집 N 개) 과 "+N" 텍스트 부재; (4) 종료 캡처에서 창 안 보옥 0·HUD 숫자 = settled; (5) 매 캡처 창 먹선 밖 보옥 픽셀 0(비행 중 제외).
  각 캡처를 보고에 첨부(경로), 2배 확대본 1장(나열 완료).

## 게이트·보고

경고 스캔(-Paths 터치 파일) 0 · 위 씰 정/역 로그 · headless load · diff --check · 락스텝 comm 일치 · 부트 프리웜 스텝 무변경(프리웜 용량 16 유지) · perf A/B 표 · 캡처 목록 · tip SHA.
`docs/ember_run_life_design.md` 스코어보드/승리 행과 원장·아키텍처의 fb24-E 항목을 이 연출로 갱신. 문구 1건=한 줄. 착지는 관제탑이 한다(본 트리 편집 금지).

## 범위 밖

두루마리 크롬 v2·판 레이아웃(7-A), 라운드 사이 소멸 연출·효과음(착지 완료), 새 효과음·비트맵, 7점제 감산 연출, 상단 띠 소켓 조각, 도착 효과음.
