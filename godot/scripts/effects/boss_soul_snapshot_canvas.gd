extends Node2D

var renderer: Object
var actor_context: Dictionary = {}
var capture_count := 0
var _pending := false


func capture(source: Object, context: Dictionary, center: Vector2) -> void:
	renderer = source
	actor_context = context
	position = Vector2(256, 256) - center
	_pending = true
	queue_redraw()


func clear_snapshot() -> void:
	_pending = false
	renderer = null
	actor_context = {}


func _draw() -> void:
	if _pending and is_instance_valid(renderer):
		_pending = false
		# Production boss renderer and pose selection; no highlight walk fallback.
		renderer.draw(self, actor_context, Vector2.ZERO)
		capture_count += 1
