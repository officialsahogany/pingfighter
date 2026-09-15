# PW-1 — 스테이지1 전장 확폭 실험: 물리 폭 760→1000 + 바닥 아트 런타임 확장 + 필러 HUD 수용 (Codex 지시문, 2026-09-15)

기준선: 본 트리 `78453e29c` 이후 최신 HEAD(작업 시작 시 재스냅샷하고 보고서에 명시).
**격리 워크트리·격리 브랜치 `codex/stage1-playfield-width-20260915` 에서 작업하고 커밋해
SHA 를 보고하라. 본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.**
★새 완전시딩 워크트리를 만들지 마라(트리당 39GB). 잠기지 않고 `git status --porcelain`
이 0 인 기존 게이트 트리를 기준 HEAD 로 옮겨 재사용하라. 0 이 아니면 손대지 말고 보고하라.
보고서: `docs/stage1_playfield_width_pw1_report_2026_09_15.md` (브랜치 안에 커밋).

## 0. 사용자 결정 (2026-09-15, 확정)

| 항목 | 확정값 |
| --- | --- |
| 범위 | **스테이지1 전투 맵만**(`current_stage == 1`: dalji / podo / gaksi / sanjeok 전 변형). 다른 스테이지·온라인·탑 비전투 국면은 760 유지 |
| 방식 | "2단계" = **물리 플레이필드 폭 자체를 넓힌다**(시각만 넓히는 1단계가 아님). 벽·패들 클램프·보스 AI·서브 중심이 모두 새 폭을 따른다 |
| 근거 | 현재 화면이 답답함. 16:10 기본 창(2020x1246)에서 전투 맵 가로가 화면의 54%, 두꺼운 나무 틀까지 겹쳐 "상자 안에서 싸우는" 느낌 |
| 실험 성격 | 실플레이로 체감 판정 후 폭 수치·다음 슬라이스를 정한다. **밸런스 상수는 이 슬라이스에서 건드리지 않는다** |

### 관제탑 가정 (사용자 미확정, 착지 전 확인 대상)

- **A1 폭 = 1000**(사용자가 "약 1000" 제안을 수용). 단일 상수 `STAGE1_PLAYFIELD_WIDTH := 1000.0` 하나로 튜닝 가능해야 한다. 높이 750 불변.
- **A2 나무 틀 제거**: 스테이지1 외곽 나무 틀 비트맵(`stage1_inner_border_araul_v2.png`, 1305x1206, 창 rect (161,118,982,916))은 폭이 760 이 아닐 때 **그리지 않는다**. 비균등 스트레치(가로 1.47 / 세로 1.18)로 장식이 찌그러지고, 사용자가 두꺼운 테두리 자체를 답답함의 원인으로 지목했다. 얇은 `draw_game_border_shine` 과 한지 측면·구름·나무·나비 층은 유지.
- **A3 바닥 비트맵은 런타임 확장**: 760x750 바닥(`stage1_center_background_araul_flat_v2.png`)을 새로 굽지 않고, 중앙에 그리고 좌우 120px 은 텍스처 가장자리 **미러 스트립**으로 채운다. 폭이 실험 중 바뀌어도 자산 재생성이 없다. 새 와이드 비트맵(Codex imagegen 레인)은 폭 확정 뒤 별건.
- **A4 단청 테두리 오버레이**(`stage1_center_danjeong_border_overlay_v1.png`, 760x750, 두께 ~8px)는 가로 띠를 **region 타일**로 반복(스트레치 금지), 모서리·세로 띠는 새 벽 위치에.
- **A5 필러 HUD 는 화면 안으로 클램프**, 전장 가장자리와 겹침 허용. 16:10 에서 좌하 스킬 군집이 전장 왼쪽 가장자리를 약 86px(게임 46 단위) 덮는다(§1.6 표). 축소 대안은 사용자 판정 뒤.
- **A6 국면 경계 = COMBAT**: 폭 1000 은 `current_stage == 1` 이면서 탑 플로우가 없거나(F5 직접 진입·아레나) 국면이 COMBAT / MAP_TRANSITION 일 때만. ROUTE_AIM·NODE_MODAL·RUN_SETTLEMENT 등은 760. 승리 후 ROUTE_AIM 진입 시 1000→760 **스냅이 한 번 보이는 것을 이 슬라이스에서는 수용**한다(슬라이스 2 후보: 탑 국면 확폭 또는 전환 마스크).
- **A7 승리 하이라이트 캡처**(`victory_highlight_frame_capture_state.gd` CAPTURE_SIZE 760x750 SubViewport)는 폭을 따른다(1000x750). 크롭 재생 금지.
- **A8 세로 여백**(`GAME_RENDER_MARGIN_Y_RATIO` 6.5% 상하)은 불변. 레퍼런스처럼 상하까지 꽉 채우는 것은 별도 레버.

## 1. ★현행 구조 (관제탑 실측 — 재조사 금지)

### 1.1 폭의 원천은 "상수 → 컨텍스트 키 `width`/`play_right` → 레이아웃 호출" 셋이다

- `core/battle_scene_config.gd:5-6` `WIDTH := 760.0` / `HEIGHT := 750.0`. `build_startup_context(owner)`(:24)가 `"width": WIDTH` 를 넣고, `build_draw_context()`(:48)는 **owner 인자가 없다**. 후자는 `battle_scene_drawer._build_scene_config`(:1170-1178) → `_build_draw_surface`(:754) → `_resolve_playfield_transform`(:727) 로 흘러 **플레이필드 변환(origin/scale) 전체**를 결정한다. HUD 히트테스트도 같은 함수를 읽는다: `hud/active_item_hud_interaction_controller.gd:86-97`, `hud/skill_orb_tooltip_hover_state.gd:46`.
- 자체 상수를 가진 프레임 컨텍스트 빌더 5개(모두 `const WIDTH/PLAY_RIGHT` 를 컨텍스트에 직접 씀):
  `core/battle_update_boss_ai_context_builder.gd:11-13,111-112` · `core/battle_update_player_control_deps_builder.gd:8-10,31-32` ·
  `core/battle_update_effects_owner_context_builder.gd:6-9,30-31` · `core/battle_draw_playfield_scene_context.gd:9-12,45,81-82` ·
  `core/battle_draw_pillar_context.gd:7-8,35-36`. 여기가 GRT-018(두 갱신 경로 플래그) 누수점이다.
- 공: `ball/ball_update_static_config.gd:6-7` `WIDTH` → `build_update_config()`(:51) / `build_reset_config()`(:90). 소비는 `ball/ball_update_context.gd:16-27 build_update_context` / `:40-55 build_reset_config` 가 owner 상태를 덮어쓰는 구조라 **여기서 owner 폭으로 override** 하면 된다. 벽은 `ball/ball_motion_stepper.gd:16,33` → `collision_detector.check_wall(ball_pos, ball_size, width)`(`ball_motion_collision_detector.gd:28-40`, 0..width).
- 보스 AI/예측: `ai/boss_ai_state.gd`, `ai/boss_ai_prediction_state.gd` 는 전부 `context.get("width"|"play_right", 760.0)` 폴백형 → 컨텍스트만 맞으면 자동 추종. 보스 시작 위치는 `core/battle_scene_bootstrap.gd:13,27`(`width*0.5 - paddle*0.5`).
- 리셋/서브 리터럴: `core/battle_scene_api.gd:335-339`, `core/battle_scene_player_control_config_builder.gd:81(config["width"] = 760.0),243-245`, `core/battle_scene_actor_update_result_applier.gd:8,175(FIELD_WIDTH 클램프)`.
- 레이아웃 리터럴 호출: `core/battle_scene_overlay_frame_controller.gd:394`, `core/battle_playfield_effects_drawer.gd:836`, `core/battle_lingpet_interaction_input_router.gd:3-4`, `core/stage_landing_intro.gd:7-8,208-235,346-353`, `core/stage_ball_spawn_intro.gd:22-23`. `core/battle_scene_input_controller.gd:37-38,484-490` 의 `_build_tower_input_layout` 은 **탑 국면 입력 전용**이라 A6 아래서는 760 이 맞다(건드리지 마라).
- 캔버스 배치 `core/battle_view_layout.gd:828-853 build_game_layout`: `render_scale = min(view.x/w, (view.y - 2*margin_y)/h)`, 상하 여백 6.5%(최소 30). 16:9·16:10 에서는 **높이가 배율을 결정**하므로 폭을 넓혀도 스프라이트 배율은 그대로고 측면 여백(필러)만 소비된다.

### 1.2 스테이지1 배경/필러는 이미 game_offset·game_size 로 파라미터화돼 있다

- `stages/stage1/stage1_pillar_background.gd:137-185 draw` 는 뷰 전체 cover 배경 + 구름/나무/나비 층, `:193-240 draw_pillar_background_overlay` 가 `_get_side_rects(view, offset, size)`(:648-653)로 좌우 측면을 잡는다 → 폭이 넓어지면 측면이 자동으로 좁아진다. `:237 _draw_inner_map_frame`(:401-418)만 A2 대상. `:240 draw_game_border_shine` 유지.
- 바닥 `stages/stage1/stage1_playfield_renderer.gd:134-156 draw`: `stage1_center_background_texture` 를 `Rect2(0,0,width,height)` 로 **스트레치**(A3 대상), `_draw_stage1_border`(:158)가 단청 오버레이 스트레치(A4 대상), `_draw_stage1_wall_contact_flash`(:621)는 width 기준이라 새 벽에 자동 추종. 프리웜 `:121-131` 은 `760.0, 750.0` 리터럴(`_ensure_floor_layout`, `_ensure_grid_particles`) → 스테이지1 폭으로.
- 텍스처 경로 `resources/battle_core_texture_paths.gd:23-24`, 틀 자산 `stages/stage1/stage1_pillar_background_assets.gd:4-5`.
- 착지 인트로 `core/stage_landing_intro.gd:208-235` 는 같은 바닥/단청 텍스처를 `GAME_WIDTH` 로 자체 그린다 → 라이브 필드와 **같은 확장 헬퍼**를 써야 인트로→전투 이음선이 없다.

### 1.3 탑 국면 경계

- 국면 `tower_ascent/tower_ascent_flow_state.gd:136-143`: COMBAT / NODE_MODAL / ROUTE_AIM / MAP_TRANSITION / FAKE_ENDING_TEASER / ENDING_CHOICE / RUN_SETTLEMENT / GAUNTLET_TRANSITION. 지도 오버레이가 열리면 `get_phase_name()` 이 저장 국면과 무관하게 `"MAP_OVERLAY"` 를 돌려준다(`tower_ascent_flow_map_overlay_runtime.gd:140-144`).
- `tower_ascent_screen_space_surface_policy.gd`: MAP_OVERLAY / MAP_TRANSITION / NODE_MODAL 은 스크린 패스, MAP_TRANSITION 의 `battle_fade_out` 구간은 아래 전투가 계속 보인다 → MAP_TRANSITION 은 전투 폭을 유지해야 한다.
- 탑 프레젠테이션 렌더러는 `PLAYFIELD_SIZE := Vector2(760,750)` 상수(`tower_route_presentation_renderer.gd:79`, `tower_map_presentation_renderer.gd:58` 등 ~20파일) → ROUTE_AIM/NODE_MODAL 을 확폭하면 좌측 정렬로 깨진다. **A6 의 근거.**
- `current_stage` 쓰기 지점은 5곳뿐: `core/battle_scene_selection_startup_lifecycle.gd:47`(첫 진입·이어하기), `core/battle_scene_match_event_driver.gd:339,352,365`(스테이지 전환 로딩·데모·로딩 스텝), `:576 _apply_tower_encounter_identity`(탑 조우·F5 직접 진입). 폭 승격은 이 5곳 **직후**에 붙인다.

### 1.4 분리된 소유자 (건드리지 마라)

- 온라인: `network/online_match_simulation.gd:13 FIELD_WIDTH`, `network/online_match_renderer.gd:7 FIELD_SIZE` — 독립 시뮬/렌더러, 양측 합의 폭. 무변.
- `core/battle_pso_prewarmer.gd:626,659 clip_size 760x750` — 셰이더 워밍용 더미 상태. 무변.
- 스테이지 2~8 렌더러·FX 호스트의 760 — 범위 밖. 다만 **캐릭터·아이템·공용 FX 호스트**는 스테이지1에서도 돌므로 §2.5 감사 대상.

### 1.5 리터럴 인구조사 (감사 규모)

`godot/scripts` 에서 `\b760(\.0)?\b` 346파일, 그중 `.get("width"|"play_right", 760.0)` 폴백형을 뺀 **비폴백 386줄**. `\b380\b` 83파일(중심 파생), `\b680\b` 22파일(760-80 파생). 테스트는 504파일이 760 을 참조.
비폴백 상위: `hud/skill_orb_tooltip_hover_state.gd`(7) · 투척 아이템 `items/active_item_throw_{dynamite,soap,tear_gas,molotov,banana,spider_mine,grenade_flare,boomerang}.gd`(2~6) · `items/mythic_item_baal_boots_runtime.gd`(4) · `tower_ascent/tower_sanjeok_bomb_fx_host.gd`(4, **스테이지1 산적**) · `core/battle_mobile_touch_controller.gd`(4) · `effects/boss_soul_ascension_fx_host.gd`(3) · `characters/smasher_plasma_fx_host.gd`·`smasher_overdrive_meteor_fx_host.gd`·`commando_firearm_*`(2) · `characters/smasher_wheel_state.gd:77`·`smasher_warp_gate_state.gd:20`(`FIELD_WIDTH` 상수) · `characters/viper_skill_wall_leap_runtime.gd:813`(`Vector2(760,750)*render_scale` 클립) · 스테이지1 보스 스킬 `stage1_pododaejang_patrol_guards_skill_state.gd`(2) `stage1_gaksital_fan_throw_skill_state.gd` `stage1_dalji_spinning_top_skill_state.gd`(+renderer 380) `stage1_balloon_*`(3) `characters/dalji_vision_chosik_state.gd`(2).

### 1.6 필러 HUD 수용 실측 (관제탑 계산, Codex 는 캡처로 검증)

`hud/stage1_pillar_ui_layout.gd:53-80 _build_layout`: 좌 군집 중심 `left_center.x = game_offset.x - 95*s`, 군집 프레임 250x650 의 게이지 중심이 소스 (141,559) 이므로 **군집 왼쪽 끝 = game_offset.x - 236*s**. 우측은 `get_right_orb_center_x`(:83-87)가 `right_margin` 을 측면 폭으로 이미 클램프한다.

| 뷰 | s | W=760 전장 px(%) / 군집 왼끝 | W=1000 전장 px(%) / 군집 왼끝 | 비고 |
| --- | --- | --- | --- | --- |
| 2020x1246 (기본 창) | 1.448 | 1100 (54%) / +118 | 1448 (72%) / **-56** | 클램프 필요 |
| 1920x1080 | 1.253 | 953 (50%) / +188 | 1253 (65%) / +38 | 맞음 |
| 2560x1600 | 1.856 | 1411 (55%) / +137 | 1856 (72%) / **-86** | 클램프 필요 |
| 1600x1200 | 1.392 | 1058 (66%) / **-57** | 1392 (87%) / **-225**, 우측 +49 초과 | 4:3 은 **현행도 이미 넘침**(회귀 아님, 수치만 보고) |

## 2. 구현 계약

### 2.1 폭 정책 모듈 (신설, 유일한 진실)

`scripts/core/battle_playfield_width_policy.gd` (RefCounted, static):

- `const DEFAULT_PLAYFIELD_WIDTH := 760.0`, `const STAGE1_PLAYFIELD_WIDTH := 1000.0`, `const PLAYFIELD_HEIGHT := 750.0`.
- `static func width_for_stage(stage_id: int) -> float` — 1 이면 STAGE1, 아니면 DEFAULT.
- `static func apply_stage_entry(owner: Object) -> float` — `owner.current_stage` 로 `owner.playfield_width` 를 쓰고 값을 돌려준다. **§1.3 의 5개 쓰기 지점 직후에 호출.** `battle_scene_selection_startup_lifecycle.gd:47` 은 `_build_startup_context` 보다 먼저여야 한다(서브 중심이 W/2 가 되도록).
- `static func sync_frame(owner: Object, registry: Object) -> float` — 탑 플로우(`tower_ascent_flow_owner`)가 없거나 비활성이면 **no-op**(현재 값 유지). 활성이면 `get_phase_name()` 기준: `COMBAT`·`MAP_TRANSITION` → `width_for_stage(current_stage)`; `MAP_OVERLAY` → **no-op**(열린 지도 아래 국면을 흔들지 않는다); 그 외(ROUTE_AIM·NODE_MODAL·RUN_SETTLEMENT·ENDING·GAUNTLET·TEASER) → DEFAULT. 호출 지점: `core/battle_scene_frame_controller.gd:177 process_physics` 진입(게이트 판정 **이전**)과 `:214 draw` 진입. 멱등이어야 한다.
- `static func get_width(owner: Object) -> float` — `owner.playfield_width` 읽기, 폴백 DEFAULT. 모든 빌더는 이것만 읽는다.
- `core/battle_scene_state.gd DEFAULT_VALUES` 에 `"playfield_width": 760.0` 추가. 기본값이 760 이므로 스테이지 진입 경로를 안 타는 기존 페이크 오너 스모크는 무변이다(대량 RED 방지가 의도).
- 왜 no-op 규칙인가: 탑 플로우 없는 아레나/F5/스모크에서는 진입 경로가 쓴 값이 진실이고, 프레임 동기화는 **국면 이탈 시 강등**과 **COMBAT 복귀 시 재승격**만 책임진다.

### 2.2 컨텍스트 원천 치환 (전부 `get_width(owner)`)

1. `battle_scene_config.gd`: `build_startup_context(owner)` 의 `"width"` 를 owner 폭으로. `build_draw_context()` → `build_draw_context(owner: Object = null)` 로 확장하고 owner 가 있으면 owner 폭. 호출자 전수 갱신: `battle_scene_drawer._build_scene_config`(:1170, `_get_context_owner` 로 owner 확보), `hud/active_item_hud_interaction_controller.gd:90`, `hud/skill_orb_tooltip_hover_state.gd:46` 및 `rg -n "build_draw_context\(" godot/scripts` 결과 전부. `has_method` 덕타이핑 호출은 GRT-048(arity) 주의 — 기본 인자로 하위호환.
2. §1.1 빌더 5개: `const WIDTH/PLAY_RIGHT` 를 없애거나 폴백으로 강등하고 `"width"`·`"play_right"`·`"game_size"` 를 owner 폭으로. `battle_draw_playfield_scene_context.gd:45` 의 `_build_game_layout(owner, registry, WIDTH, HEIGHT)` 도.
3. 공: `ball_update_context.build_update_context` 에 `_apply_playfield_width_owner_state(update_context, owner)` 추가(`width`·`play_right` 덮어쓰기), `build_reset_config`/`build_serve_config` 도 동일. `ball_update_static_config` 상수는 폴백으로만 남긴다.
4. 리셋/서브: `battle_scene_api.gd:335-339`, `battle_scene_player_control_config_builder.gd:81,243-245`, `battle_scene_actor_update_result_applier.gd:175` → owner 폭.
5. 레이아웃 리터럴: `battle_scene_overlay_frame_controller.gd:394`, `battle_playfield_effects_drawer.gd:836`, `battle_lingpet_interaction_input_router.gd`, `stage_landing_intro.gd`, `stage_ball_spawn_intro.gd`(+`stage_ball_spawn_intro_fx_host.gd:13 GAME_SIZE`, `stage_ball_spawn_intro_initial_entity_lifecycle.gd:7`) → owner/컨텍스트 폭. **한 프레임 안에서 그린 자리와 클릭 자리가 갈라지면 GRT-022** — HUD 히트테스트와 드로우가 같은 `build_draw_context(owner)` 를 읽는지 씰로 잠근다.
6. `victory_highlight_frame_capture_state.gd`: `CAPTURE_SIZE`/`GAME_SIZE`/`CAPTURE_BYTE_COUNT` 를 런타임 값으로(캡처 시작 시 owner 폭 스냅샷, `_blit_viewport.size`·`frame_size`·바이트 수 파생). 재생 쪽 `victory_highlight_playback_state.gd:5`·`victory_highlight_renderer.gd:6`·`victory_highlight_frame_renderer.gd:9` 도 프레임에 기록된 크기를 쓴다.
7. `battle_mobile_touch_controller.gd:118-127` → 레이아웃/필드 폭 인자.

### 2.3 스테이지1 아트 (런타임, 새 비트맵 없음)

- 신설 헬퍼 `scripts/stages/stage1/stage1_floor_art_extension.gd`: `draw_floor(canvas, texture, width, height)` — 텍스처 원본 폭 `tw`(760) 을 `x = (width - tw) * 0.5` 에 원본 크기로 그리고, 좌우 여백 `(width - tw) * 0.5` 는 텍스처 가장자리 region 을 **미러**해 채운다(왼쪽 여백: 텍스처 x=0..gap 구간을 좌우 반전, 오른쪽: x=tw-gap..tw 반전). 중심 원·중앙선은 텍스처가 중앙에 있으므로 자동으로 W/2. `width <= tw` 면 현행 스트레치 그대로(폴백 무변).
  ★Godot 의 음수 폭 rect 는 뒤집기만 하고 **자리를 옮기지 않는다**(`[pos, pos+|w|]` 점유). `draw_texture_rect_region(tex, Rect2(x, 0, -gap, h), region)` 의 x 는 스트립의 왼쪽 끝이다.
- `draw_border(canvas, texture, width, height)`: 단청 오버레이(760x750, 알파 실측: 좌 띠 x=0..10, 우 띠 x=750..759, 상 띠 y=0..10, 하 띠 y=740..749)를 9분할 — 모서리 4개(11x11) 고정, 좌/우 세로 띠는 새 벽에, 상/하 가로 띠는 원본 x=11..749 구간을 `draw_texture_rect_region` 으로 **타일**(마지막 조각은 region 폭을 잘라서). 텍스처가 없으면 현행 절차 폴백(`_draw_stage1_danjeong_border`)이 width 를 이미 받는다.
- `stage1_playfield_renderer.gd:134-156`·`:158` 과 `stage_landing_intro.gd:208-235` 가 **같은 헬퍼**를 호출. 프리웜 `:121-131` 은 `width_for_stage(1)`.
- `stage1_pillar_background.gd:237 _draw_inner_map_frame`: `game_size.x / game_size.y` 비율이 창 rect 비율(982/916)과 1% 이상 다르면 **그리지 않는다**(A2). 760 에서는 무변.
- 산적 맵(`sanjeok_map_active`, `SanjeokMapArt.draw_floor(canvas, width, height)`)은 이미 width 를 받는다 — 1000 에서 깨지는지 캡처로만 확인.

### 2.4 필러 HUD 수용

- `stage1_pillar_ui_layout.gd:_build_layout`: 좌 군집만 클램프 — `left_center.x = maxf(left_center.x, (PLAYER_SKILL_CLUSTER_GAUGE_CENTER.x + PLAYER_SKILL_ORB_FRAME_SAFE_PAD) * s)`. 화면 왼쪽 끝은 뷰 좌표 0 이라 `view_size` 가 필요 없다. 우측은 `get_right_orb_center_x` 가 `right_margin ≤ game_offset.x - 110*s` 로 이미 대칭 여백에 묶여 있어 16:9·16:10 에서는 넘치지 않는다(4:3 의 +49 는 `game_offset.x < 110*s` 인 현행 클래스, 무변).
- ★`build_layout(game_offset, game_size, context)` 호출자가 여럿이고 `context` 내용이 다르다(`hud/stage1_pillar_ui_renderer.gd:95,110,142` 는 필러 컨텍스트, `hud/skill_orb_tooltip_hover_state.gd:131,299,354,403,451`·`hud/smasher_skill_orb_tooltip_renderer.gd:399` 는 `{"height"}` 만, `stage1_pillar_hud_scene_drawer.gd:840` 은 보스 카드 geometry). 클램프는 **`context` 에 의존하지 않고** `game_offset/game_size` 만으로 계산해야 그린 자리와 호버 자리가 같다(GRT-022). 씰 5 에 "필러 컨텍스트로 만든 레이아웃 == `{"height"}` 만 넣은 레이아웃" 레그를 넣어라.
- 좌 군집이 밀린 만큼 그에 매달린 콤보 게이지·대시 토큰·아이템 트레이·링펫 레일·퍽 스트립·보스 카드 트레이가 **같은 앵커**를 따라가는지 확인(각 렌더러가 `left_center`/`right_center` 를 읽는지, 자체 game_offset 계산이 있는지 `rg -n "game_offset.x -" godot/scripts/hud godot/scripts/stages/stage1 godot/scripts/stages/common`). 자체 계산이 있으면 표로 보고하고 같은 클램프를 적용.
- 겹침량은 §1.6 표 형식으로 실측 보고(2020x1246 / 1920x1080 / 2560x1600, 창 모드 `--resolution`).

### 2.5 리터럴 감사 (필수 산출물: 보고서 표)

명령: `rg -n "\b760(\.0)?\b|\b380(\.0)?\b|\b680(\.0)?\b" godot/scripts -g '*.gd'` 결과를 파일별로 세 부류로 분류해 보고서에 표로 싣는다.

| 부류 | 기준 | 처리 |
| --- | --- | --- |
| A 치환 | 스테이지1 전투 경로(공·패들·보스 AI·캐릭터 스킬·아이템·공용 FX 호스트·전투 중 HUD/모달·인트로·하이라이트)에서 **폴백이 아닌** 플레이필드 폭/중심/우벽 리터럴 | 컨텍스트/owner 폭으로 치환. `380` 은 `width*0.5`, `680` 은 `width - 80` 파생 여부 확인 |
| B 폴백 | `.get("width", 760.0)` 류 | 무변(폴백 값이 760 인 것은 허용) |
| C 범위외 | 온라인·PSO 프리웜·다른 스테이지 전용·탑 비전투 렌더러·플라자·캐릭터 선택·결과 화면·760 이 폭과 무관한 수 | 사유 한 줄. "grep 0건" 이 아니라 **호출 경로**로 범위외를 증명 |

A 부류에서 빠지면 안 되는 묶음: §1.5 상위 목록 전부, `characters/smasher_wheel_state.gd:77`·`smasher_warp_gate_state.gd:20`(`FIELD_WIDTH` 상수 → 컨텍스트), `characters/viper_skill_wall_leap_runtime.gd:813` 과 FX 호스트 `clip_size`/`playfield_size_screen`(GRT-045/046: 760 기준 클립이면 새 벽 근처 120px 의 FX 가 잘린다 — 픽셀 씰 대상), `lingpet/lingpet_companion_motion_state.gd`·`lingpet_starlight_tracking_state.gd` 순찰 범위, `core/victory_loot_phase_state.gd:29 FIELD_WIDTH`, `core/battle_reward_modal_input_router.gd:94`·`core/battle_terminal_screen_input_router.gd:101`(`Vector2(760,750)` 반환), `core/defeat_continue_revival_beat_state.gd:10`, `characters/perk_fusion_modal_layout.gd`, `hud/active_item_use_tutorial_hint.gd`, `hud/skill_orb_tooltip_tutorial_hint_geometry.gd`. 승리 전리품·보상 픽 모달이 COMBAT 국면 안에서 열리는지(폭 1000 유지) 실측해 보고.

### 2.6 금지

- 밸런스 상수(패들 속도·가속·공 속도·최대 각·보스 속도·스킬 사거리) 변경 금지. 넓어진 체감은 실플레이 판정 항목이다.
- 온라인·다른 스테이지·탑 비전투 렌더러·세로 여백·HUD 재설계·새 비트맵 생성 금지.
- `scenes/main.gd` 편집 금지(오케스트레이션 전용). 새 소유자는 §2.1 모듈 하나.
- 폭이 760 일 때 **바이트 단위로 현행과 같은 그리기**여야 한다(스테이지 2~8 캡처 diff 0).

## 3. 씰 (godot/tests, 전부 CI·pre-push 목록 락스텝 등록)

1. `battle_playfield_width_policy_smoke.gd`: `width_for_stage(1)==1000`, 2~8 → 760; `apply_stage_entry` 가 owner 에 쓴다; `sync_frame` — 플로우 없음 → 값 유지(1000 을 넣어 두고 호출해도 1000), COMBAT/MAP_TRANSITION+stage1 → 1000, MAP_OVERLAY → 유지, ROUTE_AIM/NODE_MODAL/RUN_SETTLEMENT → 760, stage2 COMBAT → 760. 페이크 플로우는 인스턴스 id 로 보관(순환 참조 누수 RED 방지).
2. `stage1_playfield_width_context_parity_smoke.gd`(반-GRT-018): owner.playfield_width=1000 인 실제 오너로 startup context · ball update/reset/serve config · AI 컨텍스트 · player control deps/config · effects owner context · draw playfield/actor/pillar context · `build_draw_context(owner)` · HUD 히트테스트 레이아웃 **모두** `width==1000`·`play_right==1000`·`game_size.x == 1000*render_scale`. 역레그: 760 이면 전부 760. 빌더 하나라도 빠지면 RED 여야 한다(빌더 목록을 상수로 박지 말고 실제 인스턴스에서 호출).
3. `stage1_playfield_width_ball_wall_smoke.gd`: 폭 1000 컨텍스트로 공 x=985 우향 → 우벽 반사·`impact_pos.x==1000`; x=770 우향 → 반사 없음(760 이면 반사되던 자리). 플레이어 클램프 상한 `1000-paddle`, 보스 클램프 `1000-boss_paddle`, 라운드 리셋 후 `player_pos.x == 500 - paddle/2`, `boss_pos.x == 500 - boss_paddle/2`, 공 스폰 중심 x == 500.
4. `stage1_playfield_width_stage_entry_smoke.gd`: §1.3 5개 쓰기 경로 각각을 stage 1 로 태우면 `owner.playfield_width == 1000`, stage 2 로 태우면 760. `_apply_tower_encounter_identity` 는 sanjeok 조우(stage 1 / variant podo)도 1000.
5. `stage1_playfield_width_layout_smoke.gd`: `build_game_layout(Vector2(2020,1246), 1000, 750)` → `game_size.x ≈ 1448`, `game_offset.x ≈ 286`(±1); 필러 UI 레이아웃에 넣으면 좌 군집 왼끝(`left_center.x - 141*s`) ≥ `8*s`, 우 오브 오른끝 ≤ 2020; 같은 offset/size 로 필러 컨텍스트와 `{"height": 750.0}` 두 컨텍스트가 **동일 레이아웃**을 낸다(GRT-022 레그); 760 이면 현행 값과 동일(회귀 0, 클램프 비활성).
6. `stage1_floor_art_extension_smoke.gd`: 페이크 캔버스(`canvas: Object`, 타입 CanvasItem 의 draw_* 는 오버라이드 불가)가 `draw_texture_rect_region` 호출을 기록 — 폭 1000 에서 중앙 rect x==120 폭 760, 좌 스트립 `[0,120]`·우 스트립 `[880,1000]` 이 반전 region 으로, 단청 상/하 띠가 스트레치 1회가 아니라 타일 N회, 나무 틀 미호출. 폭 760 에서는 현행과 같은 호출 1회.
7. `stage1_playfield_width_fx_clip_smoke.gd`(픽셀, Vulkan 래퍼): 폭 1000 스테이지1에서 벽 접촉 플래시·플라즈마(한미량)·검기파(세린) 중 하나를 x≈950 에서 발동해 캡처 → 해당 위치 픽셀이 배경보다 밝다(클립되지 않음). 헤드리스 러너는 픽셀 레그를 건너뛰므로 래퍼 `tools/run_stage1_playfield_width_vulkan_qa.ps1` 이 정본(`-AllowDuringPlay`·BelowNormal·유니크 로그).
8. 승리 하이라이트: 캡처 상태 크기가 폭을 따르고(`Vector2i(1000,750)`), 재생 프레임이 1000 폭으로 그려진다.

**반증(공허 GREEN 증명, 보고서에 RED 로그 첨부)**: (a) `STAGE1_PLAYFIELD_WIDTH` 를 760 으로 되돌리면 3·5·6 RED; (b) 빌더 하나(예: effects owner context)의 폭 치환을 되돌리면 2 RED; (c) `sync_frame` 의 ROUTE_AIM 강등을 빼면 1 RED; (d) 나무 틀 스킵을 빼면 6 RED.

## 4. 게이트·보고

- 격리 트리에서 `./tools/run_headless_load_check.ps1`, `./tools/run_warning_scan.ps1 -Paths <접촉 .gd 전부>`, `git diff --check`, 위 씰 + **기존 CI 목록 전체**(`godot/tools/run_pre_push_checks.ps1` 목록) 실행. 기준선 RED 는 부모 커밋에서 같은 테스트로 재현해 "기준선" 으로 분리 보고(관제탑 메모: 기준선 RED 는 부모로 재현).
- 폭 상수 때문에 바뀌는 기존 씰(스테이지1 진입 경로를 타며 380/760 을 단언하는 것)은 **하나씩** 열어 (i) 폭 파생값이면 `width` 기반으로 개정, (ii) 그 외면 결함으로 보고. 수정한 씰 목록·사유를 표로.
- 실창 캡처(Vulkan, `content_scale` 축소 공허 GREEN 주의 — 창 `--resolution` 을 실제로 바꿔 3종): 스테이지1 dalji **서브 대기·랠리 중·승리 전리품·ROUTE_AIM 진입 직후(스냅 전/후)** 각 1장, 스테이지2 1장(회귀 0 증거). 전장 rect·좌 군집 왼끝·우 오브 오른끝 픽셀 좌표를 표로.
- 보고서 항목: 기준 HEAD·브랜치 tip SHA·접촉 파일·§2.5 감사 표·§1.6 실측 표·씰/반증 결과·게이트 터미널 줄·기존 씰 개정 표·미해결(예: 4:3 HUD 넘침, ROUTE_AIM 스냅)·관제탑 가정 A1~A8 중 구현이 갈린 것.
- 커밋은 논리 단위로 나눠라: (1) 정책 모듈+state 키+씰 1, (2) 컨텍스트 치환+씰 2·3·4, (3) 아트 확장+틀 스킵+씰 6, (4) HUD 클램프+씰 5, (5) 감사 치환+씰 7·8, (6) 기존 씰 개정+CI 목록. 각 커밋 메시지에 반증 레그 결과 한 줄.

## 5. 정정 (2026-09-15, Codex 질의 회신) — 아트 기준선은 커밋된 HEAD

Codex 실측대로 아라울 아트는 기준 HEAD 에 없다: `stage1_center_background_araul_flat_v2.png`·`stage1_inner_border_araul_v2.png`·`stage1_outer_pillar_araul_v2.png` 은 본 트리 **미추적**, 배선(`battle_core_texture_paths.gd:23`, `stage1_pillar_background_assets.gd`, `stage1_pillar_background.gd` 의 `_draw_inner_map_frame`)은 본 트리 **미커밋 WIP**(별도 레인 소유). 결정: **커밋된 HEAD 의 아트를 기준으로 구현하고, 아라울 의존 항목은 보고서에 별도 절로 남긴다.** 미추적 PNG·아라울 배선 헝크를 브랜치에 가져오지 마라.

- HEAD 스테이지1 바닥 = `stage1_center_background_python_v1.png`(760x750, RGBA). §2.3 의 `stage1_floor_art_extension.gd` 는 텍스처 무관(원본 폭 `tw` 를 `texture.get_width()` 로 읽는다)이므로 그대로 구현·검증한다. 단청 오버레이(`stage1_center_danjeong_border_overlay_v1.png`)는 HEAD 에 있다(9분할 타일 유지).
- **A2(나무 틀 스킵)는 이 브랜치에서 구현하지 않는다.** 대신 보고서 "아라울 의존 항목" 절에 적용용 헝크를 그대로 적어라: `_draw_inner_map_frame` 첫 줄에 `if absf(game_size.x / game_size.y - CENTER_FRAME_WINDOW_RECT.size.x / CENTER_FRAME_WINDOW_RECT.size.y) > 0.01: return`(폭 760 일 때 비율 1.0133 vs 1.0721 — 실측해 문턱을 맞춰라; 760 에서 그려지고 1000 에서 안 그려져야 한다). 착지 때 관제탑이 아라울 레인 위에 얹는다. PW-1 API 에 의존하지 않는 자기완결 헝크여야 한다.
- §1.2 의 `stage1_pillar_background.gd` 줄 번호(137-185·193-240·237·240·401-418·648-653)는 워킹 트리 기준이다. HEAD 에서는 함수 이름으로 다시 찾아라(`draw`, `draw_pillar_background_overlay`, `draw_game_border_shine`, `_get_side_rects`). 측면 rect 가 `game_offset/game_size` 에서 파생되는 구조는 HEAD 도 같다 — PW-1 이 이 파일을 건드릴 이유는 없어야 한다(있다면 사유 보고).
- `stage1_playfield_renderer.gd`·`stage_landing_intro.gd` 의 워킹 트리 차이는 아라울과 무관(산적 맵 순서·잔상 벽 슬라이드·스테이지 제목)이고 `draw()` 의 배경 스트레치 줄은 HEAD 도 동일하다.
- 씰 6 은 합성 760x750 `ImageTexture` 로 돌려 배선된 비트맵과 독립시킨다. Vulkan 캡처는 HEAD 아트(python_v1 바닥·한지 필러·틀 없음)로 찍히며, 사용자 실플레이는 착지 후 본 트리(아라울)에서 한다 — 캡처 표에 "HEAD 아트" 라고 명기.
