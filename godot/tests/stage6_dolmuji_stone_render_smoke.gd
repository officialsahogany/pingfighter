extends SceneTree

# 6층 돌무지 장군 돌 그림 봉인 (2026-09-25 환격전화).
#
# 테트로미노·가드·벽·파편·큐브를 테트리스 색 평면 칸과 네온 큐브에서 손그림 돌 조각
# (stage6_tetriser_stone_texture_cache.gd)으로 바꿨다. 이 씰은 세 가지를 지킨다.
#   1) 조각은 스테이지 진입 프리웜 체인에서만 굽힌다. 그리기 경로의 peek 는 굽지 않는다.
#   2) 조각은 고정 시드로 결정적이고, 돌 실루엣 + 접촉 그림자를 가진다.
#   3) 실제 렌더러(draw)가 그린 픽셀에 네온 원색이 없다(창 모드 전용 레그). 같은 판에 옛 평면
#      네온 칸을 대조 패치로 그려 채도 검출기가 실제로 잡는다는 것을 먼저 증명한다(공허 GREEN 방지).
# 헤드리스에서는 뷰포트 픽셀을 읽을 수 없어 3) 만 건너뛴다.

const StoneTextureCache := preload("res://scripts/stages/stage6/stage6_tetriser_stone_texture_cache.gd")
const PlayfieldRenderer := preload("res://scripts/stages/stage6/stage6_tetriser_playfield_renderer.gd")
const TetrominoState := preload("res://scripts/stages/stage6/stage6_tetriser_tetromino_state.gd")

const VIEW := Vector2i(760, 750)
const BACKGROUND := Color(0.07, 0.17, 0.20, 1.0)
const PIECE_ROW_Y := 120.0
const CONTROL_ROW_Y := 260.0
const SUPER_ROW_Y := 330.0
const CUBE_CENTER := Vector2(380.0, 540.0)
const NEON_SATURATION := 0.45
const NEON_VALUE := 0.40

var _failed := false
var _legs := 0
var _canvas: Node2D = null


class ProbeCanvas:
	extends Node2D

	var renderer: Object = null
	var context: Dictionary = {}
	var control_rects: Array = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(760.0, 750.0)), BACKGROUND)
		for item in control_rects:
			draw_rect(item[0], item[1])
		if renderer != null:
			renderer.draw(self, context, Vector2.ZERO)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_peek_never_bakes_before_prewarm()
	_verify_prewarm_chain_bakes_every_role()
	_verify_bake_is_deterministic_with_stone_silhouette()
	_verify_piece_colours_become_stone()
	_verify_cube_is_front_lit_and_warms_on_hit()
	_verify_draw_path_structure()
	if DisplayServer.get_name().to_lower().find("headless") >= 0:
		print("stage6_dolmuji_stone_render_smoke: pixel leg skipped under headless display server")
	else:
		await _verify_rendered_pixels_have_no_neon()
	if _failed:
		push_error("stage6_dolmuji_stone_render_smoke: FAILED")
		quit(1)
		return
	print("stage6_dolmuji_stone_render_smoke: ok legs=%d" % _legs)
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)


# 반증 레그: 프리웜 전에는 그리기 경로가 쓰는 peek 가 null 이다(그리기에서 굽지 않는다).
func _verify_peek_never_bakes_before_prewarm() -> void:
	_legs += 1
	_expect(StoneTextureCache.get_baked_role_count() == 0, "no stone fragment may exist before the prewarm chain runs")
	_expect(StoneTextureCache.peek_cell(0) == null, "peek_cell must not bake on the draw path")
	_expect(StoneTextureCache.peek_texture("face") == null, "peek_texture must not bake on the draw path")
	_expect(StoneTextureCache.get_baked_role_count() == 0, "peeking must leave the cache empty")


func _verify_prewarm_chain_bakes_every_role() -> void:
	_legs += 1
	var renderer: Object = PlayfieldRenderer.new()
	var guard := 0
	while not renderer.prewarm_assets_step() and guard < 128:
		guard += 1
	_expect(guard < 128, "stage 6 renderer prewarm chain must terminate")
	_expect(StoneTextureCache.is_prewarmed(), "the renderer prewarm chain must prewarm the stone cache")
	_expect(
		StoneTextureCache.get_baked_role_count() == StoneTextureCache.BAKE_STEPS.size(),
		"every stone role must be baked by the prewarm chain, got %d" % StoneTextureCache.get_baked_role_count()
	)
	for role in StoneTextureCache.BAKE_STEPS:
		_expect(StoneTextureCache.peek_texture(String(role)) != null, "stone role %s must exist after prewarm" % String(role))
	for variant in range(StoneTextureCache.CELL_VARIANTS):
		_expect(StoneTextureCache.peek_cell(variant) != null, "stone cell variant %d must exist after prewarm" % variant)
	_expect(StoneTextureCache.peek_texture("not_a_role") == null, "unknown roles stay null")
	var status: Dictionary = renderer.get_imagegen_asset_status()
	_expect(
		int(status.get("stage6_tetriser_stone_texture_roles", 0)) == StoneTextureCache.BAKE_STEPS.size()
		and bool(status.get("stage6_tetriser_stone_texture_prewarmed", false)),
		"renderer asset status must report the prewarmed stone roles"
	)


func _verify_bake_is_deterministic_with_stone_silhouette() -> void:
	_legs += 1
	var first: Image = StoneTextureCache._bake_stone_cell(1)
	var again: Image = StoneTextureCache._bake_stone_cell(1)
	var other: Image = StoneTextureCache._bake_stone_cell(0)
	_expect(first.get_data() == again.get_data(), "fixed-seed stone bake must be deterministic")
	_expect(first.get_data() != other.get_data(), "stone variants must differ")
	var size := StoneTextureCache.CELL_SIZE
	_expect(other.get_pixel(0, 0).a < 0.05, "stone cell corner must be transparent (rounded silhouette)")
	_expect(other.get_pixel(size / 2, size / 2).a > 0.95, "stone cell centre must be opaque")
	var shadow_found := false
	for y in range(size - 5, size):
		var pixel: Color = other.get_pixel(size / 2, y)
		if pixel.a > 0.03 and pixel.a < 0.6 and pixel.r < 0.15:
			shadow_found = true
	_expect(shadow_found, "stone cell must carry a soft dark contact shadow under its lower edge")
	var face: Image = StoneTextureCache._bake_face()
	_expect(face.get_pixel(StoneTextureCache.FACE_SIZE / 2, StoneTextureCache.FACE_SIZE / 2).a > 0.99, "stone cube face is opaque")
	var rune: Image = StoneTextureCache._bake_rune()
	_expect(rune.get_pixel(0, 0).a < 0.05, "crack light is transparent away from the cracks")
	_expect(rune.get_pixel(StoneTextureCache.FACE_SIZE / 2 - 1, StoneTextureCache.FACE_SIZE / 2).a > 0.5, "crack light glows at the heart")


func _verify_piece_colours_become_stone() -> void:
	_legs += 1
	var tints: Array = []
	for shape in TetrominoState.COLORS:
		var raw: Color = TetrominoState.COLORS[shape]
		var tint: Color = PlayfieldRenderer._stone_tint(raw, PlayfieldRenderer.STONE_TINT_AMOUNT)
		_expect(raw.s > 0.5, "control: raw Tetris %s colour is saturated neon (s=%.2f)" % [shape, raw.s])
		# 사암(황토) 빛 돌은 채도 0.25 안팎이다. 원색 네온(0.5 이상)·픽셀 네온 판정(0.45)과는 멀다.
		_expect(tint.s < 0.30, "%s piece must be tinted as stone, not neon (s=%.2f)" % [shape, tint.s])
		_expect(tint.v >= 0.6 and tint.v <= 0.92, "%s stone tint keeps a readable value (v=%.2f)" % [shape, tint.v])
		tints.append(tint)
	var closest := 9.0
	for i in range(tints.size()):
		for j in range(i + 1, tints.size()):
			var a: Color = tints[i]
			var b: Color = tints[j]
			closest = minf(closest, Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length())
	_expect(closest > 0.004, "different pieces must keep a faint stone hue of their own (closest %.4f)" % closest)
	var guard_tint: Color = PlayfieldRenderer._stone_tint(Color(0.58, 0.66, 0.78), PlayfieldRenderer.GUARD_TINT_AMOUNT)
	_expect(guard_tint.s < 0.30, "guard slabs read as stone (s=%.2f)" % guard_tint.s)


func _verify_cube_is_front_lit_and_warms_on_hit() -> void:
	_legs += 1
	var renderer: Object = PlayfieldRenderer.new()
	var faces: Array = renderer.debug_build_cube_projected_faces(0.0, 90.0, 0.0, 0.0)
	_expect(faces.size() == 6, "cube keeps six projected faces")
	var front: Dictionary = {}
	var back: Dictionary = {}
	for face in faces:
		var facing: float = float(face.get("facing", -1.0))
		_expect(facing >= 0.0 and facing <= 1.0, "every cube face declares a 0..1 facing weight")
		if front.is_empty() or facing > float(front.get("facing", 0.0)):
			front = face
		if back.is_empty() or facing < float(back.get("facing", 1.0)):
			back = face
	_expect(float(front.get("facing", 0.0)) > 0.9, "the camera-facing face must be found at spin 0")
	var front_colour: Color = front.get("color", Color.BLACK)
	var back_colour: Color = back.get("color", Color.BLACK)
	_expect(
		front_colour.get_luminance() > back_colour.get_luminance() + 0.1,
		"the glowing stone must be lit from the front (front %.2f vs back %.2f)" % [front_colour.get_luminance(), back_colour.get_luminance()]
	)
	_expect(front_colour.b < front_colour.r, "cube faces are warm stone, not the old blue neon")
	var hot: Array = renderer.debug_build_cube_projected_faces(0.0, 90.0, 1.0, 0.0)
	var hot_front: Color = Color.BLACK
	for face in hot:
		if float(face.get("facing", 0.0)) > 0.9:
			hot_front = face.get("color", Color.BLACK)
	_expect(hot_front.r - hot_front.b > front_colour.r - front_colour.b + 0.05, "a solved/hit cube must glow warmer than an idle one")


func _verify_draw_path_structure() -> void:
	_legs += 1
	var source := FileAccess.get_file_as_string("res://scripts/stages/stage6/stage6_tetriser_playfield_renderer.gd")
	var cube_start := source.find("func _draw_cube")
	var cube_end := source.find("func debug_build_cube_projected_faces")
	_expect(cube_start >= 0 and cube_end > cube_start, "cube draw section is locatable")
	if cube_start >= 0 and cube_end > cube_start:
		var cube_body := source.substr(cube_start, cube_end - cube_start)
		_expect(cube_body.contains("draw_primitive"), "cube faces are textured four-point quads (draw_primitive)")
		_expect(not cube_body.contains("draw_colored_polygon"), "cube faces must not re-triangulate per call (GRT-066)")
		_expect(not cube_body.contains("draw_line"), "the neon edge strokes are gone")
	_expect(not source.contains("CUBE_FACE_BLUE") and not source.contains("CUBE_EDGE_GLOW"), "the neon cube palette is gone")
	_expect(not source.contains("SUPER_BORDER_COLOR") and not source.contains("INNER_HIGHLIGHT"), "the flat Tetris cell borders are gone")


func _verify_rendered_pixels_have_no_neon() -> void:
	_legs += 1
	get_root().size = VIEW
	get_root().content_scale_size = VIEW
	RenderingServer.set_default_clear_color(BACKGROUND)
	_canvas = ProbeCanvas.new()
	_canvas.renderer = PlayfieldRenderer.new()
	var tetrominoes: Array = []
	var controls: Array = []
	var index := 0
	for shape in TetrominoState.SHAPES:
		var x := 40.0 + float(index) * 100.0
		tetrominoes.append({
			"shape": shape,
			"state": "falling",
			"origin": Vector2(x, PIECE_ROW_Y),
			"cells": (TetrominoState.SHAPES[shape] as Array).duplicate(),
			"visible_cells": 4,
			"cell_size": 20.0,
			"super": false,
			"color": TetrominoState.COLORS[shape],
		})
		controls.append([Rect2(Vector2(x, CONTROL_ROW_Y), Vector2(60.0, 20.0)), TetrominoState.COLORS[shape]])
		index += 1
	# 거대 낙석은 따로 한 줄: 불씨 빛(의도한 따뜻한 빛)이 네온 판정에 섞이지 않게 하고, 그 빛이 실제로 그려지는지 따로 본다.
	tetrominoes.append({
		"shape": "T",
		"state": "falling",
		"origin": Vector2(300.0, SUPER_ROW_Y),
		"cells": (TetrominoState.SHAPES["T"] as Array).duplicate(),
		"visible_cells": 4,
		"cell_size": 34.0,
		"super": true,
		"color": TetrominoState.COLORS["T"],
	})
	_canvas.control_rects = controls
	_canvas.context = {
		"stage6_tetriser_cell_size": 20.0,
		"stage6_tetriser_tetrominoes": tetrominoes,
		"stage6_tetriser_cube": {"center": CUBE_CENTER, "radius": 90.0, "spin": 0.35, "hit_progress": 0.3, "melt_progress": 0.0},
	}
	get_root().add_child(_canvas)
	for _i in range(4):
		_canvas.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var texture := get_root().get_texture()
	_expect(texture != null, "windowed pixel leg must obtain the viewport texture (fail closed)")
	if texture == null:
		return
	var image: Image = texture.get_image()
	var scale := Vector2(float(image.get_width()) / float(VIEW.x), float(image.get_height()) / float(VIEW.y))
	var control := _count_region(image, Rect2(Vector2(40.0, CONTROL_ROW_Y), Vector2(660.0, 20.0)), scale)
	_expect(
		control["neon"] > control["total"] * 0.5,
		"detector control: the old flat Tetris patches must register as neon (%d/%d)" % [control["neon"], control["total"]]
	)
	var pieces := _count_region(image, Rect2(Vector2(20.0, PIECE_ROW_Y - 20.0), Vector2(720.0, 80.0)), scale)
	_expect(pieces["lit"] > pieces["total"] * 0.10, "stones must actually be drawn in the piece row (%d lit)" % pieces["lit"])
	_expect(pieces["neon"] <= pieces["lit"] / 100, "rendered pieces must carry no neon pixels (%d of %d lit)" % [pieces["neon"], pieces["lit"]])
	var ember := _count_region(image, Rect2(Vector2(250.0, SUPER_ROW_Y - 30.0), Vector2(200.0, 130.0)), scale)
	_expect(ember["ember"] > 30, "a giant falling stone must glow with ember light (%d ember px)" % ember["ember"])
	var cube := _count_region(image, Rect2(CUBE_CENTER - Vector2(60.0, 60.0), Vector2(120.0, 120.0)), scale)
	_expect(cube["gold"] > 20, "the glowing stone must show warm crack light (%d gold px)" % cube["gold"])
	_expect(cube["blue"] == 0, "the cube must carry no blue neon pixels (%d)" % cube["blue"])
	print("stage6_dolmuji_stone_render_smoke: pixels control_neon=%d/%d pieces_lit=%d pieces_neon=%d super_ember=%d cube_gold=%d cube_blue=%d" % [
		control["neon"], control["total"], pieces["lit"], pieces["neon"], ember["ember"], cube["gold"], cube["blue"],
	])
	_canvas.queue_free()


func _count_region(image: Image, rect: Rect2, scale: Vector2) -> Dictionary:
	var result := {"total": 0, "lit": 0, "neon": 0, "gold": 0, "blue": 0, "ember": 0}
	var x0 := int(rect.position.x * scale.x)
	var y0 := int(rect.position.y * scale.y)
	var x1 := mini(image.get_width(), int(rect.end.x * scale.x))
	var y1 := mini(image.get_height(), int(rect.end.y * scale.y))
	for y in range(y0, y1):
		for x in range(x0, x1):
			var pixel := image.get_pixel(x, y)
			result["total"] += 1
			var diff := Vector3(pixel.r - BACKGROUND.r, pixel.g - BACKGROUND.g, pixel.b - BACKGROUND.b).length()
			if diff > 0.12:
				result["lit"] += 1
			if pixel.s > NEON_SATURATION and pixel.v > NEON_VALUE and diff > 0.12:
				result["neon"] += 1
			if pixel.r - pixel.b > 0.25 and pixel.get_luminance() > 0.5:
				result["gold"] += 1
			if pixel.b - pixel.r > 0.15 and pixel.v > 0.45:
				result["blue"] += 1
			if pixel.h > 0.02 and pixel.h < 0.14 and pixel.s > 0.35 and pixel.v > 0.35:
				result["ember"] += 1
	return result
