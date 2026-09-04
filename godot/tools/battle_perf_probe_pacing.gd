extends RefCounted


static func loading_is_active(scene: Node) -> bool:
	if scene == null or not scene.has_method("_finish_loading_frame_pacing"):
		return false
	var pacing: Object = scene.get("_loading_frame_pacing")
	return pacing != null and pacing.is_active()


static func apply_pin(scene: Node, fps: int, physics_ticks: int) -> bool:
	var loading_active := loading_is_active(scene)
	# Do not replace the loading owner's cap, even for a single polling frame.
	if not loading_active and Engine.max_fps != fps:
		Engine.max_fps = fps
	if Engine.physics_ticks_per_second != physics_ticks:
		Engine.physics_ticks_per_second = physics_ticks
	return loading_active
