extends RefCounted

const DialogueRenderer := preload("res://scripts/tower_ascent/tower_rpg_dialogue_renderer.gd")


static func draw(canvas: CanvasItem, presentation: Dictionary, context: Dictionary) -> void:
	var result: Dictionary = presentation.get("prayer_result", {})
	if not bool(result.get("active", false)):
		return
	var dialogue: Dictionary = result.get("rpg_dialogue", {})
	if bool(dialogue.get("enabled", false)):
		# The host excludes the whole chrome canvas, including transparent art.
		# Continue its dark underlay here so that exclusion never reveals a bright rectangle.
		canvas.draw_rect(dialogue.get("dialogue_chrome_rect", Rect2()), Color(0.01, 0.04, 0.035, float(result.get("veil_alpha", 0.0))))
	var portrait_rect: Rect2 = result.get("portrait_rect", Rect2())
	var host: Node2D = presentation.get("ritual_fx_host", null)
	if is_instance_valid(host):
		host.sync_on_canvas(canvas, {
			"phase": "prayer_result", "operation": "prayer",
			"ritual_elapsed_sec": result.get("t", 0.0),
			"content_scale": presentation.get("content_scale", 1.0),
			"center": portrait_rect.get_center(), "prayer_result": result,
			"dialogue_chrome_rect": dialogue.get("dialogue_chrome_rect", Rect2()) if bool(dialogue.get("enabled", false)) else Rect2(),
		})
	if bool(dialogue.get("enabled", false)):
		DialogueRenderer.draw(canvas, dialogue, bool(context.get("node_modal_static_hud_lod", false)), true,
			context.get("rpg_dialogue_chrome_assets", {}), Color("fff8e2"), true)
