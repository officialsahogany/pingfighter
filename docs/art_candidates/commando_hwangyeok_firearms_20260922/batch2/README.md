# 호란 화기 HUD 배치 2 — 검수 후보

- 기준선: `f378047a036bdf16d9b872984ae6f5d6539af068` (작업 시작 시 본 트리 최신 HEAD).
- 브랜치: `codex/commando-hwangyeok-firearms-hud-20260922`.
- 격리 트리: `E:/codex_tmp/bosspong_commando_hwangyeok_firearms_hud_20260922`.
- 상태: `review_pending`. 본 트리 편집·통합·푸시 없음. 착지는 관제탑 소관.

## 결과

`godot/assets/sprites/hud/`에 선택기 아이콘 5장, 호출권 아이콘 1장(각 512×512), 반동 시트 4장(각 2048×2048, 4×4, 셀 512, 16프레임)을 추가했다. `commando_firearm_selector_assets.gd` 경로 10줄을 교체했다. 사용자 추가 승인에 따라 `commando_firearm_selector_renderer_smoke.gd`의 해당 경로·크기 기대값만 갱신했다. 표시명 검사는 원본을 유지했다.

조준 오버레이·구슬·몸체·렌더러 보정값·호출권 소스 사각·기존 자산은 변경하지 않았다. `beretta`와 `ak47` 호환 식별자를 유지했다. 기존 매니페스트의 배치 1 기록을 보존하고 `batch2` 항목을 추가했다.

- [실제 HUD 전환 스트립](hud_transition_strip.png): 아이콘 → f0 → f3 → f4 섬광 → f8 → f15.
- [5종 HUD, 1.0/1.8 배율](validation/hud/five_weapons_idle.png).
- [50px](icons_native_50px.png) / [80px](icons_native_80px.png) / [110px](icons_native_110px.png) 원배율 스트립.
- [파일별 해시·캔버스·피벗·총구·프롬프트 요지](batch2_manifest.json).
- [호란 실전 QA 캡처 모음](horan_capture_review.png): 공식 종료 문구는 21개 기록이며, 오버레이 반증 사진을 포함한 실제 PNG는 24장이다.

## 제작 및 축 계약

모든 원화는 built-in `image_gen`으로 생성했다. 배치 1 원화를 정체성 참조로 사용했다. 생성 도구는 요청한 크기 대신 1254×1254 원본을 반환했다. 이를 확대하지 않고 알파 정리·축소·고정 위치 배치로 최종 규격을 맞췄다. Real-ESRGAN 및 절차적 그림 생성은 사용하지 않았다.

시트는 고정된 총 본체와 imagegen으로 그린 프레임별 섬광·연기·불티를 오프라인에서 합성했다. 총의 회전을 시트에 굽지 않았다. f0~3 조준, f4 격발, f5~14 연기 소멸, f15=f0이다. 연주총통 피벗은 `(122.88, 358.4)`이며 기존 1.24 확대를, 투망총통은 기존 1.22 확대를 역산해 본체 크기를 맞췄다. 실제 반동 회전·상하 이동은 기존 렌더러가 담당한다.

호출권의 모든 알파는 고정 소스 사각 `(140,53,232,406)` 안에 있으며, 실제 내용물은 `(146,59)..(366,453)`에 배치했다. 10장 합계 RGBA8는 정확히 **70 MiB**다(지시문의 약 69 MiB보다 정확한 산술값). VRAM BPTC 압축 임포트 실물은 약 **17.50 MiB**다.

## 검증

| 검사 | 결과 | 근거 |
|---|---|---|
| PNG·그리드·알파·임포트 | GREEN | [asset_validation.json](asset_validation.json): 10종, UID 중복/BOM/크롭 밖 알파 0, 고정 본체·이음새 4종, 부정 검사 2종 |
| 수정 `.gd` 2파일 경고 | GREEN / wrapper 0 | [final_warning.txt](validation/final_warning.txt) |
| 필수 smoke 5개 | 4 GREEN, selector 기준선 RED 2건 유지 / wrapper 1 | [final_smoke.txt](validation/final_smoke.txt), [기준선 실패 비교](validation/baseline_failure_comparison.json) |
| HUD 실제 Vulkan 렌더 | GREEN / wrapper 0 | [hud_vulkan.txt](validation/hud_vulkan.txt): 760×750, 5종, 64프레임, 상태 종료 4종, 29캡처 |
| HUD 픽셀 | GREEN | [hud_pixel_validation.json](hud_pixel_validation.json): 네 시트 f0/f15 차이 최대 RGB 1/255, 섬광 가시성 확인 |
| Headless load | GREEN / wrapper 0 | [final_headless_load.txt](validation/final_headless_load.txt): 오류·누수 없이 정상 종료 |
| 기존 호란 QA | 캡처·오버레이 검사 성공, 기준선 runtime RED / wrapper 1 | [최종 결과](validation/final_gate_results.json), [로그 요약](validation/final_horan_vulkan_summary.txt): `item_slot_rects` 오류만 3회, 자원 로드 오류 0 |
| 공백·편집 범위 검사 | GREEN | `git diff --check`, 경로 10줄·승인된 테스트 기대값만 변경·배치 1 매니페스트 보존 확인 |

원본 PNG의 f0/f15는 바이트 수준으로 동일하다. Vulkan 캡처에는 텍스처 좌표 샘플링의 작은 수치 차이가 있으며 최대 채널 차이는 1/255다. 단총통·삼안속총의 아이콘→f0 전환은 RGB 차이 10 초과 픽셀 0이다. 연주총통·투망총통에는 기존 확대 보정을 역산한 재샘플링 차이가 있어 동일 픽셀이라고 주장하지 않는다.

## 기준선 결함과 범위

선택기 테스트의 기존 표시명 실패 2건은 각각 베레타/권총 기대값이다. 기준선 실행과 후보 실행의 실패 문구·개수가 정확히 같다. 이번 승인 범위는 경로·크기 기대값이므로 표시명 검사를 변경하지 않았다.

전체 전투 QA는 `battle_hud_obstacle_layout.gd:34`가 요구하는 `item_slot_rects`를 `stage1_pillar_ui_layout.gd`가 반환하지 않아 오류를 낸다. 화기 선택기 모듈을 로드하지 않는 [독립 반증 검사](validation/baseline_layout_counterproof.txt)에서도 재현된다. [소유 모듈 3개가 기준선과 동일함](validation/unchanged_runtime_owners.json)을 확인했다. 이 기준선 런타임 결함은 배치 2의 허용 편집 범위 밖이라 보존했다.

최종 실전 QA의 오버레이 차이 픽셀은 중앙/좌/우/격발 각각 57/70/69/351, 허용 영역 밖은 모두 0이다. 종료 시 ObjectDB 누수 경고, 기존 map_seed·효과 프리셋 경고, 기준선에 없는 정착지 아이콘 4종 경고도 남아 있다. 전체 실전 게이트 GREEN이나 누수 해결을 주장하지 않는다. 지시문이 예상한 호란 QA GREEN과 달라 **관제탑 검토가 필요한 후보**다.

격리 캐시 부족으로 발생했던 초기 자원 로드 오류는 최종 실행에서 제거했다. 소스 SHA와 임포트 설정이 일치하는 자원만 독립 복사했고, 새 아트는 별도 비헤드리스 에디터가 임포트했다. 본 트리 에디터·게임을 종료하지 않았다. 최종 load/HUD/호란 프로세스와 콘솔 부모는 모두 BelowNormal을 반복 확인했다([load](validation/headless_priority.json), [HUD](validation/hud_priority.json), [호란](validation/horan_priority.json)). 성능 측정 결과는 아니다.

테스트 범위 추가 승인은 사용자 답변 **“테스트 기대값 갱신 허용”**에 따른다. 표시명·동작 검사는 그대로 두었다. 커밋 대상은 새 아트·임포트 20파일, 런타임 경로 파일 1개, 승인된 테스트 1개, 기존 매니페스트의 배치 2 추가분, 이 검수 증거뿐이다. 격리 캐시 준비 과정의 기존 LFS 자원 상태 변화는 스테이징하지 않는다.

아트 판정은 **대체로 부합**이다. 배치 1의 총열·죽절띠·약실·색상 정체성은 유지되고, 50px에서도 다섯 실루엣이 구별된다. 기존 금속 HUD 프레임은 이번 범위 밖이며, HUD 전체의 화풍 통일을 완료했다고 주장하지 않는다.
