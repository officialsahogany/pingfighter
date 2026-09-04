# 끊김조사 0902 배치 F 수정1 — 후보 검증 기록 (2026-09-05)

상태: **작업 중 / 착지하지 않음 / 성능 합격 아님**. 이 문서는 측정·검증이 진행되는 동안 갱신한다.

## 1. 기준과 변경 경계

- 지시문: `stutter_audit_0902_f_rev1_codex_handoff.md`, 원 지시문 F1~F8.
- 재기반 HEAD: `ce663e4cf980ac1a007d723093c575db525e28aa`.
- 보존 후보: `f6f303ef8eda151400989c9aba3d46cd9d49d1a4` (이전 후보는 수정하지 않음).
- sparse 편집: `D:\\codex_tmp\\bosspong_stutter_f_rev1_ce663e4c`.
- 단일 full gate: `D:\\codex_tmp\\bosspong_f_gate_ce663e4c`, 동일 HEAD에서 LFS smudge 허용. 형제 .godot 복사 없음.
- (a) 계측, (b) 보상 캐시, (c) 영물 전환 프리웜을 분리한다. 커밋·게이트 해시는 완료 후 아래 기록.
- 본 트리의 WIP 5경로, E 수정1, LiveGate, 관제탑 소유 잠복 오류 2경로는 수정하지 않는다.
- 사용자 게임/에디터 종료·본 트리 착지·push 없음. 현재 실행 중인 외부 Godot와 경쟁하는 측정은 진단용이지 무경합 성능 합격이 아니다.

## 2. 정본 보존 로그 재계산 (F8 포함)

원본 `D:\\tmp\\stutter_audit_0902\\live_play_20260905_0126\\godot.log`.
SHA-256 `b6c8c14d82307b11a37a4f8449ad45749ea2bb4feb9c5a6f426262dbc0caff3a`.
총 Samples 1086, 유효 588, 더블링 360 (61.2%).
정의: Samples의 `00.playfield_frame_total n >= 100`, `process.shell.delta max >= 27776us`, S1~4 각각 <15%.
다음 표의 후 값은 자동 하네스 또는 사용자 측정을 실제로 완료한 경우에만 채운다. 미측정을 0으로 대체하지 않는다.

| 스테이지 | 전 유효 창 | 전 더블링 창 | 전 비율 | 전 판정 | 후 |
|---|---:|---:|---:|---|---|
| S1 | 96 | 18 | 18.8% | 정식 FAIL | 미측정 |
| S2 | 75 | 21 | 28.0% | 정식 FAIL | 미측정 |
| S3 | 151 | 93 | 61.6% | 정식 FAIL | 미측정 |
| S4 | 72 | 67 | 93.1% | 정식 FAIL | 미측정 |
| S5 | 75 | 56 | 74.7% | 확장 FAIL | 미측정 |
| S6 | 82 | 70 | 85.4% | 확장 FAIL | 미측정 |
| S7 | 37 | 35 | 94.6% | 확장 FAIL | 미측정 |

### 컴포넌트: 전체 / 정본 더블링 교집합

건수는 max >=8ms인 **라벨-창**이며 원인별 사건 수가 아니다. 같은 창의 여러 max가 같은 프레임이라고 주장하지 않는다.

| 라벨 | 전체 건수 | 교집합 건수 | 전체 max ms | 교집합 max ms | 후 |
|---|---:|---:|---:|---:|---|
| `physics.items.active_runtime` | 3 | 2 | 6833.231 | 39.742 | 미측정 |
| `physics.scoreboard_result.victory_presentation` | 8 | 7 | 1188.916 | 374.490 | 미측정 |
| `draw.scene.tower_reward_pick` | 89 | 31 | 122.902 | 122.902 | 미측정 |
| `physics.lingpet.prewarm_step` | 2 | 0 | 594.829 | 해당 없음 | 미측정 |
| `process.frame.stage_transition_loading.step.6` | 7 | 0 | 962.755 | 해당 없음 | 미측정 |
| `draw.pillar_overlay.hud` | 3 | 1 | 320.495 | 20.705 | 미측정 |
| `draw.scene.playfield` | 43 | 15 | 68.171 | 14.762 | 미측정 |
| `draw.scene.pillar_scene` | 3 | 2 | 52.618 | 9.191 | 미측정 |
| `draw.scene.post_pillar_hud` | 6 | 2 | 11.200 | 9.830 | 미측정 |
| `physics.update_driver.flow_update` | 210 | 127 | 6837.172 | 89.997 | 미측정 |

### 정지 보완 지표

- playfield 키가 실제로 있는 n<100 창: **177**. 그 창의 선행 Boundary **monitor proc max 233.83ms**, Boundary 누락 0.
- playfield 키 자체가 없는 창: **321**. 이를 측정된 n=0 전투로 간주하지 않는다. 전체 제외 창은 498.
- delta를 제외한 컴포넌트 max >=250ms: **262 라벨-창 / 37 서로 다른 창**. playfield 관측 창에 한정하면 69 라벨-창.
- 부모/자식 라벨은 중복되므로 합산 정지 횟수나 총 정지 시간으로 해석하지 않는다. 엔진 delta와 실제 단조시각 벽시계도 구분한다.
- 전체 라벨별 건수·최댓값은 아래 부록, 정확한 창/행 목록은 재현 명령의 `freeze_metrics.component_ge_250ms_hits`.

재현: `py -3 godot/tools/analyze_stutter_f_samples.py <원본 로그>`.
분석기 자체 정·역경계 검사: exit 0, `analyze_stutter_f_samples: self-test ok`.

## 3. R2 링 WIP 비교와 선택

비교 입력: `D:\\tmp\\stutter_audit_0902\\f_rev1_inputs\\main_wip_battle_perf_logger_ring_wiring.patch` (읽기 전용).

| 계약 | 본 트리 WIP 변형 | 후보 정본 / 수정1 선택 |
|---|---|---|
| 수집 퍼널 | _store_sample | 같은 단일 퍼널 유지. 다른 수집 입구 만들지 않음 |
| 활성 게이트 | 로그 게이트 + env/flag, 지연 할당 | 동일. 비활성 시 시계·배열·파일 작업이 없다는 한국어 계약 주석 흡수 |
| 전투 시작/대상 stage | 없음, 활성 즉시 수집 | arm_frame_ring_for_battle와 ring_target_stage 보존. 부트가 링을 먼저 얼리는 것 방지 |
| 시간 귀속 | 기존 링 구현에 의존 | 다음 process delta 경계로 직전 구간 닫기. 같은 구간의 process.shell.total·physics ticks·draw 합산 |
| 덤프 연결 봉인 | 헬퍼 존재만으로는 부족 | 실제 logger.record_value_sample -> _store_sample -> battle retirement 파일을 읽어 1개 프레임 검증. 연결 제거 시 빈 덤프 RED 요구 |
| 추가 하위 계측 | 없음 | 명시적 ring 활성 + 선택 라벨에서만 고정 Packed 배열. 프레임 ID/단조시각으로 components join. zero-call 행 포함 |
| freeze 보완 | 엔진 delta | v3 TSV wall_usec를 별도 저장. delta와 동일시하지 않음 |

본 트리 WIP의 교체/3-way는 관제탑 권한이며 이 후보에서 실행하지 않는다.

## 4. R3 동일 full gate 기준/후보 비교

독립 windowed editor import 완료: wrapper exit 0,
`UID_IMPORT_SEED_BASELINE_RED exit=0 serious_errors=23 priority=BelowNormal`.
기존 테스트 5개(pokhwatan, dynamite renderer, mokrin transform registration, void phantom, training timing)의
누락 API/상수 파싱 오류가 있었다. 관련 파일은 수정하지 않았다. 임포터가 정규화한 UID 2줄만 원래 HEAD 값으로 복원한 뒤
`git diff --quiet HEAD` exit 0을 확인하고 다음 pristine 게이트를 실행했다.

| 게이트 | pristine HEAD | (a) 단독 | (b) 단독 | (c) 단독 |
|---|---|---|---|---|
| victory_highlight_replay_smoke | GREEN, exit 0 | GREEN, exit 0 | 대기 | 대기 |
| battle_boot_resource_prewarm_smoke | RED, exit 1, 아래 2개 단언 | 같은 2개 RED | 대기 | 대기 |
| feedback14_upgrade_card_ui_smoke | GREEN, exit 0 | GREEN, exit 0 | 대기 | 대기 |
| 보상 Vulkan QA | RED, exit 1, Z16 raw/effective | production/QA 파일 변경 없음 | 대기 | 대기 |
| headless load | GREEN, exit 0 | GREEN, exit 0 | 대기 | 대기 |
| touched warning scan | 해당 없음 | GREEN, exit 0, 16개 + 하네스 2개 재검사 | 대기 | 대기 |

기존 부트 단언: `loading-screen textures should use the staged threaded path instead of freezing step zero`,
`the shared impact burst cache must not repeat an 18-ray search for every boot-time pixel`.
이 둘은 full tree pristine에서 재현되어 관제탑 수리 캠페인으로 넘긴다.
이전 후보의 리플레이 오류 재현 주장은 **현재 재기반 HEAD에서는 재현되지 않음**으로 정정한다.

(a) 집중 6개: ring, frame-flow labels, item update, item slot polling, full replay, victory-start.
wrapper exit 0, `Smoke summary: PASS=6 FAIL=0 TOTAL=6`, `All Godot smoke tests passed.`
실제 `_store_sample -> observe_sample` 연결을 제거한 gate-only 패치에서는 wrapper exit 1,
`FAIL: logger funnel bridge missing must produce zero dumps and fail`, `battle_perf_frame_ring_smoke: FAILED`.
즉시 연결 복원 후 exit 0, `battle_perf_frame_ring_smoke: ok`와 1개 프레임을 담은 실제 덤프 확인.
경고 최종 라인 `Godot warning scan passed with no GDScript warnings.`
헤드리스 최종 라인 `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.`
CI/pre-push에 ring·victory-start를 같은 위치로 등록. verifier exit 0, `agent harness verification: ok`.

보상 업그레이드 raw/effective 계약은 최신 `feedback18_display_and_fusion_rate_codex_handoff.md` BD-1의
owner_raw_projection: 강화 모달은 버프 전 raw, 전투/TAB은 effective. 이전 feedback13/14 문서와 구분한다.
기존 QA의 raw 2/effective 3 기대값 변경은 pristine 실행 결과와 이 근거를 붙인 후에만 한다.

## 5. R4 자동 측정 경로와 현재 한계

- `run_stutter_f_probe.ps1`: AllowDuringPlay, BelowNormal 확인, 고유 log/output, APPDATA 격리, finally 환경·우선순위 복구.
- 보상 probe: 기존 QA 선택지 3세트, 실제 BattleSceneDrawer -> VictoryLootPhaseState -> TowerRewardPickState -> production renderer.
  20 warm + 200 실제 draw, p95 nearest-rank, 760x750 capture는 측정 구간 밖. cache reverse는 동일 코드의 재사용 분기만 끈다.
- 전투 probe: 실제 main.tscn / confirmed-loading owner. F1 실제 획득 정책 + 키 입력 첫 사용,
  F2 match point + production score-event, F4 actual tower transition + 실제 영물 fixture, F5 반복 serve fixture.
- 프레임 링 결과는 `--ring <frames.tsv>`로 분석. 시각/ID 불일치·누락 zero-call 행은 RED. 창 평균 p95와 섞지 않는다.
- 신규 하네스의 수집 성공 marker도 성능 씰 통과와 별개다.
- 역사적 6.8초의 아이템 키는 보존 로그에 없다. 새 실행에서 유사 스파이크가 나와도 시간 정렬/역검증 없이 그 과거 사건의 원인이라고 확정하지 않는다.

### 실제 전투 첫 실행과 기준 결함 (성능 수치 무효)

실행 산출물: full gate의 `.godot/codex_captures/stutter_f_probe_battle_8792_20260904211747413/`.
새 프로세스·실제 smasher S1·grenade 획득/키 입력. 플레이 가능까지 82.766초,
아이템 leaf 1회/140us와 링 103프레임을 실제 수집했다. 그러나 기존 코드의
`ball_frame_motion_controller.gd:525`가 **4인자**를 보내고
`smasher_overdrive_state.gd:70`는 **3인자**만 받는다. 두 파일 모두 HEAD 대비 diff 0.
이 오류가 165회 발생하고 종료 리소스 오류도 발생해 엔진 exit 0/ok marker에도
**래퍼 exit 1, serious=173**으로 거부했다. 140us, draw p95, 다중 physics 비율은 합격·원인 근거로 쓰지 않는다.

`stutter_f_baseline_smasher_call_probe.gd`로 변경되지 않은 실제 caller/callee만 직접 호출해 같은 오류 재현:
엔진 exit 0, wrapper exit 1, `emitted a Godot error despite exit code 0`.
이 진단은 nightly 스모크가 아닌 의도적 RED 도구다. 기준 owner 수정은 관제탑으로 넘기며,
오류를 반복 출력하는 전투의 F1/F2/F4/F5 행렬을 정상 측정처럼 계속 채우지 않는다.
하네스 종료 경로는 shell teardown 후 2프레임 기다리고 참조를 풀도록 보완했으나 새 실행 검증 전이다.

## 6. 확정 / 유예 / 차단 / 미검증

- 확정: 보존 로그의 정본·F8 재계산, WIP 링 변형 비교, 최신 raw 레벨 문서 계약.
- 유예: 무경합 성능 합격, 사용자 실플레이 정본 S1~4 표 (착지 후 관제탑이 요청).
- 진행 중: (b)(c) 단독 게이트와 보상 자동 하네스 검증.
- 차단: 실제 smasher 전투 성능 행렬은 기준 caller/callee 인자 불일치 수리 후 재개. 무경합 환경도 별도 필요.
- 미검증: F1~F6 성능 씰, F7 두 레인·최소화 비교, 전후 픽셀 동일성, 세 후보 단독 게이트.

## 부록 A. max >=250ms 전체 라벨-창

| 라벨 | 건수 | max ms |
|---|---:|---:|
| `draw.frame.intro_or_boot` | 1 | 278.072 |
| `draw.frame.total` | 1 | 877.070 |
| `draw.pillar_hud_overlay.total` | 1 | 320.474 |
| `draw.pillar_overlay.hud` | 1 | 320.495 |
| `draw.pillar_overlay.total` | 1 | 326.154 |
| `draw.shell.frame_controller` | 1 | 877.094 |
| `draw.shell.lookup_frame_controller` | 1 | 1244.738 |
| `draw.shell.total` | 1 | 2121.893 |
| `physics.callback.active_items` | 1 | 6833.322 |
| `physics.callback.lingpet` | 2 | 596.670 |
| `physics.callback.lingpet.update` | 2 | 596.664 |
| `physics.frame.gate.tower_ascent_flow` | 2 | 1244.093 |
| `physics.frame.total` | 8 | 6837.779 |
| `physics.frame.update_driver` | 6 | 6837.286 |
| `physics.frame_flow.active_items` | 1 | 6833.333 |
| `physics.frame_flow.lingpet` | 2 | 596.679 |
| `physics.items.active_runtime` | 1 | 6833.231 |
| `physics.items.active_total` | 1 | 6833.310 |
| `physics.lingpet.prewarm_step` | 2 | 594.829 |
| `physics.scoreboard_overlay.result_callback` | 3 | 1189.627 |
| `physics.scoreboard_result.total` | 3 | 1188.993 |
| `physics.scoreboard_result.victory_presentation` | 3 | 1188.916 |
| `physics.shell.frame_controller` | 8 | 6837.784 |
| `physics.shell.total` | 8 | 6837.803 |
| `physics.update_driver.flow_update` | 3 | 6837.172 |
| `physics.update_driver.scoreboard_result` | 3 | 1189.638 |
| `physics.update_driver.total` | 6 | 6837.273 |
| `process.frame.intro` | 11 | 681.629 |
| `process.frame.stage_runtime_prewarm.step.12.tower_ascent_runtime` | 2 | 681.299 |
| `process.frame.stage_runtime_prewarm.step.13.stage4_pillar_background` | 2 | 485.980 |
| `process.frame.stage_runtime_prewarm.step.14.stage4_playfield` | 3 | 1204.947 |
| `process.frame.stage_runtime_prewarm.step.14.stage7_akamu_pillar_background` | 1 | 270.489 |
| `process.frame.stage_runtime_prewarm.step.15.stage1_pillar_scene` | 2 | 522.141 |
| `process.frame.stage_runtime_prewarm.step.15.stage2_playfield` | 1 | 267.679 |
| `process.frame.stage_runtime_prewarm.step.15.stage7_akamu_actor_renderer` | 2 | 756.238 |
| `process.frame.stage_runtime_prewarm.step.16.stage4_ponk_gauge_hud_renderer` | 1 | 291.415 |
| `process.frame.stage_runtime_prewarm.step.16.stage7_akamu_pillar_scene` | 1 | 297.641 |
| `process.frame.stage_runtime_prewarm.step.21.stage4_ponk_boss_skill_hud_renderer` | 1 | 964.291 |
| `process.frame.stage_runtime_prewarm.step.4.perk_overlay` | 1 | 459.730 |
| `process.frame.stage_transition_loading` | 17 | 1205.080 |
| `process.frame.stage_transition_loading.step.1` | 6 | 662.843 |
| `process.frame.stage_transition_loading.step.5` | 8 | 1205.062 |
| `process.frame.stage_transition_loading.step.6` | 3 | 962.755 |
| `process.frame.total` | 28 | 1205.133 |
| `process.intro.boot_warmup_batch.step_02_to_02` | 1 | 261.374 |
| `process.intro.boot_warmup_batch.step_02_to_08` | 1 | 371.908 |
| `process.intro.boot_warmup_batch.step_08_to_08` | 4 | 426.204 |
| `process.intro.boot_warmup_batch.step_17_to_17` | 4 | 681.512 |
| `process.intro.boot_warmup_batch_detail.step_02_to_02.02_texture_resources.sub_38` | 1 | 261.389 |
| `process.intro.boot_warmup_batch_detail.step_02_to_08.02_texture_resources.sub_00` | 1 | 371.919 |
| `process.intro.boot_warmup_batch_detail.step_08_to_08.08_audio_setup.sub_00.stream_16.stream_16.loaded.harvest_poll` | 1 | 426.214 |
| `process.intro.boot_warmup_batch_detail.step_08_to_08.08_audio_setup.sub_02` | 1 | 314.200 |
| `process.intro.boot_warmup_batch_detail.step_08_to_08.08_audio_setup.sub_03` | 1 | 293.078 |
| `process.intro.boot_warmup_batch_detail.step_08_to_08.08_audio_setup.sub_05` | 1 | 260.755 |
| `process.intro.boot_warmup_batch_detail.step_17_to_17.17_stage_runtime_resources.04_perk_overlay.overlay.done` | 1 | 459.944 |
| `process.intro.boot_warmup_batch_detail.step_17_to_17.17_stage_runtime_resources.11_lingpet_rail_card` | 1 | 630.298 |
| `process.intro.boot_warmup_batch_detail.step_17_to_17.17_stage_runtime_resources.12_tower_ascent_runtime.instance.request_poll` | 1 | 681.522 |
| `process.intro.boot_warmup_batch_detail.step_17_to_17.17_stage_runtime_resources.13_stage1_han_miryang_prologue.assets.03_araul_prologue_v4_fx_tablet.pending_status_poll` | 1 | 368.354 |
| `process.intro.boot_warmup_batch_detail.step_17_to_17.17_stage_runtime_resources.15_stage1_pillar_scene` | 1 | 523.581 |
| `process.intro.boot_warmup_step` | 10 | 681.504 |
| `process.intro.boot_warmup_step.02.resource_step_call` | 1 | 261.238 |
| `process.intro.boot_warmup_step.02_texture_resources.sub_38` | 1 | 261.281 |
| `process.intro.boot_warmup_step.08_audio_setup` | 1 | 371.595 |
| `process.intro.boot_warmup_step.08_audio_setup.sub_01` | 1 | 423.688 |
| `process.intro.boot_warmup_step.08_audio_setup.sub_02` | 1 | 314.077 |
| `process.intro.boot_warmup_step.08_audio_setup.sub_03` | 1 | 292.953 |
| `process.intro.boot_warmup_step.08_audio_setup.sub_05` | 1 | 260.646 |
| `process.intro.boot_warmup_step.17_stage_runtime_resources.04_perk_overlay.overlay.done` | 1 | 459.838 |
| `process.intro.boot_warmup_step.17_stage_runtime_resources.12_tower_ascent_runtime` | 1 | 630.062 |
| `process.intro.boot_warmup_step.17_stage_runtime_resources.12_tower_ascent_runtime.instance.request_poll` | 1 | 681.416 |
| `process.intro.boot_warmup_step.17_stage_runtime_resources.15_stage1_pillar_scene` | 2 | 522.203 |
| `process.shell.frame_controller` | 28 | 1205.142 |
| `process.shell.total` | 28 | 1205.163 |
