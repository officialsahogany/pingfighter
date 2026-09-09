# 정산 결과 오버레이 인자 수 수리 보고

## 후보와 범위

- 기준 HEAD: `9a1cdb4ec984d147cf509f0ecb434d18123a919e`.
- 브랜치: `codex/result-overlay-arity-fix-20260909`.
- 재사용 트리: `D:/codex_tmp/bosspong_fb23_perf_r1_91f719e5e`.
- 사용자 확인에 따라 이전 후보 `a5f33bfdb`는 본 트리 `9a1cdb4ec`에 착지 완료한 것으로 취급했다. 이전 후보 브랜치는 보존했다.
- 본 트리 편집·통합·푸시 없이 자기 브랜치 후보만 작성했다.

정산 장면의 draw scene handler → runtime overlay scene handler →
`StageClearResultRuntimeOverlayPresenter.should_draw_overlay` 경로에서
실제 `RuntimePerkOverlayRenderer.has_visible_effects`는 최대 2인자인데 3인자로 호출했다.
호출부에서 `treasure_hunt_runtime` 인자만 제거했다. 앞선 퍽 선택·보물찾기 효과 단락,
presenter의 공개 시그니처, 렌더러 자체, 정산 레이아웃·문구·지도 동작은 변경하지 않았다.

접촉 경로:

1. `godot/scripts/ui/stage_clear_result_runtime_overlay_presenter.gd`: 2인자 호출로 수정.
2. `godot/tests/stage_clear_result_runtime_overlay_presenter_smoke.gd`: 페이크 2인자 계약, 단락 호출 횟수 검증, 실 렌더러 호출 레그.
3. `godot/tests/battle_scene_frame_controller_draw_order_smoke.gd`: 추가 발견된 3인자 페이크를 2인자로 조임.
4. 이 보고서.

## 페이크 전수 조사

`rg "class Fake.*Overlay|has_visible_effects" godot/tests`와 함수 선언 검색으로
`has_visible_effects` 구현 10개를 확인했다. 런타임 퍽 오버레이 렌더러 대역 4개 중
생산보다 많은 인자를 받던 2개를 고쳤다. 나머지 6개는 각 생산 소유자의 0인자 계약과 일치했다.
동명 호출·문자열 검사와 `has_visible_effects_for_skill`은 이 10개 구현 수에 넣지 않았다.

| 테스트 파일 | 대역 | 기존 → 최종 인자 수 | 판정 |
|---|---|---|---|
| `stage_clear_result_runtime_overlay_presenter_smoke.gd` | `FakeOverlayRenderer` | 3 → 2 | 수정 |
| `battle_scene_frame_controller_draw_order_smoke.gd` | `FakeRuntimePerkOverlayRenderer` | 3 → 2 | 수정 |
| `battle_scene_victory_modal_draw_order_smoke.gd` | `FakeRuntimePerkOverlayRenderer` | 2 → 2 | 계약 일치 |
| `tower_guardian_spring_slot_and_prayer_smoke.gd` | `CountingRuntimePerkOverlayRenderer` | 2 → 2 | 계약 일치 |
| `active_item_runtime_render_facade_direct_smoke.gd` | `FakeThrowController` | 0 → 0 | `active_item_throw_controller` 계약 일치 |
| `active_item_runtime_render_facade_smoke.gd` | `FakeThrowController` | 0 → 0 | 동일 |
| `feedback12_r6_laurel_leaf_projection_smoke.gd` | `DrawSpyShieldState` | 0 → 0 | `laurel_leaf_shield_state` 계약 일치 |
| `mythic_item_field_render_budget_smoke.gd` | `FakeVisibleState` | 0 → 0 | field renderer의 `_state_has_visible_effects` 호출 계약 일치 |
| `smasher_plasma_fx_host_smoke.gd` | `FakePlasmaSpyState` | 0 → 0 | `smasher_plasma_state` 계약 일치 |
| `weather_event_render_budget_smoke.gd` | `FakeWeather` | 0 → 0 | `weather_event_state` 계약 일치 |

원문 검색 증거: [페이크 조사](../godot/.godot/result_overlay_arity_evidence/has_visible_effects_fake_audit.txt).
수리 범위는 `has_visible_effects` 계열이며 별도 `draw` 계약은 변경하지 않았다.

## 정방향·역방향 검증

실 렌더러 레그는 `RuntimePerkOverlayRenderer.new()`를 presenter에 전달한다.
상태 입력은 페이크로 제어하고 렌더러는 생산 인스턴스를 쓴다. null·비활성·피드백 활성·
신화 활성 효과·효과 종료의 5상태를 검증한다. 두 활성 레그에서는 presenter의 선택·보물찾기
단락을 모두 false로 유지하므로 실제 renderer 호출을 지나야 true가 나온다.

```text
[ResultOverlayArity] real_renderer: ok null/inactive/feedback/mythic/cleared caller=should_draw_overlay
stage_clear_result_runtime_overlay_presenter_smoke: ok
```

초기 관련 스모크 3개 wrapper exit 0, `PASS=3 FAIL=0 TOTAL=3`.
[초기 정방향 로그](../godot/.godot/result_overlay_arity_evidence/green_initial.log).

역방향은 호출부에 세 번째 인자만 임시 복원했다. 엄격한 페이크와 실 렌더러에서 모두
`Expected 2 argument(s)`가 발생했고 표준 wrapper exit 1, `PASS=0 FAIL=1 TOTAL=1`을 확인했다.
실 렌더러 피드백·신화 활성 true 어서션도 실패했다. 임시 변경은 focused patch로 제거했다.
[역방향 로그](../godot/.godot/result_overlay_arity_evidence/red_three_args.log).

최종 복원 후 다음 4개를 표준 wrapper로 실행해 exit 0을 받았다.

- `stage_clear_result_runtime_overlay_presenter_smoke`
- `battle_scene_frame_controller_draw_order_smoke`
- `battle_scene_victory_modal_draw_order_smoke`
- `tower_ascent_map_overlay_input_smoke`

```text
[TerminalMapPreview] screen=victory_reward passed=true production_input=true freeze_checks=6 lifecycle_hooks=[0, 0, 0, 0]
[TerminalMapPreview] screen=result passed=true production_input=true freeze_checks=6 lifecycle_hooks=[0, 0, 0, 0]
Smoke summary: PASS=4 FAIL=0 TOTAL=4
All Godot smoke tests passed.
```

[최종 정방향 로그](../godot/.godot/result_overlay_arity_evidence/green_final.log).
접촉 `.gd` 3개 경고 스캔 exit 0,
`Godot warning scan passed with no GDScript warnings.`
([로그](../godot/.godot/result_overlay_arity_evidence/warnings.log)).
headless load exit 0, `[ApplicationQuitCoordinator] graceful headless shutdown complete`,
`Godot headless load check passed.`
([로그](../godot/.godot/result_overlay_arity_evidence/load.log)).
전체 `git diff --check` exit 0
([로그](../godot/.godot/result_overlay_arity_evidence/diff_check.log)).

## Vulkan 및 보존 증거

기존 `run_victory_reward_result_map_preview_visual_qa.ps1`을 그대로 사용한다.
이 QA는 실제 MainScene/정산 Control을 Vulkan으로 그려 `result_before`·`result_restored`를
캡처하며 보상·정산 각각 M 지도 미리보기와 상태 복귀도 검증한다.

Godot 4.6.2 / Vulkan 1.4.325 / Forward Mobile / NVIDIA GeForce RTX 5070에서 두 실행 모두
wrapper exit 0과 `SCRIPT ERROR` 0을 확인했다. 각 실행의 정산 전·복귀 캡처를 직접 확인했다.
따라서 이전 지도 미리보기 배치에서 남았던 정산 인자 오류 및 두 해상도 Vulkan 게이트를 해소했다.

| 해상도 | wrapper exit | SCRIPT ERROR | 캡처 | 증거 |
|---|---:|---:|---:|---|
| 760×750 | 0 | 0 | 6 | [wrapper](../godot/.godot/result_overlay_arity_evidence/qa_small.log), [engine](../godot/.godot/victory_map_evidence/small_25480_20260909035437410/engine.log) |
| 2020×1246 | 0 | 0 | 6 | [wrapper](../godot/.godot/result_overlay_arity_evidence/qa_large.log), [engine](../godot/.godot/victory_map_evidence/large_42836_20260909035643407/engine.log) |

```text
victory_reward_result_map_preview_visual_qa: ok size=(760, 750) captures=6
victory_reward_result_map_preview_visual_qa: ok size=(2020, 1246) captures=6
Victory reward result map preview Vulkan QA passed: <각 PID/시각별 증거 폴더>
```

대표 캡처:

- 760×750: [정산 표시](../godot/.godot/victory_map_evidence/small_25480_20260909035437410/result_before.png), [지도](../godot/.godot/victory_map_evidence/small_25480_20260909035437410/result_map.png), [정산 복귀](../godot/.godot/victory_map_evidence/small_25480_20260909035437410/result_restored.png).
- 2020×1246: [정산 표시](../godot/.godot/victory_map_evidence/large_42836_20260909035643407/result_before.png), [보상 지도](../godot/.godot/victory_map_evidence/large_42836_20260909035643407/reward_map.png), [정산 복귀](../godot/.godot/victory_map_evidence/large_42836_20260909035643407/result_restored.png).

정산 인물 애니메이션은 캡처 사이에 진행된다. 전체 이미지의 픽셀 동일성을 주장하지 않으며,
기존 QA의 선택·구매 기록·스크롤 상태 어서션과 실제 표시·복귀를 확인했다.
Vulkan 원본 로그에는 texture prewarm 지연, WritheEmber preset, ObjectDB 종료 경고가 남는다.
이 런타임 경고는 접촉 GDScript 경고 스캔의 0건과 구분하며 무경고·무누수 판정은 하지 않는다.

재사용 전 `godot/.godot/victory_map_evidence/`의 기존 55개 파일(54,147,326바이트)을
SHA-256 manifest로 기록했다. 새 실행은 wrapper의 PID/시각별 하위 폴더에 추가하며 기존 파일은 보존한다.
[기존 증거 manifest](../godot/.godot/result_overlay_arity_evidence/preserved_victory_manifest.json).
최종 재검사 `PRESERVED_VICTORY_EVIDENCE checked=55 changed_or_missing=0`:
[해시 보존 확인](../godot/.godot/result_overlay_arity_evidence/preservation_verified.log).
미추적 `.import`/`.uid` 및 선재 자산 변경은 커밋에서 제외한다.

## 선재 사항과 검증 한계

인계 문서가 지정한 `stage_clear_result_show_flow_handler_smoke`의 FakeRegistry `get_instance`
부재, `match_score_event_controller_smoke` 타임아웃, `scoreboard_hwangyeokjeon_scroll_smoke`
실패는 별건으로 유지하며 이번에 재실행·수정하지 않았다.
전체 nightly 및 성능 인과 측정의 통과를 주장하지 않는다.
