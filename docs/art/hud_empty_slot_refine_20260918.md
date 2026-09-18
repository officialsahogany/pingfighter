# HUD 빈 슬롯과 보조 프레임 정리 — 2026-09-18

기준: 사용자가 첨부한 현재 UI 스크린샷과 후속 Refine 지시문. 공통 기준은 [art_direction.md](art_direction.md).
앞선 적용 `c71274426`의 구조를 유지하고, 좌하단 소형 슬롯과 우측 액티브 아이템 트레이의 재질만 다듬는다.

## 적용 범위

| 요소 | 조정 |
|---|---|
| 좌하단 소형 스킬 슬롯 | 고금색 테두리의 표시 강도를 약 10% 낮춘다. 크기, 중심, 개수, 아이콘, 쿨다운은 유지한다. |
| 비어 있는 원형 슬롯 | 불투명한 먹빛 청록 안감을 넣어 뒤쪽 연결선이 비치지 않게 한다. 기존 회색 원판은 새 안감이 있을 때만 생략한다. |
| 우측 세로 트레이 | 두 겹 금테 모서리를 완만하게 잇고, 기존 위·아래 꽃 두 개와 슬롯 영역을 유지한다. 청록 내부에 낮은 대비의 회화 질감을 넣는다. |
| 비어 있는 아이템 칸 | 검정 덮개 대신 약한 청록 덮개를 사용하여 트레이의 안감이 보이게 한다. 아이템이 날아오는 동안에도 동일하다. |

상단 바, 좌상단 카드 프레임, 큰 기력구슬, 보라·붉은 자원 구슬은 앞선 회화풍 적용 상태를 유지한다.
좌상단은 이미 먹빛 청록 바탕이 적용되어 있어 이번에는 추가로 밝히지 않는다.
사용자 지시의 “4개”는 화면 예시이며, 실제 장착 가능한 슬롯 수를 4개로 제한하지 않는다. 기존 5·6개 배치를 모두 유지한다.
번호, 선택, 툴팁, 충전, 횟수, 방울, 입력·충돌 영역과 슬롯 확장 규칙은 변경하지 않는다.

## 제작 및 런타임 계약

두 PNG 모두 built-in ImageGen으로 기존 v3를 편집했다. 첫 소형 슬롯 결과는 체크무늬가 RGB에 합성되어 반려했고, ImageGen 알파 수정 결과를 채택했다.
알파 검사·밝기 측정에만 Pillow/NumPy를 사용했으며, 코드로 생성 이미지를 다시 그리지 않았다.

| 자산 | 소스 크기 / 유효 영역 | 런타임 |
|---|---|---|
| `skill_orb_well_painterly_imagegen_v4.png` | 1254×1254, alpha >16 bbox (73,62)–(1181,1172), 중앙 불투명·외곽 투명 | 기존 슬롯 사각형, 256px lossless import. RGB 0.73 배율, 알파 1.0. |
| `active_item_tray_flower_painterly_imagegen_v4.png` | 1024×1536, alpha >16 bbox (274,39)–(750,1489) | 기존 aperture (338,222,352,1080), 상하 split 240/1275 유지. BPTC·mipmap, RGB 0.81 배율. |

금색 마스크(alpha>128, R>.3, G>.25, B<.7R)의 소스 RGB 휘도 평균은 작은 슬롯 v3=0.4801, v4=0.5949다.
0.73 배율을 적용한 값은 v3 대비 약 90.5%다. 이는 보조 테두리 표시 강도의 조정 근거이며, 사람이 느끼는 무게를 정확히 수치화한 것은 아니다.
트레이 금색은 v3=0.5424, v4=0.6135에 0.81 배율로 약 91.6%다. 전체 알파를 낮추지 않아 배경 투과나 가독성 저하를 만들지 않는다.
질감 10–15%는 생성 프롬프트의 미술 강도 지시이며 수치 측정 결과가 아니다.

생산 경로:
- `battle_resources.gd` 코어 사전 로딩 → `battle_core_texture_paths.gd`의 새 경로 → 기존 HUD 소비자.
- `smasher_skill_orb_underlay_renderer.gd`의 안감 → `smasher_skill_orb_slot_renderer.gd`의 아이콘/쿨다운.
- 새 안감 존재 여부가 retained empty layer 키에 포함되어, 아트 부재·복구 시 이전 회색 원판이 남지 않는다. 아트 부재 시 기존 대체 그리기를 사용한다.
- `active_item_hud_panel_renderer.gd`의 기존 3단 슬라이스 및 8칸 축소 장식 규칙 유지.
- `active_item_hud_slot_renderer.gd`에서 빈 칸만 청록 덮개. 장착 칸의 아이콘·상태 표현은 그대로다.

## 생성 원문과 출처

### socket

- 편집 기준: `godot/assets/sprites/orbs/skill_orb_frame_painterly_imagegen_v3.png`
- 채택 원본: `C:/Users/woduq/.codex/generated_images/01a0af1b-4b12-7d02-bf61-de5812817a71/exec-0798c132-95de-4317-a326-c097b698799a.png`
- 런타임: `godot/assets/sprites/orbs/skill_orb_well_painterly_imagegen_v4.png`

```text
Use case: precise-object-edit. Edit the supplied 1254x1254 RGBA Korean fantasy HUD circular skill-slot frame. This is refinement, not redesign. KEEP the entire existing gold-and-dark-jade rim, top small flower, sparse red cloud flourishes, size, center and outer alpha silhouette EXACTLY unchanged. Outer bounding box x76..1178 y63..1168, center approximately(626,614). The ONLY image change: fill the currently transparent circular INTERIOR (approximately x196..1056, y188..1040) with an OPAQUE dark muted teal ink/hanji painted surface. This is an empty UI socket lining, not a magic orb: no jewel, no glossy lighting, no symbol, no object. Center color around #193E3E, edge #102B2E, very subtle 10-15% broad soft paint variation, no prominent streak or grain, no pure black. A clean deep ink-teal recess that remains visible at 64px display size, still darker than the rim. No new decoration; no text; no glow. Outside the existing circular silhouette must remain truly transparent alpha0; interior is alpha255. Preserve exact canvas size and circular geometry; do not crop or enlarge. Existing border colors and brightness unchanged, runtime will dim the secondary rim slightly.
```

```text
Use case: background-extraction. This exact circular HUD socket is approved. Preserve its artwork, color, dimensions1254x1254 and placement pixel-for-pixel. Remove the white/gray checkerboard OUTSIDE the outer circular silhouette ONLY, and deliver a genuinely TRANSPARENT RGBA PNG. The checkerboard is accidentally baked RGB and MUST be removed, not redrawn. The dark teal interior is opaque and must remain unchanged; do not cut out its center. Preserve fine brass edge antialiasing. No colored backdrop, no white background, no checkerboard painted into the result. Exact original outer bounds approx(76,63)-(1178,1168). Output transparency alpha0 outside; alpha255 inside the painted socket.
```

### tray

- 편집 기준: `godot/assets/sprites/hud/active_item_tray_flower_painterly_imagegen_v3.png`
- 채택 원본: `C:/Users/woduq/.codex/generated_images/01a0af1b-4b12-7d02-bf61-de5812817a71/exec-1bf1693d-0886-431f-9d5a-a804be741320.png`
- 런타임: `godot/assets/sprites/hud/active_item_tray_flower_painterly_imagegen_v4.png`

```text
Use case: precise-object-edit. Refine the supplied 1024x1536 RGBA vertical Joseon fantasy item-slot HUD tray. Preserve EXACT layout, dimensions, top and bottom flower count (two only), gold/teal palette and silhouette bounds x274..750 y39..1489. Inner aperture x338..690 y222..1302. No redesign or added ornament. Make the existing double antique-brass rails meet at gently rounded inner/outer CORNERS (soft modest 12px source radius), avoiding mechanical sharp square joins; connect the current top and bottom flowers naturally to these rails with the existing teal shoulders, WITHOUT adding scrolls/flowers. Retain crisp silhouette and modest aged-gold hand-painted material. Lighten ONLY the interior from nearly-black to deep muted ink-teal around #123C3D with 10-15% very subtle soft painterly/hanji variation; broad quiet color masses, no obvious grain or pattern. Must remain a dark empty container, not luminous. No objects/icons/numbers/text, no added slot dividers, no bevel shine/bloom, no blurry watercolor. Keep straight mid-rail span slice-friendly, same aperture and top240/bottom1275 source split geometry. Genuine transparent alpha outside the tray, no colored backdrop or drop shadow.
```

## 검증 근거

상세 실행 결과와 전후 화면: `D:/codex_tmp/hud_refine_empty_slots_20260918/REPORT.md`.
코드 경고 6파일과 프로젝트 headless load는 통과했다. 편집기 가져오기 후 기능 스모크
12개가 통과했고, 새 빈 슬롯 검사는 원본 안감 알파252–253/255에 맞춰 투과율2% 이하를
검증한 뒤 통과했다. 회색 덮개를 다시 켠 격리 돌연변이는 빈 칸·누락·복구 검사에서 실패한다.
실제 생산 Vulkan 화면은1334×750,2048×1154,1600×1000,2560×1080에서 통과했다.
5→6→5 슬롯과3→8→0→3 트레이, hover/cooldown, 에셋 누락·복구를 확인했다.
전체 nightly·전 스테이지·독점 환경 냉간 성능 검증은 이 결과에 포함하지 않는다.
