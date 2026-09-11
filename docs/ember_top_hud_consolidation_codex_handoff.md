# 지시문 불씨 상단 HUD 최종 정리 — 중복 숫자·좌상단 셀 제거, 슬롯 상시화 (Codex, 배치 4)

발행: 관제탑 2026-09-11. 기준 HEAD `6feda4fe5`(배치 3 착지: 상단 미니판 좌우 상시 줄).
격리 워크트리 신규 `codex/ember-top-hud-consolidation-20260911`. **금지**: 본 트리 편집·통합·푸시.
자기 브랜치에 커밋 후 보고. 전투 규칙·이동·스킬·점수 판정·승패 로직 무변경.

## 먼저: 사용자 요구와 코드 현실이 어긋나는 2건 (관제탑 판정)

**(가) Control/Container/Anchor 노드가 없다.** 전투 HUD 는 씬 노드가 아니다. `scenes/main.tscn` 은 루트
`Node2D` 하나뿐이고, 전투 화면 전체가 즉시 모드 `_draw` 체인(`battle_playfield_scene_drawer.gd`,
`stage1_pillar_hud_scene_drawer.gd`)으로 그려진다. 따라서 "Container/Anchor 활용" 은 적용 대상이 없다.
해상도 대응은 이미 `box_rect`(미니판 사각) + `game_offset`/`game_size` 파생으로 되어 있다. 이 방식을 유지하고
**새 Control 노드를 만들지 마라.**

**(나) "꺼진 불씨 = 희미한 불꽃 실루엣만" 은 이미 시도했고 안 보인다.** 2026-09-11 관제탑 실측(760x750, 배경 19.7,
열별 최대 휘도): 저알파 회색 불꽃 = **33(배경+13)**, 켜진 불꽃 = 185. 사실상 비가시였고 그래서 반려됐다.
현재 HEAD 는 **금속 받침(소켓)** 으로 바꿔 77(배경+57, 켜진 것의 41.6%)을 얻은 상태다.
→ 절충안 채택: **받침을 유지**하고(가독성 담당) 그 안에 **아주 흐린 불꽃 실루엣을 추가**한다(의미 담당).
받침을 빼고 실루엣만 남기는 변경은 금지한다. 아래 W3 의 수치 게이트를 만족해야 한다.

## 이미 충족된 요구 (건드리지 마라)

요구 1(중앙 통합 배치)·2(텍스트 라벨 없음)·6(실데이터 연동)은 `6feda4fe5` 에서 이미 충족됐다.
확인만 하고 재작업하지 말 것.
- 좌 플레이어 청색 / 우 보스 적주황, 미니판 `box_rect` 좌우로 바깥을 향해 자란다.
- 텍스트 라벨 없음. 색과 좌우 위치로만 구분한다.
- 데이터 연동: `scripts/core/ember_run_life_state.gd` 의 `player_current/player_max/boss_current/boss_max`
  → `scripts/hud/ember_round_presentation.gd::get_row_payload()` → `stakes.ember_row`
  → `scripts/hud/scoreboard_top_mini_renderer.gd::draw()` → `scripts/hud/ember_top_mini_row_renderer.gd::draw()`.
  중앙 LED 숫자는 같은 값을 `scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd:25-33` 에서
  `player_score/boss_score` 로 넘긴다. **Signal 은 없다. 매 프레임 투영 읽기다. 시그널을 새로 만들지 마라.**
  하드코딩 없음. 리테인드 호스트 상태 키(`scoreboard_renderer._build_top_mini_state_key`)가 값 변화를 잡는다.

## W1. 미니판 줄의 바깥 숫자·축약 칩 제거 (요구 3)

현재 줄 바깥 끝에 `7` 또는 `12/12` 가, 최대치 11~12 구간에는 축약 칩 숫자(`2`/`3`)가 그려진다.
사용자 결정 개정(9/11): **잔불 수치 숫자는 중앙 LED 에서만.** 둘 다 제거한다.

축약을 없애고 **항상 `maximum` 개의 자리를 전부 그린다**(요구 5 "최대 슬롯 유지"와도 일치).
관제탑 개산으로는 들어간다: 편당 여유 = `(game_size.x - box_width) / 2` ≈ 306 게임단위 × scale,
필요 = 12 × pitch(`box_rect.size.y * 0.54` ≈ 22.1) ≈ 265. **개산이므로 반드시 3해상도에서 실측 확인할 것.**
넘치면 기존 `fit` 축소 경로로 흡수하고, 그래도 모자라면 pitch 계수를 낮춰라. 축약 분기를 되살리지 마라.

`scripts/hud/ember_top_mini_row_renderer.gd`:
- `build_side_layout()` — `compressed`, `slots`, `icon_slots`, `text`, `number_width`, `number_center`,
  `font_size` 예약 폭 로직 제거. `slots = icon_slots = maximum`.
- `_draw_side()` — `if bool(layout.compressed)` 칩 블록 전체 제거, 말미 `_draw_text(layout.number_center, ...)` 제거.
  `dying_slot` 의 `mini(event_to, 9)` 축약 보정도 제거(`event_to` 그대로).
- `NUMBER_STRENGTH` 상수와 `_draw_text` 가 더 이상 쓰이지 않으면 같이 제거한다(미사용 경고 방지).
- 롤다운 숫자(`envelope.player_display/boss_display`)는 중앙 LED 가 아니라 줄 숫자용이었다. 줄 숫자가 사라지면
  이 값의 소비자가 없어진다. **`get_display_counts()` 는 배치 1 계약이므로 지우지 말고 그대로 둔다.**

## W2. 좌상단 불씨 셀 제거 (요구 4)

좌상단 `금화 / 무혼 / 불씨` 통화 HUD 줄에서 **불씨 셀만** 제거한다. 금화·무혼 셀은 손대지 마라.

- `scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd:558` — `_build_ember_hud_context` merge 제거.
- 같은 파일 `:699 _build_ember_hud_context()` 제거.
- `scripts/hud/stage1_pillar_ui_renderer.gd`
  - `:344-345` `build_currency_hud_layout` 의 `ember_hud_visible` 분기 제거 → 항상 금화/무혼 경로.
  - `:405 _build_ember_currency_hud_layout()` 제거(`:413 keys.append("ember_rect")`, `:440` 레이아웃
    딕셔너리의 `ember_rect` 포함).
  - `:447 _ember_hud_text()` 제거.
  - `:484 draw_gold_hud()` 의 `_draw_ember_hud` 호출 제거.
  - `:492 _draw_ember_hud()` 제거(`:500 ember_icon_cache` 참조 포함).
- **게임 데이터·로직은 손대지 마라.** `ember_run_life_state`, `tower_ascent_run_state.get_ember/get_ember_max`,
  `ember_score_display` 는 그대로 둔다. 표시 경로만 끊는다.
- 제거 후 금화·무혼 2셀 레이아웃이 좁은 창에서 깨지지 않는지 확인한다(기존 `pair_fits` 경로).

씰 갱신: `tests/ember_scoreboard_currency_smoke.gd`
- `:97 ember_rect` 단언, `:104 _build_ember_hud_context` 단언, `:105` `hud=three-cells` 문구,
  `:139 EMBER_BATCH3_WIDTH ... surface=overlay` 계열을 새 현실에 맞게 개정한다.
- `:111 "legacy has no ember cell"` 은 **모든 모드에서 셀이 없음**으로 강화한다.
- `tests/support/ember_scoreboard_currency_fixture.gd::hud_context()` 의 `_build_ember_hud_context` merge 제거.
- **단언을 지우지 말고 뒤집어라**: "불씨 모드에서도 통화 HUD 에 불씨 셀이 없다" 를 새 단언으로 남긴다.
  역방향 = `_draw_ember_hud` 호출을 되살리면 RED.

## W3. 꺼진 자리 표현 보강 (요구 5)

현재: 켜진 자리 = 받침 + 불꽃, 꺼진 자리 = 받침만. 여기에 꺼진 자리의 **아주 흐린 불꽃 실루엣**을 더한다.
- 기존 `EmberPresentationTextureCache.PIECE_FLAME` 아틀라스 프레임 0 을 재사용한다. **신규 에셋·신규 베이크 금지.**
- 색은 거의 검정에 가까운 어두운 값, Glow 없음, `PIECE_HALO` 사용 금지.
- 켜진 자리에는 현행 유지(내부 심지 밝음 + 헤일로 그라디언트). 발광을 지금보다 세게 올리지 마라 —
  전투 화면보다 튀면 안 된다는 것이 사용자 기준이다.

**수치 게이트(이게 수용 조건이다).** 캡처 열별 최대 휘도(RGB 평균), 부분 상태(4/7, 8/12)에서:
- 꺼진 자리 전체(받침+실루엣) 피크 = 배경 대비 **+45 이상**, 켜진 자리의 **40~55%**.
- 실루엣 추가로 이 범위를 벗어나면 실루엣 쪽을 낮춘다. 받침을 낮추지 마라.
- 3해상도(760x750 / 2020x1246 / 760x400) 전부 측정하고 전후 표를 보고에 넣는다.
- 측정기는 기존 `docs/qa_evidence/ember_top_mini_row_20260911/analyze_captures.py` 를 확장해 재사용한다.

## W4. 레일 마감 (요구 1 마감)

현재 좌우 금색 레일이 바깥 끝에서 허공에 뚝 끊긴다. 바깥 끝에 마감 장식(캡/여의주형 마디)을 하나 넣어
미니판 프레임 → 레일 → 받침이 한 벌로 읽히게 한다. 안쪽 끝은 이미 판에 붙어 있다.
편색은 미니판 프레임의 금색 계열을 따른다. 새 텍스처 금지, 기존 삼각형 배치(`build_socket_geometry`)에 흡수한다.

## 지켜야 하는 계약 (깨면 반려)

- 호스트 위임 인자 **11개** 고정. `scoreboard_top_mini_retained_host.render_to` 의 `_draw_args.size() != 11`.
  새 인자를 만들지 말고 `stakes.ember_row` 를 확장하라.
- 정지 상태 재발행 0: 상태 키(`scoreboard_renderer._build_top_mini_state_key`)에 새 입력이 생기면 반드시 추가한다.
  키 누락 = 조용한 스테일 픽셀(GRT-020). 축약 플래그를 지우면 키에서도 빼라.
- `ember_round_presentation.is_final_extinguish_active()` **인자 0**(GRT-048, 배치 1 이 최대 900ms 대기),
  `clear(now_msec)`(GRT-062), `get_display_counts()`, `get_last_draw_count()`, `prewarm_banner_chrome()` 유지.
- 예산: 줄 draw ≤ 30. **현재 최대 밀도가 29/30 이라 여유가 1 뿐이다.** 축약 제거로 자리가 늘고 실루엣이 추가되면
  반드시 넘는다. 상한을 **40 으로 올리고** 씰의 리터럴 30 을 같이 갱신한다(GRT-043 락스텝).
  상한을 실측에 딱 맞추지 마라 — 다음 착지가 조용히 터진다.
- 드로우 경로에서 이미지 스캔·아틀라스 슬라이스·동기 로드 금지. 베이크 소유자 2곳
  (`battle_boot_resource_prewarm_controller`, `tower_ascent_flow_renderer._init`) 그대로.

## 게이트

1. `tools/run_smoke_tests.ps1 -AllowDuringPlay -Tests` 로 `ember_top_mini_row_smoke`,
   `ember_round_presentation_smoke`, `ember_scoreboard_currency_smoke` 를 돌리고 실제 exit·종료 줄을 남긴다.
   기존 단언 중 숫자 텍스트를 기대하던 것(`"7"`, `"7/12"`, `"6/12"`, draw 영수증 17/20/13/18/29)은 전부 개정 대상이다.
2. 역방향 3종: (a) 상태 키에서 `player_max` 제거 → RED, (b) `_draw_ember_hud` 호출 복원 → 새 단언 RED,
   (c) 꺼진 자리 실루엣을 받침 대신 단독으로 → 휘도 게이트 RED.
3. `tools/run_warning_scan.ps1 -AllowDuringPlay -Paths` 접촉 파일 전수, 경고 0.
4. `tools/run_headless_load_check.ps1 -AllowDuringPlay`.
5. `git diff --check`.
6. Vulkan 캡처 3해상도 × (7/7 만석, 4/7 부분, 12/12 만석, 8/12 부분, 차감 중간, 0 도달, 좌상단 통화 HUD).
   **부분 상태 캡처 필수** — 만석만 찍으면 꺼진 자리 결함이 통째로 숨는다(9/11 실사고).
7. CI/pre-push 락스텝 대조.

## 범위 밖

전투 규칙·승패 판정·이동·스킬·점수, 중앙 LED 스코어보드 재디자인, 지도 화면 불씨 표시,
`defeat_settlement_screen` 정산 요약, 경로 픽업 아이콘, 새 에셋·새 씬 노드·새 Signal.

## 보고

변경 파일 목록과 각 파일에서 무엇을 왜 바꿨는지, 휘도 전후 표(3해상도 × 부분 상태 2),
draw 수 표와 새 상한 근거, 씰 정/역 라인, 캡처, 브랜치 tip SHA.
