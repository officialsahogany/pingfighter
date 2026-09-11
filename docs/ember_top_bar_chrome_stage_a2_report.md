# Ember top bar chrome A-2 후보 보고

| 판정값 / 목표 | c04 | c05 |
|---|---|---|
| 판 몸체 w/h: 3.5~3.7 | 2.885 FAIL | 3.352 FAIL |
| 띠 레일 몸체 h / 판 h: 1.00~1.10 | 0.902 FAIL | 1.000 PASS |
| 위 돌출 / 판 h: ≤0.15 | 0.224 FAIL | 0.106 PASS |
| 명판 w / 판 w: 1.0~1.2 | L 0.819 / R 0.821 FAIL | L/R 1.082 PASS |
| 홈 h / 띠 레일 몸체 h: ≥0.50 | L/R 0.497 FAIL, 경계값 | L/R 0.711 PASS |
| 1080p 환산 전체 높이: ≤64px | 63.655px PASS, 경계 근접 | 57.493px PASS |
| 1080p 환산 판 폭: 기준 약186px | 150.023px | 174.310px |

2026-09-11. **c04/c05 모두 종합 기하 FAIL, 관제탑 미수락. B 미시작.**
c05는 위 돌출과 일정한 몸체 높이, 넓고 빈 홈, 명판 폭을 개선했으나 중앙 판 w/h가 3.5에 못 미쳐 수락본이 아닙니다. c04는 기하 항목 다수 미달로 비교용 보존입니다.

## 파일

같은 워크트리 `D:/codex_tmp/bosspong_ember_top_bar_chrome_20260911`, 같은 브랜치 `codex/ember-top-bar-chrome-20260911`에서 `01c066670990f94b811e490d11e1db3b5acabd12`에 이어 작업했습니다.

| 후보 | source | alpha | anchors | 64px 실루엣 |
|---|---|---|---|---|
| c04 | [source](../images/ui/hud/top_bar_chrome_imagegen_c04_source.png) | [alpha](../images/ui/hud/top_bar_chrome_imagegen_c04_alpha.png) | [anchors](../images/ui/hud/top_bar_chrome_imagegen_c04_anchors.png) | [64px](../images/ui/hud/top_bar_chrome_imagegen_c04_silhouette64.png) |
| c05 | [source](../images/ui/hud/top_bar_chrome_imagegen_c05_source.png) | [alpha](../images/ui/hud/top_bar_chrome_imagegen_c05_alpha.png) | [anchors](../images/ui/hud/top_bar_chrome_imagegen_c05_anchors.png) | [64px](../images/ui/hud/top_bar_chrome_imagegen_c05_silhouette64.png) |

[전체 측정표](ember_top_bar_chrome_stage_a2_measurements.md) · [JSON 좌표/해시](ember_top_bar_chrome_stage_a2_measurements.json) · [프롬프트 전체 이력](ember_top_bar_chrome_stage_a2_prompts.md).
[검정 배경 비교판](../images/ui/hud/top_bar_chrome_imagegen_a2_preview_black.png) · [밝은 배경 비교판](../images/ui/hud/top_bar_chrome_imagegen_a2_preview_light.png).

## 측정 정의와 한계

- 실제 alpha support와 source/crop offset은 픽셀로 계산했습니다. 의미 rect는 확대 이미지에서 수동 지정했으며 약 ±3px 오차입니다. 앵커 표시 PNG로 범위를 검토할 수 있습니다.
- 판 몸체는 외곽 칠기 직사각형(빨간 측면 캡 포함), 사슬 고리와 위 장식은 제외합니다. 홈 rect는 장식 없는 보수적 내부 구간입니다. 숫자창은 안전 배치 rect이며 전체 창 테두리까지 포함한 폭이 아닙니다.
- c04 판=(819,248,502,174), 레일 몸체 높이157. c05 판=(847,267,476,142), 레일 몸체 높이142. c05는 여러 x열의 알파 지지 범위가 y267..408로 동일함을 직접 확인했습니다.
- c04 홈 78/157=0.497은 측정 오차에 민감합니다. 띠 전체 몸체 외곽 높이174를 분모로 쓰면 0.448입니다. 어느 해석도 확정 PASS로 보고하지 않습니다. c04 전체 1080p 높이63.655 역시 경계에 가까운 명목값입니다.
- 1080p 환산은 `52 / 판 몸체 h` 배율로 alpha bbox 높이와 판 폭을 곱했습니다. Godot 렌더 결과가 아닙니다. c05 판을 폭186에 맞추더라도 약61.35px 전체 높이로 계산되지만, 지정된 판 높이52px 조건의 통과를 대신하지 않습니다.
- c04 반복 모티프 폭은 약89px. c05에는 반복 모티프가 없으므로 1px 스트레치 seed만 제안합니다. 매끈한 홈도 미세한 명암 차이가 있어 exact seamless tile은 미검증입니다.
- c05의 빈 홈은 중앙 부분에 명확히 확보됐지만 고리·매듭이 양 끝을 점유합니다. 이 장식을 가로로 늘릴 수 있다는 의미가 아닙니다. B 슬라이스/소켓 정합은 수행하지 않았습니다.

## 생성과 후처리

imagegen 신규 생성 2회와 편집 5회, 총7회. c04는 초기 투명 배경 출력 이후 기하/녹색 배경 편집1회. c05는 초기 갈색 배경 이후 기하/녹색 편집1회, 일정한 높이/넓은 명판 보정1회를 거친 결과를 제출 source로 선택했습니다.
c05 중앙 폭을 추가 수정한 두 결과는 요청한 변화량을 과대/과소 적용하여 비채택했습니다. 다음 파일에 원본 이력을 남깁니다.

- `top_bar_chrome_imagegen_c04_initial.png`
- `top_bar_chrome_imagegen_c05_initial.png`
- `top_bar_chrome_imagegen_c05_revision1.png`
- `top_bar_chrome_imagegen_c05_width_overshoot.png`
- `top_bar_chrome_imagegen_c05_width_undershoot.png`

소스 크기는 c04=2135×737, c05=2172×724입니다. 정확한 #00ff00은 아니며 좌상단 RGB 실측 c04=(19,241,20), c05=(16,240,38)을 유지했습니다. 별도 강제 리사이즈나 기하 조작은 하지 않았습니다.
누끼는 저장소 `chroma_key.py --key green --pad 10`, 각 exit0. c04 상단 고리 내부의 닫힌 크로마만 source ROI=(1055,214,30,24)로 제한하여 같은 dominance/halo/despill 방식으로 추가 제거했습니다.
c04 source 여백 L/T/R/B=42/209/37/315px로 60px 조건 FAIL. c05는103/252/104/315px로 PASS. alpha 출력에는 둘 다10px 패딩이 있습니다. source 여백 요구와 alpha crop 패딩을 혼동하지 않았습니다.
검정/밝은 비교판과 확대 앵커를 확인했습니다. c05 위의 작은 옥색 점은 키 처리로 일부 약해질 수 있어 최종 수락에서 확인할 사항입니다. 용/짐승 얼굴, 아래로 늘어진 술, 글자/숫자/불꽃은 보이지 않습니다. 명판에는 미세 칠기 질감이 남습니다.

## 검증과 정지

재현 명령: `py docs/ember_top_bar_chrome_stage_a2_measure.py`.
터미널: `A2_PIXEL_QA PASS candidates=2 corners=8/8 crop_mapping=2/2; ART_GEOMETRY c04=FAIL c05=FAIL`, wrapper exit0. 픽셀 처리 검사와 아트 판정은 별도입니다.
`git diff --check`와 정확한 staged allowlist 검사를 수행하고 이 A-2 결과만 이어 커밋합니다. 기존 c01~c03와 A 보고서를 수정하지 않았습니다. runtime/import/배선 파일 변경0개이며 Godot smoke/load/warning/Vulkan은 B 범위로 미실행입니다.

작업 트리는 lock을 유지하고 `review_pending`으로 보존합니다. 본 트리 편집·통합·푸시는 수행하지 않았습니다. **여기서 멈추며 B는 관제탑 수락 뒤 별도 지시가 필요합니다.**
