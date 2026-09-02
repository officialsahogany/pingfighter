# Feedback20 DD1 거미줄 텍스처 후보

- 상태: `v2_approval_pending` (`v1_rejected`)
- 런타임 연결: `false`
- 생성 방식: Codex 내장 ImageGen (`precise-object-edit`) + 저장소 표준 크로마 누끼
- 최종 크기: 1254x1254
- 알파 실루엣: 1028x1053, 긴 지름 83.971%

## v2 제출 파일

| 파일 | 용도 | SHA-256 |
| --- | --- | --- |
| `arachne_web_texture_candidate_v2_raw_magenta.png` | 완전 불투명 평면 `#ff00ff` 원본 | `AF269184027FA7B928BD94DB6A98BEC8FBAAD855750862C708C7BB836AEADB14` |
| `arachne_web_texture_candidate_v2.png` | 정리된 RGBA 알파 후보 | `2CD646F10E622EEDE3388534095B4BF25137CFCCD492E95CB8FA861738EE9CC3` |
| `arachne_web_texture_candidate_v2_preview_black.png` | 검정 배경 프린지 판정 | `DDFD5E84F9A9F4EC9C9F4D90BB8C90F27546741C5DE9F0AE40A57AC2C8ED1D12` |
| `arachne_web_texture_candidate_v2_preview_light_gray.png` | 밝은 회색 배경 프린지 판정 | `AED201F900063FF95399A33B2A654614618C6748F4035D5EDC90E86B2E7B6770` |
| `arachne_web_texture_candidate_v2_preview_100px.png` | 게임 크기 가독성 판정 | `DEDEB8EFC3E4BA34CC6006D3D725ACE0F2F12A2CC2C8C2E51504BE0EB8E31B61` |

`preview_100px`는 119x119 캔버스이며 `alpha > 16` 실루엣이 97x99px라서 실제 거미줄
지름이 약 100px다.

## v2 QA

- raw: RGB, 네 모서리 `#ff00ff`, 네 변의 비-`#ff00ff` 픽셀 `0`
- cleaned alpha: RGBA, 네 모서리 alpha `0,0,0,0`
- 프린지 픽셀 수: 청색 `0`, 마젠타 `0`
  - 검사 마스크: `alpha > 16`
  - 청색: `B - max(R,G) > 24`; 마젠타: `min(R,B) - G > 24`
- 막 평균 alpha: `0.000 / 255` (`0.000%`)
  - 검사 영역: 거미줄 실루엣 원 내부에서 `alpha > 16` 실과 그 3px 팽창 영역을 제외한
    칸 내부 696,882픽셀
- 실루엣 bbox (`alpha > 16`): `(113,100)..(1140,1152)`, 1028x1053
- 시각 QA: 검정·밝은 회색·약 100px 프리뷰에서 파란 윤곽선, 채워진 막, 솜/휴지형
  덩어리가 없고 비대칭 방사실과 처진 나선실이 유지됨

ImageGen 결과의 마젠타 배경 미세 편차는 저장소 표준
`.claude/skills/sprite-generation/chroma_key.py`의 최초 누끼로 분리했다. 그 최초 결과를
premultiplied-alpha Lanczos 방식으로 84%에 맞춰 한 번만 확대·중앙 정렬하고, 납품용 raw는
정확한 `#ff00ff` 위에 합성했다. 반복 키잉은 가는 나선실을 지우므로 사용하지 않았다.

## v2 생성 프롬프트

```text
Use case: precise-object-edit
Asset type: raw chroma-key source for a transparent 2D game VFX texture
Input images: Image 1 is the rejected v1 edit target. Preserve only its strong organic web skeleton: the overall irregular radial anchors, hand-spun asymmetry, gently sagging spiral structure, and varied strand spacing. Rebuild everything else cleanly.
Primary request: regenerate the web as v2 on a perfectly flat solid #FF00FF magenta chroma-key background, with no alpha in this raw source. Remove every blue fringe and every filled membrane from v1.
Scene/backdrop: one absolutely uniform #FF00FF field extending to all four canvas edges and corners. No gradient, checkerboard, texture, vignette, floor, shadow, glow wash, compression haze, or transparent-looking pattern.
Subject: one complete natural orb spiderweb, centered and filling about 84% of the square canvas diameter. Fine irregular radial silk and uneven sagging spiral capture threads; subtle hand-spun knots and thickness variation only along the strands. All cells between strands remain completely empty flat magenta—no material exists inside them.
Style/medium: polished painterly-realistic game VFX line texture, but open and sparse rather than fabric-like. Bright silver-white filament core suitable for future additive blending, with only an extremely thin neutral cool-white specular edge inside the strand. Keep filament detail readable when reduced to 100px diameter.
Composition/framing: perfectly top-down orthographic, centered, generous magenta margin, no cropped strand or edge contact.
Color palette: web strands are neutral silver-white and ivory. No saturated blue, cyan, purple, red, yellow, or gold in the web.
Materials/textures: delicate fibrous silk only on the line strokes; clean bright core; no baked halo.
Constraints: preserve the v1 macro skeleton but change only fringe, membranes, strand cleanup, and raw background. Flat #FF00FF raw background; no alpha; no text; no watermark; no spider; no insect; no frame; no disconnected decorative marks.
Avoid: blue/cyan outline, chromatic fringe, filled cells, translucent film, gauze, fabric, veil, cobweb fluff, cotton, torn-paper texture, white or gray blotches, fog, residue, broad sheets between strands, perfect concentric circles, evenly spaced rings, identical spokes, radar-target geometry, mandala symmetry, thick rope, neon disc.
```

ImageGen의 1차 결과에서 골격은 유지하고 여백과 배경 평탄화만 다시 지시한 보정 프롬프트:

```text
Use case: precise-object-edit
Asset type: raw chroma-key source for a transparent 2D game VFX texture
Input images: Image 1 is the new v2 raw draft and is the edit target.
Primary request: change ONLY framing and chroma background uniformity. Preserve the exact web design, strand geometry, silver-white line treatment, open empty cells, and lack of membrane. Uniformly scale the entire web down and re-center it so its widest visible strand span is about 84% of the square canvas. Leave at least 7% uninterrupted background margin on every side; no strand or anchor may touch or approach a canvas edge.
Scene/backdrop: replace the entire background with one absolutely flat solid #FF00FF magenta color to all four edges and corners. No gradient, noise, texture, vignette, shadow, checkerboard, haze, transparency, or color variation.
Constraints: raw source remains fully opaque; exact flat #FF00FF background; web stays neutral silver-white/ivory; no blue/cyan/purple fringe; no filled cells, gauze, membrane, fog, halo, text, watermark, spider, insect, frame, crop, or new decoration. Do not redesign or add strands; only scale/recenter and flatten the background.
```

## 승인 경계

v1은 파란 프린지와 과도한 막 밀도로 반려됐다. v2는 아트 승인 전까지
`runtime_wiring=false`를 유지하며 import, prewarm, renderer, shader, UV 변형, collision,
실창/Vulkan 캡처 경로에 연결하지 않는다.
