extends RefCounted

const Geometry := preload("res://scripts/stages/stage6/stage6_tetriser_geometry.gd")

const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const FxTextureCache := preload("res://scripts/stages/stage6/stage6_tetriser_fx_texture_cache.gd")
const StoneTextureCache := preload("res://scripts/stages/stage6/stage6_tetriser_stone_texture_cache.gd")
const BeamFxHost := preload("res://scripts/stages/stage6/stage6_tetriser_beam_fx_host.gd")
const CrystalFxHost := preload("res://scripts/stages/stage6/stage6_tetriser_crystal_fx_host.gd")

# Stage 6 Tetriser playfield renderer.
#
# Planning: docs/stage6_tetriser_port_plan.md
# Draws the procedural Stage 6 battle-layer state from actor draw context:
# tetrominoes, guard bars, edge walls, debris, central cube, laser, EMP, and
# Crystal Shield blocks.
#
# 초인 광선과 크리스탈 실드 두 채널만 모듈러 fx_host(셰이더 + 파티클) 경로를
# 쓴다. 나머지 채널(테트로미노/가드/큐브/EMP/벽/파편)은 이번 범위 밖이라
# 손대지 않았다.
#
# 즉시모드 폴백 처분(배치 V2 판정): 남긴다. 다만 스트로크를 걷어내고 빛으로
# 다시 그렸다. 근거는 세 가지다.
#   1) `canvas` 가 Node 가 아닌 호출자(헤드리스 프로브 등)에서는 호스트를
#      붙일 자리가 없다.
#   2) 호스트는 `call_deferred("add_child")` 로 붙는다. 생성 직후 최소 한
#      프레임은 트리 밖이라 폴백이 없으면 그 프레임이 빈다.
#   3) 노드 FX 품질 게이트 아래에서 실드/레이저가 통째로 사라지면 그건 연출
#      손실이 아니라 게임플레이 가독성 손실이다(실드는 충돌체이고 레이저
#      충전은 공정성 신호다).

# 돌무지 장군(2026-09-25 환격전화): 테트리스 색 평면 칸·흰 테두리와 네온 큐브를 손그림 돌 조각
# (StoneTextureCache)으로 바꿨다. 조각 색(모양별 식별색)은 돌 빛깔로 옅게만 옮겨 모양 구분은 남긴다.
const ASSEMBLING_ALPHA := 0.45
const STONE_BASE := Color(0.78, 0.73, 0.66, 1.0)
const STONE_TINT_AMOUNT := 0.15
const GUARD_TINT_AMOUNT := 0.22
const SUPER_EMBER := Color(1.0, 0.62, 0.28, 0.72)
const SUPER_EMBER_PAD_RATIO := 0.8
const DEBRIS_DUST := Color(0.86, 0.80, 0.70, 1.0)
const CRYSTAL_SHIELD_ORBIT_RADIUS_FALLBACK := 165.0
const CUBE_VISUAL_REFERENCE_MIN := 750.0
const CUBE_VISUAL_SIZE_RATIO := 0.09
const CUBE_VISUAL_SCALE := 0.00972
const CUBE_CAMERA_DISTANCE := 3.2
const CUBE_FOV := 360.0
# 빛돌은 왼쪽 위 앞(카메라 쪽 -z)에서 빛을 받는다. 옛 네온 큐브는 뒤에서 빛을 받아 앞면이 늘 어두웠다.
const CUBE_LIGHT_DIR := Vector3(-0.35, -0.6, -0.7)
const CUBE_STONE := Color(0.66, 0.60, 0.52, 1.0)
const CUBE_STONE_HEAT := Color(1.0, 0.56, 0.36, 1.0)
const CUBE_STONE_SPENT := Color(0.42, 0.38, 0.36, 1.0)
const CUBE_RUNE_LIGHT := Color(1.0, 0.80, 0.42, 1.0)
const CUBE_CORE_LIGHT := Color(1.0, 0.82, 0.48, 1.0)
const CUBE_ZONE_RING := Color(0.96, 0.84, 0.58, 1.0)
const EMP_LIGHT := Color(1.0, 0.86, 0.58, 1.0)
# 링 조각의 테는 반지름 0.80(조각 반폭 기준)에 있다. 옛 선 고리 반지름과 같은 자리에 오도록 키운다.
const RING_TEXTURE_RADIUS := 0.80

const BEAM_FX_HOST_NAME := "Stage6TetriserBeamFxHost"
const CRYSTAL_FX_HOST_NAME := "Stage6TetriserCrystalFxHost"
# 노드 FX 게이트. 이 아래에서는 호스트를 띄우지 않고 빛 폴백만 그린다.
const NODE_FX_QUALITY_GATE := 0.28
const DEFAULT_GAME_SIZE := Geometry.DEFAULT_SIZE

var _prewarm_step_index: int = 0
var _prewarmed: bool = false
# 빛돌 면 쿼드 UV·색. 면마다 새 배열을 만들지 않고 이 둘을 채워 쓴다.
var _cube_face_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
var _cube_face_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _beam_fx_host: Node = null
var _beam_fx_host_add_pending: bool = false
var _crystal_fx_host: Node = null
var _crystal_fx_host_add_pending: bool = false


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


# 절차 베이크 조각과 셰이더 로드는 전부 여기서 돈다(스테이지 진입 프리웜
# 체인이 stage6_tetriser_actor_renderer 를 통해 호출한다). `_draw` 안에서
# 굽지 않는다.
func prewarm_assets_step() -> bool:
	if _prewarmed:
		return true
	match _prewarm_step_index:
		0:
			if not FxTextureCache.prewarm_step():
				return false
		1:
			if not StoneTextureCache.prewarm_step():
				return false
		2:
			BeamFxHost.prewarm_assets()
		3:
			CrystalFxHost.prewarm_assets()
		_:
			_prewarmed = true
			_prewarm_step_index = 0
			return true
	_prewarm_step_index += 1
	return false


func reset() -> void:
	if _is_valid_fx_host(_beam_fx_host) and _beam_fx_host.has_method("tear_down"):
		_beam_fx_host.tear_down(false)
	if _is_valid_fx_host(_crystal_fx_host) and _crystal_fx_host.has_method("tear_down"):
		_crystal_fx_host.tear_down(false)


# 득점 / 서브 대기 / 라운드 재시작 / 리셋 / 취소 경로가 이 훅으로 들어온다.
# 논리적 가시성이 false 가 되는 것만으로는 부족하므로 노드 자체를 free 한다.
func clear_transient_canvas_items() -> void:
	_tear_down_beam_fx_host()
	_tear_down_crystal_fx_host()


func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2, _perf_logger: Object = null) -> void:
	if canvas == null:
		return
	_ensure_prewarmed()
	var cell_size: float = float(context.get("stage6_tetriser_cell_size", 20.0))
	var cube: Dictionary = context.get("stage6_tetriser_cube", {})
	if not cube.is_empty():
		_draw_cube(canvas, cube, shake_offset)
	for tetro in context.get("stage6_tetriser_tetrominoes", []):
		_draw_tetromino(canvas, tetro, cell_size, shake_offset)
	for guard in context.get("stage6_tetriser_guard_blocks", []):
		_draw_guard_block(canvas, guard, cell_size, shake_offset)
	var cell_vec := Vector2(cell_size, cell_size)
	for wall_cell in context.get("stage6_tetriser_wall_cells", []):
		_draw_wall_cell(canvas, wall_cell, cell_vec, shake_offset)
	for debris in context.get("stage6_tetriser_debris", []):
		_draw_debris(canvas, debris, shake_offset)
	for drop in context.get("stage6_tetriser_starpoint_drops", []):
		if drop is Dictionary:
			_draw_starpoint_drop(canvas, drop, shake_offset)
	_draw_laser(canvas, context, shake_offset)
	for emp in context.get("stage6_tetriser_emp", []):
		_draw_emp(canvas, emp, shake_offset)
	_draw_crystal_shield(canvas, context, shake_offset)


func _draw_laser(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	var laser: Dictionary = context.get("stage6_tetriser_laser", {})
	var quality_scale: float = _get_quality_scale(context)
	var geometry: Dictionary = _laser_geometry(laser, context, shake_offset)
	var host_showing: bool = _sync_beam_fx_host(canvas, context, geometry, quality_scale)
	if host_showing:
		return
	if laser.is_empty():
		return
	_draw_laser_light_fallback(canvas, geometry)


func _laser_geometry(laser: Dictionary, context: Dictionary, shake_offset: Vector2) -> Dictionary:
	var boss_pos: Vector2 = Geometry.boss_position(context)
	var boss_size: Vector2 = _as_vector2(context.get("boss_paddle_size", Vector2(100.0, 40.0)))
	return {
		"state": String(laser.get("state", "")),
		"progress": clampf(float(laser.get("progress", 0.0)), 0.0, 1.0),
		"origin": boss_pos + Vector2(boss_size.x * 0.5, boss_size.y) + shake_offset,
		"target": _as_vector2(laser.get("target", Vector2.ZERO)) + shake_offset,
	}


# 즉시모드 빛 폴백. draw_line 두 줄이 아니라 지면 반사 / 헤일로 / 코어 세 겹의
# 채움 쿼드 + 발사점·착탄점 플레어다. 4점 텍스처 쿼드는 draw_primitive 로
# 그린다(draw_colored_polygon 은 호출마다 삼각분할 비용, GRT-066).
func _draw_laser_light_fallback(canvas: CanvasItem, geometry: Dictionary) -> void:
	var state: String = String(geometry.get("state", ""))
	if state != "charging" and state != "firing":
		return
	var origin: Vector2 = _as_vector2(geometry.get("origin", Vector2.ZERO))
	var target: Vector2 = _as_vector2(geometry.get("target", Vector2.ZERO))
	var progress: float = clampf(float(geometry.get("progress", 0.0)), 0.0, 1.0)
	var profile: Texture2D = FxTextureCache.get_texture("beam_profile")
	var ground: Texture2D = FxTextureCache.get_texture("beam_ground")
	var flare: Texture2D = FxTextureCache.get_texture("beam_flare")
	if profile == null or ground == null or flare == null:
		return
	var core_width: float = 0.0
	var halo_width: float = 0.0
	var ground_width: float = 0.0
	var gain: float = 0.0
	if state == "charging":
		core_width = 3.0 + 6.0 * progress
		halo_width = 16.0 + 18.0 * progress
		ground_width = 46.0
		gain = 0.30 + 0.55 * progress
	else:
		var fade: float = 1.0 - progress
		core_width = 18.0 * (0.55 + 0.45 * fade)
		halo_width = 62.0 * (0.55 + 0.45 * fade)
		ground_width = 124.0 * fade
		gain = 0.45 + 0.55 * fade
	_draw_beam_quad(canvas, ground, origin, target, ground_width, Color(1.0, 0.44, 0.18, 0.16 * gain))
	_draw_beam_quad(canvas, profile, origin, target, halo_width, Color(1.0, 0.56, 0.24, 0.34 * gain))
	_draw_beam_quad(canvas, profile, origin, target, core_width, Color(1.0, 0.94, 0.76, 0.88 * gain))
	var muzzle_size: float = (118.0 if state == "firing" else 58.0) * gain
	_draw_flare_quad(canvas, flare, origin, muzzle_size, Color(1.0, 0.92, 0.78, 0.85 * gain))
	var impact_size: float = (96.0 if state == "firing" else 44.0) * gain
	_draw_flare_quad(canvas, flare, target, impact_size, Color(1.0, 0.84, 0.62, 0.72 * gain))


func _draw_beam_quad(
	canvas: CanvasItem,
	texture: Texture2D,
	origin: Vector2,
	target: Vector2,
	width: float,
	color: Color
) -> void:
	if texture == null or width <= 0.01 or color.a <= 0.002:
		return
	var delta: Vector2 = target - origin
	if delta.length_squared() <= 0.0001:
		return
	var along: Vector2 = delta.normalized()
	var across: Vector2 = Vector2(-along.y, along.x) * (width * 0.5)
	var points := PackedVector2Array([
		origin - across,
		target - across,
		target + across,
		origin + across,
	])
	# UV 는 0~1 로 정규화한다(GRT-033: 비정규화 UV 는 쿼드를 통째로 날린다).
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	var colors := PackedColorArray([color, color, color, color])
	canvas.draw_primitive(points, colors, uvs, texture)


func _draw_flare_quad(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	extent: float,
	color: Color
) -> void:
	if texture == null or extent <= 0.5 or color.a <= 0.002:
		return
	var half: float = extent * 0.5
	var points := PackedVector2Array([
		center + Vector2(-half, -half),
		center + Vector2(half, -half),
		center + Vector2(half, half),
		center + Vector2(-half, half),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	var colors := PackedColorArray([color, color, color, color])
	canvas.draw_primitive(points, colors, uvs, texture)


func _draw_emp(canvas: CanvasItem, emp: Dictionary, shake_offset: Vector2) -> void:
	var progress: float = clampf(float(emp.get("progress", 0.0)), 0.0, 1.0)
	var alpha: float = (1.0 - progress) * 0.6
	if alpha <= 0.0:
		return
	var center: Vector2 = _as_vector2(emp.get("center", Vector2.ZERO)) + shake_offset
	var radius: float = 20.0 + progress * 160.0
	var light := EMP_LIGHT
	light.a = alpha
	# 빛돌이 터뜨리는 빛 고리: 옛 파란 선 고리와 같은 반지름을 부드러운 테 조각으로 그린다.
	var ring: Texture2D = StoneTextureCache.peek_texture("ring")
	if ring == null:
		canvas.draw_arc(center, radius, 0.0, TAU, 48, light, 3.0, true)
		return
	var extent := Vector2.ONE * (radius / RING_TEXTURE_RADIUS) * 2.0
	canvas.draw_texture_rect(ring, Rect2(center - extent * 0.5, extent), false, light)


func _draw_tetromino(canvas: CanvasItem, tetro: Dictionary, cell_size: float, shake_offset: Vector2) -> void:
	var cells: Array = tetro.get("cells", [])
	if cells.is_empty():
		return
	var cs: float = float(tetro.get("cell_size", cell_size))   # super 테트로는 1.7× (34px)
	var origin: Vector2 = _as_vector2(tetro.get("origin", Vector2.ZERO)) + shake_offset
	var visible: int = mini(int(tetro.get("visible_cells", cells.size())), cells.size())
	var assembling: bool = String(tetro.get("state", "")) == "assembling"
	var is_super: bool = bool(tetro.get("super", false))
	var tint: Color = _stone_tint(tetro.get("color", STONE_BASE), STONE_TINT_AMOUNT)
	if assembling:
		tint.a = ASSEMBLING_ALPHA
	var shape: String = String(tetro.get("shape", "T"))
	var shape_seed: int = shape.unicode_at(0) if not shape.is_empty() else 84
	var cell_vec := Vector2(cs, cs)
	if is_super and not assembling:
		# 거대 낙석: 옛 주황 테두리 대신 돌 뒤로 번지는 불씨 빛.
		var glow: Texture2D = StoneTextureCache.peek_texture("glow")
		if glow != null:
			var pad := cell_vec * SUPER_EMBER_PAD_RATIO
			for idx in range(visible):
				var glow_rect := Rect2(origin + _as_vector2(cells[idx]) * cs - pad, cell_vec + pad * 2.0)
				canvas.draw_texture_rect(glow, glow_rect, false, SUPER_EMBER)
	for idx in range(visible):
		var cell: Vector2 = _as_vector2(cells[idx])
		var rect := Rect2(origin + cell * cs, cell_vec)
		# 돌 모양은 칸 좌표로 고른다: 떨어지는 동안 바뀌지 않고, 표현 난수를 쓰지 않는다.
		var stone: Texture2D = StoneTextureCache.peek_cell(shape_seed * 7 + int(cell.x) * 3 + int(cell.y) * 5)
		if stone != null:
			canvas.draw_texture_rect(stone, rect, false, tint)
		else:
			canvas.draw_rect(rect, tint)


func _draw_guard_block(canvas: CanvasItem, block: Dictionary, cell_size: float, shake_offset: Vector2) -> void:
	var cells: Array = block.get("cells", [])
	if cells.is_empty():
		return
	var origin: Vector2 = _as_vector2(block.get("origin", Vector2.ZERO)) + shake_offset
	var state: String = String(block.get("state", ""))
	var visible: int = mini(int(block.get("visible_cells", cells.size())), cells.size())
	var tint: Color = _stone_tint(block.get("color", STONE_BASE), GUARD_TINT_AMOUNT)
	if state == "assembling" or state == "sliding":
		tint.a = 0.6
	var slab: Texture2D = StoneTextureCache.peek_texture("slab")
	var cell_vec := Vector2(cell_size, cell_size)
	for idx in range(visible):
		var rect := Rect2(origin + _as_vector2(cells[idx]) * cell_size, cell_vec)
		if slab != null:
			canvas.draw_texture_rect(slab, rect, false, tint)
		else:
			canvas.draw_rect(rect, tint)


func _draw_cube(canvas: CanvasItem, cube: Dictionary, shake_offset: Vector2) -> void:
	var center: Vector2 = _as_vector2(cube.get("center", Vector2.ZERO)) + shake_offset
	var radius: float = float(cube.get("radius", 90.0))
	var rebuild: bool = bool(cube.get("rebuild", false))
	var spin: float = float(cube.get("spin", 0.0))
	var hit_progress: float = clampf(float(cube.get("hit_progress", 0.0)), 0.0, 1.0)
	var melt_progress: float = clampf(float(cube.get("melt_progress", 0.0)), 0.0, 1.0)
	# 빛돌 경계: 공이 지나가는 반지름 표시는 그대로 두고, 파란 선 대신 부드러운 금빛 테로.
	var ring: Texture2D = StoneTextureCache.peek_texture("ring")
	if ring != null:
		var zone := CUBE_ZONE_RING
		zone.a = 0.22 if rebuild else 0.42
		var zone_extent := Vector2.ONE * (radius / RING_TEXTURE_RADIUS) * 2.0
		canvas.draw_texture_rect(ring, Rect2(center - zone_extent * 0.5, zone_extent), false, zone)
	var glow: Texture2D = StoneTextureCache.peek_texture("glow")
	if glow != null:
		var core := CUBE_CORE_LIGHT
		core.a = 0.34 * (1.0 - melt_progress * 0.7)
		var glow_extent := Vector2.ONE * radius * (0.42 - 0.12 * melt_progress) * 3.4
		canvas.draw_texture_rect(glow, Rect2(center - glow_extent * 0.5, glow_extent), false, core)
	# 면은 돌 조각을 입힌 4점 쿼드(draw_primitive: 호출마다 삼각분할하지 않는다), 그 위에 금 사이로
	# 새는 속빛을 한 번 더 얹는다. 모서리 네온 선은 없앴다(면 가장자리 명암이 경계를 만든다).
	var face: Texture2D = StoneTextureCache.peek_texture("face")
	var rune: Texture2D = StoneTextureCache.peek_texture("rune")
	var rune_alpha: float = clampf((0.55 + 0.45 * hit_progress) * (1.0 - melt_progress), 0.0, 1.0)
	for face_data in _build_cube_projected_faces(center, radius, spin, hit_progress, melt_progress):
		var points: PackedVector2Array = face_data.get("points", PackedVector2Array())
		if points.size() != 4:
			continue
		_cube_face_colors.fill(face_data.get("color", CUBE_STONE))
		canvas.draw_primitive(points, _cube_face_colors, _cube_face_uvs, face)
		var facing: float = float(face_data.get("facing", 0.0))
		if rune != null and rune_alpha * facing > 0.01:
			var light := CUBE_RUNE_LIGHT
			light.a = rune_alpha * facing
			_cube_face_colors.fill(light)
			canvas.draw_primitive(points, _cube_face_colors, _cube_face_uvs, rune)

	if bool(cube.get("solve_pending", false)):
		var prog: float = float(cube.get("solve_progress", 0.0))
		canvas.draw_arc(center, radius + 4.0, 0.0, TAU, 48, Color(1.0, 0.9, 0.4, 0.3 + 0.5 * prog), 3.0, true)
	elif rebuild:
		var rp: float = float(cube.get("rebuild_progress", 0)) / maxf(1.0, float(cube.get("rebuild_needed", 5)))
		canvas.draw_arc(center, radius + 4.0, -PI * 0.5, -PI * 0.5 + TAU * rp, 48, Color(0.4, 0.9, 0.6, 0.7), 3.0, true)


func debug_build_cube_projected_faces(spin: float, radius: float = 90.0, hit_progress: float = 0.0, melt_progress: float = 0.0) -> Array:
	return _build_cube_projected_faces(Vector2.ZERO, radius, spin, hit_progress, melt_progress)


func _build_cube_projected_faces(center: Vector2, radius: float, spin: float, hit_progress: float, melt_progress: float) -> Array:
	var ang_y: float = spin * 0.55
	var ang_x: float = spin * 0.35
	var visual_size: float = _cube_visual_size(melt_progress)
	var vertices: Array = []
	for vertex in _cube_vertices():
		vertices.append(_rotate_cube_vector(vertex, ang_x, ang_y))
	var normals := _cube_normals()
	var faces: Array = []
	var face_index := 0
	for indices in _cube_faces():
		var points := PackedVector2Array()
		var depth := 0.0
		for index in indices:
			var rotated: Vector3 = vertices[int(index)]
			depth += rotated.z
			points.append(_project_cube_vertex(rotated, center, visual_size))
		depth /= maxf(1.0, float(indices.size()))
		var normal: Vector3 = _rotate_cube_vector(normals[face_index], ang_x, ang_y).normalized()
		faces.append({
			"points": points,
			"depth": depth,
			"color": _cube_face_color(normal, hit_progress, melt_progress),
			# 카메라 쪽(-z)을 볼수록 1. 속빛은 앞면에만 얹는다.
			"facing": clampf(-normal.z, 0.0, 1.0),
		})
		face_index += 1
	faces.sort_custom(Callable(self, "_sort_cube_faces_far_first"))
	return faces


func _cube_face_color(normal: Vector3, hit_progress: float, melt_progress: float) -> Color:
	# 공이 지나갈수록 달아오르고(옛 파랑→빨강 신호), 녹을수록 식어 어두워진다(옛 보라).
	var base: Color = CUBE_STONE.lerp(CUBE_STONE_HEAT, clampf(hit_progress, 0.0, 1.0) * 0.55)
	base = base.lerp(CUBE_STONE_SPENT, clampf(melt_progress, 0.0, 1.0))
	var light: float = maxf(0.0, normal.dot(CUBE_LIGHT_DIR.normalized()))
	var shade: float = 0.45 + 0.55 * light
	return Color(minf(1.0, base.r * shade), minf(1.0, base.g * shade), minf(1.0, base.b * shade), clampf(1.0 - melt_progress * 0.85, 0.0, 1.0))


func _cube_visual_size(melt_progress: float) -> float:
	var cube_size: float = CUBE_VISUAL_REFERENCE_MIN * CUBE_VISUAL_SIZE_RATIO
	var shrink: float = 1.0 - clampf(melt_progress, 0.0, 1.0) * 0.6
	return maxf(0.05, cube_size * CUBE_VISUAL_SCALE * shrink)


func _rotate_cube_vector(value: Vector3, ang_x: float, ang_y: float) -> Vector3:
	var cy: float = cos(ang_y)
	var sy: float = sin(ang_y)
	var x1: float = value.x * cy + value.z * sy
	var z1: float = -value.x * sy + value.z * cy
	var cx: float = cos(ang_x)
	var sx: float = sin(ang_x)
	var y2: float = value.y * cx - z1 * sx
	var z2: float = value.y * sx + z1 * cx
	return Vector3(x1, y2, z2)


func _project_cube_vertex(value: Vector3, center: Vector2, visual_size: float) -> Vector2:
	var zc: float = value.z + CUBE_CAMERA_DISTANCE
	var factor: float = CUBE_FOV / maxf(0.001, zc)
	return center + Vector2(value.x, value.y) * factor * (visual_size * 0.5)


func _sort_cube_faces_far_first(a: Dictionary, b: Dictionary) -> bool:
	return float(a.get("depth", 0.0)) > float(b.get("depth", 0.0))


func _cube_vertices() -> Array:
	return [
		Vector3(-1.0, -1.0, -1.0), Vector3(1.0, -1.0, -1.0), Vector3(1.0, 1.0, -1.0), Vector3(-1.0, 1.0, -1.0),
		Vector3(-1.0, -1.0, 1.0), Vector3(1.0, -1.0, 1.0), Vector3(1.0, 1.0, 1.0), Vector3(-1.0, 1.0, 1.0),
	]


func _cube_faces() -> Array:
	return [
		[0, 1, 2, 3],
		[4, 5, 6, 7],
		[0, 1, 5, 4],
		[3, 2, 6, 7],
		[1, 2, 6, 5],
		[0, 3, 7, 4],
	]


func _cube_normals() -> Array:
	return [
		Vector3(0.0, 0.0, -1.0),
		Vector3(0.0, 0.0, 1.0),
		Vector3(0.0, -1.0, 0.0),
		Vector3(0.0, 1.0, 0.0),
		Vector3(1.0, 0.0, 0.0),
		Vector3(-1.0, 0.0, 0.0),
	]


func _draw_wall_cell(canvas: CanvasItem, wall_cell: Dictionary, cell_vec: Vector2, shake_offset: Vector2) -> void:
	var rect := Rect2(_as_vector2(wall_cell.get("origin", Vector2.ZERO)) + shake_offset, cell_vec)
	var tint: Color = _stone_tint(wall_cell.get("color", STONE_BASE), STONE_TINT_AMOUNT)
	tint.a *= clampf(float(wall_cell.get("alpha", 1.0)), 0.0, 1.0)
	if tint.a <= 0.0:
		return
	var wall: Texture2D = StoneTextureCache.peek_texture("wall")
	if wall != null:
		canvas.draw_texture_rect(wall, rect, false, tint)
	else:
		canvas.draw_rect(rect, tint)


func _draw_debris(canvas: CanvasItem, debris: Dictionary, shake_offset: Vector2) -> void:
	var progress: float = clampf(float(debris.get("progress", 0.0)), 0.0, 1.0)
	var fade: float = 1.0 - progress
	if fade <= 0.0:
		return
	# 깨진 돌: 흙먼지가 번지고, 잔돌 한 조각이 작아지며 떨어진다.
	var dust := DEBRIS_DUST
	dust.a = fade * 0.55
	var chip_tint: Color = _stone_tint(debris.get("color", STONE_BASE), STONE_TINT_AMOUNT)
	chip_tint.a = clampf(fade * 1.6 - 0.6, 0.0, 1.0)
	var puff: Texture2D = StoneTextureCache.peek_texture("puff")
	var chip: Texture2D = StoneTextureCache.peek_cell(2)
	for r in debris.get("rects", []):
		var rect: Rect2 = r
		var center: Vector2 = rect.get_center() + shake_offset
		if puff == null:
			canvas.draw_rect(Rect2(rect.position + shake_offset, rect.size), dust)
			continue
		var puff_size: Vector2 = rect.size * (1.0 + progress * 1.2)
		canvas.draw_texture_rect(puff, Rect2(center - puff_size * 0.5, puff_size), false, dust)
		if chip != null and chip_tint.a > 0.0:
			var chip_size: Vector2 = rect.size * (0.55 - 0.25 * progress)
			var drop := Vector2(0.0, progress * rect.size.y * 0.6)
			canvas.draw_texture_rect(chip, Rect2(center - chip_size * 0.5 + drop, chip_size), false, chip_tint)


static func _stone_tint(color: Color, amount: float) -> Color:
	var tint := STONE_BASE.lerp(color, amount)
	tint.a = color.a
	return tint


func _draw_starpoint_drop(canvas: CanvasItem, drop: Dictionary, shake_offset: Vector2) -> void:
	var pos: Vector2 = _as_vector2(drop.get("pos", Vector2.ZERO)) + shake_offset
	var size: float = maxf(4.0, float(drop.get("size", 12.0)))
	var glow: float = clampf(float(drop.get("glow_intensity", 1.0)), 0.0, 1.4)
	var life: float = maxf(0.0, float(drop.get("life", 600.0)))
	var alpha: float = clampf(life / 60.0, 0.0, 1.0)
	var phase: float = float(Time.get_ticks_msec()) / 1000.0 * 2.8 + float(drop.get("rotation", 0.0))
	CommonStarpointVisualHost.draw_muhon_fallback(
		canvas,
		pos,
		size,
		alpha,
		glow,
		bool(drop.get("star_detector_bonus", false)),
		phase
	)


func _draw_crystal_shield(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	var blocks: Array = context.get("stage6_tetriser_crystal_shield_blocks", [])
	var quality_scale: float = _get_quality_scale(context)
	var shield: Dictionary = _crystal_shield_snapshot(blocks, context, shake_offset)
	var host_showing: bool = _sync_crystal_fx_host(canvas, context, shield, quality_scale)
	if host_showing or blocks.is_empty():
		return
	_draw_crystal_shield_light_fallback(canvas, shield)


func _crystal_shield_snapshot(blocks: Array, context: Dictionary, shake_offset: Vector2) -> Dictionary:
	var shifted: Array = []
	for value in blocks:
		if not (value is Dictionary):
			continue
		var block: Dictionary = value
		shifted.append({
			"position": _as_vector2(block.get("position", Vector2.ZERO)) + shake_offset,
			"source": _as_vector2(block.get("source", Vector2.ZERO)),
			"size": maxf(4.0, float(block.get("size", 16.0))),
			"color": block.get("color", Color(0.55, 0.90, 1.0)),
			"alpha": clampf(float(block.get("alpha", 1.0)), 0.0, 1.0),
			"evaporating": bool(block.get("evaporating", false)),
		})
	return {
		"blocks": shifted,
		"center": _as_vector2(context.get("stage6_tetriser_crystal_shield_center", Vector2.ZERO)) + shake_offset,
		"radius": float(context.get("stage6_tetriser_crystal_shield_radius", CRYSTAL_SHIELD_ORBIT_RADIUS_FALLBACK)),
		"formation_progress": clampf(float(context.get("stage6_tetriser_crystal_shield_progress", 0.0)), 0.0, 1.0),
		"freeze_active": bool(context.get("stage6_tetriser_crystal_shield_freeze_active", false)),
	}


# 즉시모드 빛 폴백. draw_rect 네 개(글로우/본체/하이라이트/테두리선)가 아니라
# 헤일로 / 결정 본체 / 코스틱 코어 세 겹의 채움 쿼드다. 형성 띠도 draw_arc
# 스트로크가 아니라 채움 고리 텍스처로 그린다.
func _draw_crystal_shield_light_fallback(canvas: CanvasItem, shield: Dictionary) -> void:
	var body: Texture2D = FxTextureCache.get_texture("crystal_body")
	var ring: Texture2D = FxTextureCache.get_texture("crystal_ring")
	var sweep: Texture2D = FxTextureCache.get_texture("crystal_sweep")
	if body == null:
		return
	if bool(shield.get("freeze_active", false)) and ring != null and sweep != null:
		var center: Vector2 = _as_vector2(shield.get("center", Vector2.ZERO))
		var radius: float = maxf(8.0, float(shield.get("radius", CRYSTAL_SHIELD_ORBIT_RADIUS_FALLBACK)))
		var progress: float = clampf(float(shield.get("formation_progress", 0.0)), 0.0, 1.0)
		var band_extent: float = (radius + 14.0 + sin(progress * TAU) * 6.0) * 2.0 / 0.78
		_draw_flare_quad(canvas, ring, center, band_extent, Color(0.55, 0.92, 1.0, 0.30))
		var sweep_extent: float = (radius - 10.0) * 2.0 / 0.72
		_draw_rotated_quad(
			canvas,
			sweep,
			center,
			sweep_extent,
			-PI * 0.5 + TAU * progress,
			Color(1.0, 0.88, 0.42, clampf(0.28 + 0.50 * progress, 0.0, 1.0))
		)
	for value in shield.get("blocks", []):
		if value is Dictionary:
			_draw_crystal_shield_block(canvas, body, value)


func _draw_crystal_shield_block(canvas: CanvasItem, body: Texture2D, block: Dictionary) -> void:
	var alpha: float = clampf(float(block.get("alpha", 1.0)), 0.0, 1.0)
	if alpha <= 0.0:
		return
	var pos: Vector2 = _as_vector2(block.get("position", Vector2.ZERO))
	var size: float = maxf(4.0, float(block.get("size", 16.0)))
	var color: Color = block.get("color", Color(0.55, 0.90, 1.0))
	# 겹 1 — 바깥 헤일로(넓고 흐린 채움).
	_draw_flare_quad(canvas, body, pos, size * 2.6, Color(color.r, color.g, color.b, 0.16 * alpha))
	# 겹 2 — 결정 본체(빛으로 찬 몸통).
	_draw_flare_quad(canvas, body, pos, size * 1.55, Color(color.r, color.g, color.b, 0.62 * alpha))
	# 겹 3 — 코스틱 코어(내부 반사가 모이는 백열점).
	_draw_flare_quad(canvas, body, pos, size * 0.72, Color(1.0, 1.0, 1.0, 0.52 * alpha))


func _draw_rotated_quad(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	extent: float,
	rotation_rad: float,
	color: Color
) -> void:
	if texture == null or extent <= 0.5 or color.a <= 0.002:
		return
	var half: float = extent * 0.5
	var right: Vector2 = Vector2(cos(rotation_rad), sin(rotation_rad)) * half
	var down: Vector2 = Vector2(-sin(rotation_rad), cos(rotation_rad)) * half
	var points := PackedVector2Array([
		center - right - down,
		center + right - down,
		center + right + down,
		center - right + down,
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	var colors := PackedColorArray([color, color, color, color])
	canvas.draw_primitive(points, colors, uvs, texture)


func get_imagegen_asset_status() -> Dictionary:
	var status := {
		"stage6_tetriser_fx_texture_roles": FxTextureCache.BAKE_STEPS.size(),
		"stage6_tetriser_fx_texture_prewarmed": FxTextureCache.is_prewarmed(),
		"stage6_tetriser_stone_texture_roles": StoneTextureCache.BAKE_STEPS.size(),
		"stage6_tetriser_stone_texture_prewarmed": StoneTextureCache.is_prewarmed(),
	}
	status.merge(BeamFxHost.build_pipeline_status(), true)
	status.merge(CrystalFxHost.build_pipeline_status(), true)
	return status


func get_beam_fx_host_debug_status() -> Dictionary:
	if not _is_valid_fx_host(_beam_fx_host) or not _beam_fx_host.has_method("get_debug_status"):
		return {}
	return _beam_fx_host.get_debug_status()


func get_crystal_fx_host_debug_status() -> Dictionary:
	if not _is_valid_fx_host(_crystal_fx_host) or not _crystal_fx_host.has_method("get_debug_status"):
		return {}
	return _crystal_fx_host.get_debug_status()


# 스테이지 진입 프리웜이 이미 돌았으면 no-op 이다. 프리웜 체인을 타지 않는
# 호출자(픽셀 프로브 등)에서만 방어적으로 한 번 굽는다.
func _ensure_prewarmed() -> void:
	if _prewarmed:
		return
	prewarm_assets()


func _get_quality_scale(context: Dictionary) -> float:
	return clampf(BattleRenderQuality.effect_scale(context), 0.0, 1.0)


func _clip_state(context: Dictionary) -> Dictionary:
	var render_scale := maxf(0.001, float(context.get("render_scale", 1.0)))
	var field_size := Vector2(Geometry.width(context), float(context.get("height", Geometry.Policy.PLAYFIELD_HEIGHT)))
	return {
		"clip_position": _as_vector2(context.get("game_offset", Vector2.ZERO)),
		"clip_size": _as_vector2_or(context.get("game_size", field_size * render_scale), field_size * render_scale),
		"render_scale": render_scale,
	}


# 반환값은 "호스트가 이 프레임을 실제로 그리고 있는가"다. false 면 호출자가
# 즉시모드 빛 폴백을 그린다.
func _sync_beam_fx_host(
	canvas: CanvasItem,
	context: Dictionary,
	geometry: Dictionary,
	quality_scale: float
) -> bool:
	var state_name: String = String(geometry.get("state", ""))
	var wants_beam: bool = state_name == "charging" or state_name == "firing"
	if quality_scale < NODE_FX_QUALITY_GATE:
		_hide_beam_fx_host()
		return false
	if not wants_beam and not _beam_fx_host_is_showing():
		_hide_beam_fx_host()
		return false
	var host: Node = _get_or_create_beam_fx_host(canvas)
	if host == null or not host.has_method("sync_state"):
		return false
	var state: Dictionary = _clip_state(context)
	state["laser_state"] = state_name
	state["progress"] = clampf(float(geometry.get("progress", 0.0)), 0.0, 1.0)
	state["origin"] = _as_vector2(geometry.get("origin", Vector2.ZERO))
	state["target"] = _as_vector2(geometry.get("target", Vector2.ZERO))
	state["quality_scale"] = quality_scale
	host.sync_state(state, true)
	return _beam_fx_host_is_showing()


func _sync_crystal_fx_host(
	canvas: CanvasItem,
	context: Dictionary,
	shield: Dictionary,
	quality_scale: float
) -> bool:
	var blocks: Array = shield.get("blocks", []) as Array
	if quality_scale < NODE_FX_QUALITY_GATE or blocks.is_empty():
		_hide_crystal_fx_host()
		return false
	var host: Node = _get_or_create_crystal_fx_host(canvas)
	if host == null or not host.has_method("sync_state"):
		return false
	var state: Dictionary = _clip_state(context)
	state["blocks"] = blocks
	state["center"] = shield.get("center", Vector2.ZERO)
	state["radius"] = shield.get("radius", CRYSTAL_SHIELD_ORBIT_RADIUS_FALLBACK)
	state["formation_progress"] = shield.get("formation_progress", 0.0)
	state["freeze_active"] = shield.get("freeze_active", false)
	state["quality_scale"] = quality_scale
	host.sync_state(state, true)
	return _crystal_fx_host_is_showing()


func _beam_fx_host_is_showing() -> bool:
	if not _is_valid_fx_host(_beam_fx_host) or not _beam_fx_host.has_method("is_showing"):
		return false
	if not _beam_fx_host.is_inside_tree():
		return false
	return bool(_beam_fx_host.is_showing())


func _crystal_fx_host_is_showing() -> bool:
	if not _is_valid_fx_host(_crystal_fx_host) or not _crystal_fx_host.has_method("is_showing"):
		return false
	if not _crystal_fx_host.is_inside_tree():
		return false
	return bool(_crystal_fx_host.is_showing())


func _hide_beam_fx_host() -> void:
	if _is_valid_fx_host(_beam_fx_host) and _beam_fx_host.has_method("set_active"):
		_beam_fx_host.set_active(false)


func _hide_crystal_fx_host() -> void:
	if _is_valid_fx_host(_crystal_fx_host) and _crystal_fx_host.has_method("set_active"):
		_crystal_fx_host.set_active(false)


func _tear_down_beam_fx_host() -> void:
	if _is_valid_fx_host(_beam_fx_host):
		if _beam_fx_host.has_method("tear_down"):
			_beam_fx_host.tear_down(true)
		else:
			_beam_fx_host.queue_free()
	_beam_fx_host = null
	_beam_fx_host_add_pending = false


func _tear_down_crystal_fx_host() -> void:
	if _is_valid_fx_host(_crystal_fx_host):
		if _crystal_fx_host.has_method("tear_down"):
			_crystal_fx_host.tear_down(true)
		else:
			_crystal_fx_host.queue_free()
	_crystal_fx_host = null
	_crystal_fx_host_add_pending = false


func _get_or_create_beam_fx_host(canvas: CanvasItem) -> Node:
	if _is_valid_fx_host(_beam_fx_host):
		return _beam_fx_host
	if not (canvas is Node):
		return null
	var parent: Node = canvas as Node
	var existing: Node = parent.get_node_or_null(BEAM_FX_HOST_NAME)
	if _is_valid_fx_host(existing):
		_beam_fx_host = existing
		_beam_fx_host_add_pending = false
		return _beam_fx_host
	_beam_fx_host = BeamFxHost.new()
	_beam_fx_host.name = BEAM_FX_HOST_NAME
	_beam_fx_host.visible = false
	if not _beam_fx_host_add_pending:
		_beam_fx_host_add_pending = true
		parent.call_deferred("add_child", _beam_fx_host)
	return _beam_fx_host


func _get_or_create_crystal_fx_host(canvas: CanvasItem) -> Node:
	if _is_valid_fx_host(_crystal_fx_host):
		return _crystal_fx_host
	if not (canvas is Node):
		return null
	var parent: Node = canvas as Node
	var existing: Node = parent.get_node_or_null(CRYSTAL_FX_HOST_NAME)
	if _is_valid_fx_host(existing):
		_crystal_fx_host = existing
		_crystal_fx_host_add_pending = false
		return _crystal_fx_host
	_crystal_fx_host = CrystalFxHost.new()
	_crystal_fx_host.name = CRYSTAL_FX_HOST_NAME
	_crystal_fx_host.visible = false
	if not _crystal_fx_host_add_pending:
		_crystal_fx_host_add_pending = true
		parent.call_deferred("add_child", _crystal_fx_host)
	return _crystal_fx_host


func _is_valid_fx_host(host: Node) -> bool:
	return host != null and is_instance_valid(host) and not host.is_queued_for_deletion()


func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2.ZERO


func _as_vector2_or(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2 and (value as Vector2).length_squared() > 0.0:
		return value
	return fallback
