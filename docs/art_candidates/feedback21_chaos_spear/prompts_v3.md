# 피드백21 혼천흑창 진법·파열 v3 프롬프트

생성 모드: built-in `image_gen`. 장창 v2는 승인되었으므로 이 세트에서 재생성하지 않았다.

## 속이 빈 동양 진법 고리

```text
Use case: stylized-concept
Asset type: approval-candidate 2D game VFX texture for the Korean fantasy action game 환격전
Input images:
- Image 1: current v1 glyph texture, geometry, center, anchor, and circular diameter reference only.
- Image 2: rejected v2 glyph, palette and hand-painted energy reference only; explicitly do not reuse its filled pink disc, flower mandala, filigree, or eight jewel orbs.
Primary request: create a v3 Chaos-Heaven Black Spear Eastern talisman formation as a truly hollow circular ring VFX.
Scene/backdrop: genuinely transparent background with preserved alpha; no black, white, checkerboard, or scenery baked into the canvas.
Subject: one outer brush-painted formation ring, one thin inner ring, and a third sparse concentric brush trace. Put abstract seal-script and talisman brush-stroke shapes around the annular band so they suggest archaic writing but cannot be read as any real character or alphabet. Mark the eight directions with eight very small simple dots only. The entire central interior must remain empty transparent alpha, including the exact center; no central emblem.
Style/medium: polished hand-painted 2D Korean mythic-wuxia game VFX; austere martial formation; clean broad filled brush strokes and restrained layered aura, readable at gameplay size.
Composition/framing: exact square 1024x1024 RGBA canvas; centered hollow circular ring; preserve Image 1's center, anchor, outer diameter, and occupied bounding box within 5 percent; generous transparent edge padding; no cropping.
Color palette: deep violet #5a1a8a through emissive purple #b400ff; no pale pink fill; oxidized ochre-bronze #c99a3a only on a few short brush accents.
Lighting/mood: luminous but sparse ring energy; broad painted strokes, not thin procedural neon wire.
Constraints: true transparent alpha; center and inner 55 percent of diameter completely transparent except the thin inner rings and eight tiny directional dots on their ring radius; ring structure only; exactly eight tiny non-jeweled direction dots; three concentric brush traces; abstract non-linguistic talisman strokes; no readable letters; no Chinese, Korean, Latin, or Norse characters; no text; no flower; no lotus; no petals; no mandala; no gemstones; no jewel orbs; no filled disc; no central star; no weapon; no character; no UI; no border frame; no watermark; no lightning.
Avoid: Western occult circle, Nordic runes, floral filigree, pink plate, solid interior, black opaque center, decorative jewelry, thin line-art diagram, glossy 3D.
```

## 보랏빛 수묵 방사 파열

```text
Use case: precise-object-edit
Asset type: approval-candidate 2D game VFX texture for the Korean fantasy action game 환격전
Input images:
- Image 1: rejected v2 impact-burst texture and the edit target.
Primary request: make only two corrections to Image 1 while preserving its approved radial ink-brush silhouette, spike positions, center, diameter, and hot magenta core.
Change 1: recolor every neutral black or gray ink region into luminous dark-purple ink using a continuous gradient from #2a0a3a to #7a1fb0. There must be no pure black, neutral charcoal, or neutral gray painted pixels.
Change 2: remove all halftone, checker-like edge speckles, stipple dots, pixel noise, and isolated round droplets. Repaint those areas as clean continuous hand-brushed edges with controlled feathered alpha.
Scene/backdrop: genuinely transparent background with preserved alpha; no black, white, checkerboard, or scenery baked into the canvas.
Style/medium: retain the same polished hand-painted 2D Korean mythic-wuxia sumi-e radial rupture, but make the brush masses emissive violet and clean enough for additive in-engine composition.
Composition/framing: exact square 1024x1024 RGBA canvas; preserve Image 1's center, anchor, overall diameter, radial spike silhouette, occupied bounding box within 5 percent, and compact magenta-white core; no cropping.
Color palette: dark luminous violet ink #2a0a3a through #7a1fb0, emissive purple #b400ff, core #ff4ff0 and white-magenta. No ochre is required.
Constraints: change only neutral-ink color and noisy edge treatment; preserve the good v2 silhouette and core; true transparent alpha; clean brush edges; no pure black pixels; no neutral gray pixels; no halftone; no stipple; no dotted noise; no isolated droplets; no lightning zigzags; no rune ring; no letters; no text; no weapon; no character; no UI; no border; no watermark; no glossy 3D.
Avoid: black ink blot, gray wash, pixelated checker fringe, granular spray, starburst geometry, Western occult motifs, opaque background.
```
