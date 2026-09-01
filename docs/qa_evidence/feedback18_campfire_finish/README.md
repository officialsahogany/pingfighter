# Feedback18 campfire finish Vulkan evidence

Captured at 760x750 through real-window Vulkan wrappers in the isolated BA
candidate worktree.

- `vulkan_760x750/ba1_tower_campfire_anchor.png`: production
  `TowerAscentFlowRenderer`; flame bottom `301.857`, measured rim band
  `299.074..304.641`, lower-log boundary `319.484`.
- `vulkan_760x750/ba2_tower_campfire_loop_00_04_08_12.png`: four production
  Vulkan crops proving that promoted frames 0/4/8/12 animate through the
  imported `res://` texture path; the minimum consecutive-crop delta was
  `3918` pixels.
- `vulkan_760x750/ba3_before_use.png`: active-item control frame.
- `vulkan_760x750/ba3_after_use_visible.png`: production controller/facade/
  effect-renderer route after use; `1228` changed pixels in the campfire ROI.
- `vulkan_760x750/ba3_after_lifecycle_clear.png`: same ROI after lifecycle
  cleanup; `0` pixels differ from the control.

The BA-2 regenerated AutoSprite sheet was approved on 2026-09-01 and promoted
to the production asset path. The candidate bundle under
`docs/art_candidates/feedback18_campfire_finish/` remains as LFS-backed
provenance, not as a runtime or CI dependency.
