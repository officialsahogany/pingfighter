extends SceneTree

# NR-FX-1 근두운비행 구름 궤적 렌더 씰 (2026-09-14,
# docs/smasher_nimbus_ride_playtest1_directives_2026_09_14.md §NR-FX-1).
# 기록형 fake CanvasItem 으로 값 관측:
#  1. 근두운 샘플 4개 → 구름 텍스처 blit = 샘플 × 퍼프(3), 캐릭터 region blit 0,
#     현재 포즈 resolve 0, 선/transform 0, MIX(캔버스 material 무변),
#     player_sprite_modulate 미적용.
#  2. 같은 샘플을 source="warp_gate" 로 → 캐릭터 region blit 4, 구름 blit 0
#     (건곤환문 무변). 혼합 컨텍스트는 둘 다 각자.
#  3. alpha 0.56 → 0.05 스윕에서 퍼프 폭·알파 단조 감소·상승 단조, 알파 상한 0.75.
#  4. 같은 id 두 번 = 동일 지터(결정적), 전역 RNG 상태 불변(차분 시드),
#     지터 범위 ±3px·±8°, 캔버스 지터 = 정적 헬퍼 값.
#  5. 부트 프리웜 뒤 60 프레임 드로우 동안 텍스처 load 0(load 분기 카운터),
#     캐시가 비면 드로우 경로는 load 하지 않고 건너뛴다.
# 반증: 캐릭터 잔상 루프의 근두운 필터 제거 → 레그 1 RED / 지터 시드를 randf 로 → 레그 4 RED.

const Stage1PlayerActorRenderer := preload("res://scripts/stages/stage1/stage1_player_actor_renderer.gd")
const SmasherWheelCloudFxHost := preload("res://scripts/characters/smasher_wheel_cloud_fx_host.gd")

const PADDLE_SIZE := Vector2(155.0, 50.0)
const PLAYER_POS := Vector2(300.0, 350.0)
const PLAYER_VISUAL_RECT := Rect2(297.5, 240.0, 160.0, 160.0)
const SHAKE := Vector2(2.0, -1.0)
const PUFFS := Stage1PlayerActorRenderer.NIMBUS_TRAIL_PUFFS_PER_SAMPLE
const TRAIL_WIDTH_SCALE := 0.6
const TRAIL_HEIGHT_SCALE := 0.5


class RecordingCanvas:
	extends Node2D

	var primitives: Array[Dictionary] = []
	var region_blits: Array[Dictionary] = []
	var polygons: Array[Dictionary] = []
	var texture_rects := 0
	var circles := 0
	var strokes := 0
	var transforms := 0

	func reset() -> void:
		primitives.clear()
		region_blits.clear()
		polygons.clear()
		texture_rects = 0
		circles = 0
		strokes = 0
		transforms = 0

	func count_primitives_with(texture: Texture2D) -> int:
		var count := 0
		for entry in primitives:
			if entry.get("texture", null) == texture:
				count += 1
		return count

	func count_region_blits_with(texture: Texture2D) -> int:
		var count := 0
		for entry in region_blits:
			if entry.get("texture", null) == texture:
				count += 1
		for entry in polygons:
			if entry.get("texture", null) == texture:
				count += 1
		return count

	@warning_ignore("native_method_override")
	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, texture: Texture2D = null) -> void:
		primitives.append({"points": points.duplicate(), "colors": colors.duplicate(), "uvs": uvs.duplicate(), "texture": texture})

	@warning_ignore("native_method_override")
	func draw_texture_rect_region(texture: Texture2D, rect: Rect2, src_rect: Rect2, modulate: Color = Color.WHITE, _transpose: bool = false, _clip_uv: bool = true) -> void:
		region_blits.append({"texture": texture, "rect": rect, "src_rect": src_rect, "modulate": modulate})

	@warning_ignore("native_method_override")
	func draw_polygon(points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array = PackedVector2Array(), texture: Texture2D = null) -> void:
		polygons.append({"points": points.duplicate(), "colors": colors.duplicate(), "uvs": uvs.duplicate(), "texture": texture})

	@warning_ignore("native_method_override")
	func draw_colored_polygon(_points: PackedVector2Array, _color: Color, _uvs: PackedVector2Array = PackedVector2Array(), _texture: Texture2D = null) -> void:
		strokes += 1

	@warning_ignore("native_method_override")
	func draw_texture_rect(_texture: Texture2D, _rect: Rect2, _tile: bool, _modulate: Color = Color.WHITE, _transpose: bool = false) -> void:
		texture_rects += 1

	@warning_ignore("native_method_override")
	func draw_texture(_texture: Texture2D, _position: Vector2, _modulate: Color = Color.WHITE) -> void:
		texture_rects += 1

	@warning_ignore("native_method_override")
	func draw_rect(_rect: Rect2, _color: Color, _filled: bool = true, _width: float = -1.0, _antialiased: bool = false) -> void:
		strokes += 1

	@warning_ignore("native_method_override")
	func draw_circle(_position: Vector2, _radius: float, _color: Color, _filled: bool = true, _width: float = -1.0, _antialiased: bool = false) -> void:
		circles += 1

	@warning_ignore("native_method_override")
	func draw_line(_from: Vector2, _to: Vector2, _color: Color, _width: float = -1.0, _antialiased: bool = false) -> void:
		strokes += 1

	@warning_ignore("native_method_override")
	func draw_polyline(_points: PackedVector2Array, _color: Color, _width: float = -1.0, _antialiased: bool = false) -> void:
		strokes += 1

	@warning_ignore("native_method_override")
	func draw_arc(_center: Vector2, _radius: float, _start_angle: float, _end_angle: float, _point_count: int, _color: Color, _width: float = -1.0, _antialiased: bool = false) -> void:
		strokes += 1

	@warning_ignore("native_method_override")
	func draw_set_transform(_position: Vector2 = Vector2.ZERO, _rotation: float = 0.0, _scale: Vector2 = Vector2.ONE) -> void:
		transforms += 1

	@warning_ignore("native_method_override")
	func draw_set_transform_matrix(_xform: Transform2D) -> void:
		transforms += 1


# 즉시모드 draw 는 _draw 안에서만 합법이다 — 실 CanvasItem 관통 레그용.
class DrawProbe:
	extends Node2D

	var pending: Array = []

	func _draw() -> void:
		for request in pending:
			(request as Callable).call(self)
		pending.clear()


class FakeSpriteRenderer:
	extends RefCounted

	var texture: Texture2D = null
	var resolve_calls := 0

	func resolve_current_sprite(_context: Dictionary, _rect: Rect2, _move: bool, _pos: Vector2, _paddle: Vector2, _shake: Vector2) -> Dictionary:
		resolve_calls += 1
		return {"texture": texture, "region": Rect2(0.0, 0.0, 32.0, 32.0), "flip_h": false}


var _failures := 0
var _probe: DrawProbe = null
var _full_texture_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var character_texture: Texture2D = ImageTexture.create_from_image(Image.create(32, 32, false, Image.FORMAT_RGBA8))

	# 부트 프리웜 경로(프로덕션 소유자)로 텍스처를 캐시한다.
	SmasherWheelCloudFxHost.reset_textures_for_test()
	Stage1PlayerActorRenderer._nimbus_cloud_texture = null
	var load_count_start: int = SmasherWheelCloudFxHost.get_cloud_texture_load_count_for_tests()
	var renderer: Object = Stage1PlayerActorRenderer.new()
	var sprite_spy := FakeSpriteRenderer.new()
	sprite_spy.texture = character_texture
	renderer.sprite_renderer = sprite_spy
	var prewarm_done := false
	for _step in range(5000):
		prewarm_done = renderer.prewarm_runtime_assets_step()
		if prewarm_done:
			break
		await process_frame
	_expect(prewarm_done, "NR-FX1-00 sliced boot prewarm completes")
	var cloud_texture: Texture2D = Stage1PlayerActorRenderer._nimbus_cloud_texture
	_expect(cloud_texture != null, "NR-FX1-00 boot prewarm must cache the nimbus cloud trail texture")
	_expect(cloud_texture == SmasherWheelCloudFxHost._get_cloud_texture(), "NR-FX1-00 renderer cache must be the shared approved cloud texture instance")
	var expected_sync_loads := 0 if Stage1PlayerActorRenderer.LoadingCursor.slicing_enabled() else 1
	_expect(SmasherWheelCloudFxHost.get_cloud_texture_load_count_for_tests() == load_count_start + expected_sync_loads, "NR-FX1-00 sliced prewarm uses zero synchronous loads; reverse retains one")
	_expect(cloud_texture != null and cloud_texture.get_size().x > 0.0 and cloud_texture.get_size().y > 0.0, "NR-FX1-00 approved cloud texture must have a real surface")
	if cloud_texture == null:
		_finish()
		return
	var canvas := RecordingCanvas.new()

	# ---- Leg 1: 근두운 샘플 → 구름 퍼프만, 캐릭터 0 ----
	var nimbus_samples: Array = _make_samples("nimbus_ride", [0.56, 0.42, 0.25, 0.10], 100)
	_draw_layers(renderer, canvas, nimbus_samples, Color(1.0, 0.2, 0.2, 1.0))
	var cloud_blits: int = canvas.count_primitives_with(cloud_texture)
	_expect(cloud_blits == nimbus_samples.size() * PUFFS, "NR-FX1-01 nimbus samples should blit cloud puffs = samples x puffs (got %d, want %d)" % [cloud_blits, nimbus_samples.size() * PUFFS])
	_expect(canvas.count_region_blits_with(character_texture) == 0, "NR-FX1-01 nimbus samples must not blit the character sprite (got %d)" % canvas.count_region_blits_with(character_texture))
	_expect(canvas.region_blits.is_empty() and canvas.polygons.is_empty(), "NR-FX1-01 nimbus trail must not emit any region blit or polygon")
	_expect(sprite_spy.resolve_calls == 0, "NR-FX1-01 all-nimbus trail must not resolve the current character pose")
	_expect(canvas.texture_rects == 0 and canvas.strokes == 0 and canvas.transforms == 0 and canvas.circles == 0, "NR-FX1-01 cloud trail draws textured quads only (no strokes / transforms / circles)")
	_expect(canvas.material == null, "NR-FX1-01 cloud trail must stay on the default MIX material (no ADD material)")
	for entry in canvas.primitives:
		var colors: PackedColorArray = entry["colors"]
		var color: Color = colors[0]
		_expect(colors.size() == 4 and entry["points"].size() == 4, "NR-FX1-01 puff must be a 4-point quad with 4 colors")
		_expect(absf(color.r - 0.90) < 0.001 and absf(color.g - 0.96) < 0.001 and absf(color.b - 1.0) < 0.001, "NR-FX1-01 puff tint must be the sky-white tint and ignore player_sprite_modulate (got %s)" % str(color))
		_expect(entry["uvs"] == _full_texture_uvs, "NR-FX1-01 puff quad must use the full-texture UV set")

	# ---- Leg 2: 건곤환문 샘플 → 캐릭터 blit 4, 구름 0 ----
	var warp_samples: Array = _make_samples("warp_gate", [0.56, 0.42, 0.25, 0.10], 200)
	_draw_layers(renderer, canvas, warp_samples)
	_expect(canvas.count_region_blits_with(character_texture) == 4, "NR-FX1-02 warp gate samples keep the character region blits (got %d, want 4)" % canvas.count_region_blits_with(character_texture))
	_expect(canvas.count_primitives_with(cloud_texture) == 0, "NR-FX1-02 warp gate samples must not draw cloud puffs")
	_expect(sprite_spy.resolve_calls == 1, "NR-FX1-02 warp gate trail resolves the pose exactly once")
	var mixed_samples: Array = _make_samples("nimbus_ride", [0.56, 0.30], 300)
	mixed_samples.append_array(_make_samples("warp_gate", [0.56, 0.30], 310))
	_draw_layers(renderer, canvas, mixed_samples)
	_expect(canvas.count_primitives_with(cloud_texture) == 2 * PUFFS and canvas.count_region_blits_with(character_texture) == 2, "NR-FX1-02 mixed trail keeps each source on its own drawer")

	# ---- Leg 3: 페이드 단조 ----
	var sweep: Array = [0.56, 0.45, 0.35, 0.25, 0.15, 0.10, 0.05]
	var previous_width: float = INF
	var previous_alpha: float = INF
	var previous_center_y: float = INF
	var spawn_center_y: float = 0.0
	var last_center_y: float = 0.0
	for alpha_value in sweep:
		var alpha: float = float(alpha_value)
		_draw_layers(renderer, canvas, _make_samples("nimbus_ride", [alpha], 500))
		if canvas.primitives.size() != PUFFS:
			_expect(false, "NR-FX1-03 single sample must draw exactly %d puffs (got %d)" % [PUFFS, canvas.primitives.size()])
			continue
		var center_entry: Dictionary = canvas.primitives[1]
		var width: float = _quad_width(center_entry)
		var puff_alpha: float = (center_entry["colors"] as PackedColorArray)[0].a
		var center_y: float = _quad_center(center_entry).y
		_expect(width < previous_width, "NR-FX1-03 puff width must shrink monotonically as the sample fades (alpha %.2f width %.2f prev %.2f)" % [alpha, width, previous_width])
		_expect(puff_alpha < previous_alpha, "NR-FX1-03 puff alpha must fall monotonically as the sample fades (alpha %.2f)" % alpha)
		_expect(puff_alpha <= 0.75 + 0.0005, "NR-FX1-03 puff alpha must never exceed 0.75 (alpha %.2f -> %.3f)" % [alpha, puff_alpha])
		_expect(center_y <= previous_center_y + 0.0005, "NR-FX1-03 puff must rise (or hold) as the sample fades (alpha %.2f)" % alpha)
		if is_equal_approx(alpha, 0.56):
			_expect(absf(width - PADDLE_SIZE.x * TRAIL_WIDTH_SCALE * 0.75) < 0.05, "NR-FX1-03 fresh center puff width must be sample rect width x 0.75 (got %.2f)" % width)
			_expect(absf(puff_alpha - 0.56 * 1.3) < 0.002, "NR-FX1-03 fresh puff alpha must be sample alpha x 1.3 (got %.3f)" % puff_alpha)
			var side_width: float = _quad_width(canvas.primitives[0])
			_expect(side_width < width and _quad_width(canvas.primitives[2]) < width, "NR-FX1-03 side puffs must be smaller than the center puff")
			var expected_center_x: float = PLAYER_POS.x + PADDLE_SIZE.x * 0.5 + SHAKE.x
			var side_offset: float = PADDLE_SIZE.x * 0.18
			_expect(absf(_quad_center(canvas.primitives[0]).x - (expected_center_x - side_offset)) <= 3.001, "NR-FX1-03 left puff sits at -paddle_w x 0.18 (+/-3px jitter)")
			_expect(absf(_quad_center(canvas.primitives[2]).x - (expected_center_x + side_offset)) <= 3.001, "NR-FX1-03 right puff sits at +paddle_w x 0.18 (+/-3px jitter)")
			spawn_center_y = center_y
		previous_width = width
		previous_alpha = puff_alpha
		previous_center_y = center_y
		last_center_y = center_y
	var total_rise: float = spawn_center_y - last_center_y
	_expect(total_rise >= 3.5 and total_rise <= 8.0, "NR-FX1-03 puff should rise 4~8px over its life (measured %.2f at alpha 0.05)" % total_rise)
	_draw_layers(renderer, canvas, _make_samples("nimbus_ride", [0.90], 501))
	_expect(canvas.primitives.size() == PUFFS and is_equal_approx((canvas.primitives[1]["colors"] as PackedColorArray)[0].a, 0.75), "NR-FX1-03 a hot sample clamps puff alpha to exactly 0.75")

	# ---- Leg 4: 결정적 지터 · RNG 불변 ----
	seed(20260914)
	var expected_roll: int = randi()
	seed(20260914)
	var deterministic_samples: Array = _make_samples("nimbus_ride", [0.30, 0.30, 0.30, 0.30], 900)
	_draw_layers(renderer, canvas, deterministic_samples)
	var first_pass: Array = []
	for entry in canvas.primitives:
		first_pass.append({"points": (entry["points"] as PackedVector2Array).duplicate(), "colors": (entry["colors"] as PackedColorArray).duplicate()})
	_draw_layers(renderer, canvas, deterministic_samples)
	_expect(randi() == expected_roll, "NR-FX1-04 drawing the cloud trail must not advance the global RNG")
	_expect(first_pass.size() == canvas.primitives.size() and first_pass.size() == 4 * PUFFS, "NR-FX1-04 both passes must draw the same puff count")
	for index in range(mini(first_pass.size(), canvas.primitives.size())):
		_expect(first_pass[index]["points"] == canvas.primitives[index]["points"], "NR-FX1-04 same sample id must draw identical puff geometry (puff %d)" % index)
		_expect(first_pass[index]["colors"] == canvas.primitives[index]["colors"], "NR-FX1-04 same sample id must draw identical puff colors (puff %d)" % index)
	var jitter_a: Vector4 = Stage1PlayerActorRenderer.compute_nimbus_trail_jitter(900, 1)
	_expect(jitter_a == Stage1PlayerActorRenderer.compute_nimbus_trail_jitter(900, 1), "NR-FX1-04 jitter helper must be pure")
	_expect(jitter_a != Stage1PlayerActorRenderer.compute_nimbus_trail_jitter(901, 1), "NR-FX1-04 different sample ids must jitter differently")
	_expect(jitter_a != Stage1PlayerActorRenderer.compute_nimbus_trail_jitter(900, 0), "NR-FX1-04 different puffs of one sample must jitter differently")
	var distinct_x := {}
	for sample_id in range(0, 300):
		for puff_index in range(PUFFS):
			var jitter: Vector4 = Stage1PlayerActorRenderer.compute_nimbus_trail_jitter(sample_id, puff_index)
			_expect(absf(jitter.x) <= 3.0 and absf(jitter.y) <= 3.0 and absf(jitter.z) <= 8.0 and jitter.w >= 0.0 and jitter.w <= 1.0, "NR-FX1-04 jitter must stay within +/-3px and +/-8deg (id %d puff %d)" % [sample_id, puff_index])
			distinct_x[snappedf(jitter.x, 0.01)] = true
	_expect(distinct_x.size() > 50, "NR-FX1-04 jitter must actually vary across ids (distinct x values %d)" % distinct_x.size())
	var canvas_center_puff: Dictionary = canvas.primitives[1]
	var fade: float = Stage1PlayerActorRenderer.compute_nimbus_trail_fade(0.30)
	var rise: float = lerpf(4.0, 8.0, jitter_a.w) * fade
	var first_sample_pos: Vector2 = deterministic_samples[0]["player_pos"]
	var expected_center: Vector2 = first_sample_pos + PADDLE_SIZE * 0.5 + SHAKE + Vector2(jitter_a.x, jitter_a.y - rise)
	_expect(_quad_center(canvas_center_puff).distance_to(expected_center) < 0.01, "NR-FX1-04 canvas puff center must equal sample center + deterministic jitter - rise")
	var rotation_deg: float = rad_to_deg(_quad_rotation(canvas_center_puff))
	_expect(absf(rotation_deg - jitter_a.z) < 0.01 and absf(rotation_deg) <= 8.0, "NR-FX1-04 canvas puff rotation must equal the deterministic jitter angle (%.2f vs %.2f)" % [rotation_deg, jitter_a.z])

	# ---- Leg 5: 프레임당 load 0 ----
	var load_count_before: int = SmasherWheelCloudFxHost.get_cloud_texture_load_count_for_tests()
	for frame in range(60):
		_draw_layers(renderer, canvas, nimbus_samples)
	_expect(SmasherWheelCloudFxHost.get_cloud_texture_load_count_for_tests() == load_count_before, "NR-FX1-05 sixty trail frames must not load the cloud texture")
	_expect(Stage1PlayerActorRenderer._nimbus_cloud_texture == cloud_texture, "NR-FX1-05 cached texture instance must be stable across frames")
	_expect(canvas.count_primitives_with(cloud_texture) == nimbus_samples.size() * PUFFS, "NR-FX1-05 the 60th frame still draws the full trail")
	SmasherWheelCloudFxHost.reset_textures_for_test()
	SmasherWheelCloudFxHost._get_cloud_texture()
	_expect(SmasherWheelCloudFxHost.get_cloud_texture_load_count_for_tests() == load_count_before + 1, "NR-FX1-05 load counter must observe a real cold load (counter liveness)")
	Stage1PlayerActorRenderer._nimbus_cloud_texture = null
	var cold_count: int = SmasherWheelCloudFxHost.get_cloud_texture_load_count_for_tests()
	_draw_layers(renderer, canvas, nimbus_samples)
	_expect(SmasherWheelCloudFxHost.get_cloud_texture_load_count_for_tests() == cold_count and canvas.primitives.is_empty(), "NR-FX1-05 an un-prewarmed draw must skip the trail instead of loading in the draw path")
	Stage1PlayerActorRenderer.prewarm_nimbus_cloud_texture()
	_expect(Stage1PlayerActorRenderer._nimbus_cloud_texture != null, "NR-FX1-05 explicit prewarm restores the cache")

	# ---- Leg 6: 실 CanvasItem 관통(합법 즉시모드 draw, 엔진 ERROR 0) ----
	# 기록형 fake 는 동적 디스패치로 값을 관측하지만 실제 draw_primitive 가 실 캔버스에서
	# 합법인지는 _draw 안에서 한 번 관통해야 안다(러너가 ERROR 줄을 RED 로 승격한다).
	_probe = DrawProbe.new()
	get_root().add_child(_probe)
	var puffs: Array[Dictionary] = [{"center": PLAYER_POS, "spawn_msec": 1900, "life_msec": 460, "seed": 3, "size": Vector2(72.0, 44.0)}]
	var probe_context := {"warp_gate_afterimage_samples": mixed_samples, "player_sprite_modulate": Color.WHITE}
	# 람다는 지역 변수를 값으로 캡처하므로 배열(참조)로 완료 신호를 받는다.
	var probe_drawn: Array = [false]
	await _draw_on_probe(func(real_canvas: CanvasItem) -> void:
		renderer._draw_afterimage_trail_layers(real_canvas, probe_context, {"smoke_puffs": puffs}, PLAYER_VISUAL_RECT, true, PLAYER_POS, PADDLE_SIZE, SHAKE, 2000)
		probe_drawn[0] = true)
	_expect(bool(probe_drawn[0]), "NR-FX1-06 real-canvas pass must run inside _draw")
	_probe.queue_free()

	canvas.free()
	_finish()


func _draw_on_probe(request: Callable) -> void:
	_probe.pending.append(request)
	_probe.queue_redraw()
	await process_frame
	await process_frame


func _draw_layers(renderer: Object, canvas: RecordingCanvas, samples: Array, modulate: Color = Color.WHITE) -> void:
	canvas.reset()
	var sprite_context := {"warp_gate_afterimage_samples": samples, "player_sprite_modulate": modulate}
	renderer._draw_afterimage_trail_layers(canvas, sprite_context, {}, PLAYER_VISUAL_RECT, true, PLAYER_POS, PADDLE_SIZE, SHAKE, 2000)


func _make_samples(source: String, alphas: Array, first_id: int) -> Array:
	var samples: Array = []
	for index in range(alphas.size()):
		var alpha: float = float(alphas[index])
		samples.append({
			"id": first_id + index,
			"player_pos": PLAYER_POS + Vector2(-40.0 * float(alphas.size() - 1 - index), 0.0),
			"paddle_size": PADDLE_SIZE,
			"spawn_msec": 1000 + index * 120,
			"alpha": alpha,
			"scale": lerpf(1.0, 0.88, 1.0 - clampf(alpha / 0.56, 0.0, 1.0)),
			"source": source,
			"width_scale": TRAIL_WIDTH_SCALE,
			"height_scale": TRAIL_HEIGHT_SCALE,
		})
	return samples


func _quad_width(entry: Dictionary) -> float:
	var points: PackedVector2Array = entry["points"]
	return points[0].distance_to(points[1])


func _quad_center(entry: Dictionary) -> Vector2:
	var points: PackedVector2Array = entry["points"]
	return (points[0] + points[1] + points[2] + points[3]) * 0.25


func _quad_rotation(entry: Dictionary) -> float:
	var points: PackedVector2Array = entry["points"]
	return (points[1] - points[0]).angle()


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	push_error(message)


func _finish() -> void:
	if _failures > 0:
		print("smasher_nimbus_cloud_trail_render_smoke: FAIL failures=%d" % _failures)
		call_deferred("quit", 1)
		return
	print("smasher_nimbus_cloud_trail_render_smoke: ok")
	call_deferred("quit", 0)
