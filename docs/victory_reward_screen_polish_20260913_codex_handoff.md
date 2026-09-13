# 지시문 — 승리 보상(전리품) 화면 4항목 다듬기 (R1~R4, Codex 1배치)

발행: 관제탑 2026-09-13. 원문: 사용자 스크린샷 피드백(2728×1663 실창, 4카드 + 현재무공 강화 원장 + 능력치 띠 + 계속하기).
기준 HEAD: 발행 커밋 이후 최신 HEAD(`d67670b36` 이후). 격리 워크트리 신규 `codex/victory-reward-polish-20260913`.
**금지**: 본 트리(`D:/main/bosspong`) 편집·통합·푸시·헤드리스 `--import`. 자기 브랜치에 **커밋** 후 SHA 보고. 착지는 관제탑.
레인: 코드·레이아웃·씰·픽셀 QA 전부 이 배치. 비트맵 개정 없음(R2 의 빈 정보칸 처리는 사용자 결정 대기, 아래).

## 사용자 원문 (4항목)

1. "승리 보상" 글자가 (상단 띠와 카드 사이에 끼어) 가려져 안 보임 → **작게 "전리품 보상"** 이라고 적을 것.
2. "현재무공 강화하기" 원장 우측의 `선택 대기: 0 / 무공 골드: 0 / 슬롯 7/7 / 강화·비소모 무공만` → **없앨 것**.
3. 능력치 띠 제목 "플레이어 능력치" → **"<캐릭터 개인명> 능력치"** (예: `한미량 능력치`).
4. 하단 "계속하기" 버튼이 작음 → **더 크게**.

## 관제탑 실측 (줄번호 d67670b36)

- 제목: `scripts/tower_ascent/tower_reward_pick_localization.gd:6-9` `TEXT.title.ko = "승리 보상"` → 뷰모델 `"title"`
  (`tower_reward_pick_state.gd:411`) → `scripts/hud/runtime_perk_reward_screen_renderer.gd:191-215`: `layout.title_pos` 를
  `_titles._fit_tower_reward_title_position`(카드 위로 올림) 한 뒤 **`board_rect`(상단 띠) 아래로 다시 내려**(`:203-208`, 현판 반높이
  ≥36 + 12px) `_titles._draw_title`(큰 현판, 폰트 34~58) 로 그린다. 상단 띠가 있으면 현판이 카드 뒤로 들어가고 카드가 나중에 그려져 가려진다
  (스크린샷 재현). `balance_rows`(`:216-224`) 는 `board_rect` 가 있으면 그리지 않지만 `acquisition_rows`(`:225-231`) 는 `balance_rows` 좌표에서
  파생되므로 제목 좌표를 바꾸면 그 자리도 같이 확인.
- 레이아웃: `scripts/characters/runtime_perk_choice_layout.gd:73-152` `build_layout` — `card_y = group_top + title_to_card(86×scale)`,
  `group_top = max(24, …)`, `title_pos.y = max(72, card_y - clamp(view.y×0.145, 105, 160))`. 상단 띠 `board_rect` 는
  `tower_reward_pick_state._get_top_bar_layout()`(`:1888`) → `scoreboard_renderer.get_top_bar_layout()`.
- 원장 우측 정보칸: `scripts/hud/runtime_perk_status_panel_renderer.gd:357-378` — `counter_rect` 는 보상 경로(`owner_raw_projection=true`
  → `fb24_panel`)에서 `_fb24_reward_panel.information_rect(rect)`(비트맵 `assets/ui/hud/fb24_d/reward_upgrade_panel_imagegen_v1.png` 의
  `INFO_SOURCE` 칸, `scripts/ui/fb24_reward_panel_drawer.gd:7,44`), 비보상 경로에선 `draw_status_counter_board`. 그 위에
  `선택 대기: %d`(`:365`)·`무공 골드: %d`(`:366`)·`슬롯 %d/%d`(`:376`)·`get_full_slot_hint()`= "강화·비소모 퍽만"(`:378`, `:1204`) 을 그린다.
  호출자 2곳: 보상 화면 `runtime_perk_reward_screen_renderer.gd:310-340`(`owner_raw_projection=true`), 레거시 퍽 선택 오버레이
  `runtime_perk_overlay_renderer.gd:1013`(기본값 false).
  씰: `tests/runtime_perk_traditional_choice_ui_smoke.gd:299` 가 소스에 `"무공 골드: %d"` 문자열 존재를 요구.
- 능력치 띠 제목: `scripts/hud/runtime_perk_stats_panel_renderer.gd:355-375` `draw_cached_player_stat_rows(canvas, font, "플레이어 능력치", …)`
  (제목은 `character_info_overlay_stats_presenter.gd:1546` `_draw_text_xy` 에서 `LanguageSettings.translate_text` 를 통과). 같은 리터럴이
  `character_info_overlay_core.gd:860`·`character_info_overlay_stats_presenter.gd:1285`(TAB 캐릭터 정보창)·
  `character_info_overlay_prewarm_presenter.gd:248`(프리웜 측정)에도 있으나 **이번 범위는 보상 띠(`runtime_perk_stats_panel_renderer`)만**.
  개인명 정본: `scripts/hud/character_info_overlay_owner_state.gd:75-92` `CHARACTER_PERSONAL_NAMES`(smasher 한미량·viper 세린·soldier 호란·
  blacksmith 벼리·optimus 이오) + `character_display_name_from_owner(owner, character_type)`, 타입은
  `character_type_from_owner(owner, character_runtime)`(`:70`, `selected_character_type` 필드). 띠는 `owner = runtime_state.get_stats_context_owner()`
  (`runtime_perk_stats_panel_renderer.gd:327`) 를 이미 들고 있다.
- 계속하기: `scripts/tower_ascent/tower_reward_pick_state.gd:34-35` `CONTINUE_SIZE = (220, 42)`, `CONTINUE_BOTTOM_MARGIN = 34`,
  `get_continue_rect(:482-493)`(top = `hint_pos.y + 5`, 하한 `view.y - margin - size.y`), `_get_reward_footer_reserve(:1988) = size.y + margin`
  → `build_layout` 의 `footer_reserve` 로 들어가 **능력치 띠 예산(`stats_budget`)을 같은 px 만큼 깎는다**. 그리기
  `runtime_perk_reward_screen_renderer.gd:387-406`(크롬 `draw_chrome` + 글자 22px, 베이스라인 `+28` 하드코딩) + 좌측 상태문 `:407-414`.
  씰: `tests/tower_reward_pick_smoke.gd:1855-1866` — LIVE 2020×1246 4카드에서 `stats_budget ∈ [MIN, MIN+32]` 와 continue 가 띠 아래·뷰 안.
  관제탑 산술: LIVE 4카드 `stats_budget ≈ 305`(footer 76) → footer 92(높이 58) 면 ≈289, MIN(≈269~273) 위. 760×750 은 3·4카드 모두 이미 MIN
  미만이라 띠 없음(현행과 동일). **딱 붙인 예산 상한 함정**: 높이를 58 넘게 키우거나 margin 을 늘리면 LIVE 띠가 사라진다. 실행 시 실측값 보고.

## R1 — 작은 캡션 "전리품 보상"

1. `tower_reward_pick_localization.gd` `title.ko = "전리품 보상"`. 타 로케일은 임시안(사용자 다국어 검토 대기 표기): en `Spoils`, zh `战利品奖励`,
   ja `戦利品報酬`, es `Botín de victoria`, pt-BR `Espólio da vitória`, ru `Трофеи победы`.
2. `runtime_perk_reward_screen_renderer.gd:191-215`: **보상 화면은 큰 현판을 그리지 않는다.** `board_rect.has_area()`(상단 띠가 있는 생산 경로)
   이든 아니든 보상 화면 제목은 작은 캡션 1줄: 폰트 `clampi(round(20×reward_title_scale), 16, 22)`, 금색(`Color(0.93, 0.80, 0.50)` 계열,
   `runtime_perk_title_renderer` 의 현판 글자색 재사용), 그림자/발광 없음 또는 1px 그림자만. 위치: x 중앙, y 는 **상단 띠 바닥과 첫 카드 상단
   (선택 리프트 반영한 drawn_y, `_fit_tower_reward_title_position` 의 계산 그대로) 사이의 중점**. 그 틈이 `font + 6` 보다 좁으면
   `board_rect.end.y + 4` 아래 붙이고 카드와 겹치는 건 허용하지 않는다(카드보다 **먼저** 그려지므로 겹치면 또 가려진다). 상단 띠가 없으면
   `title_pos`(레이아웃) 자리에 같은 캡션.
3. 캡션 사각(`Rect2`)을 뷰모델/리시트에 노출(`title_caption_rect`)해 씰이 (a) 카드 4장 어느 것과도 `intersects` 아님 (b) `board_rect` 와 겹치지 않음
   (c) 글자 크기 ≤ 22 를 검사. `acquisition_rows` 위치가 캡션과 겹치지 않는지도 같이 씰.
4. `_titles._draw_title`(현판)·`TITLE_FONT_SIZE` 는 다른 진입점(일반 퍽 선택·탑 시작)이 쓰므로 **삭제/변경 금지**.

## R2 — 원장 우측 정보칸 글자 제거 (보상 경로)

1. `runtime_perk_status_panel_renderer.gd:357-378`: `fb24_panel`(보상 경로)이면 `선택 대기`·`무공 골드`·`슬롯 n/m`·가득 힌트 4종을 **그리지 않는다**.
   레거시 `draw_status_counter_board` 경로(`runtime_perk_overlay_renderer.gd:1013`)는 그대로 둔다(생산 도달 여부를 조사해 보고에 적되 이번엔 손대지 말 것).
   → `tests/runtime_perk_traditional_choice_ui_smoke.gd:299` 씰은 그대로 GREEN 이어야 한다.
2. 비트맵의 빈 정보칸(`INFO_SOURCE` 틀)은 **이번엔 비워 둔다**. 사용자 결정 대기: (a) 빈 틀 유지 / (b) 비트맵 개정으로 틀 제거+슬롯 트레이 확장
   (Codex 비트맵 레인 별건). 보고서에 빈 틀 캡처를 넣어 판단 자료로.
3. 슬롯 가득 상태 안내는 카드 비활성 사유 `perk_slot_limit`("무공 슬롯이 가득 찼습니다") 가 이미 담당 — 회귀 없음 확인(가득 스냅샷 씰 1건).
4. 씰: 보상 경로 드로우 리시트에 `status_counter_text_count == 0`, 레거시 경로에서 > 0 (반증 레그).

## R3 — "<개인명> 능력치"

1. `runtime_perk_stats_panel_renderer.gd:355-375`: 제목 문자열을 `_refresh_stats_rows` 시점(또는 owner 변경 시)에 1회 조립해 캐시하고 매 프레임
   문자열 포맷 금지(GRT-003). 조립: `CharacterInfoOverlayOwnerState.character_display_name_from_owner(owner,
   CharacterInfoOverlayOwnerState.character_type_from_owner(owner, character_runtime))` — `character_runtime` 은 띠가 이미 접근 가능한
   레지스트리에서 `character_info_overlay_owner_state.skill_config` 와 같은 방식으로 얻고, 없으면 `null`(폴백 정규화).
2. 다국어: `_draw_text_xy` 가 `translate_text(전체 문자열)` 을 호출하므로 "한미량 능력치" 통째로는 번역표에 없다. `LanguageSettings` 의 기존
   접두 패턴(`language_settings.gd:1025-1048` "선택 대기: " 방식)이나 포맷 키로 `"{name} 능력치"` → en `"{name} Stats"`, zh `"{name} 能力值"`,
   ja `"{name} 能力値"`, es `"Atributos de {name}"`, pt-BR `"Atributos de {name}"`, ru `"Характеристики: {name}"` 를 추가(임시안 표기).
   개인명 자체는 `CHARACTER_PERSONAL_NAMES` 가 로케일별로 이미 어떻게 번역되는지 확인해 같은 경로를 따른다.
3. TAB 캐릭터 정보창(`character_info_overlay_core.gd:860` 등)은 헤더에 개인명이 이미 있으므로 **이번 범위 밖**(사용자 확인 대기 항목으로 보고).
4. 씰: smasher 와 viper 스냅샷 2개로 제목이 `한미량 능력치`·`세린 능력치` 로 갈라짐 + 리터럴 "플레이어 능력치" 가 보상 띠 드로우에 안 나옴(반증 레그).
   `runtime_perk_stats_panel` 프리웜/측정 캐시가 제목 폭을 재는 곳이 있으면 새 제목으로 재측정.

## R4 — 계속하기 확대

1. `tower_reward_pick_state.gd:34` `CONTINUE_SIZE = Vector2(300.0, 58.0)`(폭 +36%·높이 +38%), `CONTINUE_BOTTOM_MARGIN` 은 34 유지.
   글자 22 → 28, 베이스라인 `+28` 하드코딩 → `rect.position.y + rect.size.y×0.5 + font×0.36` 로 높이 파생.
2. 실측 보고: LIVE 2020×1246 4카드 `stats_budget` before/after(≈305→289 예상) 와 `STATS_BAND_MIN_HEIGHT`, 띠 행 수(`tower_training_stats_visible_capacity`)
   변동 0 확인. 띠가 MIN 아래로 내려가면 높이를 52 로 줄이고 다시 잰다(margin 축소는 하단 아이템 트레이와 붙으므로 최후 수단).
3. 좌측 상태문(`:407-414`)·힌트 "카드를 여러 장 살 수 있습니다"(`hint_pos`) 가 커진 버튼과 겹치지 않음 + 뷰 안 + 띠 아래 — 기존 씰(`:1861-1866`)에
   크기 하한(`size.x ≥ 300`, `size.y ≥ 58`) 을 더한다. 하단 액티브 아이템 트레이("1·2" 칸)와의 겹침이 현행보다 늘지 않는지 픽셀로 확인.

## 검증 게이트 (모두 래퍼 exit/터미널 줄 보고)

- 포커스 스모크: `tower_reward_pick_smoke`, `runtime_perk_traditional_choice_ui_smoke`, `fb24_d_chrome_smoke`, 새/개정 씰의 RED 반증(각 항목 1회 토글).
- `./tools/run_headless_load_check.ps1`, `./tools/run_warning_scan.ps1 -Paths <touched .gd>`, `git diff --check`.
- Vulkan 픽셀 QA before/after: 760×750 과 2728×1663(사용자 창) 두 해상도, 4카드 + 띠 표시 상태, smasher·viper 각 1장.
  판정 4개: 캡션이 띠와 카드 사이에 온전히 보임 / 정보칸 글자 0 / 띠 제목 개인명 / 버튼 300×58 이상. 캡처는 `docs/art_candidates/victory_reward_polish_20260913/qa/`.
- 보고서: `docs/victory_reward_screen_polish_20260913_codex_report.md` — SHA, 실측표(stats_budget·캡션 rect·버튼 rect), 게이트 줄, 사용자 결정 대기 2건(R2 빈 틀·R3 TAB 창).
