# Stage 4 — 뇌고장군 우레

Runtime variant `ure`, Tower slot `floor_04_ure`, alongside Ponk and Biyeon.
The accepted AutoSprite identity has a white beard, ivory-crested helmet,
navy armor, brass trim, a red-brown waist drum and two beaters.
Neutral frontal walk is shared between lateral directions without mirroring.

Grid, source coordinates, frame selection, alpha bounds and SHA256 authority:
`godot/assets/sprites/stage4/ure/ure_assets_manifest.json`.
Nine body atlases use 4x2 / 8 frames / 384x512 cells, displayed in 132x176 units.
The shared walking-derived transform retains source motion and body scale:
scale 0.8590604026845637; target baseline (192,410).
Ring uses 4x4 / 16 frames / 512x192 cells. Lightning uses 4x4 / 16 frames /
256x512 cells. Portrait is an offline crop of accepted idle frame 0.

All textures use VRAM compression with no mipmaps. Stage 4 loading owns
incremental asset and bitmap host prewarm. No disk loading, atlas slicing,
alpha scanning or per-frame normalization occurs during drawing.

`stage4_ure_assets` owns cached bitmaps; `stage4_ure_actor_renderer` owns pose
selection and fixed baseline; `stage4_ure_fx_host` owns only stamped AutoSprite
FX inside the 760x750 field clip. Existing detached registry / field scope
retire the host at score, serve, reset, result and Tower transitions.

See [design](../stage4_ure_design.md) and
[sprite and runtime evidence](../art_candidates/stage4_ure/README.md).
