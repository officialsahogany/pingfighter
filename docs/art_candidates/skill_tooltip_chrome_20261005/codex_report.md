# 초식 툴팁 크롬 — imagegen 납품 보고

상태: **오프라인 에셋·목업 제작 완료 / 런타임 검토 대기**. A는 절제형, B는 구름문·비취 장식형이다.

## 도구와 작업 경계

- 그림 생성·그림 수정: **Codex 내장 `image_gen.imagegen`**, 총 18회. API CLI·FLUX·Gemini·절차식 대체 그림은 사용하지 않았다.
- 재질 참조: 제공된 `tower_reward_upgrade_chrome_imagegen_v1.png`; 명판과 먹 산수 보조 참조도 사용했다. 현재 `art_direction.md`를 직접 읽어 적용했다.
- 누끼: 지정한 `py -3 D:/main/bosspong/.claude/skills/sprite-generation/chroma_key.py` 실행. `--pad`를 원본 최대 변 길이로 지정해 자동 크롭을 막았다. 최종 PNG는 생성된 원본 캔버스 크기를 그대로 유지한다.
- 일부 호출은 녹색 지시에도 도구가 native alpha PNG를 반환했다. 반환 원본은 변경 없이 `raw/`에 보관하고, 투명 영역을 #00ff00으로 합성한 `*_green.png` 사본을 지정 누끼 도구에 넣었다. 이는 배경 처리이며 그림을 새로 그린 것이 아니다.
- Pillow/NumPy/SciPy는 배경 합성·누끼 후처리·실측·슬라이스 조립·검수판·허용된 회색 글자 막대에만 사용했다. 닫힌 녹색 구멍 제거, 가장자리 despill, 필터링용 투명 픽셀 RGB 확장을 수행했다. native alpha의 유지된 본체 RGB는 원본에서 복원하고 거의 불투명한 본체를 alpha 255로 정리했다.
- 직접 만든 파일은 모두 이 `out/` 아래에 있다. imagegen 도구 자체가 별도로 생성한 관리 캐시는 `C:/Users/woduq/.codex/generated_images/`에 남는다(도구의 고정 저장 동작). 납품 파일은 그 캐시에 의존하지 않는다.
- `D:/main/bosspong`은 지정 문서·스크립트 읽기 및 스크립트 실행만 했다. 저장소 쓰기, git 쓰기, 전체 저장소 검색, 런타임 배선은 하지 않았다.

## 생성 시도와 채택

| 조각 | 총 시도 | 채택 | 이유 |
|---|---:|---:|---|
| frame_A | 1 | 1 | 작은 매듭·빈 남색 본체·가는 이중테. 첫 결과 채택. |
| frame_B | 3 | 3 | 구름문 모서리와 윗변 비취. 2회차는 녹색 배경 수정, 3회차는 긴 금테를 얇은 이중테로 줄인 결과. |
| header_plate_A | 3 | 3 | 3회차에서 장식을 네 모서리로 모아 세로 신축 시 끝 장식이 길어지는 문제 해결. |
| header_plate_B | 3 | 3 | 3회차에서 창끝 모양·중앙 높이의 보석을 제거. 구름문과 비취를 고정 캡에 배치. |
| section_plate | 1 | 1 | 작은 매듭, 얇은 금테, 짙고 빈 본체. 양 시안 공용. |
| preview_window | 1 | 1 | 네 모서리 매듭과 비취, 큰 빈 중앙. 폐쇄된 크로마 구멍은 추가 알파 정리. |
| preview_backdrop | 2 | 2 | 2회차에서 산과 안개를 하단 약 30%로 낮추고 대비를 줄임. 완전 불투명. |
| seal_plate | 1 | 1 | 무문자 진사 판, 닳은 가장자리와 넓은 빈 내부. |
| keycap | 1 | 1 | 무문자 옻칠 키, 얕은 볼록면과 금테. |
| icon_qi | 1 | 1 | 원판 없는 비취 불꽃. 16px에서도 불꽃 실루엣 유지. |
| icon_cooldown | 1 | 1 | 브리프에서 허용한 놋 모래시계 선택. 16px 실루엣 확인. |

전체 원본 PNG 18개와 각 프롬프트/도구 반환 경로는 `raw/`, `generation_log.json`에 남겼다. 명판 1·2회차와 B 프레임 1·2회차는 최종 채택하지 않았다.

## 납품 파일

- `frame_A_alpha.png`, `frame_B_alpha.png`, `header_plate_A_alpha.png`, `header_plate_B_alpha.png`
- `section_plate_alpha.png`, `preview_window_alpha.png`, `preview_backdrop.png`
- `seal_plate_alpha.png`, `keycap_alpha.png`, `icon_qi_alpha.png`, `icon_cooldown_alpha.png`
- `manifest.json`, `board_dark.png`, `board_light.png`
- `mock_tooltip_A.png`, `mock_tooltip_B.png` — 각각 정확히 600×840
- `qa/scale_review.png`, `qa/slice_stress.png`, `qa/slice_overlay.png`, `qa/mock_tooltip_A_432.png`, `qa/mock_tooltip_B_432.png`
- `qa/processing.json`, `qa/validation.json`, `file_inventory.json`, `tools/*.py`

## 실측 좌표 사용법

`size`는 전체 원본 해상도다. 먼저 `source_rect=[x,y,width,height]`를 잘라낸 뒤 슬라이스한다. 모든 cap/margin 값은 **이 source_rect 가장자리 기준의 원본 픽셀 수**다. `inner_hole_rect`와 `text_safe_rect`만 전체 PNG의 절대 좌표다. 오른쪽·아래 경계는 exclusive다. 원본 캔버스의 큰 투명 패딩을 런타임 폭에 포함하면 안 된다.

알파 16 이상으로 실루엣 bounds, 알파 128 이상으로 구조를 측정했다. 창 구멍은 중앙 alpha=0 연결 성분에서 최대 면적의 완전 투명 직사각형을 계산했다. 불투명 본체의 금테와 옻칠은 동일한 알파이므로 **알파만으로 금테 두께·내부 장식 끝을 구분할 수 없다**. 이 값은 알파 마스크 안에서 금색 RGB 조건과 행/열 분포를 보조 측정했다. 눈대중 수치는 쓰지 않았다. 판별식과 보수 여백은 `tools/measure_and_review.py`에 공개되어 있다.

| 조각 | 원본 크기 | source_rect | 캡/마진 |
|---|---|---|---|
| frame_A | 1024×1536 | [50, 29, 924, 1455] | top 103, bottom 83 |
| frame_B | 1024×1536 | [94, 21, 836, 1429] | top 166, bottom 143 |
| header_plate_A | 2172×724 | [59, 221, 2054, 281] | top 69, bottom 70 |
| header_plate_B | 1981×793 | [59, 199, 1863, 349] | top 126, bottom 89 |
| section_plate | 2017×780 | [89, 155, 1839, 456] | {'left': 72, 'top': 72, 'right': 72, 'bottom': 71} |
| preview_window | 2079×756 | [77, 115, 1925, 519] | {'left': 112, 'top': 93, 'right': 111, 'bottom': 93} |
| seal_plate | 1536×1024 | [55, 320, 1427, 382] | {'left': 48, 'right': 48} |
| keycap | 1254×1254 | [196, 212, 861, 830] | {'left': 106, 'top': 105, 'right': 105, 'bottom': 132} |
| icon_qi | 1254×1254 | [331, 113, 594, 1010] | 전체 이미지 |
| icon_cooldown | 1254×1254 | [393, 236, 465, 777] | 전체 이미지 |
| preview_backdrop | 2079×756 | [0, 0, 2079, 756] | 전체 이미지 |

미리보기 완전 투명 안전 구멍: **[167, 167, 1745, 415]**, alpha 최댓값 **0**. 모서리 침범까지 포함한 전체 구멍 외접 사각형은 `inner_hole_bbox`에 별도 기록했다.

## 검수 결과

- 알파 파일 10개 모두 네 모서리 alpha `[0,0,0,0]`. 강한 녹색 잔여 픽셀 0, 3px 가장자리의 green excess>10 픽셀 0. 배경은 전 픽셀 alpha 255.
- 밝은 #e9e2d0와 어두운 #141a24 검수판에서 녹색 테나 눈에 띄는 검은 번짐을 찾지 못했다. 수치 검사는 정의한 임계값 범위이며 모든 색상 왜곡의 부재를 증명하는 것은 아니다.
- 최소/최대 슬라이스 15개 조립 검사 완료: frame 300×300/420/480, header 276×36/56, section 276×38/110 및 공용 부품. 실제 PNG 보드는 `qa/slice_stress.png`.
- 최종 목업에서 장식 반복이나 명판 끝 장식의 세로 찌그러짐을 찾지 못했다. B는 큰 모서리 장식을 보존해 위·아래 여백이 더 크다.
- 432px 축소본에서 이중 금테와 금속 명암이 남는다. 16px 기력/모래시계도 실루엣은 읽히지만 내부 붓결은 대부분 사라진다.

- frame_A: 중앙 선형 휘도 평균 0.00838, 표준편차 0.00093, 95백분위 배경 대비 흰색 대비율 17.51:1. 432px에서 실측 테 폭 환산 {'left': 7.95, 'right': 7.48} px.
- frame_B: 중앙 선형 휘도 평균 0.00550, 표준편차 0.00054, 95백분위 배경 대비 흰색 대비율 18.63:1. 432px에서 실측 테 폭 환산 {'left': 11.89, 'right': 11.89} px.

## 남은 제한·연결 시 주의

- 생성 그림의 금테에는 미세한 붓결과 명암 변화가 남는다. 폭 측정은 `rail_width_range_px`에 기록했다. 목업에서는 큰 이음매가 보이지 않았지만 수학적으로 완전 동일한 rail 텍스처라고 보증하지 않는다.
- 원본 크기는 imagegen이 반환한 해상도로 보존했으므로 브리프의 권장 해상도와 일부 다르다. 런타임은 파일 전체 크기 대신 source_rect와 실제 cap/margin을 사용해야 한다.
- 원본 그림 생성 도구의 native alpha 반환 때문에 모든 생성 반환 원본이 녹색인 것은 아니다. 해당 경우 정확한 #00ff00 배경 합성 사본을 추가 보관했다.
- 금테 내부 경계는 알파만으로 측정할 수 없어 RGB 보조 측정을 사용했다. strict alpha-only 해석과의 차이를 숨기지 않는다.
- 현재 보드는 오프라인 조립이다. Godot 임포트, 실제 한글 텍스트, 키 입력 표시, 애니메이션 미리보기, 4K 실창 검증은 이번 읽기 전용 제작 범위에서 하지 않았다.

## 재현

```powershell
py -3 D:/tmp/skill_tooltip_chrome_20261005/out/tools/process_assets.py
py -3 D:/tmp/skill_tooltip_chrome_20261005/out/tools/measure_and_review.py
py -3 D:/tmp/skill_tooltip_chrome_20261005/out/tools/validate_and_report.py
```

세 명령은 `out/` 결과만 재생성한다. imagegen 호출을 다시 하지는 않는다. 실행 순서대로 완료를 기다린다.
