extends Node2D
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const Recipe := preload("res://scripts/stages/stage2/stage2_arachne_web_fx_recipe.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")

# 겹(클립 안, 그리는 순서): 혼합 겹(실 몸통·그림자·요기·먼지·쐐기 몸통, 2026-10-06) → 승인 그물 Sprite2D 풀(가산 하이라이트,
# DD1) → 가산 겹(실 광택·이슬·섬광). 두 겹은 lingpet 산왕호령과 같은 방식의 그림책(stage2_arachne_web_fx_recipe.gd)이 그린다.
# 비행 실·덩이, 착지, 끊김 쐐기, 실공묶기도 이 겹이 그린다(렌더러가 호스트를 못 쓰면 같은 그림책을 즉시 그리기로 대신한다).

const WEB_TEXTURE_PATH := "res://assets/sprites/stage2/arachne_web_trap_texture.png"
const WEB_TEXTURE_SHA256 := "2cd646f10e622eede3388534095b4bf25137cfccd492e95cb8fa861738ee9cc3"
const WEB_TEXTURE_SIZE := Vector2i(1254, 1254)
const WEB_ALPHA_BBOX_SIZE := Vector2i(1028, 1053)
const WEB_ALPHA_LONG_DIAMETER_RATIO := 1053.0 / 1254.0
const PLAYFIELD_SIZE := Vector2(WidthPolicy.DEFAULT_PLAYFIELD_WIDTH, WidthPolicy.PLAYFIELD_HEIGHT)
const WEB_EXPAND_SEC := 0.2
const POOL_SIZE := 12
const WARP_REMOVAL_FIXTURE_ENV := "FEEDBACK20_DD1_ARACHNE_WEB_WARP_REMOVAL_FIXTURE"

const WEB_SHADER := """
shader_type canvas_item;
render_mode blend_add, unshaded;

uniform vec2 screen_clip_min_px = vec2(-1000000.0);
uniform vec2 screen_clip_max_px = vec2(1000000.0);
uniform vec2 warp_center_uv = vec2(0.5);
uniform vec2 warp_direction_uv = vec2(0.0, -1.0);
uniform float warp_radius_uv = 0.20;
uniform float warp_strength_uv = 0.0;
uniform vec4 web_tint : source_color = vec4(0.76, 0.90, 1.0, 0.86);

void fragment() {
	vec2 screen_px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	if (
		screen_px.x < screen_clip_min_px.x
		|| screen_px.y < screen_clip_min_px.y
		|| screen_px.x > screen_clip_max_px.x
		|| screen_px.y > screen_clip_max_px.y
	) {
		discard;
	}
	vec2 delta_uv = UV - warp_center_uv;
	float local_ratio = clamp(length(delta_uv) / max(warp_radius_uv, 0.0001), 0.0, 1.0);
	float elastic = (1.0 - smoothstep(0.0, 1.0, local_ratio));
	elastic *= elastic;
	vec2 warped_uv = UV - warp_direction_uv * warp_strength_uv * elastic;
	if (warped_uv.x < 0.0 || warped_uv.y < 0.0 || warped_uv.x > 1.0 || warped_uv.y > 1.0) {
		discard;
	}
	vec4 source = texture(TEXTURE, warped_uv);
	vec3 bright_source = min(source.rgb * 1.16 + vec3(source.a * 0.10), vec3(1.0));
	COLOR = vec4(bright_source * web_tint.rgb, source.a * web_tint.a);
}
"""


class WebPlayfieldClip:
	extends Control

	func configure(origin: Vector2, next_size: Vector2) -> void:
		position = origin
		size = next_size
		clip_contents = true


# 그림책이 그리는 겹(게임 좌표: position = 셰이크 × 배율, scale = 배율).
class WebLayer:
	extends Node2D

	const ROLE_BODY := 0
	const ROLE_GLOW := 1

	var role := ROLE_BODY
	var recipe: Object = null
	var view: Object = null
	var last_drawn := 0

	func _draw() -> void:
		last_drawn = 0
		if recipe == null or view == null:
			return
		if role == ROLE_BODY:
			last_drawn = int(recipe.draw_body_layer(self, view))
		else:
			last_drawn = int(recipe.draw_glow_layer(self, view))


static var _web_texture: Texture2D = null
static var _web_shader: Shader = null
static var _add_material: CanvasItemMaterial = null
static var _prewarmed := false

var _clip: WebPlayfieldClip = null
var _recipe: Object = Recipe.new()
var _view: Object = Recipe.WebView.new()
var _body_layer: WebLayer = null
var _glow_layer: WebLayer = null
var _last_rescue_phase := ""
var _rescue_burst_start_frame := -1
var _rescue_burst_pos := Vector2.ZERO
var _sprites: Array[Sprite2D] = []
var _materials: Array[ShaderMaterial] = []
var _built := false
var _active_count := 0
var _overflow_count := 0
var _warped_count := 0
var _warp_removed_fixture := false
var _last_clip_min_px := Vector2.ZERO
var _last_clip_max_px := Vector2.ZERO


static func prewarm_assets(texture_prepared: bool = false, prepared_texture: Texture2D = null) -> void:
	if _prewarmed:
		return
	_web_texture = prepared_texture if texture_prepared else ProjectResourceLoader.load_imported_texture(
		WEB_TEXTURE_PATH,
		"Arachne web v2 texture missing",
		"Arachne web v2 texture load failed"
	)
	_web_shader = Shader.new()
	_web_shader.code = WEB_SHADER
	_add_material = CanvasItemMaterial.new()
	_add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	Recipe.prewarm_textures()
	_prewarmed = true


func prewarm_node_pipeline() -> void:
	prewarm_assets()
	_build_pool()
	set_active(false)


# 즉시 그리기 폴백이 덩이·쐐기에 쓰는 승인 그물 텍스처(프리웜 전이면 null).
static func peek_web_texture() -> Texture2D:
	return _web_texture


static func reset_assets_for_test() -> void:
	_web_texture = null
	_web_shader = null
	_add_material = null
	_prewarmed = false


static func build_warp_model(
	trap_center: Vector2,
	trap_radius: float,
	player_rect: Rect2,
	remove_warp_fixture: bool = false
) -> Dictionary:
	var trap_rect := Rect2(
		trap_center - Vector2.ONE * trap_radius,
		Vector2.ONE * trap_radius * 2.0
	)
	var intersects := trap_radius > 0.0 and player_rect.has_area() and player_rect.intersects(trap_rect)
	if not intersects or remove_warp_fixture:
		return {
			"active": false,
			"center_uv": Vector2(0.5, 0.5),
			"direction_uv": Vector2.UP,
			"radius_uv": 0.20,
			"strength_uv": 0.0,
		}
	var contact := Vector2(
		clampf(trap_center.x, player_rect.position.x, player_rect.end.x),
		clampf(trap_center.y, player_rect.position.y, player_rect.end.y)
	)
	var direction := player_rect.get_center() - trap_center
	if direction.length_squared() <= 0.0001:
		direction = Vector2.UP
	else:
		direction = direction.normalized()
	var texture_world_span := trap_radius * 2.0 / WEB_ALPHA_LONG_DIAMETER_RATIO
	var center_uv := Vector2(0.5, 0.5) + (contact - trap_center) / maxf(1.0, texture_world_span)
	return {
		"active": true,
		"center_uv": center_uv.clamp(Vector2(0.08, 0.08), Vector2(0.92, 0.92)),
		"direction_uv": direction,
		"radius_uv": 0.22,
		"strength_uv": 0.070,
	}


static func resolve_fallback_rotation(trap_center: Vector2) -> float:
	# Stable presentation-only hash. This never consumes the authoritative RNG.
	var unit := fposmod(sin(trap_center.x * 12.9898 + trap_center.y * 78.233 + 22043.0) * 43758.5453, 1.0)
	return lerpf(-PI, PI, unit)


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 6
	_build_pool()
	set_active(false)


func sync_state(context: Dictionary, traps: Array, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if not _built or _web_texture == null:
		set_active(false)
		return
	var render_scale := maxf(0.001, float(context.get("render_scale", 1.0)))
	var game_offset := _as_vector2(context.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	var scaled_game_size := Vector2(float(context.get("width", PLAYFIELD_SIZE.x)), float(context.get("height", PLAYFIELD_SIZE.y))) * render_scale
	_clip.configure(game_offset, scaled_game_size)
	_apply_framebuffer_clip(Rect2(game_offset, scaled_game_size))
	var player_pos := _as_vector2(context.get("player_pos", Vector2.ZERO), Vector2.ZERO)
	var player_size := _as_vector2(
		context.get("player_paddle_size", Vector2(155.0, 50.0)),
		Vector2(155.0, 50.0)
	)
	var player_rect := Rect2(player_pos, player_size)
	var physics_frame := Engine.get_physics_frames()
	# 그림책 겹 상태: 지난 프레임 실공묶기 단계를 기억하고 비운다(이번 프레임은 렌더러가 set_rescue 로 다시 채운다).
	_last_rescue_phase = str(_view.rescue_phase)
	_view.rescue_phase = ""
	_remember_traps(traps, physics_frame)
	_active_count = mini(traps.size(), _sprites.size())
	_overflow_count = maxi(0, traps.size() - _sprites.size())
	_warped_count = 0
	for index in range(_sprites.size()):
		var sprite := _sprites[index]
		if index >= _active_count:
			sprite.visible = false
			continue
		var value: Variant = traps[index]
		if not (value is Dictionary):
			sprite.visible = false
			continue
		var trap: Dictionary = value
		var trap_center := _as_vector2(trap.get("pos", Vector2.ZERO), Vector2.ZERO)
		var full_radius := maxf(0.0, float(trap.get("radius", 50.0)))
		var info: Dictionary = _view.trap_info.get(trap_center, {})
		# 착지 펼침: 탄성 있게 살짝 넘쳤다 자리 잡는다(펼쳐지는 0.2 s 가 끝나면 판정이 켜지는 것은 그대로).
		var settled_age := maxf(0.0, Recipe.trap_age(trap, info) - WEB_EXPAND_SEC)
		var visible_radius := full_radius * Recipe.open_scale(float(trap.get("expand", 0.0)), settled_age)
		if visible_radius <= 0.05:
			sprite.visible = false
			continue
		var canvas_span := visible_radius * 2.0 / WEB_ALPHA_LONG_DIAMETER_RATIO
		sprite.position = (trap_center + shake_offset) * render_scale
		sprite.scale = Vector2.ONE * (canvas_span * render_scale / float(WEB_TEXTURE_SIZE.x))
		sprite.rotation = float(trap.get("visual_rotation", resolve_fallback_rotation(trap_center)))
		var material := _materials[index]
		var warp := build_warp_model(trap_center, full_radius, player_rect, _warp_removed_fixture)
		material.set_shader_parameter("warp_center_uv", warp.get("center_uv", Vector2(0.5, 0.5)))
		material.set_shader_parameter("warp_direction_uv", warp.get("direction_uv", Vector2.UP))
		material.set_shader_parameter("warp_radius_uv", float(warp.get("radius_uv", 0.20)))
		material.set_shader_parameter("warp_strength_uv", float(warp.get("strength_uv", 0.0)))
		material.set_shader_parameter("web_tint", _resolve_tint(trap))
		var warped := bool(warp.get("active", false))
		if warped:
			_warped_count += 1
		if not info.is_empty():
			info["warped"] = warped
		sprite.visible = true
	_sync_layers(context, traps, shake_offset, render_scale, physics_frame)
	visible = _active_count > 0 or not bool(_view.is_empty())


# 실공묶기 단계별 그리기(렌더러의 단계 함수가 sync_state 뒤 같은 프레임에 부른다). 좌표는 게임 좌표, 셰이크 제외.
func set_rescue(phase: String, progress: float, boss_anchor: Vector2, ball: Vector2) -> void:
	_view.rescue_phase = phase
	_view.rescue_progress = clampf(progress, 0.0, 1.0)
	_view.boss_anchor = boss_anchor
	_view.rescue_ball = ball
	if phase == "strike" and _last_rescue_phase != "strike":
		# 내리치기: 고치가 터진 실 조각은 실공묶기가 끝난 뒤에도 물리 시계로 0.5 s 흩어진다.
		_rescue_burst_start_frame = Engine.get_physics_frames()
		_rescue_burst_pos = ball
		_view.rescue_burst_pos = ball
		_view.rescue_burst_age = 0.0
	if phase != "":
		visible = true
	_redraw_layers()


func set_active(active: bool) -> void:
	visible = active
	if active:
		return
	_active_count = 0
	_overflow_count = 0
	_warped_count = 0
	for sprite in _sprites:
		sprite.visible = false
	_view.projectiles.clear()
	_view.traps = []
	_view.bursts = []
	_view.trap_info.clear()
	_view.rescue_phase = ""
	_view.rescue_burst_age = -1.0
	_last_rescue_phase = ""
	_rescue_burst_start_frame = -1
	_redraw_layers()


func _sync_layers(context: Dictionary, traps: Array, shake_offset: Vector2, render_scale: float, physics_frame: int) -> void:
	_view.projectiles.clear()
	var projectile: Variant = context.get("arachne_web_trap_projectile", {})
	if projectile is Dictionary and not (projectile as Dictionary).is_empty():
		_view.projectiles.append(projectile)
	var rage_projectiles: Variant = context.get("arachne_rage_projectiles", [])
	if rage_projectiles is Array:
		for value in rage_projectiles:
			if value is Dictionary:
				_view.projectiles.append(value)
	_view.traps = traps
	var bursts: Variant = context.get("arachne_web_break_bursts", [])
	_view.bursts = bursts if bursts is Array else []
	_view.web_texture = _web_texture
	_view.quality = BattleRenderQuality.effect_scale()
	_view.offset = Vector2.ZERO
	if _rescue_burst_start_frame >= 0:
		var age := float(physics_frame - _rescue_burst_start_frame) / maxf(1.0, float(Engine.physics_ticks_per_second))
		if age > Recipe.RESCUE_BURST_SEC:
			_rescue_burst_start_frame = -1
			_view.rescue_burst_age = -1.0
		else:
			_view.rescue_burst_pos = _rescue_burst_pos
			_view.rescue_burst_age = age
	for layer in [_body_layer, _glow_layer]:
		if layer == null:
			continue
		var web_layer: WebLayer = layer
		web_layer.position = shake_offset * render_scale
		web_layer.scale = Vector2(render_scale, render_scale)
	_redraw_layers()


# 덫 중심별로 그물 방향·반지름·변형·착지 시각(phase)을 기억한다. 덫이 끊겨 사라진 뒤에도 잠시 남겨 끊김 쐐기가 이어받는다.
func _remember_traps(traps: Array, physics_frame: int) -> void:
	for value in traps:
		if not (value is Dictionary):
			continue
		var trap: Dictionary = value
		var center := _as_vector2(trap.get("pos", Vector2.ZERO), Vector2.ZERO)
		var info: Dictionary = _view.trap_info.get(center, {})
		if info.is_empty():
			info = {
				"rotation": float(trap.get("visual_rotation", resolve_fallback_rotation(center))),
				"radius": float(trap.get("radius", 50.0)),
				"golden": bool(trap.get("golden", false)),
				"rage": bool(trap.get("rage", false)),
				"phase0": float(trap.get("phase", 0.0)),
				"warped": false,
			}
			_view.trap_info[center] = info
		info["seen_frame"] = physics_frame
	var keep_frames := int(maxf(1.0, float(Engine.physics_ticks_per_second)) * (Recipe.BURST_SEC + 0.2))
	for key in _view.trap_info.keys():
		var info: Dictionary = _view.trap_info[key]
		if physics_frame - int(info.get("seen_frame", physics_frame)) > keep_frames:
			_view.trap_info.erase(key)


func _redraw_layers() -> void:
	for layer in [_body_layer, _glow_layer]:
		if layer == null:
			continue
		var web_layer: WebLayer = layer
		web_layer.recipe = _recipe
		web_layer.view = _view
		web_layer.queue_redraw()


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	if free_self:
		queue_free()


func get_debug_status() -> Dictionary:
	return {
		"prewarmed": _prewarmed,
		"texture_ready": _web_texture != null,
		"texture_size": _web_texture.get_size() if _web_texture != null else Vector2.ZERO,
		"approved_sha256": WEB_TEXTURE_SHA256,
		"alpha_bbox_size": WEB_ALPHA_BBOX_SIZE,
		"pool_size": _sprites.size(),
		"active_count": _active_count,
		"overflow_count": _overflow_count,
		"warped_count": _warped_count,
		"blend_mode": "add",
		"sprite_owner": "Sprite2D",
		"control_clip_active": _clip != null and _clip.clip_contents,
		"fragment_clip_min_px": _last_clip_min_px,
		"fragment_clip_max_px": _last_clip_max_px,
		"warp_removal_fixture": _warp_removed_fixture,
		"layers_built": _body_layer != null and _glow_layer != null,
		"glow_layer_add": _glow_layer != null and _glow_layer.material == _add_material and _add_material != null,
		"body_drawn": _body_layer.last_drawn if _body_layer != null else 0,
		"glow_drawn": _glow_layer.last_drawn if _glow_layer != null else 0,
		"projectile_count": _view.projectiles.size(),
		"burst_count": (_view.bursts as Array).size(),
		"trap_info_count": _view.trap_info.size(),
		"rescue_phase": str(_view.rescue_phase),
		"rescue_burst_age": float(_view.rescue_burst_age),
		"web_tint": _resolve_tint({}),
	}


func get_view() -> Object:
	return _view


func _build_pool() -> void:
	if _built:
		return
	_warp_removed_fixture = OS.has_environment(WARP_REMOVAL_FIXTURE_ENV)
	_clip = WebPlayfieldClip.new()
	_clip.name = "ArachneWebPlayfieldClip"
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.clip_contents = true
	add_child(_clip)
	# 그리는 순서 = 자식 순서: 혼합 겹 → 그물 Sprite2D 풀 → 가산 겹.
	_body_layer = _make_layer("ArachneWebBodyLayer", WebLayer.ROLE_BODY, false)
	_clip.add_child(_body_layer)
	for index in range(POOL_SIZE):
		var sprite := Sprite2D.new()
		sprite.name = "ArachneWeb%02d" % index
		sprite.centered = true
		sprite.texture = _web_texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.visible = false
		var material := ShaderMaterial.new()
		material.shader = _web_shader
		sprite.material = material
		_clip.add_child(sprite)
		_sprites.append(sprite)
		_materials.append(material)
	_glow_layer = _make_layer("ArachneWebGlowLayer", WebLayer.ROLE_GLOW, true)
	_clip.add_child(_glow_layer)
	_built = true


func _make_layer(layer_name: String, role: int, additive: bool) -> WebLayer:
	var layer := WebLayer.new()
	layer.name = layer_name
	layer.role = role
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer.recipe = _recipe
	layer.view = _view
	if additive:
		if _add_material == null:
			_add_material = CanvasItemMaterial.new()
			_add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		layer.material = _add_material
	return layer


func _apply_framebuffer_clip(canvas_rect: Rect2) -> void:
	var canvas_to_framebuffer := _canvas_to_framebuffer_transform()
	var corner_a: Vector2 = canvas_to_framebuffer * canvas_rect.position
	var corner_b: Vector2 = canvas_to_framebuffer * canvas_rect.end
	_last_clip_min_px = Vector2(minf(corner_a.x, corner_b.x), minf(corner_a.y, corner_b.y))
	_last_clip_max_px = Vector2(maxf(corner_a.x, corner_b.x), maxf(corner_a.y, corner_b.y))
	for material in _materials:
		material.set_shader_parameter("screen_clip_min_px", _last_clip_min_px)
		material.set_shader_parameter("screen_clip_max_px", _last_clip_max_px)


func _canvas_to_framebuffer_transform() -> Transform2D:
	if not is_inside_tree() or get_viewport() == null:
		return Transform2D.IDENTITY
	return get_viewport().get_final_transform() * get_canvas_transform()


# 가산 하이라이트 틴트: 승인 v2 의 은백색(DD1 "은백색 실") 그대로. 하늘색(0.72, 0.90, 1.0)은 2026-10-06 걷었다.
func _resolve_tint(trap: Dictionary) -> Color:
	if bool(trap.get("golden", false)):
		return Color(1.0, 0.84, 0.40, 0.95)
	if bool(trap.get("rage", false)):
		return Color(1.0, 0.42, 0.38, 0.92)
	return Color(0.94, 0.96, 1.0, 0.92)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback
