# 호란 화기 배치 3 후보

- 기준선: 본 트리 `0261e9333021d542b22fbdedeb3436f7b705c76a`
- 격리 브랜치: `codex/commando-hwangyeok-batch3-20260923`
- 상태: `review_pending`. 착지는 관제탑 소관.

## 구현 범위

조준 오버레이 벽력완구·질려포통·화조뢰 3장, 무공 구슬 해동청·재장약·벽력완구·질려포통·화조뢰 5장, HUD 아이콘 3장과 16프레임 4×4 시트 3장, HUD 화기 틀 1장을 만들었다. 경로 등록부·고정 앵커 표·선택 화면 해동청 미리보기·몸 인셋 예외 표·승인된 테스트 경로/치수 기대값을 갱신했다. 렌더러와 프레임 수·그리기 배율·호란 몸 시트·절차 FX는 수정하지 않았다.

## 자산 증거

- [원화·출처·SHA·캔버스 매니페스트](batch3_asset_manifest.json)
- [캔버스·알파·고정 앵커·시트 경계·임포트 검사](batch3_asset_validation.json)
- [8종 조준 오버레이 20px 스트립](batch3_overlay_20px_strip.png)
- [구슬 5종 보드](batch3_skill_orb_board.png)
- [HUD 아이콘·시트 프레임 보드](batch3_hud_storyboard.png)
- [HUD 틀 기존/신규 나란히 비교](batch3_hud_frame_comparison.png)
- [기본 image_gen 프롬프트 세트](batch3_generation_prompts.md)
- [실제 Vulkan HUD 확대 보드](batch3_hud_vulkan_board.png) 및 [픽셀 전환 기록](batch3_hud_vulkan_pixels.json)

HUD 시트는 벽력완구 f4 격발과 f15=f0 재장전, 질려포통 설치·점화·무장 완료, 화조뢰 날개 주기와 f15=f0 이음새를 담는다. 새 HUD 틀은 기존 272×448 제목 띠·그림 창·탄 트레이 위치를 유지하면서 옻칠 청록 나무·금선·놋쇠 장식으로 바꿨다.

## 검증

| 게이트 | 결과 | 근거 |
| --- | --- | --- |
| 자산·임포트 | PASS | `BATCH3_ASSET_QA_OK assets=15 unique_uid=15`; 소스 15개 및 `.import` 15개; 스크래치 에디터 임포트 `BATCH3_EDITOR_IMPORT_PASS assets=15` |
| 수정 `.gd` 경고 | PASS | [로그](validation/batch3_warning_scan.log): `Godot warning scan passed with no GDScript warnings.` (8/8) |
| headless load | PASS | [로그](validation/batch3_headless_load.log): `Godot headless load check passed.` |
| 지정 smoke 6종 | PASS | [로그](validation/batch3_focused_smokes.log): `Smoke summary: PASS=6 FAIL=0 TOTAL=6`; `All Godot smoke tests passed.` |
| 760×750 Vulkan HUD 및 프레임 | PASS | [로그](validation/batch3_hud_vulkan.log): `BATCH3_HUD_VULKAN_OK weapons=3 frames=48 captures=54 root=760x750` |
| `git diff --check` | PASS | 최종 변경 후 재검사 |

Vulkan 캡처는 프로덕션 `CommandoFirearmSelectorRenderer.draw`를 통해 각 무기 대기 화면, 16프레임, 종료 후 복귀 화면을 저장했다. 보드의 인접 상태는 모두 픽셀 변화가 있고, 종료 뒤 원래 아이콘으로 복귀한다. 원본 54개는 작업트리의 무시된 `.tmp/commando_batch3_hud_*`에 남겨 두었다.

전체 에디터 임포트는 종료 코드 0이지만 변경 범위 밖의 기존 테스트 스크립트 3곳에서 파서 오류를 기록했다: `tower_ascent_resume_entry_fixture.gd`, `smasher_void_phantom_smoke.gd`, `tower_ascent_run_settlement_smoke.gd`. 이 오류는 배치 3 검증 성공으로 해석하지 않는다. 집중 게이트와 headless load는 별도로 통과했다.
