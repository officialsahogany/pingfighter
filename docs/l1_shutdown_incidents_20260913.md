# L1 shutdown incidents (separate follow-up)

These are excluded from L1 rev1-b. Original evidence is retained in
`D:/tmp/l1_rev1_20260913/`; no shutdown workaround belongs in production L1.

## ObjectDB native request lifetime

Godot 4.6.2, a standalone native ResourceLoader probe with no game scene:
no requests, synchronous loads, ordinary terminal harvest, and subthreads
controls had zero warnings. Abandoning four requests left four refcount-zero
RefCounted objects. Requesting and immediately harvesting 1,000 terminal
requests left 997 (packaged repeat 998). One frame of delay left 140; a 2 ms
settle left zero once and four on a repeat. A sleep is not a reliable fix.

The native LoadToken inherits RefCounted. The worker releases its reference
with `unreference()`; `load_threaded_get` deletes the token only when it releases
the last reference. This explains the minimal native reproduction; individual
objects in the complete game have not been mapped to these tokens.

Repro owners: `godot/tools/l1_threaded_token_probe.gd` and
`godot/tools/run_l1_threaded_token_probe.ps1`. Retain all controls and outliers.
Engine source: Godot 4.6.2 `core/io/resource_loader.cpp` lines 448, 728-736;
`core/io/resource_loader.h` LoadToken declaration.

## Guardian Spring synchronous exit crash

`d1_rev6_l1_rev1_off08` used the actual ApplicationQuitCoordinator while the
battle scene remained alive. Transition frames were collected, but process
exit was -1073740940; this is not a successful complete performance leg.

Observed teardown chain: battle_scene_teardown_lifecycle.exit_tree ->
gameplay_module_registry.clear_all -> script_instance_cache.clear_all ->
tower_guardian_spring_presentation_state._notification (90-91) ->
tower_guardian_spring_ritual_fx_host.detach_from_parent (363). Errors report
parent-busy removal/free and CanvasItem access, followed by the native crash.

The rev1-b transition harness returns to the existing M7 deferred scene release.
It is not a test of production shutdown and does not claim either incident fixed.
