# 호란 화기 배치 1 후보 — 2026-09-22

상태: **review_pending, 공식 검증 계약 갱신 대기**. 조준 오버레이 5종과 무공 구슬 4종을 만들고 지정한 런타임 3파일에 연결했다. 원본 테스트 2파일이 옛 아트 계약에 고정되어 있으므로 이 커밋을 전체 게이트 GREEN 또는 착지 완료로 취급하면 안 된다.

- 기준선: `7282704e345bcf44b42f6fb415fa27c1aa3c9916` — 작업 시작 시 본 트리 최신 HEAD이며 `90dfd8eab`의 후손이다.
- 브랜치: `codex/commando-hwangyeok-firearms-20260922`
- 격리 트리: `E:/codex_tmp/bosspong_commando_hwangyeok_firearms_20260922`
- 본 트리 편집·통합·푸시 없음. 작업 중 다른 세션이 본 트리 HEAD를 `6c878a6a922836a1e9e554ffe3fce8633e60ec36`으로 전진시킨 것을 읽기 전용으로 확인했다. 이 후보의 기준선을 임의로 바꾸지 않았다. 착지는 관제탑 소관이다.

## 구현과 생산 경로

`battle_commando_sprite_paths.gd`의 기존 오버레이 등록부에 새 키 5개를 추가했다. `battle_resources.gd`의 기존 등록부 순회(`_texture_spec`, 1107행)가 부트 로드와 프리웜을 맡는다. `commando_aim_anchor_table.gd`는 지시문의 5개 고정 draw_size/pivot/muzzle을 그대로 사용한다. `battle_skill_icon_paths.gd`의 화기 4개 경로는 기존 무공 아이콘 로더·프리웜에서 소비된다. `battle_resources.gd`와 선택기/HUD/반동 시트는 수정하지 않았다.

단총통은 짧은 막대와 죽절 3줄, 삼안속총은 세 구멍, 연주총통은 긴 포신과 회전 드럼, 투망총통은 넓은 나팔과 납추 4개, 신기화전은 화살 7발의 부채꼴로 구분한다. [20px 실물 스트립](overlay_20px_strip.png), [3배 보기](overlay_20px_strip_3x.png), [고정 앵커 보드](overlay_anchor_board.png), [구슬 보드](skill_orb_board.png)를 함께 확인한다. 삼안·연주·투망·신기 4종의 실창 무기 전환 캡처는 지시서의 대체 허용에 따라 이 스트립으로 검증했다.

원화는 built-in image_gen으로 제작했다. 후처리는 오프라인 알파 잡점 제거·고정 캔버스 배치·리샘플링이다. 프롬프트는 [generation_prompts.json](generation_prompts.json), 파일별 SHA256·치수·그립/총구·원본 해시는 [자산 manifest](../../../godot/assets/sprites/characters/commando/weapons_hwangyeok/commando_hwangyeok_firearms_v1_manifest.json)에 있다. 기존 아트는 삭제하지 않았다.

9장 모두 RGBA이며 오버레이의 최소 투명 여백 16px와 중심축/고정 앵커를 검사했다. 4개 구슬은 1254×1254다. PNG 합계 8,854,391바이트, RGBA 디코드 상한 합계 약 28.34MiB이다. 이 크기를 배치 1의 비압축 텍스처 예산으로 기록한다. 기존 부트 프리웜 경로를 재사용하며 프레임 중 이미지 가공·로드 코드를 추가하지 않았다. 다른 플레이와 병행했으므로 무경합 콜드 엔트리 성능 판정은 하지 않았다.

`.import`는 독립 스크래치 프로젝트의 비헤드리스 에디터가 생성했다. 본 트리 에디터/게임을 닫거나 본 트리에서 import를 실행하지 않았다. 격리 캐시는 원본 PNG와 `.import` 해시가 일치하는 기존 캐시만 복사했다. [asset_validation.json](asset_validation.json)은 9개 UID 전역 중복 없음, BOM 없음, source/dest 파일과 경로 해시 일치, 실물 import 산출물 해시를 기록한다.

## 검증 결과

모든 게임 검증은 저장소 래퍼 또는 그 래퍼를 호출하는 격리 임시 드라이버에서 실행했다. `-AllowDuringPlay`, 고유 로그 경로, 호출자 우선순위 복구를 적용했다. Godot console shim의 자식 프로세스가 AboveNormal로 바뀌는 동작을 발견해 최종 Vulkan 실행에서는 자식 감시·BelowNormal 재설정과 확인 기록도 보존했다. 첨부 로그는 UTF-8/LF로 변환하고 행 끝 공백·빈 EOF만 제거했다. 원본 로그는 격리 트리 `.tmp`에 보존했다.

| 검사 | 결과 / 실제 종료 코드 | 증거 |
| --- | --- | --- |
| PNG·앵커·import | GREEN / 0, `HORAN_BATCH1_ASSET_QA_OK assets=9 unique_uid=9 bom=0 fixed_anchors=5` | `asset_validation.json` |
| 지정 `.gd` 3파일 warning scan | GREEN / 0, `checked3/3 done`, wrapper passed | `validation/warning_scan.log` |
| headless load | GREEN / 0, `Godot headless load check passed.` | `validation/headless_load.log` |
| 원본 지정 smoke 4개, 기준선 | 3 PASS / 1 FAIL, wrapper 1 | `validation/baseline_smoke.log` |
| 원본 지정 smoke 4개, 후보 | 2 PASS / 2 FAIL, wrapper 1 | `validation/candidate_exact_smoke.log` |
| 새 계약 임시 twin-stick + 생산 리소스 fixture, 후보 | GREEN / 0, 2 PASS, `All Godot smoke tests passed.` | `validation/fixture_restored_green.log` |
| 같은 임시 fixture, 런타임 3파일만 기준선으로 되돌린 반증 | RED / 1, 0 PASS / 2 FAIL | `validation/fixture_reverse_red.log` |
| 원본 Vulkan QA, 기준선 | GREEN / 0, `ok captures=21 root=760x750` | `validation/baseline_vulkan.log` |
| 원본 Vulkan QA, 후보 | RED / 1, 옛 키 제거 후 총기 픽셀 차이 0 | `validation/candidate_exact_vulkan_wrapper.log` |
| 새 키 임시 Vulkan QA, 후보 | GREEN / 0, `ok captures=21 root=760x750` | `validation/candidate_fixture_vulkan_wrapper.log` |
| `git diff --check` | GREEN / 0 | 커밋 직전 재확인 |

기준선 대조는 `apply_patch`로 소유한 런타임 3파일의 변경만 역적용하고, 파일 diff가 비었음을 확인한 뒤 실행했다. 이후 후보 변경을 복원하고 임시 fixture GREEN을 다시 확인했다. tracked 테스트 파일은 변경하지 않았다.

선택기 실패는 기준선·후보에서 정확히 아래 두 건으로 동일하다. 지시문이 허용한 기존 RED이다.

1. `Commando pistol selector should use the Beretta display name`
2. `base selector should show the Korean pistol name`

후보의 원본 twin-stick smoke는 옛 muzzle offset(-30), 단총통 치수/키, AK-47 b2v2 키를 기대하는 6건이 추가 실패한다. 새 계약 fixture는 이를 -28, 새 단총통 14×34/pivot(7,30)/muzzle(7,2), 새 연주총통 키로 갱신하며 기존 검사와 부정 검사는 유지한다. 별도 생산 리소스 fixture는 실제 `Resources.load_all`에서 9개 텍스처의 경로·크기와 범위 밖 3무기의 기존 키 유지를 검사한다. fixture 소스는 [production_resource_fixture.gd.txt](validation/production_resource_fixture.gd.txt)에 기록했다.

원본 `horan_twin_stick_windowed_qa.gd`의 `OVERLAY_TEXTURE_KEY`는 옛 `commando_weapon_aim_hand_cannon`이다. 새 단총통이 렌더되는 동안 옛 키를 삭제하므로 차이가 0인 것이 실패 원인이다. 임시 사본에서는 이 상수 하나만 새 단총통 키로 바꿨다. [구체적인 두 테스트 수정안](validation/proposed_test_contract_update.diff)은 검토용이며 tracked 테스트에 적용하지 않았다. 지시문의 **“배선 (이것만 고친다 — `.gd` 3파일)”** 제한 때문에 이 두 파일의 범위 확장을 질의했으며, 응답 전에는 원본 게이트 GREEN으로 간주하지 않는다.

## 실제 Vulkan 픽셀 증거

최종 후보 실행: `godot/.tmp/horan_twin_stick_candidate_38668_20260922143830840`. Godot 4.6.2, Vulkan Forward+, RTX 5070, 760×750이다. 터미널은 `captures=21`을 보고하며 추가 비교 캡처를 포함한 실제 PNG 파일은 24개다. 모든 파일 해시는 [capture_inventory.json](validation/capture_inventory.json), 생산 상태 기록은 [runtime_frames.json](validation/runtime_frames.json)에 있다. 대표 원본 캡처 8장과 [손 주변 3배 비교](validation/grip_pixel_comparison_3x.png)를 커밋에 포함했다.

중앙/왼쪽/오른쪽 조준의 총기 제거 전후 픽셀 차이는 각각 **54 / 70 / 69**, 그립 검사 상자 밖 변화는 **모두 0**이다. 발사 구간은 총구 상자 안 334, 밖 0이며 애니메이션 변화 754는 별도 분류된다. 총기·손 접점, 회전 방향, 총구와 불꽃 접점을 확인했다.

실창 경고 7개는 기준선과 최종 후보에서 동일하다: floor1 map_seed 누락, 기존 Writhe preset 누락, 정산 보스 아이콘 4개 누락, 종료 ObjectDB leak. [대조 기록](validation/baseline_warning_comparison.json) 참조. 이 기존 경고를 해결 완료로 보고하지 않는다. 원본 게이트의 테스트 계약 갱신과 관제탑 착지가 남아 있다.
