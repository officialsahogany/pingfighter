# MI-A / MI-B 아트 후보 인계

작업일: 2026-09-10. 요청한 순서대로 MI-A 추출 후 MI-B를 생성·출력했다.
기준 HEAD: `d3ee4ad694abe490654ba900330a6a9c1f633bd1`.
상태: **아트 candidate 제작 및 파일·픽셀 QA 완료. 런타임 승격 전.**

## 산출물

| 파일 | 규격 | 내용 |
| --- | --- | --- |
| [ink_cloud_motif_alpha_2048.png](../candidate/ink_cloud_motif_alpha_2048.png) | 2048×2048 RGBA | 사용자 정본에서 추출한 상운 |
| [plate_paper_1920x1080.png](../candidate/plate_paper_1920x1080.png) | 1920×1080 RGB | 한지 바탕 |
| [plate_distant_ink_1920x1080.png](../candidate/plate_distant_ink_1920x1080.png) | 1920×1080 RGBA | 하단 원경 먹산·안개 |
| [plate_composite_preview_1920x1080.png](../candidate/plate_composite_preview_1920x1080.png) | 1920×1080 RGB | 한지 + 원경 확인용 합본 |

합본에는 MI-C에서 배치할 상운·타이틀을 아직 얹지 않았다. 런타임 정본,
매니페스트, 마스크, 비네트, Godot 코드와 import 설정은 이번 작업으로 변경하지 않았다.

## MI-A: 원본 추출과 검수

사용자 JPEG의 SHA256은 핸드오프의
`F336DD800C3AE007BD731BE3E7A41FC8DCC2E228B44E6BCBD52045F59D87B603`과 일치한다.
imagegen으로 상운을 재생성하지 않았다. 원본 좌표와 크기를 그대로 유지했다.

종이의 밝기와 크림색 섬유를 억제하고 먹 농도를 연속 알파로 변환했다.
진한 먹을 공간 가이드로 사용해 멀리 떨어진 캔버스 잡티를 제거했으며, 출력 알파를
이진화하지 않았다. 연결 성분 크기 필터, 먹 도형 자르기, 침식, 리샘플링은 사용하지 않았다.
투명 픽셀까지 RGB를 중성 먹 `#1A1A1A`로 유지해 흰색 매트가 섞이지 않도록 했다.
이 공간 가이드와 아주 밝은 잡티 억제는 보수적인 추출 판단이며, 희미한 모든 흔적이
의미 있는 먹방울인지까지 수치 검사만으로 확정하지 않는다.

- 알파 246단계, 반투명 픽셀 187,157개.
- 알파 bbox: `(343,777)-(1686,1398)`; 오른쪽·아래쪽은 exclusive.
- 원본의 진한 먹 8방향 연결 성분 42개, 해당 픽셀 159,248개 중 소실 0.
- 캔버스 바깥 경계에 닿는 알파 픽셀 0.
- 밝은 바탕·어두운 바탕 및 비백/분리 먹방울 2배 확대를 직접 확인했다.
  확인한 경계에서 흰 후광과 잘린 먹방울을 발견하지 않았다.
- 재현: `py -3.12 docs/art_candidates/main_menu_ink_plate/source/prepare_mi_a.py`
- 실제 실행 terminal: `MI-A extraction: PASS` (exit 0).
- [수치 기록](mi_a_metrics.json), [처리 코드](../source/prepare_mi_a.py).

[밝은 바탕 전체 2048](mi_a_on_light_2048.png) · [어두운 바탕 전체 2048](mi_a_on_dark_2048.png)

![원본·밝은 바탕·어두운 바탕의 비백과 먹방울 확대](mi_a_edge_and_droplet_detail_2x.png)

## MI-B: 생성과 출력 보정

**내장 `image_gen`을 사용했다.** 한지와 원경을 독립 생성하고 각각 한 번 수정 생성했다.
프롬프트 전문과 각 생성본의 채택/제외 사유는
[imagegen_prompts.json](../source/imagegen_prompts.json)에 저장했다.
원본 상운은 직접 관찰해 화풍과 충돌 금지 조건을 프롬프트에 반영했다.
신규 생성 호출에는 상운 JPEG를 이미지 입력으로 첨부하지 않았으며, 수정 호출에는
각 imagegen 생성본을 입력했다.

한지 v2를 채택했다. 원경 수정 v2는 체크무늬를 RGB 픽셀로 그렸으므로 **반려**했다.
실제 RGBA인 원경 v1을 채택했으며, 생성본의 밝은 RGB를 그대로 납품하지 않고
원래 알파 × 먹의 광학 농도를 연속 알파로 정규화했다. 한지의 생성 섬유 구조는
밝기 순서를 유지하는 색상 변환으로 지정 크림 범위에 맞췄다. 따라서 최종 파일은
imagegen 원시 출력 자체가 아니라 **생성 원본 + 명시적인 수치 규격 보정본**이다.

생성 크기는 1672×941이다. 한지는 1920×1080으로 리샘플링했다. 원경은 생성본의
`(0,680)-(1672,941)` 하단 대역을 1920×255로 맞춰 `(0,825)`에 배치했다.
이는 중앙대 전체를 비우면서 하단 30~35% 범위 안에 원경을 두기 위한 배치다.
실제 0이 아닌 원경 알파는 y=839부터 시작한다. 원경 실루엣의 아주 옅은 경계와
안개는 20% 미만으로 자연스럽게 사라지고 가장 진한 부분은 34.9%다.

| 검사 | 결과 |
| --- | --- |
| 한지 RGB 최솟값/최댓값 | `#F2EDE1` / `#FAF6EC` |
| 먹 RGB | 중성 `#323232` |
| 먹 알파 | 0~89/255, 90단계, 최대 34.902% |
| 타이틀 `(688,58)-(1232,284)` | 원경 알파 픽셀 0 |
| 중앙대 y=480~810 (경계 포함) | 원경 알파 픽셀 0 |
| y=0~810 전체 | 합본과 한지 픽셀 완전 동일 |
| 타이틀/중앙대 한지 채널 표준편차 | 최대 0.613/255 미만 |
| 금색·굵은 중앙 가짜 붓 획 | 없음, 직접 시각 확인 |
| 체크무늬 RGB 반례 | 실제 RGBA 부재로 거부 |
| 중앙대 알파 1픽셀 삽입 메모리 반례 | 여백 침범으로 거부, 후보 파일 변경 없음 |

- 재현: `py -3.12 docs/art_candidates/main_menu_ink_plate/source/prepare_mi_b.py`
- 실제 실행 terminal: `MI-B export / reserved regions / palette / alpha: PASS` (exit 0).
- 반례 terminal: `MI-B baked-checkerboard and central-intrusion counterchecks: EXPECTED RED detected`.
- [수치·출력/소스 SHA256](mi_b_metrics.json), [출력 처리 코드](../source/prepare_mi_b.py).
- 아래 합본과 여백 가이드는 최종 1920×1080 원본 크기로 직접 열어 확인했다.
  3열 축소 시트는 찾아보기용이며 원본 크기 검수를 대체하지 않는다.

![한지·원경·합본 3열 프리뷰](mi_b_three_layer_contact_sheet.png)

![1920×1080 합본](mi_b_plate_composite_1920x1080.png)

![타이틀과 중앙대 여백 검수](mi_b_safe_regions_1920x1080.png)

## 범위와 검증 한계

이번 파일은 `docs/art_candidates/` 아래의 미승격 후보다. MI-C~MI-E와 런타임
소비 경로의 자산 전환은 수행하지 않았다. headless load, `.gd` warning scan,
메뉴 smoke, Vulkan 진입/앰비언트 한 주기 캡처는 **미실행**이며 이 보고서는
Godot 게임 화면이나 리브랜드 전체 완료의 증거가 아니다. 핸드오프 7절의 런타임
게이트는 이후 실제 소비 자산을 전환하는 단계에서 여전히 필요하다.

전체 `git diff --check` 출력에는 기존 무관 변경인
`godot/assets/fonts/NanumBrushScript-OFL.txt:2,24`의 trailing whitespace가 있다.
해당 파일은 수정하지 않았다. 이번 추가 텍스트는 별도의 줄 끝 공백·충돌 표식
검사 대상으로 확인한다. 커밋·스테이징·푸시는 수행하지 않았다.
