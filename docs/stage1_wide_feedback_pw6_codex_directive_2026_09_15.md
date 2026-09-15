# PW-6 — 와이드 전장 실플레이 피드백 5건 (Codex 지시문, 2026-09-15)

기준선: 본 트리 `106220507` (PW-1~5 + Claude 눌림 FX + 검은 사각형 수리 포함). 그 뒤 HEAD 가 앞서 있으면 그 HEAD.
**세 배치는 서로 독립이라 병렬 진행한다. 배치마다 아래 지정 트리·브랜치를 쓰고, 커밋해 SHA 를 보고하라.
본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.**
지정 트리의 `git status --porcelain` 에 남은 ` M godot/assets/**`(ttf/wav/ogg/mp3/png/res) 항목은 LFS 유령 더티다.
손대지 말고 커밋에 넣지 마라. 그 외 porcelain 항목은 0 이어야 한다. 새 워크트리·완전시딩 금지.

| 배치 | 트리 | 브랜치 |
| --- | --- | --- |
| A HUD 배치 | `C:/codex_gate_trees/d0_render_timing_20260912` | `codex/stage1-hud-strip-boss-row-20260915` |
| B 이동/활주 | `C:/codex_gate_trees/m6_highlight_20260911` | `codex/wide-player-movement-20260915` |
| C 건곤환문 | `C:/codex_gate_trees/mt_d_8b29f013_20260910` | `codex/warp-gate-hud-anchor-20260915` |

사용자 실플레이 피드백 원문(2026-09-15): 1) 좌측 현재 보유 무공 HUD 제거 + 스킬카드 위로. 2) 보스와 보스 활주구슬이
상단 정보 HUD 프레임에 살짝 가려짐 → 약간 아래로. 4) 모든 캐릭터 기본 이동속도 +50%. 5) 활주 거리 +30%.
6) 건곤환문이 양쪽 벽 끝에서 발동돼 실제로 쓰기 힘듦 → 좌측 기력구슬 오른쪽·우측 활주구슬 왼쪽에서 발동.
(3 검은 사각형은 Claude 레인이 `106220507` 로 수리, 7 초식구슬 스프링 눌림은 Claude 레인 진행 중.)

---

## 배치 A — 좌측 무공 스트립 제거 + 보스 카드 트레이 상향 + 보스 열 하향 (피드백 1, 2)

### A1. 좌측 보유 무공 스트립 제거
- 소유: `battle_scene_drawer.gd` `_draw_perk_hud_strip`/`_draw_perk_hud_strip_tooltip`(호버·툴팁·`hud_strip_renderer`),
  `runtime_perk_hud_strip_renderer.gd`, `runtime_perk_hud_activation_fx_host.gd`(스트립 아이콘 위 발동 FX, feedback16 T3),
  `stage1_pillar_hud_scene_drawer.gd:898` 부근의 스트립 회피(`boss_skill_card_owned_strip_rect`·`boss_skill_card_top_limit` 상향),
  `boss_skill_card_hud_spec.gd` 의 `PerkStrip` 참조.
- 전투 HUD 에서 스트립 픽셀·호버·툴팁·발동 FX 를 모두 끈다. 보유 무공 열람은 TAB 정보창(`character_info_overlay_perk_presenter`)이
  계속 담당한다. 구현은 `PERK_HUD_STRIP_ENABLED := false` 같은 단일 상수 게이트여도 되고 코드 제거여도 된다(선택 보고).
  게이트를 택하면 렌더러 씰은 게이트 on 픽스처로 유지하고, 제품 조건(off) 씰을 하나 추가한다(공허 GREEN 금지).
- 프리웜: 스트립 아이콘·발동 FX 호스트가 부트 프리웜 단계에 있으면 제거/유지 여부를 씰 계수와 함께 정리한다(GRT-042/063).

### A2. 보스 스킬카드 트레이 상향
- `stage1_pillar_hud_scene_drawer.gd` 의 `boss_skill_card_top_limit` 계산에서 스트립 항을 제거한다.
  트레이 원점 `get_field_anchors`: `(24, top_limit + 8)` → `(24, top_limit + 4)`. top_limit = 상단 띠(재화 밴드) 아래.
  16:9 실측 기준 y ≈ 52 (현행 56, 무공 보유 시 56 + 스트립 높이). 카드 툴팁·클릭 rect 는 그린 자리에서 발행(GRT-022).
- 상단 띠와 겹침 0 을 기하 JSON(`boss_card_tray` vs `top_bar.board_rect`/`currency_rect`)으로 증명.

### A3. 보스 열 하향 (풀블리드에서만)
- 현행: `BOSS_Y := 25`(`battle_scene_config.gd` + 중복 상수 6곳: `ball_update_static_config`, `smasher_void_phantom_state`,
  `battle_update_boss_ai_context_builder`, `battle_update_effects_owner_context_builder`, `battle_draw_playfield_scene_context` 등),
  보스 오브 앵커 `boss_orb_center = (W-91, 112)`. 16:9 풀블리드에서 상단 띠(41 field px)가 보스 패들 상단 16px 을 덮는다
  (`boss_occluded_height_px` 23 @1080p).
- 정책: `battle_playfield_width_policy.gd` 에 `get_boss_lane_y(width)` (풀블리드 = 25 + 24 = 49, 760 = 25) 와
  보스 오브 y (풀블리드 = 128, 760 계열 무변) 를 두고, 모든 BOSS_Y 소비자가 폴백 상수 대신 정책/owner `boss_pos` 를 읽게 감사한다.
  스테이지 스킬(달지 등 stage1 보스 스킬 원점)·보스 AI 예측·보스 로프(`boss_rope_left/right` 는 x 만)·보스 스프라이트 배치·
  히트박스·승리 하이라이트 캡처 모두 같은 값을 쓰는지 확인. 760 스테이지는 픽셀·수치 무변(반증: 760 에서 boss_pos.y == 25).
- 수용: 기하 JSON `boss_occluded_height_px == 0`, 보스 오브 프레임(상단 장식 포함)과 띠 겹침 0, 16:9·16:10·4K 캡처.
  가드율 하네스(`stage1_wide_boss_guard_rate_smoke`) 84% ±3 유지.

### 배치 A 씰
- `perk_hud_strip_disabled_smoke.gd`: 제품 조건에서 드로어가 스트립을 그리지 않고(draw 호출 0·호버 null·툴팁 없음), 발동 FX
  호스트가 켜지지 않는다. 반증 1: 게이트 on → RED.
- `stage1_wide_boss_row_smoke.gd`: 풀블리드 boss_pos.y 49·보스 오브 128·트레이 y 52·760 무변. 반증 2: 정책 하향 제거 → RED.
- 기존 feedback16 T2/T3 스트립 씰, boss card tooltip/avoidance 씰(GRT-023), `stage1_playfield_full_bleed_*` 기하 씰 개정.
- Vulkan: `run_stage1_playfield_width_fx_clip` 계열 래퍼로 16:9(1920x1080·3838x2157) 캡처 + 기하 JSON.

---

## 배치 B — 플레이어 이동속도 +50%·활주 거리 +30% (피드백 4, 5)

- 범위 가정(관제탑): **와이드(풀블리드) 전장 한정 배율**. 760 스테이지는 무변. 사용자가 "기본 속도" 라 했지만 현재 와이드
  전장에서 느려 보이는 것이 원인이고, 이미 `PLAYER_WIDE_MOVEMENT_SCALE` 노브가 그 자리다. 전역 상향이 필요하면 별도 결정.
- B1 이동: `battle_playfield_width_policy.gd` `PLAYER_WIDE_MOVEMENT_SCALE 1.0 → 1.5`.
  `battle_scene_player_control_config_builder._apply_wide_movement_scale` 가 `paddle_max_speed_multiplier`·`paddle_accel`·
  `paddle_turn_decel` 에 곱한다(현행). 5캐릭터 모두 같은 빌더를 지나는지 확인(세린 제트팩·근두운 비행·백린 탑승 고정 8 예외 유지:
  탑승 고정은 배율 뒤에 덮인다).
- B2 활주 거리: 정책에 `PLAYER_WIDE_DASH_DISTANCE_SCALE := 1.3` + `get_player_dash_distance_scale(width)`. 소비 지점은
  `smasher_dash_state.compute_dash_distance_multiplier` 결과에 곱하는 한 곳(퍽/천운 주사위 배율과 같은 채널). 세린 그림자 활주
  (`viper_skill_runtime` `ShadowDashDistance`)·다른 캐릭터 활주가 같은 채널을 읽는지 감사해 모두 1.3 이 되게 한다.
  PW-4 로프 "띠용" 반동(99.7px)은 활주 거리와 무관(반동 상수)이므로 무변이어야 한다(반증으로 확인).
- 수용: 와이드 활주 실이동 거리 = 760 의 1.30 ±0.02, 이동 최고속 1.50 배, 760 무변. 가드율 하네스는 보스 기준이라 무변 예상(재실행 보고).
- 씰 `wide_player_movement_scale_smoke.gd`(이동 1.5·활주 1.3·760 무변·로프 반동 무변), 반증 2(노브 1.0 복원 → RED, 활주 채널 우회 → RED).

---

## 배치 C — 건곤환문 워프 선을 HUD 구슬 안쪽으로 (피드백 6)

- 현행: `smasher_warp_gate_state.gd` 가 `x < 0` / `x + w > _field_width` 에서 반대편으로 감고, 포털 시각(`_spawn_wall_portal_pair`
  0 / `_field_width`)도 벽에 있다. 와이드에서는 PW-4 로프가 기력구슬(147, r55)·활주구슬(W-91, r55) 앞에서 패들을 막아 벽에
  닿을 수 없으므로 워프를 못 쓴다.
- 계약: 풀블리드에서 워프 선 = 플레이어 로프 경계선. 좌측 선 x_L = 기력구슬 오른쪽 림(147+55=202)+로프 여유, 우측 선
  x_R = 활주구슬 왼쪽 림(W-91-55)−로프 여유. 값은 `hud_rope_bounce_resolver`/`hud_rope_motion_state` 가 쓰는 플레이어 로프
  한계에서 읽는다(중복 상수 금지). 건곤환문 활성 중에는 그 선에서 로프 반동 대신 통과·감기(패들 왼끝이 x_L 을 넘으면 x_R 쪽으로,
  오른끝이 x_R 을 넘으면 x_L 쪽으로). 포털·입장 번쩍·잔상(`smasher_warp_gate_afterimage_state`)·거울 오프셋(`get_mirror_offset_x`)
  모두 같은 선을 쓴다. 760 은 벽(0/760) 그대로.
- 활성 중 이동 경계 `get_movement_bounds` 도 선 기준으로 열고, 비활성 복귀 시 로프 경계 복원. 활주로 선을 넘는 경우도 감긴다(로프
  띠용 발동 금지). 보스는 무관.
- 수용: 와이드에서 활성 중 패들이 x_L 을 넘으면 x_R 안쪽으로 나타나고 반대도 같다. 포털 그림이 구슬 안쪽 선에 선다. 760 무변.
- 씰 `warp_gate_hud_anchor_smoke.gd`(선 위치·감기 양방향·로프 미발동·760 벽 유지), 반증 2(선을 벽으로 되돌림 → RED, 로프가 먼저
  먹게 순서 바꿈 → RED). Vulkan 캡처 1장(활성 포털 위치).

---

## 공통 게이트
- 배치별 focused 스모크(신규+개정) 재실행, `run_headless_load_check.ps1`, `run_warning_scan.ps1 -Paths`, `git diff --check`,
  CI/pre-push 락스텝(`verify_focused_smoke_inventory.ps1`), 표시 변경은 Vulkan 캡처.
- 보고: 배치별 SHA·씰 목록·반증 로그·캡처 경로·가정/미실행 범위. 남은 경고(`WritheEmberMaterial` 프리셋 등)는 기존 별건.
