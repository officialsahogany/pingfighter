extends SceneTree

const PATHS := [
	"res://assets/sprites/skills/smasher_nimbus_ride_skill_orb.png",
	"res://assets/sprites/skills/accepted/feedback28/smasher_nimbus_glide_dash_skill_orb.png",
]
const CAPTURE_SIZE := Vector2i(1180, 900)

class Board:
	extends Node2D
	var textures: Array[Texture2D] = []

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, Vector2(CAPTURE_SIZE)), Color("182231"))
		for index in range(2):
			var origin := Vector2(38 + index * 590, 54)
			draw_string(font, origin - Vector2(0, 20), ["Nimbus ride / 512px", "Nimbus glide dash / 512px"][index], HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
			draw_texture_rect(textures[index], Rect2(origin, Vector2(512, 512)), false)
		for row in range(2):
			var top := 596 + row * 136
			var foreground := Color("222222") if row == 1 else Color.WHITE
			draw_rect(Rect2(20, top, 1140, 122), Color("e9dec8") if row == 1 else Color("182231"))
			for size_index in range(5):
				var size_px: int = [24, 32, 40, 56, 64][size_index]
				var x := 50 + size_index * 226
				draw_string(font, Vector2(x, top + 22), "%dpx : ride / glide" % size_px, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, foreground)
				for index in range(2):
					draw_texture_rect(textures[index], Rect2(Vector2(x + index * 98, top + 38), Vector2.ONE * size_px), false)
		draw_string(font, Vector2(30, 886), "Imported CompressedTexture2D / Vulkan / asset-only display; runtime wiring is deferred.", HORIZONTAL_ALIGNMENT_LEFT, -1, 17)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var textures: Array[Texture2D] = []
	var wrong_size := OS.get_cmdline_user_args().has("--negative-size")
	for index in range(PATHS.size()):
		var texture := ResourceLoader.load(PATHS[index]) as Texture2D
		if texture == null or not texture is CompressedTexture2D:
			push_error("NIMBUS_GLIDE_IMPORT_FAIL imported CompressedTexture2D required")
			quit(2)
			return
		var expected := Vector2i(448, 512) if wrong_size and index == 1 else Vector2i(512, 512)
		if Vector2i(texture.get_size()) != expected:
			push_error("NIMBUS_GLIDE_SIZE_FAIL actual=%s expected=%s" % [texture.get_size(), expected])
			quit(3)
			return
		var pixels := texture.get_image()
		if pixels == null or pixels.is_empty():
			push_error("NIMBUS_GLIDE_IMAGE_FAIL empty image")
			quit(4)
			return
		var source := Image.new()
		var source_error := source.load(ProjectSettings.globalize_path(PATHS[index]))
		if source_error != OK:
			push_error("NIMBUS_GLIDE_IMAGE_FAIL source decode")
			quit(4)
			return
		for coordinate in range(512):
			if pixels.get_pixel(coordinate, 0).a > 0.0 or pixels.get_pixel(coordinate, 511).a > 0.0 or pixels.get_pixel(0, coordinate).a > 0.0 or pixels.get_pixel(511, coordinate).a > 0.0:
				push_error("NIMBUS_GLIDE_ALPHA_FAIL edge touched")
				quit(5)
				return
		for y in range(512):
			for x in range(512):
				if pixels.get_pixel(x, y).a != source.get_pixel(x, y).a:
					push_error("NIMBUS_GLIDE_ALPHA_FAIL imported alpha differs")
					quit(5)
					return
		textures.append(texture)
	print("NIMBUS_GLIDE_IMPORTED_LOAD passed=2 type=CompressedTexture2D size=512x512 edge_alpha=0 alpha_roundtrip=exact")
	if DisplayServer.get_name() == "headless":
		quit(0)
		return
	root.size = CAPTURE_SIZE
	root.content_scale_size = Vector2i.ZERO
	var board := Board.new()
	board.textures = textures
	board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.add_child(board)
	await process_frame
	await RenderingServer.frame_post_draw
	await create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	if capture.get_size() != CAPTURE_SIZE:
		push_error("NIMBUS_GLIDE_CAPTURE_FAIL wrong size")
		quit(6)
		return
	DirAccess.make_dir_recursive_absolute("res://captures")
	var save_error := capture.save_png("res://captures/nimbus_glide_vulkan.png")
	if save_error != OK:
		push_error("NIMBUS_GLIDE_CAPTURE_FAIL save=%d" % save_error)
		quit(7)
		return
	print("NIMBUS_GLIDE_VULKAN_ASSET_QA passed=2 captures=1 size=1180x900")
	board.queue_free()
	await process_frame
	quit(0)
