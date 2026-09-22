extends "res://scripts/core/battle_field_fx_host.gd"

const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")
const MuhonVisualGeometry := preload("res://scripts/effects/muhon_visual_geometry.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const TopMini := preload("res://scripts/hud/scoreboard_top_mini_renderer.gd")
const Scroll := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const ScrollFrame := preload("res://scripts/hud/scoreboard_overlay_frame_renderer.gd")
const LightShader := preload("res://shaders/ember_victory_light.gdshader")
const FxParticleLayer := preload("res://scripts/effects/fx_particle_layer.gd")
const MUHON_ORB_DIAMETER := 46.0
# Single adjustment point for Batch 7-A's measured window.
# Row geometry follows the measured single-window paper rect of the v2 scroll
# chrome (batch 7-A); the frame renderer is the only owner of that rect.
const A_START := 0.25
const A_STAGGER := 0.16
const LIGHT_DURATION := 0.18
const A_FLIGHT := 0.42
const MORPH_DURATION := 0.18
const ROW_HOLD := 0.35
const C_STAGGER := 0.20
const C_FLIGHT := 0.48
const ARRIVAL_GLOW := 0.35
# The baked wash's visible band occupies about two thirds of its quad radius.
const ARRIVAL_HALO_FOOTPRINT := 1.5
const HUD_PULSE := 0.25
const FINISH_HOLD := 0.40
const MAX_DURATION := 5.2
const PURPLE := Color(0.72, 0.14, 1.0)
const CYAN := Color(0.08, 0.85, 0.75)
const GOLD := Color(1.0, 0.65, 0.08)

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)
var spawned_count := 0
var arrived_count := 0
var arrival_burst_count := 0
var elapsed := 0.0
var reduced_fx := false
var hud_available := false
var window_rect := Rect2()
var _flames: Array[Sprite2D] = []
var _halos: Array[Sprite2D] = []
var _origins := PackedVector2Array()
var _controls := PackedVector2Array()
var _row_positions := PackedVector2Array()
var _orb_flags := PackedByteArray()
var _light: ShaderMaterial
var _tails: FxParticleLayer
var _flame_texture: Texture2D
var _orb_texture: Texture2D
var _target := Vector2.ZERO
var _target_radius := 10.0
var _offset := Vector2.ZERO
var _size := Vector2.ZERO
var _scale := 1.0
var _slot_height := 20.0
var _orb_diameter := MUHON_ORB_DIAMETER
var _layout_ready := false
var _playing := false
var _skipped := false
var _emission_accumulator := 0.0


static func row_arrival_time(index: int) -> float:
	return A_START + index * A_STAGGER + LIGHT_DURATION + A_FLIGHT


static func collection_start(count: int) -> float:
	return row_arrival_time(maxi(0, count - 1)) + MORPH_DURATION + ROW_HOLD


static func collection_stagger(count: int) -> float:
	return minf(C_STAGGER, maxf(0.0, MAX_DURATION - collection_start(count) - C_FLIGHT - FINISH_HOLD) / maxi(1, count - 1))


static func hud_arrival_time(count: int, index: int) -> float:
	return collection_start(count) + index * collection_stagger(count) + C_FLIGHT


static func total_duration(count: int) -> float:
	return hud_arrival_time(count, maxi(0, count - 1)) + FINISH_HOLD


static func arrivals_at(count: int, time: float) -> int:
	var result := 0
	for index in range(count):
		if time + 0.000001 >= hud_arrival_time(count, index):
			result += 1
	return result


static func pulse_at(count: int, time: float) -> float:
	var arrivals := arrivals_at(count, time)
	if arrivals == 0:
		return 0.0
	var age := time - hud_arrival_time(count, arrivals - 1)
	return sin(clampf(age / HUD_PULSE, 0.0, 1.0) * PI) if age >= 0.0 and age < HUD_PULSE else 0.0


func _init() -> void:
	name = "EmberVictoryFxHost"
	visible = false
	z_index = 80
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


# Boot pool: two sprites per capacity slot and one shared GPU emitter.
# Each flame/halo pair becomes an orb/halo pair, then the arrival glow.
func prewarm(capacity: int = 16) -> bool:
	_flame_texture = Pieces.get_texture(Pieces.PIECE_FLAME)
	var halo := Pieces.get_texture(Pieces.PIECE_HALO)
	var spark := Pieces.get_texture(Pieces.PIECE_SPARK)
	if _flame_texture == null or halo == null or spark == null:
		return false
	CommonStarpointVisualHost.prewarm_assets()
	_orb_texture = CommonStarpointVisualHost.peek_orb_texture()
	if _orb_texture == null:
		return false
	if _light == null:
		_light = ShaderMaterial.new()
		_light.shader = LightShader
		_tails = FxParticleLayer.new()
		_tails.name = "EmberCollectionTails"
		_tails.emitting = false
		_tails.amount = 512
		_tails.lifetime = 0.32
		_tails.local_coords = true
		_tails.use_fixed_seed = true
		_tails.random_seed = 240912
		_tails.texture = spark
		_tails.material = _light
		var motion := ParticleProcessMaterial.new()
		motion.gravity = Vector3(0, 8, 0)
		motion.scale_min = 0.12
		motion.scale_max = 0.28
		var gradient := Gradient.new()
		gradient.set_color(0, Color(0.85, 0.45, 1.0, 0.8))
		gradient.set_color(1, Color(1.0, 0.65, 0.1, 0.0))
		var ramp := GradientTexture1D.new()
		ramp.gradient = gradient
		motion.color_ramp = ramp
		_tails.process_material = motion
		add_child(_tails)
	while _flames.size() < capacity:
		var index := _flames.size()
		_halos.append(_sprite("MuhonHalo%d" % index, halo))
		_flames.append(_sprite("RecoveredEmber%d" % index, _flame_texture))
	_origins.resize(_flames.size())
	_controls.resize(_flames.size())
	_row_positions.resize(_flames.size())
	_orb_flags.resize(_flames.size())
	return true


func _sprite(node_name: String, texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.texture = texture
	sprite.visible = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.material = _light
	add_child(sprite)
	return sprite


func sync_layout(canvas: CanvasItem, offset: Vector2, size: Vector2) -> void:
	if _light == null or not is_instance_valid(canvas) or size.x <= 0 or size.y <= 0:
		return
	var layout_changed := offset != _offset or size != _size
	_offset = offset
	_size = size
	# 화면 배율은 항상 높이 기준이다(battle_view_layout: game_size = 전장 크기 x render_scale,
	# 전장 높이는 항상 750). 전장 폭은 760(레거시) 또는 1334(풀블리드)라 size.x / 760 으로
	# 재면 풀블리드에서 1.755배가 되고, 한지 창과 무혼 오브가 함께 부풀어 오브가 창 밖으로 넘친다.
	_scale = maxf(0.001, size.y / 750.0)
	var board_size := Vector2(700.0, 700.0 / Scroll.SCROLL_BOARD_ASPECT) * _scale
	var board := Rect2(offset + (size - board_size) * 0.5, board_size)
	window_rect = ScrollFrame.get_score_window_inner_rect(board)
	if not hud_available:
		_target = window_rect.position
	_layout_ready = true
	if is_inside_tree():
		var transform_px := get_viewport().get_final_transform() * get_global_transform_with_canvas()
		var canvas_clip := Rect2(0, 0, get_viewport_rect().size.x, offset.y + size.y)
		var clip := transform_px * canvas_clip
		_light.set_shader_parameter("screen_clip_px", Vector4(clip.position.x, clip.position.y, clip.end.x, clip.end.y))
		_light.set_shader_parameter("clip_enabled", true)
		_tails.visibility_rect = canvas_clip
	if _playing and layout_changed:
		_layout_paths()


func sync_hud_target(center: Vector2, radius: float, lod: bool) -> void:
	hud_available = radius > 0.0
	_target = center if hud_available else window_rect.position
	_target_radius = radius if hud_available else 8.0 * _scale
	reduced_fx = lod


func begin(count: int) -> bool:
	if count <= 0 or count > _flames.size() or not _layout_ready or not is_inside_tree():
		return false
	tear_down()
	process_mode = Node.PROCESS_MODE_INHERIT
	spawned_count = count
	_playing = true
	_tails.visible = true
	_layout_paths()
	sample(0.0, 0.0)
	return true


func _layout_paths() -> void:
	# 회수 불씨의 출발점 = 실제로 그려진 상단 미니 띠 불씨 줄. 판 rect 는 그리는 소유자
	# (scoreboard_top_mini_renderer.resolve_box_layout)가 풀블리드 분기(띠는 전장 위 y=offset.y)와
	# 불씨 띠 크롬 치환(board_rect/groove 기하)까지 포함해 정한다. 여기서 41*scale 로 재구성하면
	# 두 자리가 갈라져 불씨가 띠가 아닌 허공에서 솟는다.
	var field_width: float = _size.x / _scale
	var chrome: Dictionary = TopMini.resolve_top_bar_chrome(_offset, _size, field_width, true)
	var board := TopMini.resolve_box_rect(_offset, _size, field_width, chrome)
	var row_payload: Dictionary = {"boss_max": spawned_count, "boss_current": 0}
	if not chrome.is_empty():
		row_payload["top_bar_layout"] = chrome
	var layout := Row.build_side_layout(board, _scale, _offset, _size, row_payload, "boss")
	_slot_height = maxf(10.0 * _scale, float(layout.height))
	var pitch := minf(window_rect.size.x * 0.90 / maxi(1, spawned_count), MUHON_ORB_DIAMETER * 2.2 * _scale)
	# Dense goals keep every silhouette separate.
	_orb_diameter = minf(MUHON_ORB_DIAMETER * _scale, pitch * 0.86)
	# The outermost halos (2.6x the orb) must stay inside the measured paper
	# window too, so dense rows tighten the pitch by the halo footprint.
	if spawned_count > 1:
		pitch = minf(pitch, maxf(0.0, window_rect.size.x - _orb_diameter * 2.7) / float(spawned_count - 1))
	for index in range(spawned_count):
		# 드로어(_draw_side)와 같은 식: anchor + direction * (slot + 0.5) * pitch.
		_origins[index] = Vector2(layout.anchor) + Vector2(float(layout.direction) * (index + 0.5) * float(layout.pitch), 0)
		_row_positions[index] = window_rect.get_center() + Vector2((index - (spawned_count - 1) * 0.5) * pitch, 0)
		_controls[index] = _origins[index].lerp(_row_positions[index], 0.48) + Vector2((index % 3 - 1) * 22.0, -48.0) * _scale


# No container, resource, node or Tween construction in the hot sampler.
func sample(time: float, delta: float) -> void:
	if not _playing:
		return
	elapsed = clampf(time, 0, total_duration(spawned_count))
	visible = is_inside_tree()
	_emission_accumulator += maxf(0, delta)
	var emit_tail := not reduced_fx and _emission_accumulator >= 1.0 / 30.0
	if emit_tail:
		_emission_accumulator = fmod(_emission_accumulator, 1.0 / 30.0)
	var next_arrivals := arrivals_at(spawned_count, elapsed)
	for index in range(spawned_count):
		var body := _flames[index]
		var halo := _halos[index]
		var age := elapsed - A_START - index * A_STAGGER
		var row_age := elapsed - row_arrival_time(index)
		var depart := collection_start(spawned_count) + index * collection_stagger(spawned_count)
		var arrival_age := elapsed - hud_arrival_time(spawned_count, index)
		body.visible = age >= 0.0 and arrival_age < -0.000001
		halo.visible = age >= 0.0 and (arrival_age < 0.0 or (hud_available and arrival_age < ARRIVAL_GLOW))
		if _skipped and index < spawned_count - 1:
			halo.visible = false
		if age < 0.0:
			continue
		if row_age < 0.0:
			_set_orb(index, false)
			var light := clampf(age / LIGHT_DURATION, 0, 1)
			var flight := clampf((age - LIGHT_DURATION) / A_FLIGHT, 0, 1)
			var at := _origins[index].bezier_interpolate(_controls[index], _row_positions[index] + Vector2(0, -40) * _scale, _row_positions[index], flight)
			body.position = at
			halo.position = at
			body.scale = Vector2.ONE * (_slot_height / Pieces.FLAME_BODY_HEIGHT_RATIO / Pieces.FLAME_CELL) * lerpf(0.45, 1.1, light) * lerpf(1.0, 0.6, flight)
			halo.scale = Vector2.ONE * (_slot_height * 2.8 / Pieces.HALO_SIZE)
			body.modulate = Color(1, 0.67, 0.32, light)
			halo.modulate = Color(1, 0.23, 0.045, light * 0.48)
			if emit_tail and flight > 0 and flight < 1:
				_emit_spark(at, Vector2(0, 8))
		else:
			_set_orb(index, true)
			var flight := clampf((elapsed - depart) / C_FLIGHT, 0, 1)
			var at := _row_positions[index].bezier_interpolate(_row_positions[index] + Vector2(-100, -150) * _scale, _target + Vector2(0, 75) * _scale, _target, flight)
			body.position = at
			halo.position = at
			var diameter := lerpf(_orb_diameter, _target_radius * 2.0, flight)
			body.scale = Vector2.ONE * diameter / (float(MuhonVisualGeometry.BAKE_TEXTURE_SIZE) * MuhonVisualGeometry.BAKE_ORB_RADIUS_NORM)
			body.modulate = Color(1, 1, 1, clampf(row_age / MORPH_DURATION, 0, 1))
			var morph := 1.0 - clampf(row_age / MORPH_DURATION, 0, 1)
			halo.scale = Vector2.ONE * diameter * 2.6 / Pieces.HALO_SIZE * (1.0 + sin(elapsed * 3.0 + index) * 0.06)
			halo.modulate = PURPLE.lerp(Color(0.95, 0.83, 1.0), morph)
			halo.modulate.a = 0.50 + morph * 0.20
			if emit_tail and flight > 0 and flight < 1:
				_emit_spark(at, Vector2(10, 16))
			if arrival_age >= 0.0:
				var glow_progress := clampf(arrival_age / ARRIVAL_GLOW, 0, 1)
				halo.position = _target
				halo.scale = Vector2.ONE * _target_radius * 2.0 * lerpf(2.2, 3.4, glow_progress) * ARRIVAL_HALO_FOOTPRINT / Pieces.HALO_SIZE
				# Hue interpolation keeps chroma while crossing violet/cyan/gold;
				# RGB interpolation washed the arrival into the purple HUD backing.
				var hue := 0.77 if reduced_fx else (lerpf(0.77, 0.47, glow_progress * 2.0) if glow_progress < 0.5 else lerpf(0.47, 0.12, (glow_progress - 0.5) * 2.0))
				halo.modulate = Color.from_hsv(hue, 0.96, 1.0)
				halo.modulate.a = 0.7 * (1.0 - glow_progress)
		if index >= arrived_count and index < next_arrivals:
			arrival_burst_count += 1
			if not reduced_fx and hud_available:
				for spark_index in range(8):
					_emit_spark(_target, Vector2.from_angle(spark_index * TAU / 8.0) * 48.0 * _scale)
	arrived_count = next_arrivals


func _set_orb(index: int, orb: bool) -> void:
	if (_orb_flags[index] == 1) == orb and (orb or _flames[index].hframes == Pieces.FLAME_FRAMES):
		return
	_orb_flags[index] = 1 if orb else 0
	var body := _flames[index]
	body.frame = 0
	body.hframes = 1 if orb else Pieces.FLAME_FRAMES
	body.texture = _orb_texture if orb else _flame_texture
	body.material = null if orb else _light
	if not orb:
		body.frame = index % Pieces.FLAME_FRAMES


func _emit_spark(at: Vector2, velocity: Vector2) -> void:
	_tails.emit_particle(Transform2D(0, at), velocity, Color(0.85, 0.45, 1.0, 0.8), Color(), GPUParticles2D.EMIT_FLAG_POSITION | GPUParticles2D.EMIT_FLAG_VELOCITY | GPUParticles2D.EMIT_FLAG_COLOR)


func snap_to_hud() -> float:
	# A skip retains one final glow and the 0.4s finish tail.
	_skipped = true
	arrived_count = maxi(0, spawned_count - 1)
	var time := hud_arrival_time(spawned_count, spawned_count - 1)
	sample(time, 0.0)
	for index in range(maxi(0, spawned_count - 1)):
		_halos[index].visible = false
	return time


func tear_down(free_self: bool = false) -> void:
	_playing = false
	_skipped = false
	spawned_count = 0
	arrived_count = 0
	arrival_burst_count = 0
	elapsed = 0
	_emission_accumulator = 0
	if _tails != null:
		_tails.emitting = false
		_tails.restart()
		_tails.emitting = false
	for child: Node in get_children():
		if child is CanvasItem:
			child.visible = false
	super.tear_down(free_self)
