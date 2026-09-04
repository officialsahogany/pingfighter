# 끊김조사 0902 배치 F 수정1 — 후보 검증 기록 (2026-09-05)

상태: **지정 트리 재개 / (c) 기능 보완 / (b) 원인 재분석 / 전투 성능 판정 차단**. §0은 이번 재개 기록이고 §1 이후는 이전 실행의 보존 기록이다.

## 0. 지정 트리 재개 — 2026-09-05

### 기준

- 편집: `D:\codex_tmp\bosspong_stutter_f_rev1_ce663e4c`, 브랜치 `codex/stutter-f-rev1-instrumentation-20260905` 유지. 새 트리 0개.
- 시작 HEAD `769effd66`을 읽는 중 외부에서 기존 WIP를 `7708be540`으로 보존했다. 그 내용을 유지한 채 동일 브랜치를 이미 착지된 (a) `e992842dd` 위로 재기반했다. (a)를 다시 만들지 않았다.
- 추가 커밋: `a235ac368` off-leg, `be0e9e02c` 영물 준비 재검증, `e57425759` 보상 하위 분석/전투 preflight. 기존 WIP는 `cd52c2919`로 보존된다. 기존 (b)(c)가 함께 든 보존 커밋을 독립 성능 합격 커밋으로 부르지 않는다.
- 풀 게이트: 기존 `D:\codex_tmp\bosspong_f_gate_ce663e4c` 하나. e0098e209 기반 진단 후 임시 변경을 헌크로 복원하고 tracked/index 내용 차이 0을 확인하여 e57425759로 전환했다.
- 재기반 전후 이번 검증 대상 runtime/test 7경로의 blob은 동일하다. `battle_perf_logger.gd`, `battle_perf_frame_ring.gd`, smasher caller/callee는 e992842dd와 동일하다.
- 보관: `D:\tmp\stutter_audit_0902\f_rev1_continue_20260905_0723`. 사용자 에디터/게임 종료, 본 트리 파일 수정, merge/push 없음. 최종 windowed editor import는 exit 0, `UID_IMPORT_SEED_OK exit=0 serious_errors=0 priority=BelowNormal`. 기존 sound UID 중복 경고는 별도이며 headless import는 하지 않았다.

### (c) 영물 전환 프리웜

실제 경로: `battle_scene_match_event_driver._run_stage_transition_loading_work_step(5)` → `prewarm_stage_runtime_resources_step` → 공통 step 10 → `lingpet_egg_runtime.prewarm_current_companion_runtime_step`. 기존 전투 update 폴백은 유지했다.

- 같은 스테이지 캐시가 적중해도 현재 영물 준비를 다시 확인한다. 영물/장착 구성이 바뀌어도 스테이지 키가 같을 수 있다.
- owner 부재로 cold loadout을 적용하지 못했을 때 완료로 반환하던 경로를 대기로 고쳤다.
- 전용 smoke는 실제 영물 runtime 메서드와 실제 시각 prewarm 상태 오너를 통과한다. 느린 resource provider와 loadout 작업만 통제하여 대기→완료, 1회 적용, 준비 후 5회 재호출에서 추가 poll/apply 0, loadout 무효화 후 재구축을 검사한다.
- 실제 loading→runtime 연결을 `return true`로 임시 제거: wrapper exit 1, `Smoke summary: PASS=0 FAIL=1 TOTAL=1`. 대기/완료/같은 스테이지/실제 영물 경로의 7개 단언 RED. 복원 후 exit 0, `stutter_f_lingpet_transition_smoke: ok (enabled waits; reverse skips)`.
- 초기 fixture의 ObjectDB 종료 경고는 부모 테스트의 rail-card texture seed를 빠뜨린 데서 발생했다. seed를 적용한 재실행은 누수 경고 없이 exit 0이다. runtime lifecycle을 추가 수정하지 않았다.
- **기능/호출 경계 증거**이며 S2~7 첫5초 physics≤8ms/draw≤12ms, S4 진입 벽시계 전후, 실제 전투 시각 합격은 미검증이다.

### 프레임 링 off-leg

- 저장소 플래그 파일 부재 단언을 없애고 테스트 인스턴스의 cached log/ring off 상태를 고정했다. public timing/record/arm/retirement 경로를 실제 호출한다. 환경변수는 의도적으로 둘 다 `1`로 설정한 뒤 이전 값과 존재 여부를 복구한다.
- perf log/ring 파일이 없는 상태에서 GREEN. 게이트에 두 임시 파일을 실제 생성한 상태도 wrapper exit 0, `Smoke summary: PASS=2 FAIL=0 TOTAL=2` (ring+c).
- `begin_sample` off 게이트를 실제 제거: wrapper exit 1, `flags off must disable clocks on the public timing surface (expected 0, got 437523)`. 즉시 복원하고 logger HEAD diff 0 및 두 임시 플래그 부재를 확인했다. production 계측/플래그 해석 변경 없음.

### (b) 4ms 실패 재분석

풀 게이트의 기존 후속 후보 e0098e209에 있던 슬롯 적격성 재사용·언어 변경 무효화를 확인하여 지정 트리로 좁게 이어받았다. 금액 표시/활성은 같은 최신 조회를 공유하고 실제 구매 직전 재조회·정확 차감 단언은 유지한다.

실제 `BattleSceneDrawer → VictoryLootPhaseState → TowerRewardPickState → RuntimePerkOverlayRenderer`, Vulkan mobile/RTX 5070, 760×750, 세트별 warm 20+실제 draw 200. 반복 card leaf를 같은 target draw에서 합산하고 미호출은 0으로 채운다. leaf 배열 200행과 target-frame 정렬을 확인했고 부모·자식 p95는 합산하지 않았다.

| 선택지 | 기존 후속 캐시 ON p95 ms | 하위 계측 ON p95 ms | OFF p95 ms | 4ms |
|---|---:|---:|---:|---|
| general | 4.826 | 5.038 | 5.627 | RED |
| vision | 4.675 | 4.704 | 5.728 | RED |
| dowsing_five | 5.315 | 5.348 | 6.519 | RED |

| 세트 | card.base_and_edges p95 ms | finish_and_text | medallion | icon | status_panel | view_model |
|---|---:|---:|---:|---:|---:|---:|
| general | 2.251 | 0.533 | 0.174 | 0.053 | 1.081 | 0.121 |
| vision | 2.065 | 0.502 | 0.164 | 0.067 | 1.098 | 0.093 |
| dowsing_five | 2.664 | 0.620 | 0.207 | 0.060 | 0.981 | 0.135 |

target 상위 11프레임(동률 포함)을 같은 행으로 join한 base/edges 평균은 2.409/2.166/2.853ms, status panel은 1.225/1.113/0.911ms, view-model은 0.113/0.085/0.114ms다.

**판정:** 스냅샷/선택지 캐시만으로 4ms를 달성하지 못한다. 지배 구간은 `_draw_card`의 바탕·테두리(`RuntimePerkTraditionalChrome.draw_card_base` 포함), 다음은 `_draw_status_panel`이다. 종이 섬유/반점/모서리 등의 반복 그리기와 보유 무공 패널을 보존하는 정적 레이어 최적화가 다음 대상이다. 아이콘이나 설명 문자열이 지배 원인이라는 가설은 이 세트의 측정으로 지지되지 않는다. chrome 내부 개별 연산의 기여까지 확정한 것은 아니다.

세 실행 모두 wrapper exit 0, `STUTTER_F_PROBE_OK ... acceptance=diagnostic_only`. companion_processes=2/2/1이고 다른 검증 세션도 있었다. OFF 상승을 무경합 인과/성능 합격으로 해석하지 않는다. **(b) 착지 권고 없음.**

- 기존 ON: `godot/.godot/codex_captures/stutter_f_probe_reward_40072_20260904223033548`
- 하위 ON: `godot/.godot/codex_captures/stutter_f_probe_reward_47628_20260904223542943`
- 하위 OFF: `godot/.godot/codex_captures/stutter_f_probe_reward_44192_20260904224054476`

### R4 차단 및 후속 검증

production caller/callee 진단은 다시 exit 1: `apply_ball_motion` Expected 3 argument(s), caller `ball_frame_motion_controller.gd:525`. engine exit 0 뒤에도 wrapper가 `emitted a Godot error despite exit code 0`으로 거부했다. 두 owner는 수정하지 않았다.

`run_stutter_f_probe.ps1 -Probe battle`은 긴 boot 전에 실제 caller/callee preflight를 표준 smoke wrapper로 실행하도록 보완했다. 실패하면 F1/F2/F4/F5 성능 파일 생성 전에 중단한다. 과거 오류가 섞인 140us 등은 합격/주인 지목 근거로 재사용하지 않는다.

최종 코드 후보는 `9a0144540`이다. 최종 기록은 다음과 같다.

| 게이트 | 판정 / 실제 wrapper 종료 |
|---|---|
| ring, companion, reward cache, reward pick, reward upgrade renderer, feedback14, victory replay, companion visual prewarm, guardian input | GREEN exit 0, `Smoke summary: PASS=9 FAIL=0 TOTAL=9`, `All Godot smoke tests passed.` |
| headless load | GREEN exit 0, `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.` |
| touched warning 10 scripts + 최종 probe 재검사 | GREEN exit 0, `Godot warning scan passed with no GDScript warnings.` |
| CI/pre-push lockstep 및 harness | GREEN exit 0, `agent harness verification: ok`; companion smoke를 두 목록의 boot smoke 바로 뒤에 등록 |
| diff check | exit 0; importer가 정규화한 .import UID 2줄은 원래 HEAD 값으로 좁게 복원, asset/cache 커밋 없음 |
| 실제 R4 battle wrapper | 예상 차단 exit 1, `STUTTER_F_BATTLE_PREFLIGHT production_smasher_call required` 후 smasher 인자 오류; battle boot/성능 파일 생성 전 거부 |
| reward card 하위 연결 제거 | 예상 RED exit 1, `card leaf ingress must align with 200 actual reward draws: draw.reward_pick.card.base_and_edges` |
| 하위 연결 복원 + 최종 실제 보상 draw | GREEN 수집 exit 0, 세트별 200 draw, `STUTTER_F_PROBE_OK ... acceptance=diagnostic_only`; **4ms 성능은 RED** |

하위 연결 제거 첫 시도에는 실패 직후 quit에 따른 RID/resource 정리 오류가 함께 있었다. probe가 실패 시에도 reward state를 reset하고 자기 viewport를 떼어 해제한 뒤 두 프레임 후 종료하도록 보완했다. 마지막 역검증은 의도한 누락 오류만 남아 `exit=1 serious=1`이었다. 정상 복원 실행은 종료 오류가 없다.

- 깨끗한 하위 연결 RED: `godot/.godot/codex_captures/stutter_f_probe_reward_10544_20260904225538327/godot.log`.
- 최종 ON: `godot/.godot/codex_captures/stutter_f_probe_reward_33192_20260904225654506`, p95 general **5.171ms**, vision **4.719ms**, dowsing_five **5.641ms**, companion_processes=2.
- 재기반 직후 별도 ON(`...27808_20260904225251522`)은 5.299/5.249/7.431ms였다. 후속 ON이 앞선 OFF보다 커진 세트도 있어, 교차 실행의 일정한 캐시 성능 효과를 주장하지 않는다.
- 760×750 세트 3개를 직접 열어 확인했고, 기존 ON/하위 ON/OFF/최종 ON의 RGBA 전 픽셀 비교는 각각 **0/570000 차이**다. 이 범위의 픽셀 동일성이지 전체 게임/전투 시각 합격은 아니다.
- 표준 smoke/load/warning wrapper는 종료 시 자기 임시 로그를 지운다. 위 종료 결과는 이번 실행의 도구 출력과 이 보고서에 보존했고, 보상 probe는 위 경로에 JSON·PNG·godot.log를 유지한다.

확정: off-leg 외부 플래그 독립성, (c) loading 준비 경계의 정·역검증, 보상 실패 구간의 프레임 정렬 분석. 유예: 무경합 성능/실플레이 판정. 차단: F1/F2/F4/F5 전투 주인 지목·최적화/성능 행렬은 관제탑 smasher 수리 후 같은 R4 하네스로 재개. 미검증: c의 실제 전투 첫5초·S4 벽시계·F2 첫 프레임 픽셀·F5 2분·F7 비교. 전체 nightly를 실행했다고 주장하지 않는다.

정본 S1~4 및 F8 후 값은 **미측정**이다. §2의 전체/교집합·정지 지표를 그대로 유지하며 보상 진단 수치로 대체하지 않는다. 본 트리 착지/push를 하지 않았고, 미착지이므로 기존 풀 게이트도 남겼다.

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

### F3 보상 단독 후보: 측정 완료, 성능 불합격

(a) tracked 변경을 제거하고 pristine diff 0을 확인한 뒤 (b)만 적용한 full gate에서 측정했다.
집중 5개(reward pick, reward cache, upgrade renderer, feedback14, feedback18 BD-1)는
wrapper exit 0, `Smoke summary: PASS=5 FAIL=0 TOTAL=5`, `All Godot smoke tests passed.`
캐시 OFF 역검증은 snapshot/choice 재사용 및 purchase 후 rebuild 4개 단언 RED, wrapper exit 1.
반환 후 전용 스모크는 exit 0, `stutter_f_reward_cache_smoke: ok`.
9개 GD warning과 하네스/QA 2개 재검사는 exit 0, `Godot warning scan passed with no GDScript warnings.`
headless exit 0, `Godot headless load check passed.`

Vulkan QA는 raw projection 기대를 2로 고쳤다(BD-1 근거 위 참조). `common_swiftness.max_level=5`
기존 호환 선택지는 5랭크를 유지한다. 17캡처 후 wrapper exit 0,
`tower_reward_pick_visual_qa: ok`, `Tower reward-pick Vulkan visual QA passed.`
이는 선택된 화면 계약 검증이지 전체 게임 시각 합격이 아니다.

교차 순서 ON/OFF/OFF/ON, 매 프로세스 선택지 3세트, 각각 warm 20 + 측정 200프레임.
모든 실행에서 companion Godot 1개가 관측되었으므로 **경합 가능 진단용**이다.
각 wrapper exit 0, `STUTTER_F_PROBE_OK ... acceptance=diagnostic_only`.

| 순서 / 캐시 | general p95 ms | vision p95 ms | dowsing_five p95 ms | 산출물 suffix |
|---|---:|---:|---:|---|
| 1 ON | 5.031 | 4.861 | 5.748 | 22144_20260904213050662 |
| 2 OFF | 5.080 | 5.342 | 6.115 | 22144_20260904213106083 |
| 3 OFF | 5.876 | 5.328 | 6.421 | 22144_20260904213121482 |
| 4 ON | 5.773 | 5.402 | 6.511 | 22144_20260904213138773 |

경로는 full gate의 `godot/.godot/codex_captures/stutter_f_probe_reward_<suffix>/`.
**4ms는 전부 FAIL, 캐시 OFF p95 상승은 교차 반복에서 일관되지 않음. (b) 착지 권고하지 않는다.**
1번 ON의 cards leaf p95는 2.486/2.390/2.867ms, view_model은 1.065/1.005/1.374ms,
descriptions는 0.126/0.154/0.171ms다. 부모/자식 p95를 합산하지 않는다.

동일한 고정 paint 시간·seed에서 4실행 모두 760x750 PNG가 세트별 byte-identical:

- general: `DA969249CFABAFE49C5A64D67EB8B230A801AA54EB35E937D1E5162E681A0DC7`
- vision: `74F8610F7F6EBFF19C4D525A4EF48907F997757EE9473F359C1398944968C6DD`
- dowsing_five: `3EDFD430A0CCE6115909F3DA3F9D69117DC5942BB300A2E750B08FA5551FD41E`

이 증거는 동일 후보 캐시 ON/OFF 픽셀 비교이며, pristine 대비 전체 화면 무변화 증거로 확대하지 않는다.

### 06:37 KST 외부 gate 전환 감지

`git -C <full gate> reflog`에 `2026-09-05 06:37:09 +0900: merge f9dbb9545: Fast-forward`가 생겼다.
이 세션은 해당 merge를 실행하지 않았다. full gate HEAD는 `f9dbb95456de60bf6474c2af789954130ea10e27`로 바뀌었고,
(b) tracked overlay도 사라졌다. 새 sparse `D:/codex_tmp/bosspong_stutter_f_rev1_f9dbb9545`의
`e586d5ffd`에 (a)가 재기반되어 있다. 해당 새 후보는 읽기만 했다.
이 시점 이후 실행한 verifier의 GREEN은 ce663+(b) 단독 증거로 채택하지 않는다.
새 후보/공용 gate 소유 세션 조정 없이 다시 overlay하거나 merge하지 않는다.
기존 sparse의 (a) `769effd66f80fe0c8e67583b28fbb9d01258aeaf`와 (b)(c) WIP는 보존했다.

## 6. 확정 / 유예 / 차단 / 미검증

- 확정: 보존 로그의 정본·F8 재계산, WIP 링 변형 비교, 최신 raw 레벨 문서 계약.
- 유예: 무경합 성능 합격, 사용자 실플레이 정본 S1~4 표 (착지 후 관제탑이 요청).
- 완료된 부분: (a) 계측 커밋과 집중 정/역검증, (b) 집중 스모크·warning·headless·17캡처 QA·성능 진단.
- 당시 미완료: (b)(c) 분리 커밋, (c) 단독 검증, 후보 전체 결합 검증. 이후 종료 지시로 분리 커밋 대신 아래 WIP 보존으로 전환했다.
- 차단: 실제 smasher 전투 성능 행렬은 기준 caller/callee 인자 불일치 수리 후 재개. 무경합 환경도 별도 필요.
- 미검증: F1/F2/F4/F5/F6 성능 씰, F7 두 레인·최소화 비교, 실제 전투 전후 픽셀 동일성. F3 측정은 목표 FAIL이며 합격 아님.

## 7. 세션 종료 인계 — 완료 / 미완 / 미검증

사용자 지시: 추가 작업을 멈추고 브랜치 `codex/stutter-f-rev1-instrumentation-20260905`의
현재 미커밋 변경 전체를 `WIP (c) 영물 전환 프리웜 미완` 메시지로 커밋한 뒤 세션을 종료한다.
이 WIP에는 (c)뿐 아니라 남아 있던 (b) 보상 캐시·테스트·측정 도구, CI/pre-push 등록,
본 보고서 변경도 함께 포함한다. R1의 (b)/(c) 독립 합격 후보 커밋으로 간주하지 않는다.

- **완료**: (a) 계측 커밋 `769effd66f80fe0c8e67583b28fbb9d01258aeaf`, 집중 정/역검증,
  정본·F8 집계와 R2 비교. (b)의 집중 스모크·경고·헤드리스·17캡처 QA 및 교차 반복 진단은
  위에 기록한 범위에서 실행했다. 기능 검증 성공과 성능 합격은 별개다.
- **미완**: (b) 4ms 성능 목표와 일관된 cache OFF 악화 역검증은 달성하지 못했다.
  (c) 영물 전환 프리웜·step.6 계측은 구현 WIP이며 완성 판정하지 않는다.
  F1/F2/F4/F5 최적화와 성능 씰, (b)/(c) 독립 합격 커밋 분리도 미완이다.
- **미검증**: (c) 단독 정/역 스모크·경고·헤드리스, 최종 WIP 전체 결합 검증,
  무경합 전투 행렬·F7 비교·실제 전투 전후 픽셀·착지 후 사용자 실플레이.
  종료 지시 이후 런타임 검증을 추가 실행하지 않는다.
- **차단 근거**: 기준 smasher caller/callee 인자 불일치 및 외부 full gate HEAD 전환.
  이를 후보 성능 개선 증거나 합격으로 바꾸어 해석하지 않는다.
- **보존 경계**: 기존 sparse 편집 트리와 full gate, 새 외부 후보 트리를 삭제하지 않는다.
  본 트리 착지·push·사용자 Godot 종료는 하지 않는다. 이번 커밋은 작업 보존용이며 착지 권고가 아니다.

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
