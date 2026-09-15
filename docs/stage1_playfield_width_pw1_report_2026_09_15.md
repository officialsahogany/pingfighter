# PW-1 스테이지 1 전장 확폭 후보 보고서

## 상태와 기준

- 상태: **review_pending — 구현·기능 검증 완료, 관제탑 착지 전 후보. 전체 프로젝트 GREEN 아님.**
- 코드 tip: `13c1924ce3f6c4ae313e7368e0a91f53d9951b5b`; 뒤의 보고/CI 커밋 SHA는 최종 전달 메시지에 기록한다.
- 기준 HEAD: `4f007690119a2cfbcd2800b73173c90acddd3c8f` (§5 아트 정정 포함).
- 브랜치: `codex/stage1-playfield-width-20260915`.
- 작업 트리: `C:/codex_gate_trees/frame_cost_p1_20260911`. 깨끗하고 잠기지 않았던 기존 게이트를 재사용했다. 기존 브랜치 참조는 보존했다.
- 본 트리 `D:/main/bosspong`는 읽기만 했다. 통합·푸시 없음. 미추적 아라울 PNG/배선 WIP 반입 없음.
- 코드 기준 tip 및 최종 검증 집계는 아래 완료 절에서 기록한다. 이 보고서 자체의 SHA는 자기 참조를 피하기 위해 최종 전달 메시지로 보고한다.

## 구현

폭 정책이 Stage 1의 전투/MAP_TRANSITION을 1000, Stage 2–8 및 Tower 비전투를 760으로 정한다. 오너에 저장된 폭을 5개 진입 경로에서 설정하고, 물리 게이트 이전 및 draw 진입에서 이미 존재하는 Tower flow만 조회해 동기화한다. MAP_OVERLAY/플로우 없음/비활성은 현재 값을 유지한다.

startup·ball update/reset/serve·AI·player control·effects·playfield/actor/pillar draw·HUD hover 경로가 같은 오너 폭을 읽는다. 공/패들 경계, 아이템 투척/배리어, 영물 순찰·소환, 공용 전체 화면 효과와 detached FX clip, 전리품, 상태/지속시간 HUD, 저장 대기 모달, 하이라이트가 이를 따른다. 밸런스 상수는 변경하지 않았다.

HEAD의 python_v1 바닥을 중앙 760px에 유지하고 양옆 120px를 미러 스트립으로 채운다. 11px 단청 모서리를 보존하고 가로 띠는 잘린 마지막 타일까지 반복한다. 착지 인트로와 전투가 같은 헬퍼를 호출한다. 폭 760의 바닥 호출은 기존 1회 호출 그대로다.

좌 HUD는 공통 geometry에서 화면 안으로 이동하며, 1000 폭에서 필드 이후에 HUD를 그려 겹친 부분도 보인다. 호버의 조기 경계 판정도 같은 이동을 따른다. 760의 draw 순서는 보존한다.

## 아라울 의존 항목

A2는 이 후보에서 구현하지 않았다. 기준 HEAD에는 `_draw_inner_map_frame` 및 아라울 PNG가 없다. 지시문의 `tower_sanjeok_bomb_fx_host.gd`도 기준 HEAD에는 없으므로 WIP에서 반입하지 않았다. 산적은 커밋된 `tower_sanjeok_combat_state/map_art` 경로와 실창으로 검증했다.

관제탑이 아라울 레인에 적용할 자기완결 헝크(함수 서명은 그 레인의 실제 서명을 유지):

```diff
--- a/godot/scripts/stages/stage1/stage1_pillar_background.gd
+++ b/godot/scripts/stages/stage1/stage1_pillar_background.gd
@@ -401,2 +401,8 @@
 func _draw_inner_map_frame(canvas: CanvasItem, game_offset: Vector2, game_size: Vector2) -> void:
+	if game_size.y <= 0.0 or CENTER_FRAME_WINDOW_RECT.size.y <= 0.0:
+		return
+	var field_aspect := game_size.x / game_size.y
+	var frame_aspect := CENTER_FRAME_WINDOW_RECT.size.x / CENTER_FRAME_WINDOW_RECT.size.y
+	if absf(field_aspect - frame_aspect) > 0.10:
+		return
 	if center_frame_texture == null or game_size.x <= 0.0 or game_size.y <= 0.0:
```

측정값: 760/750=1.013333, 982/916=1.072052, 차이 0.058719. 1000/750=1.333333과는 0.261281 차이. 따라서 제안된 0.01은 760에서도 숨기므로 미래 적용 헝크에 **0.10**을 사용한다. PW-1 API를 참조하지 않는다. 반증 (d)와 씰 6의 나무 틀 미호출 단언은 §5에 의해 해당 없음이며, 아라울 착지 레인에서 검증해야 한다.

## 관제탑 가정 A1–A8

| 가정 | 구현/판정 |
| --- | --- |
| A1 | 단일 정책 상수 1000, 높이 750. |
| A2 | §5대로 보고서 헝크만 제공. 실제 아라울 레인 검증은 관제탑. |
| A3 | python_v1 원본 중앙 + 미러 스트립. 이미지 생성/비트맵 변경 없음. |
| A4 | 11px 모서리·세로 띠, 상하 region 타일. |
| A5 | 좌 군집 공통 클램프 및 겹침 허용. 4:3 우 오브 초과는 별도 아래 기록. |
| A6 | COMBAT/MAP_TRANSITION 1000. ROUTE_AIM에서 760으로 스냅. 실제 전리품/보상 픽 상태가 COMBAT에서 1000을 유지함을 확인. |
| A7 | GPU SubViewport/readback/프레임 메타데이터/재생 bridge 모두 1000×750. |
| A8 | 기존 세로 여백 및 높이 750 유지. |

## HUD·전장 실측 (HEAD 아트)

실창 Vulkan Forward Mobile, NVIDIA RTX 5070. `--resolution`과 실제 DisplayServer/프레임버퍼 크기를 모두 단언하며 content_scale 축소를 끈다.

| 실제 뷰 | s | 전장 rect (x,y,w,h) | 좌 군집 왼끝 | 우 오브 오른끝 | 판정 |
| --- | ---: | --- | ---: | ---: | --- |
| 2020×1246 | 1.448 | (286,80,1448,1086) | 11.584 | 1965.680 | 수용 |
| 1920×1080 | 1.253333 | (333.333,70,1253.333,940) | 37.547 | 1787.200 | 수용 |
| 2560×1600 | 1.856 | (352,104,1856,1392) | 14.848 | 2504.960 | 수용 |
| 1600×1200 | 1.392 | (104,78,1392,1044) | 11.136 | 1649.120 | geometry만; 우 49.120px 초과, 기존 4:3 클래스 |
| Stage 2, 2020×1246 | 1.448 | (459.76,80,1100.48,1086) | 118.032 | 1791.920 | 760 보존 |

### 자체 좌측 앵커 조사

| 소비자 | 처리/호출 경로 |
| --- | --- |
| stage1_pillar_ui_layout | left_center를 클램프; context 종류와 무관. |
| skill_orb_tooltip_hover_state | 동일 layout 중심을 사용하며 조기 left-edge 거절 범위도 함께 이동. |
| stage1_pillar_hud_scene_drawer | 보스 카드 트레이는 군집 rect를 피하는 별도 슬롯; 실제 clamped cluster geometry를 조회. |
| runtime_perk_hud_strip_renderer | 독립 측면 열; 가용 폭을 검사하고 빈 열은 그리지 않음. 스킬 군집 앵커가 아님. |
| stage1_fallback_pillar_renderer | 전장 측면 장식 띠; HUD 군집이 아님. |
| stage1_pillar_ui_renderer | 통화 줄은 내부/외부 가용 폭 자동 배치; 군집 스킬/대시/레일은 공통 UI layout. |

## 리터럴 감사

명령: `rg -n '\b760(\.0)?\b|\b380(\.0)?\b|\b680(\.0)?\b' godot/scripts -g '*.gd'`.

기준 4f의 380개 파일, 634개 일치 줄을 아래 전수 분류했다. A의 상수 별칭 사용도 따라갔다: GAME_RIGHT(뼈장벽/유령/해골궁수), ARM_CENTER_MAX_X(용의 숨결), TARGET_MAX_X(영혼분신), SORTIE_CENTER_MAX_X(동반 영물)를 오너 폭으로 바꿨다. 공용 캐릭터·아이템·영물을 일괄 C로 제외하지 않았다. 줄 번호는 재현 가능한 **기준선** 위치다. A 파일의 정상 컨텍스트/인스턴스 폭은 변경 diff를 함께 검토한다. B에는 명시적 기본 인자, 무오너/비활성 초기 상태, 호환 상수도 포함한다.

| 파일 (godot/ 기준) | 분류 | 기준선 줄 / 소비 함수와 처리 |
| --- | --- | --- |
| &#96;scripts/ai/boss_ai_prediction_state.gd&#96; | B | L403 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_simulated_evasion_clears_the_ball&#96; |
| &#96;scripts/ai/boss_ai_state.gd&#96; | B | L215,236,275,345,792,849,916,1071,1315 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;update&#96;, &#96;_apply_lingpet_sand_prison_clamp&#96;, &#96;_apply_moloto…2580 tokens truncated… | L11 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/characters/smasher_nimbus_launch_fx_host.gd&#96; | A / B·C 잔존 | L32 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/characters/smasher_nimbus_ride_state.gd&#96; | A / B·C 잔존 | L44,160,222 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;update_input&#96; |
| &#96;scripts/characters/smasher_overdrive_meteor_fx_host.gd&#96; | B | L305,441 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_apply_layout&#96;, &#96;_ensure_nodes&#96; |
| &#96;scripts/characters/smasher_overdrive_meteor_presentation.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/characters/smasher_overdrive_state.gd&#96; | B | L33,614 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_resolve_auto_break_sign&#96; |
| &#96;scripts/characters/smasher_plasma_fx_host.gd&#96; | A / B·C 잔존 | L15,57,234 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_apply_state&#96; |
| &#96;scripts/characters/smasher_plasma_state.gd&#96; | B | L8 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/characters/smasher_recovery_renderer.gd&#96; | C | L261 — _draw_step_sigil: 380은 인장 최대 폭이며 전장 경계가 아님. 소비: &#96;_draw_step_sigil&#96; |
| &#96;scripts/characters/smasher_recovery_state.gd&#96; | B | L34 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/characters/smasher_void_phantom_fx_host.gd&#96; | A / B·C 잔존 | L21 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/characters/smasher_void_phantom_state.gd&#96; | A / B·C 잔존 | L17 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/characters/smasher_warp_gate_fx_host.gd&#96; | C | L212 — _ensure_portal_slot_count: 680은 포털 원점 기준 파티클 visibility_rect 높이. 소비: &#96;_ensure_portal_slot_count&#96; |
| &#96;scripts/characters/smasher_warp_gate_presentation.gd&#96; | A / B·C 잔존 | L10 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/characters/smasher_warp_gate_state.gd&#96; | A / B·C 잔존 | L20 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/characters/smasher_wheel_state.gd&#96; | A / B·C 잔존 | L77 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/characters/viper_chaos_spear_fx_host.gd&#96; | C | L400,418,1021 — _build_children/particle material: 로컬 파티클 AABB와 가속도; 전장 클립이 아님. 소비: &#96;_build_children&#96;, &#96;_build_inflow_particle_material&#96; |
| &#96;scripts/characters/viper_jetpack_state.gd&#96; | B | L10 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/characters/viper_ricochet_slash_fx_host.gd&#96; | A / B·C 잔존 | L37 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/characters/viper_skill_chaos_spear_effect_renderer.gd&#96; | A / B·C 잔존 | L267 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;draw_chaos_cancel_flash&#96; |
| &#96;scripts/characters/viper_skill_chaos_spear_runtime.gd&#96; | B | L33 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;start&#96; |
| &#96;scripts/characters/viper_skill_core_flip_runtime.gd&#96; | B | L118 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_update_wall_climb_phase&#96; |
| &#96;scripts/characters/viper_skill_geometry.gd&#96; | B | L23,251,447,464,488,522,562,570,625,628,710,729,840 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;shadow_step_predicted_ball&#96;, &#96;blade_horizontal_control_motion&#96;, &#96;dive_shockwave_boss_reach_radius&#96;, &#96;dive_shockwave_ring_touches_boss&#96;, &#96;emp_slip_start_state&#96; 등 |
| &#96;scripts/characters/viper_skill_kick_effect_renderer.gd&#96; | A / B·C 잔존 | L110 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;draw_phantom_kick_show_overlay&#96; |
| &#96;scripts/characters/viper_skill_marshal_kick_runtime.gd&#96; | B | L42,85,121,292,295 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;start_kick&#96;, &#96;update_kick&#96;, &#96;_apply_charge_hit&#96; |
| &#96;scripts/characters/viper_skill_particle_drawer.gd&#96; | A / B·C 잔존 | L977 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;draw_nerve_strike_effects&#96; |
| &#96;scripts/characters/viper_skill_ricochet_slash_runtime.gd&#96; | A / B·C 잔존 | L201,231 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_update_swing&#96;, &#96;apply_ball_motion&#96; |
| &#96;scripts/characters/viper_skill_shadow_step_runtime.gd&#96; | B | L16,40,60,123,220 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;update_lockon&#96;, &#96;try_dash_activation&#96;, &#96;_near_ball_target&#96;, &#96;apply_hit&#96; |
| &#96;scripts/characters/viper_skill_wall_leap_runtime.gd&#96; | A / B·C 잔존 | L487,611,640,822,1187 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_begin_entry&#96;, &#96;_update_lateral_position&#96;, &#96;_update_blade_flight&#96;, &#96;_sync_blast_fx_host&#96;, &#96;_ball_arrival_return_pos&#96; |
| &#96;scripts/characters/viper_wall_leap_blast_fx_host.gd&#96; | B | L190 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_apply_state&#96; |
| &#96;scripts/characters/yeonmyo_vision_chosik_state.gd&#96; | B | L186 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_activate&#96; |
| &#96;scripts/core/battle_draw_actor_context.gd&#96; | B | L437,440,453 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;build&#96; |
| &#96;scripts/core/battle_draw_pillar_context.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/battle_draw_playfield_scene_context.gd&#96; | A / B·C 잔존 | L9 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/battle_lingpet_interaction_input_router.gd&#96; | A / B·C 잔존 | L3 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/battle_loading_stained_glass_host.gd&#96; | C | L347 — _layout: 680은 로딩 진행 막대의 최대 폭. 소비: &#96;_layout&#96; |
| &#96;scripts/core/battle_mobile_touch_controller.gd&#96; | A / B·C 잔존 | L118,119,127,202 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_build_mobile_active_item_layout&#96;, &#96;_build_layout_context&#96;, &#96;_get_view_size&#96; |
| &#96;scripts/core/battle_playfield_ball_drawer.gd&#96; | B | L42 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;draw_ball&#96; |
| &#96;scripts/core/battle_playfield_effects_drawer.gd&#96; | A / B·C 잔존 | L833 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_build_node_fx_layout&#96; |
| &#96;scripts/core/battle_playfield_scene_drawer.gd&#96; | B | L48,106,485,527 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;draw_tower_route_playfield_border&#96;, &#96;draw_tower_route_selector_ball&#96;, &#96;build_reverb_screen_state&#96;, &#96;build_spellbreaker_ward_screen_state&#96; |
| &#96;scripts/core/battle_pso_prewarmer.gd&#96; | C | L626,659,1010,1375,1409,1789,1793,2121 — _prewarm_*: 셰이더 파이프라인 더미 상태; 실제 전투 컨텍스트가 아님. 소비: &#96;_prewarm_perk_fusion_spellbreaker_ward_shader_state&#96;, &#96;_prewarm_perk_fusion_reverb_shader_state&#96;, &#96;_prewarm_energy_ball_textures&#96;, &#96;_prewarm_angel_blessing_modal_shader_state&#96;, &#96;_prewarm_angel_blessing_absorb_shader_state&#96; 등 |
| &#96;scripts/core/battle_reward_modal_input_router.gd&#96; | A / B·C 잔존 | L94 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_get_view_size&#96; |
| &#96;scripts/core/battle_scene_actor_update_result_applier.gd&#96; | A / B·C 잔존 | L8 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/battle_scene_api.gd&#96; | A / B·C 잔존 | L332,336 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_align_player_to_current_paddle&#96; |
| &#96;scripts/core/battle_scene_bootstrap.gd&#96; | B | L13 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;initialize&#96; |
| &#96;scripts/core/battle_scene_config.gd&#96; | A / B·C 잔존 | L5 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/battle_scene_drawer.gd&#96; | A / B·C 잔존 | L89,605,669,727,754,1175 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;draw&#96;, &#96;_draw_transformed_playfield_scene&#96;, &#96;_draw_tower_ascent_playfield_flow_only&#96;, &#96;_resolve_playfield_transform&#96;, &#96;_build_draw_surface&#96; 등 |
| &#96;scripts/core/battle_scene_input_controller.gd&#96; | C | L37 — _build_tower_input_layout: ROUTE_AIM/비전투 탑 입력의 760 기준; 지시문 명시 보존. |
| &#96;scripts/core/battle_scene_lifecycle.gd&#96; | B | L100 — _build_startup_context: registry config가 없을 때만 760; 정상은 build_startup_context(owner). 소비: &#96;_build_startup_context&#96; |
| &#96;scripts/core/battle_scene_overlay_frame_controller.gd&#96; | A / B·C 잔존 | L394,424,427 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_sync_angel_blessing_overlay_host&#96;, &#96;_get_owner_player_pos&#96; |
| &#96;scripts/core/battle_scene_player_control_config_builder.gd&#96; | A / B·C 잔존 | L81,243,245 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;build_config&#96;, &#96;_align_optimus_paddle&#96; |
| &#96;scripts/core/battle_scene_state.gd&#96; | A / B·C 잔존 | L81 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/battle_terminal_screen_input_router.gd&#96; | A / B·C 잔존 | L101 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_get_view_size&#96; |
| &#96;scripts/core/battle_update_boss_ai_context_builder.gd&#96; | A / B·C 잔존 | L10,152 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_build_base_context&#96; |
| &#96;scripts/core/battle_update_effects_owner_context_builder.gd&#96; | A / B·C 잔존 | L6 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/battle_update_player_control_deps_builder.gd&#96; | A / B·C 잔존 | L8 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/character_debug_picker.gd&#96; | C | L243 — _get_panel_rect: 디버그 UI의 최소 뷰 규격, 실제 view_size를 기준으로 배치. 소비: &#96;_get_panel_rect&#96; |
| &#96;scripts/core/defeat_continue_ambient_renderer.gd&#96; | C | L95 — _draw_ambient_divine_motes: 뷰포트 중앙 효과의 최대 분포 폭. 소비: &#96;_draw_ambient_divine_motes&#96; |
| &#96;scripts/core/defeat_continue_revival_beat_state.gd&#96; | A / B·C 잔존 | L10 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/lingpet_debug_picker.gd&#96; | C | L1108 — _get_panel_rect: 디버그 UI 최소 뷰 규격. 소비: &#96;_get_panel_rect&#96; |
| &#96;scripts/core/stage_ball_spawn_intro.gd&#96; | A / B·C 잔존 | L22 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/stage_ball_spawn_intro_begin_lifecycle.gd&#96; | B | L10 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;begin_intro&#96; |
| &#96;scripts/core/stage_ball_spawn_intro_draw_lifecycle.gd&#96; | C | L8 — 기존 Python 80px inset을 설명하는 주석만 해당; 실행 폭은 config.game_width. |
| &#96;scripts/core/stage_ball_spawn_intro_fx_host.gd&#96; | A / B·C 잔존 | L13,14,15,26 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/stage_ball_spawn_intro_initial_entity_lifecycle.gd&#96; | B | L7 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;spawn_initial_entities&#96; |
| &#96;scripts/core/stage_ball_spawn_intro_phase_1_updater.gd&#96; | B | L7 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;update&#96; |
| &#96;scripts/core/stage_clear_reward_resolver.gd&#96; | B | L477,638 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_try_start_active_reward_acquisition_cinematic&#96;, &#96;_try_start_acquisition_cinematic&#96; |
| &#96;scripts/core/stage_landing_intro.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/victory_highlight_frame_capture_state.gd&#96; | A / B·C 잔존 | L9,10 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/victory_highlight_frame_renderer.gd&#96; | A / B·C 잔존 | L9 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/victory_highlight_playback_state.gd&#96; | A / B·C 잔존 | L5 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/victory_highlight_renderer.gd&#96; | A / B·C 잔존 | L6 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/victory_loot_phase_state.gd&#96; | A / B·C 잔존 | L29 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/core/weather_debug_picker.gd&#96; | C | L187 — _get_panel_rect: 디버그 UI 최소 뷰 규격. 소비: &#96;_get_panel_rect&#96; |
| &#96;scripts/effects/boss_electrocution_field_fx_host.gd&#96; | B | L118 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;drive_from_context&#96; |
| &#96;scripts/effects/boss_soul_ascension_fx_host.gd&#96; | A / B·C 잔존 | L64,131,152 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;prewarm&#96;, &#96;_particles&#96;, &#96;sync_layout&#96; |
| &#96;scripts/hud/active_item_hud_interaction_controller.gd&#96; | A / B·C 잔존 | L77,78,86,130 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_build_layout&#96;, &#96;_build_layout_context&#96;, &#96;_get_view_size&#96; |
| &#96;scripts/hud/active_item_use_tutorial_hint.gd&#96; | A / B·C 잔존 | L150,154,160,268,344 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;get_highlight_rect&#96;, &#96;_draw_slot_highlight&#96;, &#96;_build_scene_config&#96; |
| &#96;scripts/hud/angel_blessing_roll_overlay_host.gd&#96; | A / B·C 잔존 | L8,21,75,426,539,550,552,556,710,730 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_build_children&#96;, &#96;_draw_modal&#96;, &#96;_draw_result_cards&#96;, &#96;_draw_absorption&#96; |
| &#96;scripts/hud/character_info_overlay_host.gd&#96; | B | L3 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/hud/character_info_overlay_layout.gd&#96; | C | L30 — update_frame_layout: 380은 정보 패널 열 최대 폭. 소비: &#96;update_frame_layout&#96; |
| &#96;scripts/hud/ember_top_bar_chrome.gd&#96; | B | L23 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;build_layout&#96; |
| &#96;scripts/hud/ember_victory_fx_host.gd&#96; | C | L171 — sync_layout → Scroll.SCROLL_BOARD_ASPECT: 700px 점수판 아트에 맞추는 source scale; 클립은 실제 viewport/size. 소비: &#96;sync_layout&#96; |
| &#96;scripts/hud/horizontal_timer_gauge_stack.gd&#96; | A / B·C 잔존 | L10 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;get_timer_bar_position&#96; |
| &#96;scripts/hud/lingpet_overflow_choice_overlay_host.gd&#96; | C | L16 — CHOICE_REFERENCE_SIZE: 선택창 아트 기준 캔버스, 실제 뷰 중앙에 배치. |
| &#96;scripts/hud/mystic_dice_overlay_renderer.gd&#96; | C | L335,426 — _draw_result_panel/_responsive_font_size: 화면 UI 패널 최대 폭과 글꼴 기준 크기. 소비: &#96;_draw_result_panel&#96;, &#96;_responsive_font_size&#96; |
| &#96;scripts/hud/perk_fusion_overlay_renderer.gd&#96; | C | L1444,1446 — _prepare_ascension_layout_cache: card_band_width_ratio는 760 아트 기준 QA receipt만 기록; 그리기는 실제 view_size/slot_row_rect. 소비: &#96;_prepare_ascension_layout_cache&#96; |
| &#96;scripts/hud/runtime_perk_debug_picker.gd&#96; | C | L27 — TOOLTIP_MAX_WIDTH: 툴팁 최대 폭. |
| &#96;scripts/hud/runtime_perk_overlay_renderer.gd&#96; | B | L5334,5369 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_tower_reward_absorption_position&#96;, &#96;_draw_tower_reward_absorption&#96; |
| &#96;scripts/hud/scoreboard_overlay_renderer.gd&#96; | C | L16 — SCROLL_BOARD_ASPECT: 원본 점수판 비율 680/380. |
| &#96;scripts/hud/skill_orb_tooltip_hover_state.gd&#96; | A / B·C 잔존 | L46,126,271,326,381,446,456 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;update_hover_state&#96;, &#96;_find_hovered_skill_fast&#96;, &#96;_find_hovered_horn_strawberry_skill_fast&#96;, &#96;_find_hovered_odins_eye_skill_fast&#96;, &#96;_find_hovered_commando_firearm_fast&#96; 등 |
| &#96;scripts/hud/skill_orb_tooltip_overlay.gd&#96; | A / B·C 잔존 | L31,54 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_draw&#96;, &#96;_build_scene_config&#96; |
| &#96;scripts/hud/skill_orb_tooltip_tutorial_hint_geometry.gd&#96; | A / B·C 잔존 | L34,38,83 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;get_highlight_rect&#96;, &#96;_build_scene_config&#96; |
| &#96;scripts/hud/smasher_skill_orb_tooltip_renderer.gd&#96; | B | L398 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_build_hover_context&#96; |
| &#96;scripts/hud/viper_practice_mode.gd&#96; | A / B·C 잔존 | L32,36 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_aipill_behavior.gd&#96; | B | L3 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/items/active_item_brick_wall_effect_renderer.gd&#96; | B | L9 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/items/active_item_brick_wall_geometry.gd&#96; | A / B·C 잔존 | L5 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_campfire_runtime.gd&#96; | A / B·C 잔존 | L5 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_chukjibu_renderer.gd&#96; | B | L6 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/items/active_item_commando_supply_actions.gd&#96; | B | L139,217 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;clear_doping_potion&#96;, &#96;_get_vector2_property&#96; |
| &#96;scripts/items/active_item_dash_boost_particles.gd&#96; | B | L5 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/items/active_item_effect_context_builder.gd&#96; | A / B·C 잔존 | L3 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_effect_controller.gd&#96; | A / B·C 잔존 | L36 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_effect_renderer.gd&#96; | A / B·C 잔존 | L15 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_field_item_motion.gd&#96; | A / B·C 잔존 | L8 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_field_spawn_portals.gd&#96; | A / B·C 잔존 | L14 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_geumgang_barrier_renderer.gd&#96; | B | L42 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;draw&#96; |
| &#96;scripts/items/active_item_gyeongsinhwan_particles.gd&#96; | B | L5 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/items/active_item_heupinjin_renderer.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_holy_barrier_particles.gd&#96; | A / B·C 잔존 | L5 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_magnet_field_pull.gd&#96; | B | L3 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/items/active_item_molotov_fx_host.gd&#96; | B | L184 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_apply_state&#96; |
| &#96;scripts/items/active_item_paddle_sync.gd&#96; | A / B·C 잔존 | L5 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_pickup_effect_state.gd&#96; | B | L5 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/items/active_item_pickup_router.gd&#96; | B | L134 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_try_start_acquisition_cinematic&#96; |
| &#96;scripts/items/active_item_player_center_reader.gd&#96; | B | L5 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/items/active_item_throw_activation.gd&#96; | A / B·C 잔존 | L8 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_throw_banana.gd&#96; | A / B·C 잔존 | L10,77,123,141 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;throw_banana&#96;, &#96;update_projectiles&#96;, &#96;land_banana&#96;, &#96;update_landed&#96; |
| &#96;scripts/items/active_item_throw_boomerang.gd&#96; | A / B·C 잔존 | L116,180 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;update_boomerangs&#96;, &#96;update_outgoing&#96; |
| &#96;scripts/items/active_item_throw_controller.gd&#96; | A / B·C 잔존 | L25 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_throw_dynamite.gd&#96; | A / B·C 잔존 | L10,56,113,226,276,387 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;throw_dynamite&#96;, &#96;place_dynamite&#96;, &#96;detonate_placed_on_round_end&#96;, &#96;_update_projectiles&#96;, &#96;_update_placed&#96; 등 |
| &#96;scripts/items/active_item_throw_flare_renderer.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_throw_grenade_flare.gd&#96; | A / B·C 잔존 | L233,319,471 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;apply_grenade_boss_effect&#96;, &#96;apply_flare_boss_confusion&#96;, &#96;_resolve_radial_effect_center&#96; |
| &#96;scripts/items/active_item_throw_molotov.gd&#96; | A / B·C 잔존 | L45,154,275,325 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;update_molotovs&#96;, &#96;update_fire_zones&#96;, &#96;_resolve_fire_zone_center&#96;, &#96;_apply_fire_knockback_step&#96; |
| &#96;scripts/items/active_item_throw_molotov_renderer.gd&#96; | A / B·C 잔존 | L21 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_throw_soap.gd&#96; | A / B·C 잔존 | L10,50,96,118,258 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;throw_soap&#96;, &#96;update_projectiles&#96;, &#96;land_soap&#96;, &#96;update_landed&#96;, &#96;update_boss_slip&#96; |
| &#96;scripts/items/active_item_throw_spider_mine.gd&#96; | A / B·C 잔존 | L15,67,189 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;deploy_mine&#96;, &#96;update_mines&#96;, &#96;apply_boss_effect&#96; |
| &#96;scripts/items/active_item_throw_tear_gas.gd&#96; | A / B·C 잔존 | L64,115,299,527 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;update_projectiles&#96;, &#96;update_zones&#96;, &#96;_resolve_gas_zone_center&#96;, &#96;_update_zone_particles&#96; |
| &#96;scripts/items/active_item_timed_paddle_effects.gd&#96; | B | L3 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/items/active_item_timer_gauge_renderer.gd&#96; | B | L15 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/items/active_item_trampoline_runtime.gd&#96; | A / B·C 잔존 | L6 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/active_item_yosul_pocket_watch_renderer.gd&#96; | A / B·C 잔존 | L7,8 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/elixir_of_mastery_cinematic_draw.gd&#96; | C | L339 — _draw_textured_buildup: 수렴 스프라이트 크기, 전장 폭/중심이 아님. 소비: &#96;_draw_textured_buildup&#96; |
| &#96;scripts/items/horn_strawberry_bomb_state.gd&#96; | A / B·C 잔존 | L41,62,230,279,281,428 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;reset&#96;, &#96;_spawn_bomb&#96;, &#96;_update_bombs&#96;, &#96;_get_player_center&#96; |
| &#96;scripts/items/horn_strawberry_eat_state.gd&#96; | B | L148 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_get_player_stem_origin&#96; |
| &#96;scripts/items/horn_strawberry_field_state.gd&#96; | A / B·C 잔존 | L185 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_spawn_barrier&#96; |
| &#96;scripts/items/horn_strawberry_horn_charge_state.gd&#96; | B | L294,304,311 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_get_player_center&#96;, &#96;_get_boss_center&#96;, &#96;_get_charge_target_center&#96; |
| &#96;scripts/items/horn_strawberry_transform_cinematic_renderer.gd&#96; | A / B·C 잔존 | L10 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/mythic_item_acquisition_cinematic_v2.gd&#96; | C | L14,450,494,497 — 뷰포트 중앙의 독립 760×750 획득 아트 캔버스; 나머지 680/380은 입자 속도/가속. 소비: &#96;_build_burst_particles&#96;, &#96;_build_absorb_particles&#96; |
| &#96;scripts/items/mythic_item_acquisition_presentation_factory.gd&#96; | C | L6,174,212,215 — 획득 모달의 로컬 아트 캔버스/입자 가속; 게임 벽을 결정하지 않음. 소비: &#96;_build_burst_particles&#96;, &#96;_build_absorb_particles&#96; |
| &#96;scripts/items/mythic_item_acquisition_visual_envelope.gd&#96; | C | L3 — 획득 아트의 로컬 중심; 호스트가 실제 viewport 중앙으로 이동. |
| &#96;scripts/items/mythic_item_adversity_armor_runtime.gd&#96; | A / B·C 잔존 | L16 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/mythic_item_armor_field_renderer.gd&#96; | B | L54 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;draw_adversity_armor_effect&#96; |
| &#96;scripts/items/mythic_item_baal_boots_runtime.gd&#96; | B | L85,252,314,341 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;apply_boss_hit&#96;, &#96;build_absorb_particles&#96;, &#96;update_projectiles&#96;, &#96;apply_projectile_hit&#96; |
| &#96;scripts/items/mythic_item_celestial_armor_runtime.gd&#96; | B | L19 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/items/mythic_item_field_effect_renderer.gd&#96; | A / B·C 잔존 | L211 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;draw_field_effects&#96; |
| &#96;scripts/items/mythic_item_hermes_field_renderer.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/mythic_item_odins_eye_runtime.gd&#96; | A / B·C 잔존 | L561 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_update_dark_swamp_runtime&#96; |
| &#96;scripts/items/mythic_item_owner_syncer.gd&#96; | B | L756 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;sync_bulkup_paddle_scale&#96; |
| &#96;scripts/items/mythic_item_pandora_legacy_runtime.gd&#96; | A / B·C 잔존 | L199 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_selection_view&#96; |
| &#96;scripts/items/mythic_item_ragnarok_runtime.gd&#96; | B | L131 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;apply_boss_hit&#96; |
| &#96;scripts/items/mythic_item_runtime_constants.gd&#96; | B | L124 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/items/mythic_item_shrapnel_armor_runtime.gd&#96; | A / B·C 잔존 | L21 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/mythic_item_venom_mist_fx_host.gd&#96; | A / B·C 잔존 | L10 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/mythic_item_yangui_hoechun_runtime.gd&#96; | A / B·C 잔존 | L11 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/odins_eye_dark_swamp_state.gd&#96; | C | L28 — 760은 경계 계약 설명 주석만 해당; 실행 폭은 전달 context. |
| &#96;scripts/items/odins_eye_presentation_fx_host.gd&#96; | A / B·C 잔존 | L5 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/items/pandora_casket_chrome_drawer.gd&#96; | A / B·C 잔존 | L101 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;prepare_view&#96; |
| &#96;scripts/lingpet/lingpet_afterglow_leak_state.gd&#96; | A / B·C 잔존 | L8 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_banana_slice_skill.gd&#96; | A / B·C 잔존 | L8 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_bomb_surprise_skill.gd&#96; | B | L6 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/lingpet/lingpet_bone_barrier_skill.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_bubble_trap_skill.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_companion_defense_state.gd&#96; | B | L3 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/lingpet/lingpet_companion_motion_state.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_doll_curse_skill.gd&#96; | A / B·C 잔존 | L10 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_dragon_breath_skill.gd&#96; | A / B·C 잔존 | L18,40 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_dragon_wing_skill.gd&#96; | A / B·C 잔존 | L6 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_dwarf_magic_skill.gd&#96; | B | L26 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. |
| &#96;scripts/lingpet/lingpet_egg_field_state.gd&#96; | A / B·C 잔존 | L5,356 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_apply_ball_hit_knockback&#96; |
| &#96;scripts/lingpet/lingpet_gatling_burst_skill.gd&#96; | A / B·C 잔존 | L8 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_ghost_summon_skill.gd&#96; | A / B·C 잔존 | L8 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_gravity_accel_skill.gd&#96; | A / B·C 잔존 | L22 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_guardian_star_presentation.gd&#96; | C | L27 — normalized_quality: 순찰 속도 능력치 정규화 분모 380; 밸런스 보존. 소비: &#96;normalized_quality&#96; |
| &#96;scripts/lingpet/lingpet_headbutt_renderer.gd&#96; | A / B·C 잔존 | L3 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_headbutt_skill.gd&#96; | A / B·C 잔존 | L6 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_hydro_sphere_skill.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_milk_production_skill.gd&#96; | A / B·C 잔존 | L8 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_milk_shot_skill.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_moon_orbit_skill.gd&#96; | A / B·C 잔존 | L6 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_puppet_grab_skill.gd&#96; | A / B·C 잔존 | L20 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_ring_dash_state.gd&#96; | A / B·C 잔존 | L9 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_sand_prison_skill.gd&#96; | A / B·C 잔존 | L17 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_skeleton_archer_skill.gd&#96; | A / B·C 잔존 | L11 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_solar_bolt_skill.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_soul_clone_skill.gd&#96; | A / B·C 잔존 | L10 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_starlight_tracking_state.gd&#96; | B | L18 — _predict_drop_x_at_y는 context.play_right/width를 먼저 읽음. common bridge가 실제 드롭 context를 전달. |
| &#96;scripts/lingpet/lingpet_star_coil_skill.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_thunder_orb_skill.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/lingpet/lingpet_wild_roar_skill.gd&#96; | A / B·C 잔존 | L7 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/network/online_match_protocol.gd&#96; | C | L486,491,501,552 — OnlineMatch 전용 시뮬/와이어/렌더 경로; 양측 합의 폭 760 보존. 소비: &#96;_event_to_wire&#96;, &#96;_event_from_wire&#96;, &#96;_sanitize_paddle&#96;, &#96;_sanitize_event&#96; |
| &#96;scripts/network/online_match_renderer.gd&#96; | C | L7 — OnlineMatch 전용 시뮬/와이어/렌더 경로; 양측 합의 폭 760 보존. |
| &#96;scripts/network/online_match_runtime.gd&#96; | C | L200,203 — OnlineMatch 전용 시뮬/와이어/렌더 경로; 양측 합의 폭 760 보존. 소비: &#96;_process_online_audio&#96; |
| &#96;scripts/network/online_match_session.gd&#96; | C | L229 — OnlineMatch 전용 시뮬/와이어/렌더 경로; 양측 합의 폭 760 보존. 소비: &#96;project_world_state_for_side&#96; |
| &#96;scripts/network/online_match_simulation.gd&#96; | C | L13 — OnlineMatch 전용 시뮬/와이어/렌더 경로; 양측 합의 폭 760 보존. |
| &#96;scripts/network/online_paddle_state.gd&#96; | C | L6 — OnlineMatch 전용 시뮬/와이어/렌더 경로; 양측 합의 폭 760 보존. |
| &#96;scripts/plaza/plaza_actor_visual_projection.gd&#96; | C | L5 — PlazaScene의 독립 월드/건물/실내/아트 경로; 전투 필드와 별도. |
| &#96;scripts/plaza/plaza_asset_loader.gd&#96; | C | L609 — PlazaScene의 독립 월드/건물/실내/아트 경로; 전투 필드와 별도. 소비: &#96;build_building_specs&#96; |
| &#96;scripts/plaza/plaza_background_renderer.gd&#96; | C | L6 — PlazaScene의 독립 월드/건물/실내/아트 경로; 전투 필드와 별도. |
| &#96;scripts/plaza/plaza_character_info_overlay_host.gd&#96; | C | L5 — PlazaScene의 독립 월드/건물/실내/아트 경로; 전투 필드와 별도. |
| &#96;scripts/plaza/plaza_interior_layout.gd&#96; | C | L6 — PlazaScene의 독립 월드/건물/실내/아트 경로; 전투 필드와 별도. |
| &#96;scripts/plaza/plaza_map_layout_generator.gd&#96; | C | L70 — PlazaScene의 독립 월드/건물/실내/아트 경로; 전투 필드와 별도. |
| &#96;scripts/plaza/plaza_map_road_skeleton_r3.gd&#96; | C | L67 — PlazaScene의 독립 월드/건물/실내/아트 경로; 전투 필드와 별도. |
| &#96;scripts/plaza/plaza_scene.gd&#96; | C | L38 — PlazaScene의 독립 월드/건물/실내/아트 경로; 전투 필드와 별도. |
| &#96;scripts/plaza/plaza_theme_catalog.gd&#96; | C | L9,15,21,27,33,39 — PlazaScene의 독립 월드/건물/실내/아트 경로; 전투 필드와 별도. |
| &#96;scripts/plaza/plaza_warp_pillar_fx_host.gd&#96; | C | L152 — PlazaScene의 독립 월드/건물/실내/아트 경로; 전투 필드와 별도. 소비: &#96;_ensure_actor_count&#96; |
| &#96;scripts/status/player_status_indicator_strip_renderer.gd&#96; | A / B·C 잔존 | L91 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;get_strip_rect&#96; |
| &#96;scripts/tower_ascent/tower_ascent_floor_ember_charge.gd&#96; | C | L23 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. |
| &#96;scripts/tower_ascent/tower_ascent_flow_economy_progress.gd&#96; | C | L34 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. 소비: &#96;_grant_floor_ember_charge&#96; |
| &#96;scripts/tower_ascent/tower_ascent_flow_node_progress.gd&#96; | C | L1058 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. 소비: &#96;_configure_guardian_spring_presentation&#96; |
| &#96;scripts/tower_ascent/tower_ascent_flow_renderer.gd&#96; | C | L190,234,4875,5035,5513,5879,6016,6216,6285,6555,6596,7661 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. 소비: &#96;_draw_node_modal&#96;, &#96;_draw_shop_item_tooltip&#96;, &#96;_draw_taiji_elder_presentation&#96;, &#96;_draw_taiji_elder_figure&#96;, &#96;_draw_guardian_spring_presentation&#96; 등 |
| &#96;scripts/tower_ascent/tower_ascent_flow_state.gd&#96; | C | L146 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. |
| &#96;scripts/tower_ascent/tower_ascent_map_generator.gd&#96; | C | L1479 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. 소비: &#96;_lane_position&#96; |
| &#96;scripts/tower_ascent/tower_ascent_node_modal_state.gd&#96; | C | L94,113,298 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. 소비: &#96;handle_button_hover_audio&#96;, &#96;configure_guardian_spring_presentation&#96; |
| &#96;scripts/tower_ascent/tower_ascent_settlement_renderer.gd&#96; | C | L531 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. 소비: &#96;draw&#96; |
| &#96;scripts/tower_ascent/tower_ascent_tuning.gd&#96; | C | L110,156 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. 소비: &#96;seed_node_embers&#96; |
| &#96;scripts/tower_ascent/tower_campfire_presentation_asset_catalog.gd&#96; | C | L25 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. |
| &#96;scripts/tower_ascent/tower_campfire_presentation_state.gd&#96; | C | L13 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. |
| &#96;scripts/tower_ascent/tower_combat_save_overlay.gd&#96; | A / B·C 잔존 | L52 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;_ready&#96; |
| &#96;scripts/tower_ascent/tower_floor_title_chrome_drawer.gd&#96; | C | L44 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. 소비: &#96;build_layout&#96; |
| &#96;scripts/tower_ascent/tower_guardian_spring_presentation_asset_catalog.gd&#96; | C | L16 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. |
| &#96;scripts/tower_ascent/tower_guardian_spring_presentation_state.gd&#96; | C | L10,78,208,266,273 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. 소비: &#96;_build_prayer_result_model&#96;, &#96;configure&#96; |
| &#96;scripts/tower_ascent/tower_monkey_combat_state.gd&#96; | B | L198 — draw_playfield의 context.width/height 기본값. 소비: &#96;draw_playfield&#96; |
| &#96;scripts/tower_ascent/tower_reward_card_spec.gd&#96; | C | L6 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. |
| &#96;scripts/tower_ascent/tower_reward_pick_state.gd&#96; | B | L33 — draw/handle_input/build_view_model 기본 인자만 VIEW_SIZE; COMBAT 보상 모달은 실제 view_size 전달(실창 확인). |
| &#96;scripts/tower_ascent/tower_rpg_dialogue_state.gd&#96; | C | L13 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. |
| &#96;scripts/tower_ascent/tower_scripted_event_currency_fx_host.gd&#96; | C | L8 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. |
| &#96;scripts/tower_ascent/tower_scripted_event_presentation_state.gd&#96; | C | L16 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. |
| &#96;scripts/tower_ascent/tower_start_card_state.gd&#96; | C | L772 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. 소비: &#96;_get_view_size&#96; |
| &#96;scripts/tower_ascent/tower_taiji_elder_presentation_state.gd&#96; | C | L15 — Tower 비전투 노드/지도/정산/제목 경로; COMBAT 필드의 물리 경계 소유자가 아님. |
| &#96;scripts/ui/character_select_data.gd&#96; | C | L1720,1728 — 캐릭터 선택/메인 메뉴/결과 화면의 viewport 또는 원본 아트 좌표; 전투 필드 경계가 아님. 소비: &#96;get_characters&#96; |
| &#96;scripts/ui/main_menu_ambient_projection.gd&#96; | C | L18 — 캐릭터 선택/메인 메뉴/결과 화면의 viewport 또는 원본 아트 좌표; 전투 필드 경계가 아님. |
| &#96;scripts/ui/stage_clear_result_cinematic_position_helper.gd&#96; | C | L6 — 캐릭터 선택/메인 메뉴/결과 화면의 viewport 또는 원본 아트 좌표; 전투 필드 경계가 아님. |
| &#96;scripts/ui/stage_clear_result_layout_helper.gd&#96; | C | L15,33,104,167 — 캐릭터 선택/메인 메뉴/결과 화면의 viewport 또는 원본 아트 좌표; 전투 필드 경계가 아님. 소비: &#96;get_box_layout&#96;, &#96;get_player_victory_actor_rect&#96;, &#96;get_stage2_boss_result_draw_rect&#96; |
| &#96;scripts/stages/common/stage_playfield_bounds.gd&#96; | B | L8 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;get_right&#96; |
| &#96;scripts/stages/common/weather_event_renderer.gd&#96; | A / B·C 잔존 | L5 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/stages/common/weather_event_state.gd&#96; | A / B·C 잔존 | L31 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/stages/stage1/stage1_active_item_hud_scene_drawer.gd&#96; | B | L21,33 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;draw&#96; |
| &#96;scripts/stages/stage1/stage1_balloon_event.gd&#96; | B | L19 — configure_bounds에서 전달 폭을 저장; 상수는 초기/무오너 폴백. |
| &#96;scripts/stages/stage1/stage1_balloon_runtime_state.gd&#96; | B | L3 — configure_bounds/_sync_geometry가 컨텍스트 폭을 사용; 상수는 기본값. |
| &#96;scripts/stages/stage1/stage1_balloon_starpoint_state.gd&#96; | B | L14 — 실제 드롭 context의 width/play_right 우선; 상수는 무컨텍스트 기본값. |
| &#96;scripts/stages/stage1/stage1_dalji_spinning_top_renderer.gd&#96; | C | L37 — 512px 원본 팽이 텍스처의 tip 앵커 좌표. |
| &#96;scripts/stages/stage1/stage1_dalji_spinning_top_skill_state.gd&#96; | B | L316 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_update_tops&#96; |
| &#96;scripts/stages/stage1/stage1_gaksital_fan_throw_skill_state.gd&#96; | B | L181 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_update_fans&#96; |
| &#96;scripts/stages/stage1/stage1_pillar_ambient_state.gd&#96; | A / B·C 잔존 | L8 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. |
| &#96;scripts/stages/stage1/stage1_pillar_background.gd&#96; | B | L60,69,82 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;prewarm_assets&#96;, &#96;prewarm_assets_step&#96;, &#96;_prewarm_assets_step_with_phase_trace&#96; |
| &#96;scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd&#96; | B | L254,716,741 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;draw&#96;, &#96;_prepare_top_bar_currency&#96; |
| &#96;scripts/stages/stage1/stage1_pillar_scene_drawer.gd&#96; | A / B·C 잔존 | L65,136 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;draw&#96;, &#96;draw_pillar_background_overlay&#96; |
| &#96;scripts/stages/stage1/stage1_player_actor_renderer.gd&#96; | A / B·C 잔존 | L518,2183 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;draw&#96;, &#96;build_possession_plan&#96; |
| &#96;scripts/stages/stage1/stage1_playfield_renderer.gd&#96; | A / B·C 잔존 | L122,124,133,396 — 실제 폭·중심·클립 소비를 owner/context로 치환. 남은 760은 호환 기본값, 380/680 중 아트·시간·속도 값은 보존. 소비: &#96;prewarm_runtime_assets_step&#96;, &#96;draw&#96;, &#96;_draw_stadium_guide_marks&#96; |
| &#96;scripts/stages/stage1/stage1_pododaejang_patrol_guards_skill_state.gd&#96; | B | L103,270 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_spawn_guards&#96;, &#96;_update_exiting_guards&#96; |
| &#96;scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd&#96; | B | L84 — 전달 context/config/options/실제 owner 좌표가 우선. 상수·기본 인자는 무오너/비활성/미전달 경로의 760 호환 폴백. 소비: &#96;_draw_hud&#96; |
| &#96;scripts/stages/stage2/stage2_arachne_boss_state.gd&#96; | C | L36,62 — Stage 2 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage2/stage2_arachne_web_fx_host.gd&#96; | C | L10 — Stage 2 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage2/stage2_cheongringwi_frame_metadata.gd&#96; | C | L67 — Stage 2 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage2/stage2_molewang_boss_state.gd&#96; | C | L46,576 — Stage 2 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;_resolve_tunnel_emerge_pos&#96; |
| &#96;scripts/stages/stage2/stage2_monkey_banana_event.gd&#96; | C | L14 — Stage 2 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage2/stage2_pillar_assets.gd&#96; | C | L37 — Stage 2 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage2/stage2_pillar_background.gd&#96; | C | L709,790,1102,1111,1122 — Stage 2 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw_playfield_overlay&#96;, &#96;draw_playfield_obstacles&#96;, &#96;prewarm_assets&#96;, &#96;prewarm_assets_step&#96;, &#96;get_ambient_visual_snapshot&#96; |
| &#96;scripts/stages/stage2/stage2_pillar_scene_drawer.gd&#96; | C | L84,145 — Stage 2 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96;, &#96;draw_pillar_background_overlay&#96; |
| &#96;scripts/stages/stage2/stage2_playfield_renderer.gd&#96; | C | L146,307 — Stage 2 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96;, &#96;get_layout_snapshot&#96; |
| &#96;scripts/stages/stage2/stage2_rock_lifecycle_coordinator.gd&#96; | C | L20 — Stage 2 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage2/stage2_rustle_coordinator.gd&#96; | C | L12 — Stage 2 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage2/stage2_rustle_state.gd&#96; | C | L7,8,17,18 — Stage 2 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;reset&#96; |
| &#96;scripts/stages/stage3/stage3_actor_renderer.gd&#96; | C | L160 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;_draw_kuromi_awakening_overlay&#96; |
| &#96;scripts/stages/stage3/stage3_alice_boss_state.gd&#96; | C | L15,581 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;_get_player_center&#96; |
| &#96;scripts/stages/stage3/stage3_alice_mirror_fx_host.gd&#96; | C | L12,38,62,66,229,270,931 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw_identity_background&#96;, &#96;sync_effect&#96;, &#96;_apply_playfield_transform&#96; |
| &#96;scripts/stages/stage3/stage3_alice_mirror_presentation.gd&#96; | C | L14 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd&#96; | C | L248 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;_draw_wand_gauge&#96; |
| &#96;scripts/stages/stage3/stage3_boss_skill_scheduler.gd&#96; | C | L11 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage3/stage3_curse_chest_state.gd&#96; | C | L8 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage3/stage3_kuromi_eating_state.gd&#96; | C | L7 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage3/stage3_kuromi_fracture_particles.gd&#96; | C | L17 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage3/stage3_menhera_skill_effect_renderer.gd&#96; | C | L6 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage3/stage3_pillar_scene_drawer.gd&#96; | C | L22 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96; |
| &#96;scripts/stages/stage3/stage3_playfield_presentation_state.gd&#96; | C | L24 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;reset&#96; |
| &#96;scripts/stages/stage3/stage3_playfield_renderer.gd&#96; | C | L13,171 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96; |
| &#96;scripts/stages/stage3/stage3_psychoball_state.gd&#96; | C | L7 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage3/stage3_starpoint_state.gd&#96; | C | L17 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage3/stage3_tail_whip_state.gd&#96; | C | L8 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage3/stage3_tear_shower_state.gd&#96; | C | L7 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage3/stage3_teddy_bear_boss_state.gd&#96; | C | L14 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage3/stage3_teddy_skill_fx_host.gd&#96; | C | L29,68,69,1272 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;_sync_deadly_hug&#96; |
| &#96;scripts/stages/stage3/stage3_variant_boss_renderer.gd&#96; | C | L10 — Stage 3 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage4/stage4_bird_event.gd&#96; | C | L20 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage4/stage4_bird_payload_factory.gd&#96; | C | L3 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage4/stage4_bird_starpoint_state.gd&#96; | C | L15 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage4/stage4_brazier_monk_event.gd&#96; | C | L7,9,10 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage4/stage4_map_state.gd&#96; | C | L4,6 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage4/stage4_moon_event.gd&#96; | C | L15 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage4/stage4_pillar_background.gd&#96; | C | L165 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;get_brazier_position&#96; |
| &#96;scripts/stages/stage4/stage4_pillar_scene_drawer.gd&#96; | C | L15 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96; |
| &#96;scripts/stages/stage4/stage4_playfield_renderer.gd&#96; | C | L15,37,38,412,483,787 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;_draw_explosion_sheet&#96;, &#96;_draw_ambient_props&#96;, &#96;_draw_fallback_brazier&#96; |
| &#96;scripts/stages/stage4/stage4_ponk_awaken_aura_fx_host.gd&#96; | C | L290 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;_apply_state&#96; |
| &#96;scripts/stages/stage4/stage4_ponk_fx_context_builder.gd&#96; | C | L9 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage4/stage4_ponk_gauge_hud_renderer.gd&#96; | C | L18 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96; |
| &#96;scripts/stages/stage4/stage4_ponk_magnetic_field_state.gd&#96; | C | L14 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage4/stage4_ponk_magnetic_fx_host.gd&#96; | C | L652,656 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;_get_boss_center&#96;, &#96;_get_projectile_pos&#96; |
| &#96;scripts/stages/stage4/stage4_ponk_meditation_fx_host.gd&#96; | C | L770,774 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;_get_boss_center&#96;, &#96;_get_ball_pos&#96; |
| &#96;scripts/stages/stage4/stage4_ponk_meditation_state.gd&#96; | C | L17 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage4/stage4_ponk_skill_state.gd&#96; | C | L16 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage4/stage4_temple_destruction_event.gd&#96; | C | L18 — Stage 4 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage5/stage5_hongryun_fire_machine_event.gd&#96; | C | L8 — Stage 5 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage5/stage5_hongryun_inferno_charge_fx_host.gd&#96; | C | L349 — Stage 5 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;_apply_state&#96; |
| &#96;scripts/stages/stage5/stage5_hongryun_inferno_trail_fx_host.gd&#96; | C | L121 — Stage 5 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;_apply_state&#96; |
| &#96;scripts/stages/stage5/stage5_hongryun_pillar_background.gd&#96; | C | L141 — Stage 5 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96; |
| &#96;scripts/stages/stage5/stage5_hongryun_pillar_scene_drawer.gd&#96; | C | L136,202 — Stage 5 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96;, &#96;draw_pillar_background_overlay&#96; |
| &#96;scripts/stages/stage5/stage5_hongryun_playfield_renderer.gd&#96; | C | L126,264,300,540,800,801,881,939 — Stage 5 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96;, &#96;_draw_fire_machine_portal_and_core&#96;, &#96;_draw_fire_machine_dragons&#96;, &#96;_draw_inferno_charge_aura&#96;, &#96;_sync_inferno_charge_fx_host&#96; 등 |
| &#96;scripts/stages/stage5/stage5_hongryun_state.gd&#96; | C | L50 — Stage 5 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage5/stage5_pillar_scene_drawer.gd&#96; | C | L28,71 — Stage 5 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96;, &#96;draw_pillar_background_overlay&#96; |
| &#96;scripts/stages/stage6/stage6_tetriser_beam_fx_host.gd&#96; | C | L70,71,201,202,204,280 — Stage 6 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;prewarm_pipeline_for_boot&#96;, &#96;_apply_layout&#96; |
| &#96;scripts/stages/stage6/stage6_tetriser_crystal_fx_host.gd&#96; | C | L165,174,179,219,292 — Stage 6 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;prewarm_pipeline_for_boot&#96;, &#96;_apply_layout&#96;, &#96;_apply_formation&#96; |
| &#96;scripts/stages/stage6/stage6_tetriser_crystal_shield_state.gd&#96; | C | L19 — Stage 6 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage6/stage6_tetriser_cube_state.gd&#96; | C | L6 — Stage 6 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage6/stage6_tetriser_guard_state.gd&#96; | C | L23 — Stage 6 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage6/stage6_tetriser_pillar_background.gd&#96; | C | L11 — Stage 6 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage6/stage6_tetriser_pillar_scene_drawer.gd&#96; | C | L74,135 — Stage 6 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96;, &#96;draw_pillar_background_overlay&#96; |
| &#96;scripts/stages/stage6/stage6_tetriser_playfield_renderer.gd&#96; | C | L52 — Stage 6 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage6/stage6_tetriser_state.gd&#96; | C | L448 — Stage 6 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;debug_start_crystal_shield&#96; |
| &#96;scripts/stages/stage6/stage6_tetriser_tetromino_state.gd&#96; | C | L36 — Stage 6 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage6/stage6_tetriser_wall_state.gd&#96; | C | L15 — Stage 6 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage7/stage7_akamu_afterimage_fx_host.gd&#96; | C | L50 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage7/stage7_akamu_clone_state.gd&#96; | C | L8 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage7/stage7_akamu_cloud_state.gd&#96; | C | L5 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage7/stage7_akamu_cloud_veil_fx_host.gd&#96; | C | L40 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage7/stage7_akamu_escape_state.gd&#96; | C | L4 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage7/stage7_akamu_pillar_background.gd&#96; | C | L7,11 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage7/stage7_akamu_pillar_scene_drawer.gd&#96; | C | L71,134 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96;, &#96;draw_pillar_background_overlay&#96; |
| &#96;scripts/stages/stage7/stage7_akamu_playfield_renderer.gd&#96; | C | L18,948,1034,1063 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;_resolve_cloud_draw_profile&#96;, &#96;_draw_aura&#96;, &#96;_draw_wind_aura&#96; |
| &#96;scripts/stages/stage7/stage7_akamu_prebattle_overlay_host.gd&#96; | C | L3 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage7/stage7_akamu_prebattle_presentation.gd&#96; | C | L8 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage7/stage7_akamu_shuriken_state.gd&#96; | C | L7 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage7/stage7_akamu_starpoint_state.gd&#96; | C | L15 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage7/stage7_akamu_state.gd&#96; | C | L39 — Stage 7 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage8/stage8_minotaur_pillar_background.gd&#96; | C | L14,19 — Stage 8 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage8/stage8_minotaur_pillar_scene_drawer.gd&#96; | C | L71,134 — Stage 8 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. 소비: &#96;draw&#96;, &#96;draw_pillar_background_overlay&#96; |
| &#96;scripts/stages/stage8/stage8_minotaur_playfield_renderer.gd&#96; | C | L19 — Stage 8 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |
| &#96;scripts/stages/stage8/stage8_minotaur_state.gd&#96; | C | L21 — Stage 8 전용 draw/update 경로. current_stage 분기로 선택되며 PW-1은 760 유지. |

## 검증 완료 집계

**기능 GREEN / 의도한 반증 RED / 기준선·환경 RED / 미입증 게이트를 분리한다.**

모든 Godot 실행은 저장소 wrapper를 통해 AllowDuringPlay와 BelowNormal을 적용했다. 원래 사용자의 에디터/게임은 종료하지 않았다. 로그는 격리 트리의 `godot/.godot/pw1/`에 보존하고 캐시·캡처는 커밋하지 않는다.

| 검증 | 결과와 wrapper terminal | 로그 |
| --- | --- | --- |
| PW-1 씰 1–8 + 공용 경계 추가 씰 | exit 0, `Smoke summary: PASS=9 FAIL=0 TOTAL=9`; 씰 7 headless는 픽셀 NOT_RUN 표기 | seals_final.log |
| Vulkan 달지, 3개 실제 해상도 | 각 exit 0 / `PW-1 Vulkan PASS stage=1`; 새 우벽 영역 밝은 픽셀 존재 | vulkan_gpu_final.log |
| GPU readback | 3개 해상도 모두 `size=(1000, 750) bytes=3000000 produced=1` | vulkan_gpu_final.log |
| 실제 Stage 2 창 | 3개 해상도 각 exit 0 / `PW-1 Vulkan PASS stage=2` | vulkan_dalji_all_final.log |
| 산적 실제 진입/맵 | 2020×1246 exit 0, production catalog/identity와 SanjeokMapArt 화면 확인 | vulkan_sanjeok.log |
| 추가 공용 영물/천운삼괘/연습 모드 | exit 0, PASS=6 FAIL=0 | audit_late_bounds.log |
| 별칭 경계/오디오/영혼분신/해골궁수/용의 숨결 | exit 0, PASS=5 FAIL=0 | audit_alias_bounds.log |
| 저장 실패 모달 폭 왕복 | exit 0, PASS=1 FAIL=0 | save_overlay_width.log |
| 체크포인트 폭 파생 씰 | checkpoint 씰 GREEN; 같은 실행의 route serve는 캐시 오류로 RED 후 아래 재실행 GREEN | route_checkpoint_width.log |
| route serve + wind target 최종 | exit 0, PASS=2 FAIL=0 | route_serve_final.log |
| headless load 최종 | exit 0, `Godot headless load check passed.` | headless_final_after_modal.log |
| 접촉 .gd 경고 | exit 0, 170 scripts, `Godot warning scan passed with no GDScript warnings.`; 뒤에 수정한 fixture 1개도 별도 exit 0 | warnings_final.log, route_fixture_warning.log |
| harness | exit 0, `agent harness verification: ok`; skill mirror 64 files OK | harness_final.log |
| diff check | `git diff --check` exit 0 | 스테이징 전/후 확인 |
| CI/pre-push lockstep | exit 0, `Focused smoke inventory: ok`; tests=546 missing=5 allowed=5 new=0 stale=0 | inventory_final.log |

### 기존 CI 목록 전체

537개 기존 목록에 PW-1 9개를 더한 **546개 모두 wrapper에 전달해 실행을 시도**했다. 기준선의 5개 미존재 스모크도 삭제하지 않고 실패로 집계했다(기존 inventory allowlist에 등록된 5개; 새 면제 추가 없음). 최초 wrapper는 `PASS=430 FAIL=116 TOTAL=546`, exit 1(`full_focused_initial.log`). 실제 누락 캐시를 보강한 뒤 실패를 재실행하고 마지막 수정의 영향을 받는 씰을 다시 돌린 합산 결과는 **GREEN 462 / RED 84**다. 한 번의 전체 GREEN 실행이라는 뜻이 아니다. nightly의 모든 `*_smoke.gd` 목록은 실행하지 않았다.

- 재실행 1: `focused_retry1.log`, PASS=27 FAIL=47 TOTAL=74, exit 1.
- 부모 1: `parent_failures_pass2.log`, PASS=27 FAIL=47 TOTAL=74, exit 1.
- 재실행 2: `focused_retry2_all.log`, PASS=3 FAIL=26 TOTAL=29, exit 1 (추가 audio/Pandora 포함).
- 부모 2: `parent_failures_pass3_all.log`, PASS=3 FAIL=26 TOTAL=29, exit 1.
- 재실행 3: `focused_retry3_all.log`, PASS=0 FAIL=15 TOTAL=15, exit 1.
- 부모 3: `parent_failures_pass4_all.log`, PASS=0 FAIL=15 TOTAL=15, exit 1.
- 이후 개별 GREEN은 위 최종 로그로 대체했다. 최종 JSON 명세: `final_validation_matrix.json`.

부모 검증은 4f의 project/scripts/scenes/tests/tools/shaders/addons/lingpet/voice를 git archive로 만든 task-local 소스 스냅샷에서 수행했다. 원본 아트는 후보와 4f 사이 변경이 없음을 확인하고 assets·imported cache를 연결했다. 추가 Git worktree나 39GB 재시딩은 없다. 부모 Vulkan harness 2파일 및 테스트 전용 Policy preload만 추가했으며 부모 production 파일은 4f 그대로다.

최종 RED 84개는 모두 부모 RED가 있다. 83개는 오류 메시지 목록도 동일하다. `lingpet_egg_runtime_smoke`는 부모와 공유하는 7개 단언 실패에 더해, 후보의 무작위 선택 영물(orosha) 캐시 누락 3줄이 추가된다. 이것을 PW-1 회귀나 전체 GREEN으로 숨기지 않는다. 추가 실행한 CI 외 `pandora_legacy_port_smoke`도 후보/부모 모두 동일한 금기개함 import 누락으로 exit 1이다.

### 기존 씰 개정

| 파일 | 근거와 변경 | 결과 |
| --- | --- | --- |
| tests/support/tower_route_resume_serve_fixture.gd | 기존 x=380 충돌 probe가 체크포인트에서 보존된 1000 폭의 실제 패들(x 중심 500)을 빗나갔다. 실제 production context.player_pos/player_paddle_size에서 중심을 구한다. ROUTE_AIM 폭 760이나 충돌 규칙은 변경하지 않는다. | 기존 후보 RED, 부모 GREEN → 개정 후 checkpoint GREEN; route serve도 GREEN |
| tests/tower_combat_save_overlay_layout_smoke.gd | 기존 760 레그 유지, 실제 오너 폭 1000→760에서 clip/전역 rect/버튼 중심 이동과 원복을 추가한다. | GREEN |
| tests/stage1_playfield_width_stage_entry_smoke.gd | 새 PW-1 씰의 산적 leg를 실제 catalog.resolve + match driver로 강화했다. | GREEN |

### 의도한 RED 반증

| 역변경 | RED 증거 | 복원 증거 |
| --- | --- | --- |
| 정책 Stage 1 폭 760 | `reverse_width760.log`: exit 1, PASS=0 FAIL=3 TOTAL=3 (공벽/레이아웃/아트) | `restored_width1000.log`: exit 0, PASS=3 FAIL=0 |
| effects owner builder 폭 760 | `context_reverse_effects.log`: exit 1, context parity RED | `context_restored.log`: exit 0, context parity GREEN |
| ROUTE_AIM 강등 제거 | `policy_reverse_route.log`: exit 1, policy RED | `policy_restored.log`: exit 0, policy GREEN |
| A2 나무 틀 스킵 제거 | §5 정정으로 해당 없음. 아라울 의존 항목의 미래 헝크만 제공 | 아라울 레인 착지 검증 필요 |

이 역변경은 후보의 해당 줄만 임시 토글 후 복원했다. reset/stash/타 세션 파일 교체를 사용하지 않았다.

### Stage 2 픽셀 무차이 게이트: 미입증

서로 다른 프로세스의 전체 창 캡처를 마스킹 없이 RGB로 비교했다. 아래 차이를 0이라고 보고하지 않는다. 부모 반복 촬영 자체도 시간·애니메이션 차이를 내므로 이 수치만으로 PW-1 회귀라고 단정할 수도 없다.

| 해상도 | 후보-부모 변경 픽셀 / RGB 평균 절대차 | 부모-부모 반복 변경 픽셀 / RGB 평균 절대차 |
| --- | ---: | ---: |
| 2020×1246 | 48,447 / 0.175117 | 33,983 / 0.156166 |
| 1920×1080 | 27,346 / 0.100217 | 31,399 / 0.160608 |
| 2560×1600 | 68,658 / 0.151998 | 77,508 / 0.178566 |

원본: `stage2_full_capture_diff.json`, `stage2_parent_repeat_diff.json`. Stage 2 renderer/online/아트 파일 diff는 없고, 폭 760 레이아웃/바닥 호출의 회귀 씰은 통과했다. **전체 화면 픽셀 diff 0은 착지 승인 근거로 사용할 수 없는 열린 게이트**다.

### 캡처 및 한계

- `captures/gpu_final_dalji_stage1_{2020x1246,1920x1080,2560x1600}_{serve,rally,wall_flash,victory_loot,route_before,route_after}.png`.
- `captures/candidate_sanjeok_stage1_2020x1246_serve.png`.
- `captures/candidate_dalji_stage2_{해상도}_serve.png`, 부모/반복본은 `baseline/godot/.godot/pw1/captures/`.
- 실제 main.tscn과 production prewarm/draw/전리품/보상 픽 경로를 사용한다. 재현 가능한 정지 상태 캡처를 위해 준비 후 main의 process/physics를 멈춘다. ROUTE_AIM 스냅은 actual Tower owner phase를 전후 설정해 검증하며, 사용자 조작에 의한 전체 경로 완료를 입증하는 캡처는 아니다.
- 오른쪽 벽 FX와 GPU readback은 실제 Vulkan 결과다. 화면 검토에서 좌 군집, 단청 타일, 새 우벽 FX, 산적 맵, 전리품 모달과 route 스냅을 확인했다.
- 정상 게임 teardown의 기존 detached host 정리 순서가 테스트 종료 시 엔진 에러를 내는 것을 피하기 위해 wrapper fixture는 main을 tree에서 빼기 전에 소유 자원을 정리한다. 성공한 Vulkan 종료에는 ObjectDB leak warning이 남는다. 이 후보가 게임 종료 문제를 고쳤다는 주장은 하지 않는다.
- 4:3 우 오브 49.12px 초과, ROUTE_AIM 1000→760 스냅, 착지 후 아라울 아트/실플레이 체감 판정은 남는다.

### 저장소/캐시 보존

해시가 같은 **tracked source와 .import 설정**에 대응하는 누락 import cache만 task-local로 보강했다. 151개 파일, 총 811,665,323 bytes. 각 `cache_hydration_*json`에 대상·SHA-256·바이트를 보존했다. 금기개함 4개는 본 트리의 source/import가 달라 캐시 반입을 거부했고 부모 환경 RED로 분리했다. headless --import를 실행하지 않았고 사용자 에디터 캐시를 수정하지 않았다.

## 부모에서 재현된 최종 RED 목록

경로는 `godot/tests/` 기준. 각 후보/부모 로그는 위 `godot/.godot/pw1/` 아래에 있다. 모든 행의 wrapper 결과는 exit 1이며, 아래 한 줄은 오류 식별용 요약이다.

| 씰 | 후보 로그 / 부모 로그 | 오류 식별 |
| --- | --- | --- |
| active_item_effect_controller_reset_smoke.gd | focused_retry1.log / parent_failures_pass2.log | production runtime must not reference retired active-item token hologram_disk: res://scripts/characters/smasher_ |
| active_item_hq_icon_collection_smoke.gd | focused_retry1.log / parent_failures_pass2.log | mythic metadata should use the HQ mastery elixir icon |
| audio_import_uid_pair_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | loader must resolve the sidecar UID: res://assets/sounds/tower_route_node_hit.wav expected=uid://daqklw4qyo4p0 a |
| battle_boot_resource_prewarm_smoke.gd | focused_retry1.log / parent_failures_pass2.log | runtime perk overlay prewarm must expose the approved current-owned stamp stage |
| battle_fx_map_boundary_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | hermes: map must retire field FX |
| battle_fx_scope_contract_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | Attempt to open script 'res://tests/battle_fx_scope_contract_smoke.gd' resulted in error 'File not found'. |
| battle_playfield_effects_drawer_character_gate_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | inactive-stage transient sweep must visit exactly stages 2..7 (got [1, 2, 3, 4, 5, 6, 7]) |
| battle_shader_pso_coverage_seal_smoke.gd | focused_retry1.log / parent_failures_pass2.log | every res://shaders/**/*.gdshader file must declare its real prewarm owner (unowned=["res://shaders/main_menu_ti |
| boss_skill_card_trigger_marker_contract_smoke.gd | focused_retry1.log / parent_failures_pass2.log | res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd must draw the shared trigger marker exactly |
| character_info_lingpet_duration_bar_smoke.gd | focused_retry1.log / parent_failures_pass2.log | ru should localize guardian vitality passive copy |
| character_info_stat_source_attribution_smoke.gd | focused_retry1.log / parent_failures_pass2.log | Master conversion should expose source '異뺤꽦怨? |
| character_selection_viper_start_smoke.gd | focused_retry1.log / parent_failures_pass2.log | wrapper 실패(세부 terminal/누락 테스트는 로그 참조) |
| fb25_c_forbidden_casket_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | Unable to open file: res://.godot/imported/forbidden_casket_body_imagegen_v1.png-ebbf49ebcbec6913df7c0860260e53b |
| fb25_e2_casket_open_fx_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | Unable to open file: res://.godot/imported/forbidden_casket_body_imagegen_v1.png-ebbf49ebcbec6913df7c0860260e53b |
| feedback12_r6_laurel_leaf_projection_smoke.gd | focused_retry1.log / parent_failures_pass2.log | Korean detail must describe three real leaves |
| feedback13_v2_alice_mirror_modular_fx_smoke.gd | focused_retry1.log / parent_failures_pass2.log | approved Alice atlas must have a VRAM-compressed alpha-safe imported texture |
| feedback13_v4_upgrade_success_flame_smoke.gd | focused_retry1.log / parent_failures_pass2.log | approved flame atlas must have a materialized alpha-safe VRAM import chain |
| feedback15_n5_guardian_duration_icon_fill_smoke.gd | focused_retry1.log / parent_failures_pass2.log | 15 percent toggle state must publish the actual full duration-pool ratio |
| feedback16_t2_perk_hud_layout_smoke.gd | focused_retry1.log / parent_failures_pass2.log | feedback16_t2_perk_hud_layout_smoke FAIL: production icon draw 0 must consume the matching 2x slot rect |
| feedback17_w_campfire_rework_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | campfire runtime texture must consume its imported VRAM resource: background class=ImageTexture path=res://asset |
| feedback20_dc_serin_chosik_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | res://tests/viper_marshal_kick_port_smoke.gd should not retain retired DC-2 display term ?깅꼍鍮꾨！媛? |
| feedback20_df_guardian_vitality_spring_options_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | ru must localize guardian vitality passive copy |
| feedback23_a_character_text_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | expected 7 locales x 5 characters x 4 layouts, got 168 |
| frame_cost_p1_context_smoke.gd | focused_retry1.log / parent_failures_pass2.log | wrapper 실패(세부 terminal/누락 테스트는 로그 참조) |
| lingpet_baekrin_static_activation_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | wrapper 실패(세부 terminal/누락 테스트는 로그 참조) |
| lingpet_debug_picker_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | Unable to open file: res://.godot/imported/lunabi_companion_click_reaction_anim.png-056652c023fb0a2060849d793dca |
| lingpet_egg_runtime_smoke.gd | egg_candidate_final.log / egg_parent_final.log | 부모와 동일한 7개 단언 + 후보 orosha import 누락(환경) |
| lingpet_mokrin_transform_registration_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | Parse Error: Static function "is_mokrin_transform_engaged()" not found in base "res://scripts/characters/ |
| lingpet_mokrin_transform_render_guard_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | wrapper 실패(세부 terminal/누락 테스트는 로그 참조) |
| lingpet_mount_saddle_gate_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | wrapper 실패(세부 terminal/누락 테스트는 로그 참조) |
| lingpet_topdown_mount_render_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | wrapper 실패(세부 terminal/누락 테스트는 로그 참조) |
| mika_hanmiryang_fullmotion_runtime_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | Attempt to open script 'res://tests/mika_hanmiryang_fullmotion_runtime_smoke.gd' resulted in error 'File not fou |
| mika_hanmiryang_max_idle_runtime_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | Attempt to open script 'res://tests/mika_hanmiryang_max_idle_runtime_smoke.gd' resulted in error 'File not found |
| mythic_perk_offer_chance_smoke.gd | focused_retry1.log / parent_failures_pass2.log | retired jackpot chance must not bypass the ordinary Chosik reservation path (expected 1, got 0) |
| mythic_reveal_backdrop_smoke.gd | focused_retry1.log / parent_failures_pass2.log | every load_texture call must live inside prewarm_assets (total 5, prewarm 3) |
| perk_fusion_confirm_readability_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | two clean scrolls must paint exactly name and polarity text |
| perk_fusion_display_consumer_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | real status panel draw must consume the 4-arg snapshot fold builder |
| perk_fusion_tooltip_worst_case_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | fusion row budget should exceed the legacy eight-line cap |
| perk_fusion_triumph_kindle_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | disk autosave must restore through the production snapshot owner |
| perk_offer_owned_upgrade_priority_smoke.gd | focused_retry1.log / parent_failures_pass2.log | Out of bounds get index '0' (on base: 'Array') |
| perk_polish_amplify_smoke.gd | focused_retry1.log / parent_failures_pass2.log | amplifiable set must not outgrow the ids whose Polish delta fits the offer-card contract |
| perk_slot_limit_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | Korean detail must state the RAW-only (directly invested levels) rule |
| perk_status_owned_tooltip_smoke.gd | focused_retry1.log / parent_failures_pass2.log | perk_status_owned_tooltip_smoke FAIL: _draw_perk_status_tooltip must route the right panel through the shared en |
| player_socket_glow_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | walk right f0 foot_l should map cell-local px into the dest rect (expected (135.5, 264.5), got (124.0, 264.5)) |
| player_socket_part_overlay_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | accessory dest rect should center on head_top + offset (got [P: (75.3, 1.0), S: (20.0, 20.0)]) |
| plaza_hwangyeok_building_r1_production_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | Texture2D cache completion alone must not report production plaza spawn readiness |
| project_resource_loader_import_preference_smoke.gd | focused_retry1.log / parent_failures_pass2.log | PNG asset is missing its committed .import sidecar: res://assets/art_candidates/feedback19_cd/rare_ascension/cor |
| runtime_perk_display_surface_smoke.gd | focused_retry1.log / parent_failures_pass2.log | training dynamic prewarm must retain its separate 4?? |
| runtime_perk_progression_equivalence_smoke.gd | focused_retry1.log / parent_failures_pass2.log | runtime_perk_progression_equivalence_smoke FAIL: catalog must preserve exactly 40 max_level=1 unlock-only entrie |
| serin_chest_click_runtime_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | Attempt to open script 'res://tests/serin_chest_click_runtime_smoke.gd' resulted in error 'File not found'. |
| serin_max_idle_runtime_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | Attempt to open script 'res://tests/serin_max_idle_runtime_smoke.gd' resulted in error 'File not found'. |
| smasher_void_phantom_smoke.gd | focused_retry3_all.log / parent_failures_pass4_all.log | Parse Error: Cannot find member "VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE" in base "res://scripts/ai/boss_ai |
| smasher_walk_motion_drive_smoke.gd | focused_retry1.log / parent_failures_pass2.log | idle sheet must stay in the rear_cloud family |
| stage1_boss_card_reencounter_prewarm_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | opening gaksi prewarm must not eagerly create dalji renderer |
| stage7_akamu_golden_clone_starpoint_smoke.gd | focused_retry1.log / parent_failures_pass2.log | round cleanup should clear a drop-only runtime owner |
| stage7_akamu_prebattle_live_frame_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | Invalid call. Nonexistent function 'request_threaded_script' in base 'RefCounted (RegistryProbe)'. |
| stutter_b_boot_warmup_smoke.gd | focused_retry1.log / parent_failures_pass2.log | player-control prewarm keys must exactly match builder get_instance keys for smasher; expected=["active_item_run |
| stutter_f_boot_split_smoke.gd | focused_retry1.log / parent_failures_pass2.log | Real Tower assets must complete in multiple bounded loading calls |
| tower_ascent_floor_one_expansion_contract_smoke.gd | focused_retry1.log / parent_failures_pass2.log | seed 371275 fit-all dotted paths plus clouds must keep positive margin under 1536 (1536) |
| tower_ascent_flow_owner_refactor_smoke.gd | focused_retry1.log / parent_failures_pass2.log | the sealed shared flow dependency list must remain exact across eager fields, entry prewarm and the event factor |
| tower_ascent_map_overlay_render_smoke.gd | focused_retry1.log / parent_failures_pass2.log | missing translations must fall back to Korean map copy |
| tower_ascent_rest_node_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | a click outside the shared RPG dialogue input rect must not reveal or advance the monologue |
| tower_ascent_route_wrap_escape_smoke.gd | focused_retry1.log / parent_failures_pass2.log | reachable sweep must traverse the production bottom-wrap path |
| tower_ascent_run_save_fanout_smoke.gd | focused_retry1.log / parent_failures_pass2.log | production arrival rest |
| tower_ascent_run_stats_smoke.gd | focused_retry1.log / parent_failures_pass2.log | Parse Error: Function "begin_run_settlement()" is a coroutine, so it must be called with "await". |
| tower_ascent_settlement_renderer_smoke.gd | focused_retry1.log / parent_failures_pass2.log | wrapper 실패(세부 terminal/누락 테스트는 로그 참조) |
| tower_ascent_vertical_slice_smoke.gd | focused_retry1.log / parent_failures_pass2.log | restore must not replay first title or route aiming: title |
| tower_boss_routing_smoke.gd | focused_retry1.log / parent_failures_pass2.log | second prepare must preserve all run economy fields: { "ember_current": 7, "ember_max": 7, "ember_floor_grant_hi |
| tower_event_combat_lifecycle_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | SE-C snapshot retains optional run_stats and guest receipt |
| tower_event_encounter_registry_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | restored snapshot retains SE1 fields, run_stats and empty guest receipt |
| tower_floor_entry_title_production_smoke.gd | focused_retry1.log / parent_failures_pass2.log | node-modal ESC must return through production input |
| tower_guardian_spring_stage2_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | EB rev1 move-speed training must expose its production 3 percent amount |
| tower_node_modal_feedback_smoke.gd | focused_retry1.log / parent_failures_pass2.log | new Korean node-modal copy must not contain an em dash |
| tower_noncombat_node_background_contract_smoke.gd | focused_retry1.log / parent_failures_pass2.log | a MAP_TRANSITION snapshot restore must rebuild the selected-node cache |
| tower_noncombat_node_background_retention_smoke.gd | focused_retry1.log / parent_failures_pass2.log | rest return phase probe must complete its work |
| tower_reward_pick_smoke.gd | focused_retry1.log / parent_failures_pass2.log | Treasure Map Lv.1 reward state must debit exactly 2 |
| tower_reward_pick_upgrade_rework_smoke.gd | focused_retry1.log / parent_failures_pass2.log | comparison cards must pair effective-rank labels with matching values and reserve deltas for the future card |
| tower_scripted_event_dialogue_line_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | line metadata must not grow the 31 top-level reentry fields or two scripted fields |
| tower_scripted_event_shadow_portrait_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | reentry key count must remain SE-C 31 |
| tower_start_card_smoke.gd | focused_retry1.log / parent_failures_pass2.log | Invalid call. Nonexistent function 'request_threaded_script' in base 'RefCounted (ShellRegistry)'. |
| tower_training_timing_judgment_smoke.gd | focused_retry1.log / parent_failures_pass2.log | critical hitstop cannot return early and freeze shared modal timers |
| training_card_accumulated_copy_smoke.gd | focused_retry1.log / parent_failures_pass2.log | ko hover copy must localize and sign the accumulated value: 珥?2?? ?꾩쟻 -12% 媛먯냼 |
| training_card_stat_preview_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | physique_paddle_size card must carry the tuned amount |
| treasure_map_perk_port_smoke.gd | focused_retry2_all.log / parent_failures_pass3_all.log | Korean detail must explain the current reward-pick effect |

## 접촉 파일 및 논리 커밋

정책/컨텍스트/아트/HUD/공용 경계·하이라이트/CI·씰·보고를 나눴다. 앞의 두 구현 커밋 뒤에 doc-only §5 정정 merge를 반영했으며, code baseline은 4f와의 diff로 검증했다.

| 단위 | 커밋 |
| --- | --- |
| 정책·state·씰 1 | bbd377c3ac442ecdf6ba5d9cd48fd0e6d2981696 |
| 컨텍스트·물리·씰 2–4 | f4169ec29194672df706c6690c096071d7214db5 |
| §5 doc-only merge | e50e4c72754b6813a55925583ae369e740a56f6e |
| 바닥·단청·씰 6 | e9b75d8d0b8e0b7219c494c17953e0ac0efa3444 |
| HUD·씰 5 | 427d569c06d041cb594a37b09e9d19336268db6e |
| 감사 치환·씰 7–8·추가 경계 | 13c1924ce3f6c4ae313e7368e0a91f53d9951b5b |
| CI·기존 씰·보고 | 최종 전달 SHA |

최종 177개 접촉 파일(이 보고서 포함), .gd 171개. assets/scenes/main.gd/project.godot/다른 스테이지 renderer/온라인에는 변경이 없다. 전체 명세:

<details>
<summary>접촉 경로 177개</summary>

```text
.github/workflows/godot-ci.yml
docs/godot_module_ownership_ledger.md
docs/godot_port_architecture.md
docs/stage1_playfield_width_pw1_report_2026_09_15.md
godot/scripts/audio/game_audio.gd
godot/scripts/audio/game_audio_bus_controller.gd
godot/scripts/ball/ball_update_context.gd
godot/scripts/characters/cheongringwi_vision_chosik_state.gd
godot/scripts/characters/commando_firearm_runtime.gd
godot/scripts/characters/commando_reload_delivery_state.gd
godot/scripts/characters/dalji_vision_chosik_state.gd
godot/scripts/characters/monkey_blessing_delivery_state.gd
godot/scripts/characters/perk_fusion_returning_light_step_state.gd
godot/scripts/characters/runtime_perk_active_unlock_flight.gd
godot/scripts/characters/runtime_perk_owner_effect_sync.gd
godot/scripts/characters/smasher_cleanse_renderer.gd
godot/scripts/characters/smasher_cleanse_state.gd
godot/scripts/characters/smasher_ghost_shot_state.gd
godot/scripts/characters/smasher_nimbus_launch_fx_host.gd
godot/scripts/characters/smasher_nimbus_ride_state.gd
godot/scripts/characters/smasher_overdrive_meteor_presentation.gd
godot/scripts/characters/smasher_plasma_fx_host.gd
godot/scripts/characters/smasher_void_phantom_fx_host.gd
godot/scripts/characters/smasher_void_phantom_renderer.gd
godot/scripts/characters/smasher_void_phantom_state.gd
godot/scripts/characters/smasher_warp_gate_presentation.gd
godot/scripts/characters/smasher_warp_gate_state.gd
godot/scripts/characters/smasher_wheel_state.gd
godot/scripts/characters/viper_ricochet_slash_fx_host.gd
godot/scripts/characters/viper_skill_chaos_spear_effect_renderer.gd
godot/scripts/characters/viper_skill_draw_runtime.gd
godot/scripts/characters/viper_skill_kick_effect_renderer.gd
godot/scripts/characters/viper_skill_particle_drawer.gd
godot/scripts/characters/viper_skill_ricochet_slash_runtime.gd
godot/scripts/characters/viper_skill_runtime.gd
godot/scripts/characters/viper_skill_wall_leap_runtime.gd
godot/scripts/core/battle_draw_pillar_context.gd
godot/scripts/core/battle_draw_playfield_scene_context.gd
godot/scripts/core/battle_lingpet_interaction_input_router.gd
godot/scripts/core/battle_mobile_touch_controller.gd
godot/scripts/core/battle_playfield_effects_drawer.gd
godot/scripts/core/battle_playfield_width_policy.gd
godot/scripts/core/battle_reward_modal_input_router.gd
godot/scripts/core/battle_scene_actor_update_result_applier.gd
godot/scripts/core/battle_scene_api.gd
godot/scripts/core/battle_scene_config.gd
godot/scripts/core/battle_scene_drawer.gd
godot/scripts/core/battle_scene_frame_controller.gd
godot/scripts/core/battle_scene_match_event_driver.gd
godot/scripts/core/battle_scene_overlay_frame_controller.gd
godot/scripts/core/battle_scene_pillar_draw_pass.gd
godot/scripts/core/battle_scene_player_control_config_builder.gd
godot/scripts/core/battle_scene_selection_startup_lifecycle.gd
godot/scripts/core/battle_scene_state.gd
godot/scripts/core/battle_terminal_screen_input_router.gd
godot/scripts/core/battle_update_actor_context.gd
godot/scripts/core/battle_update_boss_ai_context_builder.gd
godot/scripts/core/battle_update_context.gd
godot/scripts/core/battle_update_effects_owner_context_builder.gd
godot/scripts/core/battle_update_player_control_deps_builder.gd
godot/scripts/core/defeat_continue_revival_beat_state.gd
godot/scripts/core/stage_ball_spawn_intro.gd
godot/scripts/core/stage_ball_spawn_intro_fx_host.gd
godot/scripts/core/stage_landing_intro.gd
godot/scripts/core/victory_highlight_frame_capture_state.gd
godot/scripts/core/victory_highlight_frame_renderer.gd
godot/scripts/core/victory_highlight_playback_state.gd
godot/scripts/core/victory_highlight_renderer.gd
godot/scripts/core/victory_loot_phase_state.gd
godot/scripts/effects/boss_soul_ascension_fx_host.gd
godot/scripts/hud/active_item_hud_interaction_controller.gd
godot/scripts/hud/active_item_use_tutorial_hint.gd
godot/scripts/hud/angel_blessing_roll_overlay_host.gd
godot/scripts/hud/horizontal_timer_gauge_stack.gd
godot/scripts/hud/pillar_hud_live_cache_prewarm.gd
godot/scripts/hud/skill_orb_tooltip_hover_state.gd
godot/scripts/hud/skill_orb_tooltip_overlay.gd
godot/scripts/hud/skill_orb_tooltip_tutorial_hint_geometry.gd
godot/scripts/hud/stage1_pillar_ui_layout.gd
godot/scripts/hud/sustained_timer_gauge_drawer.gd
godot/scripts/hud/viper_practice_mode.gd
godot/scripts/items/active_item_brick_wall_geometry.gd
godot/scripts/items/active_item_campfire_runtime.gd
godot/scripts/items/active_item_effect_context_builder.gd
godot/scripts/items/active_item_effect_controller.gd
godot/scripts/items/active_item_effect_query.gd
godot/scripts/items/active_item_effect_renderer.gd
godot/scripts/items/active_item_field_item_motion.gd
godot/scripts/items/active_item_field_renderer.gd
godot/scripts/items/active_item_field_spawn_controller.gd
godot/scripts/items/active_item_field_spawn_portals.gd
godot/scripts/items/active_item_heupinjin_renderer.gd
godot/scripts/items/active_item_holy_barrier_particles.gd
godot/scripts/items/active_item_paddle_sync.gd
godot/scripts/items/active_item_runtime_render_facade.gd
godot/scripts/items/active_item_runtime_use_facade.gd
godot/scripts/items/active_item_throw_activation.gd
godot/scripts/items/active_item_throw_banana.gd
godot/scripts/items/active_item_throw_boomerang.gd
godot/scripts/items/active_item_throw_controller.gd
godot/scripts/items/active_item_throw_dynamite.gd
godot/scripts/items/active_item_throw_flare_renderer.gd
godot/scripts/items/active_item_throw_grenade_flare.gd
godot/scripts/items/active_item_throw_molotov.gd
godot/scripts/items/active_item_throw_molotov_renderer.gd
godot/scripts/items/active_item_throw_renderer.gd
godot/scripts/items/active_item_throw_soap.gd
godot/scripts/items/active_item_throw_spider_mine.gd
godot/scripts/items/active_item_throw_tear_gas.gd
godot/scripts/items/active_item_trampoline_runtime.gd
godot/scripts/items/active_item_yosul_pocket_watch_renderer.gd
godot/scripts/items/horn_strawberry_bomb_state.gd
godot/scripts/items/horn_strawberry_field_state.gd
godot/scripts/items/horn_strawberry_transform_cinematic_renderer.gd
godot/scripts/items/mythic_item_adversity_armor_runtime.gd
godot/scripts/items/mythic_item_field_effect_renderer.gd
godot/scripts/items/mythic_item_hermes_field_renderer.gd
godot/scripts/items/mythic_item_odins_eye_runtime.gd
godot/scripts/items/mythic_item_pandora_legacy_runtime.gd
godot/scripts/items/mythic_item_runtime.gd
godot/scripts/items/mythic_item_shrapnel_armor_runtime.gd
godot/scripts/items/mythic_item_venom_mist_fx_host.gd
godot/scripts/items/mythic_item_yangui_hoechun_runtime.gd
godot/scripts/items/odins_eye_presentation_fx_host.gd
godot/scripts/items/pandora_casket_chrome_drawer.gd
godot/scripts/lingpet/lingpet_afterglow_leak_state.gd
godot/scripts/lingpet/lingpet_banana_slice_skill.gd
godot/scripts/lingpet/lingpet_bone_barrier_skill.gd
godot/scripts/lingpet/lingpet_bubble_trap_skill.gd
godot/scripts/lingpet/lingpet_companion_motion_state.gd
godot/scripts/lingpet/lingpet_doll_curse_skill.gd
godot/scripts/lingpet/lingpet_dragon_breath_skill.gd
godot/scripts/lingpet/lingpet_dragon_wing_skill.gd
godot/scripts/lingpet/lingpet_duration_field_gauge_renderer.gd
godot/scripts/lingpet/lingpet_egg_field_state.gd
godot/scripts/lingpet/lingpet_egg_runtime.gd
godot/scripts/lingpet/lingpet_gatling_burst_skill.gd
godot/scripts/lingpet/lingpet_ghost_summon_skill.gd
godot/scripts/lingpet/lingpet_gravity_accel_skill.gd
godot/scripts/lingpet/lingpet_headbutt_renderer.gd
godot/scripts/lingpet/lingpet_headbutt_skill.gd
godot/scripts/lingpet/lingpet_hydro_sphere_skill.gd
godot/scripts/lingpet/lingpet_milk_production_skill.gd
godot/scripts/lingpet/lingpet_milk_shot_skill.gd
godot/scripts/lingpet/lingpet_moon_orbit_skill.gd
godot/scripts/lingpet/lingpet_puppet_grab_skill.gd
godot/scripts/lingpet/lingpet_ring_dash_state.gd
godot/scripts/lingpet/lingpet_sand_prison_skill.gd
godot/scripts/lingpet/lingpet_skeleton_archer_skill.gd
godot/scripts/lingpet/lingpet_solar_bolt_skill.gd
godot/scripts/lingpet/lingpet_soul_clone_skill.gd
godot/scripts/lingpet/lingpet_star_coil_skill.gd
godot/scripts/lingpet/lingpet_thunder_orb_skill.gd
godot/scripts/lingpet/lingpet_wild_roar_skill.gd
godot/scripts/stages/common/weather_event_renderer.gd
godot/scripts/stages/common/weather_event_state.gd
godot/scripts/stages/stage1/stage1_floor_art_extension.gd
godot/scripts/stages/stage1/stage1_pillar_ambient_state.gd
godot/scripts/stages/stage1/stage1_pillar_scene_drawer.gd
godot/scripts/stages/stage1/stage1_player_actor_renderer.gd
godot/scripts/stages/stage1/stage1_playfield_renderer.gd
godot/scripts/status/player_status_indicator_strip_renderer.gd
godot/scripts/tower_ascent/tower_combat_save_overlay.gd
godot/tests/battle_playfield_width_policy_smoke.gd
godot/tests/stage1_floor_art_extension_smoke.gd
godot/tests/stage1_playfield_width_ball_wall_smoke.gd
godot/tests/stage1_playfield_width_context_parity_smoke.gd
godot/tests/stage1_playfield_width_fx_clip_smoke.gd
godot/tests/stage1_playfield_width_highlight_smoke.gd
godot/tests/stage1_playfield_width_layout_smoke.gd
godot/tests/stage1_playfield_width_shared_bounds_smoke.gd
godot/tests/stage1_playfield_width_stage_entry_smoke.gd
godot/tests/support/stage1_playfield_width_fixture.gd
godot/tests/support/tower_route_resume_serve_fixture.gd
godot/tests/tower_combat_save_overlay_layout_smoke.gd
godot/tools/run_pre_push_checks.ps1
godot/tools/run_stage1_playfield_width_vulkan_qa.ps1
```

</details>
