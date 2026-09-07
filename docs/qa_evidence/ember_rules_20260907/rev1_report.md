# 불씨 배치 1 rev1 — 통합 결함 수정 후보

2026-09-07. 브랜치 `codex/ember-run-life-rules-20260907`.
최초 후보 `c14b40e3686b243e595cfd546146485636604df9` 위에 현재 HEAD
`486f737deca23030865ed2d56ba151b730619efc`를 병합했다. 런타임 차이는 C rev1
`60f54f491`의 첫 지도 자동 진입이며 충돌 없이 병합됐다. 본 트리 편집·착지·푸시는
하지 않았다. 착지 순서는 관제탑이 결정한다.

검증 중 본 트리는 `b1aa3b84adf9f7c56a4bc9774245d0277c465b70`까지 이동했다
(R1 2단계/도구 착지 및 후속 지시문). 이 추가 drift는 병합하지 않았으며 이 보고의
검증 기준은 위 `486f737de` 병합 상태다. 최신 R1과의 착지 대조는 관제탑에 남긴다.

## 수정과 정·역 씰

| 항목 | 정방향 씰 | 제거/오염 역검증 |
|---|---|---|
| 승리 하이라이트 페이크 | [replay:86](../../../godot/tests/victory_highlight_replay_smoke.gd#L86)의 `is_match_won`, 실제 하이라이트 종료→loot 실패→result 실패→reset | 메서드 이름을 임시 변경하면 `_try_start_victory_loot_phase:494`의 Nonexistent function과 씰 실패 |
| C rev1 세로 슬라이스 페이크 | [vertical:121](../../../godot/tests/tower_ascent_vertical_slice_smoke.gd#L121)의 goal/query, 첫 전투 자동 진입·저장 복원·한 사이클 | query 제거 시 실제 match-flow 호출 오류와 씰 실패 |
| 전수 감사의 추가 누락 | [frame product:154](../../../godot/tests/victory_highlight_frame_product_smoke.gd#L154), [F9:26](../../../godot/tests/battle_pre_intro_stage_input_router_owner_smoke.gd#L26) | query/getter 제거 시 각 씰 실패. 4개 페이크 역검증 묶음 `PASS=0 FAIL=4 TOTAL=4`, wrapper exit 1 |
| 경제 export 계약 | [run state:28](../../../godot/tests/tower_ascent_run_state_smoke.gd#L28), [허용 키:48](../../../godot/tests/tower_ascent_run_state_smoke.gd#L48) | 임의 `rev1_currency`와 잘못된 최대치 6을 export하면 기본값/키 개수/허용 목록 단언 모두 실패, wrapper exit 1 |
| 전체 드로우 빌더 | [ember seal:141](../../../godot/tests/ember_run_life_rules_smoke.gd#L141): 실제 builder 반환에 active ember owner 존재 및 동일 객체 | 전체 빌더의 키만 제거하면 해당 두 단언 실패, wrapper exit 1 |
| 선택 드로우 빌더 | [ember seal:154](../../../godot/tests/ember_run_life_rules_smoke.gd#L154): 7단계×5캐릭터 35경로 | common 빌더의 키만 제거하면 35경로의 비null/동일 객체 및 요청 횟수 실패, wrapper exit 1 |
| 프리웜 키 동등 | [ember seal:156](../../../godot/tests/ember_run_life_rules_smoke.gd#L156), `stutter_b_boot_warmup_smoke: ok` | 기존 match 목록에서 ember 키만 제거하면 35경로의 draw/prewarm 동등 단언 실패, wrapper exit 1 |

모든 역검증은 좁은 apply_patch 토글 후 원복했다. 원복된 최종 소스로 관련 6씰
`PASS=6 FAIL=0 TOTAL=6`, wrapper exit 0을 다시 확인했다. 생산 match-flow의
무조건 호출은 보존했으며 `has_method`로 결함을 숨기지 않았다.

[페이크 전수 목록](rev1_fake_inventory.md)은 63개(기존 MutableScoreboard 포함)이다.
이는 정적 호출 경로 감사이며 63개 전체 실행 인증은 아니다. F9는 7점/3점 목표를
각각 실행하고 holder와 registry가 같은 점수 페이크를 보도록 고쳤다.

경제 씰은 금화/무혼/보석/기도의 정확 등식을 유지한다. 불씨 모드 OFF에서는 입력
보석 2, ON에서는 기존 규칙대로 0을 단언한다. 불씨 7/7, 빈 이력, 구매 횟수 0,
intro false를 명시한다. `ember_gameplay_floor`는 횟수가 아닌 1부터 시작하는
현재 층이므로 기존 생산 기본값 **1**을 단언한다. 세로 슬라이스의 별도 snapshot
정확 등식에도 불씨 9키를 추가했다. 해당 기존 보석 보상 fixture는 OFF로 고정한다.

## 배치 2·프리웜·병합 경계

`battle_draw_scene_context`의 full/common 두 빌더가 같은 registry projection을
전달한다. 이 기준에는 별도의 draw 전용 키 목록이 없고 ember는 이미
`MATCH_STATE_PREWARM_KEYS`에 1회 포함돼 있다. 실제 prewarm driver의
`_prewarm_match_flow_context_step`가 그 목록을 순회해 인스턴스를 생성한다.
effects builder는 ember를 요청하지 않으므로 효과 키 목록에 불필요한 항목을
추가하지 않았다. 실제 MainScene 부트 완료 직후에도 캐시 존재를 확인했다.

정산 이력 API는 런 소유자의 `tower_ascent_run_state.get_ember_history()`이다.
최종 소멸 홀드 상한 900ms는 유지한다. 배치 2의 880ms 연출 코드는 이 브랜치에
합치지 않았다. 로딩 팁·카메오의 추가 인자를 `tip_options: Dictionary` 하나로
정리했으며, 기존 grip 인자와 런타임 소유권은 유지했다.

C rev1 병합 후 stage transition step 2의 **reset→configure_ember_battle** 순서를
대조했다. 해당 match-event 파일은 최초 후보와 동일하며 실제 도착→다음 전투
carry 설치 씰도 통과했다. `handle_round_restart`와 `_get_match_flow_deps`의
정규화 본문 해시는 최초 기준과 각각 동일하다:

- `e91ca57de80c643a9b735b55be6dc367b8bf4485925f31dbaf996eecb606a892`
- `187f6deef259f7edd90e0edd14d7d43b8cb720ad4fce55892c36d56cc00d85f0`

## 검증 범위

- 관련 고유 씰 13종 GREEN. 18개 접촉 `.gd` 경고 0, headless load wrapper exit 0,
  graceful shutdown terminal 확인. 하네스 검증 및 diff check 통과.
- C rev1 씰: `route_aim_before_first_combat=0`, `entry_node_is_first_combat=true`,
  저장 경계 title/title_closed 모두 첫 전투 1회 도착, 제목/route aim 재생 없음.
- CI/pre-push 기존 436개 목록 동등. nightly 전체 완료를 주장하지 않는다.
- 실제 Vulkan 2020×1246 QA: 33검사 GREEN, 6개 캡처. boot 캐시 및 full/common의
  동일한 live projection 확인을 포함한다. 3:4 승리·보상 구매·경로·정화·상점·패배 경로 재실행.
- `stutter_f` 반복 서브 30초와 clear 모드 모두 `STUTTER_F_PROBE_OK exit=0`.
  반복 서브는 펄스 84회/진단 rearm 1회, clear는 목표 4점에서 4:0 승리로 종료했다.
  동시 프로세스가 있는 진단이므로 `performance_accepted=false`.
- 최초 후보와 같이 점수판 큰 숫자/승리 초상 공백, 임시 원형 불씨 아이콘이 캡처에
  남아 있다. 배치 2 미통합 상태이며 최종 아트 승인 또는 전체 비주얼 완료 증거는 아니다.
- 종료 시 샘터 host를 미리 detach하는 기존 진단 정리 경계 유지.
  `production_shutdown_certified=false`; 기존 ObjectDB 경고를 종료 수리로 주장하지 않는다.

지시문에서 확인한 선재 RED 두 건(`tower_ascent_rest_node_smoke`,
`tower_reward_pick_upgrade_rework_smoke`)은 별도 실행 로그로 기록하며 수정하지 않는다.
rev1 재실행은 wrapper exit 1, `PASS=0 FAIL=2 TOTAL=2`; 오류 목록 40개/3개가
최초 기준 트리 로그와 각각 정확히 같음을 기계 대조했다.
기준 재현 근거는 관제탑 handoff와 최초 후보 receipt의 기준 트리 비교를 따른다.

## 접촉 경로와 증거

직접 rev1 수정한 `.gd`는 다음 12개다. C rev1에서 병합된 런타임/씬 씰/QA를 포함한
전체 19개 source 경로와 검증 시점 byte SHA-256은 [rev1 receipt](rev1_receipt.json)에 있다.

```text
godot/scripts/core/battle_draw_scene_context.gd
godot/scripts/core/battle_loading_screen_renderer.gd
godot/scripts/core/battle_loading_stained_glass_host.gd
godot/scripts/core/battle_loading_tips.gd
godot/scripts/core/loading_cameo_catalog.gd
godot/tests/battle_pre_intro_stage_input_router_owner_smoke.gd
godot/tests/ember_run_life_rules_smoke.gd
godot/tests/tower_ascent_run_state_smoke.gd
godot/tests/tower_ascent_vertical_slice_smoke.gd
godot/tests/victory_highlight_frame_product_smoke.gd
godot/tests/victory_highlight_replay_smoke.gd
godot/tools/ember_run_life_production_qa.gd
```

추가 문서는 이 보고/전수 목록/receipt, 최초 README의 최신 보고 링크,
architecture/ownership의 드로우 배선 기록이다. 신규 `.gd`는 만들지 않았으며 기존
후보의 신규 `.gd`에도 `.uid` 형제가 존재한다. 본 트리 WIP의 나머지 네 파일 충돌은
관제탑 착지 소유로 유지한다. rev1 tip SHA는 최종 회신의 커밋을 따른다.
