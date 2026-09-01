# 피드백19 CD-2 희귀 상승무공 아이콘 후보 및 배선 보고서

상태: **관제탑 최종 승인 · 6종 일괄 프로덕션 배선 완료**
런타임 연결: **완료**

v1 실창/Vulkan 비교 캡처: `godot/assets/art_candidates/feedback19_cd/rare_ascension/qa/rare_ascension_candidate_comparison_1180x760.png`

v2 64px 1:1 Vulkan 재제출 캡처: `godot/assets/art_candidates/feedback19_cd/rare_ascension/qa/rare_ascension_candidate_v2_runtime_1x_1180x760.png`

## 관제탑 판정 대응

`docs/feedback19_cd2_rare_ascension_icon_art_verdict.md`의 조건부 승인 방향을 유지하고 다음 세 건만 수정했다. 관제탑은 2026-09-01 수정본을 재확인해 **배선 착수 가능**으로 최종 승인했다.

- `core_stabilize`: v1 1프레임의 외곽 림을 8프레임 전체에 동결했다.
- `limit_break`: v1 1프레임의 외곽 림을 동결하고 하단 원 바깥 잔점을 제거했다.
- `returning_light_step`: 내부 문양과 림은 유지하고 원 바깥 알파 잔점만 제거했다.

직접 ImageGen 편집 결과는 체크무늬/불투명 배경과 내부 문양 재해석이 생겨 모두 반려했다. 최종 v2는 승인된 v1의 내부 프레임을 그대로 보존하고 `build_feedback19_cd_rare_ascension_art_revision.ps1`가 첫 프레임 림 동결과 프레임별 최대 8방향 연결 성분 알파 정리만 결정적으로 적용한다. v1 파일은 비교와 역추적을 위해 그대로 남겼다.

## 실제 정본 경로

- 공용 소유자는 `godot/scripts/hud/runtime_perk_icon_renderer.gd`이다.
- 절세무공 애니메이션은 `PERK_SHEET_PATHS`의 8프레임 1024x128 시트를 우선 로드하고, 250ms 간격으로 `_get_sheet_region()`이 프레임을 선택한다.
- 모든 표면은 같은 `draw_icon()`을 사용한다. 따라서 승인 후에도 별도 희귀 전용 렌더러를 만들지 않고 이 시트 경로만 확장해야 한다.
- 6종은 `godot/scripts/characters/perk_fusion_byproduct_catalog.gd`의 `rare` 상승무공이다.
- 승인본은 `godot/assets/sprites/perks/fusion_byproducts/*_orb_sheet.png`로 일괄 승격했고, 기존 `*_orb.png`는 로드 실패 시 정적 폴백으로 유지했다.

## 승인 후보

`godot/assets/art_candidates/feedback19_cd/rare_ascension/`에 다음 8x1 시트를 만들었다.

1. `core_stabilize_icon_sheet_candidate_v2.png`
2. `limit_break_icon_sheet_candidate_v2.png`
3. `dual_catalyst_icon_sheet_candidate_v1.png`
4. `linked_arsenal_icon_sheet_candidate_v1.png`
5. `returning_light_step_icon_sheet_candidate_v2.png`
6. `spellbreaker_guard_icon_sheet_candidate_v1.png`

각 시트는 1024x128, 8프레임, 투명 배경이다. 기존 6종의 색과 문양 정체성을 유지하면서 절세무공 시트의 고정 외곽 인장과 내부 광원 변화 언어를 적용했다. 생성 원본과 SHA-256은 `candidate_manifest.json`에 고정했다.

## 소비자 감사

| 표면 | 실제 호출 경로 | 승인 후 기대 경로 |
| --- | --- | --- |
| 승리 보상 카드 | `tower_reward_pick_state.gd` -> `runtime_perk_overlay_renderer.gd` -> `draw_icon()` | 공용 시트 |
| 합일 결과 | `runtime_perk_overlay_renderer.gd` -> `perk_fusion_overlay_renderer.gd` -> `draw_icon()` | 공용 시트 |
| TAB 무공 보유 목록 | `character_info_overlay_perk_presenter.gd` -> `draw_icon()` | 공용 시트 |
| 전투 상태 HUD | `runtime_perk_overlay_renderer.gd` 상태 셀 -> `draw_icon()` | 공용 시트 |
| 보상/수집 결과 카드 | `stage_clear_result_reward_card_draw_helper.gd` -> `draw_icon()` | 공용 시트 |

## GRT-043 및 런타임 씰

- 6종을 `PERK_SHEET_PATHS`와 250ms 프레임 간격 맵에 등록했다. `_build_prewarm_asset_jobs()`가 기존 공용 시트 프리웜 큐에 자동 포함하며 별도 희귀 전용 캐시나 드로우 패스를 만들지 않았다.
- 동적 품질에서는 공용 `_get_sheet_region()`이 8프레임을 250ms 간격으로 진행한다.
- UI-004 48 FPS 캡 및 144 FPS 고주사율 정적 LOD에서는 공용 프레임 선택이 0번 프레임을 고정하고 `CharacterInfoOverlayCore`가 TAB 애니메이션 재그리기 간격을 0으로 내려 상시 재그리기 비용을 제거한다.
- 화면당 아이콘 1개는 기존과 동일하게 시트 1장·리전 1회 텍스처 드로우다. 추가 비용은 승인된 시트 6장 프리웜과 동적 LOD의 250ms 가시 프레임 갱신뿐이다.
- GRT-043 크기 상한은 시트당 1024x128 RGBA(디코드 512KiB), 6종 합계 3MiB로 고정한다. 승인 PNG의 최대 소스 크기는 297,654바이트이며 이 상한을 넘는 후속 교체는 별도 VRAM 압축 검토 없이 허용하지 않는다.
- 후보 QA는 6종 각 8프레임의 내부 변화, 두 수정 대상의 외곽 림 8/8 동일성, 두 알파 수정 대상의 분리 잔점 0과 하단 누출 0, 실제 루프의 5프레임 전진, 64px 1:1 표시, 32px 0번 프레임 가독성을 GREEN으로 봉인한다. 루프 전진 단언 뒤 캡처 열은 0번 프레임으로 되돌려 같은 Vulkan 캡처 SHA가 반복 재현되게 했다.
- `feedback19_cd2_rare_ascension_icon_wiring_smoke.gd`가 승인 SHA-256, 1024x128/8프레임, sheet-first -> static 폴백, 공용 프리웜 등록, 250ms 프레임 전진, 48/144 FPS 정적 LOD frame 0, TAB 재그리기 0, 네 소비자 경로를 봉인한다.
- 실창 Vulkan QA는 보상 픽/전투, 합일 결과, TAB/도감, 결과 카드 네 프로덕션 진입점에서 6종 24회 드로우를 확인했다. 동적 캡처에서 4개 프레임 전진, 정적 캡처에서 6종 전부 frame 0을 확인했다.

## 배선 완료 결과

1. 승인된 6종만 프로덕션 경로로 승격했다.
2. 공용 소유자와 기존 절세무공 시트 파이프라인을 재사용했다.
3. 집중 스모크는 GREEN이며, `core_stabilize` 시트 맵을 제거한 역방향 fixture가 기대한 RED를 내도록 별도 확인한다.
4. CI와 pre-push 집중 목록에 동일 스모크를 같은 위치로 등록했다.
5. 실창 캡처는 `godot/.godot/codex_captures/feedback19_cd2_rare_ascension/`에 저장한다.
