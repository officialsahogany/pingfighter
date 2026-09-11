extends SceneTree

const Host := preload("res://scripts/tower_ascent/tower_guardian_spring_ritual_fx_host.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const CENTER := Vector2(380.0, 330.0)
var failures: Array[String] = []
var assertions := 0


class DrawProbe:
	extends Node2D
	var renderer: Object
	var host: Node2D
	var wrong_parent_visible := false
	var phase := "ascend"
	var draws := 0

	func _draw() -> void:
		draws += 1
		renderer.call("_sync_guardian_spring_ritual_fx", self, {
			"ritual_fx_host": host, "phase": phase, "operation": "palm",
			"phase_progress": 0.35, "ritual_elapsed_sec": 0.5,
			"content_scale": 1.0,
			"confirmation_panel_rect": Rect2(140, 460, 480, 140),
		}, CENTER)
		wrong_parent_visible = wrong_parent_visible or (host.visible and host.get_parent() != self)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var host := Host.new()
	host.prewarm_pipeline()
	expect(host.is_route_ready(), "production host prewarmed")
	var canvas := DrawProbe.new()
	canvas.position = Vector2(97, 61)
	canvas.renderer = Renderer.new()
	canvas.host = host
	root.add_child(canvas)
	for phase: String in ["ascend", "reveal", "confirm", "absorb", "impact"]:
		canvas.phase = phase
		for frame in range(3):
			canvas.queue_redraw()
			await process_frame
			await process_frame
			host.ripple_lead = 0.4
			host.ripple_trail = 0.4
			verify_positions(host, canvas, phase, frame)
	expect(canvas.draws >= 15, "production renderer executed for every phase frame")
	expect(not canvas.wrong_parent_visible, "never visible before canvas attachment")
	host.sync_ritual({"phase": "ascend", "operation": "palm"})
	expect(not host.visible, "missing center retires instead of drawing at origin")
	host.sync_ritual({"phase": "ascend", "operation": "palm", "center": "invalid"})
	expect(not host.visible, "non-vector center fails closed")
	host.sync_ritual({"phase": "ascend", "operation": "palm", "center": Vector2(NAN, 330)})
	expect(not host.visible, "non-finite center fails closed")
	host.reset_host()
	expect(not host.visible, "reset hides all retained pieces")
	host.detach_from_parent()
	host.free()
	canvas.free()
	for failure in failures:
		print("FAIL: ", failure)
	print("feedback24_e_spring_origin_smoke: PASS=%d FAIL=%d" % [assertions - failures.size(), failures.size()])
	if failures.is_empty():
		print("feedback24_e_spring_origin_smoke: ok")
	quit(0 if failures.is_empty() else 1)


func verify_positions(host: Node2D, canvas: Node2D, phase: String, frame: int) -> void:
	var expected := canvas.to_global(CENTER)
	for child: Node in host.get_children():
		if child is Sprite2D:
			var sprite := child as Sprite2D
			var bounds := sprite.global_transform * sprite.get_rect()
			var allowed := Rect2(expected - Vector2(400, 400), Vector2(800, 800))
			expect(allowed.encloses(bounds), "%s frame=%d %s AABB inside ritual bounds" % [phase, frame, sprite.name])
			if str(sprite.name).begins_with("SpringRipple"):
				print("FB24_E1_FRAME phase=%s frame=%d node=%s local=%s global=%s expected=%s" % [phase, frame, sprite.name, sprite.position, sprite.global_position, expected])
				expect(sprite.global_position.distance_to(expected) < 0.01, "%s frame=%d ripple anchored to statue" % [phase, frame])
			if sprite.modulate.a > 0.001:
				expect(sprite.global_position.length() > 64, "%s frame=%d no visible origin sprite" % [phase, frame])


func expect(value: bool, label: String) -> void:
	assertions += 1
	if not value:
		failures.append(label)
