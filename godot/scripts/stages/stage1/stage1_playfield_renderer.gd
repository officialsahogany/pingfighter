extends RefCounted

const FloorArtExtension := preload("res://scripts/stages/stage1/stage1_floor_art_extension.gd")
const FloorTextureCache := preload("res://scripts/stages/stage1/stage1_playfield_texture_cache.gd")
const WatercolorArena := preload("res://scripts/stages/stage1/stage1_watercolor_arena.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const Stage1ContextReader := preload("res://scripts/stages/stage1/stage1_context_reader.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")

const DASH_AFTERIMAGE_MAX_COUNT := 3
const DASH_AFTERIMAGE_LOD_MAX_COUNT := 1
const DASH_AFTERIMAGE_SPAWN_INTERVAL_MSEC := 16
const DASH_AFTERIMAGE_LOD_SPAWN_INTERVAL_MSEC := 44
const DASH_AFTERIMAGE_LIFETIME_MSEC := 135.0
const DASH_AFTERIMAGE_MAX_ALPHA := 180.0 / 255.0
const DEFAULT_PLAYER_DIRECTIONAL_WALK_GRID_COLS := 4
const DEFAULT_PLAYER_DIRECTIONAL_WALK_FRAME_COUNT := 8
const DEFAULT_PLAYER_DIRECTIONAL_WALK_DRAW_SIZE := Vector2(160.0, 160.0)
# Wide arena uses prewarmed watercolor art; the cache below is the 760/missing-art fallback.
# 바닥(판석 격자 + 경기장 표시선)은 3층처럼 부팅 때 한 번 굽는 텍스처(FloorTextureCache). 3층과 달리 실제 전장 폭으로
# 구워(풀블리드 1334 / 레거시·모바일 760) 거울 스트립 이음새 없이 한 장을 1:1 로 그린다. 세로 레터박스 띠는 그 텍스처의
# 가장자리 rows 를 세로로 뒤집어 덮는다(PW-10 D 계약).
const FLOOR_CACHE_HEIGHT := 750
const STADIUM_CIRCLE_RADIUS := FloorTextureCache.STADIUM_CIRCLE_RADIUS
const STADIUM_SPARK_MIN_INTERVAL_SEC := 12.0
const STADIUM_SPARK_MAX_INTERVAL_SEC := 25.0
const STADIUM_SPARK_BURST_DURATION_SEC := 0.65
const STADIUM_SPARK_POINT_STEP := 16.0
const STADIUM_SPARK_POINT_STEP_LOD := 26.0
const STADIUM_SPARK_POINT_STEP_SEVERE_LOD := 36.0
const STADIUM_SPARK_BRANCH_COUNT := 3
const STADIUM_SPARK_BRANCH_COUNT_LOD := 1
const STADIUM_SPARK_BRANCH_COUNT_SEVERE_LOD := 1
const STADIUM_SPARK_TRAIL_SPARK_COUNT := 2
const STADIUM_SPARK_TRAIL_SPARK_COUNT_LOD := 1
const STADIUM_SPARK_TRAIL_SPARK_COUNT_SEVERE_LOD := 1
const GRID_PARTICLE_COUNT := 6
const GRID_PARTICLE_COUNT_LOD := 3
const GRID_PARTICLE_COUNT_SEVERE_LOD := 0
const GRID_PARTICLE_FPS_SPEED := 60.0
const STAGE1_BORDER_THICKNESS := 10.0
const STAGE1_WALL_FLASH_DURATION_SEC := 15.0 / 60.0
const STAGE1_WALL_FLASH_GRADIENT_STEPS := 4
const STAGE1_WALL_FLASH_GRADIENT_STEPS_LOD := 2
const STAGE1_WALL_FLASH_GRADIENT_STEPS_SEVERE_LOD := 2
const STAGE1_WALL_FLASH_SIDE_STRIP_STEPS := 4
const STAGE1_WALL_FLASH_SIDE_STRIP_STEPS_LOD := 2
const STAGE1_WALL_FLASH_SIDE_STRIP_STEPS_SEVERE_LOD := 2
const STAGE1_WALL_FLASH_SATELLITE_COUNT := 2
const STAGE1_WALL_FLASH_SATELLITE_COUNT_LOD := 1
const STAGE1_WALL_FLASH_SATELLITE_COUNT_SEVERE_LOD := 1
const STAGE1_BORDER_MARK_SPACING := 18
const STAGE1_BORDER_MARK_SPACING_LOD := 40
const STAGE1_BORDER_MARK_SPACING_SEVERE_LOD := 60
const STAGE1_BORDER_CORNER_ARC_SEGMENTS := 16
const STAGE1_BORDER_CORNER_ARC_SEGMENTS_LOD := 10
const STAGE1_POST_BORDER_SHADOW := Color(0.0, 3.0 / 255.0, 10.0 / 255.0, 38.0 / 255.0)

var dash_afterimages: Array = []
var dash_afterimage_last_spawn_msec: int = -100000
var stadium_spark_next_time_sec: float = -1.0
var stadium_spark_active_start_sec: float = -1.0
var stadium_spark_cycle_index: int = 0
var stadium_spark_direction: float = 1.0
var grid_particles: Array[Vector4] = []
var grid_particle_layout_size := Vector2.ZERO
var _prewarm_step_index := 0
var floor_texture_cache: RefCounted = FloorTextureCache.new()
var watercolor_arena: RefCounted = WatercolorArena.new()


func prewarm_runtime_assets() -> void:
	while not prewarm_runtime_assets_step():
		pass


func prewarm_runtime_assets_step() -> bool:
	match _prewarm_step_index:
		0:
			watercolor_arena.prewarm()
			# GRT-003: 바닥 텍스처는 첫 전투 프레임이 아니라 여기서 굽는다(10ms 급 이미지 베이크).
			floor_texture_cache.get_floor_texture(_floor_cache_width(), FLOOR_CACHE_HEIGHT)
		1:
			_ensure_grid_particles(PlayfieldWidthPolicy.width_for_stage(1), 750.0)
		_:
			_prewarm_step_index = 0
			return true
	_prewarm_step_index += 1
	return false


func draw(canvas: CanvasItem, context: Dictionary, _shake_offset: Vector2) -> void:
	var width: float = float(context.get("width", 760.0))
	var height: float = float(context.get("height", 750.0))
	var quality_scale: float = _get_playfield_quality_scale(context)
	_draw_floor(canvas, context, width, height)
	if bool(context.get("sanjeok_map_active", false)):
		# The authored dirt floor supplies its own lighting. Keep contact feedback;
		# palace flooring, electric lines and the dancheong border belong to Stage 1.
		_draw_stage1_wall_contact_flash(canvas, context, width, height, _shake_offset, quality_scale)
		return
	if not watercolor_arena.is_ready(width):
		_draw_stadium_electric_flow(canvas, width, height, quality_scale)
		_draw_grid_particles(canvas, width, height, quality_scale)
	if not PlayfieldWidthPolicy.is_full_bleed(width):
		_draw_stage1_border(canvas, context, width, height, quality_scale)
		canvas.draw_rect(Rect2(0.0, 0.0, width, height), STAGE1_POST_BORDER_SHADOW)
	_draw_stage1_wall_contact_flash(canvas, context, width, height, _shake_offset, quality_scale)


func _draw_stage1_border(canvas: CanvasItem, context: Dictionary, width: float, height: float, quality_scale: float) -> void:
	var border_texture = context.get("stage1_center_border_texture", null)
	if border_texture is Texture2D:
		FloorArtExtension.draw_border(canvas, border_texture, width, height)
		return
	_draw_stage1_danjeong_border(canvas, width, height, quality_scale)


# Watercolor takes priority in the wide field; retain the old direct floor as fallback.
# 실플레이 14차(2026-09-17): 1층 바닥을 3층처럼 직접 그린다. 비트맵(araul_flat_v2) + 무드·먹·사이버 스캔라인·글리치·
# 분위기 그늘·비네트 겹은 폐기 — 운영 폭으로 구운 텍스처 한 장(판석 격자 + 놋쇠 표시선)만 1:1 로 그려서 깔끔하게.
# 풀블리드 세로 띠는 바닥 가장자리 rows 를 세로로 뒤집어 덮는다(PW-10 D/E 계약 유지, 거울 스트립 없음).
func _draw_floor(canvas: CanvasItem, context: Dictionary, width: float, height: float) -> void:
	if not bool(context.get("sanjeok_map_active", false)) and watercolor_arena.is_ready(width):
		watercolor_arena.draw(canvas, context, width, height)
		return
	var texture: Texture2D = floor_texture_cache.get_floor_texture(maxi(1, int(ceil(width))), maxi(1, int(ceil(height))))
	if texture == null:
		return
	canvas.draw_texture_rect(texture, Rect2(0.0, 0.0, width, height), false)
	if not PlayfieldWidthPolicy.is_full_bleed(width):
		return
	var band := FloorArtExtension.vertical_band_field_px(context)
	if band <= 0.0:
		return
	# 위 띠 = 바닥 위쪽 rows 를 뒤집어 [−band, 0), 아래 띠 = 아래쪽 rows 를 뒤집어 [height, height + band).
	# 음수 높이 rect 는 그 자리([pos, pos + |h|])에서 세로로 뒤집혀 그려진다(WideFloor 와 같은 규약).
	var source_size := texture.get_size()
	var rows := minf(source_size.y, band * source_size.y / height)
	canvas.draw_texture_rect_region(texture, Rect2(0.0, -band, width, -band), Rect2(0.0, 0.0, source_size.x, rows))
	canvas.draw_texture_rect_region(texture, Rect2(0.0, height, width, -band), Rect2(0.0, source_size.y - rows, source_size.x, rows))


# 프리웜이 굽는 폭 = 이 층의 운영 전장 폭(데스크톱 풀블리드 1334, 모바일 760).
func _floor_cache_width() -> int:
	return maxi(1, int(ceil(PlayfieldWidthPolicy.width_for_stage(1))))


# 비생성 조회(씰·QA): 프리웜이 구운 운영 폭 텍스처. 없으면 null.
func get_floor_texture() -> Texture2D:
	if watercolor_arena.is_ready(float(_floor_cache_width())):
		return watercolor_arena.texture
	return floor_texture_cache.peek_floor_texture(_floor_cache_width(), FLOOR_CACHE_HEIGHT)


func _draw_stage1_danjeong_border(canvas: CanvasItem, width: float, height: float, quality_scale: float) -> void:
	if PlayfieldWidthPolicy.is_full_bleed(width):
		return
	var lod_active: bool = _is_lod_active(quality_scale)
	var bt := STAGE1_BORDER_THICKNESS
	var wood_deep := _rgb(35.0, 18.0, 8.0)
	var wood_dark := _rgb(55.0, 28.0, 14.0)
	var wood_mid := _rgb(75.0, 42.0, 22.0)
	var gold_dim := _rgb(130.0, 100.0, 35.0)
	var gold := _rgb(190.0, 150.0, 55.0)
	var gold_bright := _rgb(220.0, 185.0, 80.0)
	var red := _rgb(175.0, 45.0, 35.0)
	var red_dark := _rgb(120.0, 30.0, 25.0)
	var green := _rgb(35.0, 115.0, 65.0)
	var green_dark := _rgb(25.0, 80.0, 45.0)
	var blue := _rgb(40.0, 65.0, 145.0)
	var blue_dark := _rgb(30.0, 45.0, 100.0)
	var yellow := _rgb(200.0, 165.0, 55.0)

	_draw_border_bands(canvas, width, height, bt, wood_deep, wood_dark, wood_mid)
	canvas.draw_rect(Rect2(0.0, 0.0, width, height), gold_dim, false, 2.0)
	canvas.draw_rect(Rect2(bt - 2.0, bt - 2.0, width - 2.0 * (bt - 2.0), height - 2.0 * (bt - 2.0)), gold, false, 2.0)

	var color_pairs := [
		{"main": red, "dark": red_dark},
		{"main": green, "dark": green_dark},
		{"main": blue, "dark": blue_dark},
	]
	var spacing := STAGE1_BORDER_MARK_SPACING_SEVERE_LOD if _is_severe_lod_active(quality_scale) else STAGE1_BORDER_MARK_SPACING_LOD if lod_active else STAGE1_BORDER_MARK_SPACING
	var idx := 0
	for x in range(spacing, int(width) - spacing, spacing):
		var pair: Dictionary = color_pairs[idx % color_pairs.size()]
		_draw_thick_thunder(canvas, float(x), bt * 0.5, pair["main"], pair["dark"], true, lod_active)
		_draw_thick_thunder(canvas, float(x), height - bt * 0.5, pair["main"], pair["dark"], true, lod_active)
		if not lod_active and idx % 3 == 2 and x + spacing < width:
			var dx := float(x) + float(spacing) * 0.5
			canvas.draw_rect(Rect2(dx - 1.0, bt * 0.5 - 2.0, 2.0, 1.0), gold_bright)
			canvas.draw_rect(Rect2(dx - 1.0, height - bt * 0.5 + 1.0, 2.0, 1.0), gold_bright)
		idx += 1

	idx = 0
	for y in range(spacing, int(height) - spacing, spacing):
		var pair: Dictionary = color_pairs[idx % color_pairs.size()]
		_draw_thick_thunder(canvas, bt * 0.5, float(y), pair["main"], pair["dark"], false, lod_active)
		_draw_thick_thunder(canvas, width - bt * 0.5, float(y), pair["main"], pair["dark"], false, lod_active)
		if not lod_active and idx % 3 == 2 and y + spacing < height:
			var dy := float(y) + float(spacing) * 0.5
			canvas.draw_rect(Rect2(bt * 0.5 - 2.0, dy - 1.0, 1.0, 2.0), gold_bright)
			canvas.draw_rect(Rect2(width - bt * 0.5 + 1.0, dy - 1.0, 1.0, 2.0), gold_bright)
		idx += 1

	for corner in [Vector2(bt * 0.5, bt * 0.5), Vector2(width - bt * 0.5, bt * 0.5), Vector2(bt * 0.5, height - bt * 0.5), Vector2(width - bt * 0.5, height - bt * 0.5)]:
		canvas.draw_circle(corner, 5.0, _rgba(220.0, 185.0, 80.0, 45.0))
		canvas.draw_arc(
			corner,
			5.0,
			0.0,
			TAU,
			STAGE1_BORDER_CORNER_ARC_SEGMENTS_LOD if lod_active else STAGE1_BORDER_CORNER_ARC_SEGMENTS,
			gold_bright,
			2.0
		)
		if lod_active:
			canvas.draw_rect(Rect2(corner - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), yellow)
		else:
			for petal in [Vector2(-3.0, -1.0), Vector2(3.0, -1.0), Vector2(-1.0, -3.0), Vector2(-1.0, 3.0)]:
				canvas.draw_rect(Rect2(corner + petal, Vector2(2.0, 2.0)), red)
			for petal in [Vector2(-2.0, -2.0), Vector2(2.0, -2.0), Vector2(-2.0, 2.0), Vector2(2.0, 2.0)]:
				canvas.draw_rect(Rect2(corner + petal, Vector2(2.0, 2.0)), yellow)


func _draw_stage1_wall_contact_flash(canvas: CanvasItem, context: Dictionary, width: float, height: float, shake_offset: Vector2, quality_scale: float) -> void:
	var timer: float = float(context.get("stage1_wall_flash_timer", 0.0))
	if timer <= 0.0:
		return

	var duration: float = max(0.001, float(context.get("stage1_wall_flash_duration", STAGE1_WALL_FLASH_DURATION_SEC)))
	var ratio: float = clamp(timer / duration, 0.0, 1.0)
	if ratio <= 0.0:
		return

	var base_alpha: float = 0.105 * ratio
	var gradient_steps: int = _get_lod_count(
		STAGE1_WALL_FLASH_GRADIENT_STEPS,
		STAGE1_WALL_FLASH_GRADIENT_STEPS_LOD,
		STAGE1_WALL_FLASH_GRADIENT_STEPS_SEVERE_LOD,
		quality_scale
	)
	for i in range(gradient_steps):
		var edge_t: float = 1.0 - float(i) / float(gradient_steps)
		var edge_alpha: float = base_alpha * edge_t * edge_t
		if edge_alpha <= 0.001:
			continue
		var color := Color(140.0 / 255.0, 100.0 / 255.0, 30.0 / 255.0, edge_alpha)
		var inset := float(i)
		canvas.draw_rect(Rect2(shake_offset.x, shake_offset.y + inset, width, 1.0), color)
		canvas.draw_rect(Rect2(shake_offset.x, shake_offset.y + height - 1.0 - inset, width, 1.0), color)
		canvas.draw_rect(Rect2(shake_offset.x + inset, shake_offset.y, 1.0, height), color)
		canvas.draw_rect(Rect2(shake_offset.x + width - 1.0 - inset, shake_offset.y, 1.0, height), color)

	var side: String = str(context.get("stage1_wall_flash_side", "")).strip_edges().to_lower()
	var impact_pos: Vector2 = _as_vector2(
		context.get("stage1_wall_flash_position", Vector2(width * 0.5, height * 0.5)),
		Vector2(width * 0.5, height * 0.5)
	)
	if side != "left" and side != "right":
		side = "left" if impact_pos.x <= width * 0.5 else "right"
	if side != "left" and side != "right":
		return

	var speed_scale: float = clamp(float(context.get("stage1_wall_flash_speed", 0.0)) / 35.0, 0.75, 1.45)
	var side_dir := 1.0 if side == "left" else -1.0
	var wall_x := 4.0 if side == "left" else width - 4.0
	var spark_y: float = clamp(
		impact_pos.y,
		STAGE1_BORDER_THICKNESS + 8.0,
		height - STAGE1_BORDER_THICKNESS - 8.0
	)

	var side_strip_steps: int = _get_lod_count(
		STAGE1_WALL_FLASH_SIDE_STRIP_STEPS,
		STAGE1_WALL_FLASH_SIDE_STRIP_STEPS_LOD,
		STAGE1_WALL_FLASH_SIDE_STRIP_STEPS_SEVERE_LOD,
		quality_scale
	)
	for i in range(side_strip_steps):
		var side_t: float = 1.0 - float(i) / float(side_strip_steps)
		var side_alpha: float = 0.060 * ratio * side_t * side_t
		var x: float = float(i) if side == "left" else width - 1.0 - float(i)
		canvas.draw_rect(
			Rect2(shake_offset.x + x, shake_offset.y, 1.0, height),
			Color(1.0, 0.78, 0.27, side_alpha)
		)

	var line_x := STAGE1_BORDER_THICKNESS * 0.5 if side == "left" else width - STAGE1_BORDER_THICKNESS * 0.5
	canvas.draw_line(
		Vector2(line_x, 0.0) + shake_offset,
		Vector2(line_x, height) + shake_offset,
		Color(1.0, 0.84, 0.36, 0.18 * ratio),
		2.0 + 1.4 * speed_scale,
		true
	)

	_draw_stage1_wall_flash_sparkle(canvas, Vector2(wall_x, spark_y) + shake_offset, side_dir, ratio, speed_scale, quality_scale)
	_draw_stage1_wall_flash_satellites(canvas, Vector2(wall_x, spark_y) + shake_offset, side_dir, ratio, speed_scale, height, quality_scale)


func _draw_stage1_wall_flash_sparkle(canvas: CanvasItem, center: Vector2, side_dir: float, ratio: float, speed_scale: float, quality_scale: float) -> void:
	var core_alpha: float = min(0.56, 0.32 * ratio * speed_scale)
	var glow_alpha: float = min(0.28, 0.16 * ratio * speed_scale)
	canvas.draw_circle(center, 8.0 * ratio * speed_scale, Color(1.0, 0.78, 0.22, glow_alpha))
	canvas.draw_circle(center, 2.0 + 2.4 * ratio, Color(1.0, 0.96, 0.70, core_alpha))

	var horizontal_len: float = 22.0 * ratio * speed_scale
	var vertical_len: float = 13.0 * ratio * speed_scale
	var main_color := Color(1.0, 0.91, 0.48, min(0.64, 0.44 * ratio * speed_scale))
	var side_tail := Vector2(-side_dir * 4.0, 0.0)
	var inward := Vector2(side_dir * horizontal_len, 0.0)
	canvas.draw_line(center + side_tail, center + inward, main_color, 2.0, true)
	canvas.draw_line(center + Vector2(0.0, -vertical_len), center + Vector2(0.0, vertical_len), main_color, 1.6, true)
	if _is_lod_active(quality_scale):
		return
	canvas.draw_line(
		center + Vector2(-side_dir * 2.0, -vertical_len * 0.55),
		center + Vector2(side_dir * horizontal_len * 0.58, vertical_len * 0.55),
		Color(1.0, 1.0, 0.86, 0.30 * ratio),
		1.0,
		true
	)
	canvas.draw_line(
		center + Vector2(-side_dir * 2.0, vertical_len * 0.55),
		center + Vector2(side_dir * horizontal_len * 0.58, -vertical_len * 0.55),
		Color(1.0, 1.0, 0.86, 0.30 * ratio),
		1.0,
		true
	)


func _draw_stage1_wall_flash_satellites(canvas: CanvasItem, center: Vector2, side_dir: float, ratio: float, speed_scale: float, height: float, quality_scale: float) -> void:
	var now: float = float(Time.get_ticks_msec()) * 0.018
	var satellite_count: int = _get_lod_count(
		STAGE1_WALL_FLASH_SATELLITE_COUNT,
		STAGE1_WALL_FLASH_SATELLITE_COUNT_LOD,
		STAGE1_WALL_FLASH_SATELLITE_COUNT_SEVERE_LOD,
		quality_scale
	)
	for i in range(satellite_count):
		var phase: float = now + float(i) * 1.67
		var y: float = clamp(center.y + sin(phase) * 26.0 + (float(i) - 1.5) * 13.0, 18.0, height - 18.0)
		var x: float = center.x + side_dir * (7.0 + float(i % 2) * 4.0)
		var pulse: float = 0.55 + 0.45 * sin(phase * 1.9)
		var size: float = (2.0 + float(i % 2)) * ratio * speed_scale
		if size <= 0.4:
			continue
		var alpha: float = (0.12 + 0.18 * pulse) * ratio
		var pos := Vector2(x, y)
		var color := Color(1.0, 0.91, 0.48, alpha)
		canvas.draw_line(pos + Vector2(-size, 0.0), pos + Vector2(size, 0.0), color, 1.0, true)
		canvas.draw_line(pos + Vector2(0.0, -size), pos + Vector2(0.0, size), color, 1.0, true)


func _draw_border_bands(canvas: CanvasItem, width: float, height: float, bt: float, wood_deep: Color, wood_dark: Color, wood_mid: Color) -> void:
	for rect in [
		Rect2(0.0, 0.0, width, bt),
		Rect2(0.0, height - bt, width, bt),
		Rect2(0.0, 0.0, bt, height),
		Rect2(width - bt, 0.0, bt, height),
	]:
		canvas.draw_rect(rect, wood_deep)
	for rect in [
		Rect2(1.0, 1.0, width - 2.0, bt - 2.0),
		Rect2(1.0, height - bt + 1.0, width - 2.0, bt - 2.0),
		Rect2(1.0, 1.0, bt - 2.0, height - 2.0),
		Rect2(width - bt + 1.0, 1.0, bt - 2.0, height - 2.0),
	]:
		canvas.draw_rect(rect, wood_dark)
	for rect in [
		Rect2(2.0, 2.0, width - 4.0, bt - 4.0),
		Rect2(2.0, height - bt + 2.0, width - 4.0, bt - 4.0),
		Rect2(2.0, 2.0, bt - 4.0, height - 4.0),
		Rect2(width - bt + 2.0, 2.0, bt - 4.0, height - 4.0),
	]:
		canvas.draw_rect(rect, wood_mid)


func _draw_thick_thunder(canvas: CanvasItem, sx: float, sy: float, color: Color, color_dark: Color, horizontal: bool, lod_active: bool = false) -> void:
	var s := 3.0
	var w := 2.0
	if lod_active:
		if horizontal:
			canvas.draw_rect(Rect2(sx - s, sy - w * 0.5, s * 2.0 + 1.0, w), color)
			canvas.draw_rect(Rect2(sx - s, sy + s - 1.0, s * 2.0 + 1.0, 1.0), color_dark)
		else:
			canvas.draw_rect(Rect2(sx - w * 0.5, sy - s, w, s * 2.0 + 1.0), color)
			canvas.draw_rect(Rect2(sx + s - 1.0, sy - s, 1.0, s * 2.0 + 1.0), color_dark)
		return
	if horizontal:
		canvas.draw_rect(Rect2(sx - s, sy - s, s * 2.0 + 1.0, w), color)
		canvas.draw_rect(Rect2(sx + s - 1.0, sy - s, w, s + w), color)
		canvas.draw_rect(Rect2(sx - s, sy, s * 2.0, w), color)
		canvas.draw_rect(Rect2(sx - s, sy, w, s + 1.0), color)
		canvas.draw_rect(Rect2(sx - s, sy + s - 1.0, s * 2.0 + 1.0, 1.0), color_dark)
	else:
		canvas.draw_rect(Rect2(sx - s, sy - s, w, s * 2.0 + 1.0), color)
		canvas.draw_rect(Rect2(sx - s, sy + s - 1.0, s + w, w), color)
		canvas.draw_rect(Rect2(sx, sy - s, w, s * 2.0), color)
		canvas.draw_rect(Rect2(sx, sy - s, s + 1.0, w), color)
		canvas.draw_rect(Rect2(sx + s - 1.0, sy - s, 1.0, s * 2.0 + 1.0), color_dark)


func _draw_stadium_electric_flow(canvas: CanvasItem, width: float, height: float, quality_scale: float) -> void:
	var now_sec: float = float(Time.get_ticks_msec()) * 0.001
	if stadium_spark_next_time_sec < 0.0:
		stadium_spark_next_time_sec = now_sec + randf_range(
			STADIUM_SPARK_MIN_INTERVAL_SEC,
			STADIUM_SPARK_MAX_INTERVAL_SEC
		)

	if stadium_spark_active_start_sec < 0.0:
		if now_sec < stadium_spark_next_time_sec:
			return
		stadium_spark_active_start_sec = now_sec
		stadium_spark_cycle_index += 1
		stadium_spark_direction = -1.0 if stadium_spark_cycle_index % 2 == 1 else 1.0

	var burst_time: float = now_sec - stadium_spark_active_start_sec
	if burst_time >= STADIUM_SPARK_BURST_DURATION_SEC:
		stadium_spark_active_start_sec = -1.0
		stadium_spark_next_time_sec = now_sec + randf_range(
			STADIUM_SPARK_MIN_INTERVAL_SEC,
			STADIUM_SPARK_MAX_INTERVAL_SEC
		)
		return

	var line_y: float = height * 0.5
	var start_x := 0.0
	var end_x: float = max(1.0, width - 1.0)
	var span: float = max(1.0, end_x - start_x)
	var pulse: float = burst_time / STADIUM_SPARK_BURST_DURATION_SEC
	var travel: float = pulse * pulse * (3.0 - 2.0 * pulse)
	if stadium_spark_direction < 0.0:
		travel = 1.0 - travel

	var head_x: float = start_x + span * travel
	var strength: float = sin(pulse * PI)
	var main_alpha: float = 72.0 + 70.0 * strength
	var branch_alpha: float = 42.0 + 48.0 * strength
	var point_step: float = STADIUM_SPARK_POINT_STEP_SEVERE_LOD if _is_severe_lod_active(quality_scale) else STADIUM_SPARK_POINT_STEP_LOD if _is_lod_active(quality_scale) else STADIUM_SPARK_POINT_STEP
	var tail_len := 96.0
	var head_lead := 10.0
	var bolt_start: float
	var bolt_end: float
	if stadium_spark_direction > 0.0:
		bolt_start = max(start_x, head_x - tail_len)
		bolt_end = min(end_x, head_x + head_lead)
	else:
		bolt_start = max(start_x, head_x - head_lead)
		bolt_end = min(end_x, head_x + tail_len)

	var points: Array[Vector2] = []
	var px := bolt_start
	var idx := 0
	while px <= bolt_end:
		var jitter_seed: float = px * 0.34 + float(stadium_spark_cycle_index) * 1.9
		var jitter: float = sin(jitter_seed) * 3.0 + sin(jitter_seed * 1.8) * 1.6
		if idx % 2 == 1:
			jitter += 2.0 if stadium_spark_direction > 0.0 else -2.0
		points.append(Vector2(px, line_y + jitter))
		px += point_step
		idx += 1

	for point_idx in range(points.size() - 1):
		canvas.draw_line(points[point_idx], points[point_idx + 1], _rgba(38.0, 214.0, 224.0, main_alpha), 2.0)

	for point_idx in range(0, max(0, points.size() - 2), 2):
		canvas.draw_line(points[point_idx], points[point_idx + 2], _rgba(224.0, 82.0, 142.0, branch_alpha), 1.0)

	canvas.draw_circle(Vector2(head_x, line_y), 3.0, _rgba(80.0, 232.0, 236.0, 86.0 + 50.0 * strength))

	var branch_count: int = _get_lod_count(
		STADIUM_SPARK_BRANCH_COUNT,
		STADIUM_SPARK_BRANCH_COUNT_LOD,
		STADIUM_SPARK_BRANCH_COUNT_SEVERE_LOD,
		quality_scale
	)
	for branch_idx in range(branch_count):
		var branch_dir := -1.0 if branch_idx % 2 == 1 else 1.0
		var branch_x: float = head_x - stadium_spark_direction * (8.0 + float(branch_idx) * 10.0)
		if branch_x < start_x or branch_x > end_x:
			continue
		@warning_ignore("shadowed_global_identifier")
		var seed: float = float(stadium_spark_cycle_index) * 2.31 + float(branch_idx) * 1.17
		var branch_len: float = 10.0 + 5.0 * sin(seed)
		var branch_y: float = line_y + branch_dir * (3.0 + 3.0 * cos(seed))
		var branch_end := Vector2(
			branch_x - stadium_spark_direction * branch_len,
			branch_y + branch_dir * (9.0 + float(branch_idx))
		)
		canvas.draw_line(Vector2(branch_x, branch_y), branch_end, _rgba(68.0, 224.0, 232.0, branch_alpha), 1.0)

	var spark_count: int = _get_lod_count(
		STADIUM_SPARK_TRAIL_SPARK_COUNT,
		STADIUM_SPARK_TRAIL_SPARK_COUNT_LOD,
		STADIUM_SPARK_TRAIL_SPARK_COUNT_SEVERE_LOD,
		quality_scale
	)
	for spark_idx in range(spark_count):
		var spark_x: float = head_x - stadium_spark_direction * (14.0 + float(spark_idx) * 18.0)
		if spark_x < start_x or spark_x > end_x:
			continue
		var spark_seed: float = float(stadium_spark_cycle_index) * 4.11 + float(spark_idx) * 1.73
		var spark_y: float = line_y + sin(spark_seed) * 18.0
		canvas.draw_circle(
			Vector2(spark_x, spark_y),
			1.0 + float(spark_idx % 2),
			_rgba(80.0, 232.0, 236.0, 48.0 + 44.0 * strength)
		)

	var center_x: float = width * 0.5
	if abs(head_x - center_x) < STADIUM_CIRCLE_RADIUS + 36.0:
		var base_angle := PI if stadium_spark_direction > 0.0 else 0.0
		var angle: float = base_angle + (travel - 0.5) * 1.2
		canvas.draw_arc(
			Vector2(center_x, line_y),
			STADIUM_CIRCLE_RADIUS,
			angle - 0.22,
			angle + 0.28,
			10 if _is_severe_lod_active(quality_scale) else 16 if _is_lod_active(quality_scale) else 24,
			_rgba(48.0, 212.0, 222.0, 46.0 + 36.0 * strength),
			2.0
		)
		canvas.draw_arc(
			Vector2(center_x, line_y),
			STADIUM_CIRCLE_RADIUS,
			angle + 0.44,
			angle + 0.62,
			8 if _is_severe_lod_active(quality_scale) else 12 if _is_lod_active(quality_scale) else 18,
			_rgba(218.0, 82.0, 142.0, 24.0 + 25.0 * strength),
			1.0
		)


func _draw_grid_particles(canvas: CanvasItem, width: float, height: float, quality_scale: float) -> void:
	_ensure_grid_particles(width, height)
	if grid_particles.is_empty():
		return
	var now_sec: float = float(Time.get_ticks_msec()) * 0.001
	var half_h: float = max(1.0, height * 0.5)
	var particle_count: int = _get_lod_count(grid_particles.size(), GRID_PARTICLE_COUNT_LOD, GRID_PARTICLE_COUNT_SEVERE_LOD, quality_scale)
	var start_index: int = 0
	if _is_lod_active(quality_scale):
		start_index = int(floor(now_sec * 12.0)) % max(1, grid_particles.size())
	for particle_idx in range(particle_count):
		var particle: Vector4 = grid_particles[(start_index + particle_idx) % grid_particles.size()]
		var speed: float = particle.z
		var phase: float = particle.y
		var y: float = height - fmod(now_sec * GRID_PARTICLE_FPS_SPEED * speed + phase, half_h)
		var alpha: float = 100.0 * (1.0 - (y - half_h) / half_h)
		if alpha <= 0.0:
			continue
		canvas.draw_circle(
			Vector2(particle.x, y),
			particle.w,
			_rgba(25.0, 25.0, 150.0, alpha)
		)


func _ensure_grid_particles(width: float, height: float) -> void:
	var layout_size := Vector2(width, height)
	if grid_particles.size() == GRID_PARTICLE_COUNT and grid_particle_layout_size == layout_size:
		return
	grid_particles.clear()
	grid_particle_layout_size = layout_size
	var rng := RandomNumberGenerator.new()
	rng.seed = 1831
	var half_h: float = max(1.0, height * 0.5)
	for _i in range(GRID_PARTICLE_COUNT):
		grid_particles.append(Vector4(
			rng.randf_range(0.0, width),
			rng.randf_range(0.0, half_h),
			rng.randf_range(0.5, 2.0),
			float(rng.randi_range(1, 3))
		))


func draw_dash_trail(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	if canvas == null:
		return

	var now_msec: int = Time.get_ticks_msec()
	var quality_scale: float = _get_playfield_quality_scale(context)
	if bool(context.get("dash_active", false)):
		_capture_dash_afterimage(context, now_msec, quality_scale)
	if dash_afterimages.is_empty():
		return
	_draw_dash_afterimages(canvas, shake_offset, now_msec)


func _capture_dash_afterimage(context: Dictionary, now_msec: int, quality_scale: float) -> void:
	var spawn_interval: int = DASH_AFTERIMAGE_LOD_SPAWN_INTERVAL_MSEC if _is_lod_active(quality_scale) else DASH_AFTERIMAGE_SPAWN_INTERVAL_MSEC
	if now_msec - dash_afterimage_last_spawn_msec < spawn_interval and not dash_afterimages.is_empty():
		return
	var uses_directional_walk := false
	var sprite_texture = context.get("player_sprite_texture", null)
	var directional_texture = _get_player_directional_walk_texture(context)
	if directional_texture is Texture2D:
		uses_directional_walk = true
		sprite_texture = directional_texture
	if not (sprite_texture is Texture2D):
		return
	var dash_timer: float = max(0.0, float(context.get("dash_timer", 0.0)))
	if dash_timer <= 0.0:
		return
	var base_alpha: float = min(DASH_AFTERIMAGE_MAX_ALPHA, DASH_AFTERIMAGE_MAX_ALPHA * (dash_timer / 15.0))
	dash_afterimages.append({
		"texture": sprite_texture,
		"source_rect": _get_player_directional_walk_region(context) if uses_directional_walk else _get_player_sprite_region(context),
		"draw_rect": _get_player_afterimage_rect(context, uses_directional_walk),
		"base_alpha": base_alpha,
		"spawn_msec": now_msec,
	})
	var afterimage_cap: int = DASH_AFTERIMAGE_LOD_MAX_COUNT if _is_lod_active(quality_scale) else DASH_AFTERIMAGE_MAX_COUNT
	while dash_afterimages.size() > afterimage_cap:
		dash_afterimages.pop_front()
	dash_afterimage_last_spawn_msec = now_msec


func _draw_dash_afterimages(canvas: CanvasItem, shake_offset: Vector2, now_msec: int) -> void:
	var write_idx := 0
	for i in range(dash_afterimages.size()):
		var afterimage: Dictionary = dash_afterimages[i]
		var spawn_msec: int = int(afterimage.get("spawn_msec", now_msec))
		var age_msec: float = float(now_msec - spawn_msec)
		var life_ratio: float = clamp(1.0 - age_msec / DASH_AFTERIMAGE_LIFETIME_MSEC, 0.0, 1.0)
		if life_ratio <= 0.0:
			continue
		var texture = afterimage.get("texture", null)
		if not (texture is Texture2D):
			continue
		var texture_typed: Texture2D = texture
		var draw_rect: Rect2 = _as_rect2(afterimage.get("draw_rect", Rect2()), Rect2())
		if draw_rect.size.x <= 0.0 or draw_rect.size.y <= 0.0:
			continue
		draw_rect.position += shake_offset
		var alpha: float = clamp(float(afterimage.get("base_alpha", DASH_AFTERIMAGE_MAX_ALPHA)) * life_ratio, 0.0, 1.0)
		canvas.draw_texture_rect_region(
			texture_typed,
			draw_rect,
			_as_rect2(afterimage.get("source_rect", Rect2()), Rect2(Vector2.ZERO, texture_typed.get_size())),
			Color(1.0, 1.0, 1.0, alpha),
			false,
			true
		)
		dash_afterimages[write_idx] = afterimage
		write_idx += 1
	dash_afterimages.resize(write_idx)


func _get_player_afterimage_rect(context: Dictionary, uses_directional_walk: bool = false) -> Rect2:
	var player_pos: Vector2 = _as_vector2(context.get("player_pos", Vector2.ZERO), Vector2.ZERO)
	var paddle_size: Vector2 = _as_vector2(context.get("player_paddle_size", Vector2(84.0, 16.0)), Vector2(84.0, 16.0))
	var player_anim_clock: float = float(context.get("player_anim_clock", 0.0))
	var smasher_body_motion: bool = _uses_smasher_body_motion(context)
	var hover_amplitude: float = float(context.get("player_hover_amplitude", 7.0)) if smasher_body_motion else 0.0
	var hover_wave: float = sin(player_anim_clock * float(context.get("player_hover_speed", 4.5)))
	var hover_offset: float = hover_wave * hover_amplitude
	var move_bob_amplitude: float = float(context.get("player_move_bob_amplitude", 5.0)) if smasher_body_motion else 0.0
	var move_bob: float = abs(sin(player_anim_clock * 10.0)) * move_bob_amplitude
	var player_draw_size: Vector2 = _as_vector2(context.get("player_sprite_draw_size", Vector2(250.0, 120.0)), Vector2(250.0, 120.0))
	if uses_directional_walk:
		player_draw_size = _as_vector2(
			context.get("player_directional_walk_draw_size", DEFAULT_PLAYER_DIRECTIONAL_WALK_DRAW_SIZE),
			DEFAULT_PLAYER_DIRECTIONAL_WALK_DRAW_SIZE
		)
	var player_paddle_scale: float = max(0.1, float(context.get("player_paddle_scale", max(1.0, paddle_size.x / 155.0))))
	player_draw_size *= player_paddle_scale
	var player_visual_y_offset: float = -hover_offset - move_bob
	return Rect2(
		player_pos.x + paddle_size.x * 0.5 - player_draw_size.x * 0.5,
		player_pos.y + paddle_size.y - player_draw_size.y + 12.0 + player_visual_y_offset,
		player_draw_size.x,
		player_draw_size.y
	)


func _get_player_sprite_region(context: Dictionary) -> Rect2:
	var frame_x: float = float(context.get("player_sprite_frame_width", 250.0)) * float(context.get("player_sprite_frame", 0))
	return Rect2(frame_x, 0.0, float(context.get("player_sprite_frame_width", 250.0)), float(context.get("player_sprite_frame_height", 120.0)))


func _get_player_directional_walk_texture(context: Dictionary) -> Variant:
	var direction: int = int(context.get("player_walk_direction", 1))
	var texture_key := "player_walk_left_texture" if direction < 0 else "player_walk_right_texture"
	return context.get(texture_key, null)


func _get_player_directional_walk_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("player_directional_walk_cell_width", 160.0))
	var cell_h: float = float(context.get("player_directional_walk_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("player_directional_walk_grid_cols", DEFAULT_PLAYER_DIRECTIONAL_WALK_GRID_COLS)))
	var max_frame: int = max(0, int(context.get("player_directional_walk_frame_count", DEFAULT_PLAYER_DIRECTIONAL_WALK_FRAME_COUNT)) - 1)
	var frame: int = clamp(int(context.get("player_sprite_frame", 0)), 0, max_frame)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _as_vector2(value, fallback: Vector2) -> Vector2:
	return Stage1ContextReader.as_vector2(value, fallback)


func _uses_smasher_body_motion(context: Dictionary) -> bool:
	var character_type: String = str(context.get("selected_character_type", "smasher")).strip_edges().to_lower()
	return character_type == "" or character_type == "smasher" or character_type == "ufo_player"


func _as_color(value, fallback: Color) -> Color:
	return Stage1ContextReader.as_color(value, fallback)


func _get_playfield_quality_scale(context: Dictionary) -> float:
	return BattleRenderQuality.effect_scale(context)


func _is_lod_active(quality_scale: float) -> bool:
	return quality_scale < 0.85


func _is_severe_lod_active(quality_scale: float) -> bool:
	return quality_scale < 0.66


func _get_lod_count(base_count: int, lod_count: int, severe_lod_count: int, quality_scale: float) -> int:
	if _is_severe_lod_active(quality_scale):
		return max(0, min(base_count, severe_lod_count))
	if not _is_lod_active(quality_scale):
		return base_count
	return max(0, min(base_count, lod_count))


func _rgb(r: float, g: float, b: float) -> Color:
	return _rgba(r, g, b, 255.0)


func _rgba(r: float, g: float, b: float, a: float) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, clamp(a / 255.0, 0.0, 1.0))


func _as_rect2(value, fallback: Rect2) -> Rect2:
	if value is Rect2:
		return value
	return fallback
