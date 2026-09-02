# 지시문 끊김조사 0902 배치 B 수정 1차 — 스텝 11 결과화면 스크립트 선요청이 5.6초(단독)·12초(경합) 동기 정지

발행: 2026-09-02 관제탑. 후보 `12c517e74`(브랜치 `codex/stutter-b-boot-warmup-latest-20260902`) 검토
결과 **반송**. B-1·B-3·B-4 와 B-2 의 라벨 빌더 peek 전환은 본 트리에서 검증 GREEN 이고 실측으로도
확인됐다(아래). 그러나 B-2 의 "결과화면 스크립트를 스텝 11 에서 선요청" 이 본 트리에서 **스텝 11
첫 호출을 5.6초(단독)·12초(경합) 동기 정지**로 만들어 수용 기준(단일 정지 제거)을 넘긴다. 후보 트리
실측 최대 정지 932ms 는 이 정지를 잡지 못했다(가짜 레지스트리 씰은 로드 비용을 볼 수 없다).
본 트리에는 착지하지 않았다(워크트리 적용분 전부 원복). 기준 HEAD `b4712642d` 이후 최신.
격리 워크트리 `C:\Users\woduq\.codex\tmp\bosspong_stutter_b_7537c6e9_moved` 를 최신 HEAD 로 갱신해
재사용하라(HEAD 에는 배치 C `22725d90a` 가 `battle_boot_resource_prewarm_controller.gd` +28 줄로
착지돼 있고, 락스텝 목록도 앞서 있다. 후보의 두 락스텩 헝크는 컨텍스트가 맞지 않아 수동 삽입
필요). **본 트리 편집·통합·푸시 금지.**

## 관제탑 실측 (본 트리 HEAD + 후보 적용, 헤드리스, BelowNormal, 라이브 게임 1개 동반)

| 지표 | 후보 적용 전(관제탑 06:10) | 후보 적용 후 단독 | 후보 적용 후 경합(Godot 4프로세스) |
|---|---|---|---|
| 워밍업 벽시계 / 프레임 | 41.3s / 1,718 | 41.8s / 1,665 | 65.1s / 2,159 |
| 최대 단일 프레임 | 2,013ms | **5,569ms** | **12,069ms** |
| >1s 프레임 | 4 | 4 | 5 |
| step_17_to_18 (라벨 빌더 콜드) | 1,731ms | **19.8ms** ✔ | 19.8ms ✔ |
| player_deps.finalize | 418ms | **0.24ms** ✔ | 0.24ms ✔ |
| 모듈 그룹 12~15 busy 합 | 6.1s | 2.7s ✔ | 6.3s |
| 스텝 11 첫 호출 `11_modules_battle_startup.empty` | 6.7ms | **5,559ms** ✖ | **12,061ms** ✖ |

로그: `D:\tmp\stutter_audit_0902\probe_results\boot_warmup_headless_b_solo_20260902_112505.log`(단독),
`boot_warmup_headless_b_20260902_112305.log`(경합). 배치 라벨은
`process.intro.boot_warmup_batch.step_10_to_11 = 5,560ms`, 스텝 라벨은
`process.intro.boot_warmup_step.11_modules_battle_startup.empty = 5,559ms n=1`.

판정: `run_boot_warmup_step` 스텝 11 분기의 첫 줄
`_request_threaded_module_script(module_getter, STAGE_CLEAR_RESULT_MODULE_KEY)`
(→ `script_instance_cache.request_threaded_script` → `ResourceLoader.load_threaded_request(path, "Script", true)`)
가 444 스크립트 preload 폐쇄를 가진 `stage_clear_result_screen.gd` 에 대해 **요청 시점에 메인 스레드를
초 단위로 붙잡는다**(INFERRED: 사용자 확인 필요. 요청 직후 `_prewarm_module_group_step("battle_startup")`
의 12개 선요청과 어느 쪽인지 라벨로 분리하라). 스텝 17→18 의 1.7초 콜드 컴파일이 사라진 대신 스텝 11
에서 3배 큰 정지가 생겼으므로 순이득이 아니다.

## B-rev1 요구

1. 스텝 11 의 결과화면 스크립트 선요청과 battle_startup 그룹 선요청을 **각각 라벨**로 분리해 어느
   호출이 초 단위인지 확정하라(실 레지스트리로, 가짜 레지스트리 금지).
2. 요청이 블로킹이면 원인을 가르고 고쳐라. 후보 방향: (a) 그 스크립트만 `use_sub_threads=false` 로
   요청, (b) `stage_clear_result_handler_registry.gd` 의 21방향 preload 를 지연 로드로 바꿔 폐쇄를
   줄임, (c) 요청 시점을 워커가 비는 스텝(예: 오디오 스텝 이후)으로 이동. 어느 것이든 **본 트리
   데이터로 단독 헤드리스 재측정** 표를 회신하라(관제탑 프로브 방식: `change_scene_to_file(main.tscn)`
   후 `_is_boot_warmup_finished` 까지 프레임 델타).
3. 수용 기준: 단독 헤드리스에서 부트 워밍업 단일 프레임 ≤ 500ms(텍스처 sub_00·tower_ascent_runtime
   등 기존 잔여는 별도 표기), 스텝 11 첫 호출 ≤ 50ms, `step_17_to_18` ≤ 50ms 유지, 벽시계는 적용 전
   대비 감소.
4. 씰: `stutter_b_boot_warmup_smoke` 에 실 레지스트리 레그를 추가해 "스텝 11 첫 호출 벽시계 ≤ 50ms"
   를 헤드리스에서 잠그고, 반증 레그는 동기 요청 원복 시 RED.
5. 락스텝 등재는 후보대로 +1(`stutter_b_boot_warmup_smoke`)이되 HEAD 목록 기준으로 재작성.

## 통과로 확정된 부분 (재작업 불필요)

B-1 게이트 정밀화(`required_module_script_wait_in_flight`), B-2 라벨 빌더 peek(`_peek_cached_module`
null 반환), B-3 player-deps 키 집합 동등, B-4 아이콘 4ms 예산·`first_job` 라벨, 기존 스모크 3종
갱신. 본 트리 게이트: 경고 스캔 8파일·스모크 9/9·헤드리스 로드 GREEN, 락스텝 345/345.

## 보고 형식·완료 기준

표준 게이트 전체 + 단독 헤드리스 표(적용 전/후) + 스텝 11 라벨 분리 결과. 격리 후보 커밋 tip 을
회신하라. 착지는 관제탑이 한다.
