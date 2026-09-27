extends "res://scripts/core/battle_field_fx_host.gd"

# 산적 방망이강타의 절차 연출(사용자 2026-09-27): 산적 발밑 기합 게이지로 무작위 1~3초 응축을 읽게 하고,
# 방망이가 공을 맞히는 순간 섬광·빛살·빛띠 충격파·불티로 타격을 판다(선으로 두른 둘레 없음).
# 픽셀은 tower_sanjeok_club_fx_textures.gd 가 스테이지 진입에서 구운 조각만 쓰고, 이 호스트는 게임플레이
# 상태를 바꾸지 않는다. 빛살·불티 배치는 타격 일련번호로 시드한 전용 생성기가 정한다(게임플레이 RNG 무접촉).
# 시계는 실시간이라 타격 순간의 히트스톱(세계 정지) 동안에도 섬광이 살아 움직인다.

const ScreenClip := preload("res://scripts/effects/screen_clip_canvas_material.gd")
const Textures := preload("res://scripts/tower_ascent/tower_sanjeok_club_fx_textures.gd")
const ClubState := preload("res://scripts/tower_ascent/tower_sanjeok_combat_state.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

# Boot default only. sync() resizes the clip to the context width (760 legacy / 1334 full bleed).
const BOOT_FIELD_SIZE := Vector2(WidthPolicy.DEFAULT_PLAYFIELD_WIDTH, WidthPolicy.PLAYFIELD_HEIGHT)
const BOSS_DRAW_SIZE := Vector2(152.0, 152.0)
const DEFAULT_VISUAL_CENTER_Y_OFFSET := 25.0
# The attack sheet's lowest opaque row sits at 84.8% of its cell in all eight
# frames (+0.348 of the drawn height below the visual centre) and the feet sit
# 4.5% right of the cell centre. The gauge hangs just under them.
const GAUGE_SIZE := Vector2(96.0, 12.0)
const GAUGE_FEET_Y_RATIO := 0.348
const GAUGE_FEET_X_RATIO := 0.045
const GAUGE_GAP := 5.0
const GAUGE_EDGE_MARGIN := 8.0
const GAUGE_KNOT_SIZE := 15.0
const GAUGE_CHANNEL_INSET := 2.2
const GAUGE_FILL_INSET := 0.8
const GAUGE_FILL_MID_STOP := 0.55
const GAUGE_TENSION_START := 0.8
const GAUGE_BURST_GROWTH := 0.16
const FILL_COLORS := [Color(0.74, 0.22, 0.07), Color(0.98, 0.52, 0.14), Color(1.0, 0.83, 0.40)]
const LACQUER := Color(0.13, 0.09, 0.07, 0.94)
const CHANNEL := Color(0.04, 0.025, 0.02, 0.96)
# Impact timeline, in seconds of real time from the contact tick.
const IMPACT_DURATION := 0.62
const IMPACT_STALE_USEC := 350000
const HITSTOP_SECONDS := ClubState.IMPACT_HITSTOP_FRAMES / 60.0
const FLASH_SIZE := 150.0
const FLASH_HOLD := 0.05
const FLASH_FADE := 0.26
const RAY_COUNT := 8
const RAY_GROW := 0.045
const RAY_FADE := 0.24
const RING_SECONDS := 0.36
const RING_SQUASH := Vector2(1.35, 0.78)
const RING_ALPHA := 0.5
const SPARK_COUNT := 16
const SPARK_DRAG := 5.5
const SPARK_FALL := 300.0
const HOT := Color(1.0, 0.93, 0.74)
const GOLD := Color(1.0, 0.80, 0.45)
const EMBER := Color(1.0, 0.46, 0.16)

var clip: Control
var base_layer: ClubLayer
var light_layer: ClubLayer
var _shake := Vector2.ZERO
var _time := 0.0
var _gauge_visible := false
var _gauge_rect := Rect2()
var _gauge_progress := 0.0
var _gauge_burst := -1.0
var _gauge_swinging := false
var _seen_serial := -1
var _impact_active := false
var _impact_start_usec := 0
var _impact_elapsed := 0.0
var _impact_pos := Vector2.ZERO
var _impact_dir := Vector2.DOWN
var _rays: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _fx_rng := RandomNumberGenerator.new()
var _points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
# Streak quads map the whole texture; fill quads share its shaded middle column.
var _quad_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
var _fill_uvs := PackedVector2Array([Vector2(0.5, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 1.0), Vector2(0.5, 1.0)])


class ClubLayer:
	extends Node2D
	var host: Node
	var additive := false

	func _draw() -> void:
		if host != null:
			host.draw_layer(self, additive)


func prepare() -> void:
	clip = Control.new()
	clip.name = "SanjeokClubPlayfieldClip"
	clip.size = BOOT_FIELD_SIZE
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	base_layer = _make_layer("SanjeokClubBase", false)
	light_layer = _make_layer("SanjeokClubLight", true)
	hide()
	set_process(false)
	set_physics_process(false)


func _make_layer(layer_name: String, additive: bool) -> ClubLayer:
	var layer := ClubLayer.new()
	layer.name = layer_name
	layer.host = self
	layer.additive = additive
	layer.material = ScreenClip.build_material(additive)
	clip.add_child(layer)
	return layer


# Same uniform field-unit -> screen-px mapping as the powder-bomb host.
static func resolve_render_scale(context: Dictionary) -> float:
	if context.has("render_scale"):
		return maxf(0.001, float(context["render_scale"]))
	var game_size: Vector2 = context.get("game_size", BOOT_FIELD_SIZE)
	return maxf(0.001, game_size.y / float(context.get("height", WidthPolicy.PLAYFIELD_HEIGHT)))


static func field_size(context: Dictionary) -> Vector2:
	return Vector2(float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)), float(context.get("height", WidthPolicy.PLAYFIELD_HEIGHT)))


# Playfield rect of the charge gauge under the bandit's feet, from the same
# inputs the Stage 1 boss renderer uses to place the sprite.
static func gauge_rect(context: Dictionary) -> Rect2:
	var boss_pos: Vector2 = context.get("boss_pos", Vector2.ZERO)
	var paddle: Vector2 = context.get("boss_paddle_size", Vector2(100.0, 40.0))
	var hitbox := float(context.get("boss_hitbox_height", paddle.y))
	var draw_size: Vector2 = context.get("boss_sprite_draw_size", BOSS_DRAW_SIZE)
	var visual_center_y := boss_pos.y + hitbox * 0.5 + float(context.get("boss_visual_center_y_offset", DEFAULT_VISUAL_CENTER_Y_OFFSET))
	var size := GAUGE_SIZE * clampf(draw_size.y / BOSS_DRAW_SIZE.y, 0.75, 1.0)
	var center := Vector2(
		boss_pos.x + paddle.x * 0.5 + draw_size.x * GAUGE_FEET_X_RATIO,
		visual_center_y + draw_size.y * GAUGE_FEET_Y_RATIO + GAUGE_GAP + size.y * 0.5
	)
	var half_span := size.x * 0.5 + GAUGE_KNOT_SIZE * 0.5 + GAUGE_EDGE_MARGIN
	center.x = clampf(center.x, half_span, maxf(half_span, float(context.get("width", BOOT_FIELD_SIZE.x)) - half_span))
	return Rect2(center - size * 0.5, size)


func sync(context: Dictionary, shake: Vector2, now_usec: int = -1) -> void:
	var now := now_usec if now_usec >= 0 else Time.get_ticks_usec()
	_observe_impact(context, now)
	var sanjeok := str(context.get("boss_sprite_identity", "")) == "sanjeok"
	var holding := sanjeok and bool(context.get("sanjeok_club_holding", false))
	var burst := float(context.get("sanjeok_club_gauge_burst", -1.0)) if sanjeok and not holding else -1.0
	_gauge_visible = holding or burst >= 0.0
	_gauge_burst = burst
	_gauge_progress = 1.0 if burst >= 0.0 else clampf(float(context.get("sanjeok_club_charge_progress", 0.0)), 0.0, 1.0)
	_gauge_swinging = holding and bool(context.get("sanjeok_club_swinging", false))
	if _impact_active:
		_impact_elapsed = maxf(0.0, float(now - _impact_start_usec) / 1000000.0)
		if not sanjeok or _impact_elapsed >= IMPACT_DURATION:
			_impact_active = false
	if not Textures.is_ready() or (not _gauge_visible and not _impact_active):
		tear_down()
		return
	_time = float(now) / 1000000.0
	_shake = shake
	if _gauge_visible:
		_gauge_rect = gauge_rect(context)
	var game_offset: Vector2 = context.get("game_offset", Vector2.ZERO)
	if not position.is_equal_approx(game_offset):
		position = game_offset
	var uniform := Vector2.ONE * resolve_render_scale(context)
	if not scale.is_equal_approx(uniform):
		scale = uniform
	var size := field_size(context)
	# Control.size writes re-layout even when unchanged; gate the assignment.
	if not clip.size.is_equal_approx(size):
		clip.size = size
	var to_pixels := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	for layer: ClubLayer in [base_layer, light_layer]:
		ScreenClip.apply_clip(layer.material, true, to_pixels * Vector2.ZERO, to_pixels * size)
	process_mode = Node.PROCESS_MODE_INHERIT
	show()
	base_layer.queue_redraw()
	light_layer.queue_redraw()


# The serial is adopted on the first sync after creation, so a host built for
# a later battle never replays an old strike. A change older than the stale
# window (missed draws) is adopted silently as well.
func _observe_impact(context: Dictionary, now: int) -> void:
	var serial := int(context.get("sanjeok_club_impact_serial", 0))
	if _seen_serial < 0:
		_seen_serial = serial
		return
	if serial == _seen_serial:
		return
	_seen_serial = serial
	var at_usec := int(context.get("sanjeok_club_impact_usec", 0))
	if at_usec <= 0 or now - at_usec > IMPACT_STALE_USEC:
		return
	_start_impact(context, serial, mini(at_usec, now))


func _start_impact(context: Dictionary, serial: int, at_usec: int) -> void:
	_impact_active = true
	_impact_start_usec = at_usec
	_impact_elapsed = 0.0
	_impact_pos = context.get("sanjeok_club_impact_pos", Vector2.ZERO)
	var velocity: Vector2 = context.get("sanjeok_club_impact_velocity", Vector2.DOWN)
	_impact_dir = velocity.normalized() if velocity.length_squared() > 0.0001 else Vector2.DOWN
	_fx_rng.seed = 0x5A17C1 + serial * 7919
	_rays.clear()
	var base_angle := _fx_rng.randf() * TAU / float(RAY_COUNT)
	for index in RAY_COUNT:
		var direction := Vector2.from_angle(base_angle + TAU * float(index) / float(RAY_COUNT) + _fx_rng.randf_range(-0.2, 0.2))
		# Longest along the bat's horizontal swing plane and the launch direction.
		var emphasis := maxf(absf(direction.x), maxf(0.0, direction.dot(_impact_dir)))
		_rays.append({
			"dir": direction,
			"length": lerpf(46.0, 108.0, emphasis) * _fx_rng.randf_range(0.85, 1.12),
			"width": _fx_rng.randf_range(9.0, 14.0),
		})
	_sparks.clear()
	for index in SPARK_COUNT:
		# Two of three chase the ball; the rest splash along the swing plane.
		var sideways := index % 3 == 0
		var axis := (Vector2.LEFT if index % 2 == 0 else Vector2.RIGHT) if sideways else _impact_dir
		_sparks.append({
			"dir": axis.rotated(_fx_rng.randf_range(-0.5, 0.5) if sideways else _fx_rng.randf_range(-0.95, 0.95)),
			"speed": _fx_rng.randf_range(260.0, 640.0),
			"life": _fx_rng.randf_range(0.22, 0.46),
			"length": _fx_rng.randf_range(9.0, 20.0),
			"width": _fx_rng.randf_range(2.6, 4.4),
		})


func draw_layer(layer: CanvasItem, additive: bool) -> void:
	if additive:
		if _gauge_visible:
			_draw_gauge_light(layer)
		if _impact_active:
			_draw_impact(layer)
	elif _gauge_visible:
		_draw_gauge_base(layer)


func _gauge_alpha() -> float:
	return pow(1.0 - _gauge_burst, 1.2) if _gauge_burst >= 0.0 else 1.0


func _gauge_draw_rect() -> Rect2:
	var rect := _gauge_rect
	rect.position += _shake
	if _gauge_burst >= 0.0:
		var grown := rect.size * (1.0 + GAUGE_BURST_GROWTH * _gauge_burst)
		rect = Rect2(rect.get_center() - grown * 0.5, grown)
	return rect


func _pulse() -> float:
	# Faster heartbeat as the gauge fills: the swing is near.
	return 0.5 + 0.5 * sin(_time * (6.0 + 16.0 * _gauge_progress))


func _draw_gauge_base(layer: CanvasItem) -> void:
	var alpha := _gauge_alpha()
	var rect := _gauge_draw_rect()
	var center := rect.get_center()
	var disc := Textures.disc()
	layer.draw_texture_rect(disc, Rect2(center + Vector2(-(rect.size.x + 22.0) * 0.5, -(rect.size.y + 16.0) * 0.5 + 2.0), rect.size + Vector2(22.0, 16.0)), false, Color(0.0, 0.0, 0.0, 0.42 * alpha))
	_draw_capsule(layer, rect, Color(LACQUER.r, LACQUER.g, LACQUER.b, LACQUER.a * alpha))
	var channel := rect.grow(-GAUGE_CHANNEL_INSET)
	_draw_capsule(layer, channel, Color(CHANNEL.r, CHANNEL.g, CHANNEL.b, CHANNEL.a * alpha))
	_draw_fill(layer, channel.grow(-GAUGE_FILL_INSET), _gauge_progress, alpha)
	var knot := Textures.knot()
	var knot_size := Vector2.ONE * GAUGE_KNOT_SIZE * (rect.size.y / GAUGE_SIZE.y)
	for x: float in [rect.position.x, rect.end.x]:
		layer.draw_texture_rect(knot, Rect2(Vector2(x, center.y) - knot_size * 0.5, knot_size), false, Color(1.0, 1.0, 1.0, alpha))


func _draw_gauge_light(layer: CanvasItem) -> void:
	var alpha := _gauge_alpha()
	var rect := _gauge_draw_rect()
	var channel := rect.grow(-GAUGE_CHANNEL_INSET - GAUGE_FILL_INSET)
	var pulse := _pulse()
	var disc := Textures.disc()
	if _gauge_burst >= 0.0:
		var flash := pow(1.0 - _gauge_burst, 1.5)
		_draw_capsule(layer, rect, Color(HOT.r, HOT.g, HOT.b, 0.9 * flash))
		var center := rect.get_center()
		var reach := rect.size.x * 0.62
		for side: float in [-1.0, 1.0]:
			_draw_streak(layer, Textures.ray(), center, center + Vector2(side * reach, 0.0), rect.size.y * 2.4, Color(HOT.r, HOT.g, HOT.b, flash))
		return
	var fill_right := channel.position.x + channel.size.x * _gauge_progress
	if _gauge_progress > 0.0:
		var glow_rect := Rect2(channel.position, Vector2(channel.size.x * _gauge_progress, channel.size.y))
		var boost := 0.45 if _gauge_swinging else 0.0
		_draw_capsule(layer, glow_rect, Color(GOLD.r, GOLD.g, GOLD.b, (0.16 + 0.22 * pulse * _gauge_progress + boost) * alpha))
	var tip := Vector2(fill_right, channel.get_center().y)
	var tip_size := Vector2.ONE * rect.size.y * (2.9 + 0.5 * pulse)
	layer.draw_texture_rect(disc, Rect2(tip - tip_size * 0.5, tip_size), false, Color(GOLD.r, GOLD.g, GOLD.b, (0.55 + 0.3 * pulse) * alpha))
	var core_size := Vector2.ONE * rect.size.y * 1.3
	layer.draw_texture_rect(disc, Rect2(tip - core_size * 0.5, core_size), false, Color(HOT.r, HOT.g, HOT.b, 0.85 * alpha))
	var tension := clampf((_gauge_progress - GAUGE_TENSION_START) / (1.0 - GAUGE_TENSION_START), 0.0, 1.0)
	if tension > 0.0:
		var knot_glow := Vector2.ONE * rect.size.y * 2.6
		for x: float in [rect.position.x, rect.end.x]:
			layer.draw_texture_rect(disc, Rect2(Vector2(x, rect.get_center().y) - knot_glow * 0.5, knot_glow), false, Color(EMBER.r, EMBER.g, EMBER.b, 0.6 * tension * pulse * alpha))


func _draw_impact(layer: CanvasItem) -> void:
	var t := _impact_elapsed
	var center := _impact_pos + _shake
	var disc := Textures.disc()
	var ray := Textures.ray()
	# One soft band of light rolls out and thins; no stroked outline (user rule).
	var band := Textures.band()
	var wave := t / RING_SECONDS
	if band != null and wave > 0.0 and wave < 1.0:
		var radius := lerpf(16.0, 124.0, 1.0 - pow(1.0 - wave, 3.0))
		var band_size := Vector2.ONE * (radius * 2.0 / Textures.BAND_RADIUS_RATIO) * RING_SQUASH
		layer.draw_texture_rect(band, Rect2(center - band_size * 0.5, band_size), false, Color(GOLD.r, GOLD.g, GOLD.b, RING_ALPHA * pow(1.0 - wave, 1.6)))
	if t < FLASH_FADE:
		var pop := clampf(t / 0.07, 0.0, 1.0)
		var grow := lerpf(0.55, 1.0, 1.0 - pow(1.0 - pop, 3.0)) + 0.15 * clampf(t / FLASH_FADE, 0.0, 1.0)
		var flash_alpha := 1.0 if t < FLASH_HOLD else 1.0 - _smoothstep(FLASH_HOLD, FLASH_FADE, t)
		var flash_size := Vector2.ONE * FLASH_SIZE * grow
		layer.draw_texture_rect(disc, Rect2(center - flash_size * 0.5, flash_size), false, Color(HOT.r, HOT.g, HOT.b, flash_alpha))
		if t < 0.12:
			var core_size := flash_size * 0.45
			layer.draw_texture_rect(disc, Rect2(center - core_size * 0.5, core_size), false, Color(1.0, 1.0, 1.0, 1.0 - t / 0.12))
	if t < RAY_FADE:
		var extend := 1.0 - pow(1.0 - clampf(t / RAY_GROW, 0.0, 1.0), 3.0)
		var fade := 1.0 - _smoothstep(0.07, RAY_FADE, t)
		for spec: Dictionary in _rays:
			var direction: Vector2 = spec["dir"]
			var root := center + direction * lerpf(6.0, 18.0, t / RAY_FADE)
			var tip := root + direction * float(spec["length"]) * extend
			_draw_streak(layer, ray, root, tip, float(spec["width"]) * lerpf(1.0, 0.6, 1.0 - fade), Color(GOLD.r, GOLD.g, GOLD.b, fade))
	for spec: Dictionary in _sparks:
		var life := float(spec["life"])
		if t >= life:
			continue
		var direction: Vector2 = spec["dir"]
		var speed := float(spec["speed"])
		var decay := exp(-SPARK_DRAG * t)
		var head := center + direction * speed * (1.0 - decay) / SPARK_DRAG + Vector2(0.0, 0.5 * SPARK_FALL * t * t)
		var velocity := direction * speed * decay + Vector2(0.0, SPARK_FALL * t)
		if velocity.length_squared() < 1.0:
			continue
		var age := t / life
		var color := HOT.lerp(EMBER, age)
		var length := float(spec["length"]) * clampf(velocity.length() / 300.0, 0.35, 1.2)
		_draw_streak(layer, ray, head, head - velocity.normalized() * length, float(spec["width"]), Color(color.r, color.g, color.b, pow(1.0 - age, 1.3)))


# Three-slice stadium: the texture's round ends keep their aspect while the
# uniform middle stretches.
func _draw_capsule(layer: CanvasItem, rect: Rect2, color: Color) -> void:
	var texture := Textures.capsule()
	if texture == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var source := Vector2(texture.get_size())
	var source_cap := source.y * 0.5
	var cap := minf(rect.size.y * 0.5, rect.size.x * 0.5)
	layer.draw_texture_rect_region(texture, Rect2(rect.position, Vector2(cap, rect.size.y)), Rect2(0.0, 0.0, source_cap, source.y), color)
	if rect.size.x > cap * 2.0:
		layer.draw_texture_rect_region(texture, Rect2(rect.position + Vector2(cap, 0.0), Vector2(rect.size.x - cap * 2.0, rect.size.y)), Rect2(source_cap, 0.0, source.x - source_cap * 2.0, source.y), color)
	layer.draw_texture_rect_region(texture, Rect2(Vector2(rect.end.x - cap, rect.position.y), Vector2(cap, rect.size.y)), Rect2(source.x - source_cap, 0.0, source_cap, source.y), color)


# Ember-to-gold fill cut at the progress point. Colour follows absolute
# position along the gauge, so a short fill stays ember and only a full one
# reaches gold. The body quads share one shaded texel column (normalised UVs).
func _draw_fill(layer: CanvasItem, rect: Rect2, progress: float, alpha: float) -> void:
	var texture := Textures.capsule()
	var fill_width := rect.size.x * clampf(progress, 0.0, 1.0)
	if texture == null or fill_width <= 0.25:
		return
	var source := Vector2(texture.get_size())
	var cap := rect.size.y * 0.5
	var cap_width := minf(cap, fill_width)
	layer.draw_texture_rect_region(
		texture,
		Rect2(rect.position, Vector2(cap_width, rect.size.y)),
		Rect2(0.0, 0.0, source.y * 0.5 * cap_width / cap, source.y),
		_fill_color(0.0, alpha)
	)
	var left := rect.position.x + cap
	var right := rect.position.x + fill_width
	if right <= left:
		return
	var split := rect.position.x + rect.size.x * GAUGE_FILL_MID_STOP
	var edges: Array[float] = [left]
	if split > left and split < right:
		edges.append(split)
	edges.append(right)
	for index in edges.size() - 1:
		var x0 := edges[index]
		var x1 := edges[index + 1]
		var c0 := _fill_color((x0 - rect.position.x) / rect.size.x, alpha)
		var c1 := _fill_color((x1 - rect.position.x) / rect.size.x, alpha)
		_points[0] = Vector2(x0, rect.position.y)
		_points[1] = Vector2(x1, rect.position.y)
		_points[2] = Vector2(x1, rect.end.y)
		_points[3] = Vector2(x0, rect.end.y)
		_colors[0] = c0
		_colors[1] = c1
		_colors[2] = c1
		_colors[3] = c0
		layer.draw_primitive(_points, _colors, _fill_uvs, texture)


func _fill_color(t: float, alpha: float) -> Color:
	var color: Color
	if t <= GAUGE_FILL_MID_STOP:
		color = FILL_COLORS[0].lerp(FILL_COLORS[1], clampf(t / GAUGE_FILL_MID_STOP, 0.0, 1.0))
	else:
		color = FILL_COLORS[1].lerp(FILL_COLORS[2], clampf((t - GAUGE_FILL_MID_STOP) / (1.0 - GAUGE_FILL_MID_STOP), 0.0, 1.0))
	color.a = alpha
	return color


# Tapered light quad from `from` (bright base) to `to` (point): four vertices
# through draw_primitive, never a triangulated polygon (GRT-066).
func _draw_streak(layer: CanvasItem, texture: Texture2D, from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var span := to - from
	if texture == null or span.length_squared() < 0.25 or color.a <= 0.003:
		return
	var normal := span.normalized().orthogonal() * width * 0.5
	_points[0] = from - normal
	_points[1] = to - normal
	_points[2] = to + normal
	_points[3] = from + normal
	for corner in 4:
		_colors[corner] = color
	layer.draw_primitive(_points, _colors, _quad_uvs, texture)


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func tear_down(free_self: bool = false) -> void:
	_gauge_visible = false
	_impact_active = false
	_rays.clear()
	_sparks.clear()
	for layer: ClubLayer in [base_layer, light_layer]:
		if layer != null:
			layer.queue_redraw()
	super.tear_down(free_self)


func get_debug_state() -> Dictionary:
	var base_material: ShaderMaterial = base_layer.material as ShaderMaterial if base_layer != null else null
	return {
		"visible": visible, "position": position, "scale": scale,
		"clip_size": clip.size if clip != null else Vector2.ZERO,
		"clip_contents": clip != null and clip.clip_contents,
		"base_additive": ScreenClip.is_screen_clip_material(base_layer.material, true) if base_layer != null else false,
		"light_additive": ScreenClip.is_screen_clip_material(light_layer.material, true) if light_layer != null else false,
		"screen_clip_min_px": base_material.get_shader_parameter("screen_clip_min_px") if base_material != null else Vector2.ZERO,
		"screen_clip_max_px": base_material.get_shader_parameter("screen_clip_max_px") if base_material != null else Vector2.ZERO,
		"gauge_visible": _gauge_visible, "gauge_rect": _gauge_rect, "gauge_progress": _gauge_progress,
		"gauge_burst": _gauge_burst, "gauge_swinging": _gauge_swinging,
		"seen_serial": _seen_serial, "impact_active": _impact_active, "impact_elapsed": _impact_elapsed,
		"impact_pos": _impact_pos, "impact_dir": _impact_dir,
		"ray_count": _rays.size(), "spark_count": _sparks.size(),
	}
