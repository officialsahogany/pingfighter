# 지시문 피드백24 배치 B — 버그 소수리 5건: ROUTE_AIM 불씨 HUD 즉시 반영 / 모닥불 수렴점 / 손바닥 SFX 1회 / 활성 중 수호령 생명력 그림자 / 승리 보상 제목 겹침 (Codex)

발행: 관제탑 2026-09-11. 원문: `피드백24.hwpx` 5·7·13·17·20. 참조 `D:/tmp/fb24_ref/image{3,5,10,11,12}.png`,
색인 `docs/feedback24_review_and_batch_index.md`.
기준 HEAD: 발행 커밋 이후 최신 HEAD. 격리 워크트리 신규 `codex/fb24-b-bugfix-20260911`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.

## B1 — 경로 선택(ROUTE_AIM)에서 불씨 획득이 상단 HUD 에 즉시 안 붙음 (원문 5)

관제탑 확정 원인:
- 픽업 적용은 즉시다: `tower_ascent_flow_map_progress.gd:800-819 _collect_route_pickup_contacts` → `_run_state.apply_ember_delta(1, "pickup")`
  (공이 픽업에 닿는 프레임, `:690-711 _update_route_serve`).
- 상단 불씨 줄은 `ember_top_mini_row_renderer.gd:49-69` 가 `payload.player_current` 를 그리고, 그 payload 는
  `ember_round_presentation.get_row_payload(ember_run_life_state)` → `ember_run_life_state.player_current`.
- `player_current` 는 `ember_run_life_state.sync()`(:47-57) 로만 run_state 를 다시 읽는다. `sync()` 호출자는
  (a) `battle_scene_scoreboard_update_driver.gd:15-17` — 그런데 `battle_scene_frame_controller.gd:166-172` 가 `scoreboard_state.is_active()`
  일 때만 이 드라이버를 부른다(득점 전광판 활성 구간), (b) `accept_score`(득점), (c) 배치 A `victory_margin` 결제.
  **ROUTE_AIM 에는 전광판이 비활성이라 sync 가 한 번도 안 돌고 투영이 낡는다.** 픽업 수가 아무리 늘어도 HUD 불꽃은 전투 종료 값에 멈춘다.

지시:
1. 픽업 직후 투영 동기: `_collect_route_pickup_contacts` 의 KIND_EMBER 분기에서 `registry ember_run_life_state.sync()` 를 호출
   (또는 `update_scoreboard_visuals` 경로에 ember.sync 를 두어 전광판 비활성 프레임에도 갱신). 프레임당 할당 0(GRT-003·032).
2. 점등 연출(소): `ember_round_presentation._ingest_round :288-309` 가 `kind == "round"` 만 받는다. `kind == "pickup"`(run_state
   `_record_ember_event` 가 reason 을 그대로 kind 로 씀) 을 **재점등** 이벤트로 받아, 새로 켜지는 슬롯에 기존 intro 포락(`_intro_*`)과 같은
   짧은 밝기 상승만 준다. 새 텍스처·새 셰이더 없음(그 이상은 Claude 레인). 최종 소멸 판정(`_final_extinguish`)은 round 전용 유지.
3. 씰: 생산 경로(`_update_route_serve` → 픽업 접촉 → sync)로 픽업 1개 후 같은 프레임 `get_row_payload().player_current` 가 +1 임을 단언.
   역방향: sync 호출을 뺀 사본에서 값 정지 RED. 기존 `ember_run_life_rules_smoke`·`ember_round_presentation` 계열 GREEN.
4. 캡처 2장(ROUTE_AIM 픽업 직전·직후, 760×750 상단 띠 확대).

## B2 — 모닥불 점화 위스프 수렴점을 그릇 위로 (원문 7)

관제탑 확정: 피드백20 DG 착지 `dbf280e5f` 가 위스프 종점을 `_campfire_wisp_gather_target`(`tower_ascent_flow_renderer.gd:4455-4460`) =
`body_layout.flame_anchor` 로 통일했고, `flame_anchor.y = rim_band_rect.get_center().y`(`:4489-4493`) 는 불꽃 스프라이트의 **바닥**이다.
그래서 세 불꽃이 림 띠 높이(그릇 약간 아래로 읽힘)에서 만난다(image5). 사용자: "좀더 위로".

지시:
1. 수렴점 = `flame_anchor - Vector2(0, flame_size.y * CAMPFIRE_WISP_GATHER_HEIGHT_RATIO)`, 비율 **0.42**(불꽃 몸통 중심 부근, 관제탑 제안값).
   `build_campfire_bitmap_layout` 이 `"wisp_gather_target"` 를 같은 식에서 파생해 돌려주고 `_campfire_wisp_gather_target` 은 그 키만 읽는다
   (앵커 두 벌 금지 원칙 유지). bloom 불꽃 위치는 불변.
2. DG 씰(수렴점–앵커 ≤2px)을 새 식으로 갱신: 종점 == `flame_anchor - flame_size.y*0.42` ±1px, 역방향 비율 0 사본 RED.
3. Vulkan 캡처 2장(gather 마지막 프레임 / bloom 첫 프레임) + 반투명 겹침 1장. 사용자 육안 승인 후 착지.

## B3 — "손바닥을 대본다" 효과음 1회만 (원문 13)

관제탑 확정: `scripts/audio/game_ui_feedback_audio.gd:22 "tower_spring_palm_touch" … "loop": true`(+`:53-57` WAV 루프 강제).
시작 `tower_guardian_spring_presentation_state.gd:230-233 begin_ritual`, 정지는 취소/완료/리셋(:265·:270·:295)에만 → ASCEND→REVEAL→**CONFIRM**
("영혼소환술 초식을 배우시겠습니까?") 내내 루프.

지시: `loop: true` 제거(1회 재생). `stop_tower_spring_palm_touch`·`gameplay_loop_audio_cleanup.gd:5/:51` 등록은 유지(조기 취소 시 컷).
씰: 시작 후 `AudioStreamWAV.loop_mode == LOOP_DISABLED` 단언 + CONFIRM 진입 프레임에 플레이어 `playing` 이 재생 길이 이후 false. 역방향: loop 복귀 RED.
사운드작업1 계약 문서(`docs/sound_work1_*`)에 "1회" 로 정정 한 줄.

## B4 — 영혼소환술 아이콘 생명력 그림자를 수호령 활성 중에도 (원문 17)

관제탑 확정: 공급 `stage1_pillar_hud_scene_drawer.gd:344-349` — `if soul_slot_state.guardian_stowed:` 일 때만
`skill_duration_pool_fill_ratios[SOUL_SUMMON_ART_ID]` 를 싣는다. 렌더러 `smasher_skill_orb_slot_renderer.gd:118-146` 는 ratio 가 있으면
`STOWED_DURATION_ICON_MODULATE` 로 어둡게 깔고 아래→위 채움을 그린다. 소환 중에는 ratio 부재 → 일반 활성 아이콘.

지시:
1. 소환 중에도 ratio 를 싣는다(`guardian_toggle_slot_state.duration_pool_ratio` 는 소환 중에도 산다 — 드레인 중 감소가 실시간으로 보이게).
2. 표시 구분: 몸속(stowed)=현행 어두운 바탕+채움, 활성=**밝은 바탕**(Color.WHITE 계열)+같은 채움 그림자. 준비 발광(30% 게이트)은 stowed 에서만.
   렌더러에 `duration_fill_active: bool` 을 추가해 modulate 만 갈라라(새 draw 호출 0).
3. 씰: `feedback12_r5_soul_slot_state_contract_smoke` 계열 — 소환 중 ratio 존재·감소 단언, 역방향(게이트 복귀) RED.
   `perk_status_panel_render_capture_smoke`/오브 렌더 캡처 GREEN.
4. 캡처 2장(몸속 / 소환 중, 760×750 오브 확대).

## B5 — 승리 보상 제목이 상단 미니 전광판과 겹침 (원문 20)

관제탑 확정: 제목 y = `runtime_perk_choice_layout.gd:147-150 max(TITLE_MIN_CENTER_Y, card_y - clamp(view_h*0.145,105,160))` →
`runtime_perk_overlay_renderer.gd:2730-2745` 가 `_fit_tower_reward_title_position(:5026-5054)` 로 **선택 카드 리프트를 피해 위로** 올린다.
상단 미니 전광판은 `stage1_top_mini_scoreboard_scene_drawer.gd:48-58` 가 NODE_MODAL 에서만 숨기고 승리 보상(퍽 오버레이) 중에는 그대로 그린다
(image12: "1 0" 판과 불씨 줄이 "승리 보상" 현판과 겹침).

지시(둘 중 하나, 관제탑 권고 = 1):
1. **승리 보상 오버레이가 열린 동안 상단 미니 전광판을 숨긴다**(`_should_show_top_mini_scoreboard` 에 퍽 오버레이 활성 조건 추가 — 전투 점수는
   보상 화면에서 정보 가치가 없다). 배치 E 의 불씨→무혼 연출은 보상 화면 **진입 전** 전투 화면에서 재생되므로 충돌 없음(E 지시문 참조).
2. 대안: 제목 하한을 `game_offset.y + 미니판 높이 + 12px` 로 클램프하고 카드 리프트와 겹치면 카드 쪽을 내린다.
씰: 오버레이 활성 프레임에 미니판 draw count 0(1안) 또는 제목 plaque_rect ∩ 미니판 rect = 빈 rect(2안). 역방향 RED.
캡처 1장(2020×1246 승리 보상 상단).

## 공통
표준 게이트 전체(접촉 .gd 경고 스캔 `-Paths`, headless load, `git diff --check`), CI/pre-push 락스텝. 접촉 파일 중 `stage1_pillar_hud_scene_drawer`·
`runtime_perk_overlay_renderer` 는 배치 D 와 겹친다 — 최소 헝크, 함수 단위 접촉 경로를 보고에 명시. 물리/드로우 경로 프레임당 할당 0.

## 보고
항목별 diff 요지, 씰 정/역 라인, 캡처 목록(B1 2·B2 3·B4 2·B5 1), 브랜치 tip SHA·접촉 경로.
