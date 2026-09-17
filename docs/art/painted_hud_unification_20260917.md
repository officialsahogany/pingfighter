# 최근 HUD 회화풍 통일 및 본 트리 적용 — 2026-09-17

기준: [환격전 공통 아트 디렉션](art_direction.md). 사용자 선택 범위는 최근 HUD와 구슬 표현 우선이다.

사용자가 추가로 제시한 전체 화면 레퍼런스(대화 첨부, 1672×941)를 HUD 배치·비례·장식 기준으로 삼는다. 상단의 얇은 금테/청록 띠와 빈 곳의 구름문, 좌측 카드의 사각 금테, 우측 액티브 세로 3칸, 좌하단 기력의 꽃/청옥/구름 날개, 우측 빨강/보라 활주 구슬과 방울을 보존한다. 회화풍 지시문에 따라 표면 광택은 절제한다. 실제 슬롯 확장과 UI 가독성 계약을 유지하며 레퍼런스의 배경이나 캐릭터를 이번 HUD 범위에서 다시 제작하지 않는다.

## 적용 범위와 소유 경로

- 활주/보스 구슬: 3×2 상태 아틀라스의 진홍/보라 준비, 어두운 소진, 무채색 차단 구분을 유지하며 넓은 무광 명암으로 보정한다.
- 기력 구슬: 금테·청옥·꽃·구름을 무광 색면으로 보정하고 내부 채움 팔레트를 청록/청색과 만충 금색으로 절제한다.
- 액티브 슬롯·상단 불씨: 금색 광택을 줄이고 청록 회화 바탕을 적용한다. 카드 슬롯은 이미 부합하는 v2 원본을 그대로 적용한다.
- `battle_core_texture_paths.gd → BattleResources._get_core_texture_specs → ProjectResourceLoader cache → HUD renderer` 경로로 버전별 PNG를 사전 로드한다. draw에서 파일을 읽거나 이미지 스캔을 하지 않는다.
- 구슬의 일반/retained/static LOD 표시에서 새 프레임에만 유리 반사·중앙 하이라이트를 생략한다. atlas가 없으면 기존 표시를 복원한다. 활주 횟수·충전·차단·방울, 게이지 값·만충 구분, 액티브 번호·선택·쿨다운·툴팁은 같은 상태를 사용한다.
- 새 shader/particle VFX는 제작하지 않는다. 기존 액체·부스트 호스트, 타이밍과 정리 경로를 유지한다.
- 아이템·초식 아이콘, 카드 내부 그림, 캐릭터·보스 모션, 기존 전투 VFX 전환은 이번 범위에 포함하지 않는다.

## 에셋 및 측정

| 대상 | 런타임 파일 | 캔버스 / Grid | 앵커 |
| --- | --- | --- | --- |
| 활주/보스 | `godot/assets/sprites/orbs/dash_orb_hud_state_atlas_painterly_imagegen_v3.png` | 1536×1024 / 3cols, 2rows, 6frames, 512×512 | 기존 셀 중심, 186px draw canvas, 실측 164px 가시 지름 |
| 기력 | `godot/assets/sprites/orbs/gauge_orb_cloud_frame_painterly_imagegen_v2.png` | 1254×1254 / 단일 | 중심 (625.38,595.83), 원형창 radius327.1; alpha>16 bbox(10,123)-(1242,1098), 중앙 수직 투명 578px |
| 액티브 | `godot/assets/sprites/hud/active_item_tray_flower_painterly_imagegen_v2.png` | 1024×1536 / 단일 | aperture(338,222,352,1080), 세로 rail stretch, 8칸은 꽃 cap을 접음 |
| 상단 | `godot/assets/ui/hud/top_bar_painterly_cloud_imagegen_v3.png` | 1920×819 / 단일 | rail y360, cap y347, 점수창 원래 y342 매핑 유지 |
| 카드 | `godot/assets/ui/hud/boss_skill_card_tray_painterly_imagegen_v2.png` | 기존 후보 원본 | 기존 슬롯 사각형, cap/rail slicing |

기존 에셋 파일을 덮어쓰지 않고 버전 경로를 추가했다. PNG와 import sidecar를 함께 제공하며 BPTC dest ctex의 편집기 생성과 CompressedTexture2D 로드를 확인한다. 수동 alpha/색상 가공이나 확대를 하지 않았고 생성된 원본을 그대로 사용한다.

## 생성 출처와 프롬프트

도구: built-in ImageGen. 원본 디자인은 격리 후보 `D:/codex_tmp/stage2_courtyard_art_20260917`의 최근 HUD PNG를 참조했다. 공통 방향은 부드러운 핸드페인티드, 약한 수채 느낌, 큰 색면, 단순한 명암, 가독성이다. 카드 원본 SHA-256: `23782dfbc6f23d791fe0a265e571341671b08537ca5c9986b5db2e03a72f1795`.

### dash

입력: `D:/codex_tmp/stage2_courtyard_art_20260917/godot/assets/sprites/orbs/dash_orb_hud_state_atlas_imagegen_v2.png`

1차 생성 원본: `C:/Users/woduq/.codex/generated_images/01a0af1b-4b12-7d02-bf61-de5812817a71/exec-4be4bd38-3410-4324-ac1f-87192b41486b.png`.

1차 SHA-256: `c7a264aa7e69cd8d9e3d111b5d7c71b8669c9bb340b54d0643419b2b526dad39`. 최종본은 차단 두 셀에 먹색 X를 보강한 `exec-7971f02e-f027-4d17-a6a1-5e4c34cd017a.png`이며 SHA-256은 `7651e7f68d9924da525d73d3e0b7638a34a048758ba71767acaa44fb8ee9af3e`다. 동일 생성 디렉터리에 원본을 보존했다.

```text
Edit this existing game HUD atlas, preserving EXACT original 1536x1024 canvas, uniform 3 columns x 2 rows, six 512x512 cells, same circle centers, same frame outer silhouettes, same cardinal flowers and internal apertures. Repaint materials only to fit soft hand-painted Korean Joseon folklore fantasy: large simple color masses, slight watercolor softness, subdued aged ochre gold, muted deep teal lacquer, broad matte painted shading. Remove the bright neon inner rings, saturated glow, specular dots, glass/plastic gloss and external colored glow completely. TOP ROW: deep crimson ready, dark burgundy exhausted, neutral charcoal blocked. BOTTOM ROW: mysterious muted violet ready, dark plum exhausted, neutral charcoal blocked. Ready must remain visibly distinct and brighter than exhausted, blocked fully desaturated interior. Keep state interiors opaque, with a calm simple subtle painted surface, no central highlight discs. Keep the original simple flower and cloud ornamental rhythm but reduce fine glitter and razor-bright outlines. Outside the six isolated circular frames must be genuine alpha transparency, no background hue, vignette, halo, shadow, floor or baked checkerboard. No text, numbers, icons, bells, dividers. Preserve all grid dimensions, circle registration and margins; no resizing, cropping, moving, new decoration or changing state order. This is a production bitmap, displayed as 164px orbs, needs crisp silhouettes with soft surface shading.
```

### gauge

입력: `D:/codex_tmp/stage2_courtyard_art_20260917/godot/assets/sprites/orbs/gauge_orb_cloud_frame_imagegen_v1.png`

생성 원본: `C:/Users/woduq/.codex/generated_images/01a0af1b-4b12-7d02-bf61-de5812817a71/exec-01363583-ab62-40f6-8468-f6b775e3f364.png`

SHA-256: `28ba5ff86655b3fcaf32260e67b8ad7baecbfd782228a07e8c62e7b6ee1905e1`

```text
Edit this existing game HUD collar. Preserve EXACT 1254x1254 canvas and all geometry: circular transparent opening centered near (625,596), radius 327 source pixels, same cloud wings, top/bottom red-and-jade flower motifs, blue teardrop jewel, same frame silhouette and padding. Repaint only the material finish into restrained soft hand-painted Korean Joseon folklore fantasy. Broad painted value shapes, subtle watercolor softness, matte aged muted ochre gold instead of shiny bright yellow metal. Teal lacquer and flowers should have clean organic softly blended shading. The blue jade is painted matte blue with one broad restrained light plane, no tiny white specular gleams. Simplify tiny decorative highlights without changing ornaments or adding details. No plastic 3D look, sharp bright contour bands, neon, glow, external shadow. All exterior and circular hole must be genuine alpha transparency, preserve clean antialiased silhouette. No filled globe, text, numbers, icons, scene, checkerboard. Keep the exact silhouette, center, aperture and layout for drop-in source-anchor compatibility; no crop or resize.
```

### active

입력: `D:/codex_tmp/stage2_courtyard_art_20260917/godot/assets/sprites/hud/active_item_tray_flower_imagegen_v1.png`

생성 원본: `C:/Users/woduq/.codex/generated_images/01a0af1b-4b12-7d02-bf61-de5812817a71/exec-a5e9d451-3406-4ce7-bfe4-9cbcc51f97cb.png`

SHA-256: `5f617e62460f16d3105e162aff6537c0088bb442daef8c50d66fadb0d0fa6c05`

```text
Edit the existing vertical game HUD tray. Preserve EXACT 1024x1536 canvas, rect aperture from (338,222) with size (352,1080), original double-rail silhouette and all red-flower/cloud ornament locations, scale, margins and cap geometry. Repaint material finish only: soft hand-painted Korean Joseon folklore fantasy, large simplified value shapes, subtly textured muted ochre gold, dark teal painted lacquer, deep muted cinnabar flowers. Eliminate strong yellow/gold specular glints, plastic bevel shine and all external golden glow. Keep rail highlights broad, quiet, matte, readable and evenly thick. Dark interior remains a calm opaque dark teal painted well. Outside tray must be genuine alpha transparency with no vignette/shadow/floor/baked checkerboard. No text, numbers, icons, new compartments or new ornament. Production source geometry must stay identical for the existing stretch-rail mapping, do not crop, move or resize anything.
```

### top

입력: `D:/codex_tmp/stage2_courtyard_art_20260917/godot/assets/ui/hud/top_bar_painterly_cloud_imagegen_v2.png`

생성 원본: `C:/Users/woduq/.codex/generated_images/01a0af1b-4b12-7d02-bf61-de5812817a71/exec-f4d9a787-169e-45ef-b6e3-3fea9953be06.png`

SHA-256: `99b494559b43f0045798981ccc09e3aeb5be318ce970f085951a2a0480c2bffa`

```text
Edit this existing horizontal game HUD source image. Preserve EXACT 1920x819 canvas and thin strip location (approximately y342..464), existing two central score apertures, left and right plaques, all rail/cap joins, flower placements and faint cloud motifs. Only repaint surface materials into soft hand-painted Korean Joseon folklore fantasy. Muted aged ochre gold with restrained broad highlights rather than sharp shiny yellow metal; dark teal painterly lacquer with large simple color/value shapes; tiny jade gems become softly shaded matte jade without white glints. Simplify overly tiny highlight lines, preserve all readable curves and apertures. No 3D plastic buttons, neon, bloom, outer halo or shadows. Keep dark teal opaque plaque/well regions, and genuine alpha transparency everywhere outside the narrow horizontal strip. Preserve original geometry at exactly the same coordinates so runtime art-source slices align. No text, numerals, icons, extra flowers, new outlines, cropping or resizing. UI remains crisp with softly painted surfaces; do not blur silhouette edges.
```


### 차단 상태 보정 프롬프트

```text
Edit this exact 1536x1024 RGBA atlas. Preserve all existing pixels and alpha outside the interiors of the two RIGHTMOST circles; preserve all six circle centers, ornaments, frame outlines, gold/teal matte paint, all canvas dimensions and 3 columns x 2 rows with 512x512 cells. Only edit the charcoal interiors of TOP RIGHT and BOTTOM RIGHT blocked-state orbs: paint one broad, clearly readable dark ink X cancellation mark centered exactly at (1280,256) and (1280,768), endpoints about (+/-100,+/-100) from each center, with two diagonal matte strokes about 26px thick. X must be darker than charcoal interior, near-black with subtle soft hand-painted edge; no glow, no outlined glyph, no white highlight. It must read as BLOCKED even at 160px runtime orb size, and differ from empty burgundy/plum. Keep all other ready/exhausted colors and surfaces unchanged. Preserve true transparent alpha outside each circle: the brown colors shown there are transparent RGB and must stay invisible. Transparent background, no shadow/halo. No text, numbers, new ornaments, repositioning, crop or resize.
```

## 검증 기록

본 트리 증거 루트: `D:/codex_tmp/painterly_hud_apply_20260917_210826`.

- 기능 GREEN: 40개 범위 중 36개 통과. 최초 결과는 35/40이며, 상단 점수창의 원래 앵커를 복원해 해당 실패를 해결했다. 최종 atlas 재생성/크기 보정 이후 영향받는 6개 검사를 재실행했고, 두 소스 지름을 동일 alpha 임계값으로 비교하도록 검사 오류를 수정한 뒤 geometry 2개도 통과했다.
- 의도적 RED: 별도 fixture에서 `painted_orb`를 지우면 유리 반사·충전 경로 회귀가 검출된다. 실제 생산 파일은 변경하지 않았으며 정방향 검사는 GREEN이다.
- 기존 RED: HUD 충돌체의 AI 예측 컨텍스트, 비전투 보상 제목 위치, 보스 툴팁 문구/줄 수, 산적 카드 쿨다운 fixture의 4개 검사. 보존한 보정 전 파일을 별도 경로로 연결해 같은 오류를 재현했다. 추가 확인한 Stage 1 재등장 prewarm 실패도 기존 코드에서 재현된다. 이 외부 작업을 이번 HUD 커밋에 포함하지 않는다.
- touched warning scan 25개, headless load, harness verifier, scoped diff check를 통과했다. 전체 nightly suite와 독점 프로세스 성능 측정은 실행하지 않았다.
- 실제 production Stage 2 Vulkan: 1334×750, 1920×1080, 1600×1000, 2560×1080. 1334×750에서 5→6→5 슬롯, 액티브 3→8→0→3칸/쿨다운/호버/텍스처 fallback 복귀, 불씨 3/7/12/0 상태, 카드 art 제거/복원과 retained 모드를 확인했다.
- atlas Vulkan: 준비/일부 소진/소진/차단, 플레이어와 보스 7상태 비교. 차단 X 명암차 0.1744/0.1726, 덧그림의 테두리 변경 픽셀 0, 가시 지름 legacy162→painted164px. 새 atlas 크기는 186px로 조정해 2px 허용 범위를 지켰다.
- 일부 기존 창 종료 로그의 ObjectDB leak warning은 남아 있다. wrapper exit=0, 터미널 ok, scene teardown/tree quit 확인과 구분해 보고한다.

본 트리에 소스/런타임을 적용한다. 이미 실행 중인 게임은 기존 리소스를 유지할 수 있으므로 새 게임 세션에서 적용 모습을 확인한다. 정글/엠블럼 및 기존 아이콘/캐릭터의 외부 WIP는 이 변경의 커밋 범위에 포함하지 않는다.
