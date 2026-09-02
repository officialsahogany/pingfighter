# Feedback20 DG campfire ignition Vulkan evidence

These captures were produced on 2026-09-02 through the production
`TowerCampfirePresentationState` ignition clock and
`TowerAscentFlowRenderer._draw_campfire_presentation()` at 760x750. The run
used Godot 4.6.2 Forward Mobile Vulkan on an NVIDIA GeForce RTX 5070.

- `01_gather_last_frame.png` is the final sampled gather frame at 0.716667s.
- `02_bloom_first_frame.png` is the next 60 Hz frame, at 0.733333s.
- `03_gather_bloom_half_overlay.png` is a 50/50 pixel overlay of those frames.

The renderer receipt reported one shared gather/bloom anchor at
`(380.000, 301.857)`. All three gather wisps were within `0.007px` of that
anchor, below the `2.000px` acceptance limit. The replaced legacy endpoint was
the fire-rect center `(380.000, 318.000)`, `16.143px` below the retained flame
anchor. The two stage captures differ at 1,965 pixels with an RGBA delta-sum
threshold of 8, so the bloom-first image is not a duplicate gather frame.

SHA-256:

- `01_gather_last_frame.png`: `cad5a5037e6a1245a594ada4d8b3952a4fe430f4a9f7f34f83b38b684b343f14`
- `02_bloom_first_frame.png`: `8a029f17f7eae3776fa798c2aba9cde69d9c83d792b404ce83a905320a14eb05`
- `03_gather_bloom_half_overlay.png`: `9cb8fbee1e3c171e074b4c72b937a2196578b17102fbaf9fd89df75b4a320666`
