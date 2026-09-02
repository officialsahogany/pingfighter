# Feedback20 DC3 - 혼천흑창 블랙홀 아트 후보

상태: `approval_pending`. 판정문 후속 v2까지 만들었지만 런타임 배선과 승격은 하지 않았다.

## 후보 파일

- `chaos_blackhole_sheet_imagegen_v1_raw.png`: built-in imagegen 원본 RGBA, 1254x1254.
- `chaos_blackhole_sheet_imagegen_v1_candidate.png`: 승인 검토용 정리본 RGBA, 1024x1024, 4x4, 16프레임, 256px 셀.
- `chaos_blackhole_sheet_imagegen_v1_qa_grid.png`: 셀 경계와 여백 확인용 중성 배경 QA 판.
- `chaos_blackhole_sheet_imagegen_v2_candidate.png`: 9번 프레임만 보정한 1024x1024 RGBA 후속 후보.
- `chaos_blackhole_sheet_imagegen_v2_qa_grid.png`: v2 전체 4x4 QA 판.
- `chaos_blackhole_sheet_imagegen_v2_frame9_preview_100px.png`: 수정한 9번 프레임의 100x100 축소 프리뷰.
- `manifest.json`: 생성 provenance, SHA-256, 그리드, 알파 여백, 발광 임계 측정.

정리본은 각 셀을 독립적으로 분리한 뒤 204x204로 축소하고 256x256 셀 중앙에 배치했다. 알파 8 초과 픽셀 기준 모든 셀의 최소 경계 여백은 26px이다. 각 프레임은 `alpha >= 64`, Rec.709 luma `>= 180`인 발광 픽셀을 최소 452개 포함해, 어두운 원화가 ADD 합성에서 사라지는 문제를 피할 후보 조건을 충족한다.

## v2 수정과 검증

판정문이 지적한 3행 1열, 9번 프레임의 백색 성게형 방출만 제거했다. v1 8번 프레임을 시드 고정 압축 앵커로 사용해 264x264로 3.1% 확대하고 중앙 256x256을 잘라 밝기만 `+0.04` 조정했다. 새 형상이나 새 파티클은 추가하지 않았다.

- 9번 프레임 발광 픽셀: `998`, 1번 프레임 `944`의 `1.057배`.
- 9번 최대 발광 반경: `84.13px`, 1번 `85.15px` 안쪽.
- 9번 최소 알파 여백: `23px`, 셀 경계 알파 픽셀: `0`.
- 1·9번 peak luma: 모두 `255`.
- 9번 외 나머지 15프레임: v1과 픽셀 차이 `0`.

판정문의 두 수치 조항은 그대로는 동시에 만족할 수 없다. 모든 프레임을 1번 대비 `0.7~1.5배`로 요구하지만, 변경 금지된 v1 3번은 `0.479배`, 10번은 `2.690배`다. 이 v2는 “9번만 수정하고 나머지는 v1 그대로”를 우선 보존했다. 전체 프레임 수치 범위를 강제하려면 3번과 10번도 바꿔야 하므로 관제탑의 추가 판정이 필요하다.

## 승인 팁

1. QA grid에서 16개 셀이 모두 경계에 닿지 않는지 본다.
2. v2 3행 1열의 방출 프레임이 7~10번 압축·방출 흐름 안에서 자연스러운지 판단한다.
3. 보라색 중심 발광, 마젠타 테두리, 소량의 청백색 기운이 혼천흑창 톤에 맞는지 본다.
4. 승인 시에만 `viper_chaos_spear_fx_host.gd` 로더, 기존 프리웜 훅, 수명주기와 강한 픽셀/SHA 씰을 배선한다.

## 최종 생성 프롬프트

```text
Use case: stylized-concept
Asset type: production candidate game VFX animation sprite sheet for the Korean fantasy action game 환격전
Primary request: create one exact 4 columns by 4 rows sprite atlas containing 16 sequential frames of a seamlessly looping Chaos-Heaven Black Spear black-hole vortex animation.
Scene/backdrop: genuinely transparent background in every cell.
Subject: one centered circular black-hole vortex per cell. Across frames it inhales, twists clockwise, compresses, emits a sharp pulse, then returns seamlessly to frame 1. Keep the center, diameter, and silhouette scale locked across all 16 frames.
Style/medium: polished hand-painted 2D Korean mythic-wuxia game VFX; elegant ink-brush turbulence mixed with luminous magical energy; crisp readable runtime effect, not concept art.
Composition/framing: perfectly regular 4x4 equal-cell square grid, chronological left-to-right then top-to-bottom. Generous safe padding inside every cell; no energy crosses a cell boundary. No gutters or grid lines rendered.
Lighting/mood: ominous obsidian-violet vortex with a strong emissive violet-white center, hot magenta rim sparks, sparse icy-cyan accents, and luminous filaments substantial enough to remain visible under additive blending.
Color palette: black, deep indigo, royal violet, magenta, small cyan-white highlights.
Materials/textures: smoky ink ribbons, sharp qi filaments, a compact radiant singularity core, fine suction motes pulled inward.
Constraints: exactly 16 distinct animation frames; exact 4x4 atlas; all cell sizes equal; transparent alpha; seamless loop; consistent center and radius; readable at small gameplay size; no text; no letters; no numbers; no characters; no weapons; no ball; no scenery; no UI frame; no checkerboard; no watermark.
Avoid: 3D render, photorealism, sci-fi machinery, rectangular panels, contact-sheet labels, grid borders, opaque black cell backgrounds, muddy all-dark frames, frame-to-frame camera movement, cropped particles.
```

두 번째 imagegen 여백 편집안은 체크무늬를 투명 알파가 아닌 불투명 RGB로 구워 넣어 기각했다. 정리본은 선택 원본의 픽셀을 결정적으로 분리, 축소, 재배치했으며 새 시각 요소를 생성하지 않았다.
