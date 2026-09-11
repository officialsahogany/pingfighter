# 지시문 불씨(ember) 런 생명 규칙 — 판정 일원화·런 상태·회복·상점·카드·보상·씰 (Codex, 배치 1)

발행: 관제탑 2026-09-07 (기획서 `docs/ember_run_life_design.md` v1.1 확정 기준. 앞선 초안은 폐기). 표현(아이콘·라운드 연출·지도 표시)은 별도 Claude
지시문 `docs/ember_round_presentation_claude_handoff.md`(배치 2) 소유. 이 배치는 **규칙·상태·경제** 만 담당하고 표시용 상태 필드를 게시한다.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/ember-run-life-rules-20260907`(`D:/codex_tmp/bosspong_ember_rules_20260907`), 완전 체크아웃 +
형제 트리 임포트 캐시 씨딩, 트리당 Godot 1개. **금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 커밋 후 보고(미검증이어도 커밋). 레인 플래그
(`D:\tmp\stutter_audit_0902\LANE_BUSY.flag`) 있으면 Godot 게이트 대기. 본 트리 스모크는 타 세션 WIP 컴파일 연쇄가 있으니 격리 트리 게이트가 정본.
**서사·NPC·대사 신설 금지**(기획서에 없는 콘텐츠를 만들지 않는다). 순서: `docs/old_priest_event_removal_codex_handoff.md`(옛 제관 제거)가 먼저 착지하면
자국(`mark_accepted`) 플래그는 이미 없다. 아니면 이 배치에서 승리 마진 보상과 함께 제거한다(둘 다 같은 소비자).

## 용어·식별자
- 플레이어 노출 **불씨**(혼불은 무혼과 충돌, 목숨은 아라울 서막 대사와 충돌). 보스 쪽도 같은 단어. 코드 `ember`: `ember_current`, `ember_max`, `boss_ember`.
- 7언어 카탈로그 동기화(`feedback_godot_localization_copy_sync`), 한국어 카피 엠대시 금지. 첫 안내 문구(1회): "불씨는 등반 내내 이어집니다. 실점하면 하나 꺼집니다."

## 확정 규칙표 (기획서 v1.1)
| 항목 | 값 |
|---|---|
| 시작 | `ember_current = ember_max = 7`, 최대치 상한 12 |
| 라운드 | 승리 = 보스 불씨 −1, 패배 = 내 불씨 −1. 보스 0 = 현행 클리어 흐름, 내 0 = 현행 패배 흐름 → **컨티뉴 없이** 정산 화면(런 종료) |
| 캐리오버 | 층을 넘어도 유지. 보스 불씨는 노드마다 세팅(런 상태에 저장하지 않음) |
| 층 전환 회복 | **게임플레이 층(`segment_floor`, 없으면 `floor`)이 올라가는 순간 +2**. 실제 다음 층 진입 확정 시 전투 전 1회, 같은 층 재지급 없음, 지급 이력을 런 상태에 저장. 시작 1층 없음. `reveal_floor()` 에 직접 붙이지 않는다(초기 생성·복원에서도 호출: `tower_ascent_flow_map_progress.gd:578`, `tower_ascent_flow_snapshot_progress.gd:65`) |
| 보스 불씨 | 노드의 **게임플레이 층** 기준(`node.floor` 단독 금지: `tower_ascent_map_generator.gd:1482`, `tower_ascent_boss_registry.gd:622`). 대표 보스(`gatekeeper` 플래그, 1층은 진입 노드 달지) 1~2층 3~4 · 3~5층 4~5 · 6~8층 5~6 · 9층~ 6~7. 중간 보스(그 밖의 전투 노드) = 대표 −1. 광폭은 전투 측 미구현 → 상수만 예약(+1), 적용은 구현 시. **범위 랜덤은 지도 생성 시 런 시드로 굴려 노드에 저장**(스냅샷 포함), 배지 표시용 정적 질의 `TowerAscentTuning.ember_for_node(node)` 제공 |
| 모닥불 | `휴식을 한다` → **`불로 정화한다`** 개명·대체(7언어). 1~4층 +2, 5층~ +3(게임플레이 층 기준), 최대치 클램프. 기존 "다음 전투 기력 풀 게이지" 효과 **유지**. 챙기기·수련과 배타 유지. `tower_ascent_rest_node.gd` `build_actions :59`/`execute_action :128`/`consume_next_battle_full_gauge :281` |
| 경로 발사 픽업 | `tower_ascent_route_pickup_state.gd` 에 `KIND_EMBER` 추가: 화면마다 30% 확률 1개, 화면당 최대 1개, `ember_current == ember_max` 면 스폰 안 함, 맞추면 +1. 기존 `TEMP_ROUTE_PICKUP_*` 배치 규칙 재사용. 그리기는 배치 2 의 `EmberPresentationTextureCache.draw_ember_pickup(canvas, center, radius, alpha)` 를 `has_method` 게이트로 호출(부재 시 단색 원 폴백). flow_renderer 픽업 드로우 근처에 타 세션 WIP(`build_route_pickup_visual_spec`)가 있으니 최소 헝크 |
| 상점 | 불씨 1개 상품, 층당 1개(고정 별도 슬롯, 프리미엄 아님), **1,000금화**, 최대치면 구매 불가. `tower_ascent_shop_inventory.gd`(v6 → v7) |
| 강자의 여유 카드 | 전투 노드 클리어 보상판에 "강자의 여유 — 불씨 최대치가 1 증가합니다", 무혼 1→2→3→4→5(런 구매 횟수 +1), **최대치만 +1(현재치 유지)**, 무공 슬롯 비점유. 등장: 보상판당 최종 노출 25%(후보 풀 확률과 구분, `tower_reward_pick_offer_builder.gd:219` 자리 경쟁 고려), 최대 1장, 같은 전투 새로고침 후에도 구매 1회, 런 최대 5회, 최대치 12 도달 시 오퍼 제외. 구현은 `tower_bag_expansion` 별도 카드 종류·지급 분기(`offer_builder:452`, `tower_reward_pick_state.gd:1398`) 구조, 지급 실패 복원 시 비용과 최대치 함께 원복(`:1828`). 광맥결(`SLOT_EXPANSION_PERK_ID`, 폐기)은 참조 금지 |
| 샘터 | 무변경 |
| 기회 보석 | **불씨 모드에서 컨티뉴 경로 비활성(보유량 무관)**. 기본 지급 0, 복원 시 3 주입(`tower_ascent_run_state.gd:225`) 0, 보상 번들 지급(`:350`) 0, `tower_ascent_defeat_resolver.gd:31` 컨티뉴 분기 우회 → 정산 화면. 7점제(플래그 off)는 현행 유지 |
| 듀스 | 불씨 모드 없음. "양쪽 마지막 불씨"(둘 다 1) 플래그만 게시(표현은 배치 2) |
| 적용 범위 | 탑 런 전투만. 온라인(`scripts/network/online_match_*`)·연습·새 런 토큰 없는 F5 직접 진입은 7점제(정식 규칙) 그대로. 전시회 별도 프리셋 없음(동일 규칙) |
| 플래그 | `TowerAscentFeatureFlags.is_ember_rules_enabled()`(env `TOWER_ASCENT_EMBER_RULES`, 기본 true). off 면 탑 런도 7점제가 바이트 수준 동일 동작 |

## 보상 (승리 마진 폐지 → 이번 전투 실점 티어)

**피드백24 A 적용(2026-09-11): 현재 클리어 보상은 상대의 최초 불씨 수(`boss_max`)와 같다.**
실점 티어는 폐기되었으며 아래 9/7 산정은 설계 이력이다. 비불씨 모드 GRT-054 점수 차 계산은 유지한다.
결과 기록에는 `amount`와 `boss_ember_total`을 함께 남긴다.

- `calculate_victory_margin_reward_amount`(`tower_ascent_flow_economy_progress.gd:103-110`, 점수 차·자국 ×2)와 자국 플래그 소비를 **제거**하고,
  불씨 모드 클리어 보너스 = 이번 전투 실점 비율 티어. **분모 = 전투 진입 시점의 `ember_max` 고정**(결과 화면에서 카드를 사도 재계산 없음).
  | 실점/최대치 | 0% | ≤30% | ≤50% | ≤90% | >90% |
  |---|---|---|---|---|---|
  | 무혼 | 5 | 4 | 3 | 2 | 1 |
  최대치 7: 실점 0/1~2/3/4~6 → 5/4/3/2.
- 결과 요약 등급(`stage_clear_result_summary_builder.gd:38 calculate_score_rating`): 실점 ≤1 → 3, ≤ boss_ember/2 → 2, 그 외 1.
- 전투 중 별(스타포인트 → `collect_muhon`)·경로 무혼 픽업은 현행 유지. **총량 실측 보고**: 같은 경로·빌드로 7점제 vs 불씨제의 클리어 보너스 / 전투 중 별 /
  경로 무혼 / 카드 지출을 나눠 측정(구간당 합계 포함). 총량 유지 여부는 관제탑이 판단.

## 판정 일원화와 점수 파생 소비자 전수 이관표 (GRT-054)
판정은 `scripts/core/match_score_state.gd` 한 곳. `configure_ember_goal(player_ember, boss_ember)`: 승리 = `player_score >= boss_ember`, 패배 =
`boss_score >= player_ember`, 듀스 사다리 비활성. 신규 질의 `is_ember_mode()`, `is_player_defeated()`, `get_loss_goal()`, `is_last_ember_both()`,
`is_match_won()`(확정 승리 결과). `get_win_goal()` 은 불씨 모드에서 `boss_ember`. 소비자는 **질의 API 만** 쓰고 점수 리터럴·대소 비교를 남기지 않는다.
| 소비자 | 현재 | 매핑 |
|---|---|---|
| `tower_ascent_defeat_resolver._is_scoreboard_player_defeat :111-117` | `boss_score >= win_goal` | `is_player_defeated()` |
| **승리 보상 진입** `battle_scene_match_flow_driver.gd:494`, `victory_loot_phase_state.gd:161`, `stage_clear_result_show_state_data.gd:20` | `player > boss` 비교 | `is_match_won()` 소비. 3득점·4실점 승리가 보상 카드에 들어가야 한다 |
| **승리 후 FX 정리·공 표시** `battle_scene_match_flow_driver.gd:226`, `battle_playfield_ball_drawer.gd:154` | 점수 대소 | `is_match_won()` |
| `battle_defeat_flow_resolver`·`defeat_settlement_screen`·`stage_clear_result_reward_plan_builder`·`battle_result_prewarm_frame_coordinator` | win_goal | 질의 API, 리터럴 7 잔존 0 |
| `battle_loading_tips`·`battle_pre_intro_stage_input_router`·`battle_playfield_overlay_drawer` | "7점" 문구·판정 | 불씨 모드 문구 분기(7언어) |
| `scoreboard_state`·`scoreboard_renderer`·`scoreboard_overlay_*`·`scoreboard_top_mini_*`·`stage1_top_mini_scoreboard_scene_drawer`(`player_can_win`) | 목표·듀스·매치포인트 | 목표 = `get_win_goal()/get_loss_goal()`, 매치포인트 = 상대 불씨 1, 듀스 표시 = `is_last_ember_both()`. LED 숫자판 그대로 |
| `serve_wait_indicator_renderer`(`DEUCE_ENTRY_*`) | 듀스 배너 | 트리거 플래그만 게시(배너 재사용은 배치 2) |
| `ball_intensity.set_stakes(deuce, player_can_win, boss_can_win)` | 듀스 램프 | `is_last_ember_both()`, `boss_ember − player_score == 1`, `player_ember − boss_score == 1` |
| `stage2_boss_rage_coordinator`·`victory_highlight_recorder` | 듀스 플래그 | `is_last_ember_both()` |
| **점수 기반 보스 상태**: `stage2_boss_skill_state`, `stage3_kuromi_awakening_state.gd:40`(`AWAKEN_SCORE`), `stage4_map_state.gd:71`(`PLAYER_SCORE_DESTRUCTION_TRIGGER`), `stage4_ponk_illusion_state.gd:60`, `stage6_tetriser_crystal_shield_state.gd:175`(`TRIGGER_PLAYER_SCORE`), `stage7_akamu_state`, `stage8_minotaur_state.gd:318` | 점수 임계값 | "남은 보스 불씨 비율" 로 이관하되, **보스별 발동 순서·종료 전 발동 여부 표** 를 만들어 보고(2불씨 보스는 변화가 한 번뿐이라 단계가 겹친다). 원본 파리티 씰에 설계 결정 기록(GRT-053) |
| `round_flow_state`·`match_score_event_controller` | 종료 판정 | 질의 API. 보스 득점 확정 프레임에 `run_state.apply_ember_delta(−1, "round_lost")` |
| **저장 경계** `tower_ascent_flow_snapshot_progress.gd:490`(지도 전환 외 노드 모달·정산·일부 이벤트 전투 상태) | — | 그 경계에서도 불씨 현재/최대·층 전환 지급 이력·카드 구매 횟수 일관성 씰 |
| `online_match_*` | 7점제 | **무변경** |

## 런 상태·전투 진입·표시용 상태
1. `tower_ascent_run_state.gd`: `ember_current`/`ember_max`/`ember_floor_grant_history`/`ember_card_purchases` 추가, `SNAPSHOT_SCHEMA_VERSION 11`
   (v10 이하 복원 → 7/7, 이력 빈 값). API `get_ember()`, `get_ember_max()`, `apply_ember_delta(delta, reason) -> Dictionary`(클램프·사유 이력),
   `raise_ember_max(delta, reason)`(상한 12), `try_grant_floor_transition_ember(gameplay_floor) -> bool`(이력으로 1회 보장).
2. 전투 진입: `battle_scene_match_flow_driver._build_tower_flow_context :572` 가 도착 노드의 저장된 `boss_ember` 로 `score_state.configure_ember_goal(
   run_state.get_ember(), boss_ember)`. 플래그 off 또는 탑 컨텍스트 없음 → 현행 `reset()`.
3. 표시용 상태 `scripts/core/ember_run_life_state.gd`(레지스트리 키 `ember_run_life_state`): `rules_active`, `player_current/player_max/boss_current/
   boss_max`, `last_event {side, from, to, msec, kind: round|heal|pickup|shop|floor|card}`, `last_ember_both`, `battle_started_msec`, `entry_ember_max`.
   매 프레임 갱신, 할당 0. **deps 빌더에 `get_instance("ember_run_life_state")` 를 추가하면 `battle_scene_update_prewarm_plan` 키 목록에도 추가**
   (41619c086 회귀 교훈, `stutter_b_boot_warmup_smoke` 통과 필수).
4. 0 도달 홀드: 승리/패배 흐름 시작 전 `ember_presentation.is_final_extinguish_active()`(인자 0, `has_method` 게이트, GRT-048)가 true 면 최대 900ms 대기.
   배치 2 착지 전에는 메서드 부재 → 대기 0.
5. 게임플레이 RNG 불변(보스 불씨 추첨은 지도 생성 시드 스트림), `main.gd` 무편집, 소유권 이동은 원장·아키텍처에 기록.

## 씰
- 신규 `tests/ember_run_life_rules_smoke.gd`: (a) 판정 승/패·듀스 없음 (b) 보스 득점마다 −1, 플레이어 득점은 런 상태 불변 (c) 두 전투 캐리오버 (d) 스냅샷 v11 왕복
  + v10 복원 7/7 (e) 층 전환 +2 는 `segment_floor` 증가 시 1회·복원 후 재지급 없음·1층 없음 (f) 보스 불씨 = 노드 층 기준 범위 안·생성 시 고정·스냅샷 왕복 (g) 정화
  +2/+3·클램프·배타·풀 게이지 유지·개명 문자열 7언어 (h) 픽업 30%·최대 1·최대치 미스폰·명중 +1 (i) 상점 층당 1·1,000·최대치 불가 (j) 강자의 여유 노출 25%·1장·
  전투당 1회·런 5회·상한 12 제외·최대치만 +1·복원 (k) 보너스 티어 5/4/3/2/1·분모 진입 시 고정·등급 (l) 불씨 0 → 컨티뉴 없이 정산(보석 3 보유·복원 주입·번들 지급 케이스 전부)
  (m) 플래그 off → 기존 씰(`match_score_state_ladder_smoke` 등) 무변경·온라인 무변경 (n) `ball_intensity` stakes·보스 상태 비율 매핑·순서 표 (o) 프리웜 키 == deps 빌더
  (p) 저장 경계별 일관성. 역방향: 차감 제거 → (b)(c) RED, **"점수 대소 비교가 남으면 실패하는 3:4 승리 → 보상 카드 → 다음 노드"** 경로 RED, 층 전환 이력 제거 → 복원 중복 지급 RED.
- 기존 씰: 7 리터럴 단언은 플래그 off 픽스처로 유지 + 불씨 레그 추가. `deuce_entry_announcement_smoke` 불씨 모드 비발동 레그.
- 실제 입력 리더 경로(`BattleSceneInputController` → 커맨드 버퍼, GRT-050) 관통 레그 1개. CI/pre-push 등재(락스텝, 현재 434 + 배치 2).

## QA
- `tools/ember_run_life_production_qa.gd` + ps1(AllowDuringPlay·BelowNormal·고유 로그): 실제 MainScene 탑 런으로 (1) 1층 달지(대표 3~4) → 중간 보스 캐리오버
  (2) 3:4 승리 → 보상 카드 진입 → 강자의 여유 구매 (3) 정화 (4) 픽업 명중 (5) 상점 구매 (6) 2층 진입 +2 (7) 불씨 0 → 정산 (8) 플래그 off 7점제.
  캡처 6장(Vulkan 2020×1246) + 런 상태 이력 JSON + 무혼 총량 실측표.
- 표준 게이트 전체: 접촉 .gd 경고 스캔, headless load, diff --check, 하네스 검증기.

## 범위 밖
표현(배치 2), 효과음, 기회 보석 부활(보류), 불씨 퍽/아이템, 광폭 전투 구현, 초월 연동, 연습 모드 HUD, 보스별 페이즈 수치 재튜닝(표만 제출).

## 보고
규칙별 씰 라인, 이관표 각 행 파일:라인, 보스 상태 발동 순서 표, 무혼 총량 실측표(7점제 vs 불씨제), 캡처, 브랜치 tip SHA·접촉 경로.
