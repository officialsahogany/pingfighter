# 배치 F 수정6 — 부트 오너 수리 및 측정

정본: `stutter_audit_0902_f_rev6_boot_stalls_codex_handoff.md`.
기존 트리 `D:/codex_tmp/bosspong_stutter_f_rev5_365fcf63b` 재사용.
브랜치 `codex/stutter-f-rev6-85d002728-20260909`, 기준
`85d002728b1c61b3100feef0c42acb83f648e1b2` (수정6 지시문).
착지 `0abc98618` 및 기존 후보 `13758f7c3`와 기준의 Godot 트리는 동일하다.
본 트리 편집/착지/푸시는 하지 않는다. 증거 루트는
`D:/tmp/stutter_audit_0902/f_rev6_20260909`.

## 판정 상태

- F5-1/F5-2의 과거 수용 증거 및 수정5 최종 실패 표는 보존한다.
  수정6의 변경 소스에 대한 수용 근거로 자동 승계하지 않는다.
- F6-1 구현 및 외부 예약 경계 보완 후 표준 스모크 17/17, touched warning 14/14,
  헤드리스 PASS (`standard_03_gates.json`). 세 오너 역픽스처는 각각 RED
  (frame 4, intro 3, resource 2개 의도한 assertion). 세 오너 각각 교차 2쌍을 수집했으나,
  frame B1 및 resource 네 레그의 대량 Git/LFS IO 경합은 별도 제외한다. 재측정 예정.
- F6-2 정상판에서도 외부 Git/LFS 대량 IO와 동시에 49.661/55.135초를 재현했다.
  아래 동시 호스트 관측과 사전/실행 중 IO 가드를 추가했다. 과거 F5 L2의 원인은 소급 확정하지 않는다.
- F6-3 포팅 헝크 표 작성 완료. 상대 WIP 편집 및 오너에게 메시지 발송 없음.
- F6-4 새 정본 8레그 미측정/환경 차단. 부트 포함 전체 로그 ≥250ms 창은 **8/8 레그 0**이 필요하다.
  사용자 F5 체감 요청 조건은 아직 충족하지 않았다.

### 06:16 KST 이어받기

격리 커밋: `71b4bc731` 세 부트 오너/계측/역픽스처,
`b69234a37` 완료 script의 외부 reservation 순서 보완,
`9d6951a88` 외부 Git/LFS IO 측정 가드. 마지막 커밋 이후 Godot 런타임 소스 변경 없음.
`standard_03`의 runtime proof를 유지하고 PS 가드 unit/역픽스처, PS parser 5파일,
committed inventory (`inventory_02.log`, tests 446, allowed missing 7, new/stale/errors 0),
CI/pre-push lockstep 및 scoped diff 검사를 추가했다. 전체 nightly PASS로 확대하지 않는다.

`resource_cross_02`는 06:10:23–06:16:52에 사용자 에디터 PID 31204 및 사용자 게임
PID 2780, 중간의 타세션 레인 점유를 기다렸으며 **획득 토큰 0 / 시작 레그 0**이다.
자기 대기 셸 PID 40160만 신원 확인 후 종료했다. 사용자 프로세스 종료/타세션 플래그
삭제는 없었다 (`resource_cross_02_cancelled_wait.json`). 부분 레그 또는 코드 실패로 세지 않는다.

잔여 실행기는 증거 루트 `resume_remaining.ps1`에 준비했다. 새 `-TagPrefix` 및
현재 격리 HEAD 40자리 `-ExpectedSourceHead`를 주면 resource/frame/intro 각 A/B/A/B를
새 IO 가드로 수집하고, 정상 레그에 ≥250ms 창이 있으면 원인 검토 지점에서 멈춘다.
세트 사이 10분 RELEASE 뒤 S1–4×2 fresh 120초/details OFF 정본을 수집한다.
현재까지 이 잔여 실행기는 **미실행**이며 parser만 통과했다. 그 결과를 열어
Vulkan 캡처, 오너별 수치, 8레그 seal을 검토한 뒤 보고서를 갱신해야 한다.
`resource_cross_01`의 네 PNG는 실제 열어 확인했으며 성능 경합 판정과 분리한다
(`resource_cross_01_visual_review.json`).

## F6-1 오너 및 계측 경계

등록 수는 347→349 (frame/warmup 두 스크립트 추가), audio 214/texture 59/
synthetic frames 4 유지. `verify_agent_harness`의 storage lifecycle 도구 3개 및
문서 owner route 누락 4건은 수정5에도 있던 기준 RED로 분리한다.

1. `battle_resources_script_wait`는 호출 전 cached instance 부재로 붙인 라벨이었다.
   수정5 S4 진단의 같은 창에는 `boot.texture_jobs.request_window` 403.8/783.0ms가
   포함됐다. 따라서 318/263ms를 전부 스크립트 대기라고 단정할 수 없다.
   상태 라벨을 `battle_resources_not_instantiated`로 정정하고 script request,
   status poll, terminal get, sync load, main instance new와 texture disk metadata,
   storage admission, native request를 따로 기록한다.
2. 확정 선택의 요청 목록에서 frame/warmup/resource를 먼저 등록한다.
   직접 전투 진입은 `battle_boot_frame_preparation`이 registry 요청/폴링으로 보완한다.
   frame/warmup의 detached RefCounted 생성은 기존 인스턴스 worker에서 진행한다.
   준비 전 idle/physics/input은 진입하지 않으며 draw는 기존 로딩 화면을 cached getter로 소비한다.
3. intro 최초 readiness와 warmup lookup을 분리한다. 기존 readiness는
   `get_instance(battle_boot_warmup_controller)`로 이어지므로 콜드 생성이 가능했다.
   준비 장벽이 정상 intro 진입 전에 이를 완료한다. 준비 루프, script pump 및
   텍스처 요청 루프는 24ms 협력식 경계를 둔다. 이미 시작한 네이티브 호출을
   중간에 끊을 수는 없으므로 단일 호출의 초과는 별도 계측 대상으로 유지한다.
4. Godot 공개 로더 API는 GDScript 내부 compile mutex 대기와 엔진 내부 디스크 IO를
   직접 분리해 주지 않는다. 네이티브 Script 호출 지연을 곧바로 compile lock으로
   명명하지 않는다. 위 하위 라벨과 동시 호스트 기록으로 관측 가능한 오너부터 판정한다.

### Frame controller 교차 (소스 `71b4bc731`)

`frame_cross_01_driver.json`, `frame_cross_01_owner_analysis.json`,
`frame_cross_01_s4_boot_analysis.json`. 05:13:08–05:18:52 KST, fresh Vulkan
S4 B/A/B/A, details ON, 각 전투 5초. 단독 Godot/BelowNormal, wrapper/engine exit 0,
serious errors 0, 레인 자기 토큰 삭제 및 caller priority 복구. 정상판 두 레그
전체 ≥250ms 창 0. 네 760×750 PNG를 실제 열어 확인
(`frame_cross_01_visual_review.json`). 정본 120초 8레그를 대체하지 않는다.

| 레그 | draw frame lookup ms | 동기 Script load ms | main `new()` 수 | playable 초 | 전체 ≥250ms 창 |
|---|---:|---:|---:|---:|---:|
| B1 frame 역픽스처 | 1443.283 | 1442.604 | 1 (17µs) | 51.670 | 2 |
| A1 정상 | 0.016 | 0 | 0 | 26.415 | 0 |
| B2 frame 역픽스처 | 243.550 | 242.724 | 1 (14µs) | 26.321 | 1 |
| A2 정상 | 0.017 | 0 | 0 | 26.288 | 0 |

콜드 비용의 대부분은 동기 Script load였으며 `new()` 자체는 14/17µs다.
정상판의 main-thread boot preparation 최대는 0.468/0.485ms였다.
즉 해당 비용을 정상 draw에서 제거했고 preparation의 단일 큰 main-thread 생성으로
그대로 옮기지 않았다. B1의 다른 창은 stage-runtime mythic 준비 352.2ms로 기록됐다.
후속 호스트 IO 분류에서 B1은 경합 29건이 확인됐다. 원본 표를 보존하되 해당 쌍을
독점 환경 수용 근거에서 제외한다. B2/A2는 해당 경합 기록이 없었다.

### Intro readiness 교차 (소스 `71b4bc731`)

`intro_cross_01_driver.json`, `intro_cross_01_owner_analysis.json`,
`intro_cross_01_s4_boot_analysis.json`. 동일한 fresh S4 B/A/B/A, details ON,
5초, 단독/BelowNormal. 네 wrapper/engine exit 0, serious errors 0, 자기 토큰
해제/priority 복구. 네 PNG 실제 확인 (`intro_cross_01_visual_review.json`).

| 레그 | 최초 readiness ms | main warmup `new()` 수 | process.frame.total 최대 ms | playable 초 | 전체 ≥250ms 창 |
|---|---:|---:|---:|---:|---:|
| B1 intro 역픽스처 | 181.964 | 1 (19µs) | 300.148 | 29.919 | 1 |
| A1 정상 | 0.156 | 0 | <250 | 27.236 | 0 |
| B2 intro 역픽스처 | 188.940 | 1 (26µs) | 278.573 | 27.424 | 1 |
| A2 정상 | 0.126 | 0 | <250 | 27.304 | 0 |

B1의 동기 warmup Script load는 181.535ms였다. 정상 두 레그에는 동기 load/new가
없고, main-thread preparation 최대는 0.459/1.301ms다. `process.frame.intro`의
최대는 B 235.870/224.738ms, A 177.241/187.419ms: 다른 워밍업 작업의 최대를 포함하므로
이 상위 최대를 warmup getter 단독 비용으로 재명명하지 않는다.
네 레그의 사후 Git/LFS IO 경합 검출은 0건이다. 당시 호스트 샘플은 CPU 상위 18개
프로세스만 담았다는 한계가 있으며, 최종 정본에는 별도 전체 Git 집합 가드를 적용한다.

### Resource 요청 교차 (소스 `b69234a37`, 경합 진단)

`resource_cross_01_driver.json` 및 `resource_cross_01_owner_analysis.json`.
fresh S4 A/B/A/B, details ON, 각 전투 5초. wrapper/engine exit 0,
serious errors 0이나 네 레그 모두 외부 대량 Git/LFS IO와 겹쳤다.

| 레그 | 요청 창 최대 ms | intro 최대 ms | playable 초 | 전체 ≥250ms 창 |
|---|---:|---:|---:|---:|
| A1 정상 | 38.396 | 453.586 | 49.661 | 3 |
| B1 resource 역픽스처 | 363.022 | 1235.473 | 55.752 | 7 |
| A2 정상 | 82.515 | 466.434 | 55.135 | 6 |
| B2 resource 역픽스처 | 688.135 | 688.898 | 53.887 | 2 |

24ms 경계는 다음 native 요청을 시작하기 전에 양보한다. 진행 중 단일 native 호출의
24ms 초과까지 선점하지는 않는다. 요청 묶음 감소는 관측했지만 이 네 레그를
깨끗한 환경의 교차 수용 및 부트 전체 수용 증거로 사용하지 않는다.
정상판 frame/warmup main `new()`는 모두 0, preparation 최대 0.479/0.628ms였다.

### 후속 외부 예약 경계 보완

완료 job의 빠른 반환을 외부 reservation 검사 앞에 놓으면, 재진입한 외부 오너가
예약한 경로를 먼저 소비할 수 있었다. 실제 `reserve_external → is_ready → release_external`
검사를 기존 H rev1 ownership smoke에 추가하자 `completed_reservation_red_02.log`에서
정확히 해당 1건이 RED (wrapper exit 1)였다. 예약 검사를 먼저 수행하도록 기존 순서를
보존한다. 첫 RED 시도는 다른 레인으로 인해 실행 전 차단됐으며 코드 RED로 세지 않는다.
Frame/intro 교차의 direct-entry 경로는 external reservation을 호출하지 않는다
(`reserve_external` 실제 호출자는 `battle_transition_prewarm`의 menu script bundle뿐).
후속 변경 소스의 최종 정본 8레그는 별도로 다시 측정한다.

보완 후 `standard_03_gates.json`: focused smoke 17/17, touched warning 14/14,
graceful headless load, 각 wrapper exit 0. 등록 한도 역픽스처는 정확한 `script`
값으로 `699`개 등록을 넣어 1건 RED (`budget_reverse_03_driver.log`); 앞선 드라이버의
`1`/`scripts` 인자 오류로 나온 GREEN은 역픽스처 증거에서 제외한다.

## F6-2 선행 이상치 증거

| 소스/조건 | S4 playable 초 | 전체 ≥250ms 창 | 의미 |
|---|---:|---:|---|
| F5 정본, details OFF, 120초, L1 | 26.530 | 0 | 정상 레그 |
| F5 정본, details OFF, 120초, L2 | 49.190 | 3 | 수정6 조사 대상 |
| F5 후속 진단, details ON, 5초, L1 | 61.968 | 10 | 같은 소스에서도 지연 재관측; 정본과 조건 다름 |
| F5 후속 진단, details ON, 5초, L2 | 35.817 | 3 | 진단 내 분산 |

F5 진단 종료 전후 host snapshot에는 Pages/sec 증가와 타세션 git-lfs 작업이
기록됐으나 정본 S4 L2와 동시 기록이 아니므로 정본 레그를 오염 처리하거나
외부 경합을 확정 원인으로 삼지 않는다. 수정6은 fresh process/동일 import cache,
레인 독점/BelowNormal/host telemetry를 고정하고 관측 수와 playable 분산을 추가한다.

수정6 첫 frame 역픽스처 B1에서 51.670초를 재관측했다.
`frame_cross_01_host_analysis.json`의 B1/ A1/ B2/ A2
평균 CPU는 36.3/33.5/34.5/30.9%, 평균 Pages/sec는
26564/260/409/199, 평균 실제 disk read MB/s는 63.69/3.31/1.28/0.38이었다.
가용 RAM은 모두 평균 약 9.4GB로 비슷했다. 높은 Pages/sec는 mapped-file hard
fault도 포함하므로 pagefile swapping이라고 단정하지 않는다. B1 23개 host sample 중
1개 수집 오류도 보존했다. D:는 Samsung PSSD T7 Shield/USB, 물리 RAM 약 31GB,
논리 CPU 16개 (`host_storage_context.json`). 이 관찰은 disk/cache 상태의 후보 증거이며
역픽스처와 환경이 함께 달라졌으므로 25초 차이를 frame 수리만의 효과라고 주장하지 않는다.

후속 resource 정상 A1/A2는 같은 수리 소스에서 각각 **49.661/55.135초**로,
49.2초급 이상치를 정상판에서도 재현했다. 네 resource 레그에서 Git/git-lfs 논리 IO
32MiB/s 이상 샘플은 각각 32/45/63/47건이었다 (`*_io_classification.json`).
git-lfs 최대 관측은 약 301MB/s이며, 05:51:19 KST에는 가용 RAM 4385MB,
Pages/sec 58914, PageReads/sec 2192, 물리 C: read 80.55MB/s 및 D: write 62.62MB/s가
동시에 관측됐다. 외부 명령은 `git add --sparse --pathspec-from-file=- --pathspec-file-nul`
및 그 `git-lfs filter-process`였으며 이 세션은 이를 실행하거나 종료하지 않았다.
논리 IO에는 파이프도 포함되므로 이를 그대로 물리 디스크 처리량으로 부르지 않는다.
이 동시 경합이 재현 조건이라는 관측은 확보했지만, 당시 동시 텔레메트리가 없는
수정5 정본 L2의 개별 지연을 같은 원인으로 확정하지 않는다.

| 수정6 정상판 관측 조건 | 관측 수 | playable 초 범위 | ≥49.2초 수 |
|---|---:|---:|---:|
| frame/intro 교차 A, details ON, S4 5초, 사후 대량 IO 검출 없음 | 4 | 26.288–27.304 | 0 |
| resource 교차 A, details ON, S4 5초, 대량 IO 동시 기록 | 2 | 49.661–55.135 | 2 |
| 새 정본, details OFF, S1–4 각 120초 | 0 | 미측정 | 미판정 |

**정본 레그의 부트 시간 분산**은 새 8레그 결과가 필요하다. 위 진단 표를 정본
분산으로 대신하지 않는다. 가드는 경합이 큰 레그의 수용 혼입을 막는 조치이며,
외부 대량 IO 중 모든 부트 작업을 250ms 아래로 유지한다고 증명한 것은 아니다.

### F6-2 측정 환경 가드

`run_stutter_f_probe.ps1 -RequireQuiescentIo`는 프레임 수치와 독립인 사전 기준,
Git/git-lfs **32MiB/s 이상 논리 IO**를 실행 전 및 실행 중 약 2초마다 검사한다.
프로세스 성능 카운터 조회 실패도 fail-closed다. 모든 Git 인스턴스를 조회하므로
기존 호스트 샘플의 CPU 상위 18개 제한과 분리된다. 경합이면 시작을 보류하거나
실행 중 레그를 무효 처리하고 자기 측정 자식만 종료한다. 사용자/타세션 프로세스는 보존한다.
외부 driver v3는 같은 기준으로 30초 조용한 구간을 확인한 뒤 자기 토큰을 획득하며,
세트 종료 시 자기 플래그 삭제 및 10분 RELEASE를 유지한다.

가드 unit 5개 PASS (`io_guard_green_01.log`). 가드를 무조건 통과시키는 역픽스처는
대량 IO 차단 assertion에서 RED (`io_guard_reverse_01.log`, wrapper exit 1) 후 복구했다.
실제 preflight는 당시 IO가 끝나 정상 통과했다 (`io_live_preflight_01.log`);
이를 실제 대량 IO 차단의 런타임 증거라고 주장하지 않는다. CI/pre-push에 같은 검사를 등록했다.
`harness_02.log`의 4건은 앞서 분리한 storage lifecycle 기준 RED와 동일하다.

## F6-3 포팅 헝크표

다음 표는 2026-09-09 04:58:59 KST의 본 트리 HEAD `a1cadf47d2`와 네 WIP
스냅샷을 기준으로 한다. 전체 원문과 SHA-256 및 정확한 unified hunk는
증거 루트의 `porting_source_snapshot.json`, `*_landing.patch`,
`*_wip_vs_landing.patch`, `main_wip_*.gd`에 보존했다.
`old/new` 범위는 **`git diff 0abc98618^ 0abc98618`**의 좌표이며,
WIP 좌표는 해당 스냅샷의 좌표다. 파일 전체 덮어쓰기는 요청하지 않는다.

| 대상/포팅 오너 | 착지 헝크 old → new | 현재 WIP 대응 위치 | 포팅 내용과 이유 |
|---|---|---|---|
| `scripts/stages/stage1/stage1_pillar_background.gd` / Stage1 pillar 소유자 | `38,10 → 40,7`; `91,6 → 103,11`; `109,6 → 126,7` | 43–47 `_prewarm_assets_step_index`/`_init`; 102–103 case 4; 121–122 `reset` | `_init`의 `ambient_state.init_state()` 삭제, `_ambient_state_initialized=false` 추가, 선택 Stage1 prewarm case 4에서 1회 init 후 true, 명시 reset 후 true. 타 스테이지 registry 생성이 전역 gameplay RNG를 소비하지 않게 하며 기존 explicit reset 의미 보존. WIP의 중앙 frame director 연동 및 새 prewarm 단계는 유지. |
| 같은 파일 / Stage1 pillar 소유자 | `1,5 → 1,7`; `68,6 → 67,19` | 파일 상단; 71 `prewarm_assets_step` | FBootTrace const 및 실제 단계 번호를 캡처하는 wrapper를 복원. WIP의 새 마지막 단계까지 기존 step body를 그대로 감싸야 한다. |
| `tests/stage1_pillar_background_prewarm_smoke.gd` / Stage1 pillar 소유자 | `2,6 → 2,7`; `33,22 → 34,51`; `58,6 → 88,53` | 33 `_verify_stage1_background_prewarm_completes`; 60 다음 검증 함수 앞 | Ambient preload, cold constructor RNG tail 동일, init 전 나비 없음, case 4의 seeded 상태/RNG 동일, 나비 4개, repeated prewarm 무재추첨, explicit reset 의미 검증과 `_ambient_snapshot`/`_take_rng_tail` 복원. WIP가 추가한 마지막 prewarm 단계 완료 조건을 삭제하지 않는다. |
| `scripts/resources/battle_resources.gd` / transition texture 오너 | `1,5 → 1,7`; `379,6 → 381,15`; `397,10 → 408,14` | 389 `prewarm_transition_textures_step`; 402 `prepare_transition`; 411 `get_step_index` | FBootTrace const/step wrapper 및 jobs.build/request_window 계측을 새 `_transition_texture_prewarm_controller`의 단계 값에 매핑. 삭제된 구 `_transition_texture_prewarm_step_index` 필드를 다시 만들지 않는다. |
| 같은 파일 / transition texture 오너 | WIP 역차분 `1,12 → 1,22`; `371,25 → 373,20`; `402,27 → 399,16`; `462,15 → 447,6` | 375 reset; 402 새 transition-key 준비; 첫 실제 texture step 전 | WIP에서 빠진 `_boot_texture_request_jobs`, index/reset, `get_transition_texture_prewarm_jobs(context)` 등록 및 `_request_boot_transition_texture_window()`를 새 transition 오너의 상태로 옮겨 복원. 이는 `0abc` 부모에도 있던 배치 기능이므로 착지 diff만 적용하면 누락된다. 등록은 캐시 키 변경 시 1회, 배치 활성 중 요청 창을 pump하되 기존 소비 순서 유지. 수정6의 24ms 경계와 요청별 하위 라벨도 함께 포팅 필요. |
| 같은 파일 / transition texture 오너 — terminal ownership | WIP 역차분 `712,89 → 651,13` | 새 `battle_transition_texture_prewarm_controller.gd` 44 `prewarm_texture_spec_step`, 65 native request, 76 `_update_threaded_job` | 기존 batch branch를 새 오너의 소비 경로에 함께 이관한다: 배치 활성 또는 `is_texture_batch_requested(path)`이면 `ProjectResourceLoader.prewarm_texture_threaded_step(path, "", "", 0, 0, false, prefer_imported)`의 done/texture를 소비하고 return. 새 controller의 직접 native request/get과 같은 경로를 중복 소유하지 않는다. 배치 등록만 복원하면 requester/terminal-get 소유권이 갈라진다. clear-fallback/clear-boss spec의 기존 분기도 유지. |
| `scripts/hud/character_info_overlay_prewarm_text_utils.gd` / character-info 텍스트 소유자 | `1,5 → 1,7`; `110,13 → 112,19`; `151,10 → 159,13` | 상단 LanguageSettings const 옆; 112 config lookup; 119 snapshot; 153 text entry | FBootTrace const를 LanguageSettings와 함께 유지하고 config lookup/snapshot/개별 text entry의 begin/finish를 복원. const만 추가하면 WIP에서 제거된 호출 라벨은 돌아오지 않는다. WIP의 텍스트 번역/줄바꿈 헝크는 유지. |

포팅 후 필요한 증거: Stage1 prewarm/RNG smoke, F boot split smoke, Loading I 등록 수
tripwire 및 H rev2 texture ownership smoke, touched warning/headless/diff, 새 구조의
fresh boot 계측. 이 세션의 격리 브랜치 수치는 포팅 뒤의 본 트리 WIP 조합까지 증명하지 않는다.
