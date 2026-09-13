extends RefCounted


static func resolve(owner: Object, registry: Object) -> Dictionary:
	var builder: Object = registry.get_instance("battle_draw_context")
	var router: Object = registry.get_instance("stage_runtime_router")
	if builder == null or router == null:
		return {}
	var scene: Dictionary = builder.build_scene_context(owner, Vector2.ZERO, registry)
	var deps: Dictionary = builder.build_scene_deps(
		registry, registry.get_instance("battle_feedback_state"),
		registry.get_cached_instance("smasher_power_smash_state") if registry.has_method("get_cached_instance") else null, scene)
	var context: Dictionary = builder.build_actor_context(scene, deps)
	var actor: Object = router.get_instance(registry, int(scene.get("current_stage", 1)), "actor_renderer")
	if actor == null or not actor.has_method("get_boss_soul_renderer"):
		return {}
	var renderer: Object = actor.get_boss_soul_renderer(context)
	if not is_instance_valid(renderer) or not _has_boss_texture(renderer, context):
		return {}
	# Only presentation flags change; defeat frame, atlas, flip and placement
	# remain those of the actual actor. No resource lookup in snapshot _draw.
	context["boss_soul_snapshot"] = true
	context["boss_soul_ascension_hidden"] = false
	var boss_pos: Vector2 = context.get("boss_pos", Vector2.ZERO)
	var paddle: Vector2 = context.get("boss_paddle_size", Vector2(100, 40))
	var center := boss_pos + Vector2(paddle.x * 0.5, float(context.get("boss_hitbox_height", paddle.y)) * 0.5 + 34.0)
	var draw_size: Vector2 = context.get("boss_sprite_draw_size", Vector2(200, 200))
	return {"renderer": renderer, "context": context, "center": center, "draw_size": draw_size}


static func _has_boss_texture(renderer: Object, context: Dictionary) -> bool:
	for key: Variant in context:
		if str(key).begins_with("boss_") and context[key] is Texture2D:
			return true
	# Some stages own prewarmed sheets directly (Ponk/Hongryun and variants).
	# Read declared properties only; never call an asset getter that may load.
	for property: Dictionary in renderer.get_property_list():
		var key := str(property.name)
		if "sheet" in key or "texture" in key:
			var value: Variant = renderer.get(key)
			if value is Texture2D:
				return true
			if value is Dictionary:
				for texture: Variant in value.values():
					if texture is Texture2D:
						return true
	return false
