extends SceneTree

const Overlay := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const ChoiceLayout := preload("res://scripts/characters/runtime_perk_choice_layout.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
var output_dir := "user://fb24_d_qa/"

class Sheet:
	extends Control
	var owned: Texture2D
	var reward: Texture2D
	var icon: Texture2D
	var panel: Rect2
	var slots: Array[Rect2] = []
	var count := 2
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#182024"))
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(60, 65), "FB24 D - actual pixels / candidate sockets, no production wiring", HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
		for i in range(3):
			var cell := Rect2(60 + i * 120, 105, 85, 85)
			draw_texture_rect(owned, cell, false)
			if i > 0:
				draw_texture_rect(icon, cell.grow(-9), false)
			draw_string(font, cell.position + Vector2(0, 112), "85 px", HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		draw_string(font, Vector2(panel.position.x, panel.position.y - 30), "Reward sockets: production panel and six-slot geometry / %d filled" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
		draw_rect(panel, Color("#0b1116"))
		for i in range(slots.size()):
			var cell := slots[i]
			var scale := minf(cell.size.x / reward.get_width(), cell.size.y / reward.get_height())
			var extent := reward.get_size() * scale
			var art := Rect2(cell.get_center() - extent * 0.5, extent)
			draw_texture_rect(reward, art, false)
			if i < count:
				# Preserve production icon dimensions; propose centering in the new ring.
				var inner := cell.grow(-6)
				var diameter := minf(inner.size.x, inner.size.y * 0.66)
				var icon_rect := Rect2(art.get_center() - Vector2.ONE * diameter * 0.5, Vector2.ONE * diameter)
				draw_texture_rect(icon, icon_rect, false)
				draw_string(font, Vector2(cell.position.x, cell.end.y + 24), "%.1f x %.1f" % [cell.size.x, cell.size.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 16)

func _initialize() -> void:
	if not OS.get_environment("FB24_D_EVIDENCE_DIR").is_empty():
		output_dir = OS.get_environment("FB24_D_EVIDENCE_DIR").trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(output_dir)
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(2020, 1246)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var sheet := Sheet.new()
	sheet.size = Vector2(root.size)
	sheet.owned = Loader.load_imported_texture("res://assets/ui/hud/fb24_d/owned_mugong_socket_imagegen_v1.png")
	sheet.reward = Loader.load_imported_texture("res://assets/ui/hud/fb24_d/reward_upgrade_socket_imagegen_v1.png")
	sheet.icon = Loader.load_imported_texture("res://assets/sprites/perks/common_swiftness_perk_icon.png")
	var layout: Dictionary = ChoiceLayout.new().build_layout(Vector2(root.size), 4, true)
	sheet.panel = layout["panel_rect"]
	var owner := Overlay.new()
	var receipt: Array = []
	for i in range(6):
		var cell: Rect2 = owner._get_status_slot_rect(sheet.panel, i, 6)
		assert(sheet.panel.encloses(cell))
		sheet.slots.append(cell)
		receipt.append([cell.position.x, cell.position.y, cell.size.x, cell.size.y])
	root.add_child(sheet)
	for count in [2, 0]:
		sheet.count = count
		sheet.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var capture := root.get_texture().get_image()
		assert(capture.get_size() == Vector2i(2020, 1246))
		assert(capture.save_png(output_dir + "sockets_aligned_%d_of_6.png" % count) == OK)
	var file := FileAccess.open(output_dir + "socket_geometry.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"viewport": [2020,1246], "owned_cell": [85,85], "reward_cells": receipt, "production_wiring": false}, "\t"))
	file.close()
	print("fb24_d_socket_visual_qa: ok 85px + production 6-cell geometry; 2/6 and 0/6")
	quit(0)
