# Ember top bar chrome A-3 후보 보고

| 판정값 / 목표 | c06 | c07 |
|---|---|---|
| 기하1: 판 w/h, 3.3~3.7 | 3.352 PASS | 3.352 PASS |
| 기하2: 띠/판 h, 1.00~1.10 | 1.000 PASS | 1.000 PASS |
| 기하3: 위 돌출/판 h, ≤0.15 | 0.106 PASS | 0.113 PASS |
| 기하4: 명판/판 w, 1.0~1.2 | L1.082 / R1.084 PASS | L1.082 / R1.084 PASS |
| 기하5: 홈/띠 h, ≥0.50 | L/R0.711 PASS | L/R0.711 PASS |
| 팔레트1: 중앙32×32 최대 휘도, ≤45/255 | 19.909 PASS | 18.031 PASS |
| 팔레트2: 알파 영역 중 빨강 면적, ≤5% | 4.391% PASS | 1.018% PASS |
| 1080p 전체 높이, ≤64px | 57.493px PASS | 57.859px PASS |
| 1080p 판 폭 | 174.310px | 174.310px |

2026-09-11. **정량 항목은 두 후보 모두 통과. c07 우선 검토 요청, 관제탑 미수락 / B 미시작.**
c06은 옥 장식 테두리에도 빨강이 남아 ‘진사 빨강은 매듭 끈/작은 매듭에만’ 위치 조건을 위반하므로 수락 비권장입니다. 면적5% 이하만으로 이 위반을 덮지 않습니다.
c07은 몸체가 거의 검은 흑갈 칠기이고, 옥 테두리는 황동이며 빨강이 매듭에 집중되어 팔레트 방향에 더 잘 맞습니다. 최종 시각 수락은 관제탑 판정 사항입니다.

## 파일

동일 워크트리 `D:/codex_tmp/bosspong_ember_top_bar_chrome_20260911`, 동일 브랜치 `codex/ember-top-bar-chrome-20260911`, 시작 커밋 `ba9389a8c020811e586854d467b03636d50de3f3`.

| 후보 | source | alpha | anchors/색상 샘플 | 64px 실루엣 | 빨강 마스크 |
|---|---|---|---|---|---|
| c06 | [source](../images/ui/hud/top_bar_chrome_imagegen_c06_source.png) | [alpha](../images/ui/hud/top_bar_chrome_imagegen_c06_alpha.png) | [anchors](../images/ui/hud/top_bar_chrome_imagegen_c06_anchors.png) | [64px](../images/ui/hud/top_bar_chrome_imagegen_c06_silhouette64.png) | [red](../images/ui/hud/top_bar_chrome_imagegen_c06_red_mask.png) |
| c07 | [source](../images/ui/hud/top_bar_chrome_imagegen_c07_source.png) | [alpha](../images/ui/hud/top_bar_chrome_imagegen_c07_alpha.png) | [anchors](../images/ui/hud/top_bar_chrome_imagegen_c07_anchors.png) | [64px](../images/ui/hud/top_bar_chrome_imagegen_c07_silhouette64.png) | [red](../images/ui/hud/top_bar_chrome_imagegen_c07_red_mask.png) |

[검정 배경 비교판](../images/ui/hud/top_bar_chrome_imagegen_a3_preview_black.png) · [밝은 배경 비교판](../images/ui/hud/top_bar_chrome_imagegen_a3_preview_light.png).
[판정값·32×32 평균 RGB·휘도·전체 앵커 측정표](ember_top_bar_chrome_stage_a3_measurements.md) · [JSON/해시](ember_top_bar_chrome_stage_a3_measurements.json) · [프롬프트](ember_top_bar_chrome_stage_a3_prompts.md).

## 측정 정의

source rect는 `(x,y,w,h)`, 우측/하단 미포함입니다. source 및 crop 후 alpha 좌표를 모두 JSON에 기록했습니다. 의미 경계는 약±3px 수동 측정이며 alpha bbox/픽셀 수/색상 평균은 계산값입니다. A-2 c05의 경계를 데이터로 읽고, 생성 이미지에서 위치를 다시 확인했습니다.
c06 몸체 y263..404, c07 몸체 y261..402이며, 명판/레일/중앙 판 여러 x열에서 모두142px 높이를 직접 확인했습니다. 판 몸체는 사슬을 제외한 외곽 칠기 직사각형476×142로 정의했습니다. 오른쪽 외곽은1px 늘어났습니다.

32×32 샘플은 양쪽 레일 홈, 좌측 명판의 구분선 양옆 두 홈, 숫자창 두 곳의 중앙입니다. 모두 alpha255인1024픽셀입니다. 금 구분선·기둥·오른쪽 부적 중앙은 몸체 색이 아니므로 대표색 샘플에서 제외했습니다. 표에는12개 샘플의 좌표/평균 RGB/휘도를 개별로 제시합니다. 샘플 외 영역까지 균일색이라는 보장은 아닙니다.
휘도는8bit sRGB 값에 `Y′=0.2126R+0.7152G+0.0722B`를 적용한0~255 가중값이며 선형광 변환한 상대휘도가 아닙니다. 빨강은 요청 그대로 `r>140 and r>g*1.8 and r>b*1.8`, 분모는 `alpha>0`인 모든 픽셀 수, 가중치 없이 계산했습니다. 빨강 마스크로 검출 위치를 검토할 수 있습니다.
1080p 환산은 판 높이52px에 맞춘 배율52/142로 전체 alpha bbox 높이와 판 폭을 곱한 값입니다. 실제 Godot 렌더나 배선 검증이 아닙니다. A-3가 허용한3.3~3.7 기준을 사용했으며 A-2의3.5 하한으로 판정하지 않았습니다.

## 자산 QA와 제한

imagegen2회: c05 source를 기하 참조로, c04 source를 재질 참조로 지정한 재생성입니다. 별도 기하 수작업/리사이즈/재색칠은 하지 않았습니다. 프롬프트 원문 및 보충문을 보존했습니다.
두 source는2172×724, c06 keyed bbox=(103,248,1966,157), c07=(103,245,1966,158). 양쪽 여백은103px씩이며60px 조건을 만족합니다. 위/아래 여백도60px 이상입니다. alpha는 각1986×177,1986×178이며10px 패딩입니다.
배경은 도구가 반환한 녹색 값을 유지했고 좌상단 실측 RGB는 전체 측정표에 기록했습니다. `chroma_key.py --key green --pad 10`으로 처리했으며 별도 전역 팔레트 수정은 없습니다. 기능성 창/홈에 녹색 구멍은 보이지 않습니다.
누끼 후 주요 옥 점은7개입니다. source에서 작은 상단 매듭 양옆에 있던 아주 작은 옥색 점2개는 녹색 키와 가까워 누끼에서 대부분 사라졌습니다. 주요7개와 매듭은 유지됐지만 이 미세 손실은 수락 리뷰에 명시합니다.
검정/밝은 비교판 및 앵커를 확인했습니다. 글자/숫자/불꽃/용/짐승 얼굴, 아래로 늘어진 술은 보이지 않습니다. 빈 홈에는 미세 명암이 남아 완전 단색 픽셀면은 아닙니다. 반복1px는 평탄한 레일의 스트레치 seed 제안이며 exact seamless tile 보장이 아닙니다. 사슬/매듭 구간을 늘리지 않는 후속 슬라이스 검증은 B 소관입니다.

## 검증과 정지

실행: `py docs/ember_top_bar_chrome_stage_a3_measure.py`.
최종 터미널: `A3_PIXEL_QA PASS candidates=2 corners=8/8 crop_mapping=2/2 palette_samples=12/12`, exit0.
측정 스크립트 최초 실행에서 이전 Python dict 구문을 literal_eval로 읽지 못해 exit1이었고, 실행 없는 JSON 데이터 읽기로 고친 후 위 최종 결과를 확보했습니다. 아트 오류와 측정 도구 오류를 구분합니다.
수치 게이트 통과는 관제탑 시각 수락과 다릅니다. 특히 c06 빨강 위치 조건은 여전히 미달입니다.
`git diff --check`와 산출물 링크/정확한 staged allowlist를 확인하고 이번 A-3 파일만 이어 커밋합니다. c01~c05, A/A-2 보고서 및 본 트리는 편집하지 않았습니다. runtime/import/배선 변경0개. B smoke/load/warning/Vulkan은 미실행입니다.
워크트리 lock과 `review_pending`을 유지합니다. **본 트리 편집·통합·푸시 없이 여기서 멈추며 B는 시작하지 않습니다.**
