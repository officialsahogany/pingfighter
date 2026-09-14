extends "res://scripts/core/battle_field_fx_host.gd"

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

# 세린 검기파(ricochet_slash) 분리형 FX 호스트 (RS-FX-1).
#
# 검기는 "날 선 붉은 강철이 미세하게 숨 쉬는" 은은한 본체다. 이 호스트가 검기의 모든
# 노드 겹을 그린다(게임플레이·판정·밀기·기력·입력은 런타임 소유, 여기는 보이는 것만):
#   슬롯(검기 최대 2발, 프리웜 시 미리 만든다)
#     - 칼날   : 베이크 조각(blade) + viper_ricochet_blade.gdshader(MIX) — 숨쉬기·날끝 결·
#                수명 끝 페더·빗맞음 흔들림.
#     - 글로우 : 같은 실루엣의 소프트 글로우 조각(ADD, 알파 <= 0.28, 알파 채널만 GRT-065).
#     - 불티   : 밀기 접촉 중 접촉점에서 공 반대편(칼날 쪽)으로 튀는 미세 불티(연속, slip 비례).
#     - 이탈   : 이탈/해제 프레임 one-shot 20 (시리얼 가드).
#     - 스파크 : 벽 반사 프레임 one-shot 10 (시리얼 가드).
#     - Tween  : 슬롯당 1개, 프리웜 시 만들어 stop()/play() 로 재사용(kill 후 재생성 금지).
#                발사 스케일 0.6→1.0(0.10s) / 이탈 리본 펄스(0.12s) / 보스 적중 1.0→1.35·알파→0(0.16s).
#   공용
#     - 파열 파편 : 보스 적중 프레임 one-shot 26 = 진행 방향 반구 21 + 반대쪽 산개 5 (시리얼 가드).
#     - 파열 섬광 : 소프트 글로우 조각 ADD, 스케일 0.5→1.6·알파 0.85→0 (0.14s Tween).
#
# 잔광 리본은 호스트가 아니라 런타임이 캔버스 즉시 드로우(draw_primitive 스트립)로 그린다.
# 이탈 펄스 값만 이 호스트의 슬롯 Tween 이 만들어 get_ribbon_pulse() 로 내준다.
#
# 좌표 계약(stage7_akamu_afterimage_fx_host / smasher_plasma_fx_host 선례):
#   호스트: position = game_offset(스크린), scale = render_scale
#   클립  : Control.clip_contents=true, size = GAME_SIZE(760x750 게임 단위 상수) — GRT-045
#   자식  : 플레이필드 px 좌표 + shake_offset
# GRT-039: 이산 재배치 오버레이 호스트이므로 물리 보간을 끈다.
# GRT-003: 드로우 경로에서 load / ShaderMaterial.new() / ImageTexture 생성 금지. 전부 프리웜.
# GRT-062: 슬롯 회수·라운드/서브/리셋/취소 = set_active(false) 한 질의로 emitting=false + restart().
# 파티클 시드는 고정 시드 + 시리얼 파생이다(restart() 가 전역 RNG 를 전진시키지 않는다).

const Pieces := preload("res://scripts/characters/viper_ricochet_blade_texture_cache.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const BladeShader := preload("res://shaders/viper_ricochet_blade.gdshader")

const HOST_NAME := "ViperRicochetSlashFxHost"
# 플레이필드는 760x750 풀 캔버스다. 레거시 80px 인셋을 적용하지 않는다.
const GAME_SIZE := Vector2(760.0, 750.0)
const Z_INDEX := 18
const SLOT_COUNT := 2

# 조각 중심은 pos 에서 48px 뒤(임시 표현 along -122/+26 계약과 같은 자리).
const BLADE_BACK_OFFSET_PX := 48.0
const GLOW_ALPHA_MAX := 0.28
const BREATH_PERIOD_SEC := 0.45
const BREATH_AMPLITUDE := 0.08
const EDGE_SHIMMER := 0.045
const LAUNCH_SEC := 0.10
const RELEASE_PULSE_SEC := 0.12
const RELEASE_PULSE_ALPHA := 0.15
const BOSS_HIT_SEC := 0.16
const FLASH_SEC := 0.14
# 섬광 가시 반경(px). 프리베이크 글로우의 가시 반경은 베이크 반경의 약 0.55배.
const FLASH_RADIUS_PX := 56.0
const FLASH_GLOW_VISIBLE_RATIO := 0.55

const EMBER_AMOUNT := 14
const RELEASE_BURST_AMOUNT := 20
const SPARK_AMOUNT := 10
const BURST_AMOUNT := 21
const BURST_BACK_AMOUNT := 5
const PARTICLE_SEED_BASE := 250914

const KIND_NONE := 0
const KIND_LAUNCH := 1
const KIND_RELEASE_PULSE := 2
const KIND_BOSS_HIT := 3

static var _ember_base_material: ParticleProcessMaterial = null
static var _release_base_material: ParticleProcessMaterial = null
static var _spark_base_material: ParticleProcessMaterial = null
static var _burst_base_material: ParticleProcessMaterial = null
static var _assets_prewarmed := false


class Slot:
	extends RefCounted
	var index := 0
	var fx_id := -1
	var retiring := false
	var seen := false
	var blade: Sprite2D = null
	var glow: Sprite2D = null
	var blade_material: ShaderMaterial = null
	var embers: GPUParticles2D = null
	var ember_material: ParticleProcessMaterial = null
	var release_burst: GPUParticles2D = null
	var release_material: ParticleProcessMaterial = null
	var sparks: GPUParticles2D = null
	var spark_material: ParticleProcessMaterial = null
	var tween: Tween = null
	var tween_kind := 0
	var tween_progress := 1.0
	var ribbon_pulse := 0.0
	var base_scale := 1.0
	var base_alpha := 1.0
	var last_release_serial := 0
	var last_reflect_serial := 0
	var release_restart_count := 0
	var spark_restart_count := 0


var _clip: Control = null
var _slots: Array[Slot] = []
var _burst: GPUParticles2D = null
var _burst_material: ParticleProcessMaterial = null
var _burst_back: GPUParticles2D = null
var _burst_back_material: ParticleProcessMaterial = null
var _flash: Sprite2D = null
var _flash_tween: Tween = null
var _flash_progress := 1.0
var _built := false
var _tweens_built := false
var _active := false
var _clip_enabled := true
var _shake := Vector2.ZERO
var _elapsed := 0.0
var _last_boss_serial := 0
var _burst_restart_count := 0
var _flash_tween_start_count := 0
var _tween_create_count := 0


func _init() -> void:
	name = HOST_NAME
	z_as_relative = false
	z_index = Z_INDEX
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)
	hide()


func _ready() -> void:
	_build_children()
	_build_tweens()
	if not _active:
		set_active(false)


# ---------------------------------------------------------------------------
# 프리웜 (부트/스테이지 진입 소유자만 호출)
# ---------------------------------------------------------------------------

static func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


static func prewarm_assets_step() -> bool:
	if not Pieces.prewarm_step():
		return false
	if not _assets_prewarmed:
		_ember_base_material = _build_ember_material()
		_release_base_material = _build_release_material()
		_spark_base_material = _build_spark_material()
		_burst_base_material = _build_burst_material()
		_assets_prewarmed = true
	return true


static func is_pipeline_ready() -> bool:
	return _assets_prewarmed and Pieces.has_all_pieces() and BladeShader != null


static func reset_prewarm_for_test() -> void:
	_assets_prewarmed = false
	_ember_base_material = null
	_release_base_material = null
	_spark_base_material = null
	_burst_base_material = null


func prewarm_runtime_nodes() -> void:
	prewarm_assets()
	_build_children()
	if is_inside_tree():
		_build_tweens()
	set_active(false)


func has_runtime_nodes() -> bool:
	return _built


# ---------------------------------------------------------------------------
# 동기화 (런타임 draw_effects 가 프레임당 1회 호출. 드로어는 상태 시계만 소비한다.)
# ---------------------------------------------------------------------------

func sync_state(state: Dictionary, active: bool) -> void:
	_build_children()
	if not _built or not active or state.is_empty():
		set_active(false)
		return
	set_active(true)
	var render_scale: float = maxf(0.01, float(state.get("render_scale", 1.0)))
	position = _as_vector2(state.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	scale = Vector2(render_scale, render_scale)
	_shake = _as_vector2(state.get("shake_offset", Vector2.ZERO), Vector2.ZERO)
	_elapsed = float(state.get("elapsed_sec", _elapsed))
	var breath := 1.0 + BREATH_AMPLITUDE * sin(TAU * _elapsed / BREATH_PERIOD_SEC)
	var life_frames := maxf(1.0, float(state.get("life_frames", 96.0)))
	for slot: Slot in _slots:
		slot.seen = false
	var projectiles: Variant = state.get("projectiles", null)
	if projectiles is Array:
		for projectile: Variant in projectiles:
			if not (projectile is Dictionary):
				continue
			var entry := projectile as Dictionary
			var fx_id := int(entry.get("fx_id", -1))
			if fx_id < 0:
				continue
			var slot := _find_slot(fx_id)
			if slot == null:
				slot = _acquire_slot(fx_id, entry)
			if slot == null:
				continue
			slot.seen = true
			_sync_slot(slot, entry, breath, life_frames)
	var boss_hit: Variant = state.get("boss_hit", null)
	if boss_hit is Dictionary:
		_sync_boss_hit(boss_hit as Dictionary)
	for slot: Slot in _slots:
		if slot.fx_id >= 0 and not slot.seen and not slot.retiring:
			_release_slot(slot)


func set_active(enabled: bool) -> void:
	if enabled:
		_active = true
		visible = true
		# 공용 FX 베이스의 tear_down 이 process_mode 를 끈다. 재활성은 명시 복원이다.
		process_mode = Node.PROCESS_MODE_INHERIT
		if _clip != null:
			_clip.visible = true
		return
	# 비활성 경로는 단일 질의다. 득점/서브/라운드 재시작/리셋/취소가 전부 여기로
	# 수렴하므로 칼날·글로우·불티·파편·섬광·Tween 이 남지 않는다(GRT-062).
	if not _active and not visible:
		if _clip != null:
			_clip.visible = false
		return
	_active = false
	visible = false
	for slot: Slot in _slots:
		_release_slot(slot)
	if _burst != null:
		_clear_particles(_burst)
	if _burst_back != null:
		_clear_particles(_burst_back)
	if _flash != null:
		_flash.visible = false
		_flash.modulate = Color(1.0, 0.62, 0.48, 0.0)
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.stop()
	_flash_progress = 1.0
	if _clip != null:
		_clip.visible = false


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	_elapsed = 0.0
	super.tear_down(free_self)


# 역방향 픽셀 씰 전용: 클립을 끄면 플레이필드 밖으로 칼날이 새는 것을 증명한다.
func set_clip_enabled_for_tests(enabled: bool) -> void:
	_clip_enabled = enabled
	if _clip != null:
		_clip.clip_contents = enabled


# 런타임 즉시 드로우 리본이 읽는 이탈 펄스(알파 가산). 슬롯이 없으면 0.
func get_ribbon_pulse(fx_id: int) -> float:
	var slot := _find_slot(fx_id)
	return slot.ribbon_pulse if slot != null else 0.0


func get_pipeline_status() -> Dictionary:
	return {
		"host_name": HOST_NAME,
		"assets_prewarmed": _assets_prewarmed,
		"piece_count": Pieces.get_piece_count(),
		"piece_total": Pieces.PIECE_ROLES.size(),
		"shader_ready": BladeShader != null,
		"children_built": _built,
		"tweens_built": _tweens_built,
		"tween_create_count": _tween_create_count,
		"slot_count": _slots.size(),
		"active": _active,
		"visible": visible,
		"clip_enabled": _clip != null and _clip.clip_contents,
		"clip_size": _clip.size if _clip != null else Vector2.ZERO,
		"physics_interpolation_off": physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF,
		"z_index": z_index,
		"burst_amount": _burst.amount if _burst != null else 0,
		"burst_back_amount": _burst_back.amount if _burst_back != null else 0,
		"burst_emitting": _burst.emitting if _burst != null else false,
		"burst_back_emitting": _burst_back.emitting if _burst_back != null else false,
		"burst_restart_count": _burst_restart_count,
		"burst_material_id": _burst_material.get_instance_id() if _burst_material != null else 0,
		"flash_visible": _flash != null and _flash.visible,
		"flash_alpha": _flash.modulate.a if _flash != null else 0.0,
		"flash_scale": _flash.scale.x if _flash != null else 0.0,
		"flash_tween_start_count": _flash_tween_start_count,
		"flash_tween_id": _flash_tween.get_instance_id() if _flash_tween != null else 0,
		"flash_tween_valid": _flash_tween != null and _flash_tween.is_valid(),
		"last_boss_serial": _last_boss_serial,
		"elapsed_sec": _elapsed,
	}


func get_slot_status(index: int) -> Dictionary:
	if index < 0 or index >= _slots.size():
		return {}
	var slot: Slot = _slots[index]
	return {
		"fx_id": slot.fx_id,
		"retiring": slot.retiring,
		"blade_visible": slot.blade != null and slot.blade.visible,
		"glow_visible": slot.glow != null and slot.glow.visible,
		"blade_position": slot.blade.position if slot.blade != null else Vector2.ZERO,
		"blade_rotation": slot.blade.rotation if slot.blade != null else 0.0,
		"blade_scale": slot.blade.scale.x if slot.blade != null else 0.0,
		"blade_alpha": slot.blade.modulate.a if slot.blade != null else 0.0,
		"glow_alpha": slot.glow.modulate.a if slot.glow != null else 0.0,
		"blade_material_id": slot.blade_material.get_instance_id() if slot.blade_material != null else 0,
		"blade_shader_ok": slot.blade_material != null and slot.blade_material.shader == BladeShader,
		"embers_emitting": slot.embers != null and slot.embers.emitting,
		"embers_amount": slot.embers.amount if slot.embers != null else 0,
		"embers_amount_ratio": slot.embers.amount_ratio if slot.embers != null else 0.0,
		"ember_material_id": slot.ember_material.get_instance_id() if slot.ember_material != null else 0,
		"ember_material_is_copy": slot.ember_material != null and slot.ember_material != _ember_base_material,
		"release_emitting": slot.release_burst != null and slot.release_burst.emitting,
		"release_amount": slot.release_burst.amount if slot.release_burst != null else 0,
		"release_restart_count": slot.release_restart_count,
		"release_material_id": slot.release_material.get_instance_id() if slot.release_material != null else 0,
		"sparks_emitting": slot.sparks != null and slot.sparks.emitting,
		"sparks_amount": slot.sparks.amount if slot.sparks != null else 0,
		"spark_restart_count": slot.spark_restart_count,
		"spark_material_id": slot.spark_material.get_instance_id() if slot.spark_material != null else 0,
		"tween_id": slot.tween.get_instance_id() if slot.tween != null else 0,
		"tween_valid": slot.tween != null and slot.tween.is_valid(),
		"tween_running": slot.tween != null and slot.tween.is_valid() and slot.tween.is_running(),
		"tween_kind": slot.tween_kind,
		"tween_progress": slot.tween_progress,
		"ribbon_pulse": slot.ribbon_pulse,
		"last_release_serial": slot.last_release_serial,
		"last_reflect_serial": slot.last_reflect_serial,
		"fixed_seed": (
			slot.embers != null and slot.embers.use_fixed_seed
			and slot.release_burst != null and slot.release_burst.use_fixed_seed
			and slot.sparks != null and slot.sparks.use_fixed_seed
		),
	}


# ---------------------------------------------------------------------------
# 슬롯
# ---------------------------------------------------------------------------

func _find_slot(fx_id: int) -> Slot:
	if fx_id < 0:
		return null
	for slot: Slot in _slots:
		if slot.fx_id == fx_id:
			return slot
	return null


# 빈 슬롯 우선, 없으면 회수 중(보스 적중 트윈) 슬롯을 끊어 쓴다. 검기 상한 2 라 그 이상은 없다.
func _acquire_slot(fx_id: int, projectile: Dictionary) -> Slot:
	var chosen: Slot = null
	for slot: Slot in _slots:
		if slot.fx_id < 0:
			chosen = slot
			break
	if chosen == null:
		for slot: Slot in _slots:
			if slot.retiring:
				chosen = slot
				break
	if chosen == null:
		return null
	_release_slot(chosen)
	chosen.fx_id = fx_id
	chosen.retiring = false
	chosen.last_release_serial = int(projectile.get("release_serial", 0))
	chosen.last_reflect_serial = int(projectile.get("reflect_serial", 0))
	chosen.ribbon_pulse = 0.0
	chosen.base_alpha = 1.0
	chosen.base_scale = 0.6
	chosen.blade.visible = true
	chosen.glow.visible = true
	_apply_slot_envelope(chosen)
	_play_slot_tween(chosen, KIND_LAUNCH, LAUNCH_SEC)
	return chosen


func _release_slot(slot: Slot) -> void:
	slot.fx_id = -1
	slot.retiring = false
	slot.seen = false
	slot.ribbon_pulse = 0.0
	slot.base_scale = 1.0
	slot.base_alpha = 1.0
	slot.tween_kind = KIND_NONE
	if slot.tween != null and slot.tween.is_valid():
		slot.tween.stop()
	if slot.blade != null:
		slot.blade.visible = false
	if slot.glow != null:
		slot.glow.visible = false
	if slot.embers != null:
		_clear_particles(slot.embers)
	if slot.release_burst != null:
		_clear_particles(slot.release_burst)
	if slot.sparks != null:
		_clear_particles(slot.sparks)


func _sync_slot(slot: Slot, projectile: Dictionary, breath: float, life_frames: float) -> void:
	var pos: Vector2 = _as_vector2(projectile.get("pos", Vector2.ZERO), Vector2.ZERO) + _shake
	var velocity: Vector2 = _as_vector2(projectile.get("vel", Vector2.RIGHT), Vector2.RIGHT)
	var angle := velocity.angle() if velocity.length_squared() > 0.0001 else 0.0
	var life_ratio := clampf(float(projectile.get("life_frames", life_frames)) / life_frames, 0.0, 1.0)
	var contact_active := bool(projectile.get("contact_active", false))
	var slip := clampf(float(projectile.get("contact_slip", 0.0)), 0.0, 1.0) if contact_active else 0.0
	var contact_point: Vector2 = _as_vector2(projectile.get("contact_point", pos), pos) + _shake
	var contact_normal: Vector2 = _as_vector2(projectile.get("contact_normal", Vector2.ZERO), Vector2.ZERO)
	if contact_normal.length_squared() <= 0.0001:
		contact_normal = velocity.normalized() if velocity.length_squared() > 0.0001 else Vector2.RIGHT

	slot.blade.position = pos
	slot.blade.rotation = angle
	slot.glow.position = pos
	slot.glow.rotation = angle
	slot.blade.visible = true
	slot.glow.visible = true
	slot.blade_material.set_shader_parameter("flow_time", _elapsed)
	slot.blade_material.set_shader_parameter("breath", breath)
	slot.blade_material.set_shader_parameter("life_ratio", life_ratio)
	slot.blade_material.set_shader_parameter("slip", slip)
	var ending := 1.0 - smoothstep(0.0, 0.20, life_ratio)
	# 발광은 알파 채널만(GRT-065). 숨쉬기 폭의 절반만 따라가며 상한 0.28 을 넘지 않는다.
	var glow_alpha := GLOW_ALPHA_MAX * clampf(breath - BREATH_AMPLITUDE, 0.0, 1.0) * (1.0 - ending)
	slot.glow.modulate = Color(1.0, 1.0, 1.0, glow_alpha * slot.base_alpha)
	_apply_slot_envelope(slot)

	# 접촉 불티: 접촉 중 매 프레임 방출, 공 반대편(-normal) 반구, slip 비례 밀도.
	if contact_active:
		slot.embers.position = contact_point
		slot.ember_material.direction = Vector3(-contact_normal.x, -contact_normal.y, 0.0)
		slot.embers.amount_ratio = 0.35 + 0.65 * smoothstep(0.0, 0.25, slip)
		if not slot.embers.emitting:
			slot.embers.emitting = true
	elif slot.embers.emitting:
		slot.embers.emitting = false

	# 이탈/해제 프레임: one-shot 20 (시리얼 가드) + 리본 펄스.
	var release_serial := int(projectile.get("release_serial", 0))
	if release_serial != slot.last_release_serial:
		slot.last_release_serial = release_serial
		slot.release_burst.position = contact_point
		slot.release_material.direction = Vector3(-contact_normal.x, -contact_normal.y, 0.0)
		slot.release_burst.seed = PARTICLE_SEED_BASE + slot.fx_id * 131 + release_serial * 17
		slot.release_burst.restart()
		slot.release_restart_count += 1
		slot.ribbon_pulse = RELEASE_PULSE_ALPHA
		_play_slot_tween(slot, KIND_RELEASE_PULSE, RELEASE_PULSE_SEC)

	# 벽 반사 프레임: one-shot 10 (시리얼 가드), 반사 법선 반구.
	var reflect_serial := int(projectile.get("reflect_serial", 0))
	if reflect_serial != slot.last_reflect_serial:
		slot.last_reflect_serial = reflect_serial
		var wall_normal: Vector2 = _as_vector2(projectile.get("reflect_normal", Vector2.RIGHT), Vector2.RIGHT)
		if wall_normal.length_squared() <= 0.0001:
			wall_normal = Vector2.RIGHT
		slot.sparks.position = pos
		slot.spark_material.direction = Vector3(wall_normal.x, wall_normal.y, 0.0)
		slot.sparks.seed = PARTICLE_SEED_BASE + slot.fx_id * 131 + reflect_serial * 23 + 7
		slot.sparks.restart()
		slot.spark_restart_count += 1


func _apply_slot_envelope(slot: Slot) -> void:
	if slot.blade == null or slot.glow == null:
		return
	slot.blade.scale = Vector2.ONE * slot.base_scale
	slot.blade.modulate = Color(1.0, 1.0, 1.0, slot.base_alpha)
	slot.glow.scale = Vector2.ONE * slot.base_scale
	var glow := slot.glow.modulate
	if slot.tween_kind == KIND_BOSS_HIT:
		glow.a = minf(glow.a, GLOW_ALPHA_MAX * slot.base_alpha)
		slot.glow.modulate = glow


# ---------------------------------------------------------------------------
# 보스 적중 파열 (공용, 시리얼 가드)
# ---------------------------------------------------------------------------

func _sync_boss_hit(boss_hit: Dictionary) -> void:
	var serial := int(boss_hit.get("serial", 0))
	if serial == _last_boss_serial:
		return
	if serial < _last_boss_serial:
		# 새 런타임(시리얼 되감김)은 재생 없이 채택만 한다.
		_last_boss_serial = serial
		return
	_last_boss_serial = serial
	var pos: Vector2 = _as_vector2(boss_hit.get("pos", Vector2.ZERO), Vector2.ZERO) + _shake
	var dir: Vector2 = _as_vector2(boss_hit.get("dir", Vector2.RIGHT), Vector2.RIGHT)
	if dir.length_squared() <= 0.0001:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	_burst.position = pos
	_burst_material.direction = Vector3(dir.x, dir.y, 0.0)
	_burst.seed = PARTICLE_SEED_BASE + serial * 101 + 3
	_burst.restart()
	_burst_back.position = pos
	_burst_back_material.direction = Vector3(-dir.x, -dir.y, 0.0)
	_burst_back.seed = PARTICLE_SEED_BASE + serial * 101 + 5
	_burst_back.restart()
	_burst_restart_count += 1
	_flash.position = pos
	_flash.visible = true
	_flash_progress = 0.0
	_apply_flash(0.0)
	_flash_tween_start_count += 1
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.stop()
		_flash_tween.set_speed_scale(1.0 / FLASH_SEC)
		_flash_tween.play()
	else:
		# 트리 밖(트윈 없음): 섬광은 다음 sync 에서 즉시 정리된다.
		_apply_flash(1.0)
		_flash.visible = false
	# 적중한 검기 슬롯은 스케일 1.0→1.35·알파→0 트윈 뒤 회수된다.
	var hit_slot := _find_slot(int(boss_hit.get("fx_id", -1)))
	if hit_slot != null and not hit_slot.seen:
		hit_slot.retiring = true
		hit_slot.seen = true
		if hit_slot.embers.emitting:
			hit_slot.embers.emitting = false
		_play_slot_tween(hit_slot, KIND_BOSS_HIT, BOSS_HIT_SEC)


func _apply_flash(progress: float) -> void:
	if _flash == null:
		return
	var eased := 1.0 - pow(1.0 - progress, 2.4)
	var base_scale := FLASH_RADIUS_PX / FLASH_GLOW_VISIBLE_RATIO / (float(ImpactFlareTextureCache.GLOW_TEXTURE_SIZE) * 0.5)
	_flash.scale = Vector2.ONE * base_scale * lerpf(0.5, 1.6, eased)
	_flash.modulate = Color(1.0, 0.62, 0.48, 0.85 * pow(1.0 - progress, 1.3))


# ---------------------------------------------------------------------------
# Tween (프리웜 시 1회 생성, stop()/play() 재사용)
# ---------------------------------------------------------------------------

func _build_tweens() -> void:
	if _tweens_built or not _built or not is_inside_tree():
		return
	for slot: Slot in _slots:
		if slot.tween != null and slot.tween.is_valid():
			continue
		slot.tween = create_tween()
		_tween_create_count += 1
		slot.tween.tween_method(_on_slot_tween_value.bind(slot.index), 0.0, 1.0, 1.0)
		slot.tween.finished.connect(_on_slot_tween_finished.bind(slot.index))
		slot.tween.stop()
	if _flash_tween == null or not _flash_tween.is_valid():
		_flash_tween = create_tween()
		_tween_create_count += 1
		_flash_tween.tween_method(_on_flash_tween_value, 0.0, 1.0, 1.0)
		_flash_tween.finished.connect(_on_flash_tween_finished)
		_flash_tween.stop()
	_tweens_built = true


func _play_slot_tween(slot: Slot, kind: int, duration: float) -> void:
	slot.tween_kind = kind
	slot.tween_progress = 0.0
	if slot.tween == null or not slot.tween.is_valid():
		# 트리 밖(트윈 없음): 끝 상태를 즉시 적용한다.
		_on_slot_tween_value(1.0, slot.index)
		_finish_slot_tween(slot)
		return
	slot.tween.stop()
	slot.tween.set_speed_scale(1.0 / maxf(0.001, duration))
	slot.tween.play()


func _on_slot_tween_value(value: float, index: int) -> void:
	if index < 0 or index >= _slots.size():
		return
	var slot: Slot = _slots[index]
	slot.tween_progress = value
	match slot.tween_kind:
		KIND_LAUNCH:
			slot.base_scale = lerpf(0.6, 1.0, 1.0 - pow(1.0 - value, 3.0))
		KIND_RELEASE_PULSE:
			slot.ribbon_pulse = RELEASE_PULSE_ALPHA * (1.0 - value)
		KIND_BOSS_HIT:
			slot.base_scale = lerpf(1.0, 1.35, 1.0 - pow(1.0 - value, 2.0))
			slot.base_alpha = 1.0 - value
	_apply_slot_envelope(slot)


func _on_slot_tween_finished(index: int) -> void:
	if index < 0 or index >= _slots.size():
		return
	var slot: Slot = _slots[index]
	# finished 콜백 안에서 stop() 하면 Tween 이 제거되지 않고 살아남는다(재사용 계약).
	if slot.tween != null and slot.tween.is_valid():
		slot.tween.stop()
	_finish_slot_tween(slot)


func _finish_slot_tween(slot: Slot) -> void:
	match slot.tween_kind:
		KIND_LAUNCH:
			slot.base_scale = 1.0
			_apply_slot_envelope(slot)
		KIND_RELEASE_PULSE:
			slot.ribbon_pulse = 0.0
		KIND_BOSS_HIT:
			_release_slot(slot)
			return
	slot.tween_kind = KIND_NONE
	slot.tween_progress = 1.0


func _on_flash_tween_value(value: float) -> void:
	_flash_progress = value
	_apply_flash(value)


func _on_flash_tween_finished() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.stop()
	_flash_progress = 1.0
	if _flash != null:
		_flash.visible = false
		_flash.modulate = Color(1.0, 0.62, 0.48, 0.0)


# ---------------------------------------------------------------------------
# 노드 빌드 (프리웜/ready 경로만. 드로우 경로 생성 금지)
# ---------------------------------------------------------------------------

func _build_children() -> void:
	if _built:
		return
	prewarm_assets()
	var blade_piece: Texture2D = Pieces.get_texture("blade")
	var glow_piece: Texture2D = Pieces.get_texture("blade_glow")
	var ember_piece: Texture2D = Pieces.get_texture("ember")
	var shard_piece: Texture2D = Pieces.get_texture("shard")
	var flash_piece: Texture2D = ImpactFlareTextureCache.get_glow_texture()
	if blade_piece == null or glow_piece == null or ember_piece == null or shard_piece == null or flash_piece == null:
		return
	_clip = Control.new()
	_clip.name = "RicochetSlashPlayfieldClip"
	_clip.position = Vector2.ZERO
	_clip.size = GAME_SIZE
	# GRT-045: Control.clip_contents 는 Node2D 자식도 rect 로 자른다. clip_children
	# 마스크 방식은 ADD 블렌드 스프라이트를 못 잘라서 금지다.
	_clip.clip_contents = _clip_enabled
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.visible = false
	add_child(_clip)

	_slots.clear()
	for index in range(SLOT_COUNT):
		var slot := Slot.new()
		slot.index = index
		slot.glow = _new_sprite("RicochetBladeGlow%d" % index, glow_piece, _make_additive_material(), 0)
		slot.glow.offset = Vector2(-BLADE_BACK_OFFSET_PX, 0.0)
		slot.blade_material = ShaderMaterial.new()
		slot.blade_material.shader = BladeShader
		slot.blade_material.set_shader_parameter("flow_time", 0.0)
		slot.blade_material.set_shader_parameter("edge_shimmer", EDGE_SHIMMER)
		slot.blade_material.set_shader_parameter("breath", 1.0)
		slot.blade_material.set_shader_parameter("life_ratio", 1.0)
		slot.blade_material.set_shader_parameter("slip", 0.0)
		slot.blade = _new_sprite("RicochetBlade%d" % index, blade_piece, slot.blade_material, 1)
		slot.blade.offset = Vector2(-BLADE_BACK_OFFSET_PX, 0.0)
		slot.ember_material = _ember_base_material.duplicate() as ParticleProcessMaterial
		slot.embers = _new_particles("RicochetContactEmbers%d" % index, ember_piece, slot.ember_material, EMBER_AMOUNT, 0.20, false, 2)
		slot.release_material = _release_base_material.duplicate() as ParticleProcessMaterial
		slot.release_burst = _new_particles("RicochetReleaseBurst%d" % index, ember_piece, slot.release_material, RELEASE_BURST_AMOUNT, 0.20, true, 2)
		slot.spark_material = _spark_base_material.duplicate() as ParticleProcessMaterial
		slot.sparks = _new_particles("RicochetReflectSparks%d" % index, ember_piece, slot.spark_material, SPARK_AMOUNT, 0.22, true, 2)
		_slots.append(slot)

	_burst_material = _burst_base_material.duplicate() as ParticleProcessMaterial
	_burst = _new_particles("RicochetBossBurst", shard_piece, _burst_material, BURST_AMOUNT, 0.24, true, 3)
	_burst_back_material = _burst_base_material.duplicate() as ParticleProcessMaterial
	_burst_back_material.spread = 40.0
	_burst_back_material.initial_velocity_min = 160.0
	_burst_back_material.initial_velocity_max = 260.0
	_burst_back = _new_particles("RicochetBossBurstBack", shard_piece, _burst_back_material, BURST_BACK_AMOUNT, 0.22, true, 3)
	_flash = _new_sprite("RicochetBossFlash", flash_piece, _make_additive_material(), 4)
	_flash.modulate = Color(1.0, 0.62, 0.48, 0.0)
	_built = true


func _new_sprite(node_name: String, texture: Texture2D, material: Material, layer_z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = true
	sprite.texture = texture
	sprite.material = material
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.z_index = layer_z
	sprite.visible = false
	_clip.add_child(sprite)
	return sprite


func _new_particles(node_name: String, texture: Texture2D, process_material: ParticleProcessMaterial, amount: int, lifetime: float, one_shot: bool, layer_z: int) -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = node_name
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = one_shot
	particles.explosiveness = 1.0 if one_shot else 0.0
	particles.randomness = 0.6
	# 불티/파편은 지나간 자리에 남아야 하므로 월드 좌표다.
	particles.local_coords = false
	particles.use_fixed_seed = true
	particles.seed = PARTICLE_SEED_BASE
	particles.visibility_rect = Rect2(-400.0, -400.0, 800.0, 800.0)
	particles.texture = texture
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	particles.process_material = process_material
	particles.material = _make_additive_material()
	particles.emitting = false
	particles.z_index = layer_z
	_clip.add_child(particles)
	return particles


static func _clear_particles(particles: GPUParticles2D) -> void:
	# restart() 는 방출을 켜므로 바로 끈다: 잔여 입자만 지워지고 새 방출은 없다.
	particles.restart()
	particles.emitting = false


static func _make_additive_material() -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return material


static func _build_color_ramp(offsets: PackedFloat32Array, colors: PackedColorArray) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = offsets
	gradient.colors = colors
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	ramp.width = 64
	return ramp


static func _build_scale_curve(start: float, finish: float) -> CurveTexture:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, start))
	curve.add_point(Vector2(1.0, finish))
	var texture := CurveTexture.new()
	texture.curve = curve
	texture.width = 64
	return texture


# 접촉 불티: 흰빛→붉음, 1.5→0.5px, 중력 0, 60~180px/s, 알파 0.9→0. 8px 조각 심은 ~2.5px.
static func _build_ember_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = 2.0
	material.direction = Vector3(-1.0, 0.0, 0.0)
	material.spread = 50.0
	material.initial_velocity_min = 60.0
	material.initial_velocity_max = 180.0
	material.gravity = Vector3.ZERO
	material.lifetime_randomness = 0.30
	material.damping_min = 40.0
	material.damping_max = 90.0
	material.scale_min = 0.55
	material.scale_max = 0.65
	material.scale_curve = _build_scale_curve(1.0, 0.33)
	material.color_ramp = _build_color_ramp(
		PackedFloat32Array([0.0, 0.35, 1.0]),
		PackedColorArray([
			Color(1.0, 0.86, 0.72, 0.9),
			Color(1.0, 0.42, 0.34, 0.6),
			Color(0.62, 0.10, 0.10, 0.0),
		])
	)
	return material


# 이탈/해제 one-shot: 불티와 같은 결, 조금 더 세게 튄다.
static func _build_release_material() -> ParticleProcessMaterial:
	var material := _build_ember_material()
	material.initial_velocity_min = 110.0
	material.initial_velocity_max = 240.0
	material.spread = 65.0
	material.scale_min = 0.65
	material.scale_max = 0.85
	return material


# 벽 반사 스파크: 반사 법선 반구, 140~260px/s, 3→1px, 알파 0.7→0, 코어 붉음→흰빛 끝.
static func _build_spark_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = 3.0
	material.direction = Vector3(1.0, 0.0, 0.0)
	material.spread = 60.0
	material.initial_velocity_min = 140.0
	material.initial_velocity_max = 260.0
	material.gravity = Vector3.ZERO
	material.lifetime_randomness = 0.20
	material.damping_min = 60.0
	material.damping_max = 140.0
	material.scale_min = 1.1
	material.scale_max = 1.3
	material.scale_curve = _build_scale_curve(1.0, 0.33)
	material.color_ramp = _build_color_ramp(
		PackedFloat32Array([0.0, 0.55, 1.0]),
		PackedColorArray([
			Color(1.0, 0.42, 0.34, 0.7),
			Color(1.0, 0.70, 0.58, 0.45),
			Color(1.0, 0.92, 0.84, 0.0),
		])
	)
	return material


# 보스 적중 파편: 진행 방향 반구 120도, 260~520px/s, 짧고 강한 줄기(머리 백열→붉음→어두운 붉음),
# 약한 감속. 파편 조각(8x24)은 align_y 로 속도 방향에 정렬한다. 은은함의 예외 구간이라 머리는
# 백열이지만 0.24초 안에 전부 사라진다.
static func _build_burst_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = 6.0
	material.direction = Vector3(1.0, 0.0, 0.0)
	material.spread = 60.0
	material.initial_velocity_min = 260.0
	material.initial_velocity_max = 520.0
	material.gravity = Vector3.ZERO
	material.lifetime_randomness = 0.33
	material.damping_min = 8.0
	material.damping_max = 8.0
	material.particle_flag_align_y = true
	material.scale_min = 0.90
	material.scale_max = 1.35
	material.scale_curve = _build_scale_curve(1.0, 0.30)
	material.color_ramp = _build_color_ramp(
		PackedFloat32Array([0.0, 0.25, 0.60, 1.0]),
		PackedColorArray([
			Color(1.0, 0.96, 0.92, 1.0),
			Color(1.0, 0.62, 0.48, 1.0),
			Color(0.95, 0.30, 0.22, 0.8),
			Color(0.50, 0.06, 0.05, 0.0),
		])
	)
	return material


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback
