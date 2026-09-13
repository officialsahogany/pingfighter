# 피드백25 C1 금기개함 아트 후보

상태: **C1 review_pending — 아트 승인 대기**. 기준선은 작업 착수 시 최신 본 트리
`962f658b7d0b732df5a1c28e884bcec1f499297a`이며 `6da66f10d` 이후임을 확인했다.
브랜치는 `codex/fb25-c-forbidden-casket-20260913`, 재사용 워크트리는
`E:/codex_tmp/bosspong_d2_rev3_1_20260912`이다. 이전 D2 브랜치와 owner 영수증은 보존했다.

이 커밋은 이 폴더 안의 아트 원본·정리본·측정·오프라인 QA만 포함한다.
본 트리 편집, 통합, 푸시, Godot 런타임 배선과 자산 승격은 수행하지 않았다.
착지와 이후 워크트리 처분은 관제탑 소유다.

전체 체크아웃은 `git sparse-checkout disable` exit 0으로 완료했고, 기준선의 추적 파일
21,182개가 모두 존재한다. 체크아웃 시 기존 원본 blob 366개에 대해 LFS의
`should have been pointers, but weren't` 경고가 나왔다. 완료 직후 Git 상태는 이 후보
폴더만 미추적이었으며, 해당 기존 파일을 변환하거나 스테이징하지 않았다.

## 검토 이미지

- [760×750 합성](qa/preview_760x750.png)
- [2020×1246 합성](qa/preview_2020x1246.png)
- [닫힘 정합](qa/closed_assembly_1024x768.png)
- [밝고 어두운 배경의 투명도 검수](qa/alpha_light_dark_contact.png)
- [아이템 함의 실측 창](qa/item_box_measured_windows.png)

합성은 기존 전장 배경과 승인 기준선에 있는 아이콘·폰트를 읽어 만든 **오프라인 아트
미리보기**다. 게임 화면 캡처나 Vulkan 생산 경로 검증이 아니다. 기본 함 폭
`min(view.x*0.46,930)`과 아이템 함 폭 `body_width*0.26`을 적용했다.
가운데 함에 선택 발광을 표시했다. QA 텍스트·아이콘은 후보 PNG에 들어 있지 않다.

## 후보

| 파일 (`candidate/`) | 크기 | 내용 |
| --- | --- | --- |
| `forbidden_casket_body_imagegen_v1.png` | 1024×768 | 뚜껑 없는 몸체, 흑칠·학/구름/매화 자개·금장·붉은 비단 |
| `forbidden_casket_lid_imagegen_v1.png` | 1024×384 | 하단 경첩을 가진 독립 뚜껑 |
| `forbidden_casket_item_box_imagegen_v1.png` | 768×1024 | 상단 아이콘 창과 하단 2줄 이름 창, 짧은 붉은 술 |
| `forbidden_casket_item_box_glow_imagegen_v1.png` | 1024×1024 | 내부 선택용 부드러운 금빛 알파 스프레드 |

모두 단일 셀 `(cols,rows,frames)=(1,1,1)`, RGBA, 투명 바깥 여백, 알파 253·254 잔존 0.
각 PNG의 실제 알파 bbox·SHA-256은 [manifest.json](manifest.json)과
[asset_metrics.json](qa/asset_metrics.json)에 있다. 몸체와 뚜껑의 알파 bbox 폭은
모두 973px이다. 제목 현판은 생략하고 기존 붓글씨 제목 규칙을 사용하도록 넘긴다.

생성은 **내장 `image_gen`**으로 수행했다. [프롬프트](source/prompts.json),
[경첩 수정](source/lid_hinge_adjustment_prompt.json),
[이름 창 수정](source/nameplate_adjustment_prompt.json)에 실제 요청문을 보존했다.
뚜껑의 체크 배경 결과 2개와 아이템 함의 체크 배경 결과 1개는 거부본이다.
최종 뚜껑과 아이템 함은 순수 녹색 배경으로 재생성 후 저장소 `chroma_key.py`로
정리했다. 코드로 아트를 그리거나 대체하지 않았다.

## 정합과 배선 인계

- 몸체 경첩 중심: `(244,144)`, `(782,144)`; 피벗 `(513,144)`.
- 뚜껑 경첩 중심: `(175,320)`, `(847,320)`; 피벗 `(511,320)`.
- 투영 전 피벗 이동: `(2,-176)`. 단순 위치 이동만으로 닫지 말고 매니페스트의
  실측 네 꼭짓점 정합을 소비한다. 닫힘에서는 하단 경첩을 뒤쪽에 두므로 소스 Y가
  반전된다. 뒷면의 작은 돌출은 몸체 림을 덮는 뚜껑 오버행이다.
- 경첩 기준점의 계산상 정합 오차는 0px이며 수동 측정 좌표 자체는 약 ±2px 정밀도다.
  닫힘 합성에서 붉은 내부가 새어 나오지 않고 림에 맞는지 눈으로 확인했다.
- 아이콘 창 `(150,145,620,570)`, 배지 창 `(220,146,550,187)`,
  아이콘 안전 창 `(190,197,578,561)`, 이름 창 `(150,620,620,835)`.
  이 창 좌표들은 `(x0,y0,x1,y1)`이다. 외곽 사각선은 측정 QA에만 표시한다.
- 선택 발광은 아이콘 창 안의 `(137,126,496,451)` **XYWH**에 합성했다.
  미리보기 알파 0.60. 별도 맨 사각 테두리는 없다.
- 760px 미리보기에서 이름은 약 8.99px, 배지는 약 7.81px이다. 글리프는 들어가지만
  작은 글씨이므로 C2 실창에서 읽기 편한지 확인해야 한다. 아트 창을 먼저 확대하고
  과한 하단 장식을 줄여 2줄 표기 공간을 확보했다.

C2는 승인된 PNG를 버전 경로로 승격하고 VRAM 압축 `compress/mode=2` 및
`process/fix_alpha_border=true`를 적용한다. 에디터 소유 임포트로 `.png.import`와
실제 `.ctex`를 확인해야 한다. C1 후보에는 가짜 임포트 sidecar를 만들지 않았다.
새 텍스처의 임포트·VRAM/내보내기 검증은 **미실행**이다. 헤드리스 import는 수행하지 않았다.
기존 참조 리소스 7개의 일치하는 임포트만 2,636,377바이트 씨딩했다. 참조 폰트 2개는
형제 워크트리, 나머지는 본 트리를 읽기 전용 donor로 사용했다. 원본·sidecar·캐시
해시 확인 결과는 [영수증](qa/reference_cache_seed_receipt.json)에 있다. 이는 C1 참조
준비이며 C2 전체 런타임 의존성 캐시 준비를 대신하지 않는다.

## 검증

- `prepare_candidates.py`: exit 0, `C1_PREPARE_OK assets=4`.
- `build_review.py`: exit 0, 4개 PNG 투명 여백/알파/크기 통과,
  실제 체크 배경 거부본 2개 입장 거부, 두 해상도 합성 생성.
- 밝은 배경·어두운 배경, 닫힘 정합, 아이템 2줄 이름, 선택 발광 수동 검수 완료.
- Godot smoke, headless load, `.gd` warning scan, Vulkan 생산 경로 검증은
  **C2 승인 이후 게이트**로 남겼다. C1은 `godot/` 코드·자원·참조를 바꾸지 않는다.
- 실행 기록: [validation.txt](qa/validation.txt).

재생성 순서: `source/lid_hinge_aligned_imagegen_green.png`와
`source/item_box_nameplate_imagegen_green.png`에 저장소 `chroma_key.py --key green --pad 10`을
적용해 `source/lid_alpha_prepared.png`, `source/item_box_alpha_prepared.png`를 만든다.
이어서 `py -3.12 prepare_candidates.py`, `py -3.12 build_review.py`를 실행한다.
Python Pillow·NumPy·OpenCV가 필요하다. 모든 그림의 픽셀 출처는 imagegen 원본이며
로컬 처리는 배경 제거·크기 조정·알파 정리·측정·합성에 한정한다.

## C2 승인 게이트

[핸드오프](../../feedback25_c_forbidden_casket_chest_ui_codex_handoff.md)의 명시 지시:
“후보 PNG 를 먼저 커밋·보고 → 관제탑/사용자 승인 뒤 배선.”
이 후보에 대한 승인 전에는 C2 레이아웃·타임라인·입력·프리웜 코드를 배선하지 않는다.
승인 후에는 핸드오프의 전체 정방향·역방향 씰, 실창 6장 및 프리웜 근거를 별도 보고한다.
