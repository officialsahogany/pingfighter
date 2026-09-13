# 배치 1 불씨 규칙 — 격리 후보

최신 검수는 [rev2 저장·페이즈·R1 보고](rev2_report.md)를 따른다. 결함 1~3의
이전 증거는 [rev1 통합 수정 보고](rev1_report.md)에 보존했다. 아래 최초 후보의
기록과 달리 R1 기준 `b1aa3b84a`는 병합됐으며, 착지 순서는 관제탑이 결정한다.

브랜치 `codex/ember-run-life-rules-20260907`, 기준
`1bf183cbced0a47358cff82b3cf46c2e36f8a9e9`.
작업 트리 `D:/codex_tmp/bosspong_ember_rules_20260907`.
착지는 **F 수정5·R1 뒤**이며 이 후보는 본 트리에 통합하거나 푸시하지 않는다.
`handle_round_restart`, `_get_match_flow_deps`, `scenes/main.gd`, 온라인 모듈은 무편집이다.

## 소유권과 규칙

| 계약 | 정본 |
|---|---|
| 서로 다른 승리/패배 목표, 듀스 없음, 3:4 확정 승리 | `core/match_score_state.gd` |
| 확정 실점 -1, 취소/부활 판정 뒤에 한 번만 차감 | `core/match_score_event_controller.gd` |
| 7/7 시작, 상한12, 현재치 캐리오버, schema11/v10 이행 | `tower_ascent/tower_ascent_run_state.gd` |
| 표시 투영, 고정 진입 최대치, 900ms 선택적 소멸 대기 | `core/ember_run_life_state.gd` |
| 실제 도착층 +2, 같은 층 중복 없음 | `tower_ascent_flow_ending_progress._complete_map_transition` |
| 정화 +2/+3, 기존 다음 전투 기력 및 행동 배타 유지 | `tower_ascent_rest_node.gd` |
| 별도 RNG의 경로 픽업 30%, 최대1개, 가득 차면 제외 | `tower_ascent_route_pickup_state.gd` |
| 정규 별도 상품 1,000금화, 층당1개, v7 재고 이행 | `tower_ascent_shop_inventory.gd`, flow 경제 소유자 |
| 승자의 여유 최종 노출25%, 무혼2, 최대치만+1 | `tower_reward_pick_offer_builder.gd`, flow 구매 트랜잭션 |
| 동일 전투 리롤 후 중복 차단, 런5회, 상한12 | run의 구매 이력과 전투 resolution ID |
| 실점/진입 최대치 보너스 5/4/3/2/1, 별점3/2/1 | Ember 투영, 결과 요약 소유자 |
| 7언어 명칭·안내, 첫 전투 안내 저장 | `ember_localization.gd`, run/로딩 팁 |

불씨 후보는 일반 카드 경쟁 전에 자리를 확보한다. 새 무공 필수 자리를
보존하며 비전·최상위·불씨가 모두 나온 판에서는 새로고침 카드가 양보한다.
탐지경 추가 카드 표시를 덮어쓰지 않는다. 현재치 회복은 최대치 카드 효과에 포함되지 않는다.
부적의 취소된 치명타에는 차감이 없고, 보스 재시작 시 이미 확정된 실점과 런 잔량은 보존한다.

## F 프로브 씰

`stutter_f_ember_rules_fixture`는 테스트 전용이다. `--ember-rules`가 지정된
프로브에서만 Tower 불씨 목표를 설치하며, 반복 서브는 실제 승리/패배 목표
직전 또는 기존3점 경계 중 먼저 도달한 때에 재준비한다. 진단에서 지운 실점만
런에 되돌린다. steady와 clear의 준비 루프가 같은 경계 함수를 사용한다.
새 fixture 준비는 측정 시작/샘플 초기화 전에 수행한다.

실행 재개 명령(먼저 레인 가드 확인):

```powershell
$godot = 'C:/Users/woduq/Downloads/Godot_v4.6.2-stable_win64.exe/Godot_v4.6.2-stable_win64_console.exe'
./godot/tools/run_stutter_f_probe.ps1 -GodotExe $godot -Probe battle -ProbeArguments @('--mode=steady','--stage=1','--seconds=30','--ember-rules')
./godot/tools/run_stutter_f_probe.ps1 -GodotExe $godot -Probe battle -ProbeArguments @('--mode=clear','--stage=1','--seconds=1','--ember-rules','--diagnose-clear')
./godot/tools/run_ember_run_life_production_qa.ps1
```

단독 성능 인과 측정에는 추가로 `-RequireExclusive`가 필요하다. 기능 수집과
성능 인증을 구분하며, 사용자 F5 체감 판 중에는 측정 창을 열지 않는다.
QA 래퍼는 기존 F 래퍼의 AllowDuringPlay, BelowNormal 검증, 고유 로그/사용자
데이터, 레인 가드, 호출자 우선순위 복구를 사용한다.

## GRT-053 — 보스 페이즈 환산

기존 임계값 `T/7`을 보스 손실 비율로 유지한다. 투영은
`floor(7 * player_score / boss_ember)`이며 최초 임계점은
`ceil(T * boss_ember / 7)`이다. 타이밍·배율 재튜닝은 하지 않았다.
별표는 종료 득점과 겹쳐 종료 전 발동 기회가 없는 임계점이다.

| 보스 불씨 | 기존3 임계 | 기존4 임계 | 기존6 임계 | 기존7 임계 | 종료 우선 / 예약 허용 |
|---:|---:|---:|---:|---:|---|
| 2 | 1 | 2* | 2* | 2* | 종료 우선 / 1점까지만 |
| 3 | 2 | 2 | 3* | 3* | 종료 우선 / 2점까지만 |
| 4 | 2 | 3 | 4* | 4* | 종료 우선 / 3점까지만 |
| 5 | 3 | 3 | 5* | 5* | 종료 우선 / 4점까지만 |
| 6 | 3 | 4 | 6* | 6* | 종료 우선 / 5점까지만 |
| 7 | 3 | 4 | 6 | 7* | 종료 우선 / 6점까지만 |

- 쿠로미 각성·폰크 맵 파괴(3) → 물대포/아라크네·두더지(4), 수정 방패(4),
  아카무 각성(4) → 폰크 환영(6) 순서의 임계는 역전되지 않는다.
- 2불씨에서는 4/6/7이 마지막 점수에서 겹친다. 3·5불씨는 3/4 단계가 겹친다.
  **rev1 보강 정책: 불씨 전투 종료가 우선이며 종료 득점에서는 새 페이즈 예약·실행 금지.**
  `MatchScoreState.boss_phase_trigger_score()`는 종료된 불씨 전투에 -1을 반환한다.
  환산값 자체는 유지하며 점수 이벤트와 effects 문맥 모두 같은 종료 질의를 소비한다.
- 청린귀 위기/듀스 계열은 별도로 `last_ember_both`를 소비한다.
  기존 듀스 진입 안내 큐는 불씨 모드에서 발행하지 않는다.
- 전체 보스별 실제 애니메이션 검증 여부는 아래 게이트 결과와 구분한다.

| 보스/소비자 | 기존 임계 | 2불씨 종료 전 기회 | 종료 우선 / 신규 예약 허용 | 종료·다음 전투 정리 |
|---|---:|---|---|---|
| 청린귀 물대포·압박 | 4/7 | 없음 | 우선 / 불허 | 종료 문맥에서 unlock false·압박 0 |
| 아라크네 분노 | 4 | 없음 | 우선 / 불허 | 종료 score에서 rage_pending 제거, 다음 전투 reset |
| 두더지 친구들 | 4 | 없음 | 우선 / 불허 | 종료 score에서 pending 제거·친구 정지, 다음 전투 reset |
| 쿠로미·앨리스·테디 각성 | 3 | 첫 득점 | 우선 / 불허 | 종료 score/update에서 각성·파편 초기화, 강제 각성 재진입 차단 |
| 폰크 맵 파괴 | 3 | 첫 득점 | 우선 / 불허 | 미소비 destruction_pending 취소 |
| 폰크 환영 | 6 | 없음 | 우선 / 불허 | 종료에서 FX/audio 정리 후 illusion reset |
| 테트리서 수정 방패 | 4 | 없음 | 우선 / 불허 | 종료 effects 문맥에서 pending·블록 reset |
| 아카무 각성 | 4 | 없음 | 우선 / 불허 | score/effects에서 trigger·intro 취소, 다음 전투 reset |
| 미노타우로스 | 4(미사용 scaffold) | 실제 각성 미구현 | 우선 / 불허 | 비활성 scaffold의 trigger/intro도 방어, 신규 기술 추가 없음 |

수치 재튜닝과 신규 단계 추가는 계속 보류한다. 상세 보강 검증은
[rev2 보고](rev2_report.md)를 따른다.

### 2026-09-13 개정 — 비종료 반올림·6 캡·마지막 불씨 = 6 (퐁크 몽환포영 영구 잠김 후속)

위 floor 표는 임계 6이 불씨 2~6에서, 임계 4가 2불씨에서 승리 전에 닿지 않아 보스 페이즈가
조용히 사라지는 결함이 있었다(퐁크 몽환포영 사고, `a1e249c0e`). 투영을
`6 (득점 = 불씨-1)` / `min(6, roundi(7·득점/불씨)) (그 외 비종료)` / `7 (종료)` 로 바꿨다.
임계 7(청린귀 고압 티어)은 종료 득점 전용이라 `last_ember_both`가 대신 연다 — 단 이 티어는
`get_pressure_snapshot().level` 진단값에만 실리며 낙석 수·쿨다운 동작 소비자가 없다(7점제도 동일). 최초 발동 득점:

| 보스 불씨 | 임계 3 | 임계 4 | 임계 6 |
|---:|---:|---:|---:|
| 2 | 1 | 1 | 1 |
| 3 | 2 | 2 | 2 |
| 4 | 2 | 2 | 3 |
| 5 | 2 | 3 | 4 |
| 6 | 3 | 3 | 5 |
| 7 | 3 | 4 | 6 |
| 8 | 3 | 4 | 7 |

종료 우선·예약 불허 정책은 그대로다. 씰 = `ember_run_life_rules_smoke` "n phase" 계열(표 값 그대로),
stage2 last-ember 고압 티어(진단값), ponk illusion 항목.

## 검증 기록

헤드리스 로드는 `graceful headless shutdown complete`와 wrapper exit 0,
하네스는 `agent harness verification: ok`와 exit 0을 확인했다.
CI/pre-push의 집중 목록은 각각 436개로 차이 0이며 신규 불씨 씰을 포함한다.
최종 접촉 경고 및 회귀 결과는 `receipt.json`에 기록한다. 전체 nightly는 실행하지 않았다.

최종 경고 범위는 92개 GDScript다(91개 전수 통과 뒤 변경/추가한 테스트2개 재검사).
집중 회귀의 최종 고유 항목은 31개 중 통과28, 기준에서도 재현되는 실패3,
레인 차단 미실행0이다. 아래 별도 score-event timeout은 이31개 집계 밖이다.
추가 회귀 중 `tower_reward_pick_upgrade_rework_smoke`, `tower_ascent_rest_node_smoke`,
`stage_clear_result_summary_builder_smoke`의 실패는 후보와 기준 커밋에서 같은
단언으로 재현됐다. 기준 소스는 `git archive 1bf183cbc`로 별도
`D:/codex_tmp/bosspong_ember_baseline_20260907`에 펼치고, 바뀌지 않은 자산과
호환 임포트 캐시를 복사했다. 소스 수정·임포터 실행은 하지 않았다.
원본의 `match_score_event_controller_smoke`도 기준 소스에서 30초 timeout으로
재현됐다(후보의 선행 실행은 lingpet score_results[0] 접근 오류 뒤 timeout).
이 네 기존 게이트는 GREEN으로 계산하지 않는다.

F9 테스트 대역 `victory_highlight_replay_smoke.FakeScoreState`에는 새 소비자와 같은
`get_win_goal()` 계약을 보완했다. 최종 `ember_run_life_rules_smoke`와
`stutter_f_victory_start_smoke`는 `PASS=2 FAIL=0 TOTAL=2`, wrapper exit0으로 복원했다.

역방향은 각각 별도의 wrapper에서 `PASS=0 FAIL=1 TOTAL=1`, exit 1을 확인한 뒤 원복했다.

| 제거한 장치 | 실제 실패 단언 | 로그 |
|---|---|---|
| 확정 실점 차감 -1을 0으로 변경 | accepted loss, 두 전투 carry, 다음 전투 목표 | `.godot/ember_red_debit.txt` |
| 보상 진입의 질의를 `player_points <= boss_points`로 복원 | `production 3:4 victory enters reward cards` | `.godot/ember_red_comparison.txt` |
| 층 진행값+지급 이력 중복 가드 제거 | same floor no repeat, restore no repeat, restored arrival cannot pay twice | `.godot/ember_red_floor.txt` |

층 중복 방지는 이력과 단조 증가 층 값의 두 방어를 사용한다. 둘을 제거한 RED와
직접적인 저장 이력 필드 단언을 함께 둔다. 이력 필드 하나만 빠졌다고 곧바로
중복 지급된다고 주장하지 않는다.

### 실제 MainScene 및 F 프로브

최종 QA `stutter_f_probe_ember_rules_23708_20260907043654554`는 30개 확인,
실패 0, Vulkan 2020×1246 캡처 6장, 엔진 exit 0/serious 0,
`stutter_f_ember_rules_perf_probe: ok` 및 `STUTTER_F_PROBE_OK`를 확인했다.
캡처는 `godot/.godot/codex_captures/<run>/01_score_3_4.png`부터
`06_defeat.png`까지이며 `battle.json`에 런 이력과 경제 값을 보존했다.

| 프로브 | 실제 결과 | 보관 run |
|---|---|---|
| steady 30초 `--ember-rules` | 목표4/손실목표7, 서브9회, 목표 직전 재준비1회, wrapper exit0 | `stutter_f_probe_battle_23708_20260907043743840` |
| clear `--ember-rules --diagnose-clear` | 4득점 확정 승리, 실제 하이라이트 진입, wrapper exit0 | `stutter_f_probe_battle_23708_20260907043851075` |

두 F 실행 모두 `STUTTER_F_PROBE_OK`, 엔진 exit0/serious0이다. 편집기 및
별도 headless 프로세스와 함께 실행하여 companion3/contaminated=true이므로
성능 인과·사용자 F5 체감·전체 보스 애니메이션의 인증은 아니다.

첫 QA들에서 드러난 기준 버전의 샘터 의식 호스트 종료 오류는 규칙 소유자를
바꾸어 해결하지 않았다. 측정과 캡처를 모두 닫은 뒤 테스트 fixture가 샘터
호스트를 정상 부모에서 먼저 detach한다. `retirement.json`의
`spring_host_pre_detached=true`, `production_shutdown_certified=false`가 이를 표시한다.
원래 게임 종료 경로의 이 결함은 별도 후속 대상이다. 점수판 초상/먹 숫자의
미표시와 카드·상품의 임시 원 아이콘 등 표현 상태도 배치2 검증과 분리한다.

생성 캐시·원본 로그·캡처는 작업 트리의 `.godot` 아래에 보관하고 커밋하지 않는다.
최종 증거의 경로와 SHA-256은 `receipt.json`으로 고정한다.

QA의 무혼 표는 같은 MainScene 소유자/빌드의 점수·경로 접촉을 고정한 구간 재생이다.
전투 오브젝트 타격이 없는 fixture의 별 무혼은0으로 기록한다. 실제 장시간 플레이
총량이나 밸런스 유지 판정을 대신하지 않는다. 별도7점제 접촉 재생의 보너스/경로/카드
지출과 불씨제의 값을 result JSON에 분리한다.

| 동일 시드1 경로 접촉 재생 | 클리어 보너스 | 전투 별 | 경로 무혼 | 카드 지출 | 구간 순증 |
|---|---:|---:|---:|---:|---:|
| 7점제, 7:4 | 3 | 0 | 4 | 0 | 7 |
| 불씨제, 3:4 | 2 | 0 | 4 | 2 | 4 |

### 씰 및 소비자 위치

- `godot/tests/ember_run_life_rules_smoke.gd`: `_test_score_and_carry` a/b/c/k,
  `_test_save_heal_economy` d/e/g/i/j/l, `_test_nodes_pickups` f/h 및 기존 지도 RNG 불변,
  `_test_offer_exposure` j(257/1000), 픽업 h(306/1000), `_test_capacity_rollback` 지급 뒤 비용 실패 복원.
- `_test_cancel_deuce_stakes`: 실제6:6 불씨 듀스 비발동, 취소/부활 비차감,
  ball stakes 생산 deps 경로. `_test_production_phase_and_copy`: 폰크 맵/아카무/청린귀
  생산 상태 소비와 정화 선택지·점수판 안내 7언어.
- `_test_production_reward_input`: 3:4 카드 → 실제 `BattleSceneInputController`
  Space → 경로 → 확정 도착 → 실제 전환 work-step2 → 다음 전투 목표,
  경로/전투 경계 snapshot의 현재치·최대치·층 이력·카드 이력.
- 종료 질의 소비: `battle_scene_match_flow_driver.gd:226,385,494`,
  `victory_loot_phase_state.gd:161`, `stage_clear_result_show_state_data.gd:21`,
  `tower_ascent_defeat_resolver.gd:133`, `battle_defeat_flow_resolver.gd:104`,
  `battle_result_prewarm_frame_coordinator`, `battle_playfield_ball_drawer`,
  `battle_draw_actor_result_context`, `defeat_settlement_screen.gd:194`.
- UI/보상: `scoreboard_state`의 정본 점수 규칙 위임, `scoreboard_overlay_renderer`,
  footer/top-mini/stage1-mini, `battle_loading_tips`, loading renderer/cameo,
  `battle_pre_intro_stage_input_router`, `stage_clear_result_summary_builder`.
  `stage_clear_result_reward_plan_builder`의 Tower 상자1개 분기는 기존 그대로다.
- `stutter_b_boot_warmup_smoke` 통과. `ember_run_life_state`는 레지스트리와
  `MATCH_STATE_PREWARM_KEYS`에 등재했다.
- 지시문 이름 `deuce_entry_announcement_smoke`와 `match_score_state_ladder_smoke`는
  기준 커밋에 없다. 실제6:6 비발동과 기존7점/듀스8·9·10 계약을 신규 씰에 두었다.

### F5-1 회신 및 착지 제한

`battle_scene_match_flow_driver.gd` 접촉은 승자 질의3헝크(3추가/3삭제)다.
`handle_round_restart`와 `_get_match_flow_deps`는 기준 버전과 함수 본문 SHA-256이 같다.
목표 설치는 `battle_scene_match_event_driver.gd:350`의 기존 전환 reset 다음에
`tower_ascent_flow_economy_progress.configure_ember_battle`을 호출한다.
F 수정5·R1 착지 뒤 이 reset 순서와 겹치는 승리 후처리 헝크를 다시 대조해야 한다.
메인 HEAD가 작업 중 `e416c0dcb`로 이동했지만 후보 기준은 `1bf183cbc`를 유지했다.
통합·리베이스·푸시는 수행하지 않았다.
