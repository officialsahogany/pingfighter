# 피드백24 리뷰 — 21항목 분류·확정 원인·배치 색인 (관제탑 2026-09-11)

원문: `c:\Users\woduq\Desktop\환격전 건의 문서\피드백24.hwpx` (2026-09-11 15:42, 21항목, PDF 동일).
참조 이미지 12장 → `D:/tmp/fb24_ref/image1~12.png`, 추출 텍스트 `D:/tmp/fb24_ref/feedback24_text.txt`.
이미지 ↔ 항목: image1=1(산적) · image2=2~4(승자의 여유 카드) · image3=5(ROUTE_AIM 불씨) · image4=6(좌측 필러 HUD) ·
image5=7(모닥불) · image7=8(새 여정 대화상자) · image6=9(수련장) · image8=10(한미량) · image9=11(세린 선택) ·
image10=12~14(수호의 샘터) · image11=16~17(기력구슬·스킬 오브) · image12=18~21(승리 보상).

기준 HEAD `dde2ea8b5` (2026-09-11). 본 트리에는 타 세션 WIP 가 대량(문서 174·캐릭터 선택 계열 +1,500줄 등) 있다.

## 배치 색인

| 배치 | 레인 | 항목 | 지시문 |
|---|---|---|---|
| A | Codex 수치·규칙 | 2·4·9·15·16·18·19-a | `docs/feedback24_a_numbers_and_rules_codex_handoff.md` |
| B | Codex 버그 소수리 | 5·7·13·17·20 | `docs/feedback24_b_small_bugfix_codex_handoff.md` |
| C | Codex imagegen 아트 | 1·3 | `docs/feedback24_c_sanjeok_and_ember_card_art_codex_handoff.md` |
| D | Codex imagegen UI/HUD 크롬 | 6·8·21 | `docs/feedback24_d_ui_hud_chrome_redesign_codex_handoff.md` |
| E | Claude 절차 FX | 12·14·19-b | `docs/feedback24_e_claude_procedural_fx_handoff.md` |
| — | 본 트리 WIP 소유(사용자 결정) | 10·11 | 아래 "WIP 소유 항목" |

병행 가능: A·B·C·D·E 는 접촉 파일이 거의 겹치지 않는다. 겹치는 곳은 (a) A-19a 와 E-19b 가
`tower_ascent_flow_economy_progress.gd` 의 `amount` 를 함께 본다(A 가 값, E 는 연출만) (b) B-20 과 D-21 이
`runtime_perk_overlay_renderer.gd` 를 만진다(B 는 제목 y 클램프, D 는 하단 패널·버튼 크롬). 통합 순서 A → B → C → D → E.

## 항목별 확정 원인 요약

1. **산적 NPC 노드 에셋** — 배경 `tower_noncombat_node_background_catalog.gd:23 "sanjeok" SOURCE_PROCEDURAL`, 인물
   `tower_ascent_flow_renderer.gd:5642 _draw_scripted_event_portrait` 절차 실루엣(포즈 `shadow`/`closed_sleeve`/`sleeve_raised`,
   `tower_scripted_event_catalog.gd:72-107`). 둘 다 imagegen 비트맵으로 교체 → C.
2. **승자의 여유 → 강자의 여유** — `ember_localization.gd:7-13` COPY[2] 7로케일 → A.
3. **강자의 여유 아이콘** — `tower_reward_pick_offer_builder.gd:171 id "tower_ember_capacity"` 가
   `runtime_perk_icon_renderer.gd PERK_ICON_PATHS` 에 없어 `_draw_perk_symbol` 회색 원 폴백(image2). imagegen 아이콘 + 등록·프리웜 → C.
4. **무혼 비용 1→2→3…** — `tower_reward_pick_offer_builder.gd:175` 리터럴 `2`. `run_state.ember_card_purchases`(0~5) 기준
   `1 + purchases` → A.
5. **ROUTE_AIM 불씨 획득이 HUD 에 즉시 안 붙음** — 픽업은 `tower_ascent_flow_map_progress.gd:817-819` 에서
   `run_state.apply_ember_delta(1,"pickup")` 로 즉시 적용되지만, 상단 불씨 줄이 읽는 투영 `ember_run_life_state.player_current` 는
   `sync()` 로만 갱신되고, `sync()` 호출자는 `battle_scene_scoreboard_update_driver.gd:15`(전광판 활성 시에만 —
   `battle_scene_frame_controller.gd:166-172` 게이트)와 `accept_score` 뿐이다. ROUTE_AIM 에는 전광판이 비활성이라 투영이 낡는다 → B.
6. **좌측 필러 스킬카드 트레이·보유 무공 프레임** — 보스 스킬카드 `boss_skill_card_hud_spec.gd`(9 스테이지 HUD 렌더러 공용),
   보유 무공 스트립 `runtime_perk_hud_strip_renderer.gd:401-414 draw_rect` 3겹 → D.
7. **모닥불 수렴점** — 피드백20 DG 착지(`dbf280e5f`)가 위스프 종점을 `flame_anchor`(=림 띠 중심 y, 불꽃 **바닥**)로 통일했다
   (`tower_ascent_flow_renderer.gd:4455-4460`, 앵커 `:4489-4493`). 사용자가 원하는 수렴점은 불꽃 몸통 쪽(그릇 위) → B.
8. **새 여정 확인 대화상자** — `scenes/main_menu.tscn:301-377 QuitConfirmOverlay` 템플릿을 `main_menu_run_controls.gd:32-42` 가
   복제해 패널 오프셋을 ±400/±140 으로 키우는데 `DialogVBox` 가 위 정렬이라 내용이 위로 쏠린다(image7). 크롬도 StyleBoxFlat → D.
9. **수련장 +50%·비용 1/2/3** — 수치 `physique_training_catalog.gd:46-125 amount`, 비용
   `tower_ascent_tuning.gd:271-272 BASE_COST 1 / STEP_SUCCESSES 2` → `_get_current_training_cost`(economy_progress:1051) → A.
10. **한미량 문양 회전 안 함** — HEAD 는 전 캐릭터 회전(`character_select_preview_vfx_host.gd` HEAD:425 `_elapsed*0.030`).
    본 트리 **미커밋 WIP** 가 `ufo_player` 예외(:445-447 회전 0·드리프트 0·펄스 1.0, 7/29 실루엣 우려로 정지)와 씰
    (`character_select_preview_vfx_host_lifecycle_smoke.gd` WIP +11줄 "should remain static")을 넣었다. 후보 트리에는 이 코드가 없다.
11. **세린 선택 시 링피아 라투디** — "선택" 확정 인트로 `confirm_intro_sheet_path` 가 링피아 제트팩 시트
    (`viper_select_confirm_idle_to_mumble_slash_loop98_…_jetpackflame_…`; HEAD:1065, WIP:2360). 한미량·호란은 클릭 시트를
    확정 인트로로 재사용한다(WIP:1115, :1538). 세린도 환격전 클릭 시트
    `viper_serin_hwangyeok_bandit_upperbody_click_coy_dagger_lick97_autosprite_v4_…_paged_page00~03.png`(HEAD 추적됨)로
    바꾸면 된다. 단 `click_motion_*` 키 일체가 WIP(+1,531줄)라 HEAD 후보에서는 confirm_intro 계열 키만 바꿀 수 있다.
12. **샘터 FX 좌상단 누출** — `tower_guardian_spring_ritual_fx_host.gd`(Claude CF 착지). 후보 원인: `_center` 폴백 `Vector2.ZERO`(:244-245),
    루트→캔버스 `call_deferred` 재부모 프레임(flow_renderer:6577-6582), GPUParticles2D 전역 좌표·재시작 프레임 → E.
13. **손바닥 SFX 반복** — `game_ui_feedback_audio.gd:22 "tower_spring_palm_touch" loop: true`, 시작 `…presentation_state.gd:231-233`,
    정지는 의식 종료/취소에만(:265-318). CONFIRM 단계까지 루프가 이어진다 → B(1회 재생으로).
14. **확인 문구가 FX 에 가림** — 문구는 캔버스 `_draw`(flow_renderer:6597-6612), FX 호스트는 캔버스 **자식 Node2D** 라 위에 그려진다 → E.
15. **비각축기 50/100/170** — `runtime_perk_progression.gd:256 [18,41,70] 오버플로 12.5`, 카탈로그 문구 `runtime_perk_catalog.gd:934-936` → A.
16. **수호령 생명력 충전 +30%·비율제** — `lingpet_duration_state.gd:26-27 DRAIN 1.0 × REST_RECOVERY_RATIO 1/3`(초당 절대값 → 최대치 클수록 오래 걸림),
    `advance_pool :178-184` → A.
17. **활성 중에도 생명력 그림자** — `stage1_pillar_hud_scene_drawer.gd:344 if guardian_stowed` 게이트가 소환 중 fill_ratio 를 안 보낸다;
    렌더러 `smasher_skill_orb_slot_renderer.gd:118-146` 는 ratio 만 있으면 그린다 → B.
18. **팔자윷 삭제** — `mystic_dice` 78파일. 선례 `active_item_catalog.gd:51 LEGACY_DISABLED_ACQUISITION_NAMES`(strange_vial) → A(획득 회수 + 세이브 정화).
19. **전투 클리어 무혼 = 상대 불씨 수 + 연출** — 값 `tower_ascent_flow_economy_progress.gd:170 get_clear_bonus()`(현 1~5 티어) →
    `boss_max`(노드 불씨 2~7) → A. 연출(우상단 보스 불씨 빈 자리 강조 → 불꽃 이동·수렴 → 무혼) → E.
20. **승리 보상 제목 × 미니 전광판** — `runtime_perk_overlay_renderer.gd:2730-2745 _fit_tower_reward_title_position`(:5026) 이 선택 카드
    리프트를 피해 제목을 위로 올려 상단 미니판(game_offset.y 띠)과 겹친다 → B.
21. **현재무공 강화하기 패널·계속하기** — `tower_reward_pick_upgrade_layout.gd`(패널 rect) + overlay 렌더러 `:2760-2800`(띠 draw_rect) ·
    계속하기 `:2895-2928 draw_rect + draw_string`. 통일 버튼 `_draw_node_modal_unified_button` 크롬 재사용 대상 → D.

## WIP 소유 항목 (10·11) — 사용자 결정 필요

둘 다 원인이 **본 트리 미커밋 WIP** 안에 있다(캐릭터 선택 환격전 Live2D 재작업: `character_select_data.gd` +1,531/-131,
`character_select_preview_vfx_host.gd` +92, `character_live_preview.gd` +91, `character_select_screen.gd` +81, 씰 +11).
HEAD 기준 격리 후보는 이 코드를 못 본다(★[[directive-target-may-be-main-tree-wip]]).

- 10 수리 = WIP `character_select_preview_vfx_host.gd:445-447` 의 `ufo_player` 예외 3곳 제거(회전 `_elapsed*0.030`·드리프트·펄스 공통) +
  WIP 씰 `…lifecycle_smoke.gd` 의 "Mika static/no drift/no pulse" 단언 6줄 제거(회전>0 단언으로 교체). 7/29 정지 사유(실루엣 간섭)는
  7/30 pristine 재제작으로 해소됐다고 WIP 주석이 밝힌다.
- 11 수리 = WIP `character_select_data.gd:2360-2374` viper `confirm_intro_*` 를 한미량 패턴(:1115)대로 클릭 시트
  `click_coy_dagger_lick97_v4` 4페이지 + cols 5/rows 5/count 97/interval 0.021/trim_rect(138,34,744,963)/align_bottom 으로 교체.
  음성 `viper_select_confirm_puppy_clean_v7_ang_wang.mp3` 는 원문 언급 없음 → 유지.

선택지: (a) WIP 소유 세션이 직접 반영 (b) 관제탑이 본 트리 WIP 에 최소 헝크로 직접 반영(사용자 승인 시) (c) WIP 를 먼저 착지한 뒤
후속 배치. 관제탑 권고 = (b) — 두 건 합쳐 20줄 미만이고 씰이 붙어 있다.

## 경제 영향 메모 (A 배치)

- 19-a: 무혼 보상이 실점 무관 고정값(노드 불씨 2~7)이 된다. 현행 티어 1~5 대비 평균 상승. `clear_bonus_for` 와 씰
  `ember_run_life_rules_smoke.gd:498-530 k 티어` 는 폐기 대상.
- 4: 강자의 여유 최대 5회 구매 누적 비용 2×5=10 → 1+2+3+4+5=15.
- 9: 수련 비용 4회 누적 1+1+2+2=6 → 1+2+3+4=10, 능력치 +50%.
