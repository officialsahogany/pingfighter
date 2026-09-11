# A-3 생성 프롬프트

c05를 기하 참조, c04를 재질 참조로 지정한 imagegen 재생성 2회. A-3 원문을 유지하고 역할 구분 및 기하 보존 보충문을 추가했습니다. 기존 파일은 편집하지 않았습니다.

## 관제탑 원문

```text
Create one wide, single-piece top HUD bar for the game 환격전 on a perfectly flat solid #00ff00 chroma-key background for background removal.

Palette, strictly: the entire bar body, both plaques, the central panel and all recessed channels are near-black dark lacquer (deep blackish brown, like aged black lacquerware). Aged gold appears only as thin filigree borders, dividers, posts and corner ornaments. Cinnabar red appears only on knotted cords and small knot ornaments at the joints, never as a panel or body color. A few small jade studs. No red panels, no red bar body, no light wood.

Style: Korean maedeup knot tradition, restrained, elegant. One continuous horizontal bar of a single constant height H. Original to 환격전, no dragons, no Chinese palace motifs, no Diablo, no neon.

Strict proportions on the bar body:
- Constant height H from end to end. Nothing hangs below the bottom edge.
- Central scoreboard panel: height H, width 3.6 H, two recessed uniform dark number windows each about 38 percent of the panel width, separated by a slim gold post.
- A small bell-and-knot ornament may rise above the panel top edge by at most 0.15 H. Nothing else rises above the bar.
- Left and right plaques: each 1.1 times the panel width, height H. Left plaque: recessed uniform dark well with one thin vertical gold divider at center. Right plaque: abstract gold talisman line motif, no legible characters.
- Between each plaque and the panel: a long recessed dark channel at least 0.5 H tall with a uniform dark lacquer interior and only a thin gold filigree border; the interior stays empty for flames drawn later. Red knotted cord and gold chain-ring joints connect channel to plaque and to panel, staying inside height H.
- The channels are simple repeating patterns that can be stretched horizontally.

No text, no numbers, no icons, no flames, no coins, no characters, no gameplay, no watermark, no cast shadow, no floor plane. Generous empty margin around the bar. Background exactly flat #00ff00 with no gradient. Do not use #00ff00 inside the bar.
```

## c06 보충문

```text
Reference roles: image1 is the GEOMETRY authority (c05); image2 is MATERIAL/PALETTE reference only (c04). Regenerate image1 with its exact same canvas, bar bounds, five section widths, constant body height, tiny nearly flush top knot, broad empty channels and number windows. Do NOT copy image2 proportions or large top ornament. Change every RED LACQUER BODY SURFACE in image1 to near-black brown #1a1410 to #2a1c14, including thin outer body strips, plaque side caps and scoreboard backing. Red remains ONLY in the small knotted cords, total under5% of the visible bar pixels. Gold only on thin borders/dividers. Interiors should have uniform near-black mean brightness below45/255, no patterns or highlights. The existing3.35:1 center body geometry is explicitly accepted; do not widen it. Preserve the green opaque background, source size2172x724 and generous margins. This is a palette-only regeneration of image1.
```

## c07 보충문

```text
Reference roles: image1 is the GEOMETRY authority (c05); image2 is MATERIAL/PALETTE reference only (c04). Regenerate image1 with its exact same canvas, bar bounds, five section widths, constant body height, tiny nearly flush top knot, broad empty channels and number windows. Do NOT copy image2 proportions or large top ornament. Change every RED LACQUER BODY SURFACE in image1 to near-black brown #1a1410 to #2a1c14, including thin outer body strips, plaque side caps and scoreboard backing. Red remains ONLY in the small knotted cords, total under5% of the visible bar pixels. Gold only on thin borders/dividers. Interiors should have uniform near-black mean brightness below45/255, no patterns or highlights. The existing3.35:1 center body geometry is explicitly accepted; do not widen it. Preserve the green opaque background, source size2172x724 and generous margins. This is a palette-only regeneration of image1.
For this second candidate, emphasize c04's aged black-brown lacquer material and muted aged-brass border finish. Keep the geometry of image1 strictly fixed. Make the empty recesses uniformly #1a1410, without wood grain. Keep saturated red strictly inside the tied cord shapes, not gem mount rims or any plaque/board surface. Keep exactly the same small ornament layout and no additional decoration.
```
