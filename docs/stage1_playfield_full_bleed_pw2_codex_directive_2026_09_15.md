# PW-2 — 스테이지1 풀블리드 전장: 폭 1334·여백 0·내부 테두리 제거·HUD 전장 좌표 재앵커·액티브 슬롯 우측 세로·보스 카드 상단·HUD 오브 = 공 범퍼 (Codex 지시문, 2026-09-15)

기준선: 본 트리 `eb384d42d`(PW-1 착지) 이후 최신 HEAD(작업 시작 시 재스냅샷하고 보고서에 명시).
**격리 워크트리·격리 브랜치 `codex/stage1-playfield-full-bleed-20260915` 에서 작업하고 커밋해
SHA 를 보고하라. 본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.**
★새 완전시딩 워크트리를 만들지 마라. PW-1 을 만든 `C:/codex_gate_trees/frame_cost_p1_20260911`
이 `git status --porcelain` 0 이면 기준 HEAD 로 옮겨 재사용하라. 아니면 손대지 말고 보고하라.
보고서: `docs/stage1_playfield_full_bleed_pw2_report_2026_09_15.md` (브랜치 안에 커밋).
배치 A(레이아웃·시각) → 배치 B(범퍼 물리) 순서. B 는 A 의 장애물 geometry 함수에 의존한다. 같은 브랜치, 커밋 분리.

## 0. 사용자 결정 (2026-09-15, 목업 첨부로 확정)

PW-1(폭 1000, 필러 유지)을 본 뒤 사용자가 레퍼런스 목업(1680x941, 16:9)을 다시 제시했다. 결정 4건:

| # | 결정 | 목업 근거 |
| --- | --- | --- |
| 1 | **내부 테두리 완전 제거.** 단청 띠·절차 테두리·테두리 그림자·경계 광택·나무 틀 전부. 바닥이 장식(구름·매화·산) 아래로 화면 끝까지 이어진다 | 전장 경계선이 한 줄도 없다 |
| 2 | **액티브 아이템 슬롯을 하단 → 우측 세로**로. 적(보스) 활주구슬(우상)과 플레이어 활주구슬(우하) 사이 | x≈1580..1640, y≈370..610 의 3칸 세로 트레이 |
| 3 | **좌측 보스 스킬카드 트레이를 위로** (상단 띠 바로 아래, 좌상단) | x≈30..200, y≈60..180 |
| 4 | **HUD 오브가 공과 충돌한다(범퍼).** 대상 6종: 플레이어 기력구슬(큰 0/500 오브)·초식구슬(작은 스킬 오브 전부)·플레이어 활주구슬(우하 빨강)·액티브 아이템 슬롯 트레이·좌상단 스킬카드 HUD·보스 초식구슬(우상 보라 오브 = 적 활주구슬로 해석, 관제탑 가정 A7) | HUD 가 전장 위에 떠 있으므로 겹침을 결함이 아니라 핀볼 범퍼로 만든다 |

### 관제탑 가정 (사용자 미확정, 착지 전 확인 대상)

- **A1 폭 1334** = 16:9 × 높이 750(1333.33 반올림, 짝수). `STAGE1_PLAYFIELD_WIDTH` 상수 하나만 바뀐다. 패들 커버율 155/1334 = 11.6%(760 은 20.4%). 밸런스 상수 무변(PW-1 계승).
- **A2 세로 여백 0**(와이드 모드에서만): 목업은 전장이 상하 화면 끝까지 닿고 상단 띠가 전장 위에 겹친다. 16:9 에선 보스 갓(스프라이트 y≈24..)이 상단 띠(전장 y 0..~40) 아래로 들어간다 — 보스 히트박스 y=25..65 의 위 11 단위만 가려진다. 보스 y 는 밸런스라 안 옮긴다. 16:10(2560x1600)은 상하 80px 띠가 남는다(가로 한계).
- **A3 장식은 바닥 위**: 구름·나무·나비 층을 와이드 모드에서 플레이필드 **뒤가 아니라 뒤+앞**(오버레이 패스)에 그려 전장 가장자리 안쪽 ~90 단위까지 들어오게 한다. 목업의 매화·구름이 바닥 위에 있다. 공이 그 아래를 지나도 된다(가장자리 90 단위, 반투명 층).
- **A4 필러 앵커 미러 규칙**: 필러에 붙어 있던 요소는 와이드 모드에서 같은 오프셋으로 전장 **안쪽**에 앉는다(왼쪽 `x = -k` → `x = +k`, 오른쪽 `x = W + k` → `x = W - k`, y 불변). 목업 실측 좌표(§1.4)가 우선하고, 표에 없는 요소는 미러 규칙.
- **A5 범퍼 반사 = 벽과 같은 완전 탄성**: 속도 크기 보존, 법선 반사. 오브는 원, 트레이/카드는 사각. 히트 사운드는 `play_wall_hit` 재사용, 시각 피드백은 오브 링 0.25초 밝기 펄스(최소치, Codex). 고급 범퍼 FX 는 착지 후 Claude 절차 레인.
- **A6 보스 예측 모델은 범퍼를 모른다**(v1). GRT-009 계열: 예측이 실 공 모델과 갈라지는 걸 알고 수용. 후속에서 원 반사를 예측에 넣는다.
- **A7 "보스 초식구슬" = 우상 보라 오브**(현행 보스 활주 토큰 오브, 목업 2/2). 사용자가 다른 걸 뜻했다면 문자열만 바뀐다.
- **A8 ROUTE_AIM 760 스냅·탑 비전투 760·온라인 무변** (PW-1 A6 계승). 모바일 레이아웃(`_is_mobile_runtime`) 은 이 슬라이스 범위 밖 — 데스크톱만.

## 1. ★현행 구조 (관제탑 실측 — 재조사 금지, 기준 `eb384d42d`)

### 1.1 PW-1 이 남긴 손잡이

- 폭 정책 `core/battle_playfield_width_policy.gd`: `STAGE1_PLAYFIELD_WIDTH := 1000.0`, `get_width(owner)`, `apply_stage_entry`, `sync_frame`. 모든 빌더가 이것만 읽는다. **A1 은 이 상수 하나.**
- 레이아웃 `core/battle_view_layout.gd:828-853 build_game_layout(view_size, w, h)`: `render_margin_y = max(floor(view.y*0.065), 30)` 상하 대칭. A2 는 여기에 폭 정책 훅을 단다(§2.1).
- 와이드 모드 HUD 순서: `core/battle_scene_pillar_draw_pass.gd` 가 `defer_pillar_hud_until_after_playfield`(폭>760) 를 컨텍스트에 넣고, `stages/stage1/stage1_pillar_scene_drawer.gd:87-89` 가 HUD 를 건너뛰며, `core/battle_scene_drawer.gd:111-112` 가 플레이필드 직후 `_draw_pillar_hud_scene` 로 그린다. 장식 오버레이(A3)는 이 자리(플레이필드 뒤, HUD 앞)에 끼운다.
- 필러 UI 앵커 `hud/stage1_pillar_ui_layout.gd:_build_layout`: `left_center = (offset.x - 95*s, offset.y + size.y - 65*s)` 를 PW-1 이 `maxf(…, 149*s)` 로 클램프, `right_center_x = offset.x + size.x + right_margin + 55*s`(`get_right_orb_center_x`), `boss_right_top_center = (right_center_x, offset.y + 70*s)`. `s = game_size.y / height`. 호출자가 여럿이고 context 가 다르다(PW-1 §2.4) — 앵커는 `game_offset/game_size(/width)` 만으로 계산.
- 스킬 오브 궤도 `hud/smasher_skill_orb_layout.gd`: 게이지 중심 + `base_angle/angle_step`(165/33, 세린 155/32) 로 슬롯 중심을 만들고 `get_cluster_bounds(center, orb_radius, s, ctx)` 가 rect 를 준다. 오브 반지름 `PLAYER_SKILL_ORB_RADIUS 24`, 게이지 `PILLAR_ORB_RADIUS_BASE 55`.
- 액티브 슬롯 `hud/active_item_hud_layout.gd:22-140 build_layout(view, offset, size, gameplay_width, count, cap)`: 가로 슬롯(42 base, margin 2, padding 4) 을 **하단 띠**(`bottom_pillar_y = offset.y + size.y`) 가운데에, 모바일은 측면 rect. 결과 `slot_rects`/`main_box_rect`/`overflow_box_rect` 를 렌더러·상호작용 컨트롤러·튜토리얼 힌트·툴팁이 읽는다. 세로 변형은 없다.
- 보스 스킬카드 `stages/common/boss_skill_card_hud_spec.gd:138-155 resolve_tray_stack_start_y`: `top_limit`(통화 띠/퍽 스트립 아래)와 `safe_bottom`(스킬 군집 위) 사이 **가운데 정렬**. `:191-201 get_tray_rect` 는 왼쪽 필러 rect 와 교집합 — 와이드에선 필러가 없으니 교집합이 0 이 된다(★수정 필수). `stage1_pillar_hud_scene_drawer.gd:828-869` 가 avoid rect·top_limit 을 만든다.
- 테두리 그리기(제거 대상): `stages/stage1/stage1_playfield_renderer.gd:155 _draw_stage1_border`(단청 비트맵 `FloorArtExtension.draw_border` / 절차 `_draw_stage1_danjeong_border`), `:156 STAGE1_POST_BORDER_SHADOW` 전면 rect, `:149 _draw_stage1_floor_vignette`→`:295 _draw_stage1_vignette_frame`, `:224 _draw_floor_edge_vignette`, `:571 _draw_border_bands`(절차 폴백 배경 안). 필러: `stage1_pillar_background.gd:176 draw_hanji_subtle_borders`, `:195/:244 draw_game_border_shine`, 아라울 WIP 의 `_draw_inner_map_frame`(본 트리 워킹본에 비율 스킵 5줄이 이미 얹혀 있음 — 건드리지 마라).
- 장식 층: `stage1_pillar_background.gd:179-189` 구름·나무·나비 (`stage1_pillar_layer_geometry.gd` 가 offset/size 기준 위치), 플레이필드 **앞** 패스에서 그려 바닥에 덮인다.
- 공 충돌: `ball/ball_motion_stepper.gd:14-60 step` 순서 = sand → `check_wall` → `check_brick_wall` → horn_strawberry → bone_barrier → trampoline → campfire → 스테이지별. 각 `check_*` 는 `{"event", "ball_pos", "impact_pos", …}` 를 돌려주고 `ball/ball_motion_event_processor.gd:56-70` 이 이름으로 분기, `:375-400 _process_brick_wall` 이 반사·오디오(`play_wall_hit`)·`_register_ball_hit_pulse` 의 표본. `OVERDRIVE_REFLECTION_EVENTS`(:7-19)에 이벤트 이름을 넣어야 한미량 오버드라이브가 반사로 센다. 사각 표본 `check_brick_wall`(:342-374), 원 표본은 없다.
- 보스 예측 `ai/boss_ai_prediction_state.gd:99-151`: `play_left/right` 벽 반사만 시뮬레이션. A6.

### 1.2 폭 1334 에서 화면 수치 (여백 0, 관제탑 계산)

| 뷰 | s | 전장 px | 좌우 여백 | 상하 띠 |
| --- | --- | --- | --- | --- |
| 1920x1080 | 1.4393 | 1920x1079.5 | 0 | 0 |
| 2020x1246 | 1.5142 | 2020x1135.7 | 0 | 55 / 55 |
| 2560x1600 | 1.9190 | 2560x1439.3 | 0 | 80 / 80 |
| 1600x1200 | 1.1994 | 1600x899.6 | 0 | 150 / 150 |

### 1.3 목업 → 전장 좌표 변환

목업 1680x941 = 전장 1334x750 이 화면을 가득 채운 상태(s = 941/750 = 1.2547, 원점 (0,0)). 픽셀 ÷ 1.2547.

### 1.4 목업 실측 앵커 (전장 단위, `W = 1334`)

| 요소 | 목업 px | 전장 좌표 | 비고 |
| --- | --- | --- | --- |
| 플레이어 기력구슬(게이지) 중심 | (160, 815) r≈78 | **(147, 650)** r 55(히트) — 착지 후 정정(원래 127: 좌하 초식구슬 2개가 화면 밖으로 나가 +20) | 오브 아래끝 705 → 패들 띠(700..750)와 5 단위 겹침(x 72..182). 현행 PW-1 클램프 자리(149, 685)보다 왼쪽·위 |
| 초식구슬(스킬 오브) | 게이지 궤도 | 게이지 중심 기준 현행 궤도(165°/33°) 그대로 | 각 r 24 |
| 플레이어 활주구슬(빨강) 중심 | (1560, 820) r≈78 | **(W-91, 653)** r 55 | |
| 보스 오브(보라) 중심 | (1560, 140) | **(W-91, 112)** r 55 | |
| 액티브 슬롯 트레이(세로 3칸) | (1580..1640, 370..610) | **오른쪽 끝 x = W-34, 세로 중심 y = 390**, 슬롯 42 base 세로 적층 | 트레이 폭 = 슬롯 42 + padding 8 = 50 → x 1250..1300 |
| 보스 스킬카드 트레이 | (30..200, 60..180) | **왼쪽 x = 24, 위 y = 상단 띠 아래 + 8**(= `boss_skill_card_top_limit` 을 전장 좌표로) | 카드 크기·개수는 현행 스펙, 세로 **상단 정렬**(가운데 정렬 해제) |
| 상단 띠(점수·불씨·통화·TAB/M) | (250..1250, 8..48) | 전장 위에 오버레이, 현행 배치 | 범퍼 아님 |

## 2. 배치 A — 레이아웃·시각

### 2.1 폭·여백

- `STAGE1_PLAYFIELD_WIDTH := 1334.0`.
- `PlayfieldWidthPolicy.get_layout_margins_y(width) -> Vector2(top, bottom)`: `width <= DEFAULT` → 현행(대칭), 와이드 → `(0, 0)`. `build_game_layout` 이 `render_margin_y*2` 대신 이 합을 쓰고 `game_offset.y` 를 `top` 기준으로 둔다. 760 경로 수치 바이트 동일(씰).
- 상단 띠(`hud/ember_top_bar_chrome.gd`, `stage1_top_mini_scoreboard_scene_drawer.gd`)는 와이드에서 `game_offset.y` 기준 그대로 → 자동으로 전장 위에 겹친다. 띠가 보스를 가리는 정도를 캡처로 보고(16:9).

### 2.2 내부 테두리 제거 (와이드 모드만, 760 은 바이트 동일)

와이드 모드(`width > DEFAULT`)에서 그리지 않는다: `_draw_stage1_border`, `STAGE1_POST_BORDER_SHADOW` rect, `_draw_stage1_vignette_frame`(바닥 비네트 자체는 유지하되 **프레임 선**만), `_draw_floor_edge_vignette` 의 경계선 성분, `_draw_border_bands`, `draw_hanji_subtle_borders`, `draw_game_border_shine`(양쪽 호출). 산적 맵(`SanjeokMapArt.draw_border`)도 같은 규칙. 바닥 미러 스트립(`FloorArtExtension.draw_floor`)은 W 까지 그대로 늘어난다(gap 287, 원본 폭 760 이하이므로 스트립 1장씩). 폴백 절차 배경(`_draw_actual_stage1_center_background`)도 W 로.

### 2.3 장식 오버레이 (A3)

- `stage1_pillar_background.gd` 에 `draw_edge_decor_overlay(canvas, view_size, game_offset, game_size, quality_scale)` 신설: 구름·나무·나비 층을 **한 번 더**가 아니라 **옮겨서** 그린다 — 와이드 모드에선 `draw()`(플레이필드 뒤)가 이 세 층을 건너뛰고 오버레이가 그린다(이중 드로우 금지, 프레임 비용 동일).
- `stage1_pillar_layer_geometry.gd` 에 와이드 인셋: 층 기준선을 전장 가장자리에서 안쪽 **90 단위 × s** 로 옮긴다(상수 하나 `WIDE_EDGE_INSET_BASE := 90.0`). 구름은 가장자리 띠에서 흐르고, 나무·매화는 모서리(목업 좌하·우상·우하 가지).
- 호출 자리: `battle_scene_drawer.gd:111-112` 의 `_draw_pillar_hud_scene` **직전**. 플레이필드 변환은 이미 리셋된 상태(스크린 좌표)라 layer geometry 의 스크린 계산을 그대로 쓴다.
- 클립: 오버레이는 전장 rect 를 벗어나도 된다(화면 전체가 장면). GRT-045 는 해당 없음(스크린 패스).

### 2.4 HUD 전장 좌표 재앵커 (A4 + §1.4)

- `hud/stage1_pillar_ui_layout.gd`: 와이드 모드 분기 `_build_layout_wide(game_offset, game_size, width, height)` — 전장 좌표 앵커(§1.4)를 `screen = game_offset + field * s` 로 변환. **같은 앵커 표를 배치 B 의 장애물 geometry 가 읽는다**: 앵커를 `static func get_field_anchors(width: float, height: float, character_type: String) -> Dictionary` 하나에 두고(키: `gauge_center`, `player_dash_center`, `boss_orb_center`, `item_tray_rect`, `boss_card_origin`, `skill_orb_centers[]`), 레이아웃과 장애물이 **이 함수만** 호출한다(GRT-022: 그린 자리 = 판정 자리). 760 이면 빈 dict(와이드 전용).
- 스킬 오브 중심은 `smasher_skill_orb_layout` 궤도 함수를 전장 좌표에서 호출해 채운다(스크린에서 역변환하지 마라).
- `active_item_hud_layout.gd`: `orientation` 결과 키 추가(`"horizontal"|"vertical"`). 와이드 모드 → 세로: `slot_rects` 를 y 로 적층, `main_box_rect` 세로, overflow 박스는 **아래**로 이어 붙임. 상호작용 컨트롤러·튜토리얼 힌트·툴팁은 `slot_rects` 만 읽는지 확인하고, 가로를 가정한 코드(예: `overflow_box_x = box_x + box_width - 1.0`, 힌트 화살표 방향)는 orientation 분기. 트레이 크롬 비트맵이 가로 전용이면 세로에선 절차 backplate(둥근 어두운 사각 + 슬롯 프레임 비트맵 재사용). 새 비트맵 생성 금지(후속 Codex imagegen 레인).
- 보스 스킬카드: 와이드 모드에서 `resolve_tray_stack_start_y` 는 `top_limit + cap`(상단 정렬), `get_tray_rect` 의 왼쪽 필러 교집합을 **전장 rect 교집합**으로. 카드 x = 전장 24 단위. 퍽 스트립(`runtime_perk_hud_strip_renderer`)·링펫 레일·상태 오브·통화 줄은 미러 규칙(A4)으로 전장 안쪽에 — 표로 보고(요소·현행 앵커·와이드 앵커).
- 툴팁(`skill_orb_tooltip_hover_state`, `smasher_skill_orb_tooltip_renderer`, 보스 카드 툴팁)은 앵커를 따라가며 화면 밖으로 나가지 않게 기존 클램프 유지.
- 겹침: 오브가 전장 위에 있으므로 PW-1 의 `left_center` 클램프는 와이드 분기에서 자연히 사라진다. 760 분기는 손대지 마라.

### 2.5 배치 A 씰

1. `stage1_playfield_full_bleed_layout_smoke.gd`: `build_game_layout(1920x1080, 1334, 750)` → `game_offset ≈ (0, 0.26)`, `game_size ≈ (1920, 1079.5)`; 2560x1600 → offset.y 80.4; 760 → 현행 값 바이트 동일. `get_field_anchors(1334, 750, "smasher")` 가 §1.4 좌표(±1)를 돌려주고, `_build_layout_wide` 스크린 좌표 = `offset + anchor*s`. 세린 궤도(155/32)도 한 레그.
2. `stage1_playfield_full_bleed_border_smoke.gd`: 페이크 캔버스로 폭 1334 draw 시 `draw_texture_rect_region`(단청)·경계 rect·shine 호출 0, 바닥 미러 스트립 호출은 있다; 폭 760 은 PW-1 씰 6 과 같은 호출 집합.
3. `active_item_hud_vertical_layout_smoke.gd`: 와이드 → `orientation == "vertical"`, 슬롯 3개 x 동일·y 증가, 트레이 오른쪽 끝 = `offset.x + (W-34)*s`, overflow 가 아래로; 760 → 현행 가로 값 동일. 상호작용 컨트롤러 히트테스트가 세로 슬롯 rect 를 그대로 쓴다(클릭 자리 = 그린 자리).
4. `boss_skill_card_wide_anchor_smoke.gd`: 와이드 → 트레이 rect 가 전장 안(왼쪽 24·상단 정렬), 760 → 현행.
5. 기존 PW-1 씰 9종 GREEN 유지(폭 상수 변경으로 1000 을 단언하던 씰은 `STAGE1_PLAYFIELD_WIDTH` 상수를 읽도록 개정 — 리터럴 1000 금지).

## 3. 배치 B — HUD 범퍼 물리

### 3.1 장애물 소유자

- `scripts/hud/battle_hud_obstacle_layout.gd`(신설, RefCounted): `build_obstacles(width, height, context) -> Array[Dictionary]` — `get_field_anchors` 만 읽어 `{"id": "player_gauge", "shape": "circle", "center": Vector2, "radius": 55.0}`, `{"id": "skill_orb_0..4", "circle", r 24}`, `{"id": "player_dash", "circle", r 55}`, `{"id": "boss_orb", "circle", r 55}`, `{"id": "item_tray", "shape": "rect", "rect": Rect2}`, `{"id": "boss_card_tray", "rect", Rect2}`. 760 이면 빈 배열. **레이아웃 키로 캐시**(프레임마다 배열 생성 금지, GRT-003/-032). 슬롯 수는 캐릭터 스킬 설정의 `max_slots` 를 따르되 빈 슬롯도 오브가 그려지면 범퍼.
- 컨텍스트 주입: `ball/ball_update_context.gd` 의 owner-state 단계에서 `update_context["hud_obstacles"] = layout.build_obstacles(width, 750, ctx)` (캐시된 같은 배열 참조).

### 3.2 충돌

- `ball/ball_motion_collision_detector.gd`: `const EVENT_HUD_OBSTACLE := "hud_obstacle"`, `func check_hud_obstacles(ball_pos, ball_vel, ball_size, context) -> Dictionary`. 순서: `ball_motion_stepper.step` 의 `check_wall` **직후**, `check_brick_wall` 앞.
  - 원: `d = ball_pos - center`, `|d| < r + ball_size/2` 이고 `ball_vel.dot(d) < 0`(안으로 들어가는 중일 때만) → `normal = d.normalized()`, `ball_pos = center + normal * (r + ball_size/2)`, 이벤트 `{"event": EVENT_HUD_OBSTACLE, "obstacle_id", "normal", "ball_pos", "impact_pos": center + normal * r}`.
  - 사각: 공 rect ∩ 장애물 rect → 최소 침투 축으로 밀어내고 그 축의 법선(±x 또는 ±y). `ball_vel` 이 법선과 반대일 때만.
  - 한 스텝에 장애물 하나만(첫 히트 반환). 서브 스폰 자리(중앙)와 겹치는 장애물은 없어야 한다(씰).
- `ball/ball_motion_event_processor.gd`: `OVERDRIVE_REFLECTION_EVENTS["hud_obstacle"] = true`, 분기 `elif event == "hud_obstacle": _process_hud_obstacle(...)`: `v' = v - 2 (v·n) n`(속도 크기 보존), `scene["ball_pos"]` 갱신, `audio.play_wall_hit(abs(v·n))`, `_register_ball_hit_pulse(step_result, scene, deps, "hud_obstacle", 0.58)`, `deps["hud_obstacle_hit_state"].register_hit(obstacle_id, now)`(신설 소형 상태: id → 마지막 히트 msec, HUD 렌더러가 0.25초 링 펄스에 읽음). 황금 궤적 벽 보너스·충전가방 게이지는 **주지 않는다**(벽이 아니다).
- 반사 후 최소 y 속도 보장 불필요(벽과 동일). 다만 사각 트레이 옆면 히트가 수평 왕복(오브 ↔ 벽) 을 만들 수 있으니 **연속 범퍼 히트 20회 이상이면 y 속도에 ±1.5 를 더한다**(무한 왕복 방지, 관제탑 가정 A9 — 보고서에 발생 여부 기록).
- 예측(A6): 건드리지 않는다. `battle_update_boss_ai_context_builder` 에 `hud_obstacles` 를 **넣지 마라**(예측이 읽기 시작하면 별도 설계).

### 3.3 HUD 피드백

- `stage1_pillar_ui_renderer` / `pillar_orb_drawer` / `active_item_hud_renderer` / 보스 카드 트레이: `hud_obstacle_hit_state` 의 마지막 히트로부터 0.25초 동안 링(또는 트레이 테두리) 밝기 +60% 펄스. 절차 한 줄 수준, 새 텍스처 금지. 텍스처 프리웜 변경 없음.

### 3.4 배치 B 씰 + 반증

6. `battle_hud_obstacle_layout_smoke.gd`: 폭 1334 → 장애물 6종+스킬 오브 N 개, 중심/반지름/rect 가 `get_field_anchors` 와 일치, 같은 키로 두 번 호출하면 **같은 배열 인스턴스**(캐시); 760 → 빈 배열.
7. `hud_obstacle_ball_bounce_smoke.gd`: (a) 공이 기력구슬 중심 향해 접근 → 이벤트 `hud_obstacle`, 속도 크기 보존, `v·n > 0` 으로 반전, 위치가 원 밖; (b) 이미 밖으로 나가는 공은 무시; (c) 사각 트레이 옆면 히트 → x 반전; (d) 폭 760 컨텍스트에서는 같은 좌표로도 이벤트 없음; (e) 연속 20회 왕복 시 y 속도 보정.
8. `hud_obstacle_event_processor_smoke.gd`: 프로세서가 `play_wall_hit` 1회·히트 펄스·`hud_obstacle_hit_state` 등록, 황금 궤적 `award_perk_fusion_wall_bounce_gold` **미호출**, 오버드라이브 반사 집합에 포함.
9. `stage1_full_bleed_vulkan_qa.ps1`(래퍼, `-AllowDuringPlay`): 16:9·16:10·2020x1246 에서 서브·랠리·범퍼 히트 순간(공을 기력구슬로 발사해 캡처)·승리 전리품·ROUTE_AIM 전후. 범퍼 히트 캡처는 링 펄스 픽셀이 배경보다 밝다.

**반증(보고서에 RED 로그)**: (a) `check_hud_obstacles` 호출 제거 → 7 RED; (b) `hud_obstacles` 컨텍스트 주입 제거 → 7(d) 제외 RED; (c) `get_field_anchors` 게이지 좌표를 10 단위 옮기면 씰 1·6 이 **함께** RED(단일 원천 증명); (d) 여백 훅 제거 → 씰 1 RED.

## 4. 금지·게이트·보고

- 밸런스 상수·보스 y·온라인·탑 비전투·모바일·다른 스테이지·새 비트맵 금지. `scenes/main.gd` 편집 금지. 760 경로는 바이트 동일(씰로 잠근다).
- 게이트: headless load, `run_warning_scan.ps1 -Paths` 접촉 전부, `git diff --check`, PW-1 씰 9 + 위 씰 8 + CI 목록(`godot-ci.yml`·`run_pre_push_checks.ps1` 락스텝), 기준선 RED 는 부모(`eb384d42d`)로 재현해 분리.
- 보고서: 기준 HEAD·tip SHA·접촉 파일·A4 미러 표(요소별 현행/와이드 앵커)·§1.2 실측 캡처 표(전장 rect·6 요소 스크린 rect)·범퍼 히트 캡처·연속 왕복 발생 여부·상단 띠가 보스를 가리는 픽셀 높이(16:9)·A1~A9 중 갈린 것·미해결. 커밋: A(폭/여백/테두리)·A(장식 오버레이)·A(HUD 재앵커+슬롯 세로+카드)·A 씰·B 물리·B 피드백·B 씰·CI 등록.
