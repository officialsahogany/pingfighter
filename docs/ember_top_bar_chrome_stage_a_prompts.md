# A 단계 생성 프롬프트 기록

관제탑 원문은 아래와 같이 유지했습니다. 각 추가문은 생성 제약을 명시한 것이며, 수락이나 런타임 승격을 의미하지 않습니다.

## 원문

```text
Create one wide, single-piece top HUD bar for the game 환격전 on a perfectly flat solid #00ff00 chroma-key background for background removal.

The bar is Korean-fantasy UI chrome: dark lacquer body, thin aged-gold filigree edges, cinnabar knot accents, a few small jade studs, restrained highlights. It must read as one continuous horizontal bar, not separate panels. Original to 환격전, not Diablo, not generic fantasy, no neon, no sci-fi.

Composition from left to right, all joined by the same lacquer body:
1) a left rectangular plaque with a recessed dark inner well and one thin vertical gold divider in its middle;
2) a short chain-link ornament joining the plaque to a long recessed dark channel (a shallow groove where small flames will sit later, leave it empty);
3) a central scoreboard panel about 3.6 times wider than tall, with two recessed dark rectangular number windows separated by a slim gold post, and a small knot or bell ornament rising above its top edge;
4) another long recessed dark channel mirroring the left one, joined by a chain-link ornament;
5) a right rectangular plaque of the same size as the left one, decorated with a talisman motif but with no legible characters.
Small corner plaques at both far ends. Tassel hints are allowed only if they stay inside the bar height.

The two long channels must be simple repeating patterns so they can be stretched horizontally. The number windows and plaque wells must be uniform dark surfaces or fully transparent. No text, no numbers, no icons, no flames, no coins, no characters, no gameplay, no watermark, no cast shadow, no floor plane. Background exactly flat #00ff00 with no gradient. Do not use #00ff00 inside the bar.
```

## c01 추가문

```text
Technical constraints from the same handoff: target canvas approximately 2048 x 384 pixels, or the closest supported wide canvas. Keep the bar body in a vertically centered approximately 200px high band with generous empty green padding on every side. The BOARD body aspect ratio is 3.585:1; each end plaque has approximately 1.1 times the BOARD width, and both plaques have equal width. Keep both rail channels empty, continuous and horizontally repeatable. Orthographic flat front view.
```

## c02 추가문

c01 추가문에 다음을 추가했습니다.

```text
Output requirement: deliver the raw OPAQUE RGB chroma-key source, with every background pixel solid bright green #00ff00. Do not remove the background or create an alpha channel; a separate local chroma-key step will handle that later. Ensure each end plaque is 1.1 times as wide as the central board (not smaller). Central board width 360 units, body height 100 units; each end plaque width 396 units. Keep corner ornaments compact inside body height. Use plain uniform dark lacquer rail wells with fine regular border detailing.
```

## c03 추가문

원문에 다음을 추가했습니다. 비율을 분명히 하는 과정에서 본체 높이는 109px로 지정하여 원래 약 200px 밴드 요청과 차이가 있습니다. 실제 결과 높이는 측정표를 따릅니다.

```text
Strict layout clarification, not a new art direction: use 2048x384 canvas or nearest supported canvas. Across the horizontal composition, the FIVE sections must have these approximate widths: LEFT PLAQUE 430px, LEFT RAIL 300px, CENTER BOARD 390px, RIGHT RAIL 300px, RIGHT PLAQUE 430px. Plaques MUST be wider than the center board. Main body height 109px so the center board body is 3.585:1, tiny knot may rise 35px above it. Both rail interiors must be completely empty, smooth near-black grooves; repeat detail ONLY on thin upper/lower borders, never across the dark groove where flames will be placed. No dangling tassels below the body. Very restrained filigree. End plaque ornament purely abstract with no glyph. All five parts are physically connected. Keep 80px green border space around the complete silhouette. Raw source background must be opaque solid green, RGB(0,255,0), not alpha.
```

## 배경 수정

c01/c02 초기 출력은 투명 RGBA, c03은 갈색 배경으로 반환되어 각각 imagegen으로 배경 수정 1회씩 수행했습니다. initial PNG와 수정된 source PNG를 모두 보존합니다. 편집 생성이므로 픽셀 동일성을 주장하지 않습니다.

```text
Edit this HUD asset with ONE change only: replace ALL background outside the physical HUD bar with perfectly uniform solid opaque bright green #00ff00 RGB(0,255,0). Remove stray detached speckles outside the bar. Preserve the existing lacquer-and-gold HUD artwork, geometry, size, position, dark wells, ornament details and palette. No glow outside the bar, no shadows. Do not convert green to transparency. Output a flat opaque green chroma-key source.
```

c03은 같은 취지로 갈색 glow/vignette 제거를 명시했습니다. 세 후보 모두 수정된 source에 저장소 chroma_key.py --key green --pad 10을 적용했습니다.
