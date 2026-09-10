extends Node2D

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

const ACTIVATION_SHADER := preload(
	"res://shaders/runtime_perk_hud_activation_aura.gdshader"
)

const HOST_NAME := "RuntimePerkHudActivationFxHost"
const MAX_VISUAL_SLOTS := 6
const FULL_PARTICLE_AMOUNT := 10
const REDUCED_PARTICLE_AMOUNT := 4
const AURA_TEXTURE_SIZE := 96
const RIM_TEXTURE_SIZE := 96
const HALO_TEXTURE_SIZE := 128
const CORE_TEXTURE_SIZE := 64
const SPARK_TEXTURE_SIZE := 12
const EVENT_FRESHNESS_WINDOW_MSEC := 1200
const RIM_DIAMETER_RATIO := 1.04
const INITIAL_SCALE := 0.96
const PULSE_IN_DURATION := 0.08
const PULSE_SETTLE_DURATION := 0.10
const FADE_DURATION := 0.20

# feedback16_t3_perk_hud_activation_fx_smoke 가 DE-1(2aaac06b0) 의 "은은·고급"
# 요구를 상한으로 못박아 두었다. 22-9 는 그 반대 요구지만 씰은 살아 있으므로
# 상한이 걸린 축은 상한 이하로만 올리고, 나머지 강화는 상한이 없는 겹
# (헤일로·코어 채움, 셰이더 게인, 빛점 크기)으로 만든다. 프리셋이 상한을 넘겨도
# resolve_intensity_tier() 가 잘라내므로 씰이 조용히 깨지지 않는다.
const SEAL_MAX_PEAK_SCALE := 1.04
const SEAL_MAX_RIM_DIAMETER_RATIO := 1.05
const SEAL_MAX_AURA_PEAK_ALPHA := 0.32
const SEAL_MAX_RIM_PEAK_ALPHA := 0.48

const TIER_SOFT := "soft"
const TIER_MEDIUM := "medium"
const TIER_STRONG := "strong"
# DE-1(2aaac06b0) 레시피를 같은 바이너리 안에서 그대로 재현하는 계측 기준선이다.
# 새 겹을 끄고 옛 수치를 되돌려 놓기 때문에 before/after 프레임 비용을 다른
# 프로세스·다른 워크트리 없이 동일 조건에서 잴 수 있다. 생산 기본값이 아니다.
const TIER_DE1_REFERENCE := "de1_reference"

# 22-9 강도 3단. 최종 단수는 사용자 판정 대기이며 이 상수 한 줄이 전환점이다.
const ACTIVE_INTENSITY_TIER := TIER_MEDIUM

# 비출하. QA 하네스 전용 계측 기준선이며 INTENSITY_TIERS 와 분리해 둔다.
# ACTIVE_INTENSITY_TIER 가 여기서 골라지는 일은 없어야 하고, 씰이 그걸 못박는다.
const QA_REFERENCE_TIERS := {
	TIER_DE1_REFERENCE: {
		"aura_diameter_ratio": 0.90,
		"halo_diameter_ratio": 0.0,
		"core_diameter_ratio": 0.0,
		"aura_peak_alpha": 0.30,
		"rim_peak_alpha": 0.46,
		"halo_peak_alpha": 0.0,
		"core_peak_alpha": 0.0,
		"peak_scale": 1.035,
		"aura_light_gain": 1.0,
		"rim_light_gain": 1.0,
		"halo_light_gain": 1.0,
		"core_light_gain": 1.0,
		"halo_bloom_gain": 0.0,
		"core_bloom_gain": 0.0,
		"particle_scale_gain": 1.0,
		"particle_velocity_gain": 1.0,
		"particle_alpha": 0.62,
		"emission_radius_ratio": 0.20,
		"ember_amount": 1,
		"ember_reduced_amount": 1,
		"halo_enabled": false,
		"core_enabled": false,
		"ember_enabled": false,
	},
}

# 출하 가능한 단수는 이 세 개뿐이다. 강 단계의 aura_diameter_ratio 1.72 는
# DE-1 이전 값과 같다. 통째 되돌리기가 아니라, DE-1 이 확보한 계열 6색·금테
# 스윕·짧은 꼬리는 유지한 채 점등 면적만 그 지점까지 되돌리는 재조정이다.
const INTENSITY_TIERS := {
	TIER_SOFT: {
		"aura_diameter_ratio": 1.15,
		"halo_diameter_ratio": 1.52,
		"core_diameter_ratio": 0.54,
		"aura_peak_alpha": 0.31,
		"rim_peak_alpha": 0.47,
		"halo_peak_alpha": 0.20,
		"core_peak_alpha": 0.34,
		"peak_scale": 1.036,
		"aura_light_gain": 1.10,
		"rim_light_gain": 1.08,
		"halo_light_gain": 1.00,
		"core_light_gain": 1.15,
		"halo_bloom_gain": 0.16,
		"core_bloom_gain": 0.42,
		"particle_scale_gain": 1.25,
		"particle_velocity_gain": 1.25,
		"particle_alpha": 0.70,
		"emission_radius_ratio": 0.24,
		"ember_amount": 4,
		"ember_reduced_amount": 2,
	},
	TIER_MEDIUM: {
		"aura_diameter_ratio": 1.40,
		"halo_diameter_ratio": 1.95,
		"core_diameter_ratio": 0.62,
		"aura_peak_alpha": 0.32,
		"rim_peak_alpha": 0.48,
		"halo_peak_alpha": 0.26,
		"core_peak_alpha": 0.44,
		"peak_scale": 1.038,
		"aura_light_gain": 1.32,
		"rim_light_gain": 1.22,
		"halo_light_gain": 1.14,
		"core_light_gain": 1.40,
		"halo_bloom_gain": 0.26,
		"core_bloom_gain": 0.62,
		"particle_scale_gain": 1.55,
		"particle_velocity_gain": 1.50,
		"particle_alpha": 0.78,
		"emission_radius_ratio": 0.28,
		"ember_amount": 6,
		"ember_reduced_amount": 3,
	},
	TIER_STRONG: {
		"aura_diameter_ratio": 1.72,
		"halo_diameter_ratio": 2.42,
		"core_diameter_ratio": 0.72,
		"aura_peak_alpha": 0.32,
		"rim_peak_alpha": 0.48,
		"halo_peak_alpha": 0.33,
		"core_peak_alpha": 0.56,
		"peak_scale": 1.04,
		"aura_light_gain": 1.58,
		"rim_light_gain": 1.38,
		"halo_light_gain": 1.32,
		"core_light_gain": 1.68,
		"halo_bloom_gain": 0.38,
		"core_bloom_gain": 0.86,
		"particle_scale_gain": 1.90,
		"particle_velocity_gain": 1.80,
		"particle_alpha": 0.88,
		"emission_radius_ratio": 0.33,
		"ember_amount": 8,
		"ember_reduced_amount": 4,
	},
}

static var _aura_texture: Texture2D = null
static var _rim_texture: Texture2D = null
static var _halo_texture: Texture2D = null
static var _core_texture: Texture2D = null
static var _spark_texture: Texture2D = null
static var _assets_prewarmed := false

var _slot_roots: Array[Node2D] = []
var _slot_auras: Array[Sprite2D] = []
var _slot_rims: Array[Sprite2D] = []
var _slot_halos: Array[Sprite2D] = []
var _slot_cores: Array[Sprite2D] = []
var _slot_particles: Array[GPUParticles2D] = []
var _slot_embers: Array[GPUParticles2D] = []
var _slot_materials: Array[ShaderMaterial] = []
var _slot_rim_materials: Array[ShaderMaterial] = []
var _slot_halo_materials: Array[ShaderMaterial] = []
var _slot_core_materials: Array[ShaderMaterial] = []
var _slot_tweens: Array[Tween] = []
var _slot_serials: Array[int] = []
var _slot_active: Array[bool] = []
var _built := false

var _intensity_tier := ACTIVE_INTENSITY_TIER
var _tier_aura_ratio := 0.0
var _tier_halo_ratio := 0.0
var _tier_core_ratio := 0.0
var _tier_peak_scale := 1.0
var _tier_emission_ratio := 0.0
var _tier_particle_scale_gain := 1.0
var _tier_particle_velocity_gain := 1.0
var _tier_particle_alpha := 0.62
var _tier_ember_amount := 0
var _tier_ember_reduced_amount := 0
var _tier_halo_enabled := true
var _tier_core_enabled := true
var _tier_ember_enabled := true
var _last_ember_amount := 0
var _attach_requested := false
var _attach_request_generation := 0
var _state_epoch := -1
var _generation := -1
var _last_consumed_serial := 0
var _event_trigger_count := 0
var _particle_restart_count := 0
var _tween_start_count := 0
var _layout_sync_count := 0
var _stale_event_skip_count := 0
var _last_lod_reason := "none"
var _last_particle_amount := 0
var _last_motion_scale := 0.0
var _last_palette_family := "none"
var _last_tint := Color.TRANSPARENT
var _active_count := 0


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


static func prewarm_assets() -> void:
	if _assets_prewarmed:
		return
	_aura_texture = ImageTexture.create_from_image(_build_aura_image())
	_rim_texture = ImageTexture.create_from_image(_build_rim_image())
	_halo_texture = ImageTexture.create_from_image(_build_halo_image())
	_core_texture = ImageTexture.create_from_image(_build_core_image())
	_spark_texture = ImageTexture.create_from_image(_build_spark_image())
	_assets_prewarmed = (
		ACTIVATION_SHADER is Shader
		and _aura_texture != null
		and _rim_texture != null
		and _halo_texture != null
		and _core_texture != null
		and _spark_texture != null
	)


static func is_shipping_tier(tier: String) -> bool:
	return INTENSITY_TIERS.has(tier)


static func get_shipping_tiers() -> Array[String]:
	return [TIER_SOFT, TIER_MEDIUM, TIER_STRONG]


# 씰 상한을 코드에서 강제한 뒤 돌려준다. 프리셋 편집으로 씰을 조용히 넘길 수 없다.
static func resolve_intensity_tier(tier: String = ACTIVE_INTENSITY_TIER) -> Dictionary:
	var key := tier
	var preset: Dictionary = {}
	if INTENSITY_TIERS.has(key):
		preset = INTENSITY_TIERS[key]
	elif QA_REFERENCE_TIERS.has(key):
		preset = QA_REFERENCE_TIERS[key]
	else:
		key = ACTIVE_INTENSITY_TIER
		preset = INTENSITY_TIERS[key]
	var resolved := preset.duplicate(true)
	resolved["tier"] = key
	resolved["shipping"] = INTENSITY_TIERS.has(key)
	resolved["peak_scale"] = minf(
		float(resolved.get("peak_scale", 1.0)), SEAL_MAX_PEAK_SCALE
	)
	resolved["aura_peak_alpha"] = minf(
		float(resolved.get("aura_peak_alpha", 0.30)), SEAL_MAX_AURA_PEAK_ALPHA
	)
	resolved["rim_peak_alpha"] = minf(
		float(resolved.get("rim_peak_alpha", 0.46)), SEAL_MAX_RIM_PEAK_ALPHA
	)
	resolved["rim_diameter_ratio"] = minf(
		RIM_DIAMETER_RATIO, SEAL_MAX_RIM_DIAMETER_RATIO
	)
	var halo_enabled := bool(resolved.get("halo_enabled", true))
	var core_enabled := bool(resolved.get("core_enabled", true))
	var ember_enabled := bool(resolved.get("ember_enabled", true))
	resolved["halo_enabled"] = halo_enabled
	resolved["core_enabled"] = core_enabled
	resolved["ember_enabled"] = ember_enabled
	# 항상 도는 겹은 아우라·금테·버스트 3겹이고, 나머지는 단수가 켠다.
	resolved["layer_count"] = (
		3
		+ (1 if halo_enabled else 0)
		+ (1 if core_enabled else 0)
		+ (1 if ember_enabled else 0)
	)
	return resolved


func prepare() -> void:
	prewarm_assets()
	_cache_intensity_tier()
	_build_pool()


# 3단 비교 캡처와 사용자 판정용 전환점. 생산 기본값은 ACTIVE_INTENSITY_TIER 이며
# 재질 재구성은 단수가 실제로 바뀔 때만 돈다(매 프레임 경로 아님).
func set_intensity_tier(tier: String) -> void:
	var known := INTENSITY_TIERS.has(tier) or QA_REFERENCE_TIERS.has(tier)
	if not known or tier == _intensity_tier:
		return
	_intensity_tier = tier
	_cache_intensity_tier()
	if _built:
		_apply_intensity_tier_to_pool()


func get_intensity_tier() -> String:
	return _intensity_tier


func _cache_intensity_tier() -> void:
	var resolved := resolve_intensity_tier(_intensity_tier)
	_tier_aura_ratio = float(resolved.get("aura_diameter_ratio", 0.90))
	_tier_halo_ratio = float(resolved.get("halo_diameter_ratio", 1.50))
	_tier_core_ratio = float(resolved.get("core_diameter_ratio", 0.55))
	_tier_peak_scale = float(resolved.get("peak_scale", 1.035))
	_tier_emission_ratio = float(resolved.get("emission_radius_ratio", 0.20))
	_tier_particle_scale_gain = float(resolved.get("particle_scale_gain", 1.0))
	_tier_particle_velocity_gain = float(resolved.get("particle_velocity_gain", 1.0))
	_tier_particle_alpha = float(resolved.get("particle_alpha", 0.62))
	_tier_ember_amount = maxi(1, int(resolved.get("ember_amount", 4)))
	_tier_ember_reduced_amount = maxi(1, int(resolved.get("ember_reduced_amount", 2)))
	_tier_halo_enabled = bool(resolved.get("halo_enabled", true))
	_tier_core_enabled = bool(resolved.get("core_enabled", true))
	_tier_ember_enabled = bool(resolved.get("ember_enabled", true))


func request_attach(canvas: CanvasItem) -> void:
	if not is_instance_valid(canvas):
		return
	if get_parent() == canvas:
		return
	if _attach_requested:
		return
	_attach_requested = true
	_attach_request_generation += 1
	call_deferred("_attach_to_canvas", canvas, _attach_request_generation)


func sync_from_snapshot(
	snapshot: Dictionary,
	entries: Array,
	layout: Dictionary,
	strip_renderer: Object,
	static_hud_lod: bool,
	high_refresh_lod: bool
) -> bool:
	if not _built or not is_inside_tree():
		return false
	_layout_sync_count += 1
	var next_state_epoch := int(snapshot.get("state_epoch", 0))
	var next_generation := int(snapshot.get("generation", 0))
	if next_state_epoch != _state_epoch or next_generation != _generation:
		reset_visuals()
		_state_epoch = next_state_epoch
		_generation = next_generation
		_last_consumed_serial = 0
	if (
		entries.is_empty()
		or not bool(layout.get("visible", false))
		or strip_renderer == null
	):
		suspend(snapshot)
		return false

	_sync_active_slot_layout(entries, layout, strip_renderer)
	var latest_serial := int(snapshot.get("latest_serial", 0))
	if latest_serial <= _last_consumed_serial:
		return false

	var triggered := false
	var events_value: Variant = snapshot.get("events", [])
	if events_value is Array:
		for event_value: Variant in events_value:
			if not (event_value is Dictionary):
				continue
			var event: Dictionary = event_value
			var serial := int(event.get("serial", 0))
			if serial <= _last_consumed_serial:
				continue
			var occurred_msec := int(event.get("occurred_msec", 0))
			if (
				occurred_msec > 0
				and Time.get_ticks_msec() - occurred_msec > EVENT_FRESHNESS_WINDOW_MSEC
			):
				_stale_event_skip_count += 1
				continue
			var perk_id := str(event.get("perk_id", ""))
			var slot_index := int(strip_renderer.resolve_activation_slot_index(
				perk_id,
				entries
			))
			if slot_index < 0 or slot_index >= mini(entries.size(), MAX_VISUAL_SLOTS):
				continue
			var target_rect: Rect2 = strip_renderer.get_strip_entry_rect(layout, slot_index)
			if not target_rect.has_area():
				continue
			var entry: Dictionary = entries[slot_index]
			var tint := Color(0.50, 0.82, 1.0)
			if entry.get("activation_fx_color") is Color:
				tint = entry.get("activation_fx_color")
			elif entry.get("color") is Color:
				tint = entry.get("color")
			var palette_family := str(entry.get("activation_fx_family", "legacy"))
			_trigger_slot(
				slot_index,
				serial,
				target_rect,
				tint,
				palette_family,
				static_hud_lod,
				high_refresh_lod
			)
			triggered = true
	_last_consumed_serial = latest_serial
	return triggered


func needs_layout_sync(snapshot: Dictionary) -> bool:
	var next_state_epoch := int(snapshot.get("state_epoch", 0))
	var next_generation := int(snapshot.get("generation", 0))
	if next_state_epoch != _state_epoch or next_generation != _generation:
		reset_visuals()
		_state_epoch = next_state_epoch
		_generation = next_generation
		_last_consumed_serial = 0
	if int(snapshot.get("latest_serial", 0)) > _last_consumed_serial:
		return true
	if _active_count > 0:
		return true
	return false


func suspend(snapshot: Dictionary = {}) -> void:
	var next_state_epoch := int(snapshot.get("state_epoch", _state_epoch))
	var next_generation := int(snapshot.get("generation", _generation))
	var next_serial := int(snapshot.get("latest_serial", _last_consumed_serial))
	if (
		not _attach_requested
		and _active_count == 0
		and next_state_epoch == _state_epoch
		and next_generation == _generation
		and next_serial == _last_consumed_serial
	):
		return
	if _attach_requested:
		_attach_requested = false
		_attach_request_generation += 1
	reset_visuals()
	if snapshot.is_empty():
		return
	_state_epoch = next_state_epoch
	_generation = next_generation
	_last_consumed_serial = next_serial


func reset_visuals() -> void:
	if _active_count == 0:
		return
	for slot_index in range(_slot_roots.size()):
		var tween: Tween = _slot_tweens[slot_index]
		if tween != null and tween.is_valid():
			tween.kill()
		_slot_tweens[slot_index] = null
		_slot_active[slot_index] = false
		_slot_serials[slot_index] = -1
		_slot_roots[slot_index].visible = false
		_slot_particles[slot_index].emitting = false
		_slot_embers[slot_index].emitting = false
	_active_count = 0


func prewarm_pipeline_for_boot(target_rect: Rect2) -> bool:
	prepare()
	if not is_inside_tree() or not target_rect.has_area():
		return false
	_trigger_slot(0, 1, target_rect, Color(0.39, 0.75, 0.84), "mobility", true, false)
	return true


func get_pipeline_status() -> Dictionary:
	return {
		"assets_prewarmed": _assets_prewarmed,
		"shader_ready": ACTIVATION_SHADER is Shader,
		"texture_ready": (
			_aura_texture != null
			and _rim_texture != null
			and _halo_texture != null
			and _core_texture != null
			and _spark_texture != null
		),
		"intensity_tier": _intensity_tier,
		"last_ember_amount": _last_ember_amount,
		"pool_built": _built,
		"pool_size": _slot_roots.size(),
		"active_count": _active_count,
		"state_epoch": _state_epoch,
		"generation": _generation,
		"last_consumed_serial": _last_consumed_serial,
		"event_trigger_count": _event_trigger_count,
		"particle_restart_count": _particle_restart_count,
		"tween_start_count": _tween_start_count,
		"layout_sync_count": _layout_sync_count,
		"stale_event_skip_count": _stale_event_skip_count,
		"redraw_request_count": 0,
		"lod_reason": _last_lod_reason,
		"last_particle_amount": _last_particle_amount,
		"last_motion_scale": _last_motion_scale,
		"last_palette_family": _last_palette_family,
		"last_tint": _last_tint,
		"inside_tree": is_inside_tree(),
	}


static func get_visual_contract(tier: String = ACTIVE_INTENSITY_TIER) -> Dictionary:
	var resolved := resolve_intensity_tier(tier)
	return {
		"tier": str(resolved.get("tier", ACTIVE_INTENSITY_TIER)),
		"aura_diameter_ratio": float(resolved.get("aura_diameter_ratio", 0.90)),
		"rim_diameter_ratio": float(resolved.get("rim_diameter_ratio", RIM_DIAMETER_RATIO)),
		"halo_diameter_ratio": float(resolved.get("halo_diameter_ratio", 0.0)),
		"core_diameter_ratio": float(resolved.get("core_diameter_ratio", 0.0)),
		"initial_scale": INITIAL_SCALE,
		"peak_scale": float(resolved.get("peak_scale", 1.035)),
		"aura_peak_alpha": float(resolved.get("aura_peak_alpha", 0.30)),
		"rim_peak_alpha": float(resolved.get("rim_peak_alpha", 0.46)),
		"halo_peak_alpha": float(resolved.get("halo_peak_alpha", 0.0)),
		"core_peak_alpha": float(resolved.get("core_peak_alpha", 0.0)),
		"duration_seconds": PULSE_IN_DURATION + PULSE_SETTLE_DURATION + FADE_DURATION,
		"full_particle_amount": FULL_PARTICLE_AMOUNT,
		"reduced_particle_amount": REDUCED_PARTICLE_AMOUNT,
		"ember_amount": int(resolved.get("ember_amount", 0)),
		"ember_reduced_amount": int(resolved.get("ember_reduced_amount", 0)),
		"layer_count": int(resolved.get("layer_count", 3)),
		"shipping": bool(resolved.get("shipping", false)),
	}


func _attach_to_canvas(canvas: CanvasItem, request_generation: int) -> void:
	if request_generation != _attach_request_generation:
		return
	_attach_requested = false
	if not is_instance_valid(canvas) or not canvas.is_inside_tree():
		return
	var current_parent := get_parent()
	if current_parent == canvas:
		return
	if current_parent != null:
		reparent(canvas, false)
	else:
		canvas.add_child(self)
	top_level = true


func _build_pool() -> void:
	if _built:
		return
	name = HOST_NAME
	z_index = 180
	z_as_relative = false
	for slot_index in range(MAX_VISUAL_SLOTS):
		var root := Node2D.new()
		root.name = "ActivationSlot%d" % slot_index
		root.visible = false
		add_child(root)

		var halo_material := _build_layer_material(0.30, -0.65 + float(slot_index) * 0.19)
		var material := _build_layer_material(0.08, -0.65)
		var core_material := _build_layer_material(0.02, -0.65 + float(slot_index) * 0.11)
		var rim_material := _build_layer_material(0.72, -0.65 + float(slot_index) * 0.37)

		# 겹 순서는 넓고 어두운 것부터 좁고 밝은 것까지다. 전부 채움이고
		# 닫힌 둘레를 긋는 겹은 없다.
		var halo := Sprite2D.new()
		halo.name = "HaloBloom"
		halo.texture = _halo_texture
		halo.material = halo_material
		root.add_child(halo)

		var aura := Sprite2D.new()
		aura.name = "Aura"
		aura.texture = _aura_texture
		aura.material = material
		root.add_child(aura)

		var core := Sprite2D.new()
		core.name = "CoreBloom"
		core.texture = _core_texture
		core.material = core_material
		root.add_child(core)

		var rim := Sprite2D.new()
		rim.name = "GildedRimSweep"
		rim.texture = _rim_texture
		rim.material = rim_material
		root.add_child(rim)

		var embers := _build_ember_particles()
		embers.use_fixed_seed = true
		embers.seed = 0x2A710000 + slot_index
		root.add_child(embers)

		var particles := _build_particles()
		particles.use_fixed_seed = true
		particles.seed = 0x163D0000 + slot_index
		root.add_child(particles)

		_slot_roots.append(root)
		_slot_halos.append(halo)
		_slot_auras.append(aura)
		_slot_cores.append(core)
		_slot_rims.append(rim)
		_slot_embers.append(embers)
		_slot_particles.append(particles)
		_slot_halo_materials.append(halo_material)
		_slot_materials.append(material)
		_slot_core_materials.append(core_material)
		_slot_rim_materials.append(rim_material)
		_slot_tweens.append(null)
		_slot_serials.append(-1)
		_slot_active.append(false)
	_built = true
	_apply_intensity_tier_to_pool()


func _build_layer_material(gold_mix: float, sweep_bias: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ACTIVATION_SHADER
	material.set_shader_parameter("envelope", 1.0)
	material.set_shader_parameter("motion_scale", 1.0)
	material.set_shader_parameter("gold_mix", gold_mix)
	material.set_shader_parameter("sweep_bias", sweep_bias)
	return material


# 단수별 발광/두께를 재질에 굽는다. 프리웜과 단수 전환 때만 돌고 프레임 경로엔 없다.
func _apply_intensity_tier_to_pool() -> void:
	var resolved := resolve_intensity_tier(_intensity_tier)
	var aura_alpha := float(resolved.get("aura_peak_alpha", 0.30))
	var rim_alpha := float(resolved.get("rim_peak_alpha", 0.46))
	var halo_alpha := float(resolved.get("halo_peak_alpha", 0.20))
	var core_alpha := float(resolved.get("core_peak_alpha", 0.34))
	var aura_gain := float(resolved.get("aura_light_gain", 1.0))
	var rim_gain := float(resolved.get("rim_light_gain", 1.0))
	var halo_gain := float(resolved.get("halo_light_gain", 1.0))
	var core_gain := float(resolved.get("core_light_gain", 1.0))
	var halo_bloom := float(resolved.get("halo_bloom_gain", 0.0))
	var core_bloom := float(resolved.get("core_bloom_gain", 0.0))
	for slot_index in range(_slot_materials.size()):
		_set_layer_intensity(_slot_materials[slot_index], aura_alpha, aura_gain, 0.0)
		_set_layer_intensity(_slot_rim_materials[slot_index], rim_alpha, rim_gain, 0.0)
		_set_layer_intensity(_slot_halo_materials[slot_index], halo_alpha, halo_gain, halo_bloom)
		_set_layer_intensity(_slot_core_materials[slot_index], core_alpha, core_gain, core_bloom)
	for slot_index in range(_slot_particles.size()):
		var burst_material := (
			_slot_particles[slot_index].process_material as ParticleProcessMaterial
		)
		if burst_material != null:
			burst_material.initial_velocity_min = 18.0 * _tier_particle_velocity_gain
			burst_material.initial_velocity_max = 42.0 * _tier_particle_velocity_gain
			burst_material.scale_min = 0.18 * _tier_particle_scale_gain
			burst_material.scale_max = 0.42 * _tier_particle_scale_gain
		_slot_embers[slot_index].amount = maxi(1, _tier_ember_amount)
		# 꺼진 겹은 드로 목록에서 빠진다. 알파 0 으로 남겨 두면 비용만 남는다.
		_slot_halos[slot_index].visible = _tier_halo_enabled
		_slot_cores[slot_index].visible = _tier_core_enabled
		if not _tier_ember_enabled:
			_slot_embers[slot_index].emitting = false
		_slot_embers[slot_index].visible = _tier_ember_enabled


func _set_layer_intensity(
	material: ShaderMaterial,
	peak_alpha: float,
	light_gain: float,
	bloom_gain: float
) -> void:
	if material == null:
		return
	material.set_shader_parameter("peak_alpha", peak_alpha)
	material.set_shader_parameter("light_gain", light_gain)
	material.set_shader_parameter("bloom_gain", bloom_gain)


func _build_ember_particles() -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = "EmberDrift"
	particles.amount = maxi(1, _tier_ember_amount)
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 0.42
	particles.lifetime = 0.36
	particles.randomness = 0.55
	particles.texture = _spark_texture
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process_material.emission_sphere_radius = 14.0
	process_material.direction = Vector3(0.0, -1.0, 0.0)
	process_material.spread = 62.0
	process_material.initial_velocity_min = 8.0
	process_material.initial_velocity_max = 26.0
	process_material.gravity = Vector3(0.0, -22.0, 0.0)
	process_material.scale_min = 0.30
	process_material.scale_max = 0.86
	process_material.color = Color(1.0, 0.92, 0.72, 0.42)
	particles.process_material = process_material
	var canvas_material := CanvasItemMaterial.new()
	canvas_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	particles.material = canvas_material
	return particles


func _build_particles() -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = "BurstParticles"
	particles.amount = FULL_PARTICLE_AMOUNT
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 0.88
	particles.lifetime = 0.32
	particles.randomness = 0.24
	particles.texture = _spark_texture
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process_material.emission_sphere_radius = 10.0
	process_material.direction = Vector3(0.0, -1.0, 0.0)
	process_material.spread = 180.0
	# 씰이 개수(10/4)를 못박고 있으므로 빛점 강화는 크기·속도·불투명도로만 한다.
	process_material.initial_velocity_min = 18.0 * _tier_particle_velocity_gain
	process_material.initial_velocity_max = 42.0 * _tier_particle_velocity_gain
	process_material.gravity = Vector3(0.0, 18.0, 0.0)
	process_material.scale_min = 0.18 * _tier_particle_scale_gain
	process_material.scale_max = 0.42 * _tier_particle_scale_gain
	process_material.color = Color(0.68, 0.88, 1.0, _tier_particle_alpha)
	particles.process_material = process_material
	var canvas_material := CanvasItemMaterial.new()
	canvas_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	particles.material = canvas_material
	return particles


func _sync_active_slot_layout(entries: Array, layout: Dictionary, strip_renderer: Object) -> void:
	for slot_index in range(_slot_roots.size()):
		if not _slot_active[slot_index]:
			continue
		if slot_index >= entries.size():
			_hide_slot(slot_index)
			continue
		var rect: Rect2 = strip_renderer.get_strip_entry_rect(layout, slot_index)
		if not rect.has_area():
			_hide_slot(slot_index)
			continue
		_sync_slot_geometry(slot_index, rect)


func _trigger_slot(
	slot_index: int,
	serial: int,
	target_rect: Rect2,
	tint: Color,
	palette_family: String,
	static_hud_lod: bool,
	high_refresh_lod: bool
) -> void:
	if slot_index < 0 or slot_index >= _slot_roots.size():
		return
	var root := _slot_roots[slot_index]
	var previous_tween: Tween = _slot_tweens[slot_index]
	if previous_tween != null and previous_tween.is_valid():
		previous_tween.kill()
	_sync_slot_geometry(slot_index, target_rect)
	var reduced_lod := static_hud_lod or high_refresh_lod
	_last_lod_reason = (
		"fps_cap"
		if static_hud_lod
		else ("high_refresh" if high_refresh_lod else "normal")
	)
	var material := _slot_materials[slot_index]
	var rim_material := _slot_rim_materials[slot_index]
	var halo_material := _slot_halo_materials[slot_index]
	var core_material := _slot_core_materials[slot_index]
	# 계열 6색은 DE-1 이 확보한 값이다. 새 겹도 같은 tint 를 받아야 색 구분이 흐려지지 않는다.
	material.set_shader_parameter("tint_color", tint)
	rim_material.set_shader_parameter("tint_color", tint)
	halo_material.set_shader_parameter("tint_color", tint)
	core_material.set_shader_parameter("tint_color", tint)
	_last_motion_scale = 0.0 if reduced_lod else 1.0
	material.set_shader_parameter("motion_scale", _last_motion_scale)
	rim_material.set_shader_parameter("motion_scale", _last_motion_scale)
	halo_material.set_shader_parameter("motion_scale", _last_motion_scale)
	core_material.set_shader_parameter("motion_scale", _last_motion_scale)
	_last_palette_family = palette_family
	_last_tint = tint
	root.visible = true
	root.scale = Vector2.ONE * INITIAL_SCALE
	root.modulate = Color.WHITE
	if not _slot_active[slot_index]:
		_active_count += 1
	_slot_active[slot_index] = true
	_slot_serials[slot_index] = serial

	var particles := _slot_particles[slot_index]
	_last_particle_amount = REDUCED_PARTICLE_AMOUNT if reduced_lod else FULL_PARTICLE_AMOUNT
	particles.amount = _last_particle_amount
	var particle_material := particles.process_material as ParticleProcessMaterial
	if particle_material != null:
		var particle_tint := tint.lerp(Color(1.0, 0.82, 0.42), 0.18)
		particle_material.color = Color(
			particle_tint.r, particle_tint.g, particle_tint.b, _tier_particle_alpha
		)
	particles.restart(true)
	particles.emitting = true
	_particle_restart_count += 1

	var embers := _slot_embers[slot_index]
	if _tier_ember_enabled:
		_last_ember_amount = (
			_tier_ember_reduced_amount if reduced_lod else _tier_ember_amount
		)
		embers.amount = maxi(1, _last_ember_amount)
		var ember_material := embers.process_material as ParticleProcessMaterial
		if ember_material != null:
			var ember_tint := tint.lerp(Color(1.0, 0.92, 0.72), 0.42)
			ember_material.color = Color(ember_tint.r, ember_tint.g, ember_tint.b, 0.46)
		embers.restart(true)
		embers.emitting = true
	else:
		_last_ember_amount = 0
		embers.emitting = false

	var tween := root.create_tween()
	_slot_tweens[slot_index] = tween
	_tween_start_count += 1
	tween.tween_property(
		root, "scale", Vector2.ONE * _tier_peak_scale, PULSE_IN_DURATION
	).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "scale", Vector2.ONE, PULSE_SETTLE_DURATION).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "modulate", Color(1.0, 1.0, 1.0, 0.0), FADE_DURATION).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_IN)
	tween.tween_callback(_complete_slot.bind(slot_index, serial))
	_event_trigger_count += 1


func _sync_slot_geometry(slot_index: int, target_rect: Rect2) -> void:
	var root := _slot_roots[slot_index]
	root.position = target_rect.get_center()
	var base_extent := maxf(target_rect.size.x, target_rect.size.y)
	var aura_scale := base_extent * _tier_aura_ratio / float(AURA_TEXTURE_SIZE)
	_slot_auras[slot_index].scale = Vector2.ONE * aura_scale
	var rim_scale := base_extent * RIM_DIAMETER_RATIO / float(RIM_TEXTURE_SIZE)
	_slot_rims[slot_index].scale = Vector2.ONE * rim_scale
	var halo_scale := base_extent * _tier_halo_ratio / float(HALO_TEXTURE_SIZE)
	_slot_halos[slot_index].scale = Vector2.ONE * halo_scale
	var core_scale := base_extent * _tier_core_ratio / float(CORE_TEXTURE_SIZE)
	_slot_cores[slot_index].scale = Vector2.ONE * core_scale
	var particles := _slot_particles[slot_index]
	var process_material := particles.process_material as ParticleProcessMaterial
	if process_material != null:
		process_material.emission_sphere_radius = base_extent * _tier_emission_ratio
	var ember_material := (
		_slot_embers[slot_index].process_material as ParticleProcessMaterial
	)
	if ember_material != null:
		ember_material.emission_sphere_radius = base_extent * (_tier_emission_ratio + 0.10)


func _complete_slot(slot_index: int, serial: int) -> void:
	if slot_index < 0 or slot_index >= _slot_roots.size():
		return
	if _slot_serials[slot_index] != serial:
		return
	_hide_slot(slot_index)


func _hide_slot(slot_index: int) -> void:
	if _slot_active[slot_index]:
		_active_count = maxi(0, _active_count - 1)
	_slot_active[slot_index] = false
	_slot_roots[slot_index].visible = false
	_slot_particles[slot_index].emitting = false
	_slot_embers[slot_index].emitting = false


static func _build_aura_image() -> Image:
	var image := Image.create(AURA_TEXTURE_SIZE, AURA_TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var center := Vector2.ONE * (float(AURA_TEXTURE_SIZE - 1) * 0.5)
	var radius := float(AURA_TEXTURE_SIZE) * 0.5
	for y in range(AURA_TEXTURE_SIZE):
		for x in range(AURA_TEXTURE_SIZE):
			var delta := Vector2(float(x), float(y)) - center
			var normalized_radius := delta.length() / radius
			var filled_core := 1.0 - smoothstep(0.08, 0.70, normalized_radius)
			var soft_edge := 1.0 - smoothstep(0.58, 0.78, normalized_radius)
			var alpha := clampf(filled_core * 0.72 + soft_edge * 0.18, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return image


static func _build_rim_image() -> Image:
	var image := Image.create(RIM_TEXTURE_SIZE, RIM_TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var center := Vector2.ONE * (float(RIM_TEXTURE_SIZE - 1) * 0.5)
	var radius := float(RIM_TEXTURE_SIZE) * 0.5
	for y in range(RIM_TEXTURE_SIZE):
		for x in range(RIM_TEXTURE_SIZE):
			var delta := Vector2(float(x), float(y)) - center
			var normalized_radius := delta.length() / radius
			var outer_ring := 1.0 - smoothstep(0.035, 0.085, absf(normalized_radius - 0.82))
			var inner_ring := 1.0 - smoothstep(0.025, 0.070, absf(normalized_radius - 0.68))
			var alpha := clampf(maxf(outer_ring, inner_ring * 0.38), 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 0.86, 0.48, alpha))
	return image


# 넓고 낮은 바깥 빛무리. 바깥 글로우와 중간 어깨가 겹쳐 밀도를 만든다.
# 닫힌 둘레를 긋지 않으므로 어느 배율에서도 테두리 선으로 읽히지 않는다.
static func _build_halo_image() -> Image:
	var image := Image.create(HALO_TEXTURE_SIZE, HALO_TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var center := Vector2.ONE * (float(HALO_TEXTURE_SIZE - 1) * 0.5)
	var radius := float(HALO_TEXTURE_SIZE) * 0.5
	for y in range(HALO_TEXTURE_SIZE):
		for x in range(HALO_TEXTURE_SIZE):
			var delta := Vector2(float(x), float(y)) - center
			var normalized_radius := delta.length() / radius
			var wide_glow := 1.0 - smoothstep(0.10, 0.98, normalized_radius)
			var shoulder := 1.0 - smoothstep(0.30, 0.66, normalized_radius)
			var alpha := clampf(pow(wide_glow, 1.7) * 0.52 + shoulder * 0.30, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 0.97, 0.90, alpha))
	return image


# 중심 고광도 채움. 빛살은 각도 감쇠로 만든 채움이라 선이 아니다.
static func _build_core_image() -> Image:
	var image := Image.create(CORE_TEXTURE_SIZE, CORE_TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var center := Vector2.ONE * (float(CORE_TEXTURE_SIZE - 1) * 0.5)
	var radius := float(CORE_TEXTURE_SIZE) * 0.5
	for y in range(CORE_TEXTURE_SIZE):
		for x in range(CORE_TEXTURE_SIZE):
			var delta := Vector2(float(x), float(y)) - center
			var normalized_radius := delta.length() / radius
			var core := 1.0 - smoothstep(0.0, 0.46, normalized_radius)
			var angle := atan2(delta.y, delta.x)
			var petal := pow(absf(cos(angle * 2.0)), 5.0)
			var spike := petal * (1.0 - smoothstep(0.12, 0.94, normalized_radius))
			var alpha := clampf(pow(core, 1.35) * 0.92 + spike * 0.34, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 0.99, 0.94, alpha))
	return image


static func _build_spark_image() -> Image:
	var image := Image.create(SPARK_TEXTURE_SIZE, SPARK_TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var center := Vector2.ONE * (float(SPARK_TEXTURE_SIZE - 1) * 0.5)
	for y in range(SPARK_TEXTURE_SIZE):
		for x in range(SPARK_TEXTURE_SIZE):
			var delta := Vector2(float(x), float(y)) - center
			var radial := 1.0 - smoothstep(1.0, float(SPARK_TEXTURE_SIZE) * 0.48, delta.length())
			var cross := 1.0 - smoothstep(0.6, 2.4, minf(absf(delta.x), absf(delta.y)))
			var alpha := clampf(maxf(radial, cross * radial), 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 0.92, 0.68, alpha))
	return image
