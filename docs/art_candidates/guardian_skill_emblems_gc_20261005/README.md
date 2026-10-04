# Guardian skill emblems: GC + R candidate

- Base: `e3e5d1754b1102430ca99f4f9f0e2d661643fe5c`.
- Branch: `codex/guardian-skill-emblems-runtime-20261005`.
- Status: **landed 2026-10-05** with the guardian next-skill gauge (Claude landing). The user accepted the GC milk shot v2; the horn v2 stays pending until the GD v3 redraw is accepted.
- Accepted sources: GB `e60e45e20ee03f81af54ec1f42db43493ca536d2`; its 23 accepted symbols (including two reused boss symbols) and navy plate stay byte-identical.
- Main checkout, Claude gauge files, skill catalog and boss assets are unchanged.

## Asset count clarification

The brief says both “25 skill IDs, including two reused boss assets” and “26 new PNGs”.
Those counts conflict. The active runtime set is **24 new PNGs = one plate + 23 new symbols**, plus two existing boss paths, representing 26 textures total.
No duplicate boss files or retired v1 assets were added to the runtime folder. Both replaced v1s remain in this candidate's `reference/` and the preserved GB branch. The optional count clarification was raised before implementation; the explicit ID/no-copy contract governs this candidate.

## Runtime contract

`res://scripts/lingpet/guardian_skill_emblem_catalog.gd` exposes metadata and cached-only peek methods.
Its GDScript manifest does not read JSON at draw time.
Common `battle_boot_resource_prewarm_controller` step 11 prepares the navy plate and all 25 symbols after the selected boss's symbols. Each guardian call materializes at most one texture, using threaded imported loading without synchronous/raw fallback.
Unknown IDs never schedule work. Imported lossless mipmapped textures are privately wrapped in `CanvasTexture` with `LINEAR_WITH_MIPMAPS`.

The smoke enumerates production launch IDs, including disabled pets; excludes the saddle interaction permit; checks cold nulls, read-only misses, all imports, source hashes/dimensions/real alpha bounds, reuse paths, acceptance flags, cache identity and reverse/repeat routes.
The Vulkan tool renders the catalog at 35x46 and 70x92 plate sizes and compares each symbol with a plate-only frame. It does not claim merged Claude gauge QA.

## GC review

See [SELF_REVIEW.md](SELF_REVIEW.md), `manifest.json`, `metrics.tsv` and ten boards in `review/`.
Generated originals are preserved byte-for-byte. Imagegen authored all pixels; processing only cleans alpha, sizes, centers and builds comparison boards.
`build_gc.py` records its preserved GB input tree explicitly. It is an evidence rebuild helper, not runtime code.

Full terminal outputs, import receipts, RED counterproof, budget measurements and commit SHA are recorded in `D:/tmp/guardian_skill_emblems_20261004/GATE_GC_R_RESULT.md`.
