# 현재 HUD 질감·장식 정리 — 2026-09-18

사용자의 현재 2048×1154 UI 스크린샷과 첨부 지시문을 기준으로 한 두 번째 리터치다. 공통 [아트 방향](art_direction.md)을 따른다. 배치·크기·게임 규칙은 유지하며, 부드러운 핸드페인티드 질감은 10–20% 정도로 절제한다. 주 패널은 선명하게, 보조 슬롯은 덜 장식적으로 표현한다.

## 적용

- 상단: 기존 청록 원본을 유지하고 금테 톤을 조금 낮췄다. 구름 중심·배치 개수는 유지하면서 가로·세로를 94%로 줄여 문양 면적을 11.64% 줄였다. 불씨·점수·통화·힌트 영역은 동일하다.
- 기력구슬: 기존 회화 프레임·청옥·꽃·구름과 채움 규칙을 유지했다. 주변 초식 슬롯을 드문 문양의 무광 황동 테두리로 바꿔 주 게이지와 구분했다.
- 활주·보스 구슬: 3×2 아틀라스의 6상태를 그대로 유지하고 밝은 주황 금속 광택을 황동색 붓칠로 바꿨다. 빨강·보라 자원 구분, 회색 잠금 X, 충전·토큰·방울·숫자·액체 셰이더 계약은 유지한다.
- 카드·아이템 트레이: 틀과 상하 장식 구조는 유지하고 밝은 노랑 테두리의 대비를 낮췄다. 내부는 미세한 청록 먹빛 질감이며 카드 그림·아이콘은 교체하지 않았다.

## 원본/런타임

Built-in ImageGen edit 사용. 생성된 알파를 그대로 복사했으며 PNG를 스크립트로 다시 그리거나 보정하지 않았다. 에디터가 .import 및 .ctex를 생성했다. 새 버전 파일을 연결하므로 이미 실행 중인 게임은 다음 실행에서 새 에셋을 표시한다.

| 에셋 | 소스 크기 / 그리드 | 앵커 및 로딩 |
|---|---|---|
| 활주·보스 | 1536×1024 / 3열×2행, 6프레임, 셀512×512 | 준비/소진/차단 열, 빨강/보라 행. 기존186px 캔버스·내부124px 소스 반경 유지. BPTC/ASTC |
| 초식 테두리 | 1254×1254 / 단일 | 소스 bbox(76,63)–(1178,1168), 투명 중심. import size_limit256, 무손실 약256KiB. 동일 슬롯 rect |
| 카드 트레이 | 1254×1254 / 단일 | 9조각 X[80,180,1075,1174], Y[29,275,958,1237]; 대상 rect 유지. BPTC/ASTC |
| 아이템 트레이 | 1024×1536 / 단일 | 기존 aperture(338,222,352,1080), bounds(272,40,480,1450), split240/1275 유지. BPTC/ASTC |

5칸 통합 프레임에는 예전 초식 테두리가 포함되어 있어, 새 초식 텍스처가 준비되면 5칸도 6칸과 같은 개별 테두리를 그린다. 새 텍스처가 없으면 기존 통합/벡터 대체 경로가 남는다. 위치·반경·충돌·툴팁은 바꾸지 않았다. 기존 retained 키에 텍스처가 포함되어 전환도 반영된다.

## 프롬프트와 생성 원본

첫 아틀라스 후보는 광택이 충분히 낮아지지 않아 채택하지 않았다. 두 번째 후보는 기력구슬 원본을 재질 참조로 추가했다.

### atlas

- 런타임: `godot/assets/sprites/orbs/dash_orb_hud_state_atlas_painterly_imagegen_v4.png`
- 편집 대상: `godot/assets/sprites/orbs/dash_orb_hud_state_atlas_painterly_imagegen_v3.png`
- 생성 원본: `C:/Users/woduq/.codex/generated_images/01a0af1b-4b12-7d02-bf61-de5812817a71/exec-72c2d630-4e18-4719-9649-d014d3112e7d.png`

```text
Use case: style-transfer. Production game HUD retouch for Korean Joseon folklore fantasy, keeping the existing structure. Soft hand-painted finish with large clean color masses, very restrained brush texture (only 10-20% strength), readable crisp edges, antique brass rather than shiny yellow gold, dark jade/teal, muted warm vermilion. No glow, no bloom, no thick 3D bevel, no plastic, no noise, no text or new decoration. Preserve original alpha silhouette, exact geometry, holes, alignment and transparent background. Do not crop, scale, move or rearrange any component. Edit this 1536x1024 RGBA atlas, exactly 3 columns x2 rows of 512x512 cells. All six outer frames must remain pixel aligned with the original. Retouch only their overly bright yellow gold into matte antique brass with a single soft highlight; soften the rounded bevel into flatter painted strokes. Keep four red floral knots and teal band. Inside red and purple discs reduce granular texture and make broad gentle painted shading: warm red top row, mystic deep purple bottom row. Columns remain ready (bright), exhausted (dark), blocked (gray with a clear DARK BRUSH X). Both blocked X marks must stay prominently visible. No added bell/string/numbers (runtime adds them). Exact same outer visible bounding boxes and internal rim diameter; genuine alpha outside the six discs, NO brown background.
Input1 is exact atlas EDIT TARGET. Input2 is MATERIAL STYLE only: match its dull antique brass and soft painted jade, flat warm clay-red flowers, gentle broad brush planes. The current atlas brass is far too shiny, tubular and golden-orange. Replace that rounded polished gold everywhere with the pale desaturated ochre/brass PAINT of input2. Make a clear material change, while fixing atlas shape and precise cell placements from input1. Texture is subtle, no speckle. Keep red/purple magical interior with gentle tonal depth. Match input1 transparent outer shape and size exactly; every cell outer alpha bounding box near x29..480 y37..477 in its512 square. Keep bold X in both gray right-column cells.
```

### skill

- 런타임: `godot/assets/sprites/orbs/skill_orb_frame_painterly_imagegen_v3.png`
- 편집 대상: `godot/assets/sprites/orbs/skill_orb_frame_imagegen_v2.png`
- 생성 원본: `C:/Users/woduq/.codex/generated_images/01a0af1b-4b12-7d02-bf61-de5812817a71/exec-f30088f7-7ecf-45a7-b3bf-e743f9426862.png`

```text
Use case: style-transfer. Production game HUD retouch for Korean Joseon folklore fantasy, keeping the existing structure. Soft hand-painted finish with large clean color masses, very restrained brush texture (only 10-20% strength), readable crisp edges, antique brass rather than shiny yellow gold, dark jade/teal, muted warm vermilion. No glow, no bloom, no thick 3D bevel, no plastic, no noise, no text or new decoration. Preserve original alpha silhouette, exact geometry, holes, alignment and transparent background. Do not crop, scale, move or rearrange any component. Edit ONLY this small circular skill-slot frame. Original canvas 256x256, circle centered at (128,128), outer extent about x15..242 y13..242, transparent interior approximately radius87. Preserve proportional placement exactly. Make this secondary rim one level quieter than a main gauge: slimmer-looking dull brass outlines, dark jade band; remove every other tiny red/gold scroll from the band so remaining marks are sparse and understated, retain small flower at12oclock and tiny knots at3/6/9. Replace flat vector surfaces with subtle soft brush shading. Keep hole genuinely transparent and no icon or fill in center. Output square RGBA; preserve same normalized bounding box and aperture.
```

### card

- 런타임: `godot/assets/ui/hud/boss_skill_card_tray_painterly_imagegen_v3.png`
- 편집 대상: `godot/assets/ui/hud/boss_skill_card_tray_painterly_imagegen_v2.png`
- 생성 원본: `C:/Users/woduq/.codex/generated_images/01a0af1b-4b12-7d02-bf61-de5812817a71/exec-892c5540-2c91-4012-b093-ec165f54a9b0.png`

```text
Use case: style-transfer. Production game HUD retouch for Korean Joseon folklore fantasy, keeping the existing structure. Soft hand-painted finish with large clean color masses, very restrained brush texture (only 10-20% strength), readable crisp edges, antique brass rather than shiny yellow gold, dark jade/teal, muted warm vermilion. No glow, no bloom, no thick 3D bevel, no plastic, no noise, no text or new decoration. Preserve original alpha silhouette, exact geometry, holes, alignment and transparent background. Do not crop, scale, move or rearrange any component. Retouch this 1254x1254 card tray, with frame/source9patch boundaries x112,208,1050,1142 and y66,305,944,1214. Exact geometry stays. Keep all corners, double gold rails and top/bottom lotus-cloud motifs. This is a secondary frame so lower gold brightness and contrast 15%, flatten highlights into antique brass paint. The wide inner dark panel should have a very subtle (10% only) dark teal ink-wash variation, visibly dark jade instead of pure black; no motifs inside, no stripes, no cards. Keep perfectly readable quiet center. Transparent outside the frame, no cast shadow.
```

### active

- 런타임: `godot/assets/sprites/hud/active_item_tray_flower_painterly_imagegen_v3.png`
- 편집 대상: `godot/assets/sprites/hud/active_item_tray_flower_painterly_imagegen_v2.png`
- 생성 원본: `C:/Users/woduq/.codex/generated_images/01a0af1b-4b12-7d02-bf61-de5812817a71/exec-d06f8bae-3b57-4321-ad85-95d06a75d0c2.png`

```text
Use case: style-transfer. Production game HUD retouch for Korean Joseon folklore fantasy, keeping the existing structure. Soft hand-painted finish with large clean color masses, very restrained brush texture (only 10-20% strength), readable crisp edges, antique brass rather than shiny yellow gold, dark jade/teal, muted warm vermilion. No glow, no bloom, no thick 3D bevel, no plastic, no noise, no text or new decoration. Preserve original alpha silhouette, exact geometry, holes, alignment and transparent background. Do not crop, scale, move or rearrange any component. Retouch this 1024x1536 narrow vertical active-item tray. Exact bounds x272..752 y40..1490, inner aperture x338..690 y222..1302; preserve these and all caps/rails. Keep two red flowers and double brass rails, no added ornaments or slot dividers. Lower shiny gold contrast15%, flatten the bevels into antique brass paint matching a subordinate card panel. Interior stays deep ink teal with just10% soft painted variation, clean and quiet. Keep warm muted red flowers, palejade accents; no black drop shadow, no glowing surround, outside frame genuinely alpha-transparent.
```

## 검증 기록

최종 로그와 비교 캡처: `D:/codex_tmp/hud_retouch_20260918/REPORT.md`.

공통 스모크 36개 통과, 7상태 구슬 Vulkan 픽셀 검사 통과. 새 구슬 실측 지름164px / 기존162px로 기존 허용2px 이내이며, 충전 상태 간 테두리 픽셀 변화0. 1334×750의 5→6→5칸·3→8→0→3칸·hover/cooldown·리소스 누락/복구, 2048×1154·1600×1000·2560×1080 전투 캡처와 1스테이지2048×1154를 확인했다. 전체 nightly 및 독점 프로세스 성능 측정은 범위 밖이다.
