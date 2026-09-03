# 지시문 회귀수리 0903 배치 R5-A 수정1 — 반쪽-랜딩 1군 재작업 (묶음 확장·기준 완화·잔여 진단)

- 발행: 관제탑 2026-09-03. 기준 HEAD `eb5f443e2` 이후 최신 HEAD. HEAD 락스텝 351/351.
- 격리 워크트리: `D:\codex_tmp\bosspong_r5a_rev1_<HEAD7>` (브랜치 `codex/r5a-rev1-20260903`).
- 금지: 본 트리 편집·통합·**커밋**·푸시. 사용자 실창·에디터 종료 금지.
- **재기준화 필수**: 이전 후보는 `b5ef6917e` 기준이었고, 그 뒤 R5-D `ef2bc77b7`·R5-B `147e369f8`·배치 L
  `bca2bcb3f` 가 착지했다. 새 격리 트리를 현재 HEAD 에서 다시 만들어라.

## 자기 판정 수용

"현 상태 그대로 착지하면 안 된다" 는 결론은 옳다. 관제탑이 독립 재현했고 아래를 확정했다.
이 지시문은 반송이 아니라 **묶음 확장 + 기준 정정 + 잔여 진단**이다.

## A-2 — 기준을 정정한다 (관제탑 지시문 오류)

원 지시문의 "커밋별 도입 line grep 손실 0" 은 **잘못된 기준이었다.** 분해 리팩터에서는 라인이 오너로
이동하는 것이 정상이며, 리터럴 라인 생존을 요구하면 분해 자체를 금지하는 셈이 된다.
`80bdc7bbc` 의 63줄 중 29줄이 사라진 것은 결함의 증거가 아니다.

**새 기준: 기능 보존을 씰로 증명하라.** 네 커밋이 도입하거나 갱신한 스모크 전수를 실행해 GREEN 을 보인다.

| 커밋 | 증명해야 할 씰 |
|---|---|
| `8a5408557` | `stage_ball_spawn_intro_map_boundary_lifecycle_smoke` |
| `a67651f1f` | `battle_pso_prewarmer`, `feedback16_t2_perk_hud_layout`, `feedback16_t3_perk_hud_activation_fx`, `feedback16_t3_runtime_perk_activation_hooks`, `feedback16_t4_perk_hud_hover_tooltip`, `perk_hud_strip`, `runtime_perk_hud_activation_state`, `tower_reward_pick`, `tower_victory_margin_muhon_reward` |
| `22725d90a` | `battle_frame_flow_perf_labels`, `battle_intro_first_draw_cache_seal`, `battle_result_texture_prewarm_controller_owner`, `battle_scene_ready_lifecycle`, `frame_flow_deps_builder`, `tower_start_card`, `update_callbacks_stateless` |
| `80bdc7bbc` | `battle_boot_resource_prewarm`, `battle_entry_background_prewarm`, `battle_intro_first_draw_cache_seal`, `battle_pso_prewarmer`, `battle_scene_frame_controller_draw_order`, `battle_scene_stage_intro_flow_lifecycle`, `battle_shader_pso_coverage_seal`, `stage1_pillar_scene_prewarm` |

중복 제외 24종이다. 전수 GREEN 이면 A-2 는 통과다. RED 가 나오면 그 씰이 곧 역행 지점이므로 고쳐라.
이전 후보의 A-2 대상 13종 GREEN 과 형제 10/10 재통과는 이미 수용했다.
추가된 두 presenter(`battle_drive_cutin_presenter.gd`, `battle_skill_cutin_presenter.gd`)도 그대로 유지하되,
왜 필요한지 한 줄로 적어라.

## A-1 — 착지 묶음에 카탈로그를 추가한다

이전 후보는 26종 중 21종 GREEN 이었다. 잔여 5종 중 **2종의 원인을 관제탑이 특정했다.**

`godot/scripts/resources/gameplay_stage_module_catalog.gd` 가 미착지다. HEAD 542줄 / 워크트리 626줄이며,
stage2 키가 45개 → 59개다. 워크트리에만 있는 14개는 다음이다.

```
stage2_boss_rage_coordinator          stage2_boss_rage_state
stage2_chaos_rock_absorb_coordinator  stage2_quake_coordinator
stage2_quake_runtime_state            stage2_rock_frame_coordinator
stage2_rock_interaction_coordinator   stage2_rock_lifecycle_coordinator
stage2_rustle_coordinator             stage2_rustle_state
stage2_starpoint_coordinator          stage2_starpoint_runtime_state
stage2_water_cannon_coordinator       stage2_water_fragment_player_hit_applier
```

`stage2_starpoint_coordinator_smoke` 와 `stage2_starpoint_runtime_state_smoke` 는 이 카탈로그를 직접 조회한다.

### 요구

1. 기존 22파일 묶음에 `godot/scripts/resources/gameplay_stage_module_catalog.gd` 를 추가해 다시 적용하라.
2. 카탈로그는 stage2 밖 항목도 담고 있을 수 있다. **stage2 외 변경이 딸려 오는지 확인하고 보고하라.**
   딸려 온다면 그것이 다른 미착지 레인의 조각인지 판정하되, 임의로 잘라내지 말고 통째 적용 여부를 보고하라.
3. 카탈로그를 넣어도 남는 3종은 **진단만** 하고 원인을 보고하라. 관제탑이 소관을 정한다.
   - `stage2_crisis_rock_wall_payload_factory` — "mythic Stage 2 crisis should start boss rage"
   - `stage2_rock_query` — "Stage 2 background source should call rock query directly"
   - `stage2_router` — `soul_summon_art_skill_orb` `.ctex` 부재 후 스케줄러 단언 실패
     (자산 부재인지 격리 캐시 문제인지 반드시 가르라. 본 트리에서 그 `.ctex` 소스가 추적되는지 확인)
4. 형제 14종이 2/14 → 5/14 로 개선되고 신규 RED 0 이었다는 이전 결과를 재확인하라.

## A-3 — 신규 회귀 2건이 차단 사유다

대상 7종 중 5종 GREEN 은 수용한다. 착지를 막는 것은 **형제 신규 RED 2건**이다.

- `reset_for_continue` 후 부활 비트가 시작되지 않음
- Stage 2 승리 시트 8x8 기대와 후보 projection 불일치

### 요구

1. 신규 회귀 2건을 먼저 해결하라. 특히 두 번째는 원 지시문이 지목한
   `defeat_continue_visual_projection.gd` 의 스테이지2 그리드 8x8 → 4x4 변경과 직접 충돌한다.
   **어느 쪽이 수용된 계약인지 커밋 이력으로 판정하고, 그 근거를 인용하라.** 추측으로 한쪽을 고르지 말 것.
   4x4 가 정답이면 승리 시트 씰을 갱신하고, 8x8 이 정답이면 projection 을 착지 대상에서 빼라.
2. 대상 잔여 2종은 황격전 아트 경로 불일치다(젬 렌더러 faceted-jade, 씬 렌더러 귀문 배경).
   경로 상수가 어느 쪽에 있는지 확인하고, 미착지 자산이면 그 목록을 보고하라. 임의 생성 금지.
3. 신규 회귀가 해소되기 전에는 A-3 을 착지 후보로 제출하지 말 것.

## A-4 — 착지 직전, 시각 검증 1건만 남았다

4/4 GREEN, 형제 1/1 유지로 코드 기준은 통과다. 다만 이 배치는 **보이는 작업**이고 재베이크된 마스크
`.res` 와 미추적 안개 PNG 3장을 포함한다. 저장소 규칙상 실제 렌더 확인이 필요하다.

### 요구

1. 후보 적용 상태에서 메인 메뉴 앰비언트를 **수용 해상도 실제 렌더**로 캡처하라.
   기존 윈도우 QA 래퍼를 쓰고(`-AllowDuringPlay` 선언·BelowNormal·고유 로그), 사용자 게임·에디터를 죽이지 말 것.
   전용 래퍼가 없으면 만들지 말고, 가장 가까운 기존 래퍼로 캡처한 뒤 무엇을 썼는지 보고하라.
2. 적용 전/후 캡처 2장을 비교해 비네트와 안개가 이전과 동등하거나 의도한 개선인지 보고하라.
   베이크 전환은 런타임 래스터화를 대체하는 것이므로 **육안 동등성**이 수용 기준이다.
3. 캡처가 불가능하면 사유를 적고 A-4 를 그대로 제출하라. 관제탑이 시각 검증 보류로 착지할지 판단한다.

## 공통 요구

- 클러스터별 전/후 표와, GREEN 이 되지 않은 잔여의 관측된 첫 오류 원문.
- 확장한 파일이 본 트리 작업본과 바이트 동일한지 SHA-256 대조로 보고하라.
- **커밋하지 말 것.** 격리 브랜치에 클러스터당 1커밋으로 분리해 두고 파일 목록을 넘긴다.
- 표준 게이트: 변경 파일 워닝 스캔(`-Paths`), `run_headless_load_check.ps1`, `git diff --check`,
  `tools/verify_agent_harness.ps1`(A-2 가 문서를 건드리면).
- 락스텝은 351/351 이다. 원 지시문의 350 표기는 이미 정정했다.

## 수용 기준

- A-1: 카탈로그 포함 23파일로 재실행. 잔여 3종은 원인 보고. 형제 신규 RED 0.
- A-2: 위 24개 씰 전수 GREEN. 리터럴 라인 감사는 더 이상 기준이 아니다.
- A-3: 형제 신규 RED 0. 8x8 대 4x4 판정 근거 인용.
- A-4: 캡처 2장 비교 보고, 또는 캡처 불가 사유.

## 보고 형식

클러스터별 확장 묶음 / 전후 표 / 잔여 첫 오류 / 바이트 동일성 / A-4 캡처 / 격리 후보 tip.
