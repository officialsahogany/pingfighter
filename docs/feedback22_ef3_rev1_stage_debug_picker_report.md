# EF-3 rev1 — F5 층별 보스 피커 검증 보고

- 기준: 발행 커밋의 부모 `602a2f4c057cc194ebf6ac51ddd36df3f2431901`.
- 브랜치: `codex/fb22-ef3-rev1-stage-picker-20260905`.
- 워크트리: `D:/codex_tmp/bosspong_fb22_ef3_rev1_602a2f4c0`.
- 완전 체크아웃 후 삭제 파일 0, 미해결 LFS 포인터 0, 초기 tracked diff 0.
  형제 트리 우선으로 원본 자산과 `.import` SHA-256을 대조해 캐시 2,651개를
  복사했다. 누락 0. 본 트리 편집·통합·푸시와 본 트리 임포트는 수행하지 않았다.
  [씨딩 기록](qa/feedback22_ef3_rev1_stage_picker/cache_seed.json)은 마지막 보충 실행
  1개 복사 결과이며, 앞선 실행은 2,650개였다.

## 모델과 진입 계약

`stage_debug_picker.gd`의 직접 작성한 `STAGE_OPTIONS`와 보스 이름 풋터를
제거했다. 로스터의 `FLOOR_BOSS_SLOTS` 키와 `get_floor_slots()`를 읽어
`[{floor, title, entries:[{id, variant, display_name, implemented}]}]`를 만든다.
표시명은 로스터가 해석하는 정본 이름, 제목과 층 표기는 층 제목 카탈로그를
사용한다. `implemented`는 오직 `status == STATUS_PORTED`로 파생한다.
null 슬롯은 로스터 API에서 제외된다. 모델은 생성 및 F5 열기 시 구성하며
렌더 루프에서 재구성하지 않는다.

일반 층은 1~8층, 보스 수는 3·3·3·1·1·1·1·1이다. 특수 층은 기존 진입 ID
10·11·12를 보존한다. 핸드오프 본문에는 12가 누락되어 있지만 기준 코드에는
이미 존재하므로 제거하지 않았다. 특수 로스터에는 개별 stage/variant가 없는
자리들이 있어 층 번호를 기존 진입 ID로 쓰고, 동일한 진입은 한 행으로 합친다.
9층은 새로운 진입이므로 추가하지 않았다. 결과는 11개 그룹, 17개 선택 행이다.

기준 코드의 Stage 2·3 피커는 variant를 전달하지 않았다. 새 목록의 각 보스를
선택할 수 있도록 해당 행의 variant를 기존 owner 필드 `stage_boss_variant`와
기존 `GameSelectionState.set_stage_boss_variant()`에 전달한다.
`_apply_selected_stage(owner, registry)`, `_sync_selection_state()`,
`set_stage()`, `_reset_runtime_for_stage()`의 기존 호출 인자는 바뀌지 않는다.
Stage 1은 dalji/gaksi/podo 경로를 유지한다. Stage 5 홍련·Stage 6 테트리서의
ID도 그대로다. 리셋·오디오·프리웜 함수 12개 본문은 기준과 동일하다.
[본문 및 호출 비교](qa/feedback22_ef3_rev1_stage_picker/source_contract.json).

표현은 기존 폰트·패널·상태 색을 사용하고, 층 헤더 아래 보스 행을 들여쓴다.
헤더는 클릭/선택 대상에서 제외한다. 위아래/WASD, 숫자 ID 단축키,
Enter/Space, Esc/우클릭, 마우스 행 선택을 유지하며 작은 화면에서는 휠과
키보드 선택 행 노출로 탐색한다. 다시 열면 Stage 1~3의 현재 variant를
정확히 선택하고 같은 층의 다른 보스는 현재 보스로 강조하지 않는다.

## 씰과 역검증

기존 `stage_debug_picker_runtime_reset_smoke`의 assertion은 모두 유지했다.
테스트 owner에 `stage_boss_variant` 필드만 추가했다.
신설 씰은 `stage_debug_picker_floor_grouping_smoke`이다.

| 검사 | 실제 결과 |
|---|---|
| 최종 관련 씰 5개 | 종료 0, `Smoke summary: PASS=5 FAIL=0 TOTAL=5` |
| 정본 모델/7개 언어 | `catalog locales=7 floors=11 entries=17` |
| 추가 슬롯 및 상태 차등 | `roster_addition=1 status_differential=2` |
| 실제 선택 상태·진입·탐색 | `routes=17 variants=9 real_selection_state=17 navigation=ok` |
| 실제 로스터 임시 확장 | 종료 0, `entries=18`, `routes=18`, `PASS=1 FAIL=0 TOTAL=1` |
| 피커에 4층 보스 행 하드코딩 | 종료 1, `FAIL=2`, `PASS=0 FAIL=1 TOTAL=1` |
| Stage 2·3 owner variant 전달 제거 | 종료 1, `PASS=0 FAIL=1 TOTAL=1` |

하드코딩 역검증의 실패는 `roster addition must automatically reach picker`와
`unported low ID must not be marked implemented`였다. variant 제거는 실제
owner/선택 상태로의 전달과 재개방 선택을 실패시켰다. 실제 로스터 확장은
4층 null 슬롯에 Stage 42 시험 슬롯을 일시 삽입하고 생산 F5 열기/진입 경로를
실행한 것이다. 모든 임시 변경은 focused patch로 원복했고 로스터 최종 diff는 0이다.

증거: [최종 GREEN](qa/feedback22_ef3_rev1_stage_picker/focused_green.txt),
[하드코딩 RED](qa/feedback22_ef3_rev1_stage_picker/hardcoded_roster_red.txt),
[variant 제거 RED](qa/feedback22_ef3_rev1_stage_picker/removed_variant_red.txt),
[실제 로스터 추가 GREEN](qa/feedback22_ef3_rev1_stage_picker/real_roster_addition_green.txt).

## 표준 게이트와 기준 실패

- 수정 GDScript 4개와 원복한 로스터까지 5개 경고 검사: 종료 0,
  `Godot warning scan passed with no GDScript warnings.`
- 헤드리스 로드: 종료 0,
  `[ApplicationQuitCoordinator] graceful headless shutdown complete`,
  `Godot headless load check passed.`
- `git diff --check`: 종료 0.
- harness verifier: 종료 0, `agent harness verification: ok`.
- CI `FOCUSED_SMOKE_TESTS`와 pre-push `$focusedSmoke`에 기존 리셋 씰 바로
  다음으로 신설 씰을 각각 한 줄 등재했다. 405/405개, 순서까지 일치한다.
- 전체 경고 스캔은 3,928개 중 2,250개까지 검사한 뒤 기존 폭발 아이템 테스트
  2개의 누락 상수 참조로 종료 1이다. 대상은
  `active_item_pokhwatan_rebrand_smoke`와
  `active_item_throw_dynamite_renderer_smoke`이다.
- 추가 실행한 `debug_menu_direct_switch_smoke`는 F5→F9 전환에서 종료 1이다.
  기준 피커로 잠시 되돌리고 diff 0을 확인한 상태에서도 동일한 오류 2개가
  재현되었다. 위 경고 실패도 같은 기준 상태의 focused 검사에서 재현됐다.
- 관련 씰 5개 중 기존 층 제목 씰은 ObjectDB leak 경고를 출력하지만 wrapper는
  통과했다. 최종 헤드리스 로드와 새 피커 씰·Vulkan QA에는 그 경고가 없다.

전체 경고 스캔과 확대 검사 전체를 GREEN으로 주장하지 않는다.
nightly 전체 씰, CI 405개 전체 실행, 자연 플레이 전 구간은 수행하지 않았다.
본 변경의 생산 모듈·입력·선택 상태·리셋 호출과 Vulkan 렌더 범위의 증거다.

증거: [focused warning](qa/feedback22_ef3_rev1_stage_picker/warning_focused_green.txt),
[headless](qa/feedback22_ef3_rev1_stage_picker/headless_green.txt),
[harness](qa/feedback22_ef3_rev1_stage_picker/harness_green.txt),
[전체 warning RED](qa/feedback22_ef3_rev1_stage_picker/warning_full_red.txt),
[기준 warning RED](qa/feedback22_ef3_rev1_stage_picker/warning_baseline_red.txt),
[기준 debug-switch RED](qa/feedback22_ef3_rev1_stage_picker/debug_switch_baseline_red.txt).

## 실창 캡처

760×750, Vulkan 1.4.325 / Forward Mobile / RTX 5070.
생산 `BattleDebugMenuShortcutRouter`의 F5 → `BattleDebugMenuSwitcher` →
등록 키 `stage_debug_picker` → modal gate →
`BattleSceneOverlayFrameController.draw()` → 피커 렌더를 실행했다.
전체 전투 씬을 실행한 캡처가 아니라 생산 입력/렌더 모듈을 통과하는 전용 QA
실창이다. 언어 테스트 override는 저장 설정을 쓰지 않는다.

종료 0, `captures=3 production_f5=3 overlay_draw=3`,
`F5 floor grouping Vulkan QA passed.`
[Vulkan 로그](qa/feedback22_ef3_rev1_stage_picker/vulkan_green.txt).

세 장 모두 직접 확인했고 첫 층부터 마지막 12층 행까지 표시된다.
영문·일문 층 제목은 카탈로그 값이며 긴 영문 제목도 잘리지 않는다.

| 한국어 전체 | 영문 헤더 | 일문 헤더 |
|---|---|---|
| [전체](qa/feedback22_ef3_rev1_stage_picker/f5_full_ko.png) | [en](qa/feedback22_ef3_rev1_stage_picker/f5_full_en.png) | [ja](qa/feedback22_ef3_rev1_stage_picker/f5_full_ja.png) |

## 접촉 경로

- `godot/scripts/core/stage_debug_picker.gd`
- `godot/tests/stage_debug_picker_runtime_reset_smoke.gd` (fake owner 필드 1개)
- `godot/tests/stage_debug_picker_floor_grouping_smoke.gd` 및 `.uid`
- `godot/tools/stage_debug_picker_floor_grouping_visual_qa.gd` 및 `.uid`
- `godot/tools/run_stage_debug_picker_floor_grouping_visual_qa.ps1`
- `.github/workflows/godot-ci.yml`
- `godot/tools/run_pre_push_checks.ps1`
- 이 보고서 및 `docs/qa/feedback22_ef3_rev1_stage_picker/` 증거
