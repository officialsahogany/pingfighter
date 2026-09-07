# FB23-C rev1 — 새 런 첫 노드 자동 진입

- 기준 HEAD: `e416c0dcba92ef5c5bc110793207b5ce49f28f70` (`91f719e5e`의 후손).
- 브랜치: `codex/fb23-c-rev1-new-run-entry-20260907`.
- 격리 트리: `D:/codex_tmp/bosspong_fb23_c_rev1_20260907` (locked).
- 착지 소유자: 관제탑. 본 트리 수정·통합·푸시 없음.
- 상태: 범위 내 구현·정/역 씰·저장 복원·경고·로드·실창 QA 완료, 관제탑 착지 대기.

## 변경과 소유 경계

시작 카드·선택적 서막 뒤 `begin_new_run_map`은 그래프의 실제 첫 노드를
`MAP_TRANSITION` 대상으로 고정하고 지도 오버레이를 연다. 기존 실제 draw
가시성 훅으로 1층 제목이 시작한다. 2초 종료 또는 왼쪽 클릭 스킵 뒤 오버레이
닫힘이 끝나면 기존 `_complete_map_transition`이 전투 encounter를 한 번 전달한다.
제목 동안 클릭 스킵 외 입력과 닫힘 동안 모든 입력을 소비한다.

새 런은 `_enter_route_aim`을 호출하지 않으므로 경로 공·바람 추첨·픽업 생성,
경로 선택 이력·전투 승리 기록이 생기지 않는다. 첫 보스 승리 뒤의 두 후보
경로 발사와 토큰 없는 F5 직접 전투 진입은 기존 경로를 유지한다.

제목 표시 중과 제목 종료 후 닫힘 중 저장은 기존 `MAP_TRANSITION` 스키마를
사용한다. 복원은 같은 첫 노드로 진행하며 1층 제목을 반복하지 않는다.
새 저장 필드나 스키마 버전 변경은 없다. 일반 전투의 저장 가능 여부는 기존 계약이다.

`NEW_RUN_ENTRY_ID` 및 새 런 전용 가상 출발점·단일 발사 타깃 설정을 삭제했다.
`is_phase_entry_transition`은 기존 2부 진입 소비자만 유지한다.
`main.gd`, 지도 draw/renderer, 제목 아트·모션, 쿨다운은 변경하지 않았다.

부트 `new_run_map.prepare` 범위: 가상 `run_entry` 설정과 그에 따른 중복 경로 타깃 캐시 갱신만 제거했다. 그래프 생성·자산 프리웜·`new_run_map` 렌더 프리웜 호출과 라벨은 유지했다.

## 검증

정방향 씰:

```text
[FB23CNewRun] prologue_to_map=true floor1_visible_frames=120 route_aim_before_first_combat=0 first_combat_transitions=1 ball_spawn_before_map=0 entry_node_is_first_combat=true
[FB23CNewRunSave] boundary=title restored=true title_replayed=false route_aim=false arrivals=1
[FB23CNewRunSave] boundary=title_closed restored=true title_replayed=false route_aim=false arrivals=1
[FB23CFirstTitle] skip=false route_aim=false first_combat_transitions=1 rng_unchanged=true
[FB23CFirstTitle] skip=true route_aim=false first_combat_transitions=1 rng_unchanged=true
```

반증은 자동 도착의 `_complete_map_transition()` 호출 한 줄을
`_enter_route_aim()`으로 바꿨다. `route_aim_before_first_combat=1`,
`first_combat_transitions=0`, RNG 변경 단언으로 실패했다. 래퍼 exit 1,
`Smoke summary: PASS=0 FAIL=1 TOTAL=1`. 수정본 복원 SHA-256:
`9454442f87b45f76e2c5bc5e4b5eaa901e9f5890fe54f2ef2ec035d29b0537aa`.

최종 검증 래퍼: `tools/run_feedback23_c_rev1_validation.ps1`.
기존 공용 가드가 같은 프로젝트의 실행 중 게임이 없으면 호출자를 demote하지
않는 것을 실제 프로세스 조회로 확인했다. 전용 래퍼는 `-AllowDuringPlay` 선언,
레인 플래그 존재 검사, 명시적 BelowNormal 설정, Godot 자식 우선순위 반복 설정·조회,
`finally`에서 원래 호출자 우선순위 복원을 수행한 뒤 기존 표준 래퍼를 판정자로 쓴다.
최종 증거는 이 전용 래퍼 실행만 사용한다.

| 최종 게이트 | 실제 래퍼 exit·터미널 | 자식 BelowNormal 확인 | 로그 |
|---|---|---|---|
| 집중 스모크 2개 | 0, `PASS=2 FAIL=0 TOTAL=2` | 4프로세스·106회 | [정방향](D:/tmp/fb23_c_rev1_smoke_accepted.log) |
| 경로 발사 복원 RED | 1, `PASS=0 FAIL=1 TOTAL=1` | 2프로세스·24회 | [반증](D:/tmp/fb23_c_rev1_red_accepted.log) |
| 접촉 `.gd` 경고 | 0, 7/7·no GDScript warnings | 2프로세스·20회 | [경고](D:/tmp/fb23_c_rev1_warning_accepted.log) |
| headless load | 0, graceful shutdown complete·passed | 2프로세스·182회 | [로드](D:/tmp/fb23_c_rev1_load_accepted.log) |
| Vulkan new_run | 0, `ok case=new_run` | 2프로세스·482회 | [실창](D:/tmp/fb23_c_rev1_qa_accepted.log) |

RED 후 위 SHA-256으로 원복을 검증하고 집중 스모크 2개를 다시 통과했다.
모든 최종 래퍼의 `caller_priority_restored=Normal`을 확인했다.
`git diff --check` 및 새 PowerShell 래퍼 파서 검사 통과. CI/pre-push 등재 변경 0.

초기 실패는 구분한다. 저장 복원 테스트의 새 레지스트리에 필수 모달 런타임이
빠져 restore가 거절된 것은 테스트 픽스처 결함으로 수정했다. 첫 QA 시도에서
`.import` 없이 원본을 읽는 WAV 3종이 LFS 포인터였던 것은 격리 환경 준비 결함으로,
LFS OID와 실물 SHA-256을 비교해 원본을 채웠다. 이 시도는 최종 QA 증거에서 제외한다.

Vulkan 최종 실행은 `new_run_27800_20260907041355585`이며,
`feedback23_c_production_qa: ok case=new_run`, 래퍼 exit 0,
`FB23C_REV1_CHILD_PRIORITY gate=QA verified=True processes=2 checks=482`이다.
실제 엔진 로그의 `SCRIPT ERROR` 및 `ERROR:`는 각각 0이다.
실제 `Input.parse_input_event` 클릭 1회로 제목을 0.904511초에서 스킵하고,
`floor_01_gatekeeper` 전투의 `round_flow_state.is_waiting_for_serve()`를 단언했다.
`title_starts=1`, `obscured_frames=0`, `route_aim_before_first_combat=0`,
`selector_launched=false`, `failures=[]`.

- [지도와 1층 제목, 2020×1246](D:/tmp/fb23_c_rev1_evidence/new_run_27800_20260907041355585/first_map_title.png)
- [첫 노드 전투 서브 대기, 2020×1246](D:/tmp/fb23_c_rev1_evidence/new_run_27800_20260907041355585/first_node_combat.png)
- [QA 결과](D:/tmp/fb23_c_rev1_evidence/new_run_27800_20260907041355585/result.json)
- [QA 래퍼 로그](D:/tmp/fb23_c_rev1_qa_accepted.log)

두 캡처를 직접 열어 제목·지도와 달지 전투·플레이어 서브 대기를 확인했다.
`first_node_flight` 캡처와 경로 공 조준·발사 자동화 코드는 삭제했다.
QA의 첫 지도 프레임 간격 값은 동시 편집기·캐시 상태가 포함된 기능 QA의
진단값이며, R1 첫 지도 draw 성능의 개선/악화 판정으로 쓰지 않는다.

## 잔여와 검증 한계

- 기존 QA 도구의 guardian ritual host 선분리 종료 workaround는 유지했다.
  관련 생산 teardown 결함을 이번 배치에서 수정했다고 주장하지 않는다.
- 제목 생산 스모크와 실창 QA에는 `ObjectDB instances leaked at exit` 경고가
  남는다. 표준 래퍼의 범위 내 판정은 통과지만 전체 게임 무누수 판정은 아니다.
- 실창의 기존 `smasher_void_phantom_writhe` preset 부재,
  `baekrin_mount_skill_pillar_renderer` 미등록 경고와 플레이어 초상 fallback은
  범위 밖이다. 지도 오른쪽 위 기존 `M 또는 ESC로 닫기` 문구도 유지되지만,
  첫 제목 중 해당 입력은 규칙대로 소비되어 닫히지 않는다.
- 전체 nightly 및 첫 지도 성능 인과 측정은 실행 범위 밖이다.

## 접촉 경로와 삭제 위치

- `godot/scripts/tower_ascent/tower_ascent_flow_runtime.gd:31,222,281` — 첫 진입·입력·닫힘 도착. 기준 47행의 새 런 `_enter_route_aim()` 호출 삭제.
- `godot/scripts/tower_ascent/tower_ascent_flow_map_progress.gd:167,527` — 기준 168–174행의 가상 출발점·첫 발사 타깃 설정 삭제, 기존 535행의 새 런 `is_phase_entry_transition` 분기 삭제.
- `godot/scripts/tower_ascent/tower_ascent_flow_state.gd:131` — 기준 131행의 `NEW_RUN_ENTRY_ID` 상수 삭제.
- `godot/scripts/tower_ascent/tower_ascent_flow_map_overlay_runtime.gd:94` — 첫 지도 닫힘 페이드 동안 기존 지도 표면 유지.
- `godot/tests/tower_ascent_vertical_slice_smoke.gd:443,532` — 자동 진입·두 저장 경계·F5·승리 복귀·RNG 씰.
- `godot/tests/tower_floor_entry_title_production_smoke.gd` — 제목 종료/생산 입력 스킵 → 자동 도착 씰.
- `godot/tools/feedback23_c_production_qa.gd` — 두 캡처와 실제 입력 스킵·서브 대기 단언, 기존 경로 조준/발사/비행 캡처 삭제.
- `godot/tools/run_feedback23_c_rev1_validation.ps1` — 표준 게이트를 감싸는 레인·우선순위 전용 실행기.
- `docs/godot_port_architecture.md`, `docs/godot_module_ownership_ledger.md`, 본 보고서.

레인 플래그는 나이와 무관하게 존재 시 대기한다. 편집기가 열린 상태여서
헤드리스 import 없이 소스/`.import` 일치 캐시만 격리 트리에 복사한다.
측정 없는 기능 QA는 BelowNormal 표준 래퍼와 고유 로그를 사용한다.
첫 지도 draw 성능 인과 측정은 R1 소관이다.
