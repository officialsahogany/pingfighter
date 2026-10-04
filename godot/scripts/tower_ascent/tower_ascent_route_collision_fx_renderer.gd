extends RefCounted

# Collision presentation for Tower route pickups and targets.
#
# The owning flow renderer constructs this helper outside `_draw`, which
# prewarms all texture/material resources. Draw calls then consume the
# state-owned contiguous event/particle windows directly: no resource load,
# image scan, atlas slice, presentation RNG, or sparse index LOD lives here.
# 가산 합성은 재질을 들고 있는 tower_route_collision_fx_host 의 halo/piece 레이어가 draw_*_layer 로 그린다(2026-09-19).
# 이 파일은 캔버스 material 을 바꾸지 않는다(즉시 드로우 재질 교체는 명령별로 적용되지 않는다).
# 오색 영기 구슬(무지개 자석 구체, 2026-10-05)도 같은 호스트가 그린다: 구슬 몸은 구슬 셰이더 재질을 든 orb 레이어,
# 후광·터짐·플레이어 쪽 자석 기운·끌려오는 보너스의 빛과 꼬리는 셰이더 없는 가산 CanvasItemMaterial 을 든 magnet
# glow(구슬 아래)/spark(구슬 위) 레이어가 draw_magnet_halo_layer/draw_magnet_piece_layer 로 그린다. 충돌 셰이더는
# rgb 에 알파를 미리 곱해 가산이 알파를 한 번 더 곱하므로(GRT-065) 부드러운 후광이 30% 반경에서 2.5% 로 사라진다.
# 4점 사각은 재사용 정점·색 배열과 draw_primitive 로 낸다(GRT-066: draw_polygon 은 호출마다 삼각분할한다).

const ImpactFlareTextureCache := preload(
	"res://scripts/effects/impact_flare_texture_cache.gd"
)
const COLLISION_FX_SHADER: Shader = preload(
	"res://shaders/playfield/tower_route_collision_fx.gdshader"
)
const MAGNET_ORB_SHADER: Shader = preload(
	"res://shaders/playfield/tower_route_magnet_orb.gdshader"
)
const TowerAscentRouteMagnetState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_magnet_state.gd"
)

const KIND_GOLD := "gold"
const KIND_MUHON := "muhon"

const GOLD_AURA := Color("ffd65c")
const GOLD_BODY := Color("f3a92e")
const GOLD_CORE := Color("fff6cb")
const MUHON_AURA := Color("ff9e38")
const MUHON_BODY := Color("ea1730")
const MUHON_CORE := Color("fff0b3")
const ARRIVAL_AURA := Color("ffd96a")
const ARRIVAL_BODY := Color("ffae32")
const ARRIVAL_CORE := Color("fff9dc")
const ARRIVAL_ENRAGED_AURA := Color("ff6f93")
const ARRIVAL_ENRAGED_BODY := Color("ff3f65")

const ARRIVAL_GLINT_COUNT := 8
const PICKUP_GLINT_COUNT := 3

# 구슬 셰이더의 SPHERE_RADIUS 와 락스텝: 사각 반폭 × 이 값 = 구슬 몸 반지름.
const MAGNET_ORB_SHADER_SPHERE_RADIUS := 0.56
const MAGNET_ORB_SHADER_CLOCK_PERIOD_SEC := 64.0
# 셰이더 PALETTE 와 같은 색동(적·주황·황·녹·청·자·분홍). 가산 빛도 같은 색으로 돈다.
const MAGNET_PALETTE: Array[Color] = [
	Color(0.93, 0.31, 0.30),
	Color(0.98, 0.58, 0.22),
	Color(0.98, 0.86, 0.32),
	Color(0.42, 0.82, 0.43),
	Color(0.28, 0.70, 0.93),
	Color(0.58, 0.41, 0.93),
	Color(0.95, 0.46, 0.73),
]
const MAGNET_ORB_BOB_PX := 2.0
const MAGNET_ORB_SPARK_COUNT := 4
const MAGNET_BURST_BEAD_COUNT := 18
const MAGNET_BURST_SPARK_COUNT := 16
const MAGNET_FIELD_MOTE_COUNT := 14
const MAGNET_FLIGHT_MOTE_COUNT := 3
const MAGNET_FIELD_SIZE := Vector2(210.0, 170.0)
# 끌려오는 보너스 수가 많으면 꼬리 표본을 줄여 한 프레임 사각 수를 묶는다(빛 몸통은 항상 그린다).
const MAGNET_TRAIL_QUAD_BUDGET := 320
const MAGNET_TRAIL_MIN_SAMPLES := 2

static var _glow_texture: Texture2D = null
static var _burst_texture: Texture2D = null
static var _sparkle_texture: Texture2D = null
static var _halo_material: ShaderMaterial = null
static var _piece_material: ShaderMaterial = null
static var _orb_material: ShaderMaterial = null
static var _magnet_light_material: CanvasItemMaterial = null
static var _prewarmed := false

var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _quad_uvs := PackedVector2Array([
	Vector2(0.0, 0.0),
	Vector2(1.0, 0.0),
	Vector2(1.0, 1.0),
	Vector2(0.0, 1.0),
])
var _magnet_quad_count := 0
var _magnet_debug := {
	"halo_quads": 0,
	"piece_quads": 0,
	"orb_quads": 0,
	"fallback_draws": 0,
	"trail_samples_drawn": 0,
}

var _fallback_shard_polygons: Array[PackedVector2Array] = [
	PackedVector2Array([
		Vector2(-0.78, -0.34),
		Vector2(0.92, -0.12),
		Vector2(0.36, 0.54),
		Vector2(-0.62, 0.38),
	]),
	PackedVector2Array([
		Vector2(-0.54, -0.62),
		Vector2(0.82, -0.24),
		Vector2(0.46, 0.64),
		Vector2(-0.72, 0.30),
	]),
]
var _fallback_arrival_piece := PackedVector2Array([
	Vector2(-0.16, -0.52),
	Vector2(1.0, 0.0),
	Vector2(-0.16, 0.52),
	Vector2(-0.42, 0.0),
])
var _last_debug_snapshot := {
	"path": "idle",
	"event_count": 0,
	"particle_count": 0,
	"sparkle_count": 0,
	"textured_draw_count": 0,
	"fallback_draw_count": 0,
	"material_restored": true,
}


func _init() -> void:
	prewarm_assets()


static func prewarm_assets() -> void:
	if _prewarmed:
		return
	ImpactFlareTextureCache.prewarm()
	_glow_texture = ImpactFlareTextureCache.get_glow_texture()
	_burst_texture = ImpactFlareTextureCache.get_burst_texture()
	_sparkle_texture = ImpactFlareTextureCache.get_sparkle_texture()
	_halo_material = _build_material(1.08, 0.72, 0.16)
	_piece_material = _build_material(1.42, 0.88, 0.38)
	_orb_material = ShaderMaterial.new()
	_orb_material.shader = MAGNET_ORB_SHADER
	_magnet_light_material = CanvasItemMaterial.new()
	_magnet_light_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_prewarmed = (
		_glow_texture != null
		and _burst_texture != null
		and _sparkle_texture != null
		and _halo_material != null
		and _piece_material != null
		and _orb_material != null
		and _magnet_light_material != null
	)


func prewarm() -> void:
	prewarm_assets()


func is_pipeline_ready() -> bool:
	return (
		_prewarmed
		and _glow_texture != null
		and _burst_texture != null
		and _sparkle_texture != null
		and _halo_material != null
		and _piece_material != null
	)


func draw_pickup_events(canvas: Object, event_models: Array) -> int:
	if canvas == null or event_models.is_empty():
		return 0
	_reset_draw_debug("pickup")
	if canvas is CanvasItem and is_pipeline_ready():
		return _draw_pickup_events_textured(canvas as CanvasItem, event_models)
	return _draw_pickup_events_fallback(canvas, event_models)


func draw_arrival_flash(canvas: Object, model: Dictionary) -> int:
	if canvas == null or model.is_empty() or not bool(model.get("active", false)):
		return 0
	_reset_draw_debug("arrival")
	if canvas is CanvasItem and is_pipeline_ready():
		_draw_arrival_flash_textured(canvas as CanvasItem, model)
	else:
		_draw_arrival_flash_fallback(canvas, model)
	_last_debug_snapshot["event_count"] = int(model.get("effect_count", 1))
	return int(model.get("effect_count", 1))


func get_debug_snapshot() -> Dictionary:
	return _last_debug_snapshot.duplicate()


static func get_prewarm_debug_snapshot() -> Dictionary:
	return {
		"prewarmed": _prewarmed,
		"glow_texture_ready": _glow_texture != null,
		"burst_texture_ready": _burst_texture != null,
		"sparkle_texture_ready": _sparkle_texture != null,
		"halo_shader_ready": _halo_material != null,
		"piece_shader_ready": _piece_material != null,
		"orb_shader_ready": _orb_material != null,
		"magnet_light_material_ready": _magnet_light_material != null,
	}


static func _build_material(
	energy_gain: float,
	alpha_power: float,
	white_core: float
) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = COLLISION_FX_SHADER
	material.set_shader_parameter("energy_gain", energy_gain)
	material.set_shader_parameter("alpha_power", alpha_power)
	material.set_shader_parameter("white_core", white_core)
	return material


# 코덱스 리뷰 관찰(67b98d41e → 2026-09-19 수정): 즉시 드로우 캔버스의 material 을 _draw 안에서 바꿨다 되돌리는 방식은
# 명령별로 적용되지 않는다(마지막 재질로 전부 렌더 — 솟구침 P2 에서 Vulkan 픽셀 차 0 실측). 그래서 halo/piece 는 각자
# 재질을 "들고 있는" 레이어(tower_route_collision_fx_host)가 draw_*_layer 로 그리고, 여기서는 재질을 절대 바꾸지 않는다.
# 캔버스가 노드가 아닌 씰·폴백·프리웜 경로는 같은 두 부분을 한 캔버스에 순서대로 그린다(재질 없음 — 종전 실효 동작과 같다).
func _draw_pickup_events_textured(canvas: CanvasItem, event_models: Array) -> int:
	_last_debug_snapshot["path"] = "textured"
	draw_pickup_halo_layer(canvas, event_models)
	return draw_pickup_piece_layer(canvas, event_models)


static func peek_halo_material() -> ShaderMaterial:
	return _halo_material


static func peek_piece_material() -> ShaderMaterial:
	return _piece_material


static func peek_orb_material() -> ShaderMaterial:
	return _orb_material


static func peek_magnet_light_material() -> CanvasItemMaterial:
	return _magnet_light_material


# 셰이더 PALETTE 와 같은 색동 순환(hue 0..1).
static func saekdong_color(hue: float) -> Color:
	var scaled := fposmod(hue, 1.0) * 7.0
	var index := floori(scaled) % 7
	var blend := smoothstep(0.0, 1.0, scaled - floorf(scaled))
	return MAGNET_PALETTE[index].lerp(MAGNET_PALETTE[(index + 1) % 7], blend)


# 구슬 아래 가산 빛 레이어(magnet glow, 셰이더 없는 가산 CanvasItemMaterial = 알파 한 번): 구슬 후광·은은한 빛살,
# 터짐의 부푸는 빛과 퍼지는 오색 빛구슬 고리, 플레이어 쪽 자석 기운, 끌려오는 보너스를 감싸는 빛과 오색 꼬리.
# 반환 = 낸 사각 수.
func draw_magnet_halo_layer(canvas: CanvasItem, model: Dictionary) -> int:
	_magnet_quad_count = 0
	if canvas == null or model.is_empty() or not bool(model.get("active", false)) or _glow_texture == null:
		_magnet_debug["halo_quads"] = 0
		return 0
	var clock := float(model.get("clock_sec", 0.0))
	if bool(model.get("orb_visible", false)):
		var orb_center := _magnet_orb_center(model)
		var orb_radius := float(model.get("orb_radius", 24.0))
		var orb_hue := float(model.get("orb_hue", 0.0))
		var breath := 0.88 + 0.12 * sin(clock * 2.1)
		_draw_magnet_quad(canvas, _glow_texture, orb_center, Vector2.ONE * orb_radius * 6.8 * breath, 0.0, Color(saekdong_color(orb_hue + clock * 0.05), 0.62))
		_draw_magnet_quad(canvas, _glow_texture, orb_center, Vector2.ONE * orb_radius * 3.8, 0.0, Color(saekdong_color(orb_hue + 0.33 + clock * 0.05), 0.72))
		_draw_magnet_quad(canvas, _burst_texture, orb_center, Vector2.ONE * orb_radius * 4.4, clock * 0.35, Color(saekdong_color(orb_hue + 0.66 + clock * 0.04), 0.34))
	if bool(model.get("burst_active", false)):
		var progress := clampf(float(model.get("burst_progress", 1.0)), 0.0, 1.0)
		var burst_center := _vector2_or(model.get("burst_position", Vector2.ZERO), Vector2.ZERO)
		var burst_radius := float(model.get("burst_radius", 24.0))
		var spread := 1.0 - pow(1.0 - progress, 3.0)
		var fade := pow(1.0 - progress, 1.4)
		_draw_magnet_quad(canvas, _glow_texture, burst_center, Vector2.ONE * burst_radius * lerpf(3.0, 10.5, spread), 0.0, Color(1.0, 0.96, 0.88, 0.80 * fade))
		var ring_radius := burst_radius * lerpf(1.2, 8.0, spread)
		for bead_index in range(MAGNET_BURST_BEAD_COUNT):
			var bead_unit := float(bead_index) / float(MAGNET_BURST_BEAD_COUNT)
			var bead_center := burst_center + Vector2.from_angle(TAU * bead_unit + clock * 0.4) * ring_radius
			_draw_magnet_quad(canvas, _glow_texture, bead_center, Vector2.ONE * lerpf(44.0, 24.0, spread), 0.0, Color(saekdong_color(bead_unit + clock * 0.1), 0.78 * fade))
	var field := float(model.get("field_strength", 0.0))
	if field > 0.0:
		var anchor := _vector2_or(model.get("anchor", Vector2.ZERO), Vector2.ZERO)
		var pulse := float(model.get("arrival_pulse", 0.0))
		_draw_magnet_quad(canvas, _glow_texture, anchor, MAGNET_FIELD_SIZE * (1.0 + 0.10 * pulse), 0.0, Color(saekdong_color(clock * 0.11), (0.20 + 0.22 * pulse) * field))
		_draw_magnet_quad(canvas, _burst_texture, anchor, Vector2.ONE * 176.0, -clock * 1.4, Color(saekdong_color(clock * 0.11 + 0.4), 0.38 * field))
		_draw_magnet_quad(canvas, _burst_texture, anchor, Vector2.ONE * 132.0, clock * 0.9, Color(saekdong_color(clock * 0.11 + 0.7), 0.24 * field))
		_draw_magnet_quad(canvas, _glow_texture, anchor, Vector2.ONE * 96.0 * (1.0 + 0.25 * pulse), 0.0, Color(1.0, 0.97, 0.90, (0.10 + 0.38 * pulse) * field))
	var flights: Array = model.get("flights", [])
	var live_flights := maxi(0, int(model.get("flight_count", 0)) - int(model.get("arrived_count", 0)))
	var trail_samples := clampi(
		int(float(MAGNET_TRAIL_QUAD_BUDGET) / float(maxi(1, live_flights))),
		MAGNET_TRAIL_MIN_SAMPLES,
		TowerAscentRouteMagnetState.TRAIL_SAMPLES
	)
	_magnet_debug["trail_samples_drawn"] = trail_samples
	var catch_pulse := float(model.get("catch_pulse", 0.0))
	for flight_variant in flights:
		var flight: Dictionary = flight_variant
		var state := int(flight.get("state", TowerAscentRouteMagnetState.STATE_WAITING))
		if state == TowerAscentRouteMagnetState.STATE_ARRIVED:
			continue
		var position: Vector2 = flight["position"]
		var glow := float(flight.get("glow", 0.0))
		var hue := float(flight.get("hue", 0.0)) + clock * 0.35
		var radius := float(flight.get("draw_radius", 18.0)) * float(flight.get("scale", 1.0))
		if catch_pulse > 0.0:
			# 붙잡히는 순간 모두 함께 번쩍인다.
			_draw_magnet_quad(canvas, _glow_texture, position, Vector2.ONE * radius * 4.8, 0.0, Color(saekdong_color(hue), 0.55 * catch_pulse))
		# 아이콘 색을 덮지 않을 만큼 옅은 오색 기운(아이콘 위 가산이라 강하면 금화가 하얗게 바랜다).
		_draw_magnet_quad(canvas, _glow_texture, position, Vector2.ONE * radius * 3.4, 0.0, Color(saekdong_color(hue), 0.24 * glow))
		if state != TowerAscentRouteMagnetState.STATE_FLYING:
			continue
		# 오색 꼬리: 같은 비행 식의 과거 위치. 머리 아이콘과 겹치는 앞쪽 표본은 건너뛴다.
		var trail: Array = flight["trail"]
		var trail_count := mini(int(flight.get("trail_count", 0)), trail_samples)
		var head_clearance := radius * radius * 0.8
		for sample_index in range(trail_count):
			var sample: Vector2 = trail[sample_index]
			if sample.distance_squared_to(position) < head_clearance:
				continue
			var tail := 1.0 - float(sample_index + 1) / float(trail_count + 1)
			_draw_magnet_quad(canvas, _glow_texture, sample, Vector2.ONE * radius * (0.6 + 1.9 * tail), 0.0, Color(saekdong_color(hue - float(sample_index) * 0.08), 0.62 * tail))
	_magnet_debug["halo_quads"] = _magnet_quad_count
	return _magnet_quad_count


# 구슬 위 가산 빛 레이어(magnet spark, 같은 가산 재질): 구슬 둘레를 도는 별빛, 터짐의 오색 빛살·흰 섬광·흩어지는
# 별빛, 플레이어로 빨려드는 빛알, 끌려오는 보너스 머리의 반짝임. 반환 = 낸 사각 수.
func draw_magnet_piece_layer(canvas: CanvasItem, model: Dictionary) -> int:
	_magnet_quad_count = 0
	if canvas == null or model.is_empty() or not bool(model.get("active", false)) or _sparkle_texture == null:
		_magnet_debug["piece_quads"] = 0
		return 0
	var clock := float(model.get("clock_sec", 0.0))
	if bool(model.get("orb_visible", false)):
		var orb_center := _magnet_orb_center(model)
		var orb_radius := float(model.get("orb_radius", 24.0))
		var orb_hue := float(model.get("orb_hue", 0.0))
		for spark_index in range(MAGNET_ORB_SPARK_COUNT):
			var orbit_angle := clock * 1.3 + TAU * float(spark_index) / float(MAGNET_ORB_SPARK_COUNT)
			var orbit := Vector2(cos(orbit_angle), sin(orbit_angle) * 0.55) * orb_radius * 1.75
			var twinkle := 0.55 + 0.45 * sin(clock * 7.0 + float(spark_index) * 1.9)
			_draw_magnet_quad(canvas, _sparkle_texture, orb_center + orbit, Vector2.ONE * orb_radius * 0.78 * twinkle, orbit_angle, Color(saekdong_color(orb_hue + float(spark_index) * 0.25 + clock * 0.1), 0.95 * twinkle))
	if bool(model.get("burst_active", false)):
		var progress := clampf(float(model.get("burst_progress", 1.0)), 0.0, 1.0)
		var burst_center := _vector2_or(model.get("burst_position", Vector2.ZERO), Vector2.ZERO)
		var burst_radius := float(model.get("burst_radius", 24.0))
		var spread := 1.0 - pow(1.0 - progress, 3.0)
		var fade := pow(1.0 - progress, 1.4)
		_draw_magnet_quad(canvas, _burst_texture, burst_center, Vector2.ONE * burst_radius * lerpf(3.0, 9.0, spread), clock * 0.9 + progress * 1.2, Color(saekdong_color(clock * 0.2), 0.90 * fade))
		_draw_magnet_quad(canvas, _burst_texture, burst_center, Vector2.ONE * burst_radius * lerpf(2.4, 6.8, spread), -(clock * 0.7 + progress), Color(saekdong_color(clock * 0.2 + 0.5), 0.76 * fade))
		_draw_magnet_quad(canvas, _sparkle_texture, burst_center, Vector2.ONE * burst_radius * lerpf(2.6, 1.0, progress), progress * 2.0, Color(1.0, 0.98, 0.92, fade))
		for spark_index in range(MAGNET_BURST_SPARK_COUNT):
			var spark_unit := float(spark_index) / float(MAGNET_BURST_SPARK_COUNT)
			var spark_angle := TAU * spark_unit + 0.37 * sin(float(spark_index) * 12.9898)
			var reach := 4.5 + 2.5 * fposmod(float(spark_index) * 0.618034, 1.0)
			var spark_center := burst_center + Vector2.from_angle(spark_angle) * burst_radius * (1.2 + reach * spread)
			_draw_magnet_quad(canvas, _sparkle_texture, spark_center, Vector2.ONE * burst_radius * 0.72 * (1.0 - 0.5 * progress), spark_angle + progress * 3.0, Color(saekdong_color(spark_unit + clock * 0.1), fade))
	var field := float(model.get("field_strength", 0.0))
	if field > 0.0:
		var anchor := _vector2_or(model.get("anchor", Vector2.ZERO), Vector2.ZERO)
		for mote_index in range(MAGNET_FIELD_MOTE_COUNT):
			var mote_unit := float(mote_index) / float(MAGNET_FIELD_MOTE_COUNT)
			var cycle := fposmod(clock * 0.85 + mote_unit, 1.0)
			var spiral_angle := TAU * mote_unit + clock * 2.6 + cycle * 3.4
			var mote_radius := lerpf(118.0, 6.0, cycle * cycle)
			var mote_center := anchor + Vector2(cos(spiral_angle), sin(spiral_angle) * 0.62) * mote_radius
			_draw_magnet_quad(canvas, _sparkle_texture, mote_center, Vector2.ONE * 18.0 * (1.0 - 0.45 * cycle), spiral_angle, Color(saekdong_color(mote_unit + clock * 0.15), field * sin(PI * cycle)))
	var flights: Array = model.get("flights", [])
	for flight_variant in flights:
		var flight: Dictionary = flight_variant
		if int(flight.get("state", TowerAscentRouteMagnetState.STATE_WAITING)) == TowerAscentRouteMagnetState.STATE_ARRIVED:
			continue
		var head_position: Vector2 = flight["position"]
		var glow := float(flight.get("glow", 0.0))
		var radius := float(flight.get("draw_radius", 18.0)) * float(flight.get("scale", 1.0))
		var phase := float(flight.get("phase", 0.0))
		var hue := float(flight.get("hue", 0.0)) + clock * 0.35
		# 끌려오는 보너스 둘레를 도는 오색 빛알: 자석에 붙잡혔다는 표시(아이콘은 덮지 않는다).
		for mote_index in range(MAGNET_FLIGHT_MOTE_COUNT):
			var mote_unit := float(mote_index) / float(MAGNET_FLIGHT_MOTE_COUNT)
			var orbit_angle := clock * 4.2 + phase + TAU * mote_unit
			var orbit := Vector2(cos(orbit_angle), sin(orbit_angle) * 0.7) * radius * 1.4
			var twinkle := 0.6 + 0.4 * sin(clock * 9.0 + float(mote_index) * 2.1 + phase)
			_draw_magnet_quad(canvas, _sparkle_texture, head_position + orbit, Vector2.ONE * radius * 0.66 * twinkle, orbit_angle, Color(saekdong_color(hue + mote_unit), 0.92 * glow * twinkle))
	_magnet_debug["piece_quads"] = _magnet_quad_count
	return _magnet_quad_count


# 구슬 셰이더 재질 레이어: 떠 있는 구슬 몸, 맞은 뒤에는 같은 자리에서 부풀며 빛으로 풀리는 구슬. 반환 = 낸 사각 수.
func draw_magnet_orb_layer(canvas: CanvasItem, model: Dictionary) -> int:
	_magnet_quad_count = 0
	if canvas == null or model.is_empty() or not bool(model.get("active", false)) or _glow_texture == null:
		_magnet_debug["orb_quads"] = 0
		return 0
	var clock_phase := fposmod(float(model.get("clock_sec", 0.0)), MAGNET_ORB_SHADER_CLOCK_PERIOD_SEC) / MAGNET_ORB_SHADER_CLOCK_PERIOD_SEC
	var orb_hue := float(model.get("orb_hue", 0.0))
	if bool(model.get("orb_visible", false)):
		var orb_radius := float(model.get("orb_radius", 21.0))
		_draw_magnet_quad(canvas, _glow_texture, _magnet_orb_center(model), Vector2.ONE * orb_radius * 2.0 / MAGNET_ORB_SHADER_SPHERE_RADIUS, 0.0, Color(0.0, clock_phase, orb_hue, 1.0))
	if bool(model.get("burst_active", false)):
		var burst_radius := float(model.get("burst_radius", 21.0))
		var progress := maxf(0.004, clampf(float(model.get("burst_progress", 1.0)), 0.0, 1.0))
		_draw_magnet_quad(canvas, _glow_texture, _vector2_or(model.get("burst_position", Vector2.ZERO), Vector2.ZERO), Vector2.ONE * burst_radius * 2.0 / MAGNET_ORB_SHADER_SPHERE_RADIUS, 0.0, Color(progress, clock_phase, orb_hue, 1.0))
	_magnet_debug["orb_quads"] = _magnet_quad_count
	return _magnet_quad_count


# 호스트가 아직 없거나(지연 부착 첫 프레임) 노드가 아닌 기록 캔버스: 재질 없는 원으로 같은 모양새만 남긴다.
func draw_magnet_fallback(canvas: Object, model: Dictionary) -> int:
	if canvas == null or model.is_empty() or not bool(model.get("active", false)) or not canvas.has_method("draw_circle"):
		_magnet_debug["fallback_draws"] = 0
		return 0
	var draws := 0
	var clock := float(model.get("clock_sec", 0.0))
	if bool(model.get("orb_visible", false)):
		var orb_center := _magnet_orb_center(model)
		var orb_radius := float(model.get("orb_radius", 21.0))
		var orb_hue := float(model.get("orb_hue", 0.0))
		canvas.draw_circle(orb_center, orb_radius * 1.7, Color(saekdong_color(orb_hue + clock * 0.05), 0.20))
		canvas.draw_circle(orb_center, orb_radius, Color(saekdong_color(orb_hue + clock * 0.1), 0.94))
		canvas.draw_circle(orb_center + Vector2(-0.28, -0.30) * orb_radius, orb_radius * 0.46, Color(saekdong_color(orb_hue + 0.4 + clock * 0.1), 0.86))
		canvas.draw_circle(orb_center, orb_radius * 0.34, Color(1.0, 0.97, 0.90, 0.92))
		draws += 4
	if bool(model.get("burst_active", false)):
		var progress := clampf(float(model.get("burst_progress", 1.0)), 0.0, 1.0)
		var burst_radius := float(model.get("burst_radius", 21.0))
		canvas.draw_circle(_vector2_or(model.get("burst_position", Vector2.ZERO), Vector2.ZERO), burst_radius * lerpf(1.0, 4.0, progress), Color(saekdong_color(clock * 0.2), 0.30 * (1.0 - progress)))
		draws += 1
	var field := float(model.get("field_strength", 0.0))
	if field > 0.0:
		canvas.draw_circle(_vector2_or(model.get("anchor", Vector2.ZERO), Vector2.ZERO), 52.0, Color(saekdong_color(clock * 0.11), 0.16 * field))
		draws += 1
	for flight_variant in model.get("flights", []):
		var flight: Dictionary = flight_variant
		if int(flight.get("state", TowerAscentRouteMagnetState.STATE_WAITING)) == TowerAscentRouteMagnetState.STATE_ARRIVED:
			continue
		var flight_position: Vector2 = flight["position"]
		canvas.draw_circle(flight_position, float(flight.get("draw_radius", 18.0)) * 1.5, Color(saekdong_color(float(flight.get("hue", 0.0)) + clock * 0.35), 0.24 * float(flight.get("glow", 0.0))))
		draws += 1
	_magnet_debug["fallback_draws"] = draws
	return draws


func get_magnet_debug_snapshot() -> Dictionary:
	return _magnet_debug.duplicate()


func _magnet_orb_center(model: Dictionary) -> Vector2:
	return _vector2_or(model.get("orb_position", Vector2.ZERO), Vector2.ZERO) + Vector2(
		0.0,
		sin(float(model.get("clock_sec", 0.0)) * 2.2) * MAGNET_ORB_BOB_PX
	)


func _draw_magnet_quad(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	size: Vector2,
	rotation: float,
	color: Color
) -> void:
	if texture == null or size.x <= 0.0 or size.y <= 0.0 or color.a <= 0.002:
		return
	var half_x := Vector2(cos(rotation), sin(rotation)) * size.x * 0.5
	var half_y := Vector2(-sin(rotation), cos(rotation)) * size.y * 0.5
	_quad_points[0] = center - half_x - half_y
	_quad_points[1] = center + half_x - half_y
	_quad_points[2] = center + half_x + half_y
	_quad_points[3] = center - half_x + half_y
	_quad_colors.fill(color)
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)
	_magnet_quad_count += 1


static func _vector2_or(value: Variant, fallback: Vector2) -> Vector2:
	return value as Vector2 if value is Vector2 else fallback


# 이벤트 공통 파라미터(alpha 0 이면 빈 사전 = 건너뜀).
func _pickup_event_params(event: Dictionary) -> Dictionary:
	var progress := clampf(float(event.get("progress", 0.0)), 0.0, 1.0)
	var state_alpha := clampf(float(event.get("alpha", 1.0)), 0.0, 1.0)
	var alpha := state_alpha * _pickup_release_alpha(progress)
	if alpha <= 0.001:
		return {}
	var is_gold := str(event.get("kind", KIND_GOLD)) == KIND_GOLD
	return {
		"center": event.get("center", event.get("position", Vector2.ZERO)),
		"progress": progress,
		"alpha": alpha,
		"flare_radius": maxf(1.0, float(event.get("flare_radius", 8.0))),
		"pop_scale": maxf(0.1, float(event.get("burst_scale", _pickup_pop_scale(progress)))),
		"halo_scale": maxf(0.1, float(event.get("halo_scale", 1.0))),
		"halo_alpha": clampf(float(event.get("halo_alpha", alpha)), 0.0, 1.0),
		"aura_color": GOLD_AURA if is_gold else MUHON_AURA,
		"body_color": GOLD_BODY if is_gold else MUHON_BODY,
		"core_color": GOLD_CORE if is_gold else MUHON_CORE,
	}


# halo 부분(halo 가산 재질 레이어용): 오라·본체 글로우. 반환 = 그린 조각 수.
func draw_pickup_halo_layer(canvas: CanvasItem, event_models: Array) -> int:
	var drawn := 0
	for event_variant in event_models:
		if not event_variant is Dictionary:
			continue
		var p := _pickup_event_params(event_variant as Dictionary)
		if p.is_empty():
			continue
		var center: Vector2 = p["center"]
		var flare_radius: float = p["flare_radius"]
		_draw_textured_piece(
			canvas,
			_glow_texture,
			center,
			Vector2.ONE * flare_radius * 4.4 * float(p["halo_scale"]),
			0.0,
			Color(p["aura_color"], float(p["halo_alpha"]) * 0.20)
		)
		_draw_textured_piece(
			canvas,
			_glow_texture,
			center,
			Vector2.ONE * flare_radius * 3.05 * float(p["pop_scale"]),
			0.0,
			Color(p["body_color"], float(p["alpha"]) * 0.34)
		)
		drawn += 2
	return drawn


# piece 부분(piece 가산 재질 레이어용): 파열·핵·글린트·파편·잔별. 반환 = 그린 파편 수(기존 계약).
func draw_pickup_piece_layer(canvas: CanvasItem, event_models: Array) -> int:
	var rendered_fragments := 0
	var rendered_sparkles := 0
	var event_count := 0
	for event_variant in event_models:
		if not event_variant is Dictionary:
			continue
		var event: Dictionary = event_variant
		var p := _pickup_event_params(event)
		if p.is_empty():
			continue
		var center: Vector2 = p["center"]
		var progress: float = p["progress"]
		var alpha: float = p["alpha"]
		var flare_radius: float = p["flare_radius"]
		var pop_scale: float = p["pop_scale"]
		var body_color: Color = p["body_color"]
		var core_color: Color = p["core_color"]
		_draw_textured_piece(
			canvas,
			_burst_texture,
			center,
			Vector2.ONE * flare_radius * 2.46 * pop_scale,
			-progress * 0.78,
			Color(body_color, alpha * 0.58)
		)
		_draw_textured_piece(
			canvas,
			_sparkle_texture,
			center,
			Vector2.ONE * flare_radius * 0.94 * pop_scale,
			progress * 0.46,
			Color(core_color, alpha * 0.94)
		)
		for glint_index in range(PICKUP_GLINT_COUNT):
			var glint_angle := (
				progress * TAU * 0.68
				+ TAU * float(glint_index) / float(PICKUP_GLINT_COUNT)
				+ float(int(event.get("id", 0)) % 7) * 0.19
			)
			var glint_distance := flare_radius * (1.02 + progress * 1.28)
			var glint_position := center + Vector2.from_angle(glint_angle) * glint_distance
			_draw_textured_piece(
				canvas,
				_sparkle_texture,
				glint_position,
				Vector2.ONE * flare_radius * (0.30 + 0.12 * pop_scale),
				glint_angle,
				Color(core_color, alpha * 0.68)
			)
		event_count += 1
		var fragments_variant: Variant = event.get("fragments", null)
		if fragments_variant is Array:
			for fragment_variant in fragments_variant as Array:
				if not fragment_variant is Dictionary:
					continue
				var fragment: Dictionary = fragment_variant
				var fragment_position: Vector2 = fragment.get("position", center)
				var size := maxf(0.5, float(fragment.get("size", 3.0)))
				var rotation := float(fragment.get("rotation", 0.0))
				var shape_variant := posmod(int(fragment.get("shape_variant", 0)), 2)
				var fragment_size := (
					Vector2(size * 3.1, size * 1.45)
					if shape_variant == 0
					else Vector2(size * 2.15, size * 2.15)
				)
				_draw_textured_piece(
					canvas,
					_burst_texture if shape_variant == 0 else _sparkle_texture,
					fragment_position,
					fragment_size,
					rotation,
					Color(body_color.lerp(core_color, 0.28), alpha * 0.88)
				)
				rendered_fragments += 1
		var sparkles_variant: Variant = event.get("sparkles", null)
		if sparkles_variant is Array:
			for sparkle_variant in sparkles_variant as Array:
				if not sparkle_variant is Dictionary:
					continue
				var sparkle: Dictionary = sparkle_variant
				var sparkle_size := maxf(0.5, float(sparkle.get("size", 3.0)))
				_draw_textured_piece(
					canvas,
					_sparkle_texture,
					sparkle.get("position", center),
					Vector2.ONE * sparkle_size * 3.4,
					float(sparkle.get("twinkle_phase", 0.0)),
					Color(core_color, alpha * 0.82)
				)
				rendered_sparkles += 1
	_last_debug_snapshot["event_count"] = event_count
	_last_debug_snapshot["particle_count"] = rendered_fragments + rendered_sparkles
	_last_debug_snapshot["sparkle_count"] = rendered_sparkles
	return rendered_fragments


func _draw_arrival_flash_textured(canvas: CanvasItem, model: Dictionary) -> void:
	_last_debug_snapshot["path"] = "textured"
	draw_arrival_halo_layer(canvas, model)
	draw_arrival_piece_layer(canvas, model)


func _arrival_params(model: Dictionary) -> Dictionary:
	var target_radius := maxf(4.0, float(model.get("draw_radius", 34.0)))
	var progress := clampf(float(model.get("progress", 0.0)), 0.0, 1.0)
	var state_strength := clampf(float(model.get("strength", 0.0)), 0.0, 1.0)
	var strength := state_strength * _arrival_release_alpha(progress)
	var radius_scale := maxf(1.0, float(model.get("radius_scale", 1.0)))
	var pop_scale := _arrival_pop_scale(progress)
	var enraged := bool(model.get("enraged", false))
	return {
		"center": model.get("position", Vector2.ZERO),
		"target_radius": target_radius,
		"progress": progress,
		"strength": strength,
		"spread": _arrival_spread(progress),
		"pop_scale": pop_scale,
		"pulse_radius": target_radius * radius_scale * pop_scale,
		"aura_color": ARRIVAL_ENRAGED_AURA if enraged else ARRIVAL_AURA,
		"body_color": ARRIVAL_ENRAGED_BODY if enraged else ARRIVAL_BODY,
	}


# 도착 섬광 halo 부분(halo 가산 재질 레이어용).
func draw_arrival_halo_layer(canvas: CanvasItem, model: Dictionary) -> int:
	var p := _arrival_params(model)
	var center: Vector2 = p["center"]
	var pulse_radius: float = p["pulse_radius"]
	var strength: float = p["strength"]
	_draw_textured_piece(
		canvas,
		_glow_texture,
		center,
		Vector2.ONE * pulse_radius * 3.45,
		0.0,
		Color(p["aura_color"], strength * 0.18)
	)
	_draw_textured_piece(
		canvas,
		_glow_texture,
		center,
		Vector2.ONE * pulse_radius * 2.18,
		0.0,
		Color(p["body_color"], strength * 0.31)
	)
	return 2


# 도착 섬광 piece 부분(piece 가산 재질 레이어용): 파열·핵·글린트·상태 입자. 반환 = 그린 조각 수.
func draw_arrival_piece_layer(canvas: CanvasItem, model: Dictionary) -> int:
	var p := _arrival_params(model)
	var center: Vector2 = p["center"]
	var target_radius: float = p["target_radius"]
	var progress: float = p["progress"]
	var strength: float = p["strength"]
	var spread: float = p["spread"]
	var pop_scale: float = p["pop_scale"]
	var pulse_radius: float = p["pulse_radius"]
	var aura_color: Color = p["aura_color"]
	var body_color: Color = p["body_color"]
	_draw_textured_piece(
		canvas,
		_burst_texture,
		center,
		Vector2.ONE * pulse_radius * 2.72,
		float(model.get("ray_rotation", 0.0)),
		Color(body_color, strength * 0.72)
	)
	_draw_textured_piece(
		canvas,
		_sparkle_texture,
		center,
		Vector2.ONE * target_radius * (0.88 + pop_scale * 0.24),
		-progress * 0.64,
		Color(ARRIVAL_CORE, strength * 0.98)
	)
	var drawn := 2
	var ray_rotation := float(model.get("ray_rotation", 0.0))
	for glint_index in range(ARRIVAL_GLINT_COUNT):
		var angle := ray_rotation + TAU * float(glint_index) / float(ARRIVAL_GLINT_COUNT)
		var glint_position := (
			center
			+ Vector2.from_angle(angle) * target_radius * (1.08 + spread * 1.16)
		)
		var glint_length := target_radius * (0.48 + strength * 0.42)
		_draw_textured_piece(
			canvas,
			_sparkle_texture,
			glint_position,
			Vector2(glint_length, maxf(3.0, glint_length * 0.34)),
			angle,
			Color(aura_color, strength * 0.74)
		)
		drawn += 1
	_draw_arrival_state_particles(canvas, model, center, body_color, strength)
	return drawn + int(_last_debug_snapshot.get("particle_count", 0))


func _draw_arrival_state_particles(
	canvas: CanvasItem,
	model: Dictionary,
	center: Vector2,
	body_color: Color,
	strength: float
) -> void:
	var particles_variant: Variant = model.get("particles", null)
	if not particles_variant is Array:
		particles_variant = model.get("fragments", null)
	if not particles_variant is Array:
		return
	var rendered_particles := 0
	for particle_variant in particles_variant as Array:
		if not particle_variant is Dictionary:
			continue
		var particle: Dictionary = particle_variant
		var particle_position: Vector2 = particle.get("position", center)
		var particle_size := maxf(0.5, float(particle.get("size", 3.0)))
		var particle_rotation := float(particle.get("rotation", 0.0))
		_draw_textured_piece(
			canvas,
			_sparkle_texture,
			particle_position,
			Vector2(particle_size * 2.8, particle_size * 1.45),
			particle_rotation,
			Color(body_color.lerp(ARRIVAL_CORE, 0.42), strength * 0.86)
		)
		rendered_particles += 1
	_last_debug_snapshot["particle_count"] = rendered_particles


func _draw_pickup_events_fallback(canvas: Object, event_models: Array) -> int:
	_last_debug_snapshot["path"] = "fallback"
	var rendered_fragments := 0
	var rendered_sparkles := 0
	for event_variant in event_models:
		if not event_variant is Dictionary:
			continue
		var event: Dictionary = event_variant
		var center: Vector2 = event.get("center", event.get("position", Vector2.ZERO))
		var progress := clampf(float(event.get("progress", 0.0)), 0.0, 1.0)
		var alpha := (
			clampf(float(event.get("alpha", 1.0)), 0.0, 1.0)
			* _pickup_release_alpha(progress)
		)
		var flare_radius := maxf(1.0, float(event.get("flare_radius", 8.0)))
		var is_gold := str(event.get("kind", KIND_GOLD)) == KIND_GOLD
		var aura_color := GOLD_AURA if is_gold else MUHON_AURA
		var body_color := GOLD_BODY if is_gold else MUHON_BODY
		var core_color := GOLD_CORE if is_gold else MUHON_CORE
		if canvas.has_method("draw_circle"):
			canvas.draw_circle(center, flare_radius * 1.78, Color(aura_color, alpha * 0.16))
			canvas.draw_circle(center, flare_radius * 1.12, Color(body_color, alpha * 0.48))
			canvas.draw_circle(center, flare_radius * 0.52, Color(core_color, alpha * 0.78))
			canvas.draw_circle(center, flare_radius * 0.20, Color.WHITE * Color(1.0, 1.0, 1.0, alpha * 0.92))
			_last_debug_snapshot["fallback_draw_count"] = int(_last_debug_snapshot["fallback_draw_count"]) + 4
		var fragments_variant: Variant = event.get("fragments", null)
		if not fragments_variant is Array:
			continue
		for fragment_variant in fragments_variant as Array:
			if not fragment_variant is Dictionary:
				continue
			var fragment: Dictionary = fragment_variant
			var fragment_position: Vector2 = fragment.get("position", center)
			var size := maxf(0.5, float(fragment.get("size", 3.0)))
			var rotation := float(fragment.get("rotation", 0.0))
			var shape_variant := posmod(int(fragment.get("shape_variant", 0)), 2)
			if canvas.has_method("draw_colored_polygon"):
				canvas.draw_colored_polygon(
					_transform_points(
						_fallback_shard_polygons[shape_variant],
						fragment_position,
						rotation,
						Vector2.ONE * size
					),
					Color(body_color, alpha * 0.92)
				)
			if canvas.has_method("draw_circle"):
				canvas.draw_circle(
					fragment_position + Vector2(0.18 * size, 0.0).rotated(rotation),
					0.28 * size,
					Color(core_color, alpha * 0.88)
				)
			rendered_fragments += 1
		var sparkles_variant: Variant = event.get("sparkles", null)
		if sparkles_variant is Array:
			for sparkle_variant in sparkles_variant as Array:
				if not sparkle_variant is Dictionary:
					continue
				var sparkle: Dictionary = sparkle_variant
				if canvas.has_method("draw_circle"):
					canvas.draw_circle(
						sparkle.get("position", center),
						maxf(0.5, float(sparkle.get("size", 3.0)) * 0.52),
						Color(core_color, alpha * 0.82)
					)
					_last_debug_snapshot["fallback_draw_count"] = (
						int(_last_debug_snapshot["fallback_draw_count"]) + 1
					)
				rendered_sparkles += 1
		_last_debug_snapshot["event_count"] = int(_last_debug_snapshot["event_count"]) + 1
	_last_debug_snapshot["particle_count"] = rendered_fragments + rendered_sparkles
	_last_debug_snapshot["sparkle_count"] = rendered_sparkles
	return rendered_fragments


func _draw_arrival_flash_fallback(canvas: Object, model: Dictionary) -> void:
	_last_debug_snapshot["path"] = "fallback"
	var center: Vector2 = model.get("position", Vector2.ZERO)
	var target_radius := maxf(4.0, float(model.get("draw_radius", 34.0)))
	var progress := clampf(float(model.get("progress", 0.0)), 0.0, 1.0)
	var strength := (
		clampf(float(model.get("strength", 0.0)), 0.0, 1.0)
		* _arrival_release_alpha(progress)
	)
	var radius_scale := maxf(1.0, float(model.get("radius_scale", 1.0)))
	var pulse_radius := target_radius * radius_scale * _arrival_pop_scale(progress)
	var enraged := bool(model.get("enraged", false))
	var aura_color := ARRIVAL_ENRAGED_AURA if enraged else ARRIVAL_AURA
	var body_color := ARRIVAL_ENRAGED_BODY if enraged else ARRIVAL_BODY
	if canvas.has_method("draw_circle"):
		canvas.draw_circle(center, pulse_radius * 1.48, Color(aura_color, strength * 0.14))
		canvas.draw_circle(center, pulse_radius, Color(body_color, strength * 0.28))
		canvas.draw_circle(center, target_radius * 0.72, Color(ARRIVAL_CORE, strength * 0.48))
		canvas.draw_circle(center, target_radius * 0.22, Color(ARRIVAL_CORE, strength * 0.92))
		_last_debug_snapshot["fallback_draw_count"] = 4
	var ray_rotation := float(model.get("ray_rotation", 0.0))
	for piece_index in range(ARRIVAL_GLINT_COUNT):
		var angle := ray_rotation + TAU * float(piece_index) / float(ARRIVAL_GLINT_COUNT)
		var piece_position := (
			center
			+ Vector2.from_angle(angle) * target_radius * (1.12 + progress * 0.34)
		)
		if canvas.has_method("draw_colored_polygon"):
			canvas.draw_colored_polygon(
				_transform_points(
					_fallback_arrival_piece,
					piece_position,
					angle,
					Vector2(
						target_radius * (0.72 + strength * 0.42),
						target_radius * (0.16 + strength * 0.08)
					)
				),
				Color(aura_color, strength * 0.74)
			)
	_last_debug_snapshot["fallback_draw_count"] = int(_last_debug_snapshot["fallback_draw_count"]) + ARRIVAL_GLINT_COUNT
	var particles_variant: Variant = model.get("particles", null)
	if particles_variant is Array:
		var rendered_particles := 0
		for particle_variant in particles_variant as Array:
			if not particle_variant is Dictionary:
				continue
			var particle: Dictionary = particle_variant
			if canvas.has_method("draw_circle"):
				canvas.draw_circle(
					particle.get("position", center),
					maxf(0.5, float(particle.get("size", 3.0)) * 0.56),
					Color(ARRIVAL_CORE, strength * float(particle.get("alpha", 1.0)))
				)
				rendered_particles += 1
		_last_debug_snapshot["particle_count"] = rendered_particles
		_last_debug_snapshot["fallback_draw_count"] = (
			int(_last_debug_snapshot["fallback_draw_count"]) + rendered_particles
		)


func _draw_textured_piece(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	size: Vector2,
	rotation: float,
	modulate: Color
) -> void:
	if texture == null or size.x <= 0.0 or size.y <= 0.0 or modulate.a <= 0.0:
		return
	var half_size := size * 0.5
	var points := PackedVector2Array([
		center + Vector2(-half_size.x, -half_size.y).rotated(rotation),
		center + Vector2(half_size.x, -half_size.y).rotated(rotation),
		center + Vector2(half_size.x, half_size.y).rotated(rotation),
		center + Vector2(-half_size.x, half_size.y).rotated(rotation),
	])
	canvas.draw_polygon(
		points,
		PackedColorArray([modulate]),
		PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(1.0, 0.0),
			Vector2(1.0, 1.0),
			Vector2(0.0, 1.0),
		]),
		texture
	)
	_last_debug_snapshot["textured_draw_count"] = int(_last_debug_snapshot["textured_draw_count"]) + 1


static func _transform_points(
	points: PackedVector2Array,
	center: Vector2,
	rotation: float,
	scale: Vector2
) -> PackedVector2Array:
	var transformed := PackedVector2Array()
	transformed.resize(points.size())
	for point_index in range(points.size()):
		transformed[point_index] = center + (points[point_index] * scale).rotated(rotation)
	return transformed


static func _pickup_pop_scale(progress: float) -> float:
	var attack_elapsed := minf(clampf(progress, 0.0, 1.0), 0.20)
	return float(Tween.interpolate_value(
		0.42,
		0.58,
		attack_elapsed,
		0.20,
		Tween.TRANS_BACK,
		Tween.EASE_OUT
	))


static func _pickup_release_alpha(progress: float) -> float:
	var release_elapsed := maxf(0.0, clampf(progress, 0.0, 1.0) - 0.18)
	return clampf(float(Tween.interpolate_value(
		1.0,
		-1.0,
		release_elapsed,
		0.82,
		Tween.TRANS_CUBIC,
		Tween.EASE_IN
	)), 0.0, 1.0)


static func _arrival_pop_scale(progress: float) -> float:
	var attack_elapsed := minf(clampf(progress, 0.0, 1.0), 0.16)
	return float(Tween.interpolate_value(
		0.58,
		0.52,
		attack_elapsed,
		0.16,
		Tween.TRANS_BACK,
		Tween.EASE_OUT
	))


static func _arrival_spread(progress: float) -> float:
	return clampf(float(Tween.interpolate_value(
		0.0,
		1.0,
		clampf(progress, 0.0, 1.0),
		1.0,
		Tween.TRANS_CUBIC,
		Tween.EASE_OUT
	)), 0.0, 1.0)


static func _arrival_release_alpha(progress: float) -> float:
	var release_elapsed := maxf(0.0, clampf(progress, 0.0, 1.0) - 0.24)
	return clampf(float(Tween.interpolate_value(
		1.0,
		-1.0,
		release_elapsed,
		0.76,
		Tween.TRANS_QUAD,
		Tween.EASE_IN
	)), 0.0, 1.0)


func _reset_draw_debug(mode: String) -> void:
	_last_debug_snapshot["path"] = mode
	_last_debug_snapshot["event_count"] = 0
	_last_debug_snapshot["particle_count"] = 0
	_last_debug_snapshot["sparkle_count"] = 0
	_last_debug_snapshot["textured_draw_count"] = 0
	_last_debug_snapshot["fallback_draw_count"] = 0
	_last_debug_snapshot["material_restored"] = true
