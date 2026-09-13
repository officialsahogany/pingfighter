extends SceneTree

const IconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const OUTPUT := "res://../docs/qa_evidence/ricochet_slash_20260914/08_icons_32_96px.png"

class IconCanvas:
	extends Node2D
	var icons := IconRenderer.new()
	var successful_draws := 0
	func _draw() -> void:
		successful_draws = 0
		draw_rect(Rect2(0, 0, 760, 750), Color(0.035, 0.06, 0.10))
		draw_string(ThemeDB.fallback_font, Vector2(32, 40), "RS1 rev1 / production icon renderer / 32px and 96px", HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
		for row in range(2):
			var skill_id := "ricochet_slash" if row == 0 else "unlock_ricochet_slash"
			var top := 130.0 + row * 260.0
			draw_string(ThemeDB.fallback_font, Vector2(32, top - 28), skill_id, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
			for column in range(4):
				var size := 32.0 if column % 2 == 0 else 96.0
				var rect := Rect2(50.0 + column * 170.0, top, size, size)
				var light := column >= 2
				draw_rect(rect.grow(12), Color(0.82,0.83,0.84) if light else Color(0.02,0.03,0.05))
				if icons.draw_icon(self, skill_id, rect):
					successful_draws += 1
				draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, size + 38), "%dpx" % int(size), HORIZONTAL_ALIGNMENT_LEFT, -1, 16)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("RS1 icon QA requires windowed Vulkan")
		quit(1)
		return
	root.size = Vector2i(760, 750)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var canvas := IconCanvas.new()
	for skill_id in ["ricochet_slash", "unlock_ricochet_slash"]:
		if not canvas.icons.has_icon(skill_id):
			push_error("RS1 icon QA missing production source: " + skill_id)
			canvas.free()
			quit(1)
			return
	root.add_child(canvas)
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	if canvas.successful_draws != 8 or capture.save_png(ProjectSettings.globalize_path(OUTPUT)) != OK:
		push_error("RS1 icon draw or capture failed")
		quit(1)
		return
	print("RS1_ICON_QA draws=8 sizes=32,96 view=760x750 output=" + OUTPUT)
	print("ricochet_slash_icon_qa: ok")
	quit(0)
