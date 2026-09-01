# Feedback 18 BE-1 Taiji Elder Vulkan evidence

The two PNGs are 2020x1246 real-window captures from the production
`MainScene` question-node route. They use Forward Mobile over Vulkan and the
real input path through `MainScene._unhandled_input`.

## Before

- `before_ui009_dialogue_revealed_2020x1246.png`
- SHA-256: `5df43dd9030f1999d1e434d11bddf02e7c87b76f378174c817653df86a00f4b0`
- Production retained the former photoreal Taiji Elder scene while the landed
  UI-009 nameplate content window was active.
- The dedicated script reached its four captures and `ok` marker. Its wrapper
  was RED only because the user's main worktree simultaneously contained
  unrelated Lingpet compile WIP; this image is visual comparison evidence, not
  a GREEN wrapper receipt.

## After with UI-009 absorbed

- `after_c01_ui009_dialogue_revealed_2020x1246.png`
- SHA-256: `c04eb36fc7ec3b6ee740a01fdcd5bd77541dfd0febf4d246e1daaa4f44dae738`
- The BE-1 worktree used the approved C01 runtime bytes plus the exact dialogue
  hunks from landed UI-009 commit `17deebb8120f53f3640fc17c20d719a20fbb060d`.
- The temporary UI-009 compatibility hunks were removed after capture; they are
  upstream landing context and are not part of the BE-1 commit.
- Wrapper result: GREEN, four captures plus one black-arrival control,
  `taiji_asset_geometry=(1696, 954)`, `bitmap_draw_count=54`, and final `ok`.

Visual review confirms that the approved cel-shaded elder retains the Taiji
halo, staff, chest medallion, left-side silhouette, and center/right landscape
negative space. The UI-009 nameplate text, dialogue text, panel, and advance
marker remain inside their chrome, with no new art/UI collision or crop seam.
