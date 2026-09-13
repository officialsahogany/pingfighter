# S11 exact terminal evidence

Final BelowNormal runs; raw wrapper logs and baseline comparison are in `validation_logs.zip`.

## baseline / Ember 0 / positive / tower_ascent_run_save_fanout

Wrapper exit: `1`. Log: `baseline_0_tower_ascent_run_save_fanout.log`.

```text
S3_CHECKS assertions=1631 failures=["production arrival rest", "campfire_ignite snapshot exports expected=1 actual=0", "campfire_ignite requests expected=1 actual=0", "campfire_ignite one durable generation", "rest:rest snapshot exports expected=1 actual=0", "rest:rest requests expected=1 actual=0", "rest:rest complete post-action payload on disk", "rest:rest one durable generation", "rest effect arms next-battle gauge", "rest_resolution_duplicate snapshot exports expected=0 actual=1", "rest_resolution_duplicate requests expected=0 actual=1", "rest_resolution_duplicate bytes generation mtime unchanged", "rest receipt occurs once", "production arrival rest", "campfire_ignite snapshot exports expected=1 actual=0", "campfire_ignite requests expected=1 actual=0", "campfire_ignite one durable generation", "rest:cook_banana snapshot exports expected=1 actual=0", "rest:cook_banana requests expected=1 actual=0", "rest:cook_banana complete post-action payload on disk", "rest:cook_banana one durable generation", "banana effect consumes the owned banana", "banana effect grants exactly Lv1 Banana Master", "rest_resolution_duplicate snapshot exports expected=0 actual=1", "rest_resolution_duplicate requests expected=0 actual=1", "rest_resolution_duplicate bytes generation mtime unchanged", "rest receipt occurs once", "production arrival rest", "campfire_ignite snapshot exports expected=1 actual=0", "campfire_ignite requests expected=1 actual=0", "campfire_ignite one durable generation", "rest:take_campfire snapshot exports expected=1 actual=0", "rest:take_campfire requests expected=1 actual=0", "rest:take_campfire complete post-action payload on disk", "rest:take_campfire one durable generation", "campfire effect grants the real item", "rest_resolution_duplicate snapshot exports expected=0 actual=1", "rest_resolution_duplicate requests expected=0 actual=1", "rest_resolution_duplicate bytes generation mtime unchanged", "rest receipt occurs once"]
Smoke summary: PASS=0 FAIL=1 TOTAL=1
ERROR: production arrival rest
ERROR: campfire_ignite snapshot exports expected=1 actual=0
ERROR: campfire_ignite requests expected=1 actual=0
ERROR: campfire_ignite one durable generation
ERROR: rest:rest snapshot exports expected=1 actual=0
ERROR: rest:rest requests expected=1 actual=0
ERROR: rest:rest complete post-action payload on disk
ERROR: rest:rest one durable generation
ERROR: rest effect arms next-battle gauge
ERROR: rest_resolution_duplicate snapshot exports expected=0 actual=1
ERROR: rest_resolution_duplicate requests expected=0 actual=1
ERROR: rest_resolution_duplicate bytes generation mtime unchanged
ERROR: rest receipt occurs once
ERROR: production arrival rest
ERROR: campfire_ignite snapshot exports expected=1 actual=0
ERROR: campfire_ignite requests expected=1 actual=0
ERROR: campfire_ignite one durable generation
ERROR: rest:cook_banana snapshot exports expected=1 actual=0
ERROR: rest:cook_banana requests expected=1 actual=0
ERROR: rest:cook_banana complete post-action payload on disk
ERROR: rest:cook_banana one durable generation
ERROR: banana effect consumes the owned banana
ERROR: banana effect grants exactly Lv1 Banana Master
ERROR: rest_resolution_duplicate snapshot exports expected=0 actual=1
ERROR: rest_resolution_duplicate requests expected=0 actual=1
ERROR: rest_resolution_duplicate bytes generation mtime unchanged
ERROR: rest receipt occurs once
ERROR: production arrival rest
ERROR: campfire_ignite snapshot exports expected=1 actual=0
ERROR: campfire_ignite requests expected=1 actual=0
ERROR: campfire_ignite one durable generation
ERROR: rest:take_campfire snapshot exports expected=1 actual=0
ERROR: rest:take_campfire requests expected=1 actual=0
ERROR: rest:take_campfire complete post-action payload on disk
ERROR: rest:take_campfire one durable generation
ERROR: campfire effect grants the real item
ERROR: rest_resolution_duplicate snapshot exports expected=0 actual=1
ERROR: rest_resolution_duplicate requests expected=0 actual=1
ERROR: rest_resolution_duplicate bytes generation mtime unchanged
ERROR: rest receipt occurs once
```

## baseline / Ember 0 / positive / tower_route_resume_serve

Wrapper exit: `1`. Log: `baseline_0_tower_route_resume_serve.log`.

```text
S9_CHILD_CHECKS mode=normal assertions=21 failures=[]
S9_CHILD_EXIT mode=normal pid=47012 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_29840_1865781/project/s9_normal.log
S9_CHILD_CHECKS mode=resume assertions=18 failures=[]
S9_CHILD_EXIT mode=resume pid=4000 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_29840_1865781/project/s9_resume.log
S9_SUPERVISOR assertions=18 failures=["no engine errors: normal"] ember=0 reverse=
Smoke summary: PASS=0 FAIL=1 TOTAL=1
ERROR: Ogg Vorbis decoding failed. Check that your data is a valid Ogg Vorbis audio stream.
```

## baseline / Ember 0 / positive / tower_route_resume_checkpoint

Wrapper exit: `0`. Log: `baseline_0_tower_route_resume_checkpoint.log`.

```text
S9_CHILD_CHECKS mode=checkpoint_write assertions=23 failures=[]
S9_CHILD_EXIT mode=checkpoint_write pid=18896 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_37536_2060304/project/s9_checkpoint_write.log
S9_CHILD_CHECKS mode=checkpoint_read assertions=22 failures=[]
S9_CHILD_EXIT mode=checkpoint_read pid=51512 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_37536_2060304/project/s9_checkpoint_read.log
S9_SUPERVISOR assertions=18 failures=[] ember=0 reverse=
tower_route_resume_checkpoint_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## baseline / Ember 1 / positive / tower_ascent_run_save_fanout

Wrapper exit: `1`. Log: `baseline_1_tower_ascent_run_save_fanout.log`.

```text
S3_CHECKS assertions=1644 failures=["production arrival rest", "campfire_ignite snapshot exports expected=1 actual=0", "campfire_ignite requests expected=1 actual=0", "campfire_ignite one durable generation", "rest:rest snapshot exports expected=1 actual=0", "rest:rest requests expected=1 actual=0", "rest:rest complete post-action payload on disk", "rest:rest one durable generation", "rest effect arms next-battle gauge", "rest_resolution_duplicate snapshot exports expected=0 actual=1", "rest_resolution_duplicate requests expected=0 actual=1", "rest_resolution_duplicate bytes generation mtime unchanged", "rest receipt occurs once", "rest economy occurs once", "production arrival rest", "campfire_ignite snapshot exports expected=1 actual=0", "campfire_ignite requests expected=1 actual=0", "campfire_ignite one durable generation", "rest:cook_banana snapshot exports expected=1 actual=0", "rest:cook_banana requests expected=1 actual=0", "rest:cook_banana complete post-action payload on disk", "rest:cook_banana one durable generation", "banana effect consumes the owned banana", "banana effect grants exactly Lv1 Banana Master", "rest_resolution_duplicate snapshot exports expected=0 actual=1", "rest_resolution_duplicate requests expected=0 actual=1", "rest_resolution_duplicate bytes generation mtime unchanged", "rest receipt occurs once", "production arrival rest", "campfire_ignite snapshot exports expected=1 actual=0", "campfire_ignite requests expected=1 actual=0", "campfire_ignite one durable generation", "rest:take_campfire snapshot exports expected=1 actual=0", "rest:take_campfire requests expected=1 actual=0", "rest:take_campfire complete post-action payload on disk", "rest:take_campfire one durable generation", "campfire effect grants the real item", "rest_resolution_duplicate snapshot exports expected=0 actual=1", "rest_resolution_duplicate requests expected=0 actual=1", "rest_resolution_duplicate bytes generation mtime unchanged", "rest receipt occurs once"]
Smoke summary: PASS=0 FAIL=1 TOTAL=1
ERROR: production arrival rest
ERROR: campfire_ignite snapshot exports expected=1 actual=0
ERROR: campfire_ignite requests expected=1 actual=0
ERROR: campfire_ignite one durable generation
ERROR: rest:rest snapshot exports expected=1 actual=0
ERROR: rest:rest requests expected=1 actual=0
ERROR: rest:rest complete post-action payload on disk
ERROR: rest:rest one durable generation
ERROR: rest effect arms next-battle gauge
ERROR: rest_resolution_duplicate snapshot exports expected=0 actual=1
ERROR: rest_resolution_duplicate requests expected=0 actual=1
ERROR: rest_resolution_duplicate bytes generation mtime unchanged
ERROR: rest receipt occurs once
ERROR: rest economy occurs once
ERROR: production arrival rest
ERROR: campfire_ignite snapshot exports expected=1 actual=0
ERROR: campfire_ignite requests expected=1 actual=0
ERROR: campfire_ignite one durable generation
ERROR: rest:cook_banana snapshot exports expected=1 actual=0
ERROR: rest:cook_banana requests expected=1 actual=0
ERROR: rest:cook_banana complete post-action payload on disk
ERROR: rest:cook_banana one durable generation
ERROR: banana effect consumes the owned banana
ERROR: banana effect grants exactly Lv1 Banana Master
ERROR: rest_resolution_duplicate snapshot exports expected=0 actual=1
ERROR: rest_resolution_duplicate requests expected=0 actual=1
ERROR: rest_resolution_duplicate bytes generation mtime unchanged
ERROR: rest receipt occurs once
ERROR: production arrival rest
ERROR: campfire_ignite snapshot exports expected=1 actual=0
ERROR: campfire_ignite requests expected=1 actual=0
ERROR: campfire_ignite one durable generation
ERROR: rest:take_campfire snapshot exports expected=1 actual=0
ERROR: rest:take_campfire requests expected=1 actual=0
ERROR: rest:take_campfire complete post-action payload on disk
ERROR: rest:take_campfire one durable generation
ERROR: campfire effect grants the real item
ERROR: rest_resolution_duplicate snapshot exports expected=0 actual=1
ERROR: rest_resolution_duplicate requests expected=0 actual=1
ERROR: rest_resolution_duplicate bytes generation mtime unchanged
ERROR: rest receipt occurs once
```

## baseline / Ember 1 / positive / tower_route_resume_serve

Wrapper exit: `0`. Log: `baseline_1_tower_route_resume_serve.log`.

```text
S9_CHILD_CHECKS mode=normal assertions=21 failures=[]
S9_CHILD_EXIT mode=normal pid=35712 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_50576_1606433/project/s9_normal.log
S9_CHILD_CHECKS mode=resume assertions=18 failures=[]
S9_CHILD_EXIT mode=resume pid=19252 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_50576_1606433/project/s9_resume.log
S9_SUPERVISOR assertions=18 failures=[] ember=1 reverse=
tower_route_resume_serve_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## baseline / Ember 1 / positive / tower_route_resume_checkpoint

Wrapper exit: `0`. Log: `baseline_1_tower_route_resume_checkpoint.log`.

```text
S9_CHILD_CHECKS mode=checkpoint_write assertions=23 failures=[]
S9_CHILD_EXIT mode=checkpoint_write pid=50124 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_42344_2062766/project/s9_checkpoint_write.log
S9_CHILD_CHECKS mode=checkpoint_read assertions=22 failures=[]
S9_CHILD_EXIT mode=checkpoint_read pid=50396 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_42344_2062766/project/s9_checkpoint_read.log
S9_SUPERVISOR assertions=18 failures=[] ember=1 reverse=
tower_route_resume_checkpoint_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_focused_endings / Ember 0 / positive / tower_ascent_run_save_fanout

Wrapper exit: `0`. Log: `final_focused_s3_0_endings.log`.

```text
S3_CHECKS assertions=138 failures=[]
tower_ascent_run_save_fanout_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_focused_ending_choices / Ember 0 / positive / tower_ascent_run_save_fanout

Wrapper exit: `0`. Log: `final_focused_s3_0_ending_choices.log`.

```text
S3_CHECKS assertions=90 failures=[]
tower_ascent_run_save_fanout_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_focused_combat_event / Ember 0 / positive / tower_ascent_run_save_fanout

Wrapper exit: `0`. Log: `final_focused_s3_0_combat_event.log`.

```text
S3_CHECKS assertions=251 failures=[]
tower_ascent_run_save_fanout_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_focused_endings / Ember 1 / positive / tower_ascent_run_save_fanout

Wrapper exit: `0`. Log: `final_focused_s3_1_endings.log`.

```text
S3_CHECKS assertions=138 failures=[]
tower_ascent_run_save_fanout_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_focused_ending_choices / Ember 1 / positive / tower_ascent_run_save_fanout

Wrapper exit: `0`. Log: `final_focused_s3_1_ending_choices.log`.

```text
S3_CHECKS assertions=90 failures=[]
tower_ascent_run_save_fanout_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_focused_combat_event / Ember 1 / positive / tower_ascent_run_save_fanout

Wrapper exit: `0`. Log: `final_focused_s3_1_combat_event.log`.

```text
S3_CHECKS assertions=241 failures=[]
tower_ascent_run_save_fanout_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 0 / positive / tower_ascent_restore_validator

Wrapper exit: `0`. Log: `final_siblings_0__tower_ascent_restore_validator.log`.

```text
S0A_VALIDATOR ember=0 checks=616 failures=0 phases=6
tower_ascent_restore_validator_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 0 / positive / tower_ascent_run_save_store

Wrapper exit: `0`. Log: `final_siblings_0__tower_ascent_run_save_store.log`.

```text
S1_SAVE_STORE checks=447 failures=0 failure_array=[] reverse= root=C:/Users/woduq/AppData/Local/tower_s1_52340_6155757
tower_ascent_run_save_store_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 0 / positive / tower_ascent_run_save_async

Wrapper exit: `0`. Log: `final_siblings_0__tower_ascent_run_save_async.log`.

```text
S2_CHECKS assertions=255 failures=[] reverse= private_root=C:/Users/woduq/AppData/Local/tower_s2_49124_5942076
tower_ascent_run_save_async_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 0 / positive / tower_ascent_run_save_fanout

Wrapper exit: `1`. Log: `final_siblings_0__tower_ascent_run_save_fanout.log`.

```text
S3_CHECKS assertions=1628 failures=["production arrival rest", "campfire_ignite snapshot exports expected=1 actual=0", "campfire_ignite requests expected=1 actual=0", "campfire_ignite one durable generation", "rest:rest snapshot exports expected=1 actual=0", "rest:rest requests expected=1 actual=0", "rest:rest complete post-action payload on disk", "rest:rest one durable generation", "rest effect arms next-battle gauge", "rest_resolution_duplicate snapshot exports expected=0 actual=1", "rest_resolution_duplicate requests expected=0 actual=1", "rest_resolution_duplicate bytes generation mtime unchanged", "rest receipt occurs once", "production arrival rest", "campfire_ignite snapshot exports expected=1 actual=0", "campfire_ignite requests expected=1 actual=0", "campfire_ignite one durable generation", "rest:cook_banana snapshot exports expected=1 actual=0", "rest:cook_banana requests expected=1 actual=0", "rest:cook_banana complete post-action payload on disk", "rest:cook_banana one durable generation", "banana effect consumes the owned banana", "banana effect grants exactly Lv1 Banana Master", "rest_resolution_duplicate snapshot exports expected=0 actual=1", "rest_resolution_duplicate requests expected=0 actual=1", "rest_resolution_duplicate bytes generation mtime unchanged", "rest receipt occurs once", "production arrival rest", "campfire_ignite snapshot exports expected=1 actual=0", "campfire_ignite requests expected=1 actual=0", "campfire_ignite one durable generation", "rest:take_campfire snapshot exports expected=1 actual=0", "rest:take_campfire requests expected=1 actual=0", "rest:take_campfire complete post-action payload on disk", "rest:take_campfire one durable generation", "campfire effect grants the real item", "rest_resolution_duplicate snapshot exports expected=0 actual=1", "rest_resolution_duplicate requests expected=0 actual=1", "rest_resolution_duplicate bytes generation mtime unchanged", "rest receipt occurs once"]
Smoke summary: PASS=0 FAIL=1 TOTAL=1
ERROR: production arrival rest
ERROR: campfire_ignite snapshot exports expected=1 actual=0
ERROR: campfire_ignite requests expected=1 actual=0
ERROR: campfire_ignite one durable generation
ERROR: rest:rest snapshot exports expected=1 actual=0
ERROR: rest:rest requests expected=1 actual=0
ERROR: rest:rest complete post-action payload on disk
ERROR: rest:rest one durable generation
ERROR: rest effect arms next-battle gauge
ERROR: rest_resolution_duplicate snapshot exports expected=0 actual=1
ERROR: rest_resolution_duplicate requests expected=0 actual=1
ERROR: rest_resolution_duplicate bytes generation mtime unchanged
ERROR: rest receipt occurs once
ERROR: production arrival rest
ERROR: campfire_ignite snapshot exports expected=1 actual=0
ERROR: campfire_ignite requests expected=1 actual=0
ERROR: campfire_ignite one durable generation
ERROR: rest:cook_banana snapshot exports expected=1 actual=0
ERROR: rest:cook_banana requests expected=1 actual=0
ERROR: rest:cook_banana complete post-action payload on disk
ERROR: rest:cook_banana one durable generation
ERROR: banana effect consumes the owned banana
ERROR: banana effect grants exactly Lv1 Banana Master
ERROR: rest_resolution_duplicate snapshot exports expected=0 actual=1
ERROR: rest_resolution_duplicate requests expected=0 actual=1
ERROR: rest_resolution_duplicate bytes generation mtime unchanged
ERROR: rest receipt occurs once
ERROR: production arrival rest
ERROR: campfire_ignite snapshot exports expected=1 actual=0
ERROR: campfire_ignite requests expected=1 actual=0
ERROR: campfire_ignite one durable generation
ERROR: rest:take_campfire snapshot exports expected=1 actual=0
ERROR: rest:take_campfire requests expected=1 actual=0
ERROR: rest:take_campfire complete post-action payload on disk
ERROR: rest:take_campfire one durable generation
ERROR: campfire effect grants the real item
ERROR: rest_resolution_duplicate snapshot exports expected=0 actual=1
ERROR: rest_resolution_duplicate requests expected=0 actual=1
ERROR: rest_resolution_duplicate bytes generation mtime unchanged
ERROR: rest receipt occurs once
```

## final_siblings / Ember 0 / positive / tower_ascent_resume_entry

Wrapper exit: `0`. Log: `final_siblings_0__tower_ascent_resume_entry.log`.

```text
S4_CHILD_EXIT mode=write pid=39652 exit=0
S4_CHILD_CHECKS mode=write assertions=15 failures=[] ember=0 reverse=
S4_CHILD_EXIT mode=read pid=46896 exit=0
S4_BOUNDARY phase=NODE_MODAL writer=39652 reader=46896 assertions=21 failures=0 continued=true
S4_BOUNDARY phase=MAP_TRANSITION writer=39652 reader=46896 assertions=20 failures=0 continued=true
S4_BOUNDARY phase=COMBAT writer=39652 reader=46896 assertions=16 failures=0 continued=true
S4_ENDED_RUN assertions=3 failures=0
S4_BOUNDARY phase=INITIAL_MAP writer=39652 reader=46896 assertions=21 failures=0 continued=true
S4_BOUNDARY phase=GAUNTLET writer=39652 reader=46896 assertions=23 failures=0 continued=true
S4_EVENT_VICTORY assertions=10
S4_CHILD_CHECKS mode=read assertions=171 failures=[] ember=0 reverse=
S4_RESUME_SUPERVISOR assertions=9 failures=[] ember=0
tower_ascent_resume_entry_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 0 / positive / tower_combat_checkpoint

Wrapper exit: `0`. Log: `final_siblings_0__tower_combat_checkpoint.log`.

```text
S5_CHILD_EXIT mode=write pid=9412 exit=0 log=C:/Users/woduq/AppData/Local/tower_s5_37564_1603535/project/s5_write_37564.log
S5_CHILD_CHECKS mode=write assertions=173 failures=[] ember=0 reverse=
S5_CHILD_EXIT mode=read pid=33124 exit=0 log=C:/Users/woduq/AppData/Local/tower_s5_37564_1603535/project/s5_read_37564.log
S5_CHILD_CHECKS mode=read assertions=170 failures=[] ember=0 reverse=
S5_CHILD_EXIT mode=wait pid=42360 exit=0 log=C:/Users/woduq/AppData/Local/tower_s5_37564_1603535/project/s5_wait_37564.log
S10_F5_SKIP_CHECKS assertions=7 failures=[]
S5_CHILD_CHECKS mode=wait assertions=208 failures=[] ember=0 reverse=
S5_COMBAT_SUPERVISOR assertions=16 failures=[] ember=0 reverse=
tower_combat_checkpoint_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 0 / positive / tower_ascent_run_end_discard

Wrapper exit: `0`. Log: `final_siblings_0__tower_ascent_run_end_discard.log`.

```text
S6_SEAL kind=standard_clear assertions=27 failures=0 records_before_discard=true
S6_SEAL kind=defeat assertions=26 failures=0 records_before_discard=true
S6_SEAL kind=true_ending assertions=37 failures=0 records_before_discard=true
S6_SEAL kind=standard_descend assertions=29 failures=0 records_before_discard=true
S6_CHECKS mode=write assertions=231 failures=[] ember=0 reverse=
S6_CHILD_EXIT mode=write pid=27272 exit=0 log=C:/Users/woduq/AppData/Local/tower_s6_53356_1546732/project/s6_write_53356.log
S6_FRESH_READ kind=standard_clear confirmed_found=false unconfirmed_found=false pid=33204
S6_FRESH_READ kind=defeat confirmed_found=false unconfirmed_found=false pid=33204
S6_FRESH_READ kind=true_ending confirmed_found=false unconfirmed_found=false pid=33204
S6_FRESH_READ kind=standard_descend confirmed_found=false unconfirmed_found=false pid=33204
S6_CHECKS mode=read assertions=49 failures=[] ember=0 reverse=
S6_CHILD_EXIT mode=read pid=33204 exit=0 log=C:/Users/woduq/AppData/Local/tower_s6_53356_1546732/project/s6_read_53356.log
S6_SUPERVISOR assertions=9 failures=[] ember=0
tower_ascent_run_end_discard_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 0 / positive / tower_ascent_resume_entry_polish

Wrapper exit: `0`. Log: `final_siblings_0__tower_ascent_resume_entry_polish.log`.

```text
S7_LEG phase=logo assertions=10 failures=[]
S7_LEG phase=NODE_MODAL assertions=11 failures=[]
S7_LEG phase=MAP_TRANSITION assertions=11 failures=[]
S7_LEG phase=COMBAT assertions=13 failures=[]
S7_LEG phase=failure_and_latch assertions=23 failures=[]
S7_CHECKS assertions=84 failures=[] ember=0 reverse=
S7_CHILD_EXIT=0 log=C:/Users/woduq/AppData/Local/tower_s4_s7_43500_4396118/project/s7_43500.log
tower_ascent_resume_entry_polish_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 0 / positive / tower_route_resume_serve

Wrapper exit: `0`. Log: `final_siblings_0__tower_route_resume_serve.log`.

```text
S9_CHILD_CHECKS mode=normal assertions=21 failures=[]
S9_CHILD_EXIT mode=normal pid=54968 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_53836_1732592/project/s9_normal.log
S9_CHILD_CHECKS mode=resume assertions=18 failures=[]
S9_CHILD_EXIT mode=resume pid=53928 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_53836_1732592/project/s9_resume.log
S9_SUPERVISOR assertions=18 failures=[] ember=0 reverse=
tower_route_resume_serve_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 0 / positive / tower_route_resume_geometry

Wrapper exit: `0`. Log: `final_siblings_0__tower_route_resume_geometry.log`.

```text
S9_GEOMETRY assertions=8 failures=[] reverse= contacts=["inside"] installation=none wall=none
tower_route_resume_geometry_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 0 / positive / tower_route_resume_checkpoint

Wrapper exit: `0`. Log: `final_siblings_0__tower_route_resume_checkpoint.log`.

```text
S9_CHILD_CHECKS mode=checkpoint_write assertions=23 failures=[]
S9_CHILD_EXIT mode=checkpoint_write pid=53932 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_51572_5339880/project/s9_checkpoint_write.log
S9_CHILD_CHECKS mode=checkpoint_read assertions=22 failures=[]
S9_CHILD_EXIT mode=checkpoint_read pid=45544 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_51572_5339880/project/s9_checkpoint_read.log
S9_SUPERVISOR assertions=18 failures=[] ember=0 reverse=
tower_route_resume_checkpoint_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 0 / positive / tower_combat_checkpoint_degrade

Wrapper exit: `0`. Log: `final_siblings_0__tower_combat_checkpoint_degrade.log`.

```text
S10_SHUTDOWN_QUEUE_CHECKS assertions=33 failures=[] ember=0 reverse=
S10_CHECKS mode=write assertions=82 failures=[] ember=0 reverse=
S10_CHILD_EXIT mode=write pid=9824 exit=-1 forced=true log=C:/Users/woduq/AppData/Local/tower_s5_s10_45288_3335209/project/s10_write_45288.log
S10_CHECKS mode=read assertions=11 failures=[] ember=0 reverse=
S5_CHILD_CHECKS mode=read assertions=12 failures=[] ember=0 reverse=
S10_CHILD_EXIT mode=read pid=54208 exit=0 forced=false log=C:/Users/woduq/AppData/Local/tower_s5_s10_45288_3335209/project/s10_read_45288.log
S10_SUPERVISOR assertions=13 failures=[] ember=0 reverse=
tower_combat_checkpoint_degrade_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 1 / positive / tower_ascent_restore_validator

Wrapper exit: `0`. Log: `final_siblings_1__tower_ascent_restore_validator.log`.

```text
S0A_VALIDATOR ember=1 checks=616 failures=0 phases=6
tower_ascent_restore_validator_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 1 / positive / tower_ascent_run_save_store

Wrapper exit: `0`. Log: `final_siblings_1__tower_ascent_run_save_store.log`.

```text
S1_SAVE_STORE checks=447 failures=0 failure_array=[] reverse= root=C:/Users/woduq/AppData/Local/tower_s1_28720_6106875
tower_ascent_run_save_store_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 1 / positive / tower_ascent_run_save_async

Wrapper exit: `0`. Log: `final_siblings_1__tower_ascent_run_save_async.log`.

```text
S2_CHECKS assertions=255 failures=[] reverse= private_root=C:/Users/woduq/AppData/Local/tower_s2_41676_6026094
tower_ascent_run_save_async_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 1 / positive / tower_ascent_run_save_fanout

Wrapper exit: `1`. Log: `final_siblings_1__tower_ascent_run_save_fanout.log`.

```text
S3_CHECKS assertions=1640 failures=["production arrival rest", "campfire_ignite snapshot exports expected=1 actual=0", "campfire_ignite requests expected=1 actual=0", "campfire_ignite one durable generation", "rest:rest snapshot exports expected=1 actual=0", "rest:rest requests expected=1 actual=0", "rest:rest complete post-action payload on disk", "rest:rest one durable generation", "rest effect arms next-battle gauge", "rest_resolution_duplicate snapshot exports expected=0 actual=1", "rest_resolution_duplicate requests expected=0 actual=1", "rest_resolution_duplicate bytes generation mtime unchanged", "rest receipt occurs once", "rest economy occurs once", "production arrival rest", "campfire_ignite snapshot exports expected=1 actual=0", "campfire_ignite requests expected=1 actual=0", "campfire_ignite one durable generation", "rest:cook_banana snapshot exports expected=1 actual=0", "rest:cook_banana requests expected=1 actual=0", "rest:cook_banana complete post-action payload on disk", "rest:cook_banana one durable generation", "banana effect consumes the owned banana", "banana effect grants exactly Lv1 Banana Master", "rest_resolution_duplicate snapshot exports expected=0 actual=1", "rest_resolution_duplicate requests expected=0 actual=1", "rest_resolution_duplicate bytes generation mtime unchanged", "rest receipt occurs once", "production arrival rest", "campfire_ignite snapshot exports expected=1 actual=0", "campfire_ignite requests expected=1 actual=0", "campfire_ignite one durable generation", "rest:take_campfire snapshot exports expected=1 actual=0", "rest:take_campfire requests expected=1 actual=0", "rest:take_campfire complete post-action payload on disk", "rest:take_campfire one durable generation", "campfire effect grants the real item", "rest_resolution_duplicate snapshot exports expected=0 actual=1", "rest_resolution_duplicate requests expected=0 actual=1", "rest_resolution_duplicate bytes generation mtime unchanged", "rest receipt occurs once"]
Smoke summary: PASS=0 FAIL=1 TOTAL=1
ERROR: production arrival rest
ERROR: campfire_ignite snapshot exports expected=1 actual=0
ERROR: campfire_ignite requests expected=1 actual=0
ERROR: campfire_ignite one durable generation
ERROR: rest:rest snapshot exports expected=1 actual=0
ERROR: rest:rest requests expected=1 actual=0
ERROR: rest:rest complete post-action payload on disk
ERROR: rest:rest one durable generation
ERROR: rest effect arms next-battle gauge
ERROR: rest_resolution_duplicate snapshot exports expected=0 actual=1
ERROR: rest_resolution_duplicate requests expected=0 actual=1
ERROR: rest_resolution_duplicate bytes generation mtime unchanged
ERROR: rest receipt occurs once
ERROR: rest economy occurs once
ERROR: production arrival rest
ERROR: campfire_ignite snapshot exports expected=1 actual=0
ERROR: campfire_ignite requests expected=1 actual=0
ERROR: campfire_ignite one durable generation
ERROR: rest:cook_banana snapshot exports expected=1 actual=0
ERROR: rest:cook_banana requests expected=1 actual=0
ERROR: rest:cook_banana complete post-action payload on disk
ERROR: rest:cook_banana one durable generation
ERROR: banana effect consumes the owned banana
ERROR: banana effect grants exactly Lv1 Banana Master
ERROR: rest_resolution_duplicate snapshot exports expected=0 actual=1
ERROR: rest_resolution_duplicate requests expected=0 actual=1
ERROR: rest_resolution_duplicate bytes generation mtime unchanged
ERROR: rest receipt occurs once
ERROR: production arrival rest
ERROR: campfire_ignite snapshot exports expected=1 actual=0
ERROR: campfire_ignite requests expected=1 actual=0
ERROR: campfire_ignite one durable generation
ERROR: rest:take_campfire snapshot exports expected=1 actual=0
ERROR: rest:take_campfire requests expected=1 actual=0
ERROR: rest:take_campfire complete post-action payload on disk
ERROR: rest:take_campfire one durable generation
ERROR: campfire effect grants the real item
ERROR: rest_resolution_duplicate snapshot exports expected=0 actual=1
ERROR: rest_resolution_duplicate requests expected=0 actual=1
ERROR: rest_resolution_duplicate bytes generation mtime unchanged
ERROR: rest receipt occurs once
```

## final_siblings / Ember 1 / positive / tower_ascent_resume_entry

Wrapper exit: `0`. Log: `final_siblings_1__tower_ascent_resume_entry.log`.

```text
S4_CHILD_EXIT mode=write pid=44600 exit=0
S4_CHILD_CHECKS mode=write assertions=15 failures=[] ember=1 reverse=
S4_CHILD_EXIT mode=read pid=50536 exit=0
S4_BOUNDARY phase=NODE_MODAL writer=44600 reader=50536 assertions=21 failures=0 continued=true
S4_BOUNDARY phase=MAP_TRANSITION writer=44600 reader=50536 assertions=20 failures=0 continued=true
S4_BOUNDARY phase=COMBAT writer=44600 reader=50536 assertions=16 failures=0 continued=true
S4_ENDED_RUN assertions=3 failures=0
S4_BOUNDARY phase=INITIAL_MAP writer=44600 reader=50536 assertions=21 failures=0 continued=true
S4_BOUNDARY phase=GAUNTLET writer=44600 reader=50536 assertions=23 failures=0 continued=true
S4_EVENT_VICTORY assertions=10
S4_CHILD_CHECKS mode=read assertions=171 failures=[] ember=1 reverse=
S4_RESUME_SUPERVISOR assertions=9 failures=[] ember=1
tower_ascent_resume_entry_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 1 / positive / tower_combat_checkpoint

Wrapper exit: `0`. Log: `final_siblings_1__tower_combat_checkpoint.log`.

```text
S5_CHILD_EXIT mode=write pid=49160 exit=0 log=C:/Users/woduq/AppData/Local/tower_s5_33020_1660005/project/s5_write_33020.log
S5_CHILD_CHECKS mode=write assertions=172 failures=[] ember=1 reverse=
S5_CHILD_EXIT mode=read pid=36352 exit=0 log=C:/Users/woduq/AppData/Local/tower_s5_33020_1660005/project/s5_read_33020.log
S5_CHILD_CHECKS mode=read assertions=170 failures=[] ember=1 reverse=
S5_CHILD_EXIT mode=wait pid=55216 exit=0 log=C:/Users/woduq/AppData/Local/tower_s5_33020_1660005/project/s5_wait_33020.log
S10_F5_SKIP_CHECKS assertions=7 failures=[]
S5_CHILD_CHECKS mode=wait assertions=208 failures=[] ember=1 reverse=
S5_COMBAT_SUPERVISOR assertions=16 failures=[] ember=1 reverse=
tower_combat_checkpoint_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 1 / positive / tower_ascent_run_end_discard

Wrapper exit: `0`. Log: `final_siblings_1__tower_ascent_run_end_discard.log`.

```text
S6_SEAL kind=standard_clear assertions=27 failures=0 records_before_discard=true
S6_SEAL kind=defeat assertions=26 failures=0 records_before_discard=true
S6_SEAL kind=true_ending assertions=37 failures=0 records_before_discard=true
S6_SEAL kind=standard_descend assertions=29 failures=0 records_before_discard=true
S6_CHECKS mode=write assertions=231 failures=[] ember=1 reverse=
S6_CHILD_EXIT mode=write pid=54180 exit=0 log=C:/Users/woduq/AppData/Local/tower_s6_47848_1548753/project/s6_write_47848.log
S6_FRESH_READ kind=standard_clear confirmed_found=false unconfirmed_found=false pid=35196
S6_FRESH_READ kind=defeat confirmed_found=false unconfirmed_found=false pid=35196
S6_FRESH_READ kind=true_ending confirmed_found=false unconfirmed_found=false pid=35196
S6_FRESH_READ kind=standard_descend confirmed_found=false unconfirmed_found=false pid=35196
S6_CHECKS mode=read assertions=49 failures=[] ember=1 reverse=
S6_CHILD_EXIT mode=read pid=35196 exit=0 log=C:/Users/woduq/AppData/Local/tower_s6_47848_1548753/project/s6_read_47848.log
S6_SUPERVISOR assertions=9 failures=[] ember=1
tower_ascent_run_end_discard_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 1 / positive / tower_ascent_resume_entry_polish

Wrapper exit: `0`. Log: `final_siblings_1__tower_ascent_resume_entry_polish.log`.

```text
S7_LEG phase=logo assertions=10 failures=[]
S7_LEG phase=NODE_MODAL assertions=11 failures=[]
S7_LEG phase=MAP_TRANSITION assertions=11 failures=[]
S7_LEG phase=COMBAT assertions=13 failures=[]
S7_LEG phase=failure_and_latch assertions=23 failures=[]
S7_CHECKS assertions=84 failures=[] ember=1 reverse=
S7_CHILD_EXIT=0 log=C:/Users/woduq/AppData/Local/tower_s4_s7_36708_4321689/project/s7_36708.log
tower_ascent_resume_entry_polish_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 1 / positive / tower_route_resume_serve

Wrapper exit: `0`. Log: `final_siblings_1__tower_route_resume_serve.log`.

```text
S9_CHILD_CHECKS mode=normal assertions=21 failures=[]
S9_CHILD_EXIT mode=normal pid=49852 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_1556_1776678/project/s9_normal.log
S9_CHILD_CHECKS mode=resume assertions=18 failures=[]
S9_CHILD_EXIT mode=resume pid=40796 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_1556_1776678/project/s9_resume.log
S9_SUPERVISOR assertions=18 failures=[] ember=1 reverse=
tower_route_resume_serve_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 1 / positive / tower_route_resume_geometry

Wrapper exit: `0`. Log: `final_siblings_1__tower_route_resume_geometry.log`.

```text
S9_GEOMETRY assertions=8 failures=[] reverse= contacts=["inside"] installation=none wall=none
tower_route_resume_geometry_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 1 / positive / tower_route_resume_checkpoint

Wrapper exit: `0`. Log: `final_siblings_1__tower_route_resume_checkpoint.log`.

```text
S9_CHILD_CHECKS mode=checkpoint_write assertions=23 failures=[]
S9_CHILD_EXIT mode=checkpoint_write pid=17600 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_40612_5332698/project/s9_checkpoint_write.log
S9_CHILD_CHECKS mode=checkpoint_read assertions=22 failures=[]
S9_CHILD_EXIT mode=checkpoint_read pid=45500 exit=0 log=C:/Users/woduq/AppData/Local/tower_s9_40612_5332698/project/s9_checkpoint_read.log
S9_SUPERVISOR assertions=18 failures=[] ember=1 reverse=
tower_route_resume_checkpoint_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## final_siblings / Ember 1 / positive / tower_combat_checkpoint_degrade

Wrapper exit: `0`. Log: `final_siblings_1__tower_combat_checkpoint_degrade.log`.

```text
S10_SHUTDOWN_QUEUE_CHECKS assertions=33 failures=[] ember=1 reverse=
S10_CHECKS mode=write assertions=82 failures=[] ember=1 reverse=
S10_CHILD_EXIT mode=write pid=44464 exit=-1 forced=true log=C:/Users/woduq/AppData/Local/tower_s5_s10_46780_3317882/project/s10_write_46780.log
S10_CHECKS mode=read assertions=11 failures=[] ember=1 reverse=
S5_CHILD_CHECKS mode=read assertions=12 failures=[] ember=1 reverse=
S10_CHILD_EXIT mode=read pid=39916 exit=0 forced=false log=C:/Users/woduq/AppData/Local/tower_s5_s10_46780_3317882/project/s10_read_46780.log
S10_SUPERVISOR assertions=13 failures=[] ember=1 reverse=
tower_combat_checkpoint_degrade_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## retirement_after / Ember 0 / positive / tower_ascent_run_end_discard

Wrapper exit: `0`. Log: `retirement_after_0.log`.

```text
S6_SEAL kind=standard_clear assertions=27 failures=0 records_before_discard=true
S6_SEAL kind=defeat assertions=26 failures=0 records_before_discard=true
S6_SEAL kind=true_ending assertions=37 failures=0 records_before_discard=true
S6_SEAL kind=standard_descend assertions=29 failures=0 records_before_discard=true
S6_CHECKS mode=write assertions=257 failures=[] ember=0 reverse=
S6_CHILD_EXIT mode=write pid=15340 exit=0 log=C:/Users/woduq/AppData/Local/tower_s6_49480_2529732/project/s6_write_49480.log
S6_FRESH_READ kind=standard_clear confirmed_found=false unconfirmed_found=false pid=42160
S6_FRESH_READ kind=defeat confirmed_found=false unconfirmed_found=false pid=42160
S6_FRESH_READ kind=true_ending confirmed_found=false unconfirmed_found=false pid=42160
S6_FRESH_READ kind=standard_descend confirmed_found=false unconfirmed_found=false pid=42160
S6_CHECKS mode=read assertions=49 failures=[] ember=0 reverse=
S6_CHILD_EXIT mode=read pid=42160 exit=0 log=C:/Users/woduq/AppData/Local/tower_s6_49480_2529732/project/s6_read_49480.log
S6_SUPERVISOR assertions=9 failures=[] ember=0
tower_ascent_run_end_discard_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## retirement_after / Ember 1 / positive / tower_ascent_run_end_discard

Wrapper exit: `0`. Log: `retirement_after_1.log`.

```text
S6_SEAL kind=standard_clear assertions=27 failures=0 records_before_discard=true
S6_SEAL kind=defeat assertions=26 failures=0 records_before_discard=true
S6_SEAL kind=true_ending assertions=37 failures=0 records_before_discard=true
S6_SEAL kind=standard_descend assertions=29 failures=0 records_before_discard=true
S6_CHECKS mode=write assertions=257 failures=[] ember=1 reverse=
S6_CHILD_EXIT mode=write pid=41896 exit=0 log=C:/Users/woduq/AppData/Local/tower_s6_49572_2524065/project/s6_write_49572.log
S6_FRESH_READ kind=standard_clear confirmed_found=false unconfirmed_found=false pid=3036
S6_FRESH_READ kind=defeat confirmed_found=false unconfirmed_found=false pid=3036
S6_FRESH_READ kind=true_ending confirmed_found=false unconfirmed_found=false pid=3036
S6_FRESH_READ kind=standard_descend confirmed_found=false unconfirmed_found=false pid=3036
S6_CHECKS mode=read assertions=49 failures=[] ember=1 reverse=
S6_CHILD_EXIT mode=read pid=3036 exit=0 log=C:/Users/woduq/AppData/Local/tower_s6_49572_2524065/project/s6_read_49572.log
S6_SUPERVISOR assertions=9 failures=[] ember=1
tower_ascent_run_end_discard_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

## retirement_before / Ember 0 / positive / tower_ascent_run_end_discard

Wrapper exit: `1`. Log: `retirement_before_0.log`.

```text
S6_SEAL kind=standard_clear assertions=27 failures=0 records_before_discard=true
S6_SEAL kind=defeat assertions=26 failures=0 records_before_discard=true
S6_SEAL kind=true_ending assertions=37 failures=0 records_before_discard=true
S6_SEAL kind=standard_descend assertions=29 failures=0 records_before_discard=true
S6_CHECKS mode=write assertions=244 failures=[] ember=0 reverse=
S6_CHILD_EXIT mode=write pid=50044 exit=0 log=C:/Users/woduq/AppData/Local/tower_s6_47940_1471641/project/s6_write_47940.log
S6_FRESH_READ kind=standard_clear confirmed_found=false unconfirmed_found=false pid=43012
S6_FRESH_READ kind=defeat confirmed_found=false unconfirmed_found=false pid=43012
S6_FRESH_READ kind=true_ending confirmed_found=false unconfirmed_found=false pid=43012
S6_FRESH_READ kind=standard_descend confirmed_found=false unconfirmed_found=false pid=43012
S6_CHECKS mode=read assertions=49 failures=[] ember=0 reverse=
S6_CHILD_EXIT mode=read pid=43012 exit=0 log=C:/Users/woduq/AppData/Local/tower_s6_47940_1471641/project/s6_read_47940.log
S6_SUPERVISOR assertions=9 failures=["no engine errors: write"] ember=0
Smoke summary: PASS=0 FAIL=1 TOTAL=1
SCRIPT ERROR: Invalid type in function '_request_redraw (via call)' in base 'RefCounted (tower_ascent_flow_owner.gd)'. The Object-derived class of argument 2 (previously freed) is not a subclass of the expected argument class.
```

## s11 / Ember 0 / positive / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `s11_0__tower_ascent_settlement_no_resume.log`.

```text
S11_CHILD_EXIT mode=kill_defeat pid=52408 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_46192_1573031/project/s11_kill_defeat_46192.log
S11_FRESH_READ kind=defeat save_found=true assertions=9 failures=["killed settlement cannot resume previous boundary: defeat","restart menu has no Continue: defeat","restart offers fresh journey: defeat"]
S11_CHECKS mode=read_defeat assertions=9 failures=["killed settlement cannot resume previous boundary: defeat","restart menu has no Continue: defeat","restart offers fresh journey: defeat"] ember=0 reverse=
S11_CHILD_EXIT mode=read_defeat pid=54548 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_46192_1573031/project/s11_read_defeat_46192.log
S11_CHILD_EXIT mode=kill_standard_clear pid=14376 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_clear_46192_35003440/project/s11_kill_standard_clear_46192.log
S11_FRESH_READ kind=standard_clear save_found=true assertions=9 failures=["killed settlement cannot resume previous boundary: standard_clear","restart menu has no Continue: standard_clear","restart offers fresh journey: standard_clear"]
S11_CHECKS mode=read_standard_clear assertions=9 failures=["killed settlement cannot resume previous boundary: standard_clear","restart menu has no Continue: standard_clear","restart offers fresh journey: standard_clear"] ember=0 reverse=
S11_CHILD_EXIT mode=read_standard_clear pid=46064 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_clear_46192_35003440/project/s11_read_standard_clear_46192.log
S11_CHILD_EXIT mode=kill_true_ending pid=41408 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_true_ending_46192_57819804/project/s11_kill_true_ending_46192.log
S11_FRESH_READ kind=true_ending save_found=true assertions=9 failures=["killed settlement cannot resume previous boundary: true_ending","restart menu has no Continue: true_ending","restart offers fresh journey: true_ending"]
S11_CHECKS mode=read_true_ending assertions=9 failures=["killed settlement cannot resume previous boundary: true_ending","restart menu has no Continue: true_ending","restart offers fresh journey: true_ending"] ember=0 reverse=
S11_CHILD_EXIT mode=read_true_ending pid=39652 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_true_ending_46192_57819804/project/s11_read_true_ending_46192.log
S11_CHILD_EXIT mode=kill_standard_descend pid=53924 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_descend_46192_80069860/project/s11_kill_standard_descend_46192.log
S11_FRESH_READ kind=standard_descend save_found=true assertions=9 failures=["killed settlement cannot resume previous boundary: standard_descend","restart menu has no Continue: standard_descend","restart offers fresh journey: standard_descend"]
S11_CHECKS mode=read_standard_descend assertions=9 failures=["killed settlement cannot resume previous boundary: standard_descend","restart menu has no Continue: standard_descend","restart offers fresh journey: standard_descend"] ember=0 reverse=
S11_CHILD_EXIT mode=read_standard_descend pid=49740 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_descend_46192_80069860/project/s11_read_standard_descend_46192.log
S11_NONBLOCK entry_usec=46880 delayed_worker_msec=400
S11_LEGACY_MENU continue=false deleted=true
S11_CHECKS mode=contracts assertions=25 failures=[] ember=0 reverse=
S11_CHILD_EXIT mode=contracts pid=11092 exit=0 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_contracts_46192_102327298/project/s11_contracts_46192.log
S11_SUPERVISOR assertions=42 failures=["real child exit: read_defeat","terminal assertions: read_defeat","real child exit: read_standard_clear","terminal assertions: read_standard_clear","real child exit: read_true_ending","terminal assertions: read_true_ending","real child exit: read_standard_descend","terminal assertions: read_standard_descend"] ember=0 reverse= visual=false
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

Handshake: `tower_s6_s11_defeat_46192_1573031`.

```ini
[kill]

pid=52408
durable_at_marker=false
assertions=12
failures=Array[String]([])
```

Handshake: `tower_s6_s11_standard_clear_46192_35003440`.

```ini
[kill]

pid=14376
durable_at_marker=false
assertions=12
failures=Array[String]([])
```

Handshake: `tower_s6_s11_standard_descend_46192_80069860`.

```ini
[kill]

pid=53924
durable_at_marker=false
assertions=14
failures=Array[String]([])
```

Handshake: `tower_s6_s11_true_ending_46192_57819804`.

```ini
[kill]

pid=41408
durable_at_marker=false
assertions=21
failures=Array[String]([])
```

## s11 / Ember 0 / blocking / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `s11_0_blocking_tower_ascent_settlement_no_resume.log`.

```text
S11_NONBLOCK entry_usec=860085 delayed_worker_msec=400
S11_LEGACY_MENU continue=false deleted=true
S11_CHECKS mode=contracts assertions=25 failures=["entry returns before delayed delete (300ms ceiling)"] ember=0 reverse=blocking
S11_CHILD_EXIT mode=contracts pid=39388 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_contracts_47020_4526625/project/s11_contracts_47020.log
S11_SUPERVISOR assertions=6 failures=["real child exit: contracts","terminal assertions: contracts"] ember=0 reverse=blocking visual=false
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## s11 / Ember 0 / boundary / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `s11_0_boundary_tower_ascent_settlement_no_resume.log`.

```text
S11_NONBLOCK entry_usec=36817 delayed_worker_msec=400
S11_LEGACY_MENU continue=false deleted=true
S11_CHECKS mode=contracts assertions=25 failures=["settlement export is empty"] ember=0 reverse=boundary
S11_CHILD_EXIT mode=contracts pid=49084 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_contracts_18860_1491803/project/s11_contracts_18860.log
S11_SUPERVISOR assertions=6 failures=["real child exit: contracts","terminal assertions: contracts"] ember=0 reverse=boundary visual=false
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## s11 / Ember 0 / menu / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `s11_0_menu_tower_ascent_settlement_no_resume.log`.

```text
S11_NONBLOCK entry_usec=36082 delayed_worker_msec=400
S11_LEGACY_MENU continue=false deleted=false
S11_CHECKS mode=contracts assertions=25 failures=["legacy menu never offers Continue","legacy menu offers fresh start","legacy menu requests durable tombstone"] ember=0 reverse=menu
S11_CHILD_EXIT mode=contracts pid=43552 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_contracts_52896_1752820/project/s11_contracts_52896.log
S11_SUPERVISOR assertions=6 failures=["real child exit: contracts","terminal assertions: contracts"] ember=0 reverse=menu visual=false
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## s11 / Ember 0 / no_wait / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `s11_0_no_wait_tower_ascent_settlement_no_resume.log`.

```text
S11_NONBLOCK entry_usec=51085 delayed_worker_msec=400
S11_LEGACY_MENU continue=false deleted=true
S11_CHECKS mode=contracts assertions=25 failures=["confirmation joins pending receipt before exit"] ember=0 reverse=no_wait
S11_CHILD_EXIT mode=contracts pid=10044 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_contracts_18468_1373676/project/s11_contracts_18468.log
S11_SUPERVISOR assertions=6 failures=["real child exit: contracts","terminal assertions: contracts"] ember=0 reverse=no_wait visual=false
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## s11 / Ember 0 / order / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `s11_0_order_tower_ascent_settlement_no_resume.log`.

```text
S11_NONBLOCK entry_usec=45513 delayed_worker_msec=400
S11_LEGACY_MENU continue=false deleted=true
S11_CHECKS mode=contracts assertions=25 failures=["record committed before request_delete"] ember=0 reverse=order
S11_CHILD_EXIT mode=contracts pid=30812 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_contracts_28720_1689245/project/s11_contracts_28720.log
S11_SUPERVISOR assertions=6 failures=["real child exit: contracts","terminal assertions: contracts"] ember=0 reverse=order visual=false
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## s11 / Ember 1 / positive / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `s11_1__tower_ascent_settlement_no_resume.log`.

```text
S11_CHILD_EXIT mode=kill_defeat pid=47064 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_33080_1573258/project/s11_kill_defeat_33080.log
S11_FRESH_READ kind=defeat save_found=true assertions=9 failures=["killed settlement cannot resume previous boundary: defeat","restart menu has no Continue: defeat","restart offers fresh journey: defeat"]
S11_CHECKS mode=read_defeat assertions=9 failures=["killed settlement cannot resume previous boundary: defeat","restart menu has no Continue: defeat","restart offers fresh journey: defeat"] ember=1 reverse=
S11_CHILD_EXIT mode=read_defeat pid=53916 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_33080_1573258/project/s11_read_defeat_33080.log
S11_CHILD_EXIT mode=kill_standard_clear pid=38008 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_clear_33080_34941139/project/s11_kill_standard_clear_33080.log
S11_FRESH_READ kind=standard_clear save_found=true assertions=9 failures=["killed settlement cannot resume previous boundary: standard_clear","restart menu has no Continue: standard_clear","restart offers fresh journey: standard_clear"]
S11_CHECKS mode=read_standard_clear assertions=9 failures=["killed settlement cannot resume previous boundary: standard_clear","restart menu has no Continue: standard_clear","restart offers fresh journey: standard_clear"] ember=1 reverse=
S11_CHILD_EXIT mode=read_standard_clear pid=39484 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_clear_33080_34941139/project/s11_read_standard_clear_33080.log
S11_CHILD_EXIT mode=kill_true_ending pid=53508 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_true_ending_33080_57798459/project/s11_kill_true_ending_33080.log
S11_FRESH_READ kind=true_ending save_found=true assertions=9 failures=["killed settlement cannot resume previous boundary: true_ending","restart menu has no Continue: true_ending","restart offers fresh journey: true_ending"]
S11_CHECKS mode=read_true_ending assertions=9 failures=["killed settlement cannot resume previous boundary: true_ending","restart menu has no Continue: true_ending","restart offers fresh journey: true_ending"] ember=1 reverse=
S11_CHILD_EXIT mode=read_true_ending pid=45164 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_true_ending_33080_57798459/project/s11_read_true_ending_33080.log
S11_CHILD_EXIT mode=kill_standard_descend pid=39444 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_descend_33080_80090665/project/s11_kill_standard_descend_33080.log
S11_FRESH_READ kind=standard_descend save_found=true assertions=9 failures=["killed settlement cannot resume previous boundary: standard_descend","restart menu has no Continue: standard_descend","restart offers fresh journey: standard_descend"]
S11_CHECKS mode=read_standard_descend assertions=9 failures=["killed settlement cannot resume previous boundary: standard_descend","restart menu has no Continue: standard_descend","restart offers fresh journey: standard_descend"] ember=1 reverse=
S11_CHILD_EXIT mode=read_standard_descend pid=42160 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_descend_33080_80090665/project/s11_read_standard_descend_33080.log
S11_NONBLOCK entry_usec=51114 delayed_worker_msec=400
S11_LEGACY_MENU continue=false deleted=true
S11_CHECKS mode=contracts assertions=25 failures=[] ember=1 reverse=
S11_CHILD_EXIT mode=contracts pid=38112 exit=0 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_contracts_33080_102340364/project/s11_contracts_33080.log
S11_SUPERVISOR assertions=42 failures=["real child exit: read_defeat","terminal assertions: read_defeat","real child exit: read_standard_clear","terminal assertions: read_standard_clear","real child exit: read_true_ending","terminal assertions: read_true_ending","real child exit: read_standard_descend","terminal assertions: read_standard_descend"] ember=1 reverse= visual=false
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

Handshake: `tower_s6_s11_defeat_33080_1573258`.

```ini
[kill]

pid=47064
durable_at_marker=false
assertions=12
failures=Array[String]([])
```

Handshake: `tower_s6_s11_standard_clear_33080_34941139`.

```ini
[kill]

pid=38008
durable_at_marker=false
assertions=12
failures=Array[String]([])
```

Handshake: `tower_s6_s11_standard_descend_33080_80090665`.

```ini
[kill]

pid=39444
durable_at_marker=false
assertions=14
failures=Array[String]([])
```

Handshake: `tower_s6_s11_true_ending_33080_57798459`.

```ini
[kill]

pid=53508
durable_at_marker=false
assertions=21
failures=Array[String]([])
```

## s11 / Ember 1 / blocking / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `s11_1_blocking_tower_ascent_settlement_no_resume.log`.

```text
S11_NONBLOCK entry_usec=859983 delayed_worker_msec=400
S11_LEGACY_MENU continue=false deleted=true
S11_CHECKS mode=contracts assertions=25 failures=["entry returns before delayed delete (300ms ceiling)"] ember=1 reverse=blocking
S11_CHILD_EXIT mode=contracts pid=38236 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_contracts_52736_4516878/project/s11_contracts_52736.log
S11_SUPERVISOR assertions=6 failures=["real child exit: contracts","terminal assertions: contracts"] ember=1 reverse=blocking visual=false
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## s11 / Ember 1 / boundary / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `s11_1_boundary_tower_ascent_settlement_no_resume.log`.

```text
S11_NONBLOCK entry_usec=36140 delayed_worker_msec=400
S11_LEGACY_MENU continue=false deleted=true
S11_CHECKS mode=contracts assertions=25 failures=["settlement export is empty"] ember=1 reverse=boundary
S11_CHILD_EXIT mode=contracts pid=42660 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_contracts_40012_1512011/project/s11_contracts_40012.log
S11_SUPERVISOR assertions=6 failures=["real child exit: contracts","terminal assertions: contracts"] ember=1 reverse=boundary visual=false
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## s11 / Ember 1 / menu / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `s11_1_menu_tower_ascent_settlement_no_resume.log`.

```text
S11_NONBLOCK entry_usec=39498 delayed_worker_msec=400
S11_LEGACY_MENU continue=false deleted=false
S11_CHECKS mode=contracts assertions=25 failures=["legacy menu never offers Continue","legacy menu offers fresh start","legacy menu requests durable tombstone"] ember=1 reverse=menu
S11_CHILD_EXIT mode=contracts pid=33532 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_contracts_44956_1748702/project/s11_contracts_44956.log
S11_SUPERVISOR assertions=6 failures=["real child exit: contracts","terminal assertions: contracts"] ember=1 reverse=menu visual=false
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## s11 / Ember 1 / no_wait / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `s11_1_no_wait_tower_ascent_settlement_no_resume.log`.

```text
S11_NONBLOCK entry_usec=53066 delayed_worker_msec=400
S11_LEGACY_MENU continue=false deleted=true
S11_CHECKS mode=contracts assertions=25 failures=["confirmation joins pending receipt before exit"] ember=1 reverse=no_wait
S11_CHILD_EXIT mode=contracts pid=46908 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_contracts_49316_1380448/project/s11_contracts_49316.log
S11_SUPERVISOR assertions=6 failures=["real child exit: contracts","terminal assertions: contracts"] ember=1 reverse=no_wait visual=false
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## s11 / Ember 1 / order / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `s11_1_order_tower_ascent_settlement_no_resume.log`.

```text
S11_NONBLOCK entry_usec=36074 delayed_worker_msec=400
S11_LEGACY_MENU continue=false deleted=true
S11_CHECKS mode=contracts assertions=25 failures=["record committed before request_delete"] ember=1 reverse=order
S11_CHILD_EXIT mode=contracts pid=6824 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_contracts_13780_1671864/project/s11_contracts_13780.log
S11_SUPERVISOR assertions=6 failures=["real child exit: contracts","terminal assertions: contracts"] ember=1 reverse=order visual=false
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## visual_defeat / Ember 0 / positive / tower_ascent_settlement_no_resume

Wrapper exit: `0`. Log: `visual_defeat_0__tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_defeat_48624_1601380/settlement_defeat.png
S11_CHILD_EXIT mode=kill_defeat pid=42792 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_48624_1601380/project/s11_kill_defeat_48624.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_defeat_48624_1601380/restart_menu_defeat.png
S11_FRESH_READ kind=defeat save_found=false assertions=12 failures=[]
S11_CHECKS mode=read_defeat assertions=12 failures=[] ember=0 reverse=
S11_CHILD_EXIT mode=read_defeat pid=54764 exit=0 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_48624_1601380/project/s11_read_defeat_48624.log
S11_SUPERVISOR assertions=10 failures=[] ember=0 reverse= visual=true
tower_ascent_settlement_no_resume_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

Handshake: `tower_s6_s11_defeat_48624_1601380`.

```ini
[kill]

pid=42792
durable_at_marker=true
assertions=16
failures=Array[String]([])
```

## visual_defeat / Ember 0 / confirm_only / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `visual_defeat_0_confirm_only_tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_defeat_17004_1732267/settlement_defeat.png
S11_CHILD_EXIT mode=kill_defeat pid=43756 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_17004_1732267/project/s11_kill_defeat_17004.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_defeat_17004_1732267/restart_menu_defeat.png
S11_FRESH_READ kind=defeat save_found=false assertions=12 failures=["killed settlement cannot resume previous boundary: defeat"]
S11_CHECKS mode=read_defeat assertions=12 failures=["killed settlement cannot resume previous boundary: defeat"] ember=0 reverse=confirm_only
S11_CHILD_EXIT mode=read_defeat pid=54484 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_17004_1732267/project/s11_read_defeat_17004.log
S11_SUPERVISOR assertions=10 failures=["real child exit: read_defeat","terminal assertions: read_defeat"] ember=0 reverse=confirm_only visual=true
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

Handshake: `tower_s6_s11_defeat_17004_1732267`.

```ini
[kill]

pid=43756
durable_at_marker=false
assertions=16
failures=Array[String]([])
```

## visual_defeat / Ember 0 / skip_only / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `visual_defeat_0_skip_only_tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_defeat_47248_2504682/settlement_defeat.png
S11_CHILD_EXIT mode=kill_defeat pid=29424 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_47248_2504682/project/s11_kill_defeat_47248.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_defeat_47248_2504682/restart_menu_defeat.png
S11_FRESH_READ kind=defeat save_found=true assertions=12 failures=["killed settlement cannot resume previous boundary: defeat","restart menu has no Continue: defeat","restart offers fresh journey: defeat"]
S11_CHECKS mode=read_defeat assertions=12 failures=["killed settlement cannot resume previous boundary: defeat","restart menu has no Continue: defeat","restart offers fresh journey: defeat"] ember=0 reverse=skip_only
S11_CHILD_EXIT mode=read_defeat pid=45288 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_47248_2504682/project/s11_read_defeat_47248.log
S11_SUPERVISOR assertions=10 failures=["real child exit: read_defeat","terminal assertions: read_defeat"] ember=0 reverse=skip_only visual=true
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

Handshake: `tower_s6_s11_defeat_47248_2504682`.

```ini
[kill]

pid=29424
durable_at_marker=false
assertions=16
failures=Array[String]([])
```

## visual_defeat / Ember 1 / positive / tower_ascent_settlement_no_resume

Wrapper exit: `0`. Log: `visual_defeat_1__tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_defeat_50992_1601380/settlement_defeat.png
S11_CHILD_EXIT mode=kill_defeat pid=35104 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_50992_1601380/project/s11_kill_defeat_50992.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_defeat_50992_1601380/restart_menu_defeat.png
S11_FRESH_READ kind=defeat save_found=false assertions=12 failures=[]
S11_CHECKS mode=read_defeat assertions=12 failures=[] ember=1 reverse=
S11_CHILD_EXIT mode=read_defeat pid=48308 exit=0 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_50992_1601380/project/s11_read_defeat_50992.log
S11_SUPERVISOR assertions=10 failures=[] ember=1 reverse= visual=true
tower_ascent_settlement_no_resume_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

Handshake: `tower_s6_s11_defeat_50992_1601380`.

```ini
[kill]

pid=35104
durable_at_marker=true
assertions=16
failures=Array[String]([])
```

## visual_defeat / Ember 1 / confirm_only / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `visual_defeat_1_confirm_only_tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_defeat_9844_1762803/settlement_defeat.png
S11_CHILD_EXIT mode=kill_defeat pid=53880 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_9844_1762803/project/s11_kill_defeat_9844.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_defeat_9844_1762803/restart_menu_defeat.png
S11_FRESH_READ kind=defeat save_found=false assertions=12 failures=["killed settlement cannot resume previous boundary: defeat"]
S11_CHECKS mode=read_defeat assertions=12 failures=["killed settlement cannot resume previous boundary: defeat"] ember=1 reverse=confirm_only
S11_CHILD_EXIT mode=read_defeat pid=51480 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_9844_1762803/project/s11_read_defeat_9844.log
S11_SUPERVISOR assertions=10 failures=["real child exit: read_defeat","terminal assertions: read_defeat"] ember=1 reverse=confirm_only visual=true
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

Handshake: `tower_s6_s11_defeat_9844_1762803`.

```ini
[kill]

pid=53880
durable_at_marker=false
assertions=16
failures=Array[String]([])
```

## visual_defeat / Ember 1 / skip_only / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `visual_defeat_1_skip_only_tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_defeat_49092_2509217/settlement_defeat.png
S11_CHILD_EXIT mode=kill_defeat pid=42344 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_49092_2509217/project/s11_kill_defeat_49092.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_defeat_49092_2509217/restart_menu_defeat.png
S11_FRESH_READ kind=defeat save_found=true assertions=12 failures=["killed settlement cannot resume previous boundary: defeat","restart menu has no Continue: defeat","restart offers fresh journey: defeat"]
S11_CHECKS mode=read_defeat assertions=12 failures=["killed settlement cannot resume previous boundary: defeat","restart menu has no Continue: defeat","restart offers fresh journey: defeat"] ember=1 reverse=skip_only
S11_CHILD_EXIT mode=read_defeat pid=29880 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_defeat_49092_2509217/project/s11_read_defeat_49092.log
S11_SUPERVISOR assertions=10 failures=["real child exit: read_defeat","terminal assertions: read_defeat"] ember=1 reverse=skip_only visual=true
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

Handshake: `tower_s6_s11_defeat_49092_2509217`.

```ini
[kill]

pid=42344
durable_at_marker=false
assertions=16
failures=Array[String]([])
```

## visual_standard_clear / Ember 0 / positive / tower_ascent_settlement_no_resume

Wrapper exit: `0`. Log: `visual_standard_clear_0__tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_standard_clear_51912_1607627/settlement_standard_clear.png
S11_CHILD_EXIT mode=kill_standard_clear pid=34212 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_clear_51912_1607627/project/s11_kill_standard_clear_51912.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_standard_clear_51912_1607627/restart_menu_standard_clear.png
S11_FRESH_READ kind=standard_clear save_found=false assertions=12 failures=[]
S11_CHECKS mode=read_standard_clear assertions=12 failures=[] ember=0 reverse=
S11_CHILD_EXIT mode=read_standard_clear pid=50576 exit=0 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_clear_51912_1607627/project/s11_read_standard_clear_51912.log
S11_SUPERVISOR assertions=10 failures=[] ember=0 reverse= visual=true
tower_ascent_settlement_no_resume_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

Handshake: `tower_s6_s11_standard_clear_51912_1607627`.

```ini
[kill]

pid=34212
durable_at_marker=true
assertions=16
failures=Array[String]([])
```

## visual_standard_clear / Ember 0 / defeat_only / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `visual_standard_clear_0_defeat_only_tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_standard_clear_46036_2358415/settlement_standard_clear.png
S11_CHILD_EXIT mode=kill_standard_clear pid=44880 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_clear_46036_2358415/project/s11_kill_standard_clear_46036.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_standard_clear_46036_2358415/restart_menu_standard_clear.png
S11_FRESH_READ kind=standard_clear save_found=true assertions=12 failures=["killed settlement cannot resume previous boundary: standard_clear","restart menu has no Continue: standard_clear","restart offers fresh journey: standard_clear"]
S11_CHECKS mode=read_standard_clear assertions=12 failures=["killed settlement cannot resume previous boundary: standard_clear","restart menu has no Continue: standard_clear","restart offers fresh journey: standard_clear"] ember=0 reverse=defeat_only
S11_CHILD_EXIT mode=read_standard_clear pid=53840 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_clear_46036_2358415/project/s11_read_standard_clear_46036.log
S11_SUPERVISOR assertions=10 failures=["real child exit: read_standard_clear","terminal assertions: read_standard_clear"] ember=0 reverse=defeat_only visual=true
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

Handshake: `tower_s6_s11_standard_clear_46036_2358415`.

```ini
[kill]

pid=44880
durable_at_marker=false
assertions=16
failures=Array[String]([])
```

## visual_standard_clear / Ember 1 / positive / tower_ascent_settlement_no_resume

Wrapper exit: `0`. Log: `visual_standard_clear_1__tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_standard_clear_37704_1608139/settlement_standard_clear.png
S11_CHILD_EXIT mode=kill_standard_clear pid=40200 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_clear_37704_1608139/project/s11_kill_standard_clear_37704.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_standard_clear_37704_1608139/restart_menu_standard_clear.png
S11_FRESH_READ kind=standard_clear save_found=false assertions=12 failures=[]
S11_CHECKS mode=read_standard_clear assertions=12 failures=[] ember=1 reverse=
S11_CHILD_EXIT mode=read_standard_clear pid=40528 exit=0 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_clear_37704_1608139/project/s11_read_standard_clear_37704.log
S11_SUPERVISOR assertions=10 failures=[] ember=1 reverse= visual=true
tower_ascent_settlement_no_resume_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

Handshake: `tower_s6_s11_standard_clear_37704_1608139`.

```ini
[kill]

pid=40200
durable_at_marker=true
assertions=16
failures=Array[String]([])
```

## visual_standard_clear / Ember 1 / defeat_only / tower_ascent_settlement_no_resume

Wrapper exit: `1`. Log: `visual_standard_clear_1_defeat_only_tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_standard_clear_14496_2350165/settlement_standard_clear.png
S11_CHILD_EXIT mode=kill_standard_clear pid=39736 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_clear_14496_2350165/project/s11_kill_standard_clear_14496.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_standard_clear_14496_2350165/restart_menu_standard_clear.png
S11_FRESH_READ kind=standard_clear save_found=true assertions=12 failures=["killed settlement cannot resume previous boundary: standard_clear","restart menu has no Continue: standard_clear","restart offers fresh journey: standard_clear"]
S11_CHECKS mode=read_standard_clear assertions=12 failures=["killed settlement cannot resume previous boundary: standard_clear","restart menu has no Continue: standard_clear","restart offers fresh journey: standard_clear"] ember=1 reverse=defeat_only
S11_CHILD_EXIT mode=read_standard_clear pid=51772 exit=1 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_clear_14496_2350165/project/s11_read_standard_clear_14496.log
S11_SUPERVISOR assertions=10 failures=["real child exit: read_standard_clear","terminal assertions: read_standard_clear"] ember=1 reverse=defeat_only visual=true
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

Handshake: `tower_s6_s11_standard_clear_14496_2350165`.

```ini
[kill]

pid=39736
durable_at_marker=false
assertions=16
failures=Array[String]([])
```

## visual_standard_descend / Ember 0 / positive / tower_ascent_settlement_no_resume

Wrapper exit: `0`. Log: `visual_standard_descend_0__tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_standard_descend_48088_1736123/settlement_standard_descend.png
S11_CHILD_EXIT mode=kill_standard_descend pid=37020 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_descend_48088_1736123/project/s11_kill_standard_descend_48088.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_standard_descend_48088_1736123/restart_menu_standard_descend.png
S11_FRESH_READ kind=standard_descend save_found=false assertions=12 failures=[]
S11_CHECKS mode=read_standard_descend assertions=12 failures=[] ember=0 reverse=
S11_CHILD_EXIT mode=read_standard_descend pid=51312 exit=0 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_descend_48088_1736123/project/s11_read_standard_descend_48088.log
S11_SUPERVISOR assertions=10 failures=[] ember=0 reverse= visual=true
tower_ascent_settlement_no_resume_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

Handshake: `tower_s6_s11_standard_descend_48088_1736123`.

```ini
[kill]

pid=37020
durable_at_marker=true
assertions=18
failures=Array[String]([])
```

## visual_standard_descend / Ember 1 / positive / tower_ascent_settlement_no_resume

Wrapper exit: `0`. Log: `visual_standard_descend_1__tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_standard_descend_15804_1758569/settlement_standard_descend.png
S11_CHILD_EXIT mode=kill_standard_descend pid=53312 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_descend_15804_1758569/project/s11_kill_standard_descend_15804.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_standard_descend_15804_1758569/restart_menu_standard_descend.png
S11_FRESH_READ kind=standard_descend save_found=false assertions=12 failures=[]
S11_CHECKS mode=read_standard_descend assertions=12 failures=[] ember=1 reverse=
S11_CHILD_EXIT mode=read_standard_descend pid=55184 exit=0 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_standard_descend_15804_1758569/project/s11_read_standard_descend_15804.log
S11_SUPERVISOR assertions=10 failures=[] ember=1 reverse= visual=true
tower_ascent_settlement_no_resume_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

Handshake: `tower_s6_s11_standard_descend_15804_1758569`.

```ini
[kill]

pid=53312
durable_at_marker=true
assertions=18
failures=Array[String]([])
```

## visual_true_ending / Ember 0 / positive / tower_ascent_settlement_no_resume

Wrapper exit: `0`. Log: `visual_true_ending_0__tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_true_ending_37532_2464708/settlement_true_ending.png
S11_CHILD_EXIT mode=kill_true_ending pid=41044 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_true_ending_37532_2464708/project/s11_kill_true_ending_37532.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_true_ending_37532_2464708/restart_menu_true_ending.png
S11_FRESH_READ kind=true_ending save_found=false assertions=12 failures=[]
S11_CHECKS mode=read_true_ending assertions=12 failures=[] ember=0 reverse=
S11_CHILD_EXIT mode=read_true_ending pid=51556 exit=0 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_true_ending_37532_2464708/project/s11_read_true_ending_37532.log
S11_SUPERVISOR assertions=10 failures=[] ember=0 reverse= visual=true
tower_ascent_settlement_no_resume_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

Handshake: `tower_s6_s11_true_ending_37532_2464708`.

```ini
[kill]

pid=41044
durable_at_marker=true
assertions=25
failures=Array[String]([])
```

## visual_true_ending / Ember 1 / positive / tower_ascent_settlement_no_resume

Wrapper exit: `0`. Log: `visual_true_ending_1__tower_ascent_settlement_no_resume.log`.

```text
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_true_ending_16528_2455069/settlement_true_ending.png
S11_CHILD_EXIT mode=kill_true_ending pid=39944 exit=-1 killed=true log=C:/Users/woduq/AppData/Local/tower_s6_s11_true_ending_16528_2455069/project/s11_kill_true_ending_16528.log
S11_VULKAN_CAPTURE C:/Users/woduq/AppData/Roaming/tower_s6_s11_true_ending_16528_2455069/restart_menu_true_ending.png
S11_FRESH_READ kind=true_ending save_found=false assertions=12 failures=[]
S11_CHECKS mode=read_true_ending assertions=12 failures=[] ember=1 reverse=
S11_CHILD_EXIT mode=read_true_ending pid=43876 exit=0 killed=false log=C:/Users/woduq/AppData/Local/tower_s6_s11_true_ending_16528_2455069/project/s11_read_true_ending_16528.log
S11_SUPERVISOR assertions=10 failures=[] ember=1 reverse= visual=true
tower_ascent_settlement_no_resume_smoke: ok
Smoke summary: PASS=1 FAIL=0 TOTAL=1
```

Handshake: `tower_s6_s11_true_ending_16528_2455069`.

```ini
[kill]

pid=39944
durable_at_marker=true
assertions=25
failures=Array[String]([])
```
