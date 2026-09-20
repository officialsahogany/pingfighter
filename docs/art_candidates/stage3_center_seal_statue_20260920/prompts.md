# ImageGen prompts

생성기: Codex built-in `image_gen.imagegen` (Gemini/FLUX 사용 안 함).

## A — sealed (`stage3_center_seal_statue_sealed_imagegen_v1.png`)

```text
Generate a centered isolated 1024x1024 transparent PNG game asset. The entire Korean Joseon folklore cat guardian seal statue must fit inside the canvas with generous empty transparent margin: visible opaque subject about 850 px tall (83–86% of canvas) and about 610 px wide (58–62%), centered at x=512 and y=512; do not crop the top red cord or bottom paws. Full frontal medallion-like bust with a compact seated body, no pedestal. Soft hand-painted watercolor/gouache 2D game art, large color masses, 2–3 value steps, subtle paper texture, clean readable silhouette. Sealed state A, warm gray-brown stone #6e665a with dark #3c3832 and light #948a72 planes, closed stone eyes with no pupils, baked curled stone tail behind the body with a tiny brass bell. Two long upright cat ears with pale inner pigment; diamond jade forehead seal plate with brass rim; above the head a red knot cord suspends a brass yeopjeon round seal disk with centered diamond hole; cinnabar dot nose; red cheek pigment marks; two whisker strokes per side; red knotted collar and small brass bell; one ivory hanji talisman strip diagonally from below the left ear across the muzzle with 2–3 cinnabar brush marks, no letters. Controlled palette brass #a67e48/#d2b070, cinnabar #b64630, hanji #dccfb1, jade #4a9780. No glow, neon, pink, lavender, Sanrio/Kuromi silhouette, Japanese mascot look, photorealism, plastic 3D, hard cel shading, text, watermark, checkerboard or colored background. Leave all four corners and the outer 7% of the canvas truly transparent.
```

## B — awakened (edit of A, `stage3_center_seal_statue_awakened_imagegen_v1.png`)

```text
Edit the supplied sealed statue image into awakened state B. Preserve the source image's exact frontal geometry, ornament locations, proportions, centered composition, and transparent canvas; this is an edit, not a redesign. Keep the same ears, jade diamond forehead plate, brass yeopjeon disk on red cord, red collar and bell, whiskers, and overall body silhouette. Recolor the stone to restrained ink-purple and charcoal plum #2e2632/#463a4a with subtle painterly planes. Replace both closed stone eyes with flat pale amber-ivory eye surfaces #e6d2a0: no pupils, no irises, no highlights, no glow. Keep the muzzle as a flat uninterrupted plane with only the small cinnabar dot nose and minimal whisker strokes; no mouth line, lips, tongue, or teeth. Remove the entire curled stone tail and tail-tip bell. Tear the hanji talisman so only a small fragment remains caught on one ear; remove the section crossing the muzzle. B must have no tail and no baked animation effects. Soft hand-painted watercolor/gouache Korean folklore 2D game art, large color masses, clean readable silhouette, genuine transparent background. No neon, pink, lavender, Sanrio/Kuromi silhouette, Japanese mascot styling, photorealism, plastic 3D, hard cel shading, text, watermark, checkerboard, or background.
```

The final B edit used the final A generation as its `referenced_image_paths` input so
the placement and decorative layers remain a paired candidate. The delivered PNGs
were normalized to a 1024×1024 fixed canvas with a shared 0.88 content scale and
centered transparent margin after generation; no Godot/runtime file was touched.
