# 9/6 클린 HEAD 전체 스모크 — 증거 묶음

- 실행: 2026-09-06 17:32~19:16, HEAD `836a807da`, 고유 이름 워크트리 `D:/LingpiaNightlySmoke/snapshot_manual_20260906_173214`
  (나이틀리 `run_nightly_smoke.ps1` 과 같은 단계를 수동 재현: worktree add → 임포트 캐시 동기 → 심볼 게이트(-Full) → 헤드리스 로드 → 전체 스모크).
  나이틀리 본체는 고정 이름 `snapshot` 의 `.git/worktrees/snapshot` 삭제 대기 유령(VS Code·Codex 앱 핸들) 때문에 STAGE=snapshot 에서
  두 번 실패했다(15:11 은 심볼 게이트 RED, 15:39 는 `.git/worktrees/snapshot` 생성 거부). 지시문 N1 참조.
- 게이트: 심볼 무결성 `new=0 drift=0`(15:11 실행의 new=1 은 `e8b46383f` 로 해소), 헤드리스 로드 GREEN.
- 결과: **PASS 1,475 / FAIL 200 / TOTAL 1,675**, 타임아웃 5건(gravity_accel_cast_no_loop_bleed·match_score_event_controller·
  mythic_item_resource_bonus_runtime·plaza_r3a0_oblique_road_skeleton·yeonmyo_vision_bonghongwe).

## 파일

| 파일 | 내용 |
|---|---|
| `full1675_results_vs_baseline0903.csv` | 테스트별 `Path,Status,Baseline0903`(기준선 = `../regression_baseline_0903_evidence/r2_full1623_results.csv`) |
| `failed_200.txt` | 이번 실행 FAILED 200 목록 |
| `smoke_full_log.txt.gz` | 러너 전체 콘솔 로그 |
| `manual_chain_status.txt` | 단계 타임스탬프 |

## 9/3 기준선(1,623) 대비

| 기준선 → 이번 | 수 |
|---|---|
| FAIL → PASS (해소) | 203 |
| FAIL → FAIL | 165 |
| PASS → FAIL (신규) | 25 |
| TIMEOUT → FAIL | 4 |
| PASS → PASS | 1,226 |
| 기준선 부재 → PASS / FAIL | 46 / 6 |
| 기준선 테스트 소실 | 0 |

## 신규 RED 31건 원인 버킷

| 버킷 | 수 | 내용 | 처리 |
|---|---|---|---|
| A 임포트 캐시 공백 | 14 | 커밋된 LFS PNG 6종(`nekuring_cutin_art`·`nekuring_companion_click_reaction_98f`·`hanmiryang_rear_cloud_idle_autosprite_v1_4x2_160_clean`·`smasher_ghost_smashing_cutin_sheet`·`lingpet_acquire_resonance_backplate_imagegen_v1`·`mythic_backplate`)의 **라이브 바이트가 커밋본과 다름**(미커밋 아트 교체) → 캐시 동기 해시 불일치 → `.ctex` 부재. + `power_smash.wav` 워크트리 삭제(미커밋). 런타임 회귀 아님 | 사용자 결정: 승인된 아트를 커밋할지 |
| B 미착지 WIP | 5 | 테스트+오너 모두 더티, 라이브 GREEN: `battle_resources_boss_victory_result_specs`·`defeat_continue_revival_beat_state`·`perk_fusion_byproduct_catalog/icon`·`perk_fusion_tooltip_worst_case` | 부활·퍽 융합 레인 착지 결정 |
| C 관제탑 착지 후유증 | 4 | 배치 E 착지 `8d25e5fe4` 가 R5-F 수정1 의 pre-push·CI 심볼 게이트 배선을 되돌림(`committed_symbol_integrity_gate_smoke`); A3b 착지 `a213a1b3d` 의 `stage2_boss_idle_sprite_smoke` 가 HEAD 에 없는 `get_debug_pose_scale` 호출; `stage2_speed_defense_smoke`·`battle_resources_boss_victory_result_specs_smoke` v10 4x2 전환에 낡음 | 지시문 R7-A |
| D 낡은 씰(의도된 변경) | 7 | 라이브도 RED. 원인 커밋 `8c47a4eee`·`93350c065`·`80af9c6de`(3)·`3f03519f6`·`52222507a`. 생산 배선은 온전 | 지시문 R7-B |
| E 반쪽 랜딩 씰 | 1 | `stutter_h_loading_frame_count_smoke`(`1f2a117e3`, 후보 blob 기준 RED 착지, 기준선엔 부재) | H 레인 회신 |

버킷 B 의 `battle_resources_boss_victory_result_specs` 는 C(낡은 씰)이기도 하다(라이브 수정본 더티). 합계 31 = 14 + 5 + 4 + 7 + 1.

## 판정 규율

스냅샷 러너는 "커밋본 = 라이브" 를 전제한다. 스냅샷 RED ∧ 라이브 RED 만 진성 후보로 다루고, 스냅샷 RED ∧ 라이브 GREEN 은 미착지 WIP 또는
캐시 공백으로 분류한다. 착지 뒤 같은 파일을 만지는 다음 3-way 가 앞 착지를 되돌릴 수 있으므로 `git log -S<심볼>` 로 되돌림을 탐지한다.
