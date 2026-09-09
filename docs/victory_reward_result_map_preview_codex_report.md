# 승리 보상·정산 지도 미리보기 후보 보고 — 2026-09-09

## 판정과 기준

- 기준: `b6bf6343c8d01da76a74a4bfa49c87dd2deb959c`.
- 브랜치: `codex/victory-reward-map-preview-20260909`.
- 재사용 트리: `D:/codex_tmp/bosspong_fb23_perf_r1_91f719e5e`.
- **기능 씰 PASS, 실창 표시 확인, 최종 Vulkan 오류 0 게이트 RED(선재 오류).**
  인계서의 미검증 후보 커밋 지시에 따라 후보로 보고합니다. 착지·푸시하지 않았습니다.
- 이전 불씨/FB23 브랜치는 보존했습니다. 기존 `.import` 변경 2건과
  미추적 `.import`/`.uid` 91건을 정리하거나 이번 커밋에 포함하지 않았습니다.

## 수정 및 추가 진단

입력 삽입 위치는 `godot/scripts/core/battle_scene_input_controller.gd:372`
(`_handle_victory_loot_input`, external modal 조기 반환 뒤)와
`godot/scripts/core/battle_terminal_screen_input_router.gd:72`
(`_handle_stage_clear_result`, 무공 선택 분기 뒤)입니다. 모두 무조건 소비 앞이며
최상위 라우터 순서를 변경하지 않았습니다.

`battle_tower_map_overlay_input_router.handle_read_only_preview_shortcut`와
`tower_ascent_flow_map_overlay_runtime.open_read_only_map_preview`를 공용으로
사용합니다. 기존 무공 선택 API는 호환 위임으로 남겼습니다. 승리 보상·정산
활성 상태를 생산 모듈에서 확인하며 일반 열기의 pending 층 공개 거부는 유지합니다.
열 수 없는 M은 해당 화면의 기존 소비 경로에 남습니다.

실제 정산 화면에는 인계서의 입력 두 분기 외에 다음 연결도 필요했습니다.

1. 포커스를 가진 결과 Control의 GUI 입력이 M을 먼저 소비했습니다.
   `stage_clear_result_input_scene_handler`가 M을 미처리로 돌려 실제
   `BattleSceneInputController`에 도달하게 했습니다.
2. 결과 Control은 z=1200이고 terminal draw는 배틀 draw 전에 반환했습니다.
   따라서 상태만 열어서는 지도 픽셀이 보이지 않았습니다. terminal draw가
   미리보기 중 기존 지도 draw로 진행하도록 하고, 결과 화면 소유자가 Control의
   가시성·포커스를 임시 보존/복구합니다.
3. terminal idle 역시 지도 갱신 전에 반환했습니다. 미리보기와 닫힘 fade 중에는
   지도 presentation만 한 번 갱신하고 결과 화면 갱신은 보류합니다.
   결과 `active` 및 물리 게이트는 계속 유지합니다.

`main.gd`, 지도 렌더, 보상 생성/구매 규칙, 불씨, 패배 화면, RNG는 수정하지 않았습니다.
소유권 경계는 architecture/ledger에 기록했습니다.

## 정방향·역방향 증거

모든 경로는 기존 `tests/tower_ascent_map_overlay_input_smoke.gd`에 추가했습니다.
생산 입력 컨트롤러 → 실제 victory-loot/reward-pick 및 result 활성 판정 → 공용
지도 flow를 통과합니다. 정상 키의 구매/완료 호출만 관찰 fixture로 기록합니다.

```text
[TerminalMapPreview] screen=victory_reward passed=true production_input=true freeze_checks=6 lifecycle_hooks=[0, 0, 0, 0]
[TerminalMapPreview] screen=result passed=true production_input=true freeze_checks=6 lifecycle_hooks=[0, 0, 0, 0]
tower_ascent_map_overlay_input_smoke: ok pending_reward_previews=1
Smoke summary: PASS=9 FAIL=0 TOTAL=9
All Godot smoke tests passed.
```

- 두 화면에서 M 열기 → M 닫기, M 열기 → ESC 닫기를 각각 검증했습니다.
- 선택 인덱스 1, `spent_flags`, 구매 호출 이력, 정산 활성·스크롤 상태 및
  flow snapshot/RNG/pending 상태를 보존합니다. 지도 위 좌우·Enter는 원래 화면으로
  새지 않으며, 닫은 후 좌우·Enter·Space는 기존 화면이 처리합니다.
- flag off, flow 부재, registry의 모달 소유자 부재에서 M을 아래로 흘리지 않습니다.
  victory external modal 우선권도 유지합니다.
- 일반 지도는 pending 상태에서 계속 거부됩니다.
- 각 화면에서 개폐 전/중/후 총 6회 물리 차단을 확인했습니다.
  보상은 `BattleFrameFlowController`의 player/ball/boss/lingpet/items/effects
  콜백이 0회, 정산은 `BattlePhysicsGateCoordinator.should_block`가 참입니다.
- GRT-058: read-only 경로는 `_modal_lifecycle.enter/leave`를 둘 다 우회합니다.
  기존 화면이 freeze를 소유하며 capture/pause/resume/arm은 각각 추가 0회입니다.
- 정산 idle/draw, Control 숨김·복원 및 마지막 닫힘 프레임까지 update 0회도 검증합니다.
- 기존 부모 fixture는 `_process`를 꺼 두므로, 새 부트 준비 pump를 직접 완료하도록
  준비를 보완했습니다. 미완료 부트 가드를 생산 코드에서 완화하지 않았습니다.

반증은 파일 내 임시 패치로 시행한 뒤 원복했습니다. 두 실행 모두 실제 wrapper exit 1,
`Smoke summary: PASS=0 FAIL=1 TOTAL=1`이며 parser 실패가 아닌 다음 주장 실패입니다.

```text
ERROR: victory_reward M must open read-only via production input controller
ERROR: result M must open read-only via production input controller
```

- `red_removed.log`: 두 삽입 분기를 제거.
- `red_after_consume.log`: 두 삽입 분기를 무조건 `return true` 뒤로 이동.
- 원복 뒤 `final_smokes.log`: 필수 7개 + terminal idle/draw owner 2개, 총 9개 PASS.

접촉 GD 10개 경고 스캔 exit 0, `Godot warning scan passed with no GDScript warnings.`
Headless load exit 0, graceful shutdown 및 `Godot headless load check passed.`
`git diff --check`도 통과했습니다. 신규 smoke 파일은 없어 CI/pre-push 목록 변경은 없습니다.

## Vulkan 캡처와 남은 게이트

Godot 4.6.2, Vulkan Mobile, RTX 5070. 전용 wrapper는 `-AllowDuringPlay`, 고유 로그,
priority finally 복원을 사용합니다. QA는 생산 MainScene과 실제 reward/result Control,
Viewport 입력 전달(포커스 포함), 생산 terminal idle과 MainScene draw를 사용합니다.
배틀 시뮬레이션은 fixture에서 정지하고 보상/정산 진입 상태만 준비했습니다.

760×750·2020×1246 모두 개폐/상태/픽셀 존재 assertion은 통과하고 각각 6장 저장했습니다.
보상 카드 수는 기준 `tower_reward_pick_offer_builder.gd:32`의 `CARD_COUNT=4`입니다.
인계서의 3장에 맞추려고 보상 수를 바꾸지 않고 실제 4장·선택 인덱스 1을 보존했습니다.
캐릭터/배경 효과 때문에 전체 이미지의 픽셀 동일성은 주장하지 않습니다.

아래 2020×1246 대표 4장을 직접 확인했습니다.

- [보상에서 지도](../godot/.godot/victory_map_evidence/large_34072_20260909033357960/reward_map.png)
- [보상 카드 복귀](../godot/.godot/victory_map_evidence/large_34072_20260909033357960/reward_restored.png)
- [정산에서 지도](../godot/.godot/victory_map_evidence/large_34072_20260909033357960/result_map.png)
- [정산 복귀](../godot/.godot/victory_map_evidence/large_34072_20260909033357960/result_restored.png)

760×750 자료는 `godot/.godot/victory_map_evidence/small_15688_20260909033305646/`에 있습니다.
두 크기에서 보상 복귀와 지도 표시를 확인했습니다. 기존 760px 보상 문구의 밀집/겹침과
지도 레이아웃은 이번 변경 대상이 아닙니다.

**Vulkan wrapper는 두 크기 모두 exit 1입니다.** 엔진 exit 0과 기능 assertion 성공에도
정산 렌더에서 다음 `SCRIPT ERROR`가 각 실행에 3회 있어 실패로 분류했습니다.

```text
Invalid call to function 'has_visible_effects' in base 'RefCounted (runtime_perk_overlay_renderer.gd)'. Expected 2 argument(s).
at: should_draw_overlay (res://scripts/ui/stage_clear_result_runtime_overlay_presenter.gd:72)
```

기준 `b6bf6343c`에도 presenter가 인자 3개를 전달하고 renderer 선언은 2개입니다.
두 파일 모두 기준 blob과 변경 없음으로 확인했으며 이번 후보에서 수정하지 않았습니다.
정산 화면을 처음 그리는 시점부터 발생하므로 지도 진입의 실패로 분류하지 않습니다.
다만 요구된 **SCRIPT ERROR 0 최종 수락은 미충족**입니다. 이 선재 호출 계약을 별도
수리한 기준에서 두 Vulkan wrapper를 다시 실행해야 합니다.

인계서에 명시된 `stage_clear_result_show_flow_handler_smoke`의 FakeRegistry 문제,
`match_score_event_controller_smoke` 타임아웃, `scoreboard_hwangyeokjeon_scroll_smoke`
선재 사항은 수리하거나 이번 배치에서 재실행하지 않았습니다.

## 증거 위치와 인계

전체 로그: `godot/.godot/victory_map_evidence/`.
`final_smokes.log`, `red_removed.log`, `red_after_consume.log`, `final_warnings.log`,
`load.log`, `qa_small_final.log`, `qa_large_verified.log` 및 각 크기의 engine/output 로그를
보존합니다. 레인 차단은 이번 실행 중 발생하지 않았습니다. 성능/전체 nightly 수락은
주장하지 않습니다. 캡처·로그는 ignored 증거이므로 트리 회수 전에 보관해야 합니다.

후보는 review_pending이며 본 트리 통합·푸시·워크트리 삭제는 수행하지 않았습니다.
