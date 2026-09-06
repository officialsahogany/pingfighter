# R7-A 관제탑 착지 후유증 후보

- 기준: `b13911a97fb20f962f0ef096c914c9474fbeb0ef`.
- 후보 브랜치: `codex/r7a-landing-fallout-20260906`.
- 격리 트리: `D:/codex_tmp/bosspong_r7a_b13911a97`.
- 판정: #1·#3·#4 RED→GREEN, 관련 오너 신규 RED 0. #2는 인계서 요구 2의 WIP 의존성 중단 조건에 따라 A3c-battle로 이관한다. 4/4 수용 완료는 아니다.
- 본 트리 편집·통합·푸시 없음. LFS skip-smudge로 생성했고 캐시 복사·worktree lock 없음.
- 실행 증거: `D:/tmp/r7a_20260906/`.

## 파일별 변경

| 파일 | 변경 |
|---|---|
| `.github/workflows/godot-ci.yml` | `7501a5e7e`의 심볼 게이트 회귀/실제 실행 단계, 기준 SHA 환경 변수, `fetch-depth: 0` 복원 |
| `godot/tools/run_pre_push_checks.ps1` | 같은 두 게이트 호출 복원. 회귀 도구는 full/all, 실제 게이트는 load 외 모드에서 실행 |
| `godot/tests/stage2_speed_defense_smoke.gd` | 좌/우 이동·공격 시트 경로와 크기를 v10 4x2 2048x1024로, 생산 컨텍스트 공격 프레임 기대를 8로 갱신 |
| `godot/tests/battle_resources_boss_victory_result_specs_smoke.gd` | Stage 2 승리 경로를 v10으로 갱신하고 4x2 크기·마지막 프레임 영역을 리터럴로 검증 |

집중 스모크 목록은 기준 커밋의 **421개를 양쪽 모두 순서까지 보존**했다.
배치 E가 추가한 classifier/status 등 실행 배선도 보존했다.
실행 게이트를 복원하면서 과거 커밋의 목록 추가 헝크는 재적용하지 않았다.
이는 이번 인계서의 커밋본 락스텝 불변 요구를 따른 것이다.

Stage 3 승리 경로는 기준 HEAD가 여전히 `stage3/menhera_boss_victory.png`를 사용한다.
본 트리의 결과 스모크 WIP에는 Stage 3 교체도 있었으나 해당 헝크는 가져오지 않았다.

## #2 중단 조건과 A3c-battle 인계

HEAD `stage2_boss_actor_renderer.gd`에는 다음이 없다.

1. `Stage2CheongringwiFrameMetadata` preload/참조.
2. `get_debug_pose_scale()`가 직접 호출하는 `_get_body_scale_reference()`.
3. 씰이 다음 단계에서 부르는 `get_debug_frame_source()`.
4. 실제 렌더 경로의 `_draw_metadata_frame()` 및 공통 body reference 기반 배율 계산.
5. WIP helper가 사용하는 `_as_dictionary()`와 frame-source 조회가 사용하는 `_as_rect2()`.
   HEAD에는 `_as_vector2()`와 `_as_array()`만 있다.

함수 하나를 컴파일시키기 위한 최소 추가 집합은 metadata preload,
`_as_dictionary()`, `_get_body_scale_reference()`, `get_debug_pose_scale()`다.
이어지는 frame-source 검증까지 호출하려면 `_as_rect2()`와 `get_debug_frame_source()`도 필요하다.
하지만 이 집합만 추가하면
실제 렌더러와 무관한 debug 계산이 GREEN이 되므로 포즈별 배율 씰을 보존하지 못한다.
현재 HEAD 렌더러는 역할마다 다른 `*_DRAW_SIZE`와 구형 16/64f 경로를 사용한다.

기존 실행 로그에도 함수 부재 외에 idle/quake 경로, alpha metadata, 160x104 draw size,
quake 중간/마지막 프레임, scoreboard 승리/패배 count/speed 불일치가 함께 남아 있다.
`battle_draw_actor_result_context.gd:13-16`은 64f/0.040·0.025이고,
`victory_loot_phase_state.gd`는 8f/0.100으로 별도 계약이다.

따라서 #2의 오너와 씰은 수정하지 않았다. A3c-battle이 metadata crop·공통 배율·
역할별 경로와 timeline을 원자적으로 전환한 뒤, 기존 씰을 그대로 실행하고
실제 렌더 경로 배율을 바꾼 반증을 해야 한다. 본 트리 +179/-161 WIP 전체를 가져오지 않았다.
관련 기존 정정 근거: `docs/regression_repair_0905_r5a3b_rev1_stage2_victory_sheet_codex_handoff.md` 서두.

## 실제 전후 검증

같은 `b13911a97` 격리 트리에서 네 수정 파일을 임시로 기준본으로 되돌려 RED를 실행하고,
후보를 다시 적용해 GREEN을 확인했다. 본 트리 WIP를 바꾸거나 git reset/checkout/stash를 사용하지 않았다.
모든 PASS는 테스트 `: ok`, `All Godot smoke tests passed.`, wrapper exit 0을 함께 요구했다.
엔진 exit 0이나 테스트 `ok`만으로 PASS 처리하지 않았다.

관련 오너 59종은 **기준선 53 PASS / 6 FAIL → 후보 56 PASS / 3 FAIL, 신규 RED 0**이다.
최초 기준선은 자산 누락이 섞여 46 PASS / 13 FAIL이었고, 누락 자산만 보완한 후 실패 13종을
재실행해 53/6을 확정했다. 후보에서는 59종 모두 다시 실행했다.

| 대상 씰 | 실제 수정 전 | 후보 | 판정 |
|---|---|---|---|
| `committed_symbol_integrity_gate_smoke` | [RED / wrapper 1](D:/tmp/r7a_20260906/before_retry_committed_symbol_integrity_gate_smoke_20260907_014012.log) | [PASS / wrapper 0](D:/tmp/r7a_20260906/after_committed_symbol_integrity_gate_smoke_20260907_014201.log) | RED→GREEN |
| `stage2_boss_idle_sprite_smoke` | [RED / wrapper 1](D:/tmp/r7a_20260906/before_retry_stage2_boss_idle_sprite_smoke_20260907_014017.log) | [FAIL / wrapper 1](D:/tmp/r7a_20260906/after_stage2_boss_idle_sprite_smoke_20260907_014226.log) | A3c-battle 의존성 이관 |
| `stage2_speed_defense_smoke` | [RED / wrapper 1](D:/tmp/r7a_20260906/before_retry_stage2_speed_defense_smoke_20260907_014108.log) | [PASS / wrapper 0](D:/tmp/r7a_20260906/after_stage2_speed_defense_smoke_20260907_014411.log) | RED→GREEN |
| `battle_resources_boss_victory_result_specs_smoke` | [RED / wrapper 1](D:/tmp/r7a_20260906/before_retry_battle_resources_boss_victory_result_specs_smoke_20260907_014007.log) | [PASS / wrapper 0](D:/tmp/r7a_20260906/after_battle_resources_boss_victory_result_specs_smoke_20260907_014150.log) | RED→GREEN |

남은 기존 RED는 다음과 같다. 변경 파일과 관련된 새 오류는 없다.

- `stage2_boss_idle_sprite_smoke`: 위 #2의 debug API·metadata·포즈 배율·64f scoreboard timeline 불일치.
- `defeat_continue_revival_beat_state_smoke`: reset_for_continue 이후 revival beat 시작 및 physics 차단 기대 2개.
- `stage2_pillar_render_budget_smoke`: delegated skill-warning 직접 호출과 texture-chunk 직접 로드 기대 2개.

발행 로그는 HEAD `836a807da`, 2026-09-06 17:32~19:16의 별도 증거다.
`docs/regression_run_0906_evidence/`에서 추출한 `issued_owner_baseline.csv`도 같은 53/6이지만,
위 판정에는 이번 격리 트리의 실제 전후 로그를 사용했다.

## 추가 게이트와 환경

- 변경 `.gd` 두 파일 워닝: 수정 전/후 모두 exit 0, `gd_warning_scan: done`,
  `Godot warning scan passed with no GDScript warnings.`
  [전](D:/tmp/r7a_20260906/before_warning.log) / [후](D:/tmp/r7a_20260906/after_warning.log).
- 하네스: exit 0, `agent harness verification: ok`
  ([로그](D:/tmp/r7a_20260906/harness_retry.log)). 최초 measurement-busy 차단은 WAIT로 분류하고 재시도했다.
- 실제 심볼 게이트 회귀: 11개 leg 모두 기대 결과 충족, exit 0,
  `Committed symbol integrity gate regression: ok`
  ([로그](D:/tmp/r7a_20260906/symbol_regression_explicit_exe.log)).
  normal-tree / allowlisted / baseline-line-drift / bulk-warning / bulk-marker는 PASS,
  empty-include / missing-owner-file / autoload-consumer / ownerless-call /
  duplicate-symbol-new / new-violation은 EXPECTED FAIL이다.
- pre-push 생산 조건문 AST 배선 검사: 기준본 호출 없음으로 EXPECTED RED,
  후보 load=0, smoke=실제 게이트 1, full/all=회귀+실제 게이트 2.
  PowerShell 구문 검사도 PASS. 이 검사는 gate body 실행을 대신하지 않는다.
  [로그](D:/tmp/r7a_20260906/gate_wiring_control_flow_final.log).
- CI/pre-push 목록은 기준의 421개와 순서까지 동일. 각 게이트 참조 한 개씩, E 변경 보존.
  [정적 감사](D:/tmp/r7a_20260906/static_audit_final.log).
- `git diff --check`: PASS.
- 헤드리스 로드는 전/후 모두 wrapper exit 1, 엔진 exit 0이며 graceful shutdown 마커가 있다.
  미실물화 캐릭터 선택 카드/Live2D/메뉴 등 LFS 40개가 남은 환경 RED다.
  전/후 오류 행은 560→547, 새 오류 행 0이며 로드 GREEN으로 표시하지 않는다.
  [전](D:/tmp/r7a_20260906/before_load.log) / [후](D:/tmp/r7a_20260906/after_load.log) /
  [비교](D:/tmp/r7a_20260906/load_comparison.json).
- 생산 렌더 코드는 수정하지 않았다. 새 windowed/Vulkan 시각 수용 판정이나 전체 nightly 통과는 주장하지 않는다.

## 트리 위생과 증거

LFS skip-smudge로 만든 트리이며 캐시 복사, worktree lock, 전체 LFS 실물화는 없다.
로컬 LFS에서 최초 4개 6.2MB, 추가 68개 78.249MB, 정적 preload 17개 10.216MB,
오너 로그가 요청한 27개 38.659MB만 선택 실물화했다.
임포트의 `AllowBaselineErrors` exit 0은 준비 작업 종료이며 검증 GREEN이 아니다.
실패 임포트의 추적 `.import` 변경은 params/원본 경로/식별자를 대조해 제거했고,
생성된 비추적 `.import`/`.uid` 79개도 제거했다. 자산·메타데이터 Git diff는 0이다.
측정 점유 플래그는 제거하거나 우회하지 않았고, 재생성된 구간도 해제까지 기다린 후 재개했다.

후보 적용 후 트리 실측: **3,112,963,032 bytes = 3.112963 GB (2.899173 GiB)**.
초기 skip-smudge 트리는 2,660,619,287 bytes였다. 위 크기는 로그/보고서 추가 전후에 소폭 달라질 수 있다.

전후 로그·wrapper exit 전체 매핑:
[owner_smoke_comparison.csv](D:/tmp/r7a_20260906/owner_smoke_comparison.csv).
기계 판독 요약: [owner_smoke_summary.json](D:/tmp/r7a_20260906/owner_smoke_summary.json).
원시 실행 기록은 같은 폴더의 `before_results.jsonl`, `before_retry_results.jsonl`, `after_results.jsonl`이다.

## 관련 오너 59종

괄호 안 숫자는 wrapper exit다. 전/후 로그의 정확한 경로는 위 CSV에 모두 보존했다.

| 오너 스모크 | 수정 전 | 후보 |
|---|---|---|
| `battle_resources_boss_victory_result_specs_smoke` | FAIL (1) | PASS (0) |
| `battle_resources_result_prewarm_defer_smoke` | PASS (0) | PASS (0) |
| `battle_resources_transition_prewarm_smoke` | PASS (0) | PASS (0) |
| `committed_symbol_integrity_gate_smoke` | FAIL (1) | PASS (0) |
| `defeat_continue_ambient_renderer_owner_smoke` | PASS (0) | PASS (0) |
| `defeat_continue_cinematic_state_owner_smoke` | PASS (0) | PASS (0) |
| `defeat_continue_color_restore_fx_host_smoke` | PASS (0) | PASS (0) |
| `defeat_continue_gem_renderer_owner_smoke` | PASS (0) | PASS (0) |
| `defeat_continue_revival_beat_state_smoke` | FAIL (1) | FAIL (1) |
| `defeat_continue_scene_render_capture_smoke` | PASS (0) | PASS (0) |
| `defeat_continue_scene_renderer_owner_smoke` | PASS (0) | PASS (0) |
| `defeat_continue_transition_controller_owner_smoke` | PASS (0) | PASS (0) |
| `defeat_continue_ui_renderer_owner_smoke` | PASS (0) | PASS (0) |
| `defeat_continue_visual_projection_smoke` | PASS (0) | PASS (0) |
| `stage2_ambient_visual_state_smoke` | PASS (0) | PASS (0) |
| `stage2_arachne_boss_port_smoke` | PASS (0) | PASS (0) |
| `stage2_audio_router_smoke` | PASS (0) | PASS (0) |
| `stage2_bgm_smoke` | PASS (0) | PASS (0) |
| `stage2_boss_idle_sprite_smoke` | FAIL (1) | FAIL (1) |
| `stage2_boss_rage_state_smoke` | PASS (0) | PASS (0) |
| `stage2_center_playfield_draw_smoke` | PASS (0) | PASS (0) |
| `stage2_chaos_absorb_payload_factory_smoke` | PASS (0) | PASS (0) |
| `stage2_chaos_rock_absorb_state_smoke` | PASS (0) | PASS (0) |
| `stage2_crisis_rock_wall_payload_factory_smoke` | PASS (0) | PASS (0) |
| `stage2_explosion_rock_collision_smoke` | PASS (0) | PASS (0) |
| `stage2_geometry_context_smoke` | PASS (0) | PASS (0) |
| `stage2_golden_rock_starpoint_smoke` | PASS (0) | PASS (0) |
| `stage2_molewang_boss_port_smoke` | PASS (0) | PASS (0) |
| `stage2_monkey_banana_event_smoke` | PASS (0) | PASS (0) |
| `stage2_monkey_banana_payload_factory_smoke` | PASS (0) | PASS (0) |
| `stage2_monkey_banana_visual_contract_smoke` | PASS (0) | PASS (0) |
| `stage2_perf_counter_recorder_smoke` | PASS (0) | PASS (0) |
| `stage2_pillar_draw_smoke` | PASS (0) | PASS (0) |
| `stage2_pillar_render_budget_smoke` | FAIL (1) | FAIL (1) |
| `stage2_pistol_rock_bounce_state_smoke` | PASS (0) | PASS (0) |
| `stage2_quake_ball_motion_state_smoke` | PASS (0) | PASS (0) |
| `stage2_quake_rock_drop_state_smoke` | PASS (0) | PASS (0) |
| `stage2_quake_rock_offset_state_smoke` | PASS (0) | PASS (0) |
| `stage2_quake_rock_payload_factory_smoke` | PASS (0) | PASS (0) |
| `stage2_quake_rock_spawn_factory_smoke` | PASS (0) | PASS (0) |
| `stage2_quake_round_boundary_lifecycle_smoke` | PASS (0) | PASS (0) |
| `stage2_quake_screen_shake_state_smoke` | PASS (0) | PASS (0) |
| `stage2_rock_fragment_motion_state_smoke` | PASS (0) | PASS (0) |
| `stage2_rock_query_smoke` | PASS (0) | PASS (0) |
| `stage2_rock_runtime_state_smoke` | PASS (0) | PASS (0) |
| `stage2_router_smoke` | PASS (0) | PASS (0) |
| `stage2_rustle_state_smoke` | PASS (0) | PASS (0) |
| `stage2_speed_defense_smoke` | FAIL (1) | PASS (0) |
| `stage2_starpoint_coordinator_smoke` | PASS (0) | PASS (0) |
| `stage2_starpoint_drop_motion_state_smoke` | PASS (0) | PASS (0) |
| `stage2_starpoint_drop_query_smoke` | PASS (0) | PASS (0) |
| `stage2_starpoint_particle_state_smoke` | PASS (0) | PASS (0) |
| `stage2_starpoint_runtime_state_smoke` | PASS (0) | PASS (0) |
| `stage2_variant_crisis_rockfall_smoke` | PASS (0) | PASS (0) |
| `stage2_variant_skillcard_art_smoke` | PASS (0) | PASS (0) |
| `stage2_viper_blade_rock_collision_smoke` | PASS (0) | PASS (0) |
| `stage2_water_cannon_interrupt_smoke` | PASS (0) | PASS (0) |
| `stage2_water_fragment_hit_resolver_smoke` | PASS (0) | PASS (0) |
| `stage2_water_visual_state_smoke` | PASS (0) | PASS (0) |

## 후보 전달

커밋 범위는 CI/pre-push 배선 2개, 씰 2개, 본 보고서의 다섯 파일이다.
후보 tip은 최종 응답에 보고하며 `git rev-parse codex/r7a-landing-fallout-20260906`으로 확인한다.
본 트리 편집·통합·푸시는 하지 않았다. 관제탑이 #2 이관과 환경 RED를 함께 확인한 뒤 착지를 결정한다.
