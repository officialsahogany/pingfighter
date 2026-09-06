extends SceneTree
# expect-zero-object-leaks

const Renderer := preload("res://scripts/stages/stage2/stage2_variant_boss_renderer.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	for attach_then_detach in [false, true]:
		var renderer: Object = Renderer.new()
		renderer.prewarm_assets()
		var host: Node = renderer.get("_arachne_web_fx_host")
		var host_ref: WeakRef = weakref(host)
		if host.get_child_count() == 0:
			_failures.append("production prewarm must build the web node pool")
		if attach_then_detach:
			root.add_child(host)
			renderer.clear_transient_canvas_items()
			if host.get_parent() != null or not is_instance_valid(host):
				_failures.append("transient clear must retain the detached reusable pool")
		host = null
		renderer = null
		if host_ref.get_ref() != null:
			_failures.append("retired renderer retained its detached web pool")
			# Negative leg cleanup keeps test-owned nodes from masking the failure.
			host_ref.get_ref().free()
	if _failures.is_empty():
		print("stutter_f_stage2_web_retirement_smoke: ok")
	else:
		for failure in _failures:
			push_error(failure)
	quit(0 if _failures.is_empty() else 1)
