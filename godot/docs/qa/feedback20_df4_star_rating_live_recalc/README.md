# Feedback 20 DF-4 Guardian live star-rating evidence

`guardian_quality_score` and `guardian_star_rating` are a persisted cache of the
current Guardian profile. `guardian_price_gold` remains the immutable price
recorded when the offer was generated.

## Recalculation routes

- Spring/absorption enhancement: `lingpet_guardian_enhance_flow_coordinator.gd`
  sends every accepted active/passive rank, second-slot fusion/unlock, mobility,
  defense, gauge, and duration card through
  `lingpet_guardian_run_context_coordinator.handle_enhancement_gain`.
- Second-slot resolution: the production unlock reconciler installs the final
  loadout, then `lingpet_current_loadout_applier.gd` synchronizes that profile
  and records the recalculated cache.
- Guardian replacement and finalized individuality stats: the Spring commit
  installs `guardian_stat_roll`, final loadout, reward rolls, and vitality before
  the normal current-loadout sync records the current-profile formula result.
- Regular hatch, item egg, save restore, and F7 debug grant/loadout changes all
  converge on the same current-loadout/profile sync.
- TAB owner publication calls current-profile sync immediately before publishing
  the score/star fields. Spring comparison and replacement/new-Guardian cards
  call the same cache owner from
  `lingpet_overflow_guardian_snapshot_builder.gd` before building display data.
- Each refresh calls `compute_from_profile`. It writes only score and star when
  they differ; it neither derives nor assigns `guardian_price_gold`.

## Vulkan captures

- `guardian_star_before_tab.png`: the same Guardian at active Lv.1/passive Lv.1.
- `guardian_star_after_tab.png`: after second-slot fusion and active/passive Lv.3.

Both frames use the production TAB presenter at 1264x964. The focused smoke
seals the two ratings against the common formula, all three display surfaces,
and the unchanged 830-gold creation price.

## Seal results

- Final GREEN: `LV1=2 FUSION=3 LV3=4 SURFACES=TAB+SPRING+COMPARE
  PRICE=830_FIXED LAZY=RECALCULATED`.
- Reverse-copy RED: bypassing the recorded-rating recalculation in
  `recalculate_guardian_rating` left the cache at `2 stars / 0.360000` after
  growth while `compute_from_profile` required `4 stars / 0.721000`.
- Existing boundary, 5,000-sample floor distribution, price examples, and RNG
  lane/global isolation remain sealed by
  `feedback20_df_guardian_vitality_spring_options_smoke.gd`.
