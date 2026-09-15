# PW-5 — ROUTE_AIM 풀블리드 구현 보고서

## 인계

- 상태: **review_pending**. 착지는 관제탑.
- 브랜치: `codex/stage1-route-aim-full-bleed-20260915`
- 재사용 트리: `C:/codex_gate_trees/frame_cost_p1_20260911`
- 사용자 갱신 기준선: `02d987a835d2ea6273ac951673276d63fa1d57a2`
- 구현 커밋: **`66e2177468fd0233bea9b82ae724f2d0e823b480`**
- 검증한 구현 Git tree: `f827036a8ea663133aeb67e6ca0ddeaa8393b3f8`
- 이 보고서는 구현 커밋 다음의 문서 전용 커밋으로 인계한다.
- 시작 및 구현 커밋 직후 porcelain/index 모두 0. 사용자 지정 PW-5 잠금은 유지했다.
- 본 트리 `D:/main/bosspong` 파일 편집, 통합, 푸시 없음. 새 워크트리·완전시딩·에셋 변경 없음.

## 결과와 소유 경계

Stage 1 전투에서 경로 선택으로 넘어가도 전장 폭 1334가 유지된다. 표적·픽업·힌트와 입력 레이아웃이 그 폭을 사용하고, 경로 테두리는 사라진다. NODE_MODAL에서 폭 760으로 바뀐다. Stage 2 경로 선택은 760을 유지한다.

| 영역 | 구현 |
| --- | --- |
| 폭 정책 | `battle_playfield_width_policy.sync_frame`에 ROUTE_AIM 포함. 모달에서 재진입할 때도 표적 캐시·픽업 추첨·서브 초기화 전에 폭 승격 |
| 배치 | `tower_ascent_tuning`의 폭 분수에서 기존 TEMP 좌표 파생. 플로우가 실제 소유자 폭을 표적·픽업·획득 목표에 전달 |
| 렌더 | drawer → flow → `tower_ascent_flow_renderer`로 width/height 전달. 경로 바람 영역·풍향 패널 클램프·힌트 중심에 적용 |
| 테두리·입력 | full bleed 경로 테두리 호출 생략. Tower 입력 레이아웃도 정책 폭으로 생성 |
| 범퍼 물리 | 실제 route stepper에 보이는 HUD 장애물 주입. 기존 이벤트 처리기의 반사·속도 보정·펄스·소리·dwell·눌림 연출 재사용 |
| 페이로드 | 이벤트 처리기의 리졸버 호출을 COMBAT으로 제한. 리졸버도 `combat_phase_active`가 없거나 false이면 빈 결과 반환 |
| 정리 | 선택·리셋·취소 시 hit/dwell/release history/dent와 분리된 공·잔상 호스트 정리. 모달에 뱅크샷 공 잔상이 남던 실제 렌더 문제 해소 |

사용자 갱신에 따라 **8프레임 dwell은 ROUTE_AIM에서도 반사의 일부로 유지**한다. 실제 테스트에서 공 속도 20 → 26, 눌림 깊이 12px, 리졸버 호출 0을 확인했다. 플레이어 로프 기존 경로는 유지한다. 보스 액터/스킬 레일은 숨겨져 있으며, 공용 HUD에서 실제 보이는 보스 구슬은 물리 범퍼로 남는다.

### 기준선에 맞춘 적용과 760 호환

지시문의 별도 `tower_route_presentation_renderer.gd`는 선택한 Git 기준선에 없다. 실제 소유자 `tower_ascent_flow_renderer.gd`의 경로 그리기만 수정했다. 이 파일의 비경로 모달/엔딩용 760 상수는 유지했다.

분수는 반올림값 대신 `220/760`, `1-left`, `70/760`, `620/760`을 사용했다. 760에서 원래 좌표와 픽업 RNG 결과를 보존하기 위한 선택이며, 지시문의 근삿값과 오차 0.5px 이내다.

| 측정 | 760 | 1334 |
| --- | --- | --- |
| 표적 x (좌/우/단일) | 220 / 540 / 380 | 386.1579 / 947.8421 / 667 |
| 픽업 rect (x, y, w, h) | 70, 235, 620, 310 | 122.8684, 235, 1088.263, 310 |
| 획득 목표 | 380, 690 | 667, 690 |
| 힌트 중심 x | 380 | 667 |
| 힌트 두 기준선 y | 42 / 64 | 64 / 86 |
| 경로 테두리 호출 | 1 | 0 |

와이드 힌트의 첫 줄이 상단 HUD에 가려지는 것을 실제 캡처에서 발견하여 두 줄을 함께 아래로 옮겼다. 760의 위치와 픽셀은 유지했다.

## GREEN

모든 항목은 wrapper 종료 코드 0과 최종 통과 문구를 확인했다. Godot 4.6.2, 기존 캐시를 사용했다. 검증 wrapper는 `-AllowDuringPlay`, 확인된 BelowNormal 우선순위, 고유 로그를 사용하며 호출자 우선순위를 `finally`에서 복원한다. 사용자 게임/에디터 종료나 headless import를 수행하지 않았다.

| 게이트 | 결과 | 증거 |
| --- | --- | --- |
| 최종 focused smoke | PASS=13 FAIL=0 TOTAL=13 | [final13](../godot/.tmp_pw5_final13.log) |
| 기존 resume smoke | PASS=3 FAIL=0 TOTAL=3. 별도 writer/reader 및 checkpoint 자식 프로세스 exit=0 | [resume](../godot/.tmp_pw5_resume.log) |
| 변경 GDScript 경고 검사 | 18/18, 경고 없음 | [warnings](../godot/.tmp_pw5_warnings_delivery.log) |
| headless load | `tree_quit`, `Godot headless load check passed.` | [load](../godot/.tmp_pw5_load_delivery.log) |
| Vulkan Stage 1 | 실제 1920×1080, 1334 → 1334 → 모달 760, dwell=8, payload=0 | [engine](../godot/.godot/pw5/vulkan_2660_20260915125723621/engine.log), [wrapper](../godot/.tmp_pw5_vulkan_delivery1.log) |
| Vulkan Stage 2 | 760 유지, 경로 그리기 레이어 비교 changed_pixels=0 / bytes_equal=true | [engine](../godot/.godot/pw5/vulkan_22448_20260915125039799/engine.log), [wrapper](../godot/.tmp_pw5_vulkan_accept2.log) |
| CI/pre-push 목록 | tests=569 missing=5 allowed=5 new=0 stale=0 errors=0. 두 신규 smoke 동시 등록 | 위 구현 Git tree에 `verify_focused_smoke_inventory.ps1 -Treeish` 실행 |
| diff / index | 구현 staged diff check 통과, 정확히 23개 경로 커밋 | 구현 SHA |

최종 13개 smoke:

1. `route_aim_full_bleed_smoke`
2. `route_aim_bumper_payload_gate_smoke`
3. `battle_playfield_width_policy_smoke`
4. `tower_ascent_route_serve_smoke`
5. `tower_route_wind_and_pickup_smoke`
6. `tower_route_serve_wind_target_smoke`
7. `tower_route_screen_cleanup_smoke`
8. `hud_obstacle_event_processor_smoke`
9. `hud_bumper_payload_resolver_smoke`
10. `hud_bumper_dwell_state_smoke`
11. `hud_bumper_speed_cap_smoke`
12. `hud_orb_dent_presentation_smoke`
13. `player_rope_bounce_smoke`

Resume 3개: `tower_route_resume_serve_smoke`, `tower_route_resume_geometry_smoke`, `tower_route_resume_checkpoint_smoke`.

새 씰은 실제 플로우 표적 캐시, 픽업 추첨, 입력 레이아웃, 실제 route 충돌 stepper, COMBAT positive control 및 noncombat 리졸버 호출 배제를 검증한다. player/boss hitter와 gauge/dash/boss orb/item slot을 포함한다. 보스의 숨겨진 레일 제외와 보이는 구슬 유지, 기존 x760 벽 제거, 모달 진입 정리도 검증한다.

### 기존 씰 개정 사유

| 파일 | 변경 |
| --- | --- |
| `battle_playfield_width_policy_smoke.gd` | ROUTE_AIM의 760 강등 기대를 1334 유지로 변경. NODE_MODAL 강등은 계속 검증 |
| `stage1_playfield_width_fx_clip_smoke.gd` | 동일한 기존 ROUTE_AIM 기대를 갱신. 신규 Vulkan QA가 이 실제 장면/캡처 기반을 상속하여 실행 |
| route serve/pickup/resume 씰 | 기존 기대값 변경 없음. 760 기본 인자 호환으로 통과 |

## 의도적 RED와 복구

| 반증 패치 | 관측 실패 | 로그 |
| --- | --- | --- |
| A: 정책에서 ROUTE_AIM 승격 제거 | victory → route 폭 유지 실패 | [red_a](../godot/.tmp_pw5_red_a.log) |
| B: 표적 계산 폭을 760으로 고정 | 좌/우/중앙 분수 및 실제 표적 캐시 실패 | [red_b](../godot/.tmp_pw5_red_b.log) |
| C: 이벤트 처리기/리졸버의 COMBAT 게이트 제거 | 비전투 페이로드 차단 및 리졸버 호출 배제 실패 | [red_c](../godot/.tmp_pw5_red_c.log) |
| D: 경계에서 공 렌더러 clear 제거 | 모달 전환의 분리 호스트 정리 실패 | [red_d](../godot/.tmp_pw5_red_d.log) |

각 wrapper가 PASS=0 FAIL=1 TOTAL=1 및 비영 종료를 보였다. 패치는 focused `apply_patch`로 복구했다. A–C의 네 소스는 [복구 전 SHA-256](../godot/.godot/pw5/pre_counterproof_sha256.json)과 일치했다. D 복구 후 최종 13개 smoke·경고·load를 통과했다. 반증 코드는 커밋에 남아 있지 않다.

## Vulkan 시각 증거

NVIDIA RTX 5070, Vulkan 1.4.325, Forward Mobile, 실제 1920×1080 창. 전체 화면을 보고 두 줄 힌트 노출, 와이드 HUD/세로 슬롯, 표적·픽업, 뱅크 반사, 수호의 샘터 모달과 공 잔상 제거를 확인했다.

- [Stage 1 승리 직전](../godot/.godot/pw5/captures/pw5_2660_20260915125723621_dalji_stage1_1920x1080_combat_before_victory.png)
- [Stage 1 경로 표적·픽업·힌트](../godot/.godot/pw5/captures/pw5_2660_20260915125723621_dalji_stage1_1920x1080_route_targets_pickups_hints.png)
- [범퍼 접촉](../godot/.godot/pw5/captures/pw5_2660_20260915125723621_dalji_stage1_1920x1080_bank_contact.png)
- [dwell 눌림](../godot/.godot/pw5/captures/pw5_2660_20260915125723621_dalji_stage1_1920x1080_bank_dwell_sink.png)
- [반사 후](../godot/.godot/pw5/captures/pw5_2660_20260915125723621_dalji_stage1_1920x1080_bank_reflected.png)
- [NODE_MODAL 직전](../godot/.godot/pw5/captures/pw5_2660_20260915125723621_dalji_stage1_1920x1080_before_node_modal.png)
- [NODE_MODAL 전환 후](../godot/.godot/pw5/captures/pw5_2660_20260915125723621_dalji_stage1_1920x1080_after_node_modal.png)
- [Stage 2 760 경로](../godot/.godot/pw5/captures/pw5_22448_20260915125039799_dalji_stage2_1920x1080_route_targets_pickups_hints.png)
- [760 기준선 레이어](../godot/.godot/pw5/captures/pw5_22448_20260915125039799_stage2_baseline_route_layer.png) / [760 후보 레이어](../godot/.godot/pw5/captures/pw5_22448_20260915125039799_stage2_candidate_route_layer.png)

픽셀 0차이의 범위는 **760×750 production 경로 painter 레이어**다. 같은 프레임·동일 플로우 상태에서 기준선 Git blob의 렌더러와 후보를 각각 SubViewport로 그려 byte/pixel 비교했다. 배경의 시간 의존 입자까지 포함한 1920×1080 전체 프레임의 byte 동등성을 주장하지 않는다. 캡처와 로그는 이 트리의 ignored 로컬 증거로 유지하며 Git에 넣지 않았다.

재현 진입점: `godot/tools/run_route_aim_full_bleed_vulkan_qa.ps1 -Stage 1` 또는 `-Stage 2`. 실제 엔진 경로가 자동 해석되지 않으면 `-GodotExe`를 지정한다. baseline 소스는 고정한 `02d987a83` Git blob에서 task-local `.godot/pw5`로 읽는다.

## 남은 범위와 분류

- 최종 기능/환경 RED 없음. 개발 중 실패 및 의도적 반증 로그는 최종 GREEN 증거와 구분했다.
- 초기 회귀 묶음에 선택한 `tower_route_pickup_icon_visibility_smoke.gd`는 이 기준선에 없었다. 파일 선택 오류를 수정했고, 본 트리 WIP를 가져오지 않았다. 최종 13개 묶음에 해당 누락 파일은 없다.
- 실제 장면 QA와 resume 종료에 `ObjectDB instances leaked at exit`, 시작에 `WritheEmberMaterial: unknown preset 'smasher_void_phantom_writhe'` 경고가 남는다. serious-error classifier와 정상 종료 게이트는 통과했으며, 이번 범위에서 해당 경고를 수정하지 않았다.
- 전체 nightly, 전체 프로젝트 경고 스캔, 별도 성능 인과 측정은 실행하지 않았다. 변경 파일 검사와 위 지정 게이트의 통과만 보고한다.
- 관제탑은 이 브랜치의 구현 및 보고서 커밋을 검토하여 착지한다. 본 세션에서 통합/푸시는 수행하지 않는다.
