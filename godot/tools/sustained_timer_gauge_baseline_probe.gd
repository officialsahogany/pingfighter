extends SceneTree

const Smoke := preload("res://tests/sustained_timer_gauge_unified_smoke.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var surface := Smoke.Surface.new()
	surface.active = load("res://.godot/fb23_d1_baseline/active.gd").new()
	surface.recovery = load("res://.godot/fb23_d1_baseline/recovery.gd").new()
	surface.active.prewarm_assets()
	while not surface.recovery.prewarm_step():
		pass
	surface.route = "mixed"
	root.add_child(surface)
	await process_frame
	await process_frame
	var count: int = surface.draw_count
	var recovery_ops := int(surface.recovery.gauge_draw_ops) / maxi(1, count)
	var active_ops := int(surface.active.gauge_draw_ops) / maxi(1, count)
	var ok: bool = count > 0 and recovery_ops == 21 and active_ops == 32
	print("SUSTAINED_BASELINE_RESULT base=2757034e8 recovery=", recovery_ops,
		" holy_barrier=", active_ops / 2, " magnet_field=", active_ops / 2, " total=", recovery_ops + active_ops)
	surface.queue_free()
	await process_frame
	print("sustained_timer_gauge_baseline_probe: ok" if ok else "sustained_timer_gauge_baseline_probe: FAILED")
	quit(0 if ok else 1)
