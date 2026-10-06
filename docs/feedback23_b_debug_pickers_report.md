# FB23-B — F7 / F5 디버그 피커

기준: `b13911a97fb20f962f0ef096c914c9474fbeb0ef`.
격리 브랜치: `codex/fb23-b-debug-pickers-20260906`.
작업트리: `D:/codex_tmp/bosspong_fb23_b_b13911a97`.
착지는 관제탑 담당.

## B1 구현

- F7은 액티브/패시브 각각 최대 2개를 체크한다. Q/E, Z/X는 커서만
  이동하며 Space 또는 클릭으로 토글한다. 체크 순서가 슬롯 순서다.
  R/F, V/C와 각 행의 ±는 해당 스킬의 독립 레벨을 바꾼다.
- 기존 `debug_grant_and_activate_pet()`의 12인자를 모두 전달한다.
  비어 있는 슬롯의 레벨은 0이다. 모든 체크를 해제한 명시적 빈 로드아웃과
  레벨 인자를 생략한 기존 디버그 호출의 "현재 로드아웃 유지"를 구별한다.
- 두 번째 액티브 해금은 `LingpetCurrentProfile.debug_second_active_unlocked`
  메모리 필드로만 처리한다. 강화 보상의 `second_active_unlocked`는 쓰지 않는다.
- 공개 스냅샷이 빌린 기본 스킬 사전을 캐시 무효화가 비우던 문제도 수정했다.
  캐시 참조를 새 사전으로 교체하여 첫 패시브 ID/레벨이 사라지지 않게 한다.
- 이동속도, 방어율/출현율은 기존 런타임 API를 재사용한다. 기력획득량은
  실제 프로필 stat read, 생명력은 실제 duration pool owner에 적용한다.
  기력 40–120(step 2), 생명력 100–200(step 5)은 샘터 offer builder의 정본
  상수를 참조한다. 생명력 경계는 duration state 정본과 공유한다.
- 생명력 디버그 적용 중에는 별도 duration state가 drain/resummon/HUD를
  처리하고 저장 export는 보관한 원래 duration state를 사용한다.
  새 디버그 필드는 직렬화하지 않는다. F7 재적용과 런타임 리셋은 오버라이드를
  해제한다. 창을 다시 열면 네 슬라이더 모두 "기본"에서 시작한다.
- 2026-10-06 수정: 위 "런타임 리셋"이 수호령 `reset_round` 에 걸려 있었는데, 이 함수는 득점·서브 시작마다
  돌아서 F7 값이 첫 득점에서 사라졌다(사용자 "f7 수호령 디버그키에서 방어율 100%로 수정했는데
  적용이제대로 안되고있는거같음"). 이제 해제는 F7 재적용(기본 = -1)과 `reset_for_tests` 만 한다. 생명력은
  새 판·저장 불러오기에서도 풀린다. 창을 열면 네 슬라이더가 지금 걸린 값에서 시작한다
  (`battle_debug_menu_switcher` → `sync_stat_overrides_from_runtime`). 씰 `lingpet_debug_override_lifetime_smoke`.
- 15마리 그리드를 5열로 배치하고 두 스킬 열과 적용 버튼을 아래에 유지한다.

## B2 구현과 경계

- F5 전투/NPC 탭은 Tab 또는 ←/→로 전환하며 마지막 탭을 세션에서 기억한다.
  전투 탭의 층/보스 로스터와 진입 ID는 기존 경로를 사용한다.
- `stage_debug_npc_model.gd`는 `EVENT_REGISTRY`,
  `GENERATED_NONCOMBAT_NODE_KINDS`, 노드 모달 로컬라이제이션에서 목록을 만든다.
  당시 물음표 그룹(휴식/태극노인 및 현재 제거된 대사 이벤트)과 기타 수련장/파계승을 포함한다.
- `tower_ascent_debug_node_progress.gd`가 공개 `debug_open_npc_node()`를
  소유한다. 런이 없으면 기존 준비 함수로 그래프를 만들되 디버그 진입이
  생성한 가짜 승리 보상 대기 기록은 제거한다.
- 새 그래프는 현재 선택 시드를 명시적으로 전달해 준비한다. NPC 미리보기는
  전투 승리가 아니므로 현재 전투 보스와 생성 지도 첫 보스의 일치를 요구하지
  않는다. 실제 포도대장 전투에서 첫 보스가 다른 지도를 준비할 때 거부되던
  Vulkan RED를 재현하고 수정했다. 현재 전투 보스 값은 바꾸지 않는다.
- 합성 노드는 lookup override에서만 제공한다. 그래프에 삽입하지 않고,
  지정한 물음표 이벤트를 pool draw 없이 해석한다. 실제 `_complete_map_transition()`
  → `_open_node_modal()`과 배경 프리웜/retain, 노드 BGM 훅을 사용한다.
- 진입 전 진행 상태와 저장 스냅샷을 보관하고 경제 run state를 복제한다.
  진입 직후 `gameplay_rng_state`와 `route_history`를 원래 값으로 복원한다.
  모달 동안 persistable export는 원래 스냅샷을 반환한다.
- `end_work`는 원래 진행 상태를 복원한 뒤 일반 `_enter_route_aim()`으로
  지도에 복귀한다. 다른 디버그 메뉴가 강제로 플로를 종료해도 임시 상태를
  복원한다. F5 전투 탭에서 진입할 때는 `debug_close_npc_node()`로 임시
  모달과 배경/BGM을 먼저 정리하고 전투 리셋을 진행한다.
  NPC 내부의 모든 구매/전투/보상 선택 결과까지 격리하는 범용
  샌드박스는 이번 진입·복귀 검증의 범위가 아니다.

## 검증 기록

측정 잠금은 해제될 때까지 대기했으며 2026-09-07 00:50 KST 이후 실행했다.
로그 디렉터리: `D:/tmp/fb23_b_debug_pickers`.

- 소스/import 설정 일치 캐시: 2,370 / 2,370, 복사 artifact 2,653.
- 새 GDScript 5개 UID sidecar를 windowed editor seed로 생성했다.
  이후 작업과 무관한 대형 원본 시트 재임포트가 계속되어 소유한 임포터만
  종료했다(`uid_seed_01.log`, native exit -1; 전체 import 완료로 계산하지 않음).
  자동 생성된 부수 sidecar 63개는 외부 증거 디렉터리에 보관한 뒤 제거하고,
  기존 이미지 import UID 1개는 원래 값으로 복구했다. 캐시는 커밋하지 않는다.
- 외부 정적 GDScript 구문 검사: 접촉 13개 통과. Godot 타입 검사 대체 아님.
- F7 / NPC 정방향 및 역방향 복원: `restored_green_01.log`, wrapper exit 0,
  `Smoke summary: PASS=2 FAIL=0 TOTAL=2`, `All Godot smoke tests passed.`
  F7은 `dual_active=2 dual_passive=2 third_rejected=1 independent_levels=1
  stat_roundtrip=1 save_isolated=1 layouts=2`; 공개 스냅샷 4스킬 ID/레벨,
  빈 선택 적용/재개방, 재선택, 네 스탯 리셋도 단언한다.
- NPC는 `entered=7 end_work=7 rng_unchanged=1 route_unchanged=1
  pool_unconsumed=1`. 추가한 기존 전투 보스 불일치 회귀도
  `npc_live_identity_green.log`에서 wrapper exit 0, PASS=1로 통과했다.
- 기존 층별 전투 목록, active slot resolver, rail card shared,
  character-info card specs, duration pool owner, duration round transition,
  duration runtime state owner: `related_01.log`에서 7개 각각 `: ok`.
- 최종 정리 후 F7/NPC와 위 7개를 합친 `final_scoped_green.log`:
  wrapper exit 0, `Smoke summary: PASS=9 FAIL=0 TOTAL=9`,
  `All Godot smoke tests passed.`
- 역방향: `reverse_01.log`, wrapper exit 1, `PASS=0 FAIL=2 TOTAL=2`.
  F7 마지막 4인자 제거 시 `FB23 12 arguments slot 2 reaches runtime HUD`,
  공개 스냅샷 두 번째 ID/레벨 등이 RED. NPC 이벤트 순회를 고정 정본으로
  바꾸면 `event pool addition automatically reaches NPC picker`와
  `added event identity preserved`가 RED. 임시 변경은 모두 복원했다.
- 접촉 warning scan 13/13: `warnings.log`, wrapper exit 0,
  `Godot warning scan passed with no GDScript warnings.` 최종 QA 수정 포함.
- headless load: `load_after_cleanup.log`, wrapper exit 0,
  `Godot headless load check passed.` 최종 NPC 수정 포함.
- harness: `harness_final.log`, wrapper exit 0,
  `interactive-play validation guard verification: ok`, `agent harness verification: ok`.
- 선재 RED `debug_menu_direct_switch_smoke`: `related_01.log`는 전체
  `PASS=7 FAIL=1 TOTAL=8`, wrapper exit 1. F5→F9 전환에서 stage가 닫히지
  않고 ball speed가 열리지 않는 두 오류다. 테스트는 실제 stage picker 대신
  변경하지 않은 `FakeToggleOverlay`를 쓰며, 미변경 overlay input controller가
  F9 처리보다 먼저 열린 stage picker에 입력을 넘기는 기존 순서에서 발생한다.
- Vulkan: `visual_03.log`, wrapper exit 0,
  `feedback23_b_debug_pickers_visual_qa: ok captures=7 renderer=mobile`,
  `FB23-B debug pickers Vulkan QA passed.` 실제 메인 장면 boot warmup 완료 후
  7장을 캡처하고 모두 육안 확인했다. 두 HUD 카드 및 두 NPC의 실제 모달,
  두 NPC `end_work` 후 ROUTE_AIM 복귀도 확인했다. Godot 자식 프로세스까지
  BelowNormal 우선순위를 반복 검증했다(`samples=247`).
- QA의 Spring FX 호스트는 scene teardown 전에 분리한다. 기존 종료 훅이
  부모가 자식을 제거하는 중 다시 remove_child를 호출하는 오류를 피하기 위한
  검증 도구의 명시적 정리다. 생산 종료 훅 변경은 이 후보에 포함하지 않는다.
- 기존 로그 경고 `smasher_void_phantom_writhe` unknown preset,
  `baekrin_mount_skill_pillar_renderer` unknown module, ObjectDB exit leak은 남는다.
  접촉 스크립트 경고 검사와 구별한다. 당시 대사 이벤트 캡처는 절차 폴백 초상을 사용했다. 해당 이벤트는 현재 풀에서 제거되었다. 전체 게임/전체 nightly 통과를 주장하지 않는다.
- CI/pre-push 양쪽에 F7 확장 씰과 NPC 신규 씰을 등록했다.

## 캡처 산출물

러너: `godot/tools/run_feedback23_b_debug_pickers_visual_qa.ps1`.
출력: `D:/tmp/fb23_b_debug_pickers/captures`.

- `f7_two_active_two_passive_2020x1246.png`
- `f7_two_active_two_passive_1456x1086.png`
- `battle_hud_two_skills_2020x1246.png`
- `f5_combat_tab_2020x1246.png`
- `f5_npc_tab_expanded_2020x1246.png`
- `npc_guardian_spring_2020x1246.png`
- `npc_scripted_event_2020x1246.png`
