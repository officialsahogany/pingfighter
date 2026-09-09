# 지시문 정산 결과 오버레이 `has_visible_effects` 아리티 수리 (Codex)

발행: 관제탑 2026-09-09. 정산(스테이지 클리어 결과) 화면을 그릴 때마다 `SCRIPT ERROR` 가 3회 터진다. GRT-048 아리티 트랩이며, **페이크가 생산보다 관대해 씰이 이 결함을 놓쳤다.**
직접 결과: 승리 보상·정산 지도 미리보기 배치(`9a1cdb4ec`)의 실창 Vulkan 최종 게이트가 "SCRIPT ERROR 0" 을 충족하지 못해 RED 로 남았다. 이 수리가 그 게이트의 선행 조건이다.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리는 마지막 절의 재사용 지정을 따른다.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치 커밋 후 보고. 레인 가드 준수.

## 관제탑 확정 진단

```text
Invalid call to function 'has_visible_effects' in base 'RefCounted (runtime_perk_overlay_renderer.gd)'. Expected 2 argument(s).
at: should_draw_overlay (res://scripts/ui/stage_clear_result_runtime_overlay_presenter.gd:72)
```

- 선언: `godot/scripts/hud/runtime_perk_overlay_renderer.gd:628-631`
  ```gdscript
  func has_visible_effects(
  	runtime_state: Object,
  	mythic_item_runtime: Object = null
  ) -> bool:
  ```
  이 렌더러는 `treasure_hunt` 를 **0회** 언급한다(전수 grep). 세 번째 인자를 받을 설계가 애초에 아니다.
- 호출: `godot/scripts/ui/stage_clear_result_runtime_overlay_presenter.gd:71-75` 가 `runtime_state`, `mythic_item_runtime`, `treasure_hunt_runtime` **3개**를 넘긴다. `has_method("has_visible_effects")` 게이트는 통과하므로 호출 순간에 터진다.
- **씰이 못 잡은 이유**: `godot/tests/stage_clear_result_runtime_overlay_presenter_smoke.gd:58` 의 페이크가
  `func has_visible_effects(_runtime_state, _mythic_item_runtime = null, _treasure_hunt_runtime = null)` 로 **인자 3개를 받도록 선언**돼 있다. 페이크가 생산 시그니처보다 관대해 호출자 경로 씰이 초록으로 남았다(GRT-048: 호출자 경로 씰은 직접 런타임 씰이 아니다).
- 정상 참조 대조: `godot/scripts/plaza/plaza_scene.gd:842` 는 같은 렌더러를 **인자 1개**로 부른다. 즉 3인자 호출은 이 한 곳뿐이다.

## 수리 방향 — 세 번째 인자를 제거한다 (렌더러 확장 아님)

`should_draw_overlay` 는 문제의 호출 **바로 앞줄**에서 이미 단락한다.

```gdscript
if is_runtime_perk_choice_active(runtime_perk_state) or is_treasure_hunt_effect_active(treasure_hunt_runtime):
	return true
```

즉 `treasure_hunt_runtime` 은 이 지점에 도달할 때 이미 "효과 없음"으로 판정된 상태다. 렌더러에 세 번째 인자를 새로 만들면 **죽은 분기**가 된다. 호출부에서 인자를 빼는 것이 정답이다.

1. `stage_clear_result_runtime_overlay_presenter.gd:72-76` 의 호출을 `has_visible_effects(runtime_perk_state, mythic_item_runtime)` 2인자로 고친다. `should_draw_overlay` 의 시그니처와 앞선 단락 조건은 그대로 둔다.
2. `runtime_perk_overlay_renderer.gd` 는 **무편집**. 인자를 늘리지 말 것.
3. **페이크를 생산 시그니처에 맞춘다.** `stage_clear_result_runtime_overlay_presenter_smoke.gd:58` 의 세 번째 파라미터를 삭제해 인자 2개로 만든다. 이 조임이 이번 수리의 실질적 봉인이다 — 페이크가 관대한 채로 두면 같은 결함이 다시 통과한다.
4. `rg "class Fake.*Overlay|has_visible_effects" godot/tests` 로 **같은 형태의 관대한 페이크를 전수 조사**한다. 렌더러/오버레이 계열에서 생산보다 인자를 더 받는 페이크가 더 있으면 함께 조인다. 발견 목록을 보고에 남긴다(수리 범위는 `has_visible_effects` 계열로 한정).

## 씰

- 기존 `tests/stage_clear_result_runtime_overlay_presenter_smoke.gd` 를 쓰되, 페이크를 2인자로 조인 뒤 통과할 것. **역방향**: 호출부를 3인자로 되돌리면 이 씰이 RED(현재는 GREEN 이 되어 버린다는 것이 결함의 핵심).
- 추가 레그: **실제 `runtime_perk_overlay_renderer`** 인스턴스를 `should_draw_overlay` 에 넣어 호출이 런타임 오류 없이 반환하는 것을 확인한다. 페이크만으로는 이 결함을 다시 놓친다.
- 회귀: `stage_clear_result_show_flow_handler_smoke` 는 **선재 RED** 이므로 이번 수리로 초록이 되기를 기대하지 말고 분리 기록만 한다(별건, 아래 참조).

## QA — 이번 배치의 실질 수락 조건

정산 화면을 실제로 그리는 실창 Vulkan 실행에서 **`SCRIPT ERROR` 0**. 760×750·2020×1246 각 1회.
이어서 `godot/tools/run_victory_reward_result_map_preview_visual_qa.ps1` 을 **두 해상도 모두 재실행해 wrapper exit 0** 을 받는다. 이것이 `9a1cdb4ec` 배치가 남긴 미충족 게이트다.
표준 게이트: 접촉 `.gd` 경고 스캔, headless load, `git diff --check`.

## 선재 사항(이번 배치에서 고치지 말 것)

`stage_clear_result_show_flow_handler_smoke` — `FakeRegistry` 에 `get_instance` 부재(`stage_clear_result_show_state_data.gd:20` 호출). 9/3 PASS → 9/6 FAIL 로 확인된 별개의 선재 회귀다. 같은 "페이크가 생산 계약을 못 따라감" 계열이지만 원인 파일이 다르므로 섞지 않는다.
`match_score_event_controller_smoke` 타임아웃, `scoreboard_hwangyeokjeon_scroll_smoke` 도 선재.

## 범위 밖

렌더러 기능 변경, `treasure_hunt` 효과를 오버레이에 새로 반영하는 일, 정산 화면 레이아웃·문구, 지도 미리보기 동작, 불씨 규칙.

## 작업 트리 — 신규 생성 금지, 재사용

저장공간 가드가 신규 트리 생성을 막는다. `D:/codex_tmp/bosspong_fb23_perf_r1_91f719e5e` 를 재사용한다. 직전 점유였던 지도 미리보기 배치가 본 트리 `9a1cdb4ec` 로 착지 완료됐고, 브랜치 `codex/victory-reward-map-preview-20260909`(tip `a5f33bfdb`)는 보존된다.
절차: 잠금 해제 → `git -C D:/codex_tmp/bosspong_fb23_perf_r1_91f719e5e switch -c codex/result-overlay-arity-fix-20260909 <기준 HEAD>` → 미추적 `.import`/`.uid` 는 임포트 캐시이므로 **그대로 둔다**(`git clean` 금지).
**주의**: 그 트리의 `godot/.godot/victory_map_evidence/` 에는 지도 미리보기 배치의 캡처·로그가 무시 파일로 남아 있다. 재사용 전에 지우지 말 것. 관제탑이 별도 보존 여부를 판단한다.

## 보고

씰 라인(정·역), 실 렌더러 레그 라인, 관대한 페이크 전수 조사 목록, 두 해상도 Vulkan wrapper exit 0 과 SCRIPT ERROR 0 증거, 브랜치 tip SHA·접촉 경로.
