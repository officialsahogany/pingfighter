# Stage 4 — 청풍검객 비연

Runtime variant `biyeon`, added alongside Ponk. The accepted AutoSprite identity
has short silver hair, jade hanbok, ivory scarf, dark trousers/boots and a straight
sword in the right hand. Frontal neutral walk is shared between lateral directions;
body art is never mirrored. The separate dash/attack/cast/result buffers preserve
the walking sheet's body scale and baseline.

The authoritative per-asset grids, source coordinates, frame selection, alpha
bounds and SHA256 values live in
`godot/assets/sprites/stage4/biyeon/biyeon_assets_manifest.json`.
Nine body atlases use 4x2 / 8 frames / 384x512 cells, drawn into 132x176 game units.
Wind and blade use their own declared 4x4 / 16-frame grids. Assets are imported
with VRAM compression and prepared during Stage 4 loading. No runtime atlas
slicing, image scanning or body rescaling occurs in a hot path.

`stage4_biyeon_assets` owns bitmap caches, `stage4_biyeon_actor_renderer` chooses
poses, and `stage4_biyeon_fx_host` draws only the accepted FX bitmaps in the
760x750 field clip. The existing detached-host registry owns cleanup at score,
serve, reset, result and Tower map transitions.

See [design](../stage4_biyeon_design.md) and
[accepted frames and Vulkan evidence](../art_candidates/stage4_biyeon/README.md).
