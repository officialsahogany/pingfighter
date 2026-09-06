# FB23-C 격리 후보 — 포웅귀 쿨다운과 새 런 첫 지도

## 후보와 검증 상태

- 기준: `b13911a97fb20f962f0ef096c914c9474fbeb0ef` (시작 시 본 트리의 실제 HEAD).
- 브랜치: `codex/fb23-c-flow-tuning-20260906`.
- 격리 트리: `D:/codex_tmp/bosspong_fb23_c_20260906` (locked).
- 상태: 범위 내 집중 씰·반증·경고·load·실제 입력 실창 검증 완료. 아래 발견 결함과 성능 잔여 지연은 미수정이다.
- 착지 소유자: 관제탑. 본 트리 편집·통합·푸시 없음.

관제탑 체크포인트는 `dcb606df8f55305958ea107e9040e559af02b1dd`이며 기준의 자식이다.
공간 부족 해소 및 레인 free 통보 후 2026-09-07 게이트를 재개했다.
`D:/tmp/stutter_audit_0902/LANE_BUSY.flag`가 있으면 나이와 관계없이 대기한다.
시간 측정은 Godot 0개에서 원자적으로 자기 예약을 획득한 뒤 실행하고, 자기 예약만 finally에서 해제한다.
추가 링 캡처 실행 중 다른 레인의 스모크가 진입한 사례는 아래에 분리 기록했으며 그 실행을 시간 표본으로 쓰지 않았다.

## C1 — 쿨다운 소유자와 초기 대기

`stage3_teddy_bear_boss_state.gd`가 초기화, 감소, 발동 후 재장전을 소유한다.
등록 키 `stage3_boss_skill_state`는 카탈로그에서 `stage3_boss_variant_skill_state.gd`로 연결되고,
`teddy_bear_state`를 통해 이 소유자에 도달한다.

| 스킬 | ID | 반복 쿨다운 | 초기 대기 | 실제 첫 발동 | 실제 재발동 간격 |
|---|---|---:|---:|---|---|
| 면운산화 | cotton_throw | 25초 | 12초 | 14.146초 | 25.727 / 27.719초 |
| 면화폭뢰 | cotton_bomb | 18초 | 9초 | 10.425초 | 19.048 / 22.435 / 21.392초 |
| 사혼포옹 | deadly_hug | 60초 | 15초 | 26.728초 | 63.787초 |
| 심광충파 | heart_beam | 15초 | 9초 | 12.174초 | 22.875 / 18.345 / 16.780초 |

초기 대기는 `minf(총량, 기존 초기값)`이다. 첫 발동을 기존 페이스로 보이게 하고 이후 반복 간격을 늘린다.
양수 및 `initial <= total`을 씰에 명시했다. 기존 재장전·HUD·패리 씰은 소유자 상수를 참조한다.
별도로 승인된 목표 리터럴과의 비교를 추가하여 사혼포옹을 15초로 되돌리는 반증을 잡는다.

실플레이 검증 도구는 실제 MainScene을 구동하고 쿨다운의 재장전을 관찰한다.
QA 보조는 플레이어 패들의 공 추적과 서브 입력이며, 스킬 쿨다운·보스 AI·득점은 실제 소유자가 구동한다.
BattlePerf 수치를 발동 시각으로 사용하지 않는다.

표의 원본: `teddy_20260906181242197/result.json`, 프레임별 상태는 같은 폴더의 `frames.jsonl`이다.
초월 난도 한 매치에서 볼 스폰 종료를 0초로 잡아 90.515초까지 관찰했다(마지막 점수 4:0).
매치 승리까지 끝낸 표본은 아니며 모든 스킬의 첫 발동 및 재발동을 확보한 지점에서 QA를 종료했다.
서브 대기·득점 정지·기술 우선순위·다음 보스 타격 대기 때문에 벽시계 간격은 쿨다운보다 길 수 있다.
쿨다운·스코어·보스 AI·스킬 트리거를 주입하거나 빠르게 진행하지 않았다.
`qa_teddy_20260906181242197.log`: wrapper exit 0, `feedback23_c_production_qa: ok case=teddy`,
`FB23-C EXCLUSIVE_OK case=teddy wrapper_exit=0 companion_godot_before=0`.
엔진 `godot_42864_20260906181242537.log`의 SCRIPT ERROR 및 ERROR는 각각 0이다.

최종 [60초 충전 링 캡처](D:/codex_tmp/fb23_c_evidence/teddy_20260906181724974/teddy_hug_60sec_ring.png)는
시전이 끝난 charging 상태다. 같은 HUD 모델의 `cooldown_total=60.0`, `cooldown_remaining=49.986111`,
`progress=0.166898148`로 `1 - remaining / 60`을 단언했고, 2020×1246 원본의 카드 충전 표시를 직접 확인했다.
로그 `qa_teddy_20260906181724974.log`는 exit 0, `feedback23_c_production_qa: ok case=teddy`이다.
이 추가 실행은 시작 시 Godot 0개였으나 부트 중 다른 E 트리의
`tower_floor_entry_title_production_smoke`(console PID 42944, 03:17:48 KST)가 진입한 것을 관찰했다.
따라서 이 실행은 렌더·HUD 계약 증거로만 쓰고, 시간 표는 앞선 `teddy_20260906181242197`을 유지한다.
타 세션의 프로세스나 플래그는 변경하지 않았다.

## C2 — 생산 경로

```mermaid
flowchart TD
    A[부트: battle_boot_resource_prewarm_controller<br/>prewarm_tower_ascent_runtime_step] --> B[Tower prepare_new_run_map<br/>그래프·지도 자산·렌더 캐시 준비]
    B --> C[시작 카드 선택 및 결과 기록]
    C --> D[선택적 한미량 서막]
    D --> E[battle_scene_stage_intro_flow_lifecycle<br/>begin_stage_landing_intro]
    E --> F[battle_scene_match_flow_driver<br/>try_start_tower_new_run_map]
    F --> G[Tower begin_new_run_map<br/>ROUTE_AIM 준비 + MAP_OVERLAY]
    G --> H[실제 전체 지도 draw<br/>1층 제목 약 2초·1회]
    H --> I[오버레이 닫힘 → ROUTE_AIM<br/>플레이어 경로 발사]
    I --> J[기존 MAP_TRANSITION<br/>도착 노드 종류에 따른 분기]
    J --> K[기존 전투 준비·랜딩·볼 스폰]
    K --> L[승리 전리품 → 기존 지도 경로]
```

- 현재 생성기는 첫 행에 하나의 `boss` 진입 노드를 둔다. 첫 승리를 가정해 다음 행으로 건너뛰지 않는다.
- `run_entry`는 그래프 밖 출발점이다. 첫 노드가 완료됐다는 기록이나 보상 트랜잭션을 만들지 않는다.
- `ROUTE_AIM`의 기존 저장 불가 경계를 유지한다. 첫 발사 후 기존 저장 가능 `MAP_TRANSITION`에서 복원해도 출발점·목표가 보존되고 제목을 재생하지 않는다.
- 첫 지도는 기존 전체 지도 오버레이를 쓴다. 검은 전환이 걷히고 유효한 지도 모델을 실제로 그릴 때 제목 시계를 시작한다.
- 제목 종료 후 오버레이를 닫아 기존 서브 발사 조작으로 이어진다. 이후 승리 복귀에서는 1층 제목이 반복되지 않는다.
- 시작 카드 → 서막 → 지도 입력 우선순위와 모달 물리 차단을 유지한다. 활성 지도 동안 인트로 프레임 컨트롤러가 로딩 hold를 다시 열지 않는다.
- 서막의 기존 BGM 브릿지는 지도 진입의 `tower_node_bgm_controller`로 이어지고, 도착한 전투의 기존 전환이 전투 BGM을 준비한다.
- 새 런 요청 토큰이 없는 F5 직접 진입은 기존 랜딩·볼 스폰을 사용한다.
- `main.gd` 편집 없음. 소유권은 아키텍처 문서와 모듈 원장에 기록했다.

## 검증 증거

로그 루트: `D:/codex_tmp/fb23_c_evidence`.

| 검증 | 현재 결과 |
|---|---|
| 완전 체크아웃 및 기준 HEAD | 완료 |
| 형제 캐시 씨딩 | `.import`·원본 해시 호환 2,322건, 산출물 2,603개 복사 |
| 임포트 메타데이터 | source MD5 및 산출물 결합 MD5 확인 후 2,322건 재사용, 48건 임포트 필요 |
| CI / pre-push 목록 | 421 / 421, 집합 차이 0 |
| PowerShell QA 래퍼 AST | 두 파일 파싱 오류 0 |
| `git diff --check` | 통과 |
| headless import | exit 0, `FB23-C HEADLESS_IMPORT_OK exit=0 serious=0 priority=BelowNormal`; `headless_import_29472_20260906173623659.log` |
| 집중 스모크 | 최초 10/11 통과 후 잘못된 ROUTE_AIM 저장 기대를 기존 MAP_TRANSITION 경계로 수정. 아래 원복 GREEN으로 11개 모두 통과 |
| 사혼포옹 60 → 15 반증 | exit 1, `FAIL=1`; `smoke_reverse_hug15_20260906174834936.log` |
| 첫 지도 분기 제거 반증 | exit 1, `floor1_visible_frames=0 first_combat_transitions=0 ball_spawn_before_map=1`; `smoke_reverse_removed_map_20260906174857613.log` |
| 두 반증 원복 GREEN | exit 0, `PASS=2 FAIL=0 TOTAL=2`; `smoke_restored_green_20260906174902146.log` |
| 접촉 `.gd` warning scan | exit 0, `checked 13/13`, `Godot warning scan passed with no GDScript warnings.`; `warning_qa_ring_charging_20260906181646382.log` |
| headless load | exit 0, `Godot headless load check passed.`; 최종 `load_final_20260906181942578.log` |
| harness / interactive guard | exit 0, `interactive-play validation guard verification: ok`, `agent harness verification: ok`; `harness_candidate_20260906175018866.log` |
| 실제 Vulkan 새 런 3장 | exit 0, `feedback23_c_production_qa: ok case=new_run`; `qa_new_run_20260906180806335.log` |
| 실제 포웅귀 간격 | exit 0, 네 스킬 첫 발동 및 모든 관찰 재발동 간격 ≥ 목표; `qa_teddy_20260906181242197.log` |
| 1·2·3층 제목 실창 회귀 | exit 0, `tower_floor_entry_title_production_smoke: ok`, `captures=3`; `qa_floor_titles_20260906181432271.log` |
| 실제 포웅귀 충전 링 | exit 0, charging HUD total=60, remaining=49.986111, progress=0.166898148; `qa_teddy_20260906181724974.log` |
| 첫 지도 콜드 프레임 | 새 프로세스 첫 지도 3초 창에서 max 244.779ms, PNG 인코딩·저장과 캡처 직후 프레임 제외 |

집중 대상: `boss_gauge_to_cooldown_conversion`, `boss_skill_card_cooldown_contract`,
`boss_skill_card_pity_gate_contract`, `tower_ascent_vertical_slice`, `tower_floor_entry_title_production`,
`tower_start_card`, `stage1_han_miryang_prologue`, `floor_one_boss_identity`, `tower_ascent_run_state`,
`stutter_h_rev2_transition`, `stutter_b_boot_warmup` 각 `_smoke.gd`.
기존 스모크를 확장했으므로 CI/pre-push 목록 추가는 없다. 전체 nightly 완료 주장은 하지 않는다.

최초 집중 로그는 `smoke_positive_initial_20260906174331006.log`이다.
`tower_ascent_vertical_slice_smoke`를 제외한 10개는 이 실행에서 통과했다.
수정 후 `smoke_snapshot_boundary_green_20260906174803204.log`는 exit 0, `PASS=1 FAIL=0 TOTAL=1`이다.
최종 새 런 씰 라인은 `[FB23CNewRun] prologue_to_map=true floor1_visible_frames=120 first_combat_transitions=1 ball_spawn_before_map=0`이다.
층 제목 씰은 1층 1.983333초, 2·3층 2.0초, 각 starts=1·obscured=0을 확인했다.
해당 층 제목 headless 실행에는 ObjectDB 누수 경고가 있었으므로 모든 엔진 경고 0으로 확대 해석하지 않는다.

실제 새 런 결과는 `new_run_20260906180806335/result.json`과 `frames.jsonl`에 기록했다.
Godot 0개에서 단독 시작, Vulkan mobile 렌더러, 2020×1246 원본 3장 모두 직접 확인했다.
제목 starts=1, 1.985977초, obscured=0, 실제 클릭 발사 시도 2회 후 도착 전투로 이어졌다.
엔진 로그 `new_run_20260906180806335/godot_38916_20260906180816762.log`의 SCRIPT ERROR는 0이다.
동일 로그의 ObjectDB 경고 및 위에서 분리한 기존 모듈 경고는 남아 있다.

1·2·3층 회귀 실창은 `floor_titles_20260906181432271`의 각 `floor_0N_title.png`로 직접 확인했다.
각 duration=2.0, starts=1, obscured_frames=0, max_effective_alpha=1.0이다.
이는 MainScene의 실제 Vulkan drawer를 고정 스텝 fixture로 구동한 회귀 씰이며 위 실제 입력 새 런 증거와 구별한다.
기존 흐름의 combat_returns=4, modal_returns=3 및 7개 언어 84개 층 제목도 통과했다.

- [서막 직후 지도·1층 제목](D:/codex_tmp/fb23_c_evidence/new_run_20260906180806335/first_map_title.png)
- [첫 노드 경로 발사](D:/codex_tmp/fb23_c_evidence/new_run_20260906180806335/first_node_flight.png)
- [첫 노드 도착·전투 서브 대기](D:/codex_tmp/fb23_c_evidence/new_run_20260906180806335/first_node_combat.png)

첫 지도 프리웜은 기능적으로 준비되지만 이 단독 표본의 최대 프레임 244.779ms는 잔여 지연이다.
새 프로세스 진입 측정이며 OS 파일 캐시·드라이버 캐시를 지운 실험은 아니다.
스톨 해소나 전체 성능 승인으로 보고하지 않는다.

## 발견 결함·미수정 — 샘 의식 FX 종료 수명 (CF 소유)

최초 실제 새 런 QA에서 부트 프리웜된 샘 의식 호스트가 root에 붙은 상태로 종료했다.
MainScene을 free하여 부모의 자식 목록을 변경하는 도중 registry의 RefCounted 소유자가 해제되고,
그 소멸자가 같은 부모의 호스트를 동기 detach/free하여 엔진 충돌이 났다.
생산 코드 수정은 관제탑 지시로 포함하지 않는다. CF 및 본 트리 detached FX 수명 리팩터링 소유자에게 이관한다.

- 로그: `new_run_20260906175228350/godot_33072_20260906175258847.log`.
- 실제 native exit: `-1073740940`; wrapper exit 1.
- 오류: `Parent node is busy adding/removing children, remove_child() can't be called at this time`.
- 스택: `tower_guardian_spring_ritual_fx_host.detach_from_parent:313` →
  `tower_guardian_spring_presentation_state._notification:88/89` → `script_instance_cache.clear_all:250` →
  `gameplay_module_registry.clear_all:75` → `battle_scene_teardown_lifecycle.exit_tree:71` →
  `battle_scene_startup_controller.exit_tree:19` → `battle_scene_shell._exit_tree:31` →
  `application_quit_coordinator._release_current_scene_if_present:81` → `_begin_shutdown_drain:69`.
- 후속 오류: `Condition data.parent is true`, `Moved child is in incorrect state`.
- QA 우회: 측정·캡처를 마친 뒤 scene teardown 전에 기존 호스트를 분리한다.
  이 우회가 있는 QA 통과는 생산 종료 결함이 해결됐다는 증거가 아니다.

동일 최초 실행의 경로 발사 정체는 QA가 fixture용 `debug_launch_at_target`을 사용한 원인이었다.
생산 서브 대기를 해제하지 않는 도구 호출을 실제 입력 리더가 읽는 마우스 클릭으로 교체했다.
첫 캡처는 런타임 기본 창 크기 3072×1670이 적용됐으므로 최종 증거에서 제외하고,
QA 창만 MainScene 초기화 이후 2020×1246으로 지정하고 캡처 크기를 단언한다.
기존 모듈의 `smasher_void_phantom_writhe` unknown preset 및 `baekrin_mount_skill_pillar_renderer`
unknown key 경고도 별도 관찰했으며 본 후보에서 수정하지 않는다.
실제 클릭이 통과한 포웅귀 경로에서는 기존 `active_item_hud_interaction` unknown key 경고도 관찰했다.

첫 포웅귀 도구 실행(`qa_teddy_20260906181048112.log`)은 점수를 존재하지 않는 MainScene 속성에서 읽어
SCRIPT ERROR가 발생했다. wrapper는 exit 1로 정확히 거부했다.
QA를 `scoreboard_state.get_player_points/get_boss_points` 및 실제 종료 상태 조회로 수정했고,
결과 단언에 도달하지 못하면 `ok`를 내지 않는 추가 가드도 넣었다.

## 관제탑 착지 시 확인

시작 시 본 트리에 별도 미커밋 작업이 있었다. 특히 같은 파일의 메뉴 BGM 선로드 해제
(`battle_scene_stage_intro_flow_lifecycle.gd`)와 detached FX suspend 전환
(`battle_scene_match_flow_driver.gd`)은 본 후보에 복사하지 않았다. 착지 시 해당 헌크를 함께 보존해야 한다.

본 후보는 체크포인트 및 후속 검증 커밋으로 구성된다. 실제 tip SHA는 최종 보고 응답에 기록한다.
착지 시 기준 대비 전체 변경을 확인하려면 `git diff b13911a97..HEAD --stat`을 사용한다.
생성된 캐시·타 작업의 자동 `.import`/`.uid` 파일은 스테이징하지 않는다.

접촉 경로(모두 격리 트리):

- 문서: 이 보고서, `docs/boss_skill_card_cooldown_contract.md`, `docs/godot_runtime_traps.md`,
  `docs/godot_port_architecture.md`, `docs/godot_module_ownership_ledger.md`.
- 부트/흐름: `godot/scripts/core/battle_boot_resource_prewarm_controller.gd`,
  `battle_scene_stage_intro_flow_lifecycle.gd`, `battle_scene_match_flow_driver.gd`, `battle_scene_intro_frame_controller.gd`.
- Tower: `godot/scripts/tower_ascent/tower_ascent_flow_state.gd`, `tower_ascent_flow_map_progress.gd`,
  `tower_ascent_flow_runtime.gd`, `tower_ascent_flow_renderer.gd`.
- 튜닝: `godot/scripts/stages/stage3/stage3_teddy_bear_boss_state.gd`.
- 씰: `godot/tests/boss_gauge_to_cooldown_conversion_smoke.gd`, `tower_ascent_vertical_slice_smoke.gd`,
  `tower_floor_entry_title_production_smoke.gd`.
- QA: `godot/tools/feedback23_c_production_qa.gd` 및 해당 `.uid`, `run_feedback23_c_production_qa.ps1`,
  `run_tower_floor_entry_title_live_qa.ps1`.
- 제외 확인: `tower_guardian_spring_presentation_state.gd`는 기준 대비 diff 0이다.
