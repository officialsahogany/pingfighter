# 피드백24 배치 C — C1~C2 후보 아트

상태: **승인 대기 / 정본 미승격 / 런타임 미배선**. 2026-09-11.

기준선은 작업 시작 시 최신 HEAD인 `ed6d56923ef14b10ce2b26196c000889fa803a12`입니다.
격리 브랜치: `codex/fb24-c-sanjeok-art-20260911`.
워크트리: `E:/codex_tmp/bosspong_fb24_c_sanjeok_art_20260911`.
본 트리 파일 편집·통합·푸시는 수행하지 않았습니다. 후보는 이 디렉터리 안에만 보존합니다.

## 검토할 그림

- [전체 후보 시트](previews/candidate_overview.png)
- [C1 3포즈: 어두운/밝은 바탕, 220×354 실제 픽셀 크기](previews/c1_portraits_dark_light.png)
- [C2: 어두운/밝은 바탕, 24/36/42/64/96px 비교](previews/c2_icon_dark_light_sizes.png)

| 용도 | 후보 PNG | 크기 |
|---|---|---|
| C1 밤 숲길 | [sanjeok_forest_v1.png](candidates/sanjeok_forest_v1.png) | 1254×1254 RGB, 1,572,516px |
| C1 기본 | [sanjeok_closed_sleeve_v1.png](candidates/sanjeok_closed_sleeve_v1.png) | 880×1416 RGBA, 220:354 |
| C1 그림자 | [sanjeok_shadow_v1.png](candidates/sanjeok_shadow_v1.png) | 880×1416 RGBA, 기본과 동일 알파 |
| C1 한 팔 든 자세 | [sanjeok_sleeve_raised_v1.png](candidates/sanjeok_sleeve_raised_v1.png) | 880×1416 RGBA |
| C2 강자의 여유 | [ember_capacity_v1.png](candidates/ember_capacity_v1.png) | 1254×1254 RGBA, 기존 common_refresh와 동일 규격 |

## 생성과 편집 이력

내장 `image_gen`만 사용했습니다. [프롬프트 원문](prompts.json), [재현 가능한 오프라인 준비 코드](build_candidates.py),
원본 `sources/`, 정리본 `candidates/`, 검토 시트 `previews/`를 함께 보존합니다.
생성 호출 6회: 인물 기본 1회, 한 팔 든 변형 1회, 배경 초안 및 수정 각 1회, 아이콘 초안 및 수정 각 1회.
그림자는 재생성하지 않았습니다. RGB 20/255(약 0.08), 기본 포즈 알파를 그대로 사용했습니다.

| 프롬프트 키 | 도구 원본 파일 식별자 | 보존 소스 |
|---|---|---|
| closed | exec-7bad0bf8-4e38-4ab1-9d13-fce5ef88afa5.png | closed_sleeve_native_alpha.png |
| raised | exec-8c85fa7b-d341-43a6-9dec-6dc758baee6d.png | sleeve_raised_source_magenta.png |
| background | exec-27ac0751-7f71-4a56-a31f-af9d5cffdc98.png | forest_v1_rejected_building.png |
| background_fix | exec-b4341ab3-1d7a-4c4a-8da1-2c633ddb3204.png | forest_v2.png |
| icon | exec-d5e20020-d99c-4346-894c-4e2bac4cff47.png | ember_v1_rejected_checkerboard.png |
| icon_fix | exec-0e4068fe-6cb9-42e5-b030-ea215b36b231.png | ember_medallion_source_magenta.png |

원본 도구 출력 폴더: `C:/Users/woduq/.codex/generated_images/01a08f54-a2bc-7e33-89f4-a6b965ecea33`.
기본 인물은 마젠타 배경 요청에도 도구가 네이티브 RGBA를 반환했습니다. 이 원본 알파를 보존했습니다.
`closed_sleeve_derived_magenta.png`는 투명 원본을 #ff00ff에 합성한 **파생본**이며 생성 원본으로 주장하지 않습니다.
한 팔 변형·아이콘은 실제 생성된 마젠타 원본을 저장소 `chroma_key.py`로 정리했습니다.
한 팔 변형의 머리카락/가죽 안쪽에 남은 작은 마젠타 섬과 축소 경계 잔여 색도 제거했습니다.
그림을 새로 그리는 로컬 대체 생성은 하지 않았습니다.

배경 초안의 요청하지 않은 원경 건물과 울타리는 imagegen 수정으로 제거했습니다.
아이콘 초안의 구워진 체크무늬는 부적합으로 분리하고, 단색 배경 수정본에서 투명 PNG를 준비했습니다.
새 서사·이름·대사는 추가하지 않았습니다. 시트의 제목은 검토용 표기입니다.

## 아트 QA

`py -3 docs/art_candidates/feedback24_c_sanjeok_ember/build_candidates.py`

실제 종료 코드 **0**. 터미널: `FB24_C_ASSET_QA: PASS files=6 fringe=0 shadow_alpha_equal=true`.
6개는 최종 후보 5개와 한 팔 자세 정리 중간본 1개입니다.
[asset_qa.json](asset_qa.json)에 해시·크기·투명 픽셀·모서리 알파·마젠타 픽셀 수를 기록했습니다.
첫 검사는 한 팔 변형의 잔여 마젠타를 검출해 종료 코드 1이었고, 정리 후 재실행이 통과했습니다.
이는 실제 아트 결함 검출 기록이며 요청된 런타임 경로 오타 RED의 대체 증거가 아닙니다.

육안 확인: 기본/변형의 얼굴·머리·수염·호랑이 가죽 정체성이 이어집니다. 팔 든 변형은 1회 생성으로 채택한 후보입니다.
220×354에서 자세와 가죽 줄무늬가 읽히며, 양 바탕에서 눈에 띄는 분홍 테두리는 보이지 않습니다.
그림자는 어두운 바탕에서 매우 어둡고 밝은 바탕에서 형상이 명확합니다. 지정된 밝기 0.08을 유지했습니다.
인물 원본은 무릎 아래 정강이 일부까지 들어옵니다. 현재 후보는 해당 크롭을 보존했으며 원본 대비 억지 변형은 없습니다.
아이콘은 42px 이상에서 불꽃·화로·더하기 구분이 가능하고, 24px에서는 더하기와 세부 질감이 약해집니다.
이는 검토용 이미지 확인이며 실제 게임 렌더 수락 증거가 아닙니다.

## 격리와 캐시

신규 워크트리 저장 공간 사전검사: `Allowed=true`, 예상 18,064,814,900바이트(캐시 1GiB 계획 포함),
80GiB 예약 후 계산상 남는 공간 120,837,688,524바이트. 생성 래퍼 종료 코드 0.
추적 파일 19,483개 모두 존재, 누락 0개, skip-worktree 0개입니다([체크아웃 증거](checkout_receipt.json)).
상속된 sparse 설정도 이 격리 트리의 `config.worktree`에서만 false로 바꿨습니다.
`git lfs ls-files`의 미실물화 표시(` - `)는 0개였습니다. `git diff --check` 종료 코드 0.
형제 트리 `E:/codex_tmp/bosspong_autosave_s7_5c1a2dc19/godot`를 읽기 전용 donor로 사용했습니다.
현 단계에 필요한 기존 아이콘/상점 배경 **참조 2개만** source/.import 해시 일치를 검사하여 씨딩했습니다.
`seed_reference_cache.py` 실제 종료 코드 **0**, `FB24_C_REFERENCE_CACHE: PASS files=4 bytes=3383380`.
[캐시 증거](cache_seed_receipt.json). 캐시 파일 자체는 커밋하지 않습니다. 전체 런타임 캐시가 준비됐다는 의미가 아닙니다.
헤드리스 import는 실행하지 않았습니다.

## 승인 후 배선 범위 — 이번 diff에는 없음

핸드오프의 **“후보 시트를 먼저 보고 → 관제탑/사용자 승인 → 런타임 배선”** 순서를 따랐습니다.
런타임 배선 diff **0개**, 정본 자산 변경 **0개**, CI/pre-push 변경 **0개**입니다.
아래는 HEAD에서 확인한 후속 소유 경로입니다.

- `tower_noncombat_node_background_catalog.gd:23-26`: 산적은 현재 `SOURCE_PROCEDURAL`.
  승인 후 비트맵 등록·기존 절차 폴백·노드 진입 전 프리웜을 연결합니다.
- `tower_ascent_flow_renderer.gd:5642`: 현재 절차 초상화. 승인 후 산적 전용 포즈 텍스처 분기와
  `tower_scripted_event_presentation_state.gd:255`의 `portrait_kind` 전달/스키마를 연결합니다.
  명판과 액자, 다른 이벤트용 `generic_npc`, 기존 대사 크롬을 유지합니다.
- `runtime_perk_icon_renderer.gd:77,187`: common_refresh 경로와 프리웜 표를 기준으로
  `tower_ember_capacity`를 추가하고 심볼 폴백은 유지합니다. 이름 변경은 배치 A 소유입니다.

런타임 등록 정/역 씰, `.gd` 경고, headless load, 실제 Vulkan 캡처는 **미실행 — 승인 후 배선 단계**입니다.
이번 후보는 `godot/` 밖에만 있고 런타임 리소스/임포트/렌더 동작을 변경하지 않습니다.
아트 검사 통과를 런타임 게이트 통과로 보고하지 않습니다.

현재 캡처 목록은 위 검토 시트 3장입니다. 승인 후 요청된 760×750 노드 화면 3장
(첫 대사/협박/결제 후), 2020×1246 보상 카드 화면 1장을 별도로 수집해야 합니다.
경로 오타 사본 RED와 정상 등록 GREEN 역시 그 단계에서 실행해야 합니다.
