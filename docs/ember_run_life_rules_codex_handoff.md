# 지시문 불씨(ember) 런 생명 규칙 — 판정 일원화·런 상태·회복·상점·보상·씰 (Codex, 배치 1)

> **초안 · 미발행.** 기획서 `docs/ember_run_life_design.md` 확정 전에 뽑은 초안이다. 세션에 전달하지 말 것. 확정 후 기획서 기준으로 재발행한다.

발행: 관제탑 2026-09-07. 사용자 결정(9/7, 리뷰 2건 반영): 전투마다 0:0 리셋되는 7점제 대신 **런 전체를 관통하는 생명 자원 "불씨"** 를
도입한다. 라운드 승리 = 상대 불씨 1개 파괴, 라운드 패배 = 내 불씨 1개 손실, 보스 불씨 0 = 클리어, 내 불씨 0 = 패배. 남은 불씨는 다음 전투
노드로 그대로 이어진다. 표현(라운드 종료 연출·지도 표시)은 별도 Claude 지시문 `docs/ember_round_presentation_claude_handoff.md` 소유.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/ember-run-life-rules-20260907`(`D:/codex_tmp/bosspong_ember_rules_20260907`),
완전 체크아웃 + 형제 트리 임포트 캐시 씨딩, 트리당 Godot 1개. **금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 커밋 후 보고(미검증이어도 커밋).
레인 플래그(`D:\tmp\stutter_audit_0902\LANE_BUSY.flag`) 있으면 Godot 게이트 대기. 본 트리 스모크는 타 세션 WIP 컴파일 연쇄가 있으니
격리 트리 게이트가 정본이다.

## 용어·식별자
- 플레이어 노출 명칭 **불씨**(무혼과 어감 충돌로 "혼불" 기각, "목숨"은 아라울 서막 대사와 충돌). 보스 쪽도 같은 단어("보스 불씨").
- 코드 식별자 `ember`: `ember_current`, `ember_max`, `boss_ember`. 7언어 카탈로그 동기화(`feedback_godot_localization_copy_sync`),
  한국어 카피에 엠대시 금지.

## 확정 규칙표 (사용자 승인 9/7)
| 항목 | 값 |
|---|---|
| 플레이어 시작 | `ember_current = ember_max = 10` |
| 최대치 성장 | 짝수 층 **보스** 클리어 시 `ember_max += 1`, 상한 14 |
| 층 보스 클리어 회복 | `+1`(boss 노드만, combat/enraged 제외) |
| 층 보스 불씨 | 1층 5·2층 5·3층 6·4층 6·5층 7·6층 7·7층 7·8층 8·9층 이후 8 고정 |
| 일반 전투 노드(combat) | 1~4층 2, 5층 이후 3 |
| 광폭 노드(enraged) | combat +1 |
| 모닥불 "불로 정화한다" | 기존 `휴식을 한다` 행동을 개명·대체. 1~4층 `+2`, 5층 이후 `+3`(최대치 클램프). 챙기기·수련과 배타 선택 유지. 기존 "다음 전투 기력 풀 게이지" 효과는 **유지**(관제탑 결정, 사용자 거부권) |
| 샘터 | 무변경 |
| 상점 | 불씨 1개 상품, **층당 1개**(고정 별도 슬롯, 프리미엄 슬롯 아님), 가격 = 그 층 상품 최고가의 1.2배(현재 가격표에서 산출해 보고), `ember_current == ember_max` 이면 구매 불가 |
| 내 불씨 0 | 현행 패배 흐름. 기회 보석 컨티뉴 = `ember_current = 3` 으로 재개(보석 소비 규칙·전투 재개 방식은 현행 유지). 보석 0 = 현행 정산 화면(런 종료) |
| 보스 불씨 0 | 현행 스테이지 클리어 흐름 그대로 |
| 듀스·연장전 | 불씨 모드에서는 **없음**. "양쪽 마지막 불씨"(둘 다 1) 상태 플래그만 게시(표현은 Claude) |
| 적용 범위 | **탑 런 전투만**. 온라인(`scripts/network/online_match_*`)·연습 모드·새 런 토큰 없는 F5 직접 진입은 7점제 그대로 |
| A/B 플래그 | `TowerAscentFeatureFlags.is_ember_rules_enabled()`(env `TOWER_ASCENT_EMBER_RULES`, 기본 true). off 면 7점제가 바이트 수준으로 동일하게 동작 |

## 관제탑 확정 소유자 (앵커)
- 판정: `scripts/core/match_score_state.gd` — `WIN_GOAL 7`·`DEUCE_TRIGGER 6`·`DEUCE_GOAL_STEP`·`DEUCE_GOAL_MAX 10`(:13-16), `resolve_deuce_goal :27`,
  `would_score_finish :62`, `is_player_in_danger :84`, `get_win_goal :102`, `_is_match_finished :133`. 파일 머리 주석의 계약 "규칙은 한 벌"을 지킨다.
- 득점 이벤트: `match_score_event_controller.gd`, `round_flow_state.gd`(`begin_serve :128`), `serve_flow_controller.gd`.
- 전투 흐름: `battle_scene_match_flow_driver.gd` — `_resolve_match_defeat :257`(탑이면 `tower_ascent_flow_owner.resolve_defeat`), 승리 연출
  `_try_start_victory_presentation :328`/`_try_start_victory_margin_transform :357`/`_try_start_victory_highlight_or_loot :406`/
  `_try_start_victory_loot_phase :481`, 탑 컨텍스트 `_build_tower_flow_context :572`.
- 패배: `battle_defeat_flow_resolver.gd`(`_show_defeat_continue_screen :26`, `_get_chance_gems_count :117`), `tower_ascent_defeat_resolver.gd`
  (`_is_scoreboard_player_defeat :111-117` 이 `get_win_goal` 로 판정 — 불씨 모드에서 깨진다), `defeat_chance_gems_continue_screen.gd`
  (`_execute_continue_reset :473`), `defeat_settlement_screen.gd`(런 종료 정산).
- 런 상태: `tower_ascent_run_state.gd` — `SNAPSHOT_SCHEMA_VERSION 10`, `_gold/_muhon/_chance_gems(DEFAULT 3)`, `reset :70`, `restore_snapshot :85`,
  `consume_chance_gem :340`. 저장 경계는 `PHASE_MAP_TRANSITION`(전투 중 저장 없음).
- 모닥불: `tower_ascent_rest_node.gd` — `build_actions :59`, `execute_action :128`, `build_presentation_lines :251`, `consume_next_battle_full_gauge :281`,
  문자열 `[휴식을 한다]`/`[모닥불을 챙긴다]`/`이 휴식 노드의 회복을 이미 마쳤습니다`.
- 보상: `tower_ascent_flow_economy_progress.gd` `calculate_victory_margin_reward_amount :103-110`(점수 차 기반, 내 득점 ≤ 상대면 0),
  `stage_clear_result_summary_builder.gd` `calculate_score_rating :38`(margin ≥4→3, ≥2→2), `stage_clear_result_reward_plan_builder.gd`.
- 상점: `tower_ascent_shop_inventory.gd`(`INVENTORY_VERSION v6`, `REGULAR_STOCK_COUNT 5`, `PREMIUM_STOCK_COUNT 1`), `tower_ascent_shop_shelf_builder.gd`.
- 노드 종류: `tower_ascent_map_generator.gd:29 COMBAT_NODE_KINDS ["boss","combat","enraged"]`, `tower_ascent_enraged_policy.gd`,
  도착 컨텍스트 `tower_ascent_flow_map_progress.gd` `is_enraged :488/:737/:1084`. 층별 표는 `tower_ascent_tuning.gd` 에 상수로.
- 플래그 패턴: `tower_ascent_feature_flags.gd`(env 키 + 기본값 + debug override).

## 점수 파생 소비자 전수 이관표 (GRT-054 — 하나도 빠뜨리지 않는다)
불씨 모드에서 "승리 목표 7·듀스" 를 읽는 모든 곳을 아래 의미로 옮긴다. 판정은 `match_score_state` 한 곳이고, 소비자는 **질의 API** 만 쓴다.
| 소비자 | 현재 | 불씨 모드 매핑 |
|---|---|---|
| `match_score_state` | WIN_GOAL/듀스 사다리 | `configure_ember_goal(player_ember, boss_ember)`: 승리 = `player_score >= boss_ember`, 패배 = `boss_score >= player_ember`, 듀스 비활성. 신규 질의 `is_player_defeated()`, `get_loss_goal()`, `is_last_ember_both()`, `is_ember_mode()`. `get_win_goal()` 은 불씨 모드에서 `boss_ember` 반환 |
| `tower_ascent_defeat_resolver._is_scoreboard_player_defeat` | `boss_score >= win_goal` | `score_state.is_player_defeated()` |
| `battle_defeat_flow_resolver`·`defeat_settlement_screen`·`stage_clear_result_reward_plan_builder`·`battle_result_prewarm_frame_coordinator` | win_goal 리터럴/질의 | 질의 API. 리터럴 7 잔존 0 |
| `battle_loading_tips`·`battle_pre_intro_stage_input_router`·`battle_playfield_overlay_drawer` | "7점" 문구·판정 | 불씨 모드 문구 분기(7언어) |
| `scoreboard_state`·`scoreboard_renderer`·`scoreboard_overlay_*`·`scoreboard_top_mini_*`·`stage1_top_mini_scoreboard_scene_drawer`(`player_can_win`) | 목표·듀스·매치포인트 | 목표 = `get_win_goal()`/`get_loss_goal()`, 매치포인트 = 상대 불씨 1 남음, 듀스 표시 = `is_last_ember_both()`. LED 숫자 판은 그대로(사용자 결정) |
| `serve_wait_indicator_renderer`(`DEUCE_ENTRY_* "연장전!"`) | 듀스 진입 배너 | 불씨 모드에서는 Claude 가 "마지막 불씨" 로 재사용. 이 배치는 트리거 플래그만 게시 |
| `ball_intensity.set_stakes(deuce_mode, player_can_win, boss_can_win)` | 듀스 강도 램프 | `deuce_mode = is_last_ember_both()`, `player_can_win = (boss_ember − player_score == 1)`, `boss_can_win = (player_ember − boss_score == 1)` |
| `stage2_boss_rage_coordinator`·`victory_highlight_recorder` | 듀스 플래그 | `is_last_ember_both()` |
| `stage2_boss_skill_state`·`stage7_akamu_state` | 점수로 페이즈/기술 분기 | "남은 보스 불씨 비율" 로 이관(같은 비율에서 전환). 원본 파리티 씰에 설계 결정 기록(GRT-053) |
| `round_flow_state`·`match_score_event_controller` | 종료 판정 | 질의 API. 득점 이벤트에서 `run_state.apply_ember_delta(−1, "round_lost")` 즉시 호출(전투 중 저장 없음이 전제) |
| `tower_ascent_flow_economy_progress`·`stage_clear_result_summary_builder` | 점수 차 보상·등급 | 아래 보상 재설계 |
| `online_match_*` | 7점제 | **무변경**(불씨 모드 진입 불가) |

## 설계 규칙
1. **런 상태**: `ember_current`/`ember_max` 추가, `SNAPSHOT_SCHEMA_VERSION 11`(v10 이하 복원 시 10/10 기본), API `get_ember()`, `get_ember_max()`,
   `apply_ember_delta(delta:int, reason:String) -> Dictionary`(클램프·사유 이력), `raise_ember_max(delta, reason)`(상한 14). 이력은 QA/보고용.
2. **전투 진입**: `_build_tower_flow_context` 가 도착 노드(kind·floor·enraged)로 `TowerAscentTuning.ember_for_node(kind, floor, enraged)` 를 구해
   `score_state.configure_ember_goal(run_state.get_ember(), boss_ember)`. 플래그 off 또는 탑 컨텍스트 없음 → 현행 `reset()` 7점제.
3. **차감 시점**: 보스 득점 확정 프레임에 `−1`. 플레이어 득점은 보스 불씨(전투 로컬)만 줄인다. 보스 불씨는 노드마다 새로 세팅되며 런 상태에 저장하지 않는다.
4. **회복 시점**: 층 보스 클리어 결과 적용(`stage_clear_result_plaza_progress_handler.apply_stage_clear_progress_once` 계열, 1회 보장)에서 `+1`,
   짝수 층이면 `ember_max +1`. 모닥불 `execute_action` 에서 정화 `+2/+3`(층은 런 상태 `_revealed_floor` 또는 노드 floor). 상점 구매 `+1`.
5. **보상 재설계**(코덱스 리뷰 4 반영): `calculate_victory_margin_reward_amount` 불씨 모드 = `base(boss_ember) + bonus`, base 는 노드 보스 불씨 수 비례
   상수(현재 7점 완승 무혼 보상 총량과 맞춤 — 현재 평균값을 실측해 보고), bonus = `max(0, boss_ember − lost_this_battle)` 소액. **이전 전투 손실은 무관**.
   `calculate_score_rating`: `lost_this_battle ≤ 1 → 3`, `≤ boss_ember/2 → 2`, 그 외 1. 스타포인트는 득점당이 아니라 **전투당 목표량** 유지
   (현재 7점 전투 평균을 실측해 같은 총량으로 정규화).
6. **표현용 상태 게시**(Claude 가 `get()` 으로만 읽음): 신규 `scripts/core/ember_run_life_state.gd`(레지스트리 키 `ember_run_life_state`) 필드
   `rules_active:bool`, `player_current/player_max/boss_current/boss_max:int`, `last_event:Dictionary {side:"player"|"boss", from:int, to:int, msec:int, kind:"round"|"heal"|"shop"|"clear"|"continue"}`,
   `last_ember_both:bool`, `battle_started_msec:int`, `presentation_hold_active:bool`(아래 7). 매 프레임 갱신, 할당 0(GRT-003).
   **deps 빌더에 `get_instance("ember_run_life_state")` 를 추가하면 `battle_scene_update_prewarm_plan` 키 목록에도 추가**(9/7 `stutter_b_boot_warmup` 회귀 교훈, GRT-042).
7. **0 도달 홀드 훅**: 승리/패배 흐름 시작 전에 `ember_presentation` 의 `is_final_extinguish_active()` 가 true 면 최대 900ms 대기(`has_method` 게이트,
   GRT-048 인자 수 명시). Claude 착지 전에는 메서드 부재 → 대기 0.
8. 게임플레이 RNG 불변, `main.gd` 무편집, 소유권 이동은 원장·아키텍처에 기록.

## 씰
- 신규 `tests/ember_run_life_rules_smoke.gd`: (a) `player_score == boss_ember` 승리·`boss_score == player_ember` 패배·듀스 없음 (b) 보스 득점마다 −1,
  플레이어 득점은 런 상태 불변 (c) 두 전투 연속 캐리오버 (d) 스냅샷 v11 왕복 + v10 복원 기본 10/10 (e) 층 보스 +1, 짝수 층 max +1, 상한 14, combat 노드는
  회복 없음 (f) 모닥불 정화 층대별 +2/+3·클램프·배타·풀 게이지 유지·개명 문자열 7언어 (g) 상점 층당 1·가격·최대치 구매 불가 (h) 보상 base+bonus·등급·
  이전 전투 손실 무관·스타포인트 전투당 총량 (i) 기회 보석 컨티뉴 = 3 (j) 플래그 off → `match_score_state_ladder_smoke` 등 기존 씰 무변경 통과 + 온라인
  무변경 (k) `ball_intensity` stakes·stage2/stage7 페이즈 매핑 (l) 프리웜 키 == deps 빌더 요청(`stutter_b_boot_warmup_smoke` 통과) (m) 홀드 훅 부재 시 대기 0.
  역방향: 차감 제거 → (b)(c) RED, 판정 이관 누락(리터럴 7 복원) → (a) RED.
- 기존 씰 갱신: 7 리터럴을 단언하는 씰은 플래그 off 픽스처로 유지하고 불씨 레그를 추가. `deuce_entry_announcement_smoke` 는 불씨 모드 비발동 레그 추가.
- 실제 입력 리더 경로(`BattleSceneInputController` → 커맨드 버퍼, GRT-050) 관통 레그 1개. CI/pre-push 등재(락스텝, 현재 434).

## QA
- 생산 QA 도구 `tools/ember_run_life_production_qa.gd` + ps1(AllowDuringPlay·BelowNormal·고유 로그): 실제 MainScene 탑 런으로 (1) 1층 combat 노드
  (보스 불씨 2) → 캐리오버 → 층 보스(5) 클리어 +1 (2) 모닥불 정화 (3) 상점 구매 (4) 불씨 0 → 기회 보석 컨티뉴 3 (5) 플래그 off 7점제 회귀. 캡처 5장(Vulkan 2020×1246)
  + 런 상태 이력 JSON.
- 표준 게이트 전체: 접촉 .gd 경고 스캔, headless load, diff --check, 하네스 검증기(원장·아키텍처 갱신 시).

## 범위 밖
불씨 아이콘·라운드 종료 연출·마지막 불씨 배너·지도 표시·정산 요약 줄(Claude 배치 2), 효과음, 불씨 퍽/아이템(부활·무효화·흡수), 초월 난도 연동,
보스 하트 수치 밸런스 재조정(첫 검증 뒤).

## 보고
규칙별 씰 라인, 이관표 각 행의 파일:라인, 보상 정규화 실측표(현재 7점 전투 평균 vs 신규), 상점 가격 산출, 캡처 5장, 브랜치 tip SHA·접촉 경로.
