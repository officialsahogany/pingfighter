# 지시문 불씨 전광판 배치 7-A — 두루마리 판을 좌우 2개에서 가운데 1개로 (Codex, 비트맵 크롬 v2 + 판 레이아웃 재앵커)

발행: 관제탑 2026-09-12. 선행 = 배치 6 `8d93c0ea0`(불씨 나열 전광판) · v3 `510543c37`(그린 불꽃 아틀라스·소멸 v2) · `41d2a11e2`/`5d6d275ca`(소멸 0.5초 지연·효과음) ·
fb24-E `3fde0dd26`(승리 시 보스 불씨 → 무혼 수렴, `ember_victory_fx_host.gd`).
사용자 요청(9/12, 레퍼런스 그림 첨부): **"라운드 한지 전광판도 박스 2개에서 가운데 1개로 변경"** — 두루마리 종이 위의 좌우 두 창을 없애고 **가운데 창 하나**로 바꾼다.
짝 배치 = 7-B(`docs/ember_victory_muhon_row_claude_handoff.md`, 최종 승리 무혼 나열·HUD 귀속 연출, Claude 절차 레인). 두 배치는 서로 다른 트리에서 병행하고 착지는 관제탑이 한다.
기준 HEAD: 발행 커밋의 부모(`5b3a6ebf7` 이후 최신 HEAD). 브랜치 신규 `codex/ember-scroll-single-window-20260912`.
워크트리는 **새로 만들지 말고 착지 끝난 트리를 재사용**한다: `C:/codex_gate_trees/m7_viper_73c911437_20260911`
(`codex/m7-viper-physics-20260911` 은 `73c911437` 로 착지 완료 · `.godot/imported` 2,772 · 추적 M 296건은 전부 LFS 유령 M(폰트·BGM, 건드리지 말 것) · Godot 미점유, 관제탑 9/12 실측).
그 트리에서 `git switch -c codex/ember-scroll-single-window-20260912 <기준 HEAD>` 후 작업. switch 가 LFS 유령 M 경로 때문에 거부되면 **discard 금지**, 막힌 경로를 보고. 트리당 Godot 1개.
★ 그 트리 tip 이후 `godot/assets`·`godot/shaders` 변경 경로의 `.import` `dest_files` 를 뽑아 본 트리 `D:/main/bosspong/godot/.godot/imported` 에서 **해당 md5 파일만 robocopy** 로 시딩한다
(본 트리 에디터가 열려 있으니 본 트리 headless `--import` 금지; 격리 트리 자체의 headless `--import` 는 허용 = 새 크롬은 격리 트리에서 임포트). 씰·헤드리스 로드는 시딩 없이 먼저 돌려도 된다.
**금지**: 본 트리(`D:/main/bosspong`) 편집·통합·푸시. 자기 브랜치에 **커밋** 후 tip SHA 보고. 레인 플래그(`D:/tmp/stutter_audit_0902/LANE_BUSY.flag`) 있으면 Godot 게이트 대기.
서사·대사·새 문구 신설 금지. 새 효과음 금지. FLUX 금지(imagegen, 필요 시 Gemini 예외).

## 레퍼런스 그림(사용자 첨부, 파일 없음 — 말로 고정)

같은 두루마리(검은 축·오방색 리본·상단 "제 5합 종료"·좌 명판 "세린"(붉은 강조)·우 명판 "각시탈"·하단 "결" 인장 + 좌 "불씨" / 우 "보스 불씨 0")인데,
종이 가운데에 **창이 하나만** 있다. 창은 좌우 두 창이 있던 자리를 합친 폭의 가운데 부분에 놓이고, 얇은 먹선 테두리에 **네 모서리와 상·하 중앙에 금빛 매듭 장식**이 붙는다.
관제탑이 그림에서 잰 창 바깥선 비율(두루마리 텍스처 rect 기준, ±0.02): **x 0.25~0.75, y 0.30~0.68** (폭 0.50, 높이 0.38). 상단 명판·하단 인장 판·축·종이 결은 그대로다.
(그림 안의 보라 구슬 3개는 7-B 연출 대상이지 크롬이 아니다 — 크롬 v2 에 구슬을 그리지 마라.)

## 현재 상태 (기준 HEAD, 관제탑 실측)

- 두 창은 **비트맵에 그려져 있다**: `godot/assets/sprites/hud/round_result_hwangyeokjeon_scroll_imagegen_v1.png`(1601×897, LFS; 형제 `_source`/`_alpha` + 각 `.import`).
  로더 = `scripts/hud/scoreboard_overlay_frame_renderer.gd:5 SCROLL_TEXTURE_PATH`, `_init()` 에서 `ProjectResourceLoader.load_texture` 동기 로드(부트 워밍 플랜이 ScoreboardRenderer 를 만들어 첫 합 종료 전에 채워짐),
  `draw()` 가 `draw_texture_rect` 로 `scroll_draw_rect` 에 통째로 그린다. 폴백 `_draw_fallback_scroll` 은 절차 종이.
- 판 좌표는 코드가 비율로 든다: `scripts/hud/scoreboard_overlay_score_panel_renderer.gd:712 _get_score_field_rect(board_rect, boss_side)` = 좌 x 0.165 / 우 x 0.532, 폭 0.303, y 0.305, 높이 0.420(board 기준).
  이 두 rect 를 `draw()`(:61) 가 `_draw_panel_atmosphere` ×2(:720, 안개·산·구름·모서리 표식) → `_draw_center_divider`(:863, 판 중앙 세로선+꽃잎 장식) →
  `_draw_ember_panel`(:131, 불씨 나열) 또는 `_draw_ink_score` ×2(7점제 붓숫자) → `_draw_victory_seal`(:1008, 득/승 인장, 앞선 쪽 판 우상단)에 넘긴다.
  7점제 최종 승리의 감산 연출 `_draw_deduction_presentation`(:155, minus_reveal/score_mirage/deduction_reveal)도 같은 두 rect 를 쓴다.
- 불씨 나열 드로어 `scripts/hud/scoreboard_overlay_ember_panel_renderer.gd`: `draw(canvas, player_rect, boss_rect, payload, timer, player_alpha, boss_alpha, static_lod)`(:81),
  `flame_size(field, count)`(:106, 아틀라스=정사각 쿼드, `needed = quad*0.62*(cols-1)+quad*0.80` 맞춤), `flame_center(field, count, index, size)`(:128, 피치 min(0.95W/cols, 0.96quad) ≥ 0.62quad, 2행 gap 0.86).
  씰 `tests/ember_scoreboard_flame_panel_smoke.gd` 가 판 안 포함(containment)·양쪽 공통 크기·5:2 본체 ≥ .28H·7:3 2행 ≥ .21H·예산(정지 ≤19/연출 ≤50) 을 묶는다.
- 최종 승리 변환(`scoreboard_state.is_ember_victory_transform_active()`) 중에는 판 드로어를 아예 건너뛰고(`scoreboard_overlay_renderer.gd:127-129`) `EmberVictoryFxHost` 가 화면 공간에 그린다 —
  이 배치는 그 호스트를 건드리지 않는다(7-B 소유). 단 호스트가 창 비율 상수 `WINDOW_RATIO` 를 가지게 되면(7-B) 착지 때 관제탑이 실측값으로 맞춘다 → **실측 창 rect 를 보고에 반드시 적어라**.

## 작업

### A. 크롬 v2 비트맵 (`round_result_hwangyeokjeon_scroll_imagegen_v2.png`, `.claude/skills/ui-hud-generation/SKILL.md` 경로)

- v1 을 **원본으로 편집(inpaint)** 한다: 마스크 = 두 창과 가운데 꽃잎 장식을 덮는 영역(텍스처 기준 x 0.14~0.86, y 0.28~0.75). 마스크 밖(축·리본 자리·명판·인장 판·종이 결·알파)은 **바이트 동일**이어야 한다
  (마스크 밖 픽셀 diff = 0 을 씰로). 종이 결은 마스크 안에서도 이어져야 한다(이음선 없음).
- 창 하나: 바깥선 비율 위 값(±0.02), 얇은 먹선 두께·색은 기존 명판 판과 동일 계열, 모서리 4곳 + 상·하 중앙 금빛 매듭 장식(레퍼런스 문법). 창 안은 빈 종이(구슬·불꽃·숫자 없음).
- 산출: `_source.png`(생성 원본), `_alpha.png`(정리), 런타임 `v2.png` + `.import`(v1 과 같은 임포트 옵션), 크기 1601×897 유지. v1 파일은 지우지 말고 남긴다(폴백·비교용).
- 레퍼런스 대비 수용: 관제탑 육안 2배 확대 + 아래 게이트.

### B. 창 rect 정본 + 판 재앵커 (UI-009: 실측 안쪽 rect 가 권위)

- `scoreboard_overlay_frame_renderer.gd` 에 상수 `SCORE_WINDOW_RATIO: Rect2`(바깥 먹선) 와 `SCORE_WINDOW_INNER_RATIO: Rect2`(먹선 안쪽 종이) 를 **v2 픽셀 실측**으로 박고,
  `static func get_score_window_rect(board_rect) -> Rect2` / `get_score_window_inner_rect(board_rect)` / `get_score_half_rect(board_rect, boss_side) -> Rect2` 를 둔다.
  반쪽 = 안쪽 rect 를 세로 중앙선 기준으로 나누되 중앙 매듭 폭만큼 gap(안쪽 폭의 0.03, 실측으로 조정)·좌우 여백(0.02)을 뺀다.
- `score_panel_renderer._get_score_field_rect` 는 이 헬퍼로 위임(비율 리터럴 삭제). `_draw_center_divider` 는 크롬이 매듭을 그리므로 **세로선·꽃잎을 끄거나 창 안 세로 중앙선만 얇게 남긴다**(둘 중 하나, 캡처로 결정·보고).
  `_draw_panel_atmosphere` 는 반쪽 rect 마다(안개 rect 가 창 먹선을 넘지 않게 grow(-6) 유지), `_draw_victory_seal` 은 앞선 쪽 반쪽의 우상단, 감산 연출 3단계도 반쪽 rect 에서 동작.
- 불씨 나열: `flame_size`/`flame_center` 는 반쪽 rect 를 그대로 받으면 되지만 폭이 0.303 → 약 0.22 로 줄어 **14개(플레이어 최대)·8개(보스 최대)** 가 2행으로 갈리는 지점이 앞당겨진다.
  공통 크기 계약(양쪽 동일 quad)·포함·인장 여백은 유지하고, 씰 게이트(5:2 ≥ .28H 등)를 새 폭에 맞춰 **근거와 함께** 재조정한다(게이트를 낮출 땐 2배 확대 캡처로 가독성 근거).
  7점제 붓숫자(F5 직접 진입·연습·온라인)도 반쪽 안에 들어가야 한다(`build_score_number_layout` 폭 캡).
- 씰 대상 rect 를 만드는 곳이 하나가 되어야 한다(GRT-022 문법: 그리는 자리와 판정 자리 한 정본).

### C. 씰·QA

- `tests/ember_scoreboard_flame_panel_smoke.gd`: 포함 판정을 새 반쪽 rect 로, 게이트 재조정, `scoreboard_hwangyeokjeon_scroll_smoke.gd`(크롬 로드·경로 v2)·`scoreboard_overlay_renderer_budget_smoke.gd`·
  `scoreboard_result_focus_side_smoke.gd`·`ember_scoreboard_currency_smoke.gd` 전부 GREEN. 새 씰 1건: `scoreboard_scroll_single_window_smoke.gd` — (a) v2 텍스처 1601×897·마스크 밖 v1 과 바이트 동일,
  (b) 헬퍼 rect 가 창 안쪽에 있고 좌/우 반쪽이 겹치지 않으며 중앙 gap 을 둔다, (c) 14:8·7:3·1:1·5:2 불씨 나열이 전부 반쪽 안, (d) 7점제 10:9 붓숫자가 반쪽 안, (e) 감산 3단계 rect 가 반쪽 안,
  (f) 역방향 RED 1건(헬퍼를 v1 비율로 임시 되돌리면 (c) 또는 (d) 가 RED). 락스텝: CI(`.github/workflows/godot-ci.yml`)·`godot/tools/run_pre_push_checks.ps1` 동시 등재.
- 픽셀 QA: `godot/tools/run_ember_scoreboard_flame_panel_qa.ps1 -Resolution 2020x1246` 과 `760x750`(`-SkipPerf` 가능) + `tools/analyze_ember_scoreboard_flame_panel_qa.py` 에 `--revision v4`
  (painted 게이트는 v3 그대로, 기준 rect 만 반쪽으로; 바뀐 게이트는 문서화). 추가 캡처: 7점제 라운드 전광판 1장, 7점제 최종 승리 감산 3단계 각 1장, 불씨 라운드 7:3 정지·소멸 0.35·정착 각 1장,
  최종 승리 변환 1장(창 안이 비어 있고 기존 무혼 수렴이 창 중앙에 오는지 — 7-B 전이라 현재 연출 그대로면 통과). 각 캡처에 창 먹선을 넘는 내용물 0(GRT-057 문법: 크롬 뒤 평면 rect 없음).
- 게이트: 경고 스캔(-Paths 터치 파일) 0 · headless load · diff --check · 락스텝 comm 일치 · 부트 프리웜 스텝 수 무변경(로더 키 동일, 경로만 v2).

### D. 보고

tip SHA · v2 실측 창 rect(바깥/안쪽, 비율과 px) · 반쪽 rect 식 · 재조정한 게이트 표(전/후·근거) · 캡처 목록(경로) · 씰 정/역 로그 · 경고/로드/diff/락스텝 결과 ·
마스크 밖 바이트 동일 증명(해시). 문구 1건=한 줄. 착지는 관제탑이 한다(본 트리 편집 금지).

## 범위 밖

최종 승리 무혼 나열·HUD 귀속 연출(7-B), 상단 띠 크롬·상단 줄 조각, 명판·인장 판·푸터 문구, 새 효과음, 스테이지 클리어 두루마리(`stage_clear_result_hwangyeokjeon_scroll_imagegen_v2.png` 는 별개 자산 — 손대지 않는다).
