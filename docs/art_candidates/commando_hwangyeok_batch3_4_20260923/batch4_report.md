# 호란 화기 배치 4 후보

- 기준선: 본 트리 `39bfb46254be518191784035d1c8db3e6e94a379` (격리 트리 생성 시 최신 HEAD)
- 격리 브랜치: `codex/commando-hwangyeok-batch4-20260923`
- 상태: `review_pending`. 착지는 관제탑 소관.

## 구현 범위

질려포통 현장 설치물·포획·발사 3종과 신기화전 편대·발화통 2종을 만들었다. `Stage1CommandoFirearmAssets`의 5개 경로와 HUD 선택기 포획 시트 1개 경로만 바꿨다. 포획·발사 시트는 기존 16프레임 사건 순서를 따르고, HUD와 현장이 포획 시트 하나를 함께 쓴다. 렌더러 소스 사각·그리기 배율·프레임 수와 절차 폭발 FX는 수정하지 않았다.

## 자산 증거

- [자산 SHA·캔버스·임포트 매니페스트](batch4_asset_manifest.json)
- [그리드·알파·소스 사각·UID 검사](batch4_asset_validation.json)
- [5종 주요 원화 보드](batch4_asset_board.png)
- [기존/신규 포획·발사 사건 타이밍 비교](batch4_timing_comparison.png)
- [기본 image_gen 프롬프트](batch4_generation_prompts.md)
- [실제 760×750 Vulkan 현장 확대 보드](batch4_field_vulkan_board.png) 및 [30개 프레임 전환 픽셀 기록](batch4_field_vulkan_pixels.json)

## 검증

| 게이트 | 결과 | 근거 |
| --- | --- | --- |
| 자산·임포트 | PASS | `BATCH4_ASSET_QA_OK assets=5 unique_uid=5 capture_frames=16 launch_frames=16`; 소스 5개와 `.import` 5개; 별도 에디터 임포트 `BATCH3_EDITOR_IMPORT_PASS assets=5` (공용 임포트 도우미의 출력명) |
| 수정 `.gd` 경고 | PASS | [로그](validation/batch4_warning_scan.log): `Godot warning scan passed with no GDScript warnings.` (3/3) |
| headless load | PASS | [로그](validation/batch4_headless_load.log): `Godot headless load check passed.` |
| 지정 smoke 6종 + 현장 VFX 1종 | PASS | [로그](validation/batch4_focused_smokes.log): `Smoke summary: PASS=7 FAIL=0 TOTAL=7`; `All Godot smoke tests passed.` |
| 760×750 Vulkan 현장 | PASS | [로그](validation/batch4_field_vulkan.log): `BATCH4_FIELD_VULKAN_OK installed=1 capture=16 launch=16 volley=1 canister=1 captures=35 root=760x750` |
| `git diff --check` | PASS | 최종 변경 후 재검사 |

현장 캡처는 프로덕션 `Stage1CommandoFirearmRenderer.draw`를 통해 설치물, 포획 16프레임, 발사 16프레임, 편대, 발화통 낙하를 그렸다. 30개 연속 프레임 전환은 모두 픽셀 변화가 있다. 원본 35장은 작업트리의 무시된 `.tmp/commando_batch4_field_*`에 보관하고 요약 보드만 커밋한다.

전체 프로젝트 에디터 임포트는 별도 추가 점검으로 실행했지만 전수 스캔이 10분 넘게 끝나지 않아 작업용 임포트 프로세스를 종료했다. 새 자산 5개는 독립 스크래치 에디터 임포트로 BPTC·ASTC 결과 파일과 sidecar를 검증했고, 이후 프로덕션 스모크·헤드리스 로드·Vulkan 캡처가 통과했다. 전수 임포트 완료는 증거로 주장하지 않는다.
