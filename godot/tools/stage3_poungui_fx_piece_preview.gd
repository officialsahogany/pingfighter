extends SceneTree

# 포웅귀 절차 텍스처 조각 프리뷰/베이크 프로파일러 (헤드리스 가능).
# 각 조각을 PNG로 저장하고(어두운 배경 합성본 포함) 베이크 시간을 출력한다.
# 아트 리뷰용 도구이며 게임 런타임 경로가 아니다.

const PounguiTextureCache := preload(
	"res://scripts/stages/stage3/stage3_poungui_fx_texture_cache.gd"
)
const PLUSH_SHADER_PATH := "res://shaders/stage3_teddy_skill_fx.gdshader"
const SPIRIT_SHADER_PATH := "res://shaders/stage3_poungui_spirit_glow.gdshader"
const OUTPUT_DIR := "res://.godot/codex_captures/poungui_fx_pieces"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("stage3_poungui_fx_piece_preview: output dir failed")
		quit(1)
		return
	PounguiTextureCache.reset_for_test()
	var started := Time.get_ticks_usec()
	PounguiTextureCache.prewarm()
	var elapsed_ms := float(Time.get_ticks_usec() - started) / 1000.0
	print("stage3_poungui_fx_piece_preview: bake_ms=%.1f pieces=%d pixels=%d" % [
		elapsed_ms,
		PounguiTextureCache.get_piece_count(),
		PounguiTextureCache.total_baked_pixels(),
	])
	var failures := 0
	var contact_width := 0
	var contact_height := 0
	var contact_cells: Array[Image] = []
	for role in PounguiTextureCache.PIECE_ROLES:
		var texture: Texture2D = PounguiTextureCache.get_texture(role)
		if texture == null:
			push_error("stage3_poungui_fx_piece_preview: missing piece %s" % role)
			failures += 1
			continue
		var image: Image = texture.get_image()
		var stats := _alpha_stats(image)
		print("stage3_poungui_fx_piece_preview: piece=%s size=%dx%d alpha_bbox=%s edge_alpha=%d max_bright=%.2f" % [
			role,
			image.get_width(),
			image.get_height(),
			str(stats.get("bbox", Rect2i())),
			int(stats.get("edge_alpha", 0)),
			float(stats.get("max_bright", 0.0)),
		])
		if int(stats.get("edge_alpha", 0)) > 0:
			push_error("stage3_poungui_fx_piece_preview: %s has alpha on the cell edge" % role)
			failures += 1
		var raw_path := output_dir.path_join("%s.png" % role)
		if image.save_png(raw_path) != OK:
			failures += 1
		contact_cells.append(image)
		contact_width += image.get_width() + 8
		contact_height = maxi(contact_height, image.get_height())
	# 어두운 배경 합성 콘택트 시트(MIX 합성; ADD 조각은 밝기 확인용).
	var sheet := Image.create(contact_width + 8, contact_height + 16, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.03, 0.03, 0.05, 1.0))
	var cursor_x := 8
	for cell in contact_cells:
		var converted := cell.duplicate() as Image
		converted.convert(Image.FORMAT_RGBA8)
		sheet.blend_rect(converted, Rect2i(Vector2i.ZERO, converted.get_size()), Vector2i(cursor_x, 8))
		cursor_x += converted.get_width() + 8
	var sheet_path := output_dir.path_join("contact_sheet_dark.png")
	if sheet.save_png(sheet_path) != OK:
		failures += 1
	print("stage3_poungui_fx_piece_preview: contact_sheet=%s" % sheet_path)
	for shader_path in [PLUSH_SHADER_PATH, SPIRIT_SHADER_PATH]:
		var shader: Resource = ResourceLoader.load(shader_path, "Shader")
		if not (shader is Shader) or (shader as Shader).get_shader_uniform_list().is_empty():
			push_error("stage3_poungui_fx_piece_preview: shader failed %s" % shader_path)
			failures += 1
		else:
			print("stage3_poungui_fx_piece_preview: shader_ok=%s uniforms=%d" % [
				shader_path,
				(shader as Shader).get_shader_uniform_list().size(),
			])
	if failures > 0:
		quit(1)
		return
	print("stage3_poungui_fx_piece_preview: ok")
	quit(0)


func _alpha_stats(image: Image) -> Dictionary:
	var width := image.get_width()
	var height := image.get_height()
	var min_x := width
	var min_y := height
	var max_x := -1
	var max_y := -1
	var edge_alpha := 0
	var max_bright := 0.0
	for y in range(height):
		for x in range(width):
			var pixel := image.get_pixel(x, y)
			if pixel.a <= 0.004:
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
			max_bright = maxf(max_bright, maxf(pixel.r, maxf(pixel.g, pixel.b)))
			if x == 0 or y == 0 or x == width - 1 or y == height - 1:
				edge_alpha += 1
	var bbox := Rect2i()
	if max_x >= 0:
		bbox = Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
	return {"bbox": bbox, "edge_alpha": edge_alpha, "max_bright": max_bright}
