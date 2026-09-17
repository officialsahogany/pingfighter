extends SceneTree

const PATHS := [
	"res://assets/sprites/perks/accepted/feedback28/smasher_nimbus_ride_manual_icon.png",
	"res://assets/ui/hud/accepted/feedback28/scoreboard_defeat_skull.png",
	"res://assets/sprites/perks/accepted/feedback28/samra_mansang_perk_icon.png",
	"res://assets/sprites/perks/accepted/feedback28/samra_mansang_perk_icon_sheet.png",
]
const SIZES := [Vector2i(256, 256), Vector2i(512, 512), Vector2i(128, 128), Vector2i(1024, 128)]

class Board:
	extends Node2D
	var textures: Array[Texture2D] = []
	var frame_index := 0
	func _draw() -> void:
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(0, 0, 1280, 840), Color("111723"))
		var labels := ["C6-9 Nimbus manual / 256", "C7-14 Defeat skull / 512", "D1-2 Samra seal / 128"]
		for index in range(3):
			var origin := Vector2(18 + index * 420, 50)
			draw_string(font, origin - Vector2(0, 18), labels[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
			for light in range(2):
				var tile := Rect2(origin + Vector2(light * 196, 0), Vector2(188, 176))
				draw_rect(tile, Color("e9dec8") if light == 1 else Color("1d2635"))
				draw_texture_rect(textures[index], Rect2(tile.position + Vector2(30, 14), Vector2(128, 128)), false)
				for small_index in range(3):
					var size_px: int = [24, 32, 42][small_index]
					draw_texture_rect(textures[index], Rect2(tile.position + Vector2(12 + small_index * 58, 143), Vector2.ONE * size_px * 0.65), false)
			# Exact 24/32/64 px, no scaling label ambiguity.
			for size_index in range(3):
				var size_px: int = [24, 32, 64][size_index]
				draw_texture_rect(textures[index], Rect2(origin + Vector2(20 + size_index * 112, 186), Vector2.ONE * size_px), false)
		draw_string(font, Vector2(18, 324), "8 x 128px cells / fixed alpha and hanji shell / 250ms recommended", HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
		for index in range(8):
			var source := Rect2(index * 128, 0, 128, 128)
			for light in range(2):
				var position_px := Vector2(18 + index * 154, 348 + light * 160)
				draw_rect(Rect2(position_px - Vector2(3, 3), Vector2(134, 134)), Color("e9dec8") if light == 1 else Color("1d2635"))
				draw_texture_rect_region(textures[3], Rect2(position_px, Vector2(128, 128)), source)
			draw_string(font, Vector2(23 + index * 154, 494), str(index), HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		draw_string(font, Vector2(18, 684), "Live frame %d : 32 / 64 / 128px" % frame_index, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
		for index in range(3):
			var size_px: int = [32, 64, 128][index]
			draw_texture_rect_region(textures[3], Rect2(Vector2(18 + index * 180, 696), Vector2.ONE * size_px), Rect2(frame_index * 128, 0, 128, 128))
		draw_string(font, Vector2(580, 730), "Asset-only Vulkan inspection. No runtime wiring.", HORIZONTAL_ALIGNMENT_LEFT, -1, 17)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var textures: Array[Texture2D] = []
	var wrong_size := OS.get_cmdline_user_args().has("--negative-size")
	for index in range(PATHS.size()):
		var texture := ResourceLoader.load(PATHS[index]) as Texture2D
		if texture == null or not texture is CompressedTexture2D:
			push_error("FEEDBACK28_IMPORT_FAIL path=%s imported_texture_required" % PATHS[index])
			quit(2)
			return
		var expected: Vector2i = SIZES[index]
		if wrong_size and index == 3:
			expected.x = 896
		if Vector2i(texture.get_size()) != expected:
			push_error("FEEDBACK28_SIZE_FAIL path=%s actual=%s expected=%s" % [PATHS[index], texture.get_size(), expected])
			quit(3)
			return
		var pixels := texture.get_image()
		if pixels == null or pixels.is_empty():
			push_error("FEEDBACK28_IMPORT_FAIL empty image")
			quit(4)
			return
		for cell in range(8 if index == 3 else 1):
			var cell_width := 128 if index == 3 else pixels.get_width()
			for coordinate in range(cell_width):
				if pixels.get_pixel(cell * cell_width + coordinate, 0).a > 0.0 or pixels.get_pixel(cell * cell_width + coordinate, pixels.get_height() - 1).a > 0.0:
					push_error("FEEDBACK28_ALPHA_FAIL horizontal cell edge")
					quit(5)
					return
			for coordinate in range(pixels.get_height()):
				if pixels.get_pixel(cell * cell_width, coordinate).a > 0.0 or pixels.get_pixel((cell + 1) * cell_width - 1, coordinate).a > 0.0:
					push_error("FEEDBACK28_ALPHA_FAIL vertical cell edge")
					quit(5)
					return
		textures.append(texture)
	print("FEEDBACK28_IMPORTED_TEXTURES passed=4 type=CompressedTexture2D alpha_edges=0")
	if DisplayServer.get_name() == "headless":
		quit(0)
		return
	root.size = Vector2i(1280, 840)
	root.content_scale_size = Vector2i.ZERO
	var board := Board.new()
	board.textures = textures
	board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.add_child(board)
	var output := "res://captures"
	DirAccess.make_dir_recursive_absolute(output)
	for index in range(8):
		board.frame_index = index
		board.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var capture := root.get_texture().get_image()
		if capture.get_size() != Vector2i(1280, 840):
			push_error("FEEDBACK28_CAPTURE_FAIL size=%s" % capture.get_size())
			quit(6)
			return
		var save_error := capture.save_png(output.path_join("frame_%02d.png" % index))
		if save_error != OK:
			push_error("FEEDBACK28_CAPTURE_FAIL save=%d" % save_error)
			quit(7)
			return
		await create_timer(0.25).timeout
	print("FEEDBACK28_VULKAN_ASSET_QA passed=4 frames=8 capture=1280x840")
	board.queue_free()
	await process_frame
	quit(0)
