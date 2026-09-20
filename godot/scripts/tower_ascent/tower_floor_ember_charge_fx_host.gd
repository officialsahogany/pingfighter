extends Node2D

# 층 전환 불씨 비행(피드백25 E1). 배치 B 의 get_floor_ember_charge_visual_model() 만 읽어
# 명패 배지(origin)에서 상단 띠 슬롯(targets[i])까지의 비행과 도착 헤일로 팝을 그린다.
# 타이밍·수량·경제·표시 잔액·슬롯 재점등 포락은 B 가 소유한다. 이 호스트는 스크린 공간
# (레터박스 포함 뷰포트 전체)에서 후행 띠 패스 뒤에 그려지며 클립은 뷰포트 rect 다(GRT-045).
#
# 탑 지도 호스트(비전투 예외, 인벤토리 등재): 탑 진입·이벤트 전투가 BattleFieldFxScope 를
# suspend 해 지도 국면 내내 스코프가 숨겨지므로, 스코프 자식이면 비행이 보이지 않는다.
# 그래서 배틀 FX 베이스 대신 캔버스 직속 top_level 자식으로 붙고 수명은 드로어(부트 소유자)와
# B 모델 경계(비활성 count 0·비활성 꼬리 끝)·배틀 씬 비표시 프레임(suspend)에서 닫는다.
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const LightShader := preload("res://shaders/ember_victory_light.gdshader")
# 코덱스 리뷰(c5854949d, 2026-09-16): 3·6층 전량 회복은 최대 EMBER_CAP 개까지 날아온다(1/7 → 8/8 = 7개).
# 옛 상한(층 지급 최대 4)은 5개째부터 비행·도착 효과를 떨어뜨렸다.
const CAPACITY := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd").EMBER_CAP
const LEAD := Tuning.EMBER_CHARGE_LEAD
const FLIGHT := Tuning.EMBER_CHARGE_FLIGHT
const HALO_POP := 0.25
# 스킵 뒤 B 시계는 세그먼트 끝으로 점프한다(전환 페이드아웃 진입). 마지막 헤일로의 자기 시계는 한 표시 프레임 안의 점프를 이 값으로 묶는다.
const SKIP_FRAME_CAP := 1.0 / 60.0
const LIFT_SCALE := 1.3
const LIFT_RISE := 8.0
const FLAME_FRAME_SEC := 0.09
const FLIGHT_SCALE := 1.5
const ABSORB_START := 0.85
# 피드백28 A8(2026-09-17): 비행은 느리게 떠서 빠르게 꽂힌다(ease-in). 옛 sine in-out 은 마지막 40% 를 받침 위에서
# 머뭇거려 "다 왔는데 안 켜진다"로 보였다. 도착 헤일로·받침 점등은 같은 순간(arrival_times).
const FLIGHT_TRANS := Tween.TRANS_QUAD
const FLIGHT_EASE := Tween.EASE_IN
const LAND_HANDLE_MIN := 34.0
const LAND_HANDLE_MAX := 58.0
const FULL_SWIRL_SEC := 0.5
const TAIL_RATE := 60.0
const SOUL_BLUE := Color(0.55, 0.85, 1.0)
const PARTICLE_FLAGS := GPUParticles2D.EMIT_FLAG_POSITION | GPUParticles2D.EMIT_FLAG_VELOCITY | GPUParticles2D.EMIT_FLAG_COLOR
const FxParticleLayer := preload("res://scripts/effects/fx_particle_layer.gd")

var playing := false
var elapsed := 0.0
var count := 0
var reduced_fx := false
var badge: Sprite2D
var launch_glow: Sprite2D
var swirl_active := false
var flames: Array[Sprite2D] = []
var halos: Array[Sprite2D] = []
var tails: FxParticleLayer
var _light: ShaderMaterial
var _motion: ParticleProcessMaterial
var _warm_viewport: SubViewport
var _controls := PackedVector2Array()
var _halo_starts := PackedFloat64Array()
var _rng := RandomNumberGenerator.new()
var _clip := Rect2()
var _scale := 1.0
var _flame_height := 12.0
var _last_elapsed := 0.0
var _tail_accumulator := 0.0
var _skip_seen := false
var _skip_age := 0.0
var _warm_frame := -1
var _warm_ready := false


func _init() -> void:
	name = "FloorEmberChargeFxHost"
	z_index = 85
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)
	set_physics_process(false)
	hide()


# Boot owner attaches once, outside the draw path. Screen-space top_level child of
# the battle canvas: it follows neither the scope suspension nor canvas transforms.
func attach(canvas: Node) -> void:
	if get_parent() == null and is_instance_valid(canvas):
		canvas.add_child(self)


# Boot owner only (GRT-063). The first call builds the pool and issues one hidden
# ADD particle/halo draw inside a tiny offscreen target so the instanced light
# pipeline compiles before the first flight frame (GRT-042); the next call parks it.
func prewarm() -> bool:
	if is_instance_valid(badge):
		if Engine.get_process_frames() <= _warm_frame + 1:
			return false
		if not _warm_ready:
			_warm_viewport.remove_child(tails)
			add_child(tails)
			_warm_viewport.remove_child(halos[0])
			add_child(halos[0])
			tails.hide()
			tails.restart()
			tails.emitting = false
			halos[0].hide()
			_warm_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_warm_ready = true
		return true
	if not Pieces.is_prewarmed():
		return false
	var flame := Pieces.get_texture(Pieces.PIECE_HUD_FLAME_BLUE)
	if flame == null:
		flame = Pieces.get_texture(Pieces.PIECE_FLAME)
	var halo := Pieces.get_texture(Pieces.PIECE_HALO)
	var spark := Pieces.get_texture(Pieces.PIECE_SPARK)
	if flame == null or halo == null or spark == null:
		return false
	_light = ShaderMaterial.new()
	_light.shader = LightShader
	_warm_viewport = SubViewport.new()
	_warm_viewport.name = "FloorEmberChargeWarm16"
	_warm_viewport.size = Vector2i(16, 16)
	_warm_viewport.transparent_bg = true
	_warm_viewport.disable_3d = true
	_warm_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_warm_viewport)
	badge = _sprite("BadgeEmber", flame, null)
	launch_glow = _sprite("LaunchGlow", halo, _light)
	launch_glow.z_index = -1
	for index in range(CAPACITY):
		flames.append(_sprite("FlyingEmber%d" % index, flame, null))
		halos.append(_sprite("ArrivalHalo%d" % index, halo, _light))
	tails = FxParticleLayer.new()
	tails.name = "EmberFlightTails"
	tails.texture = spark
	tails.material = _light
	tails.amount = 384
	tails.lifetime = 0.42
	tails.emitting = false
	tails.local_coords = true
	tails.use_fixed_seed = true
	tails.random_seed = 250913
	_motion = ParticleProcessMaterial.new()
	_motion.gravity = Vector3(0, 14, 0)
	_motion.damping_min = 6.0
	_motion.damping_max = 10.0
	_motion.scale_min = 0.14
	_motion.scale_max = 0.30
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	_motion.color_ramp = ramp
	tails.process_material = _motion
	add_child(tails)
	_controls.resize(CAPACITY * 2)
	_halo_starts.resize(CAPACITY)
	# Retained draws with the real material inside the offscreen target.
	remove_child(tails)
	_warm_viewport.add_child(tails)
	remove_child(halos[0])
	_warm_viewport.add_child(halos[0])
	tails.show()
	tails.visibility_rect = Rect2(-64, -64, 144, 144)
	tails.emit_particle(Transform2D(0, Vector2(8, 8)), Vector2.ZERO, Color(SOUL_BLUE, 0.85), Color(), PARTICLE_FLAGS)
	halos[0].show()
	halos[0].position = Vector2(8, 8)
	halos[0].scale = Vector2.ONE * (16.0 / Pieces.HALO_SIZE)
	halos[0].modulate = Color(SOUL_BLUE, 0.8)
	_warm_frame = Engine.get_process_frames()
	return false


func _sprite(node_name: String, texture: Texture2D, shader_material: Material) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.texture = texture
	sprite.material = shader_material
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if shader_material == null:
		sprite.hframes = Pieces.FLAME_FRAMES
	sprite.hide()
	add_child(sprite)
	return sprite


func is_prewarmed() -> bool:
	return _warm_ready


# Draw-pass consumer entry. Reads the retained B model every frame; no container,
# resource or node construction happens here (GRT-003). `clip` is the viewport rect.
func sync(model: Dictionary, clip: Rect2, lod: bool) -> void:
	if not _warm_ready or model.is_empty():
		if playing:
			tear_down()
		return
	var active := bool(model.get("active", false))
	var next_count := clampi(int(model.get("count", 0)), 0, CAPACITY)
	# B rev2: active count 0 is a full row, with empty targets/times. The model
	# (including requested/clamped) stays read-only; only inactive zero is a boundary.
	if (next_count == 0 and not active) or (not active and not playing):
		if playing:
			tear_down()
		return
	if playing and (next_count != count or float(model.elapsed_sec) < _last_elapsed):
		tear_down()
	if active and not playing:
		_begin(next_count, float(model.elapsed_sec), lod)
	_sync_clip(clip, bool(model.hud_available))
	_sample(model, active)


func _begin(next_count: int, start_elapsed: float, lod: bool) -> void:
	playing = true
	count = next_count
	reduced_fx = lod
	elapsed = start_elapsed
	_last_elapsed = start_elapsed
	_tail_accumulator = 0.0
	_skip_seen = false
	_skip_age = 0.0
	swirl_active = false
	_rng.seed = 250913 + count
	for index in range(count):
		# Convex-upward arc: the launch handle sits above the origin with a fixed-seed
		# side drift so simultaneous flights never overlap exactly. 피드백28 A8: the
		# landing handle sits BELOW the socket, so the flame enters its own socket from
		# underneath instead of gliding along the row over empty sockets.
		_controls[index * 2] = Vector2(_rng.randf_range(-18.0, 18.0), _rng.randf_range(-70.0, -110.0))
		_controls[index * 2 + 1] = Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(LAND_HANDLE_MIN, LAND_HANDLE_MAX))
		_halo_starts[index] = -1.0
	tails.show()
	tails.restart()
	tails.emitting = false
	show()


func _sync_clip(clip: Rect2, hud_available: bool) -> void:
	_scale = maxf(0.5, clip.size.y / 750.0) if clip.size.y > 0.0 else 1.0
	var row_height := float(Row.last_player_layout.get("height", 0.0)) if hud_available else 0.0
	_flame_height = row_height if row_height > 0.0 else 12.0 * _scale
	if clip == _clip or not is_inside_tree():
		return
	_clip = clip
	var transform_px := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	var pixels := transform_px * clip
	_light.set_shader_parameter("screen_clip_px", Vector4(pixels.position.x, pixels.position.y, pixels.end.x, pixels.end.y))
	_light.set_shader_parameter("clip_enabled", true)
	tails.visibility_rect = clip
	_motion.scale_min = 0.14 * _scale
	_motion.scale_max = 0.30 * _scale


func _sample(model: Dictionary, active: bool) -> void:
	elapsed = float(model.elapsed_sec)
	var delta := maxf(0.0, elapsed - _last_elapsed)
	_last_elapsed = elapsed
	var origin: Vector2 = model.origin
	var targets: PackedVector2Array = model.targets
	var times: PackedFloat32Array = model.arrival_times
	var arrived: PackedByteArray = model.arrived
	var skipped := bool(model.skipped)
	if skipped and not _skip_seen:
		# Skip: every flight vanishes now and only the final slot receives one pop.
		_skip_seen = true
		_skip_age = 0.0
		for index in range(count):
			_halo_starts[index] = elapsed if index == count - 1 else -2.0
	elif skipped:
		# The B clock jumps to the segment end on skip (map fade-out begins). The final
		# halo keeps its own presentation-bounded age so the jump cannot expire it in
		# one frame; the model stays read-only.
		_skip_age += minf(delta, SKIP_FRAME_CAP)
	var quad := _flame_height / Pieces.FLAME_BODY_HEIGHT_RATIO / float(Pieces.FLAME_CELL)
	# 피드백28 C9: 최대치 공개 창(charge_start_sec) 동안은 출발 연출을 멈춘다. 그 뒤부터 들림·발광·소용돌이.
	var charge_elapsed := elapsed - float(model.get("charge_start_sec", 0.0))
	var lift: float = Tween.interpolate_value(0.0, 1.0, clampf(charge_elapsed / LEAD, 0.0, 1.0), 1.0, Tween.TRANS_SINE, Tween.EASE_OUT)
	var lifted := origin + Vector2(0.0, -LIFT_RISE * _scale * lift)
	var last_depart := float(times[count - 1]) - FLIGHT if count > 0 and times.size() >= count else float(model.get("charge_start_sec", 0.0)) + FULL_SWIRL_SEC
	badge.visible = not skipped and elapsed < last_depart
	badge.modulate.a = 1.0
	if badge.visible:
		badge.position = lifted
		var breath := 1.0 + 0.04 * sin(elapsed * 9.0)
		badge.scale = Vector2(Row.QUAD_ASPECT, 1.0) * quad * lerpf(1.0, LIFT_SCALE, lift) * breath
		badge.frame = int(elapsed / FLAME_FRAME_SEC) % Pieces.FLAME_FRAMES
		if count == 0:
			badge.modulate.a = 1.0 - clampf((charge_elapsed - LEAD) / (FULL_SWIRL_SEC - LEAD), 0.0, 1.0)
	launch_glow.visible = not skipped and charge_elapsed >= 0.0 and charge_elapsed < LEAD
	if launch_glow.visible:
		var glow_progress := clampf(charge_elapsed / LEAD, 0.0, 1.0)
		launch_glow.position = origin + Vector2(0, _flame_height * 0.25)
		launch_glow.scale = Vector2.ONE * (_flame_height * 3.2 / float(Pieces.HALO_SIZE)) * lerpf(0.5, 1.7, glow_progress)
		launch_glow.modulate = Color(SOUL_BLUE, sin(glow_progress * PI) * 0.8)
	# Bound catch-up to one presentation frame; a late sync never dumps old sparks.
	_tail_accumulator += minf(delta, 1.0 / 30.0) * (TAIL_RATE * 0.5 if reduced_fx else TAIL_RATE)
	var emit := 0
	while _tail_accumulator >= 1.0:
		_tail_accumulator -= 1.0
		emit += 1
	swirl_active = count == 0 and not skipped and charge_elapsed >= 0.0 and charge_elapsed < FULL_SWIRL_SEC
	if count == 0:
		tails.visible = swirl_active
		if swirl_active:
			for spark_index in range(emit):
				var angle := charge_elapsed / FULL_SWIRL_SEC * TAU * 2.0 + float(spark_index) * PI
				var radial := Vector2.from_angle(angle)
				var radius := _flame_height * lerpf(0.75, 0.25, charge_elapsed / FULL_SWIRL_SEC)
				tails.emit_particle(Transform2D(0, origin + radial * radius),
					radial.orthogonal() * 22.0 * _scale, Color(SOUL_BLUE, 0.85), Color(), PARTICLE_FLAGS)
	var live := badge.visible or launch_glow.visible or swirl_active
	for index in range(count):
		var flame := flames[index]
		var halo := halos[index]
		var depart := float(times[index]) - FLIGHT
		var landed := arrived[index] == 1
		if landed and _halo_starts[index] < 0.0 and _halo_starts[index] > -1.5:
			_halo_starts[index] = float(times[index])
		flame.visible = not skipped and not landed and elapsed >= depart
		if flame.visible:
			var target: Vector2 = targets[index] if index < targets.size() else origin
			var progress: float = Tween.interpolate_value(0.0, 1.0, clampf((elapsed - depart) / FLIGHT, 0.0, 1.0), 1.0, FLIGHT_TRANS, FLIGHT_EASE)
			# The HUD row sits near the window top, so the upward launch handle is clamped to
			# keep the whole quad on screen (a cubic stays inside its control hull). The landing
			# handle is already below the socket.
			var top_limit := _clip.position.y + _flame_height * 1.6 * FLIGHT_SCALE
			var handle_out := lifted + _controls[index * 2] * _scale
			var handle_in := target + _controls[index * 2 + 1] * _scale
			handle_out.y = maxf(handle_out.y, top_limit)
			var at := lifted.bezier_interpolate(handle_out, handle_in, target, progress)
			flame.position = at
			flame.scale = Vector2(Row.QUAD_ASPECT, 1.0) * quad * flight_scale_at(progress)
			flame.frame = int(elapsed / FLAME_FRAME_SEC + index) % Pieces.FLAME_FRAMES
			for _spark in range(emit):
				tails.emit_particle(Transform2D(0.0, at + Vector2(_rng.randf_range(-3.0, 3.0), _rng.randf_range(-2.0, 4.0)) * _scale),
					Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(4.0, 14.0)) * _scale, Color(SOUL_BLUE, 0.85), Color(), PARTICLE_FLAGS)
		var halo_age := _skip_age if skipped and index == count - 1 else elapsed - _halo_starts[index]
		halo.visible = _halo_starts[index] >= 0.0 and halo_age >= 0.0 and halo_age < HALO_POP
		if halo.visible:
			var pop := halo_age / HALO_POP
			halo.position = targets[index] if index < targets.size() else origin
			halo.scale = Vector2.ONE * (_flame_height * 3.2 / float(Pieces.HALO_SIZE)) * lerpf(0.6, 1.5, pop)
			halo.modulate = Color(SOUL_BLUE, sin(pop * PI) * 0.8)
		live = live or flame.visible or halo.visible
	if not active and not live:
		tear_down()


func flight_scale_at(progress: float) -> float:
	var travel := clampf(progress, 0.0, 1.0)
	if travel <= ABSORB_START:
		return FLIGHT_SCALE * lerpf(1.2, 1.6, travel / ABSORB_START)
	return FLIGHT_SCALE * lerpf(1.6, 0.9, (travel - ABSORB_START) / (1.0 - ABSORB_START))


func flight_count() -> int:
	var result := 0
	for index in range(count):
		if flames[index].visible:
			result += 1
	return result


func halo_count() -> int:
	var result := 0
	for index in range(count):
		if halos[index].visible:
			result += 1
	return result


func active_layer_count() -> int:
	if not playing:
		return 0
	return int(badge.visible) + int(launch_glow.visible) + flight_count() + halo_count() + int(tails.visible)


# Explicit lifecycle: model boundary (inactive count 0 / inactive tail end), battle-scene
# non-draw frames and drawer destruction all land here. Warmed children stay.
func tear_down(free_self: bool = false) -> void:
	playing = false
	count = 0
	elapsed = 0.0
	_skip_seen = false
	_skip_age = 0.0
	swirl_active = false
	if is_instance_valid(tails) and _warm_ready:
		# restart() re-arms emitting; clear it afterwards so idle frames stay quiet.
		tails.restart()
		tails.emitting = false
		for child: Node in get_children():
			if child is CanvasItem:
				child.hide()
	hide()
	if free_self:
		queue_free()
