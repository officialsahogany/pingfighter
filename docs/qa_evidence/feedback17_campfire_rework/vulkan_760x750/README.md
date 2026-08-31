# Feedback 17 campfire C01 production Vulkan evidence

These captures were produced on 2026-09-01 by the real production Tower flow
and renderer at 760x750 with Godot 4.6.2 Forward Mobile Vulkan on an NVIDIA
GeForce RTX 5070. They are not candidate review composites.

- `campfire_dormant.png`: approved background and unlit hearth before input.
- `campfire_ignition_gather.png`: three modular cyan, violet, and jade wisps
  converging through the production ignition tween.
- `campfire_loop.png`: approved five-color flame atlas in its fixed 4x4,
  16-frame loop stage.

The visual QA seal reported 3,424 changed pixels from dormant to gather, 7,909
from gather to loop, a maximum background-anchor delta of 4, and no changed
pixels outside the retained monologue/menu target regions. The wrapper ended
with `feedback15_l_campfire_npc_visual_qa: ok`.
