# NPC dialogue chrome v2 generation prompts

## panel_raw_04.png (selected panel source)

```text
Change ONLY the ink-wash landscape painted INSIDE the RIGHT side of this isolated scroll. Darken the blue-grey mountain/pine/mist paint by approximately 55 percent, so its brightest blue-grey paint is no brighter than RGB #303946 (luminance <=55/255). Preserve subtle recognizable mountains, pine branches and mist. The little crimson plum branch and its fine gold stem must remain untouched. Keep the entire left cap, round gold medallion, left tassel, central straight stretch strip, all frame pixels, right cloud ornament, right tassel, body size, shape, alignment and flat magenta backdrop EXACTLY the same. No resizing, no reframing, no new texture. Only darken the right interior landscape. All rail y coordinates and the flat center must remain unchanged. NO words, no nameplate, no icon.
```

Generator: built-in `image_gen`; use case `ui-mockup` / `precise-object-edit`. No FLUX or API fallback.

Image references are style inputs only, except the numbered panel edits which modify the immediately preceding isolated panel. All source outputs are retained. Candidate processing is limited to canonical chroma key, enclosed key-hole cleanup, transparent padding, uniform resize, and two x cuts; no procedural ornament painting.

## panel_raw_01.png

```text
Game UI asset, Korean mythic-wuxia visual novel dialogue box, wide horizontal
"unrolled black lacquer scroll" panel, transparent-ready: single object
centered on a perfectly flat solid pure magenta #FF00FF background, no other
background, no text, no characters, no scenery outside the panel.
Body: very dark black lacquer (#0b0d12 to #151a24) with a barely visible
dark-on-dark geometric lattice pattern. LEFT 60% of the interior is plain dark
lacquer with nothing painted (text area). RIGHT 40% of the interior fades in a
monochrome ink-wash landscape (distant mountain ridges, pine trees, mist) in
desaturated blue-grey, low contrast, plus a small crimson plum blossom branch
in the bottom-right corner. Frame: thin aged-gold filigree metal edging
(#c9a04e with #f2d98a highlights), the top edge dips once in a cloud-cut wave
toward the right third, both ends curl like scroll ends, bottom edge nearly
straight. Auspicious cloud motifs in gold-lined dark relief overlap the frame
at the bottom-left and top-right corners. TOP-LEFT: a large round gold
medallion with an eight-petal lotus/baosanghua pattern and dark lacquer center,
diameter about 1.3x the panel height, centered near the top-left corner so
more than half of it rises above the panel; from its lower rim a gold ring
hanger with a long crimson silk tassel (#b8322c) hangs below the panel. A
smaller gold hanger with a crimson tassel hangs from the right end.
IMPORTANT: the middle 12% of the panel width must be a plain straight
stretch zone: perfectly straight parallel top and bottom gold rails, no
ornaments, no pattern change, no landscape, no clouds there. Bottom-right
interior keeps an empty socket area for a separate advance marker. Clean
vector-like 2D game UI rendering, crisp edges, no photo, no watermark,
no drop shadow outside the object, aspect about 3.6:1 including the medallion
and tassels.

Use the supplied image only as visual style reference for the scroll, black/gold relief and red accents. Generate the ISOLATED PANEL ONLY, remove the speaker ribbon entirely (separate asset later), remove the diamond continue icon entirely (separate asset later), remove ALL TEXT and the man and forest. Keep delicate detailed gold relief from reference. Pure flat magenta background, generous space beyond entire tassels. In the center stretch area rails must be exactly horizontal with constant colors across x: industrial 3-slice game texture, NO varying texture or filigree within x 43%-57%. The wave begins to the RIGHT of this zone. Whole scroll is the only object.
```

## panel_raw_02.png

```text
Edit ONLY the isolated scroll panel supplied. Preserve elegant black/gold/crimson Korean scroll relief, corners, no text, no nameplate, no marker, flat pure #FF00FF backdrop.
Critical engineering correction: Make a continuous straight PLAIN DARK CENTRAL STRETCH ZONE from 33% to 61% of body width. Top and bottom rails are exactly horizontal, parallel, perfectly constant thickness and color across this entire central zone. Interior there is a single uniform #0b0d12 color, absolutely no lattice, landscape, clouds, scratches, reflections, shading gradient or surface variation in that zone. Do not show vertical boundary lines. Smooth transition into dark caps outside zone.
Darken ALL lattice elsewhere until almost imperceptible (less than 8% contrast); rightmost landscape only at 65-96% body width, blue-grey and dim (no more than 18% brighter than black field), keep red blossom small at far right and an empty black marker socket bottom right. Keep the top right wave beyond 65%.
Enlarge the round left medallion to diameter 1.3 times the lacquer BODY height, more than half above the body's top edge, keep it wholly inside canvas and inset near the left cap. Keep left tassel below body but its silk length half body height; small right tassel. Generous flat magenta margin all around, even outside large medallion. Canvas may grow upward; no cropping. Do not enlarge the body height. Preserve detailed gold lotus, fine craftsmanship, no thick outline, no text.
```

## nameplate_raw_01.png

```text
Game UI asset, Korean mythic-wuxia visual novel speaker nameplate, single
object on a perfectly flat pure magenta #FF00FF background, no text. A
horizontal crimson lacquer ribbon banner: deep red to near-black lacquer
gradient (#8e1f24 to #3a0d10) with very faint gold filigree veins, thin
aged-gold (#c9a04e) metal edging. Wide on the left, tapering to a blade-like
point on the right; the left end has a concave curve as if it tucks against a
round medallion. The interior is a flat, dark, unobstructed rectangular text
window spanning most of the width. Clean 2D game UI rendering, crisp edges,
aspect about 4:1.
Visual reference: the separate speaker ribbon from provided mockup, but WITHOUT its Korean letters. Create ONLY the separate ribbon, no medallion, no scroll panel, no characters, no tassels. Long horizontal dark rectangular interior can fit fourteen Korean glyphs later, subtle dark crimson lacquer, aged gold tiny filigree hugs outer edges. Large blank flat rectangular text window. Pure flat magenta background with generous empty margin.
```

## marker_raw_01.png

```text
Game UI asset, small "continue" indicator, single object centered on a
perfectly flat pure magenta #FF00FF background, square canvas, no text. A
thin aged-gold (#c9a04e, highlights #f2d98a) diamond-shaped metal frame
(square rotated 45 degrees) with a small engraved gold double downward chevron
inside, and a short crimson silk tassel (#b8322c) hanging from the bottom
point. Clean 2D game UI rendering, crisp edges, no glow, no shadow.
A single icon isolated, entire object including tassel centered in square. Diamond is a true square rotated 45 degrees with thin refined aged gold dimensional metal and dark black lacquer inside so center has NO magenta hole. Short tassel only about 20 percent of diamond height. No surrounding panel, no other items. Square canvas with lots of pure magenta clearance all four sides.
```

## panel_raw_03.png

```text
Precise local edit of this isolated game scroll panel. Keep 90% of the existing pixels/design, black and fine gold craftsmanship, right landscape, curls, magenta background, and the perfectly straight central stretch rails. Three corrections:
1. Enlarge ONLY the round lotus medallion, not the left cap cloud. Its circular outer diameter MUST be 420 px when the lacquer main body between the central gold rails is 320 px tall. Currently medallion is too small (260 px). Increase the canvas upward to fit it. Move its center upward so 60% of the circle is above the panel's upper rail. Keep whole circle and tassel within image. Near the left cap. It must read as a large ornate gold disk rising above the scroll, with a black interior and EIGHT lotus petals. Do not expand the body height or width. Keep it a perfect circle.
2. Remove the small ROUND GOLD RING at the lower right corner of the panel completely, replace ring with flat plain dark lacquer interior. This is the socket for a separate diamond icon, so NO baked ring or diamond, just a dark empty corner inside the panel.
3. Across the wide central horizontal stretch zone the entire vertical column profile must be IDENTICAL from left to right, like a true repeatable 3-slice texture. Exactly horizontal parallel gold rails at identical y, same thickness/highlight, flat #0b0d12 in between, pure #FF00FF above and below. No perspective, grain, gradient, shadow, texture, varying pattern, vertical seam line. The background is pure magenta ONLY outside the object.
Preserve everything else, including the small right tassel. No words, no names, no title ribbon. Generous magenta margins.
```
