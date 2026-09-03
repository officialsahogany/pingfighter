extends SceneTree

# Behavioral seal for the guardian-portrait prewarm cache commit.
#
# draw_guardian_portrait() is cache-only by design: on a miss it returns false
# and every consumer (tower spring capsule, runtime perk overlay) falls back to
# its procedural symbol. That makes the prewarm job's CACHE COMMIT the only
# thing standing between a prewarmed portrait and an empty teal circle.
#
# e30bce2d3 moved the texture harvest behind a LOADED barrier and left the
# branch calling _touch_texture() alone, which only reads width/height. The
# cache stayed empty, _get_imported_texture() lost its last caller, and all
# three spring capsules rendered the fallback. The pre-existing seal only
# grepped the source for the strings '"guardian_portrait":' and
# "_get_imported_texture" -- both still present -- so it could not see it.
#
# This seal therefore asserts BEHAVIOR: after the real prewarm runs to
# completion, draw_guardian_portrait() must report a real draw from inside a
# tree-attached _draw().

const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")

const PORTRAIT_RECT := Rect2(Vector2(40.0, 60.0), Vector2(120.0, 150.0))
# One prewarm step per frame; the portrait job polls a threaded load whose own
# ceiling is 15s, so this bound only has to outlive that.
const PREWARM_FRAME_GUARD := 1800

var _failures: Array[String] = []


class PortraitDrawProbe:
	extends Node2D

	var renderer: Object = null
	var pet_id := ""
	var rect := Rect2()
	var drew := false
	var draw_calls := 0

	func _draw() -> void:
		draw_calls += 1
		if renderer == null:
			return
		drew = bool(renderer.draw_guardian_portrait(self, pet_id, rect))


func _init() -> void:
	root.call_deferred("add_child", _make_runner())


func _make_runner() -> Node:
	var runner := Node.new()
	runner.name = "GuardianPortraitPrewarmRunner"
	runner.tree_entered.connect(_run, CONNECT_ONE_SHOT)
	return runner


func _run() -> void:
	_verify_prewarm_commits_portrait_to_cache()
	_finish()


func _collect_portrait_pet_ids() -> Array[String]:
	# EVERY pet with a cutin_art path, not just the first. The prewarm job list
	# enqueues a guardian_portrait job for each of them, so each must draw after
	# prewarm. Sampling one pet hides the bug: a portrait path that some other
	# job happens to load as a side effect lands in the cache anyway, and the
	# spring still shows three empty capsules.
	var ids: Array[String] = []
	for pet_id in LingpetCatalog.get_debug_pet_ids():
		var normalized := str(pet_id)
		if str(LingpetCatalog.get_visual_path(normalized, "cutin_art")) != "":
			ids.append(normalized)
	return ids


func _verify_prewarm_commits_portrait_to_cache() -> void:
	var pet_ids := _collect_portrait_pet_ids()
	_expect(not pet_ids.is_empty(), "catalog should expose guardians with cutin_art portraits")
	if pet_ids.is_empty():
		return

	var renderer: Object = RuntimePerkIconRenderer.new()
	var probe := PortraitDrawProbe.new()
	probe.renderer = renderer
	probe.pet_id = pet_ids[0]
	probe.rect = PORTRAIT_RECT
	root.add_child(probe)

	# Negative leg first: without prewarm the cache is empty and the consumer
	# must fall back. This is what the live spring screen showed.
	probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(probe.draw_calls > 0, "probe should have drawn at least once before prewarm")
	_expect(
		not probe.drew,
		"cache-only portrait draw should report a fallback before prewarm"
	)

	# Drive the REAL stepped prewarm the way production does: one step per
	# frame. The portrait job polls a threaded load, so a tight busy-loop would
	# starve the loader thread instead of waiting for it. Bounded so a stalled
	# harvest can never hang the smoke.
	var frames := 0
	var prewarm_done := false
	while frames < PREWARM_FRAME_GUARD:
		if renderer.prewarm_assets_step():
			prewarm_done = true
			break
		frames += 1
		await process_frame
	_expect(
		prewarm_done,
		"prewarm should complete within %d frames (label=%s)"
			% [PREWARM_FRAME_GUARD, str(renderer.get_prewarm_assets_debug_label())]
	)
	if not prewarm_done:
		probe.queue_free()
		return

	# Positive leg over EVERY prewarmed portrait. The prewarm job list enqueues
	# one guardian_portrait job per pet, so a pet that still falls back is a
	# cache commit the job never made.
	var missing: Array[String] = []
	for pet_id in pet_ids:
		probe.pet_id = pet_id
		probe.drew = false
		probe.queue_redraw()
		await process_frame
		await process_frame
		if not probe.drew:
			missing.append("%s(%s)" % [pet_id, str(renderer.get_guardian_portrait_path(pet_id))])
	_expect(
		missing.is_empty(),
		"every prewarmed guardian portrait must draw; a harvest without a cache "
		+ "commit leaves the consumer on its procedural fallback. missing %d/%d: %s"
			% [missing.size(), pet_ids.size(), ", ".join(missing)]
	)

	probe.queue_free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("guardian_portrait_prewarm_cache_commit_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
