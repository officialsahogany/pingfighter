# 피드백21 혼천흑창 진법 v4 프롬프트

생성 모드: built-in `image_gen`. v1은 3겹 밀도·지름 기준, v3는 자색 수묵 재질 기준으로만 사용했다. 파열 v3와 장창 v2는 입력하거나 재생성하지 않았다.

```text
Use case: stylized-concept
Asset type: square transparent Godot game VFX sprite candidate for the Korean-fantasy skill 혼천흑창
Primary request: generate a new v4 top-down circular Eastern mystic seal array (진법) with the rich three-layer ornamental density of Image 1, while using the purple ink-brush material quality and restrained antique-gold accents of Image 2.
Input images: Image 1 is the geometry, diameter, density, and three-concentric-layer reference only; replace its Western-looking runes and lightning. Image 2 is the purple-magenta ink-brush palette and rendering-quality reference only; do NOT preserve its hollow center or sparse two-ring structure.
Scene/backdrop: genuinely transparent background outside the circular seal, with no checkerboard, no black square, no floor, no scenery.
Subject: one perfectly centered circular mystic seal, outer diameter matching Image 1 within five percent. Build three clearly distinct ornate concentric layers: (1) a thick outer band of abstract seal-script talisman brush strokes in antique gold #c99a3a over deep violet; these strokes must feel like 篆書-inspired talisman marks but must not form readable characters, Latin letters, or fantasy runes; (2) a continuous middle band of dense East Asian thunder-key fret pattern 雷紋 interwoven with cloud scroll 雲紋, deep violet #8a2be2 with brighter purple brush highlights; (3) an inner ring with exactly eight small red-violet square/round talisman stamp seals at the eight compass directions and exactly eight broad radial ink-brush spokes connecting the ring toward the center.
Center emblem: the center must NOT be empty. Fill it with a large eight-pointed ink-brush star seal 星紋, about 35 percent of the full disc diameter, containing a bright magenta #ff4ff0 glowing core at no more than 70 percent opacity and only a faint abstract taegeuk/bagua suggestion. The star seal should read clearly even at 100px.
Effects: irregular ink splatter and filament-like brush sprays radiating from the central star, glowing magenta; organic splashes, never zigzag lightning bolts. Layered luminous bloom on each band, rich, ceremonial, dense, legendary-skill quality.
Composition/framing: orthographic top-down, square 1:1 canvas, centered, symmetric overall while preserving hand-painted brush irregularity; generous transparent margin outside the disc; no cropping.
Style/medium: hand-painted East Asian ink-brush VFX sprite with luminous purple, magenta, and antique-gold pigment; crisp ornamental hierarchy, strong silhouette, production-ready game asset.
Constraints: three dense concentric ornamental bands; nonempty center; exactly eight directional seals and eight radial spokes; transparent outside-disc alpha; readable dense complexity at 100px; no text; no readable characters; no Latin; no Western runes; no lightning bolts; no weapons; no spear; no impact burst; no watermark; no border frame; do not alter or reproduce any other asset.
```

생성기는 1254×1254 RGB에 흰 배경을 합성해 반환했다. 원본은 보존하고, 930×930 Lanczos 축소 후 1024×1024 중앙 패딩, 밝은 무채색 배경의 알파 분리, 중앙 반경 56px의 알파 상한 `178/255`와 반경 72px까지의 완만한 복귀를 적용한 RGBA 검토본을 별도로 만들었다.
