extends RefCounted

class Canvas extends Node2D:
	var floor_renderer: Object
	var hud_renderer: Object
	var variant_renderer: Object
	var context: Dictionary
	func _draw() -> void:
		draw_set_transform(context.game_offset, 0.0, Vector2.ONE * context.render_scale)
		floor_renderer.draw(self, context, Vector2.ZERO)
		variant_renderer.draw(self, context)
		draw_set_transform(Vector2.ZERO)
		hud_renderer.draw(self, context)

func build(tree: SceneTree, prefix: String, context: Dictionary) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 800)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var canvas := Canvas.new()
	# Freeze wall-clock motion in both renderers for a same-frame pixel comparison.
	var script := GDScript.new()
	script.source_code = "extends \"" + prefix + "stage2_playfield_renderer.gd\"\nfunc _tick_delta() -> float:\n\treturn 0.0\n"
	assert(script.reload() == OK)
	canvas.floor_renderer = script.new()
	canvas.floor_renderer.prewarm_assets()
	canvas.floor_renderer.time_sec = 4.0
	canvas.hud_renderer = load(prefix + "stage2_boss_skill_hud_renderer.gd").new()
	canvas.hud_renderer.prewarm_assets()
	canvas.variant_renderer = load(prefix + "stage2_variant_boss_renderer.gd").new()
	canvas.variant_renderer.prewarm_assets()
	canvas.context = context.duplicate(true)
	tree.root.add_child(viewport)
	viewport.add_child(canvas)
	return viewport
