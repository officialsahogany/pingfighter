extends RefCounted

# 최종 승리 점수판 뒤 진달래 꽃잎 벽 (사용자 결정 2026-09-20).
#
# 레퍼런스: Sclash 라운드 승리 벚꽃 전환 — 화면 1/8~1/5 크기의 붓질 꽃잎이
# 위·좌우 위 모서리에서 쏟아져 들어와 화면을 덮는다. 환격전은 조선풍이므로
# 진달래(분홍 자주, 끝이 살짝 갈라진 긴 타원 꽃잎)로 옮긴다.
#
# 그리기 자리: `scoreboard_overlay_renderer.draw` 의 그림자 딤 다음, 빛줄기·박·
# 두루마리·초상 명판 이전. 동그라미 친 세 요소(점수판·승리 초상·박)가 전부
# 앞에 오도록 z 순서를 따로 만들지 않고 즉시 모드 체인 순서만 쓴다.
#
# 계약
#   - 원래 등장/배치/흔들림을 보존한다. ScoreboardState가 무혼 완료 후 퇴장만 연다.
#     퇴장은 밀어내기가 아니라 빛에 녹아 사라지기다 (사용자 결정 2026-09-21): 제자리에서
#     분홍이 따뜻한 흰빛으로 달아오르며(정점 색 >1 로 텍스처를 포화) 살짝 부풀고 떠오른 뒤
#     알파가 꺼진다. 꽃잎마다 h_delay 로 시차를 둔다.
#     흔들림 시계는 보상 대기/스킵과 독립적으로 흐르고 reset에서 함께 초기화된다.
#   - 배치는 격자 + 해시 지터의 고정 배치표다. RNG 를 쓰지 않는다 (게임 RNG 무접촉).
#   - 승자 스포트라이트 타원(`_get_winner_shadow_rect`) 안쪽 꽃잎은 그리지 않는다.
#   - draw 경로는 할당·이미지 작업·리소스 조회를 하지 않는다. 텍스처·UV 는
#     부트 프리웜(`prewarm_assets`)에서만 만든다 (GRT-003 / GRT-063).
#   - 회전 쿼드는 `draw_primitive` 텍스처 쿼드로 낸다 (GRT-066). `draw_set_transform`
#     은 배틀 캔버스 변환을 되돌리므로 쓰지 않는다 (GRT-061).
#
# 자산
#   imagegen(Codex) 아틀라스 `ATLAS_PATH` (4x2 셀, 셀당 꽃잎 1장, 투명 배경) 가
#   있으면 그것을 쓰고, 없으면 절차 베이크 4장(+좌우 뒤집기 4) 으로 대체한다.
#   지시문: docs/victory_azalea_petals_imagegen_codex_directive_2026_09_20.md

const VictoryAzaleaTimeline := preload("res://scripts/hud/victory_azalea_timeline.gd")

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ScoreboardOverlayVictoryRenderer := preload("res://scripts/hud/scoreboard_overlay_victory_renderer.gd")

const ATLAS_PATH := "res://assets/sprites/hud/scoreboard_victory_azalea_petals_imagegen_v1.png"
const ATLAS_COLS := 4
const ATLAS_ROWS := 2
const CELL_COUNT := ATLAS_COLS * ATLAS_ROWS

const PROCEDURAL_CELL := 96
const PROCEDURAL_SHAPES := 4

# 타임라인 — 박이 터지는 프레임에 첫 꽃잎이 들어온다.
const ENTRY_START: float = ScoreboardOverlayVictoryRenderer.CELEBRATION_OPEN_START
const ENTRY_DURATION := 0.42
const ENTRY_STAGGER := 0.34
const ENTRY_ALPHA_PORTION := 0.35

# 배치표 — 앞 겹(큰 꽃잎)과 뒤 겹(작고 어두운 꽃잎). 화면 밖 6% 까지 깔아
# 가장자리에서 잘린 꽃잎이 보이게 한다 (와이드 세로 띠는 band 로 확장).
# 셀은 정사각(256/96)이고 꽃잎이 그 안에 가로로 누워 있으므로 쿼드도 정사각으로
# 낸다 (PETAL_ASPECT 1.0). 0.62 로 눌러 그리면 꽃잎이 납작해지고 벽이 성긴다
# (imagegen 착지 1차 캡처, 2026-09-20).
const FRONT_COLS := 8
const FRONT_ROWS := 8
const BACK_COLS := 6
const BACK_ROWS := 6
const EDGE_BLEED := 0.06
const FRONT_SIZE_RATIO := 0.34
const BACK_SIZE_RATIO := 0.22
const PETAL_ASPECT := 1.0
const JITTER_RATIO := 0.55
const PETAL_ALPHA := 0.94
const BACK_TINT := Color(0.74, 0.66, 0.72, 1.0)
const FRONT_TINT := Color(1.0, 1.0, 1.0, 1.0)
const EXCLUSION_GROW := 1.22

const EXIT_STAGGER := 0.12
const EXIT_DURATION: float = VictoryAzaleaTimeline.EXIT_DURATION - EXIT_STAGGER
# 빛에 녹는 퇴장: 앞 55% 동안 달아오르고, 30% 지점부터 꺼진다. 정점 색 곱은 분홍(0.90,0.55,0.70)을
# 따뜻한 흰빛으로 포화시키는 값이다 (r 1.3배, g 2.4배, b 1.6배 추가).
const EXIT_GLOW_PORTION := 0.55
const EXIT_FADE_START := 0.30
const EXIT_SWELL := 0.30
const EXIT_LIFT := 22.0
const EXIT_GLOW_GAIN := Color(1.3, 2.4, 1.6, 0.0)
# 고퀄 겹 (사용자 요청 2026-09-21): 꽃잎 뒤 따뜻한 빛 무리(halo) + 꽃잎에서 떨어져 떠오르는 빛 알갱이(motes).
# 같은 즉시 모드 체인 안에서 MIX 로만 그린다 (꽃잎별 셰이더/ADD 재질은 공유 캔버스에 붙일 수 없다).
const EXIT_HALO_SCALE := 1.75
const EXIT_HALO_ALPHA := 0.50
const EXIT_HALO_COLOR := Color(1.0, 0.93, 0.78, 1.0)
const EXIT_HALO_FADE_START := 0.55
const EXIT_MOTES_PER_PETAL := 5
const EXIT_MOTE_RISE := 78.0
const EXIT_MOTE_SIZE := 7.5
const EXIT_MOTE_COLOR := Color(1.4, 1.3, 1.1, 1.0)
const EXIT_MOTE_LIFE := 0.45
const HALO_TEXTURE_SIZE := 64
const MOTE_TEXTURE_SIZE := 16
const TOTAL_COUNT := BACK_COLS * BACK_ROWS + FRONT_COLS * FRONT_ROWS

const DRIFT_X := 7.0
const DRIFT_Y := 5.0
const DRIFT_ROT := 0.075

# 진달래 팔레트 (절차 베이크 전용, imagegen 은 자체 채색).
const AZALEA_DEEP := Color(0.78, 0.30, 0.52, 1.0)
const AZALEA_MID := Color(0.90, 0.53, 0.70, 1.0)
const AZALEA_LIGHT := Color(0.97, 0.78, 0.86, 1.0)
const AZALEA_THROAT := Color(0.62, 0.20, 0.40, 1.0)

static var _atlas_texture: Texture2D = null
static var _halo_texture: Texture2D = null
static var _mote_texture: Texture2D = null
static var _full_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
static var _cell_uvs: Array[PackedVector2Array] = []
static var _asset_source := ""
static var _prewarmed := false

var _sample_rest := Vector2.ZERO
var _sample_center := Vector2.ZERO
var _sample_half := Vector2.ZERO
var _sample_rotation := 0.0
var _sample_alpha := 0.0
var _sample_glow := 0.0
var _sample_exit := 0.0
var _sample_index := 0
var _sample_progress := 0.0
var _sample_excluded := false
var _sample_cell := 0

var last_draw_count := 0
var last_exit_extra_count := 0
var _points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])


# ---------------------------------------------------------------- prewarm

static func prewarm_assets() -> bool:
	if _prewarmed and _atlas_texture != null:
		return true
	_cell_uvs.clear()
	if ProjectResourceLoader.texture_resource_exists(ATLAS_PATH):
		var texture: Texture2D = ProjectResourceLoader.load_texture(
			ATLAS_PATH,
			"Victory azalea petal atlas is missing: %s",
			"Failed to load victory azalea petal atlas: %s"
		)
		if texture != null:
			_atlas_texture = texture
			_asset_source = "imagegen"
			for row in range(ATLAS_ROWS):
				for col in range(ATLAS_COLS):
					_cell_uvs.append(_cell_uv(col, row, ATLAS_COLS, ATLAS_ROWS, false))
	if _atlas_texture == null:
		_atlas_texture = _bake_procedural_atlas()
		_asset_source = "procedural"
		for shape in range(PROCEDURAL_SHAPES):
			_cell_uvs.append(_cell_uv(shape, 0, PROCEDURAL_SHAPES, 1, false))
		for shape in range(PROCEDURAL_SHAPES):
			_cell_uvs.append(_cell_uv(shape, 0, PROCEDURAL_SHAPES, 1, true))
	if _halo_texture == null:
		_halo_texture = _bake_radial(HALO_TEXTURE_SIZE, 2.2)
	if _mote_texture == null:
		_mote_texture = _bake_radial(MOTE_TEXTURE_SIZE, 1.4)
	_prewarmed = _atlas_texture != null and not _cell_uvs.is_empty() and _halo_texture != null and _mote_texture != null
	return _prewarmed


static func release_assets_for_tests() -> void:
	_atlas_texture = null
	_halo_texture = null
	_mote_texture = null
	_cell_uvs.clear()
	_asset_source = ""
	_prewarmed = false


static func get_asset_status() -> Dictionary:
	return {
		"ready": _prewarmed,
		"source": _asset_source,
		"cells": _cell_uvs.size(),
	}


# 수련장 꽃잎 드리프트(tower_training_petal_drift_renderer) 가 같은 아틀라스·셀 UV 를
# 재사용한다. prewarm_assets() 뒤에만 유효하며 draw 경로에서 로드하지 않는다.
static func get_atlas_texture() -> Texture2D:
	return _atlas_texture if _prewarmed else null


static func get_cell_uv(cell: int) -> PackedVector2Array:
	if _cell_uvs.is_empty():
		return _full_uvs
	return _cell_uvs[posmod(cell, _cell_uvs.size())]


static func _cell_uv(col: int, row: int, cols: int, rows: int, flip_x: bool) -> PackedVector2Array:
	var u0: float = float(col) / float(cols)
	var u1: float = float(col + 1) / float(cols)
	var v0: float = float(row) / float(rows)
	var v1: float = float(row + 1) / float(rows)
	if flip_x:
		var swap: float = u0
		u0 = u1
		u1 = swap
	return PackedVector2Array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)])


# ---------------------------------------------------------------- draw

func draw(
	canvas: CanvasItem,
	gameplay_width: float,
	gameplay_height: float,
	band: float,
	alpha: float,
	scoreboard_timer: float,
	exclusion_rect: Rect2,
	motion_time: float = -1.0
) -> void:
	last_draw_count = 0
	last_exit_extra_count = 0
	if canvas == null or alpha <= 0.001 or not _prewarmed or _atlas_texture == null:
		return
	if scoreboard_timer <= ENTRY_START or scoreboard_timer >= VictoryAzaleaTimeline.END_TIME:
		return
	var cover := _cover_rect(gameplay_width, gameplay_height, band)
	var exclusion_center: Vector2 = exclusion_rect.get_center()
	var exclusion_radii: Vector2 = _exclusion_radii(exclusion_rect)
	var base_size: float = minf(gameplay_width, gameplay_height)
	var drift_time: float = scoreboard_timer if motion_time < 0.0 else motion_time
	_draw_layer(
		canvas, cover, BACK_COLS, BACK_ROWS, base_size * BACK_SIZE_RATIO, BACK_TINT, 1000,
		scoreboard_timer, drift_time, alpha, exclusion_center, exclusion_radii
	)
	_draw_layer(
		canvas, cover, FRONT_COLS, FRONT_ROWS, base_size * FRONT_SIZE_RATIO, FRONT_TINT, 0,
		scoreboard_timer, drift_time, alpha, exclusion_center, exclusion_radii
	)


func _draw_layer(
	canvas: CanvasItem, cover: Rect2, cols: int, rows: int, petal_width: float,
	tint: Color, seed_base: int, timer: float, motion_time: float,
	alpha: float, exclusion_center: Vector2, exclusion_radii: Vector2
) -> void:
	for row in range(rows):
		for col in range(cols):
			_sample_petal(col, row, cols, rows, petal_width, seed_base, cover, timer, motion_time, exclusion_center, exclusion_radii)
			if _sample_alpha <= 0.001:
				continue
			if _sample_exit > 0.0:
				_draw_exit_halo(canvas, alpha)
			_draw_petal(canvas, _sample_center, _sample_half, _sample_rotation, _sample_cell,
				Color(
					tint.r * (1.0 + EXIT_GLOW_GAIN.r * _sample_glow),
					tint.g * (1.0 + EXIT_GLOW_GAIN.g * _sample_glow),
					tint.b * (1.0 + EXIT_GLOW_GAIN.b * _sample_glow),
					_sample_alpha * alpha
				))
			last_draw_count += 1
			if _sample_exit > 0.0:
				_draw_exit_motes(canvas, alpha)


# Original landed layout and entry formulas, shared by draw and the test probe.
# Only the ambient clock and the reward-controlled melt-into-light exit are new.
func _sample_petal(
	col: int, row: int, cols: int, rows: int, petal_width: float, seed_base: int,
	cover: Rect2, timer: float, motion_time: float,
	exclusion_center: Vector2, exclusion_radii: Vector2
) -> void:
	var cell_w: float = cover.size.x / float(cols)
	var cell_h: float = cover.size.y / float(rows)
	var half := Vector2(petal_width * 0.5, petal_width * PETAL_ASPECT * 0.5)
	var index: int = seed_base + row * cols + col
	_sample_index = index
	var h_x: float = _stable_random(index, 1.0)
	var h_y: float = _stable_random(index, 2.0)
	var h_rot: float = _stable_random(index, 3.0)
	var h_delay: float = _stable_random(index, 4.0)
	var h_cell: float = _stable_random(index, 5.0)
	var h_scale: float = _stable_random(index, 6.0)
	_sample_rest = Vector2(
		cover.position.x + (float(col) + 0.5 + (h_x - 0.5) * JITTER_RATIO) * cell_w,
		cover.position.y + (float(row) + 0.5 + (h_y - 0.5) * JITTER_RATIO) * cell_h
	)
	_sample_excluded = _inside_exclusion(_sample_rest, exclusion_center, exclusion_radii, half)
	_sample_progress = clampf((timer - ENTRY_START - h_delay * ENTRY_STAGGER) / ENTRY_DURATION, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - _sample_progress, 3.0)
	var spawn_offset: Vector2 = _spawn_offset(col, cols, cover)
	var drift := Vector2(
		sin(motion_time * 0.9 + h_x * TAU) * DRIFT_X,
		sin(motion_time * 0.7 + h_y * TAU) * DRIFT_Y
	)
	_sample_center = _sample_rest + spawn_offset * (1.0 - eased) + drift * eased
	_sample_rotation = (
		(h_rot - 0.5) * PI
		+ (1.0 - eased) * 2.4 * (1.0 if h_rot > 0.5 else -1.0)
		+ sin(motion_time * 0.8 + h_rot * TAU) * DRIFT_ROT
	)
	var scale: float = lerpf(0.72, 1.0, eased) * lerpf(0.86, 1.14, h_scale)
	_sample_half = half * scale
	_sample_cell = int(h_cell * float(_cell_uvs.size())) % _cell_uvs.size()
	_sample_alpha = PETAL_ALPHA * _smoothstep01(_sample_progress / ENTRY_ALPHA_PORTION)
	var exit_age: float = timer - VictoryAzaleaTimeline.HOLD_TIME - h_delay * EXIT_STAGGER
	var exit_progress: float = _smoothstep01(exit_age / EXIT_DURATION)
	# 빛에 녹아 사라지기: 제자리에서 달아오르고(glow), 살짝 부풀며 떠오른 뒤 꺼진다.
	_sample_exit = exit_progress
	_sample_glow = _smoothstep01(exit_progress / EXIT_GLOW_PORTION)
	_sample_half *= 1.0 + EXIT_SWELL * exit_progress
	_sample_center += Vector2(0.0, -EXIT_LIFT * exit_progress)
	_sample_rotation += (h_rot - 0.5) * 0.3 * exit_progress
	_sample_alpha *= 1.0 - _smoothstep01((exit_progress - EXIT_FADE_START) / (1.0 - EXIT_FADE_START))
	if _sample_excluded or _sample_progress <= 0.0 or timer >= VictoryAzaleaTimeline.END_TIME:
		_sample_alpha = 0.0


static func _cover_rect(width: float, height: float, band: float) -> Rect2:
	return Rect2(-width * EDGE_BLEED, -band - height * EDGE_BLEED,
		width * (1.0 + EDGE_BLEED * 2.0), height * (1.0 + EDGE_BLEED * 2.0) + band * 2.0)


func _draw_petal(
	canvas: CanvasItem,
	center: Vector2,
	half: Vector2,
	rotation: float,
	cell: int,
	color: Color
) -> void:
	if color.a <= 0.001:
		return
	var cos_r: float = cos(rotation)
	var sin_r: float = sin(rotation)
	var ax := Vector2(cos_r, sin_r) * half.x
	var ay := Vector2(-sin_r, cos_r) * half.y
	_points[0] = center - ax - ay
	_points[1] = center + ax - ay
	_points[2] = center + ax + ay
	_points[3] = center - ax + ay
	_colors[0] = color
	_colors[1] = color
	_colors[2] = color
	_colors[3] = color
	canvas.draw_primitive(_points, _colors, _cell_uvs[cell], _atlas_texture)


# 축 정렬 소프트 쿼드 (halo / mote). 정점·색 배열 재사용, 할당 없음.
func _draw_soft_quad(canvas: CanvasItem, center: Vector2, half: Vector2, texture: Texture2D, color: Color) -> void:
	if color.a <= 0.001 or texture == null:
		return
	_points[0] = center - half
	_points[1] = Vector2(center.x + half.x, center.y - half.y)
	_points[2] = center + half
	_points[3] = Vector2(center.x - half.x, center.y + half.y)
	_colors[0] = color
	_colors[1] = color
	_colors[2] = color
	_colors[3] = color
	canvas.draw_primitive(_points, _colors, _full_uvs, texture)


# 꽃잎 뒤 따뜻한 빛 무리: 달아오름(glow)에 맞춰 커지고, 후반에 꽃잎과 함께 잦아든다.
func _draw_exit_halo(canvas: CanvasItem, alpha: float) -> void:
	var fade: float = 1.0 - _smoothstep01((_sample_exit - EXIT_HALO_FADE_START) / (1.0 - EXIT_HALO_FADE_START))
	var halo_alpha: float = EXIT_HALO_ALPHA * _sample_glow * fade * alpha
	if halo_alpha <= 0.001:
		return
	var radius: float = _sample_half.x * EXIT_HALO_SCALE * (0.75 + 0.45 * _sample_exit)
	_draw_soft_quad(canvas, _sample_center, Vector2(radius, radius * 0.82), _halo_texture,
		Color(EXIT_HALO_COLOR.r, EXIT_HALO_COLOR.g, EXIT_HALO_COLOR.b, halo_alpha))
	last_exit_extra_count += 1


# 꽃잎에서 떨어져 위로 떠오르는 빛 알갱이. 꽃잎별 고정 해시, 탄생 시점 시차, 종 모양 알파.
func _draw_exit_motes(canvas: CanvasItem, alpha: float) -> void:
	for mote in range(EXIT_MOTES_PER_PETAL):
		var seed: int = _sample_index * 16 + mote
		var birth: float = 0.18 + 0.5 * _stable_random(seed, 21.0)
		var local: float = (_sample_exit - birth) / EXIT_MOTE_LIFE
		if local <= 0.0 or local >= 1.0:
			continue
		var origin := Vector2(
			(_stable_random(seed, 22.0) - 0.5) * _sample_half.x * 1.3,
			(_stable_random(seed, 23.0) - 0.5) * _sample_half.y * 1.1
		)
		var rise: float = EXIT_MOTE_RISE * (0.65 + 0.7 * _stable_random(seed, 24.0))
		var sway: float = sin(local * 5.5 + _stable_random(seed, 25.0) * TAU) * 7.0
		var pos: Vector2 = _sample_center + origin + Vector2(sway, -rise * local * local * (2.0 - local))
		var size: float = EXIT_MOTE_SIZE * (0.55 + 0.9 * _stable_random(seed, 26.0)) * (1.0 - 0.35 * local)
		var mote_alpha: float = sin(local * PI) * alpha * (0.7 + 0.3 * _stable_random(seed, 27.0))
		_draw_soft_quad(canvas, pos, Vector2(size, size), _mote_texture,
			Color(EXIT_MOTE_COLOR.r, EXIT_MOTE_COLOR.g, EXIT_MOTE_COLOR.b, mote_alpha))
		last_exit_extra_count += 1


static func _spawn_offset(col: int, cols: int, cover: Rect2) -> Vector2:
	# 왼쪽 1/3 은 왼쪽 위, 오른쪽 1/3 은 오른쪽 위, 가운데는 바로 위에서 들어온다.
	var third: float = float(col) / float(maxi(1, cols - 1))
	var dx: float = 0.0
	if third < 0.34:
		dx = -cover.size.x * 0.42
	elif third > 0.66:
		dx = cover.size.x * 0.42
	return Vector2(dx, -cover.size.y * 0.62)


# 빈 rect(승자 타원 없음)는 배제하지 않는다. 그 외에는 타원을 1.22배 키우고 꽃잎 반폭의 35% 를 더한다.
static func _exclusion_radii(exclusion_rect: Rect2) -> Vector2:
	if exclusion_rect.size.x <= 0.0 or exclusion_rect.size.y <= 0.0:
		return Vector2.ZERO
	return Vector2(
		maxf(8.0, exclusion_rect.size.x * 0.5 * EXCLUSION_GROW),
		maxf(8.0, exclusion_rect.size.y * 0.5 * EXCLUSION_GROW)
	)


static func _inside_exclusion(rest: Vector2, center: Vector2, radii: Vector2, half: Vector2) -> bool:
	if radii.x <= 0.0 or radii.y <= 0.0:
		return false
	var dx: float = (rest.x - center.x) / (radii.x + half.x * 0.35)
	var dy: float = (rest.y - center.y) / (radii.y + half.y * 0.35)
	return dx * dx + dy * dy < 1.0


static func _stable_random(index: int, salt: float) -> float:
	var value: float = sin(float(index + 1) * 12.9898 + salt * 78.233) * 43758.5453
	return value - floorf(value)


static func _smoothstep01(value: float) -> float:
	var t: float = clampf(value, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------- tests

# Allocations are restricted to this test probe; production uses the same sampler.
func resolve_layout_for_tests(
	gameplay_width: float, gameplay_height: float, band: float, scoreboard_timer: float,
	exclusion_rect: Rect2, motion_time: float = -1.0
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _prewarmed:
		return result
	var cover := _cover_rect(gameplay_width, gameplay_height, band)
	var exclusion_center: Vector2 = exclusion_rect.get_center()
	var exclusion_radii: Vector2 = _exclusion_radii(exclusion_rect)
	var base_size: float = minf(gameplay_width, gameplay_height)
	var drift_time: float = scoreboard_timer if motion_time < 0.0 else motion_time
	for layer in [
		[BACK_COLS, BACK_ROWS, base_size * BACK_SIZE_RATIO, 1000, "back"],
		[FRONT_COLS, FRONT_ROWS, base_size * FRONT_SIZE_RATIO, 0, "front"],
	]:
		var cols: int = int(layer[0])
		var rows: int = int(layer[1])
		for row in range(rows):
			for col in range(cols):
				_sample_petal(col, row, cols, rows, float(layer[2]), int(layer[3]), cover,
					scoreboard_timer, drift_time, exclusion_center, exclusion_radii)
				result.append({
					"layer": str(layer[4]), "index": int(layer[3]) + row * cols + col,
					"rest": _sample_rest, "center": _sample_center, "half": _sample_half,
					"rotation": _sample_rotation, "cell": _sample_cell, "alpha": _sample_alpha,
					"glow": _sample_glow, "exit": _sample_exit,
					"excluded": _sample_excluded, "progress": _sample_progress,
					"visible": _sample_alpha > 0.001,
				})
	return result


# ---------------------------------------------------------------- procedural bake

# 부트 프리웜 전용. 부드러운 원형 빛 조각 (halo / mote). 알파 = (1 - r)^power.
static func _bake_radial(size: int, power: float) -> Texture2D:
	var bytes := PackedByteArray()
	bytes.resize(size * size * 4)
	var half: float = float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = pow(clampf(1.0 - r, 0.0, 1.0), power)
			var offset: int = (y * size + x) * 4
			bytes[offset] = 255
			bytes[offset + 1] = 255
			bytes[offset + 2] = 255
			bytes[offset + 3] = int(a * 255.0)
	var image: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, bytes)
	return ImageTexture.create_from_image(image)


# 부트 프리웜 전용. 진달래 꽃잎 4장(셀 96px) 을 한 줄 아틀라스로 굽는다.
# 드로우 경로에서는 절대 호출하지 않는다.
static func _bake_procedural_atlas() -> Texture2D:
	var width: int = PROCEDURAL_CELL * PROCEDURAL_SHAPES
	var height: int = PROCEDURAL_CELL
	var bytes := PackedByteArray()
	bytes.resize(width * height * 4)
	var half: float = float(PROCEDURAL_CELL) * 0.5
	for shape in range(PROCEDURAL_SHAPES):
		var shape_seed: float = float(shape) * 3.7
		var edge_wobble: float = 0.05 + 0.02 * float(shape)
		var notch_depth: float = 0.10 + 0.05 * _stable_random(shape, 11.0)
		var streak_freq: float = 9.0 + 3.0 * _stable_random(shape, 12.0)
		var origin_x: int = shape * PROCEDURAL_CELL
		for y in range(height):
			var ny: float = (float(y) + 0.5 - half) / half
			for x in range(PROCEDURAL_CELL):
				var nx: float = (float(x) + 0.5 - half) / half
				# 긴 타원(가로 0.86, 세로 0.56) + 끝(오른쪽) 살짝 갈라짐 + 붓 가장자리 흔들림.
				var angle: float = atan2(ny, nx)
				var wobble: float = (
					1.0
					+ edge_wobble * sin(angle * 5.0 + shape_seed)
					+ edge_wobble * 0.6 * sin(angle * 11.0 + shape_seed * 1.7)
				)
				var rx: float = 0.86 * wobble
				var ry: float = 0.56 * wobble
				var ellipse: float = (nx * nx) / (rx * rx) + (ny * ny) / (ry * ry)
				var notch: float = 0.0
				if nx > 0.35:
					var tip: float = (nx - 0.35) / 0.55
					notch = notch_depth * tip * tip * (1.0 - clampf(absf(ny) / 0.16, 0.0, 1.0))
				var coverage: float = 1.0 - ellipse - notch
				var edge_soft: float = 0.16
				var alpha: float = clampf(coverage / edge_soft + 0.5, 0.0, 1.0)
				alpha = alpha * alpha * (3.0 - 2.0 * alpha)
				var offset: int = ((y * width) + origin_x + x) * 4
				if alpha <= 0.002:
					bytes[offset] = 0
					bytes[offset + 1] = 0
					bytes[offset + 2] = 0
					bytes[offset + 3] = 0
					continue
				# 채색: 밑동(왼쪽) 짙은 목구멍 → 몸통 중간 분홍 → 가장자리 밝음, 축 방향 붓결.
				var along: float = clampf((nx + 0.86) / 1.72, 0.0, 1.0)
				var radial: float = clampf(ellipse, 0.0, 1.0)
				var streak: float = 0.5 + 0.5 * sin(ny * streak_freq + nx * 2.0 + shape_seed)
				var color: Color = AZALEA_MID.lerp(AZALEA_LIGHT, radial * 0.75 + streak * 0.18)
				color = color.lerp(AZALEA_DEEP, (1.0 - along) * 0.45 * (1.0 - radial))
				if along < 0.2:
					color = color.lerp(AZALEA_THROAT, (0.2 - along) / 0.2 * 0.7)
				# 흰 붓 하이라이트 한 줄 (Sclash 꽃잎의 흰 결).
				var highlight: float = clampf(1.0 - absf(ny * 1.35 + 0.18 - 0.22 * sin(nx * 3.0 + shape_seed)) / 0.09, 0.0, 1.0)
				color = color.lerp(Color(1.0, 0.94, 0.97, 1.0), highlight * 0.42 * (1.0 - radial * 0.5))
				bytes[offset] = int(clampf(color.r, 0.0, 1.0) * 255.0)
				bytes[offset + 1] = int(clampf(color.g, 0.0, 1.0) * 255.0)
				bytes[offset + 2] = int(clampf(color.b, 0.0, 1.0) * 255.0)
				bytes[offset + 3] = int(alpha * 255.0)
	var image: Image = Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, bytes)
	return ImageTexture.create_from_image(image)
