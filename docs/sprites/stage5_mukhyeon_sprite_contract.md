# Mukhyeon body and bitmap contract

Identity: silver topknot, screen-left tassel and two-finger sign, screen-right
bronze hand mirror, black/violet hanbok and ivory sash. Neutral frontal walking
uses separate left/right buffers from one source; no body flip.

All body buffers use (cols=4, rows=2, frames=8), cell 384x512 and draw canvas
132x176. A single walking-derived scale 0.9078014184397163 and fixed
source anchor (256, walking baseline) map to (192,410). Never normalize each
frame separately. Attack, cast, dash and result motions clamp; idle/walk/stun
loop. Cast uses the accepted AutoSprite attack source in its own buffer:
the provider ran out of credits before a separate cast could be generated.

Portal: (4,4,16), cell 256x256, runtime 96x112. Collision uses the central
mirror glass with half-size (20,28), grown by ball radius. Shard: (4,4,16),
cell 128x256, runtime 36x66, half-size (14,24). Bitmap frames advance at
16 fps with normal alpha. The full 760x750 field host clips their canvas.
Portrait: (1,1,1), 256x256, cropped from idle frame 0.

All source atlas records are explicit provider metadata, preserved under
`docs/art_candidates/stage5_mukhyeon/source`. Offline extraction only removes
alpha below 32, uses fixed transforms and monotonic frame selections, and
exports VRAM-compressed textures without mipmaps. Runtime performs no image
scan, atlas slicing, alpha repair or body scaling calculation.
Source asset/job IDs, source hashes and output grids live in the manifests.
All-cell previews are in the candidate's `qa` directory.
