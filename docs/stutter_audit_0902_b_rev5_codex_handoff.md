# 지시문 끊김조사 0902 배치 B 수정 5차 — 수정4 후보 반송: 형제 오너 스모크 2종 RED (비동기 수확 계약·effects 컨텍스트 프라임)

발행: 2026-09-03 관제탑. 후보 `0a02a4733`(브랜치 `codex/stutter-b-rev4-20260902-32085d18f`, 기준
`32085d18f`) 검토 결과 **반송**. 측정은 통과했으나 본 트리 게이트에서 추적 중인 형제 오너 스모크 2종이
후보 변경으로 RED 다. 본 트리에는 착지하지 않았다(배치분 전부 원복, WIP 3파일 스냅샷 동일 확인).
기준선은 `32085d18f` 이후 최신 HEAD. 격리 워크트리 재사용. **본 트리 편집·통합·푸시 금지.**

## 관제탑 실측 (같은 워크트리, 프로덕션 16파일 역패치 교대, LFS 실파일, 플레이 세션 AboveNormal + 에디터)

| 레그 | 프레임 | 벽시계 | 최대 | >100ms | >250ms |
|---|---|---|---|---|---|
| 적용 전 1 / 2 | 1,340 / 1,334 | 25.0 / 24.8s | 489 / 439ms | 5 / 5 | 0 / 0 |
| 적용 후 1 / 2 | 1,345 / 1,343 | 25.1 / 25.2s | 447 / 501ms | 6 / 7 | 0 / 1 |

프레임·벽시계 +0.5% 이내(중립), 스텝별 프레임 전 구간 동등, 최대 프레임은 첫 프레임 잡음(440~500ms,
양쪽 동일). 탑 런타임 인스턴스 폴 176~216ms 는 적용 전 166~176ms 와 동급. **측정 기준은 통과**다. 이득은
경합 시 메인 스레드 finalize 차단 제거라는 구조적 견고성이고, 클린 트리에서는 수치로 안 보인다.

## 반송 사유: 형제 오너 스모크 RED (본 트리 게이트 13종 중 2종, 둘 다 HEAD 추적·CI 미등재)

1. `godot/tests/battle_entry_background_prewarm_smoke.gd` (line 38 레그 3개):
   - `try_resolve_finished_threaded_prewarm should free the finished orphaned slot`
   - `resolved orphan load should land in the texture cache`
   - `confirmed loading owner should harvest/store the handed-off texture`
   원인: `project_resource_loader.gd` 의 `try_resolve_finished_threaded_prewarm()` 과 확정 로딩 소유자의
   수확이 같은 호출에서 `load_threaded_get()` 으로 닫히던 계약(GRT-005 "terminal `load_threaded_get()`
   로만 닫는다") 을 후보가 워커 스레드 + 폴링으로 바꿨다. 오너 스모크는 같은 호출 종결을 단언한다.
   수리 방향(택 1, 근거 제시): (a) 고아 슬롯 해소 경로와 캐릭터 선택 확정-로딩 핸드오프는 **동기 수확
   유지**(부트 핫패스가 아니고 한 장이며, 현재 GRT-005 계약 그대로) 하고 부트 텍스처 스텝만 비동기
   수확, 또는 (b) 비동기 계약을 채택하되 오너 스모크를 "폴링 N프레임 내 종결 + 캐시 착지" 로 개정하고
   GRT-005 원장에 계약 변경을 기록(관제탑 승인 필요).
2. `godot/tests/update_prewarm_driver_smoke.gd` (line 246): `prewarm should prime effects context`.
   원인: `battle_scene_update_prewarm_driver._prewarm_effects_context_step` 이 `build_effects_deps_step`
   단계 경로로 바뀌면서 스모크의 컨텍스트 빌더/레지스트리 픽스처에서 컨텍스트가 프라임되지 않는다
   (단계가 한 호출에 완료되지 않거나 픽스처가 단계 API 를 모른다). 실 빌더로 단계가 끝까지 도는지,
   `prewarm()`(비단계 진입점)이 단계를 완주하는지 확인하고 스모크를 통과시켜라.

## B-rev5 요구

1. 위 2종을 GREEN 으로 만들고, **후보가 손댄 모듈의 오너 스모크 전수**를 돌려라: 최소
   `battle_entry_background_prewarm_smoke`, `update_prewarm_driver_smoke`, `battle_boot_resource_prewarm
   _smoke`, `game_audio_setup_controller_owner_smoke`(본 트리 미추적 WIP, 있으면), `mythic_item_acquisition
   _cinematic_smoke`, `battle_resources_transition_prewarm_smoke`, `runtime_perk_debug_picker_prewarm_smoke`,
   `stage1_pillar_scene_prewarm_smoke`, `battle_intro_first_draw_cache_seal_smoke`, `tower_start_card_smoke`,
   `battle_scene_stage_intro_flow_lifecycle_smoke`, `stutter_b_boot_warmup_smoke`. 보고에 목록과 결과를 적어라.
   `tests/` 에서 후보가 바꾼 함수명·시그니처·상수를 grep 해 참조하는 스모크를 전부 찾는 것이 기본이다.
2. 워커 스레드 수확은 `Thread` 를 리소스마다 새로 만든다(텍스처 수백 장). 스레드 생성/종료 비용과
   ObjectDB 누수(quit 시 `wait_to_finish` 미호출) 를 라벨과 `--verbose` 누수 검사로 증명하라. 가능하면
   수확 워커 1개를 재사용하는 큐로 바꿔라.
3. 측정·게이트·수용 기준은 수정 4차 지시문과 같다(프레임 ≤ 기준 × 1.05, 벽시계 ≤ 기준, 단일 ≤ 250ms).
   관제탑 짝 측정이 이미 중립이므로 재측정은 교대 1쌍이면 된다.
4. `battle_resources.gd`·`mythic_item_acquisition_cinematic_v2.gd`·`skill_cutin_drive_renderer.gd` 미포함 유지.

## 보고 형식

오너 스모크 전수 결과표 + 계약 선택(1-(a)/(b))과 근거 + 교대 1쌍 + 누수 검사 결과. 격리 후보 tip 회신.
