extends SceneTree

const Actor := preload("res://scripts/stages/stage3/stage3_actor_renderer.gd")
const Controller := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const MonkeyHud := preload("res://scripts/tower_ascent/tower_monkey_skill_hud_renderer.gd")
const Banana := preload("res://scripts/stages/stage2/stage2_monkey_banana_event.gd")
const Cursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")
const NAMES := ["playfield_renderer", "player_renderer", "boss_renderer", "variant_boss_renderer", "alice_mirror_presentation", "skill_effect_renderer", "commando_firearm_renderer"]
var _rows: Array[Dictionary] = []
var _failed := false

class PlayfieldCapture extends Node2D:
	var renderer: Object
	func _draw() -> void:
		renderer.draw(self, {"width": 1334.0, "height": 750.0, "render_scale": 1.0, "current_msec": 0}, Vector2.ZERO, null)

func _init() -> void:
	_run.call_deferred()

func _label(owner: Object) -> String:
	return str(owner.get_prewarm_debug_label()) if owner.has_method("get_prewarm_debug_label") else "unlabelled"

func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var baseline := OS.get_environment("STAGE_TRANSITION_PROBE_BASELINE") == "1"
	var actor: Object = load("res://.godot/stage_transition_baseline/scripts/stages/stage3/stage3_actor_renderer.gd").new() if baseline else Actor.new()
	var controller: Object = load("res://.godot/stage_transition_baseline/scripts/core/battle_boot_resource_prewarm_controller.gd").new() if baseline else Controller.new()
	var getter := func(key: String) -> Object: return actor if key == "stage3_actor_renderer" else null
	var done := false
	for call_index in range(5000):
		var index := int(actor.get("_prewarm_step_index"))
		var sub_name: String = NAMES[mini(index, NAMES.size() - 1)]
		var sub: Object = actor.get(sub_name)
		var started := Time.get_ticks_usec()
		done = controller.prewarm_stage3_playfield_resources_step(getter)
		var elapsed := Time.get_ticks_usec() - started
		_rows.append({"owner": sub_name, "label": _label(sub), "usec": elapsed, "call": call_index})
		if elapsed >= 50000:
			print("PREWARM_OVER_50MS owner=%s label=%s ms=%.3f" % [sub_name, _label(sub), elapsed / 1000.0])
		if done:
			break
		await process_frame
	_failed = not done
	var rig: Object = actor.playfield_renderer.get("_center_seal_rig")
	for key in ["sealed_plate", "awakened_body", "awakened_aura", "tail_bell"]:
		if not rig.get(key) is CompressedTexture2D:
			push_error("Missing imported rig plate at production completion: " + key)
			_failed = true
	print("PREWARM_RIG_IMPORTED plates=4 ready=%s" % rig.is_ready())
	for owner: Object in [MonkeyHud.new(), Banana.new()]:
		var is_banana := owner is Banana
		for call_index in range(5000):
			var started := Time.get_ticks_usec()
			done = owner.prewarm_projectile_assets_step() if is_banana else owner.prewarm_assets_step()
			_rows.append({"owner": "monkey_projectiles" if is_banana else "monkey_cards", "label": _label(owner), "usec": Time.get_ticks_usec() - started, "call": call_index})
			if done:
				break
			await process_frame
		_failed = _failed or not done
	# Focused production playfield capture, distinct from the full battle-scene QA.
	if DisplayServer.get_name() != "headless":
		root.content_scale_size = Vector2i(1920, 1080)
		var canvas := PlayfieldCapture.new()
		canvas.renderer = actor.playfield_renderer
		canvas.position = Vector2(126.25, 71.25)
		canvas.scale = Vector2(1.25, 1.25)
		root.add_child(canvas)
		await process_frame
		await RenderingServer.frame_post_draw
		var capture_path := OS.get_environment("STAGE_TRANSITION_PROBE_OUTPUT").get_base_dir().path_join("playfield.png")
		_failed = root.get_texture().get_image().save_png(capture_path) != OK or _failed
		print("PREWARM_PLAYFIELD_CAPTURE path=" + capture_path)
		canvas.queue_free()
		await process_frame
	var totals: Dictionary = {}
	for row in _rows:
		var stat: Dictionary = totals.get(row.owner, {"calls": 0, "total_usec": 0, "max_usec": 0, "label": ""})
		stat.calls += 1
		stat.total_usec += row.usec
		if row.usec > stat.max_usec:
			stat.max_usec = row.usec
			stat.label = row.label
		totals[row.owner] = stat
	for key in totals:
		print("PREWARM_RESULT owner=%s data=%s" % [key, JSON.stringify(totals[key])])
	var output := OS.get_environment("STAGE_TRANSITION_PROBE_OUTPUT")
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		file.store_string(JSON.stringify({"totals": totals, "rows": _rows, "failed": _failed}, "\t"))
	actor = null
	controller = null
	rig = null
	Cursor.cancel_all_and_wait()
	await process_frame
	await process_frame
	if not _failed:
		print("stage_transition_prewarm_probe: ok")
	quit(1 if _failed else 0)
