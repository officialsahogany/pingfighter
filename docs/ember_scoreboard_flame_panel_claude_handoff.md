# 지시문 불씨(ember) 라운드 종료 전광판 — 숫자 대신 불씨 나열 + 진 쪽 1개 증발 연출 (Claude, 배치 6)

발행: 관제탑 2026-09-11. 선행 = 배치 1 `7241b944a`(판정) · 배치 2 `23d60619d`(연출 상태 머신·조각) · 배치 3 `b6bf6343c`(전광판 값을 잔량 투영으로) ·
배치 3-줄 `6feda4fe5`(상단 상시 줄) · 배치 4 `c6a252ede` · 배치 5 `6732a0c57`(상단 띠 크롬) · fb24-E `3fde0dd26`(승리 시 보스 불씨 → 무혼 수렴).
사용자 요청(9/11, 레퍼런스 그림 첨부): **라운드가 끝나고 뜨는 두루마리 전광판의 좌우 판에 숫자 대신 플레이어·보스의 남은 불씨를 나열하고,
진 쪽의 불씨 1개가 사라지면서 증발하는 연출**로 바꾼다.
기준 HEAD: 발행 커밋의 부모(`04dc27f41` 이후 최신 HEAD). 브랜치 신규 `claude/ember-scoreboard-flames-20260911`.
워크트리는 **새로 만들지 말고 착지 끝난 완전시딩 트리를 재사용**한다: `D:/claude_tmp/bosspong_v2_gate_45e53995`
(`.godot/imported` 8,576 · 더티 0 · 히트스톱 배치는 `71f241b15` 로 착지 완료 · Godot 미점유, 관제탑 9/11 실측).
그 트리에서 `git switch -c claude/ember-scoreboard-flames-20260911 <기준 HEAD>` 후 작업. 트리당 Godot 1개.
★ 그 트리 tip(`2952b922a`, 9/10) 이후 `godot/assets`·`godot/shaders` 에 387경로가 바뀌었다(`git diff --name-only 2952b922a HEAD -- godot/assets godot/shaders`;
효과음 6·BGM 5·산적 초상·상단 띠 크롬·한미랑 라투디 시트 등). 실창 캡처는 부트 프리웜이 첫 결손에서 멈추므로, 전환 뒤 그 경로들의 `.import` `dest_files` 를 뽑아
본 트리 `D:/main/bosspong/godot/.godot/imported` 에서 **해당 md5 파일만 robocopy** 로 시딩한다(에디터가 열려 있으니 headless `--import` 금지).
씰·헤드리스 로드는 시딩 없이 먼저 돌려도 된다.
**금지**: 본 트리(`D:/main/bosspong`) 편집·통합·푸시. 자기 브랜치에 **커밋** 후 tip SHA 보고. 레인 플래그(`D:/tmp/stutter_audit_0902/LANE_BUSY.flag`)
있으면 Godot 게이트 대기. 서사·대사·새 문구 신설 금지. imagegen/비트맵 자산 신설 금지(절차 조각 재사용, 이 배치는 Claude 절차 레인).

## 레퍼런스 그림(사용자 첨부, 파일 없음 — 말로 고정)

두루마리 전광판 그대로: 상단 "제 4합 종료", 좌 명판 "한미랑"(붉은 강조·밑줄), 우 명판 "달지", 하단 "결" 인장 + 좌 "불씨" / 우 "보스 불씨 0".
좌 판(산수 배경 그대로)에 **푸른 불씨 5개가 한 줄로 판 가운데에 나열**되고 판 우상단에 "득" 인장. 우 판에는 **붉은 불씨 2개**가 가운데에 나열.
숫자는 어디에도 없다. 불씨는 상단 줄과 같은 정체성(푸른 도깨비불 / 붉은 불, 백청·청록 / 주홍·적갈 세로 그라디언트)이되 **판 크기에 맞게 크다**
(그림 기준 불꽃 높이 ≈ 판 높이의 35%, 5개가 판 폭의 약 95% 를 차지). 빈 소켓·꺼진 실루엣은 **없다** — 남은 개수만 나열한다.

## 현재 상태 (기준 HEAD, 관제탑 실측)

- 전광판 값은 이미 불씨 잔량이다. `scoreboard_overlay_renderer.gd:64-65` 가 `hud_state.get_player_display_points()/get_boss_display_points()`
  (`scoreboard_state.gd:423-431`, 투영 `_ember_projection.player_current/boss_current`)를 읽어 `score_panel_renderer.draw(...)`(:128-141)에 넘긴다.
- 판 드로어 `scoreboard_overlay_score_panel_renderer.gd`: `draw()`(:60) → 좌우 `_get_score_field_rect`(:698, 좌 x 0.165·우 x 0.532, 폭 0.303, y 0.305·높이 0.420 of board)
  → `_draw_panel_atmosphere` ×2 → `_draw_center_divider` → **`_draw_ink_score` ×2(붓글씨 숫자 아틀라스)** → `_draw_victory_seal`(득/승 인장, 우상단).
  board = `_resolve_scroll_board_size`(760 캔버스에서 700×391 게임단위) → 판 하나 = 약 212×164 게임단위.
- 전광판 타임라인(`scoreboard_state.gd`): 페이드인 0.25s + 홀드 1.5s = **1.75s**(최종 승리는 0.25 + 2.75 = 3.0s). 두루마리 펼침 0.28s,
  내용 알파는 0.20s 부터 0.18s 동안 올라온다(`SCROLL_CONTENT_REVEAL_*`, overlay :17-19). 타이머는 `hud_state.get_timer()`.
- 득점 사슬(`match_score_event_controller.gd`): `ember.accept_score(side)`(:52, `last_event {side, from, to, msec, kind:"round"}` 게시) →
  `EmberRoundPresentation.clear()`(:64) → `_start_scoreboard_or_reset_ball`(:112 호출, :244 정의: `scoreboard_state.start(... scoring_side ...)` +
  `sync_score_rules(score, ember)`) → `start_scoreboard_wait`.
  ★ 전광판이 떠 있는 동안 `round_flow_state.waiting_for_serve` 는 **false 로 남는다**(`reset_round_wait` 는 전광판이 끝난 뒤 `_reset_ball` →
  `ball_round_cleanup` 에서만 true). 상단 줄의 차감 포락은 `animating = strength > 0 and (waiting or final)` 이라 **일반 라운드에서는 전광판 창과 겹치지 않고,
  1.2s 포락이 서브 대기 시작(1.75s) 전에 만료**한다. 즉 라이브에서는 상단 줄이 그냥 줄어든 개수로 바뀐다(코드 추적 결론, 실플레이 미확인 —
  아래 지시 5 의 프로브로 실측해 보고). 이 배치의 연출은 그 플래그에 기대지 말고 **전광판 타이머**로 몬다.
- 최종 승리(보스 0): 전광판 3.0s 뒤 `start_ember_victory_transform`(fb24-E) 동안 overlay :126-127 이 판 자체를 건너뛰고 `ember_victory_fx_host` 가
  상단 줄 자리에서 불씨를 무혼으로 날린다. 최종 패배(플레이어 0): 전광판 1.75s 뒤 패배 흐름(상단 줄 final 포락 880ms 는 waiting 없이도 돈다).
- 조각: `ember_presentation_texture_cache.gd` — `PIECE_FLAME`(96px 셀 3프레임 아틀라스)·`PIECE_HALO`·`PIECE_SMOKE`(64×96)·`PIECE_SPARK`.
  `draw_quad(canvas, texture, center, quad_size, rotation, top_color, bottom_color, uv_rect)`(:179), `flame_frame_uv(frame)`(:170),
  `FLAME_BODY_HEIGHT_RATIO 0.82`. 부트 소유자 2곳 등록 완료(GRT-063) — 전투 부트 사다리가 굽고 전광판은 조회만 한다(`get_texture`, 미스 시 null).
  편색 상수는 `ember_top_mini_row_renderer.gd:10-13`(`PLAYER_CORE/HALO`, `BOSS_CORE/HALO`). 상단 줄 꺼짐 FX 는 같은 파일 `_draw_extinguish_fx`(:225).

## 표시 계약

1. **분기 = 불씨 모드만.** `hud_state.is_ember_mode()` 이고 투영이 있을 때만 판을 불씨 나열로 바꾼다. 7점제(플래그 off·온라인·연습·F5 직접 진입)는
   붓글씨 숫자 경로 **바이트 단위 무변경**. 조각이 콜드(null)면 지금처럼 숫자로 폴백(배치 3 과 같은 폴백 규칙).
2. **나열.** 판 하나 = `_get_score_field_rect` 안. 한 줄 최대 6개, 넘으면 줄을 나눠 균등 배분(7 → 4+3, 12 → 6+6), 줄과 줄은 세로로 쌓고 전체를 판 중앙에 정렬.
   불꽃 높이는 판 높이·줄 수·판 폭/개수에서 파생(1줄 5개 기준 판 높이의 ~35%, 그림과 같은 비율). 리터럴 px 금지 — board 가 해상도에 따라 커진다.
   개수는 **진 쪽은 `from`(잃기 전), 이긴 쪽은 현재값**으로 시작한다. 빈 소켓·실루엣 없음. 창 안에서 재정렬 없음(꺼진 자리는 빈 채로 둔다).
3. **증발 연출(진 쪽 마지막 불씨 1개).** 전광판 타이머 `t` 기준, 관제탑 권장값(창 1.75s 안에서 조정 가능, 단 **정착 뒤 ≥0.2s 여유**):
   - `t < 0.50` 잃기 전 개수 그대로(내용 리빌 0.20~0.38 뒤 잠깐 보여 준다 — "몇 개였는지" 읽히는 시간).
   - `0.50~0.70` 흔들림: 본체 x 진동·소폭 회전·심지 밝아짐(상단 줄 shake 와 같은 문법).
   - `0.70~1.00` 증발: 본체가 **위로 늘어나며**(quad 높이 ×1.0→1.6, 폭 ×1.0→0.55) 알파 1→0, 헤일로 한 번 번쩍(flash sin), 연기 조각 2~3장이
     서로 다른 위상으로 위로 올라가며 흩어짐(0.70~1.45), 불티 4점 포물선(0.70~1.50). 증기처럼 사라지는 읽힘이 목표 — 단순 페이드아웃 금지.
   - `t ≥ 1.50` 정착: 진 쪽 `to` 개, FX draw 0. 이긴 쪽은 0.50~0.70 에 0.2s 밝아짐 한 번.
   - 최종(to = 0): 같은 타임라인, 마지막 불씨가 사라진 뒤 판이 비어 있는 채로 홀드(숫자 0 을 그리지 않는다). 최종 승리는 3.0s 창이라 여유가 크다 —
     증발 시작을 앞당기지 말고 같은 `t` 를 쓴다(연출 문법 하나).
   - 서브 입력으로 창이 닫히는 경우는 없다(전광판은 입력으로 안 닫힌다). 승리 마진 스킵 입력은 fb24-E 단계라 판이 이미 숨는다.
4. **색·발광.** 편색은 상단 줄 상수를 그대로 import(중복 리터럴 금지). 배틀 캔버스는 드로 단위 블렌드가 없으니 발광은 밝은 MIX 워시(헤일로 조각 알파),
   프리멀티 ADD 금지(GRT-065 비해당). 진 쪽이 `resolve_*_alpha_scale` 로 0.82(최종 0.65) 감광되는 규칙은 불씨에도 그대로 곱한다.
5. **인장·명판·푸터 무변경.** "득/승" 인장(`_draw_victory_seal`) 자리·크기 그대로. 인장이 불꽃 위에 겹치면 나열을 인장 아래쪽으로 내리지 말고
   불꽃 높이를 줄여 판 안에 맞춘다(인장은 판 우상단 고정). 푸터 "불씨 / 보스 불씨 0" 문구 무변경.
6. **LOD.** `_resolve_deduction_static_lod(draw_context)`(:241) 와 같은 기준(정적 HUD·fps 캡·고주사)에서 흔들림·연기·불티 생략, 증발 알파·개수 변화는 유지.
7. **예산.** 판 2개 정지 draw ≤ 19(최대 12 + 7)·연출 창 추가 ≤ 12(헤일로 1 + 연기 3 + 불티 4 + 여유). draw 경로 할당 0(조각 조회는 static 캐시,
   배열 재사용). `ResourceLoader.load`/`ImageTexture`/`get_image()` 문자열은 판 파일에 **넣지 말 것**(예산 씰이 문자열로 막는다).
8. **효과음 없음.** 꺼지는 소리는 기존 라운드 패배음 재사용 결정(9/7)이 이미 득점 경로에 있다. 새 큐·루프 등록 없음.

## 지시

1. 신설 `scripts/hud/scoreboard_overlay_ember_panel_renderer.gd`(순수 드로어: 입력 = canvas, 판 rect 2개, 페이로드, 타이머, 알파 2개, LOD 플래그).
   `scoreboard_overlay_score_panel_renderer.draw()` 는 **분위기·구분선·인장은 지금 순서 그대로** 두고, 숫자 자리에서만 불씨 모드면 새 드로어에 위임한다.
   ★ 위임은 **헬퍼 함수 한 번**으로 넣어 `draw(` 본문 안의 `_draw_ink_score(` 문자열이 정확히 2번, `_draw_panel_atmosphere(` 2번으로 남게 하라
   (`scoreboard_overlay_renderer_budget_smoke._verify_score_panel_ink_budget` 이 본문을 문자열 계수한다; `SCORE_BASELINE_Y_RATIO := 0.0`·
   `ScoreboardTopMiniDigitAtlasRenderer.new()`·`resolve_brush_digit_source_scale`·`SCORE_INK_BLEED_ALPHA` 도 그대로).
2. 페이로드는 **`draw_context["ember_panel"]`** 로 넘긴다. `score_panel_renderer.draw` 의 위치 인자 신설 금지 —
   `feedback14_j1_scoreboard_deduction_presentation_smoke` 가 12인자 프록시로 감싼다. 페이로드 빌더는 `scoreboard_overlay_renderer.gd` 에 두고
   `hud_state` 에서만 읽는다: `is_ember_mode()`, `get_player_display_points()/get_boss_display_points()`, `get_last_scoring_side()`, `get_timer()`,
   그리고 **신설 `scoreboard_state.get_ember_round_event() -> Dictionary`**(`sync_score_rules` 시점에 `ember.last_event` 를 복사해 두고,
   `kind == "round"` 이며 `side` 가 `last_scoring_side` 의 반대편일 때만 반환, 아니면 `{}`; `reset()`/`start()` 에서 비운다). 이벤트가 비면 연출 없이 현재값 나열.
3. 씰 신설 `tests/ember_scoreboard_flame_panel_smoke.gd`(레코더 캔버스, 배치 3 픽스처 `tests/support/ember_scoreboard_currency_fixture.gd` 재사용):
   (a) 불씨 모드 7:3 에서 보스 실점 → `t=0.30` 판 draw 에 붓글씨 아틀라스 draw 0, 불꽃 쿼드 = 좌 7 + 우 3(from), (b) `t=1.60` 우 2(to)·FX 0,
   (c) `0.70<t<1.00` 구간 FX draw 1 이상·판 합계 ≤ 31, (d) 플레이어 실점 대칭, (e) 12:7 최대치에서 모든 쿼드 중심이 각 판 rect 안(2줄), (f) 최종 to=0 은 빈 판 + 숫자 0 없음,
   (g) 7점제 픽스처(`enabled=false`)에서 레코더 출력이 기준 경로와 **동일**(디지트 draw 수·rect 동일), (h) 콜드 조각(캐시 리셋)에서 숫자 폴백,
   (i) LOD 플래그에서 연기·불티 0, (j) `is_ember_victory_transform_active` 동안 판 draw 0(기존 계약 유지 확인), (k) `get_ember_round_event` 가 `reset()` 뒤 `{}`.
   역방향 2레그(각각 실제 RED 로 증명): 타이머 게이트 제거 → (a)/(b) RED, 불씨 분기 제거 → (a) RED. 기존 씰 GREEN 유지 필수:
   `ember_scoreboard_currency_smoke`(151, `build_score_number_layout(field, 12)` API 유지) · `scoreboard_overlay_renderer_budget_smoke` ·
   `feedback14_j1_scoreboard_deduction_presentation_smoke` · `feedback24_e_ember_victory_smoke` · `scoreboard_result_focus_side_smoke` ·
   `scoreboard_state_timing_smoke` · `ember_round_presentation_smoke` · `ember_top_mini_row_smoke`. 선재 RED 는 `scoreboard_hwangyeokjeon_scroll_smoke`
   (캐릭터 이름·초상 프리웜 8단언, 9/9 기준 재현) — 기준 HEAD 에서 같은 문구인지 먼저 확인하고 표에 "선재" 로 분리.
   CI(`.github/workflows/godot-ci.yml`)·pre-push(`godot/tools/run_pre_push_checks.ps1`) 양쪽에 같은 자리로 등재(현재 476/476 락스텝).
4. 캡처(Vulkan 실창, 760×750 · 2020×1246, `content_scale` DISABLED 확인 — 축소 캡처는 공허 GREEN): 보스 실점 `t=0.35/0.60/0.85/1.60` 4프레임,
   플레이어 실점 `t=0.85`, 12:7 최대치 정지, 최종 승리 창(to=0 빈 판), 7점제 대조 1장. 판정 축 = (1) 판 안에서 불꽃이 잘리지 않는가,
   (2) 증발 프레임에서 본체가 위로 늘어난 형태가 보이는가(정지 프레임과 bbox 높이 비교 수치), (3) 인장과 겹침 0, (4) 7점제 캡처가 기준 HEAD 와 픽셀 동일.
   연속 30프레임 gif 가능하면 첨부.
5. 프로브 1줄: 실창에서 보스 실점 1회 동안 `round_flow_state.is_waiting_for_serve()` 와 `scoreboard_state.is_active()` 를 프레임마다 로그해
   전광판 창 안에 waiting 이 true 가 되는 프레임이 있는지 보고(있으면 몇 ms). 이 값이 관제탑 추적과 다르면 상단 줄 포락 처리는 별건으로 넘긴다 — 이 배치에서 고치지 말 것.
6. 게이트: 접촉 `.gd` 경고 0(`run_warning_scan.ps1 -Paths`), `run_headless_load_check.ps1` GREEN, `git diff --check`, 신규 `.gd` 의 `.uid` 동반
   (에디터 열려 있으면 headless `--import` 금지 — 별도 창 에디터로 생성하거나 관제탑에 위임하고 보고에 명시). 프레임 비용: 전광판 창 `scoreboard.overlay.score_panel`
   perf 키 평균(콜드 1프레임 제외)을 기준 HEAD 숫자 경로와 나란히 표기.
7. 문서: `docs/godot_module_ownership_ledger.md`·`docs/godot_port_architecture.md` 에 신설 드로어 소유 등재, `docs/ember_run_life_design.md` "스코어보드" 행에
   이 결정(숫자 → 불씨 나열 + 진 쪽 증발, 9/11 사용자) 한 줄 추가. 세 문서는 본 트리에서 더티 WIP 라 착지 때 관제탑이 3-way 로 얹는다 — 후보는 자기 트리 원문에만 쓴다.

## 범위 밖

상단 상시 줄·띠 크롬(배치 3~5) 변경, `ember_round_presentation` 상태 머신 변경, 상단 줄 포락과 전광판 창 정합(지시 5 로 관측만), 승리 시 무혼 수렴(fb24-E),
결과·정산 화면, 새 효과음, 7점제 판 디자인, 새 비트맵 자산.

## 보고

브랜치 tip SHA·접촉 경로, 씰 정/역 라인(래퍼 exit + 터미널 줄), draw 수 표(정지/연출 창/최대치), 캡처 8장 + 판정 축 4개 수치, 프로브 결과,
perf 키 대조, 기존 씰 8종 결과와 선재 RED 분리, `.uid` 상태.
