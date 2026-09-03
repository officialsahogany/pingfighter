# 지시문 회귀수리 0903 배치 R5-B 수정3 — B3 범위 확정: 54 → 10파일 + 헝크 분리 2건

- 발행: 관제탑 2026-09-03. 기준 HEAD `dcf5e5484` 이후 최신 HEAD. HEAD 락스텝 352/352.
- 격리 워크트리: `D:\codex_tmp\bosspong_r5b_rev3_<HEAD7>` (브랜치 `codex/r5b-rev3-20260903`).
- 금지: 본 트리 편집·통합·**커밋**·푸시. 사용자 실창·에디터 종료 금지.

## 수정2 판정 — 정상 종료였고, 그 보고가 사고를 막았다

30 상한에서 멈추고 GREEN 을 선언하지 않은 것은 규칙대로였다. 관제탑이 그 54파일을 3축으로 정적 분석한 결과,
**54를 한 커밋으로 착지했다면 다음이 일어났다.**

- **CI 집중 스모크 6종 파손**(푸시 전면 차단): `perk_fusion_byproduct_catalog_smoke`(풀 14→15),
  `character_info_passive_ui_retire_smoke`(은퇴된 액티브 스트립 부활),
  `perk_fusion_tooltip_worst_case_smoke`(`mini(24` 리터럴 삭제),
  `player_socket_glow_smoke`·`player_socket_part_overlay_smoke`(소켓 픽셀 재측정),
  `lingpet_mokrin_transform_render_guard_smoke`.
- **출시된 기능 역행 2건**: `paddle_bounce_event_router.gd` 의 워크트리본이 묵린변신 가드-통지 블록을 통째로
  삭제한다(오너 함수는 커밋된 채 남아 있다, 도입 `261d3a39c`). `mythic_item_knee_pads_runtime.gd` 도
  HEAD 보다 낡아 금강 게이지 단계를 되돌린다. **둘 다 수리가 아니라 회귀다.**
- **무관한 레인 8종 혼입**: 결과화면 시각 재설계, 보물찾기 제거, 상급 상자 등급 은퇴,
  캐릭터정보 한지/개봉FX 재설계, 미카→한미량 개명, 스매셔 허상현신 VFX, 패들 타격 오디오, 부트 CPU 최적화.

원인은 수집 방식이다. "도달 가능하고 더티인 파일을 전부" 담으면 무관한 레인이 딸려 온다.
**필요 조건은 "커밋된 소비자가 그 워크트리본만 제공하는 심볼에 의존하는가" 하나뿐이다.**

## 착지할 10파일

`godot/scripts/ui/` 아래의 stage8 결과화면 한 슬라이스다. 커밋된 트리가 실제로 요구한다:
`stage_clear_result_asset_loader.gd:26,54,74,94,135` 와 `stage_clear_result_config_scene_handler.gd:198`
이 이미 커밋된 채 씬에 없는 stage8 필드를 참조한다.

```
stage_clear_result_scene.gd                           [헝크 분리 필요]
stage_clear_result_config_reset_state_handler.gd      [헝크 분리 필요]
stage_clear_result_actor_draw_helper.gd
stage_clear_result_live2d_actor_draw_helper.gd
stage_clear_result_actor_click_handler.gd
stage_clear_result_actor_draw_scene_handler.gd
stage_clear_result_actor_presenter.gd
stage_clear_result_actor_reaction_update_handler.gd
stage_clear_result_fallback_actor_scene_context_builder.gd
stage_clear_result_update_scene_handler.gd
```

### 헝크 분리 (a) `stage_clear_result_scene.gd`

워크트리본은 HEAD 대비 6줄 추가 + 1줄 삭제다. **그중 일부만 가져간다.**

| 헝크 | 처리 | 사유 |
|---|---|---|
| `_stage8_boss_defeat_click_rect` | **채택** | 커밋된 소비자 있음 |
| `_stage8_boss_defeat_sheet` | **채택** | `asset_loader.gd:53` TEXTURE_KEYS 에 있어 매 apply 마다 `push_error` |
| `_stage8_boss_defeat_click_reaction_timer` | **채택** | `config_scene_handler.gd:198` 이 읽음 |
| `_stage8_boss_defeat_click_transition_base_frame` | **채택** | 같은 stage8 슬라이스 |
| `_auto_open_active` / `_auto_open_timer` | **제외** | 순차 자동개봉은 별도 레인 |
| `-var _result_box_sheet_mythic` (삭제) | **제외(=선언 유지)** | ★커밋된 `godot/scripts/core/stage_clear_result_scene_shell_prewarm_state.gd:76` 이 아직 `"result_box_sheet_mythic"` 키를 나열한다. 지우면 같은 결함이 반대 방향으로 생긴다 |
| `var _treasure_hunt_runtime` | **유지** | HEAD `runtime_overlay_scene_handler.gd:39,53,62,77` 이 읽는다. 본 트리 WIP 는 이 줄을 지우므로 **본 트리본을 쓰지 말고 후보 워크트리본을 쓰라** |

### 헝크 분리 (b) `stage_clear_result_config_reset_state_handler.gd`

stage8 항목과 STAGE2/STAGE3 상수 전환만 채택하고 `auto_open` 키는 제외한다.

## 착지 금지 (이 배치에서 절대 넣지 말 것)

역행이거나 커밋된 씰을 깨뜨린다. 테스트 갱신본이 후보에 없다.

```
stage_clear_result_draw_scene_handler.gd
stage_clear_result_input_router.gd            stage_clear_result_input_scene_handler.gd
stage_clear_result_runtime_overlay_presenter.gd
stage_clear_result_runtime_overlay_scene_handler.gd
stage_clear_result_scene_context_builder.gd   stage_clear_result_runtime_object_state_handler.gd
stage_clear_result_box_opening_data.gd        stage_clear_result_box_plan_data.gd
character_info_overlay_owner_state.gd         character_info_overlay_layout.gd
player_sprite_socket_catalog.gd
paddle_bounce_event_router.gd                 mythic_item_knee_pads_runtime.gd
```

마지막 두 개가 가장 위험하다. HEAD 보다 낡아 조용히 되돌린다.

## 별도 슬라이스로 보류 (오늘 빼도 커밋된 트리에 영향 0)

`writhe_ember_material.gd` + `stage1_player_sprite_renderer.gd`(허상현신 VFX),
`paddle_bounce_rally_feedback_router.gd`(타격 오디오), `impact_flare_texture_cache.gd`(부트 CPU),
`perk_fusion_byproduct_catalog.gd` + `runtime_perk_icon_renderer.gd`(허실쌍투 퍽),
`mythic_item_rainbow_fur_glove_runtime.gd`, `cooldown_floor_policy.gd`,
`lingpet_collection_state.gd`, `lingpet_guardian_enhance_offer_engine.gd`,
보상카드·요약·문구·시각 리졸버 5종, 수호령 알 표시 3종.

`runtime_perk_icon_renderer.gd` 는 은퇴 아이콘 경로 결정(`c24e418f8`)을 **되돌리지 않는다**(HEAD 와 바이트 동일).
다만 추가된 한 줄이 허실쌍투 레인이므로 카탈로그 짝과 함께 보류한다.

## 요구

1. 현재 HEAD 에서 새 격리 트리를 만들고 위 10파일을 적용하되, 두 헝크 분리를 정확히 적용하라.
2. 대상 6종 + `stage7_akamu_slice6_result_loading_smoke` 를 전/후로 돌려 표를 내라.
   관제탑 예비 측정: 씬 파일만 적용하면 3/7 이다. 10파일로 몇 개가 되는지가 이 라운드의 답이다.
3. **형제 회귀를 좁게, 그러나 정확히** 잡아라. `stage_clear_result_*` 접두 스모크 전수 + 위 CI 6종
   (파손 대상이 아님을 증명하는 대조군). 신규 RED 0 을 표로 증명하라.
4. 헝크 분리 2건은 **적용 후 diff 를 그대로 보고서에 실어라.** 제외한 헝크가 정말 빠졌는지 관제탑이 눈으로 본다.
5. 표준 게이트: 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`. 락스텝 352 불변.
6. **커밋하지 말 것.** 격리 브랜치에 두고 파일 목록을 보고한다.

## 후속 배치 예고 (이번엔 하지 말 것)

캐릭터정보 한지/개봉FX 재설계가 **두 번째 반쪽-랜딩**이다. state/core/텍스처드로어 절반이 이미 커밋돼
죽어 있고, `character_info_overlay_opening_fx_presenter.gd`(미추적 153줄)가 그 나머지다.
다만 `character_info_editorial_chrome_smoke.gd` 가 HEAD 에서 `_mystic_backdrop_texture` 부재로 RED 이면서
동시에 미카/레나를 고정하고 있어, 이 후보 집합만으로는 완결되지 않는다. **B3b 로 별도 발주한다.**

## 수용 기준

- 10파일 전/후 표. GREEN 이 아닌 잔여는 관측된 첫 오류 원문과 소관 레인 명시.
- 헝크 분리 2건의 적용 후 diff.
- `stage_clear_result_*` 전수 + CI 6종 신규 RED 0.
- 각 파일이 후보 워크트리본과 바이트 동일한지 SHA-256 대조(본 트리본이 아니라 **후보 워크트리본** 기준).

## 보고 형식

10파일 목록·헝크 분리 diff / 전후 표 / 형제 회귀 표 / 바이트 동일성 / 격리 후보 tip.
