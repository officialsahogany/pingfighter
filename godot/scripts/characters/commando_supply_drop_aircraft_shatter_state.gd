extends RefCounted

# 해동청 비행선 추락 파편 (사용자 2026-09-26 "바닥에 닿아서 폭발할때 비행기가 산산조각나면서 파편이 튀기고 반경내 폭발").
# 땅에 닿는 프레임에 그 순간 화면의 비행선 그림(추락 시트 마지막 칸)을 그대로 삼각 조각으로 잘라 튕겨 보낸다.
# 조각은 셀 안 정규 좌표(cell_uv)만 들고, 렌더러가 같은 시트·같은 칸의 UV 로 그린다. 그림 위에 다른 그림을 얹지 않고
# 비행선 자체가 부서진다. 한지 조각·나무 파편·밧줄 토막·불티는 비행선 재료 색의 절차 조각이다.
# 연출 전용이라 게임 난수를 건드리지 않도록 자체 RandomNumberGenerator 를 쓴다.

const GRID_COLS := 6
const GRID_ROWS := 5
const GRID_JITTER := 0.30
const SHARD_SPEED_MIN := 150.0
const SHARD_SPEED_MAX := 430.0
const SHARD_UPWARD_KICK := 260.0
const SHARD_SPIN_MAX := 10.0
const SHARD_LIFE_MIN := 1.15
const SHARD_LIFE_MAX := 1.75
const SHARD_GRAVITY := 1150.0
const SHARD_DRAG_PER_SECOND := 0.55
const GROUND_DEPTH_MIN := 18.0
const GROUND_DEPTH_MAX := 72.0
const BOUNCE_RESTITUTION := 0.34
const BOUNCE_FRICTION := 0.62
const MAX_BOUNCES := 2
const REST_SPEED := 60.0
const FADE_SECONDS := 0.38
const HOT_SECONDS := 0.14

const SCRAP_KIND_HANJI := 0
const SCRAP_KIND_WOOD := 1
const SCRAP_KIND_ROPE := 2
const SCRAP_HANJI_COUNT := 16
const SCRAP_WOOD_COUNT := 12
const SCRAP_ROPE_COUNT := 6
const HANJI_COLORS := [
	Color(0.94, 0.89, 0.77, 1.0),
	Color(0.90, 0.84, 0.70, 1.0),
	Color(0.26, 0.55, 0.54, 1.0),
	Color(0.78, 0.26, 0.18, 1.0),
	Color(0.86, 0.68, 0.30, 1.0),
]
const WOOD_COLORS := [
	Color(0.42, 0.28, 0.17, 1.0),
	Color(0.31, 0.21, 0.13, 1.0),
	Color(0.52, 0.36, 0.22, 1.0),
]
const ROPE_COLOR := Color(0.72, 0.58, 0.36, 1.0)

const EMBER_COUNT := 22
const EMBER_LIFE_MIN := 0.75
const EMBER_LIFE_MAX := 1.45
const EMBER_COLOR := Color(1.0, 0.62, 0.22, 1.0)

var _rng := RandomNumberGenerator.new()
var _spawn_serial := 0
var _direction := "left_to_right"
var _frame := 0
var _shards: Array[Dictionary] = []
# 나무 파편·밧줄 토막(무겁게 튕김)과 한지 조각(나풀거림)은 물리가 달라 따로 든다(매 프레임 나누지 않게).
var _chips: Array[Dictionary] = []
var _hanji: Array[Dictionary] = []
var _embers: Array[Dictionary] = []


func reset() -> void:
	_shards.clear()
	_chips.clear()
	_hanji.clear()
	_embers.clear()


func has_pieces() -> bool:
	return not _shards.is_empty() or not _chips.is_empty() or not _hanji.is_empty() or not _embers.is_empty()


# center/rotation/draw_size/frame 은 땅에 닿기 직전 화면에 그려진 추락 스프라이트와 같아야 첫 프레임 조각이 그림과 겹친다.
func spawn(center: Vector2, direction: String, rotation: float, frame: int, draw_size: Vector2) -> void:
	reset()
	_spawn_serial += 1
	_rng.seed = hash(Vector3i(roundi(center.x), roundi(center.y), _spawn_serial))
	_direction = direction
	_frame = frame
	_spawn_shards(center, rotation, draw_size)
	_spawn_scraps(center, draw_size)
	_spawn_embers(center, draw_size)


func advance(delta: float) -> void:
	var dt: float = max(0.0, delta)
	if dt <= 0.0 or not has_pieces():
		return
	_advance_bodies(_shards, dt, SHARD_GRAVITY, SHARD_DRAG_PER_SECOND, true)
	_advance_bodies(_chips, dt, 1250.0, 0.6, true)
	_sway_hanji(dt)
	_advance_bodies(_hanji, dt, 260.0, 0.12, true)
	_advance_embers(dt)


func get_draw_data() -> Dictionary:
	return {
		"direction": _direction,
		"frame": _frame,
		"shards": _shards,
		"chips": _chips,
		"hanji": _hanji,
		"embers": _embers,
		"fade_seconds": FADE_SECONDS,
		"hot_seconds": HOT_SECONDS,
	}


func get_snapshot() -> Dictionary:
	return {
		"shard_count": _shards.size(),
		"chip_count": _chips.size(),
		"hanji_count": _hanji.size(),
		"ember_count": _embers.size(),
		"direction": _direction,
		"frame": _frame,
	}


func _spawn_shards(center: Vector2, rotation: float, draw_size: Vector2) -> void:
	var grid: Array[PackedVector2Array] = []
	for row in range(GRID_ROWS + 1):
		var line := PackedVector2Array()
		for col in range(GRID_COLS + 1):
			var cell_uv := Vector2(float(col) / float(GRID_COLS), float(row) / float(GRID_ROWS))
			if row > 0 and row < GRID_ROWS:
				cell_uv.y += _rng.randf_range(-GRID_JITTER, GRID_JITTER) / float(GRID_ROWS)
			if col > 0 and col < GRID_COLS:
				cell_uv.x += _rng.randf_range(-GRID_JITTER, GRID_JITTER) / float(GRID_COLS)
			line.append(cell_uv)
		grid.append(line)
	for row in range(GRID_ROWS):
		for col in range(GRID_COLS):
			var a: Vector2 = grid[row][col]
			var b: Vector2 = grid[row][col + 1]
			var c: Vector2 = grid[row + 1][col + 1]
			var d: Vector2 = grid[row + 1][col]
			if (row + col) % 2 == 0:
				_add_shard(PackedVector2Array([a, b, c]), center, rotation, draw_size)
				_add_shard(PackedVector2Array([a, c, d]), center, rotation, draw_size)
			else:
				_add_shard(PackedVector2Array([a, b, d]), center, rotation, draw_size)
				_add_shard(PackedVector2Array([b, c, d]), center, rotation, draw_size)


func _add_shard(cell_uv: PackedVector2Array, center: Vector2, rotation: float, draw_size: Vector2) -> void:
	var local := PackedVector2Array()
	var centroid := Vector2.ZERO
	for uv in cell_uv:
		var point: Vector2 = (uv - Vector2(0.5, 0.5)) * draw_size
		local.append(point)
		centroid += point
	centroid /= float(local.size())
	for index in range(local.size()):
		local[index] -= centroid
	var world_centroid: Vector2 = center + centroid.rotated(rotation)
	var outward: Vector2 = world_centroid - center
	var reach: float = clamp(outward.length() / (draw_size.x * 0.5), 0.0, 1.0)
	var direction: Vector2 = outward.normalized() if outward.length() > 0.001 else Vector2.UP
	direction = direction.rotated(_rng.randf_range(-0.35, 0.35))
	var speed: float = _rng.randf_range(SHARD_SPEED_MIN, SHARD_SPEED_MAX) * (0.55 + 0.45 * reach)
	var velocity: Vector2 = direction * speed + Vector2(0.0, -_rng.randf_range(0.35, 1.0) * SHARD_UPWARD_KICK)
	_shards.append({
		"points": local,
		"cell_uv": cell_uv,
		"pos": world_centroid,
		"vel": velocity,
		"rot": rotation,
		"spin": _rng.randf_range(-SHARD_SPIN_MAX, SHARD_SPIN_MAX),
		"age": 0.0,
		"life": _rng.randf_range(SHARD_LIFE_MIN, SHARD_LIFE_MAX),
		"floor_y": center.y + _rng.randf_range(GROUND_DEPTH_MIN, GROUND_DEPTH_MAX),
		"bounces": 0,
	})


func _spawn_scraps(center: Vector2, draw_size: Vector2) -> void:
	for index in range(SCRAP_HANJI_COUNT):
		var hanji_color: Color = HANJI_COLORS[index % HANJI_COLORS.size()]
		_add_scrap(SCRAP_KIND_HANJI, center, draw_size, Vector2(_rng.randf_range(7.0, 13.0), _rng.randf_range(5.0, 9.0)), hanji_color, 1.8, 2.7, 0.55)
	for index in range(SCRAP_WOOD_COUNT):
		var wood_color: Color = WOOD_COLORS[index % WOOD_COLORS.size()]
		_add_scrap(SCRAP_KIND_WOOD, center, draw_size, Vector2(_rng.randf_range(10.0, 22.0), _rng.randf_range(3.0, 5.5)), wood_color, 1.2, 1.7, 1.0)
	for _index in range(SCRAP_ROPE_COUNT):
		_add_scrap(SCRAP_KIND_ROPE, center, draw_size, Vector2(_rng.randf_range(12.0, 20.0), 2.2), ROPE_COLOR, 1.1, 1.6, 0.8)


func _add_scrap(
	kind: int,
	center: Vector2,
	draw_size: Vector2,
	size: Vector2,
	color: Color,
	life_min: float,
	life_max: float,
	speed_scale: float
) -> void:
	var angle: float = _rng.randf_range(-PI * 0.95, -PI * 0.05) if _rng.randf() < 0.8 else _rng.randf_range(0.0, PI)
	var direction := Vector2(cos(angle), sin(angle))
	var start: Vector2 = center + Vector2(_rng.randf_range(-0.30, 0.30) * draw_size.x, _rng.randf_range(-0.25, 0.20) * draw_size.y)
	var target: Array[Dictionary] = _hanji if kind == SCRAP_KIND_HANJI else _chips
	target.append({
		"kind": kind,
		"pos": start,
		"vel": direction * _rng.randf_range(SHARD_SPEED_MIN, SHARD_SPEED_MAX) * speed_scale,
		"size": size,
		"color": color,
		"rot": _rng.randf_range(-PI, PI),
		"spin": _rng.randf_range(-SHARD_SPIN_MAX, SHARD_SPIN_MAX) * (1.4 if kind == SCRAP_KIND_HANJI else 1.0),
		"age": 0.0,
		"life": _rng.randf_range(life_min, life_max),
		"floor_y": center.y + _rng.randf_range(GROUND_DEPTH_MIN, GROUND_DEPTH_MAX),
		"bounces": 0,
		"sway_phase": _rng.randf_range(0.0, TAU),
		"sway_freq": _rng.randf_range(2.2, 4.2),
	})


func _spawn_embers(center: Vector2, draw_size: Vector2) -> void:
	for _index in range(EMBER_COUNT):
		var angle: float = _rng.randf_range(-PI, 0.0)
		_embers.append({
			"pos": center + Vector2(_rng.randf_range(-0.25, 0.25) * draw_size.x, _rng.randf_range(-0.15, 0.20) * draw_size.y),
			"vel": Vector2(cos(angle) * _rng.randf_range(40.0, 170.0), sin(angle) * _rng.randf_range(60.0, 190.0)),
			"age": 0.0,
			"life": _rng.randf_range(EMBER_LIFE_MIN, EMBER_LIFE_MAX),
			"radius": _rng.randf_range(5.0, 10.0),
			"phase": _rng.randf_range(0.0, TAU),
			"color": EMBER_COLOR,
		})


func _advance_bodies(bodies: Array[Dictionary], dt: float, gravity: float, drag_per_second: float, bounce: bool) -> void:
	var drag: float = pow(drag_per_second, dt)
	for index in range(bodies.size() - 1, -1, -1):
		var body: Dictionary = bodies[index]
		var age: float = float(body["age"]) + dt
		if age >= float(body["life"]):
			bodies.remove_at(index)
			continue
		body["age"] = age
		var vel: Vector2 = body["vel"]
		var pos: Vector2 = body["pos"]
		vel.y += gravity * dt
		vel *= drag
		pos += vel * dt
		var spin: float = float(body["spin"])
		var floor_y: float = float(body["floor_y"])
		if bounce and pos.y >= floor_y and vel.y > 0.0:
			pos.y = floor_y
			var bounces: int = int(body["bounces"])
			if bounces < MAX_BOUNCES and vel.y > REST_SPEED:
				vel.y = -vel.y * BOUNCE_RESTITUTION
				vel.x *= BOUNCE_FRICTION
				spin *= 0.55
				body["bounces"] = bounces + 1
			else:
				vel.y = 0.0
				vel.x *= pow(0.02, dt)
				spin *= pow(0.05, dt)
		body["vel"] = vel
		body["pos"] = pos
		body["spin"] = spin
		body["rot"] = float(body["rot"]) + spin * dt


func _sway_hanji(dt: float) -> void:
	# 한지 조각은 가볍게 나풀거리며 늦게 내려앉는다.
	for scrap in _hanji:
		var vel: Vector2 = scrap["vel"]
		vel.x += sin(float(scrap["age"]) * float(scrap["sway_freq"]) + float(scrap["sway_phase"])) * 140.0 * dt
		scrap["vel"] = vel


func _advance_embers(dt: float) -> void:
	var drag: float = pow(0.35, dt)
	for index in range(_embers.size() - 1, -1, -1):
		var ember: Dictionary = _embers[index]
		var age: float = float(ember["age"]) + dt
		if age >= float(ember["life"]):
			_embers.remove_at(index)
			continue
		ember["age"] = age
		var vel: Vector2 = ember["vel"]
		vel.y -= 90.0 * dt
		vel *= drag
		ember["vel"] = vel
		ember["pos"] = (ember["pos"] as Vector2) + vel * dt
