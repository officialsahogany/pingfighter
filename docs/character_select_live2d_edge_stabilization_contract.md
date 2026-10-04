# 캐릭터 선택 라투디 외곽 안정화 계약

이 문서는 AutoSprite 기반 캐릭터 선택 라투디에서 보이는 누끼 자글거림,
색 테두리, 갈변, 검은 점과 부식처럼 보이는 외곽 얼룩을 진단하고 복원할
때의 정본 계약이다. 제작·교체 상태 계약은
`docs/character_select_live2d_interaction_contract.md`가 소유하며, 이 문서는
그중 시간축 외곽 품질과 Godot import/sampling 판정을 소유한다.

## 1. 적용 원칙

- 자글거림은 하나의 원인이 아니다. `source/matte`, `alpha contour`,
  `edge RGB`, `texture compression`, `runtime sampling`, `transform`을 서로
  다른 계층으로 분리해서 진단한다.
- 한미량에서 확립된 것은 **진단 순서와 증거 기준**이다. 한미량의 보정
  수치나 Lossless 설정을 다른 캐릭터에 자동 복사하지 않는다.
- 이미 연기·정체성·소품이 승인된 AutoSprite 모션은 외곽 결함만으로 바로
  재생성하지 않는다. 먼저 동일 프레임으로 원인을 분리하고, 결함 계층만
  국소 복원한다.
- 알파를 깎거나 흐리게 만드는 처리는 기본값이 아니다. 알파가 정상이고
  RGB만 오염된 프레임에 알파 보정을 적용하면 실루엣과 머리카락 끝을
  손상시키면서도 원인을 고치지 못한다.
- 모든 실험은 한 번에 한 변수만 바꾼다. 원본 PNG, 프레임 순서, crop,
  transform, filter, scale, material과 카메라 중 비교 대상이 아닌 값은
  동일하게 잠근다.

## 2. 증상별 원인 분류

| 관찰 증상 | 먼저 검사할 계층 | 대표 판정 |
|---|---|---|
| 실루엣이 프레임마다 1px 안팎으로 출렁임 | alpha contour / frame transform | motion compensation 뒤 alpha flip, signed-distance contour, area/perimeter drift |
| 노랑·자주·갈색 블록이 외곽에서 반짝임 | BPTC/VRAM compression | 바이트 동일 PNG의 BPTC ↔ Lossless A/B |
| 검은 점, 부식 같은 얼룩이 같은 물체 외곽에 반복 | edge RGB | alpha 동일 여부를 확인한 뒤 RGB/chroma temporal variance와 국소 ROI 비교 |
| 흰색·녹색·마젠타 띠가 정지 프레임에도 남음 | source matte / RGB unmatte | semi-alpha band의 key/near-white RGB, dark/light composite |
| 정수 위치나 필터 변경 때만 크게 달라짐 | runtime sampling / transform | Lossless 고정 후 position, filter, scale을 각각 단독 A/B |
| 전체 캐릭터가 떨리거나 크기가 변함 | crop / per-frame recenter / frame order | fixed transform과 monotonic source order 확인 |

정지 프레임에서 안 보이고 실제 재생에서만 보이는 결함도 원본 시트에
없다고 단정하지 않는다. 외곽의 작은 프레임별 오차는 재생 중 temporal
shimmer로 확대된다.

## 3. 고정 진단 순서

### 3.1. 기준본과 ROI 잠금

1. 현재 production consumer, asset path, grid, frame count, cell size,
   trim, transform, filter, mipmap과 import mode를 기록한다.
2. 원본 PNG와 현재 runtime 파일의 SHA-256을 기록하고 수정 전 기준본을
   보존한다.
3. 머리카락 끝, 어두운 옷, 금속 소품, 얇은 장식처럼 문제가 보이는 ROI와
   절대 변경하면 안 되는 protected ROI를 따로 선언한다.
4. 같은 프레임 번호와 같은 실제 화면 배율을 비교한다. 전체 화면 평균만
   사용하지 않고 외곽 2~4px band와 지목된 ROI를 별도로 측정한다.

### 3.2. alpha와 RGB 분리

- alpha-only 보기, RGB-only 보기, premultiplied composite와 실제 합성
  결과를 각각 만든다.
- alpha가 같은데 색만 변하면 RGB 결함이다. 검은 점이나 갈변을 지운다는
  이유로 alpha를 줄이지 않는다.
- alpha가 변하면 실제 모션을 먼저 정합한 뒤 남는 flip과 contour 이동만
  측정한다. 원래 포즈 변화량을 자글거림으로 세지 않는다.
- straight/premultiplied alpha 처리 불일치와 투명 픽셀의 오염 RGB도
  별도로 검사한다.

### 3.3. compression A/B

다른 변수를 바꾸지 않고 바이트 동일 PNG 두 개로 비교한다.

```text
A: current VRAM-compressed/BPTC import
B: Lossless, compress/mode=0, vram_texture=false
```

- 별도 파일명과 별도 `.import`를 사용해 재임포트 캐시가 실험을 섞지
  않게 한다.
- 실제 `.import`와 생성된 `.ctex`가 의도한 mode인지 확인한다.
- Lossless에서 색 블록만 사라지면 BPTC는 증폭기이고 다른 원인이 남아
  있다. 자글거림 전체가 크게 줄면 압축이 주원인이다.
- 진단 전에는 해상도를 낮추지 않는다. 다운스케일 계단을 압축 결과와
  섞지 않도록 승인 원본 해상도를 유지한다.

### 3.4. sampling/transform A/B

Lossless 기준에서만 다음을 한 변수씩 검사한다.

1. 현재 position ↔ integer-snapped position
2. 현재 filter ↔ 반대 filter
3. 현재 scale ↔ 표시 bounds만 정수에 가까워지는 미세 scale

프로젝트 전체 pixel-snap 설정부터 바꾸지 않는다. 캐릭터 최종 Canvas
transform의 국소 A/B로 먼저 판정한다. Nearest가 색 반짝임은 줄여도
계단을 크게 만들면 필터 자체의 정답이라기보다 지속적인 재샘플링 증거다.

### 3.5. source/matte와 temporal 판정

- source frame의 alpha/RGB 결함이 확인된 뒤에만 offline repair로 간다.
- 연속 프레임은 실제 움직임을 현재 프레임 좌표계로 맞춘 뒤 비교한다.
- 루프는 선형 배열이 아니라 원형 버퍼로 취급한다. 공통 97프레임 표본은
  일반 인접 구간뿐 아니라 `95 -> 96 -> 0 -> 1`을 반드시 검사한다.
- 프레임 순서는 monotonic AutoSprite-derived order를 유지하고 프레임별
  재중앙 정렬이나 크기 정규화를 하지 않는다.

## 4. 조건별 복원 규칙

### 4.1. source matte가 잘못된 경우

`.claude/skills/sprite-generation/checklists.md` §0.4b~0.4c를 따른다.

1. 물리 기반 chroma unmix와 프레임별 key strength를 사용한다.
2. 검토된 SDF alpha ramp를 만든다.
3. thin hair/ornament 손실, opaque erosion과 interior hole을 검사한다.
4. RGB alpha-bleed 뒤 Real-ESRGAN을 적용하고 검토된 source alpha를 다시
   결합한다.
5. 최종 alpha 기준으로 rim RGB pull-in과 weak-edge nearest-color bleed를
   수행한다.

새 정지 원화 자체의 matte가 구조적으로 망가졌을 때만 clean still master
재제작이나 AutoSprite 재생성을 고려한다.

### 4.2. alpha contour가 실제로 불안정한 경우

- 단순한 이전/현재/다음 alpha 평균은 금지한다. 실제 모션이 뭉개지고
  외곽 지연과 잔상이 생길 수 있다.
- motion compensation 뒤 외곽 2~4px band만 후보로 삼는다.
- SDF/contour 안정화는 alpha flip과 motion-normalized edge variance가
  실질적으로 줄고, 동시에 실루엣 area/perimeter, 얇은 머리카락, 내부
  구멍과 loop seam이 승인 범위를 지킬 때만 채택한다.
- 개선이 작거나 부작용이 있으면 원본 alpha를 보존한다. 한미량 E2
  temporal-alpha 실험은 variance 3.30%, flip 4.86% 감소에 그쳐 반려됐고,
  승인 파이프라인은 alpha를 변경하지 않았다.

### 4.3. alpha는 정상이고 RGB가 불안정한 경우

- alpha, silhouette, opaque interior RGB는 그대로 둔다.
- motion-compensated temporal consensus를 **외부 RGB contour band에만**
  적용한다.
- 흰색·녹색·마젠타 fringe는 low-alpha unmatte 또는 local interior color
  pull-in으로 복원한다.
- 검은 점, 갈변, 부식처럼 보이는 국소 오염은 지목된 ROI에서 가장 가까운
  시간축·공간축 정상 RGB를 근거로 복원한다. 전역 blur, 전역 hue shift,
  전역 threshold kill은 금지한다.
- 정상 종, 장식, 피부, 눈, 금속 하이라이트 등 protected ROI의 변경 픽셀은
  0이어야 한다. 대상이 아닌 opaque interior RGB도 변경 픽셀 0을 유지한다.

## 5. 한미량 승인 프로파일

한미량 상반신 라투디에는 다음 측정 결과가 확립돼 있다.

- 기본 원인은 AutoSprite/H.264 외곽 색 불안정이며, BPTC/VRAM compression이
  긴 남색 외곽에 색 블록 shimmer를 추가한다.
- integer snap과 Nearest filtering은 악화됐고 scale 미세 보정의 효과는
  미미했다. 따라서 현재 transform과 Linear filtering을 유지한다.
- 승인 해상도는 1024px runtime cell이다. 진단 중 768/576으로 먼저
  낮추지 않는다.
- import는 `compress/mode=0`, `vram_texture=false`, mipmap 비활성화다.
- 큰 Lossless 시트는 production renderer가 지원하는 페이지로 분할하고
  모든 페이지를 prewarm한다.
- 시간축 보정은 alpha를 보존하고 외부 RGB contour band에만 적용한다.
- 2026-09-02 이후 새 제작/재제작은 세린 Max 클릭 표본인 `97`프레임,
  `0.021`초 간격(약 `47.6 fps`), `2.037`초 타임라인을 사용한다. `5x5`
  네 페이지에 `25 + 25 + 25 + 22`로 패킹하고 전 페이지를 prewarm한다.
  이전 `49/64 x 0.042` 프로파일은 기존 자산의 역사적 기록이며 새 제작
  표본으로 사용하지 않는다.
- 2026-09-03 사용자 판정에 따라 한미량 v45 무광(`no-outer-haze`) 실화면은
  앞으로의 캐릭터 선택 라투디 누끼 안정성에 대한 **최소 합격선**이다.
  일반 메뉴 재생에서 보기 거슬리는 누끼 자글거림은 거의 없어야 한다.
  다만 이 결과는 완벽본이 아니며 양쪽 어깨 외곽, 화면 기준 왼쪽의 소품을
  잡은 손과 팔에는 약한 번들거림이 남아 있는 알려진 잔존 결함이다.
- 새 라투디는 선택적 aura/glow를 끈 기본 누끼 상태로 1920x1080 Vulkan
  전체 idle과 click/return을 재생해 한미량 v45보다 전체적으로 나쁘지 않아야
  하며, 위 잔존 ROI는 그대로 답습하지 말고 개선하거나 제거하는 것을 최종
  목표로 한다. 양쪽 어깨, 양손/전완, 머리카락 끝, 피부-의상 경계, 소품 접점은
  확대 검사한다. 전체 평균 수치가 통과해도 정상 속도에서 국소 외곽이 눈에
  띄게 기어 다니면 불합격이다.
- 2026-10-04 새 원화 B 세트: 대기는 원화 픽셀을 그대로 옮기는 still-motion이라
  외곽 색이 원화에서 온다. 녹색 크로마 영상으로 만든 클릭·가슴은 물리
  언믹스 뒤 외곽 띠의 색상만 Lab a/b로 몸 안쪽 기준색에 맞추고 밝기 L은
  유지한다. 벼리 레시피의 `decontaminate_rim` 전체 색 당기기는 녹색 배경에서
  어두운 외곽선을 지워 A/B에서 기각했다. import는 위 Lossless 프로파일을
  그대로 쓴다(새 compression A/B 없음).

실제 적용 증거는
`godot/assets/ui/character_live2d/han_miryang_ornate_exact5head_v5_upperbody_chest_guard_propheld_autosprite_v14_production_record.json`,
새 원화 B 세트의 `godot/assets/ui/character_live2d/han_miryang_b_upperbody_production_record.json`
등 캐릭터별 production record에 둔다. 이 프로파일은 새 controlled A/B가
명확히 대체하기 전까지 유지한다.

## 6. 다른 캐릭터에 적용하는 법

- 진단 순서는 그대로 사용한다.
- import mode, SDF band, rim width, temporal strength와 대상 ROI는 그대로
  복사하지 않는다.
- BPTC에서 문제가 재현되지 않는 캐릭터는 일반 VRAM-compressed 정책을
  유지할 수 있다.
- Lossless에서만 개선되는 캐릭터는 메모리/페이지/prewarm 비용과 함께
  캐릭터별 예외를 기록한다.
- 원본 alpha가 안정적이면 alpha 안정화 단계를 생략한다.
- RGB 결함이 특정 소품에만 있으면 그 소품 ROI만 복원하고 나머지 캐릭터는
  바이트 수준으로 보존한다.

## 7. 승격 게이트

다음을 모두 통과하기 전에는 최종 승격하지 않는다.

- 동일 프레임·동일 transform의 원본/후보 A/B가 존재한다.
- alpha, RGB, compression, sampling 판정이 서로 분리돼 기록돼 있다.
- cell edge alpha 최대값 0, transparent corner, interior-hole 검사가
  통과한다.
- motion-compensated alpha flip/edge variance, RGB/chroma variance,
  silhouette area/perimeter drift와 loop seam을 기록한다.
- 변경 허용 band/ROI 밖 alpha와 RGB 변경 픽셀이 0이다.
- 머리카락, 어두운 옷, 금속 소품과 지목된 결함 ROI를 dark/light composite
  및 실제 재생에서 확인한다.
- 정지 비교뿐 아니라 실제 1920x1080 character-select Vulkan renderer에서
  전체 루프와 상태 전환을 확인한다.
- `.import`와 materialized `.ctex`가 기록한 import mode와 일치한다.
- 게임이나 에디터가 열려 있어도 안전한 versioned source 교체는 계속한다.
  에디터가 열려 있으면 owner-driven reimport를 기다리고 경쟁 headless
  `--import`는 실행하지 않는다.

## 8. production record 필수 항목

- source/runtime path와 SHA-256, AutoSprite workflow/spritesheet ID
- grid, frame count, cell size, frame interval, loop/one-shot 분류
- fixed crop/scale/placement/trim과 per-frame recenter 금지 확인
- 문제 ROI, protected ROI와 비교 프레임 번호
- alpha/RGB/compression/sampling 각각의 진단 결과와 반례
- SDF/unmatte/bleed/rim/temporal 처리의 대상 band와 파라미터
- alpha, opaque interior RGB, protected ROI와 area/perimeter 무변경 수치
- BPTC/Lossless, filter, mipmap, paging와 prewarm 설정
- `last -> first`를 포함한 loop seam과 상태 전환 seam 결과
- dark/light preview 및 실제 1920x1080 Vulkan 캡처
- 거절 실험, 거절 사유와 남은 blocked/unverified 항목
