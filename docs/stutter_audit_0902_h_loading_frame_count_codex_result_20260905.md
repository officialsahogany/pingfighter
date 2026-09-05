# 배치 H 후보 결과 — 기능 검증, 성능 수락 보류 (2026-09-05)

**착지 보류. H8 단독 3회 실측은 0/3회이며, ≤600프레임·≤20초·H4 ≤80프레임·H5 ≤20프레임을 달성했다고 판정하지 않는다.**
처음에는 메인 에디터 PID 37292와 게임 PID 37736이 실행 중이었다. 최종 정리 중 게임은 종료됐지만 에디터는 남아 있다.
G 래퍼의 단독 환경 검사를 유지했고 사용자 프로세스를 종료하지 않았다.
일반 스모크·로드·경고·표적 Vulkan 검사는 `-AllowDuringPlay`, BelowNormal, 고유 로그를 사용하는 래퍼로 수행했다.
다른 자동화 Godot이 관측되면 다음 래퍼 실행을 기다렸다. 이 동시 사용 환경의 타이밍은 성능 수락 근거가 아니다.

## 트리와 산출물

- 편집: `D:\codex_tmp\bosspong_stutter_h_6a18664d1`.
- 후보 브랜치: `codex/stutter-h-loading-frame-count-afd52a6a8-20260905`.
- 기준: 시작 시 `6a18664d1`; 작업 중 수리 R9 착지를 확인한 뒤 **`afd52a6a8e7e654be1b74f3390ff71bcb043c314`로 갱신**.
- 측정/검증: 지정된 `D:\codex_tmp\bosspong_g_gate_4e6817c99` 재사용. 이전 `9d5817bfe` → 시작 HEAD → 위 최신 기준 + H 후보 오버레이.
- 기준 갱신은 H 변경을 파일별로 보존하고 3-way 병합해 재적용했다. 메인 WIP는 수정하지 않았다.
  R9의 새 컷인 PNG는 커밋 LFS SHA256, 메인의 실물, `.import` 일치를 확인한 뒤 기존 `.ctex`를 게이트에 시딩했다. importer를 실행하지 않았다.
- 원본 증거: `D:\tmp\stutter_audit_0902\h_loading_20260905\`. 갱신 전/후 후보 내용은 `head_refresh/`에 보존.
- 후보만 커밋한다. 메인 착지·푸시는 관제탑 소관이다. 게이트의 선재 미추적 `.uid`와 캐시는 커밋 대상에서 제외한다.

## 변경과 판정

| 요구 | 후보 변경/현재 증거 | 판정 |
|---|---|---|
| H1 | 자원 frontier가 대기하면 같은 예산 안에서 startup → item 초기화를 실행. update/ball/draw 순서, intro/PSO, 초기화/첫 redraw 장벽 유지. 실제 budgeted controller 합성 A/B는 4프레임 vs 순차 6프레임 | 기능 GREEN, 전체 로딩 절감 미측정 |
| H2 | 부트 scope 기본 텍스처 batch, 최대 8개. 기존 shared/terminal harvester와 실패 fallback 유지. 외부 cache store가 요청 소유권을 지우지 않으며, 취소/재진입 때 detached owner의 이중 get 방지 | 실제 consumer·동시 요청·터미널 소유권 GREEN; N장 vs 1장 독점 타이밍 미측정 |
| H3 | 기준 HEAD에 이미 있던 선택 캐릭터 필터를 유지. 실제 `BattleResources.prewarm_transition_textures_step` 호출에서 smasher Viper 시트 0, Viper 시트 22개 terminal texture 확인. player_deps plan은 smasher 제외/Viper 포함 | 텍스처 생산 경로 GREEN; 전체 부트 runtime 캐시 확인 미측정 |
| H4 | 액티브 helper 스크립트를 부트 초반부터 프레임당 4개 선요청. 순서/경로는 helper plan 한 곳, script-only cache만 공유하고 helper instance는 매번 생성. 실제 초기화/renderer 하위 진척으로 같은 프레임의 다음 단을 허용 | 기능 GREEN, **≤80 수락 미검증** |
| H5 | 기존 early request를 step 0 renderer 실행보다 앞당김. `resource_script_wait_frames`는 readiness가 false인 실제 엔진 프레임만 센다 | 계측 구현, 원인/≤20 미검증 |
| H6 | 텍스처 준비 후 동일 detached 노드 그래프를 main thread에서 생성하는 후보. 기존 worker 생성은 역검증 환경변수로 유지 | Vulkan 생성·재사용·reset GREEN, 성능 개선 미확정 |
| H7 | G 래퍼 `-DwellSeconds 1/3/60`, idle job 목록/완료 인덱스/첫 uncached 상태, boot texture 호출 목록, 교집합/차집합 분석 추가 | 도구 준비, dwell 비교 미측정 |
| H8 | `-Repeat`를 기존 attribution 반복 인자의 alias로 추가. 실제 선택 캐릭터, Vulkan driver, 종료/companion/프레임/벽시계/H4/H5를 검사하는 분석기 추가 | **단독 측정 차단** |

8은 기존 confirmed-menu request window와 맞춘 상한이다. 이는 boot batch의 상한이며, 부트 밖 기존 단일 슬롯 API를 제거하지 않았다.
초기 script request 4개/프레임과 item 내부 기존 request-ahead 12개도 별도다. 로딩의 FPS cap, VSync, physics tick 설정은 변경하지 않았다.

H5의 과거 `battle_resources_script_ready_poll` 호출 수는 실제 준비 대기 프레임과 같다고 볼 수 없다.
이 라벨은 이미 ready인 경우에도 매 resource step 호출에서 기록되며 `resource_step_call`과 함께 보고됐다.
스크립트 컴파일/의존 preload 비용의 몫은 새 false-only 계측을 가진 전체 부트 실측으로 확정해야 한다.

## 전·후 서브스텝 표

전 값은 [H 지시문](stutter_audit_0902_h_loading_frame_count_codex_handoff.md)의 **동시 게임 오염이 있는 과거 실판**이다.
새 후보와 동일한 환경의 기준 레그가 아니다. 약 초는 그 문서의 72 FPS 환산값이며 실행 시간 합계가 아니다.

| 스텝/서브스텝 | 전 프레임 | 전 약 초 | 후 전체 부트 프레임/초 |
|---|---:|---:|---|
| 12 active_item_runtime | 652 | 9.1 | 미측정 |
| 02 script-ready/resource-step 표본 | 448 | 6.2 | 실제 false 대기 별도 계측, 미측정 |
| 02 Viper left wall-cling | 239 | 3.3 | smasher 표적 전환에서 요청 0; 전체 부트 미측정 |
| 17 mythic cinematic host.build_poll | 236 | 3.3 | 미측정 |
| 17 active_item | 171 | 2.4 | 미측정 |
| 12 mythic_item_runtime | 151 | 2.1 | 미측정 |
| 13 runtime_perk_state | 123 | 1.7 | 미측정 |
| 13 lingpet_egg_runtime | 92 | 1.3 | 미측정 |
| 13 viper_skill_runtime | 84 | 1.2 | smasher plan 제외; 전체 부트 미측정 |
| 15 stage1_actor_renderer | 77 | 1.1 | 미측정 |
| 17 stage1_pillar_scene | 69 | 0.9 | 미측정 |
| 17 character_info_prewarm | 66 | 0.9 | 미측정 |
| 15 scoreboard_renderer | 55 | 0.8 | 미측정 |
| 17 lingpet_rail_card | 52 | 0.7 | 미측정 |
| 02 Viper right wall-flight | 51 | 0.7 | smasher 표적 전환에서 요청 0; 전체 부트 미측정 |

새 `boot_diagnostics.substeps`는 각 라벨의 프레임·호출·작업 usec, `group_frames`는 같은 그룹의 distinct 프레임을 기록한다.
같은 프레임에서 독립 작업이 겹치므로 서브스텝 프레임 수를 합쳐 전체 로딩으로 사용하면 안 된다.
렌더 driver는 설정값 추정 대신 `RenderingServer.get_current_rendering_driver_name()`의 실제 값을 기록한다.
([Godot 4.6 API](https://docs.godotengine.org/en/4.6/classes/class_renderingserver.html#class-renderingserver-method-get-current-rendering-driver-name))

## 표적 검사와 반증

- `h_real_transition.log`: H wrapper exit 0, `Smoke summary: PASS=1 FAIL=0 TOTAL=1`, `All Godot smoke tests passed.`
  실제 전환 consumer: smasher 10프레임/최대 8개/Viper 시트 0, Viper 21프레임/최대 8개/Viper 시트 22.
  이는 headless 전환 부분 경로이며 전체 게임 로딩 시간이나 72 FPS 수락치가 아니다.
- `h_reverse_boot_batch.log`: `STUTTER_H_DISABLE_TEXTURE_BATCH_FIXTURE=1`에서 wrapper exit 1, PASS=0 FAIL=1.
  두 character의 batch 최대치가 0으로 돌아가며 필수 병렬 요청 단언이 실패했다. 해당 전환 프레임은 64/67.
  Viper 호출 trace는 새 batch 경로를 계측하므로 역경로의 trace 0을 Viper 미로드로 해석하지 않는다. 환경변수는 finally에서 복구했다.
- `h_reverse_scheduler.log`: 독립 실행 비활성화 시 wrapper exit 1, 합성 A/B 6 vs 6과 같은 프레임 B 진행 단언 RED.
- `h_reverse_batch_owner.log`: 외부 cache store가 batch owner를 지우도록 한 임시 역패치에서 wrapper exit 1,
  소유권 유지와 실제 terminal texture 교체 단언 RED. 임시 소스 변경은 복구했다.
- 액티브 런타임의 직접 초기화 검사는 생산 부트의 early request lane을 우회한다. 초기 ≤80 단언은 100~137프레임에서 실패했고,
  helper request 수 20/하위 thread 비활성화/요청 순서 변경 실험은 개선 근거가 없어 원복했다.
  이후 검사는 **완전한 helper graph 생성 여부**만 검사하도록 범위를 명시했다. `h_real_transition.log`의 직접 초기화는 251프레임/3473.56ms.
  이 GREEN은 H4 수락이 아니다. 실제 부트의 `12_modules_item_runtime.00_active_item_runtime` ≤80을 반드시 별도로 확인해야 한다.

## H6 Vulkan 표적 증거

`run_stutter_h_cinematic_host_probe.ps1` → 실제 Mythic runtime의 staged prewarm → 기존 v2 host → 첫 획득 재사용 → round reset.
기본 main 생성과 worker 역경로를 모두 통과했으며 각각 같은 12개 descendant 노드 타입을 유지한다.
760×750, Vulkan 1.4.325 / Forward Mobile / RTX 5070의 PNG 2장을 직접 확인했다.

초기 캡처: 게이트 `godot/.godot/codex_captures/stutter_h_host_18064_20260905044816483/`의 `host_main.png`, `host_worker.png`, `host.json`.
로그: `host_vulkan.log`, wrapper exit 0, `STUTTER_H_HOST_OK exit=0 acceptance=targeted_functional_only`.
첫 main build 26,295us, 두 경로 build_poll 각 1프레임이었다. worker는 두 번째의 따뜻한 캐시 경로이고 companion이 있으므로
**236프레임 원인이나 main 생성의 우월성을 입증하지 못한다**. 단일 build 호출이 24ms 예산을 조금 넘은 점도 독점 cold 측정에서 확인해야 한다.
호스트 노드·셰이더·텍스처·연출 값은 재작성하지 않았다. 전체 첫 사용 ≤4ms/전투 픽셀 수락은 미검증이다.

## H7 커버리지와 dwell

현재 menu idle은 캐시가 있는 job만 최대 4개씩 전진하며 첫 uncached job에서 confirmed loading owner로 넘긴다.
`ENTRY_PREWARM_IDLE_THREAD_REQUESTS_ENABLED=false`를 유지했다. 긴 dwell 자체가 새 GPU 업로드를 보장하지 않는다.

| 목록 범위 | 소스로 확인한 관계 | 실제 교집합/차집합 |
|---|---|---|
| core/선택 캐릭터/선택 보스/선택 skill-icon texture | idle과 step 02가 같은 `get_transition_texture_prewarm_jobs` 사용 | 전체 boot trace 비교 미측정 |
| pillar, 결과 시트, landing, cut-in, mythic acquisition 3종, lingpet rail, 한미량 prologue | idle 계획의 추가 목록; 실행 구간/조건이 서로 다름 | 미측정 |
| item helper graph, audio, pillar HUD scene의 module-coupled cache | texture-only idle 목록 밖의 로딩 작업 | 텍스처 집합과 별도 분류 |

| dwell | 전체 프레임 | 벽시계 | idle 완료/전체 job | 상태 |
|---:|---:|---:|---|---|
| 1초 | — | — | — | 단독 측정 차단 |
| 3초 | — | — | — | 단독 측정 차단 |
| 60초 | — | — | — | 단독 측정 차단 |

`analyze_stutter_h_loading.py`의 coverage는 `idle_plan_and_boot_calls`, `idle_plan_only`, `boot_calls_only`,
`idle_completed_cached_and_boot_calls`의 실제 path 배열을 출력한다. Boot 호출에는 cache hit도 포함한다.

## H8 3레그

| 레그 | companion 0 | smasher S1 / dwell 1 | n ≤600 | wall ≤20s | p50 약13.9ms | 상태 |
|---|---|---|---|---|---|---|
| 1 | 미확보 | 준비됨 | — | — | — | 미실행 |
| 2 | 미확보 | 준비됨 | — | — | — | 미실행 |
| 3 | 미확보 | 준비됨 | — | — | — | 미실행 |

`run_stutter_g_matrix.ps1 -ProjectPath D:/codex_tmp/bosspong_g_gate_4e6817c99/godot -Matrix attribution -Repeat 3 -StopAtWarmup`
의 preflight가 차단됐다. `matrix_preflight.log`의 terminal: `G matrix waiting: companion Godot or F harness exists; no source/cache mutation performed`.
이 결과를 0프레임·0초 또는 3회 실패 측정값으로 대체하지 않는다.
최종 재시도 `final_matrix_preflight.log`도 preflight exit 3 / matrix wrapper exit 1이다.
`STUTTER_G_WAIT companion_processes=5 pids=37292,11644,38812,3332,36696`,
`STUTTER_G_BLOCKED exit=3 reason=exclusive_environment_required`를 보존했다. 에디터와 타 세션 자동화가 남아 있다.

## 표준 게이트 및 남은 일

- 최신 기준 H/B/boot-resource/E-rev1/mythic-acquisition/Venom 6개 GREEN (`refreshed_focused.log`).
  이 실행의 wrapper는 오기한 존재하지 않는 `battle_resources_transition_textures_smoke.gd` 1개 때문에 exit 1/PASS=6 FAIL=1이었다.
  실제 파일 `battle_resources_transition_prewarm_smoke.gd`를 포함한 다음 실행으로 교정했다.
- `refreshed_sibling.log`: transition/F-lingpet/F-victory/idle 4개, exit 0, `Smoke summary: PASS=4 FAIL=0 TOTAL=4`, `All Godot smoke tests passed.`
- `refreshed_warning.log`: 변경 GDScript 14개, exit 0, `Godot warning scan passed with no GDScript warnings.`
- `refreshed_load.log`: exit 0, `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.`
- `harness_final.log`: exit 0, `interactive-play validation guard verification: ok`, `agent harness verification: ok`.
  H smoke의 CI/pre-push 목록을 같이 등록했다. 전체 nightly/full-warning 완료를 주장하지 않는다.
- PNG import 선호 검사: 후보와 H를 걷어낸 `6a18664d1` 모두 동일한 28개 PNG `.import` 부재로 RED (`old_base_red.log`).
  이전 boot-resource의 두 RED도 순정 기준에서 재현됐고 최신 R9 반영 후 GREEN이다. 관련 자산을 임의 삭제하거나 importer로 덮지 않았다.
- H/idle 일부 headless 종료에 ObjectDB 경고가 남는다. wrapper의 serious-error 통과와 별도로 보존하며, 모든 종료 누수 해결을 주장하지 않는다.
- 분석기 self-test GREEN: 한계값, companion 오염, 벽시계 초과, 누락된 부트 세부 자료, headless/OpenGL, coverage 집합 검증.

최종 후보의 소유권 보강 후 `final_owner.log`는 exit 0, `Smoke summary: PASS=2 FAIL=0 TOTAL=2`, `All Godot smoke tests passed.`
실제 전환은 smasher 13프레임/Viper 20프레임, 각 최대 8개, Viper 시트 호출 0/22를 다시 확인했다.
`final_owner_warning.log`는 변경 2개 exit 0/무경고, `final_owner_load.log`는 exit 0/`Godot headless load check passed.`이다.
R9 기준 Vulkan 재검사 `host_vulkan_final.log`도 exit 0/`STUTTER_H_HOST_OK`이며 main build 21,851us, poll은 양쪽 1프레임이었다.
두 번째 캡처는 `stutter_h_host_22396_20260905050846060/`에 보존한다. 이 값 역시 성능 수락에는 사용하지 않는다.
driver 계측 교정 후 변경 도구 2개 warning scan도 GREEN (`driver_warning.log`).
마지막 표적 Vulkan wrapper exit 0 (`driver_vulkan.log`), `stutter_h_host_16376_20260905051131937/host.json`의
`rendering_driver="vulkan"`, `failures=[]`를 확인했다. `git diff --check`와 후보/게이트 23개 경로 내용 대조도 GREEN이다.

**남은 수락:** 독점 G 3레그와 동일 조건 전·후 서브스텝, dwell 3/60, 전체 Viper 부트, H4/H5 실측,
H6 cold main/worker 비교, 배치 F 첫 사용 component max 회귀, 관제탑 요청 사용자 실플레이.
성능 수락 전에는 후보를 착지하지 않는다.
