extends RefCounted

const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const WardTextureCache := preload(
	"res://scripts/characters/perk_fusion_spellbreaker_ward_texture_cache.gd"
)

const BYPRODUCT_ID := "spellbreaker_guard"
const TRIGGER_CHANCE := 0.12
const DURATION_SEC := 5.0
const ACTIVATION_FLASH_SEC := 0.42
const PARRY_FLASH_SEC := 0.48
const PLAYER_SIZE_FALLBACK := Vector2(155.0, 50.0)

# 마법진 겹 상수. 결계는 5초 상시 연출이고 8종 보스 배선 이후 발동 빈도가
# 올랐으므로, 유지 겹은 낮은 알파로 은은하게 돌고 발동/파열 순간만 밝다.
const WARD_RADIUS := 74.0
const SIGIL_OUTER_EXTENT := 2.06
const SIGIL_INNER_EXTENT := 1.32
const SIGIL_OUTER_SPIN := 0.30
const SIGIL_INNER_SPIN := -0.47
const RUNE_PLATE_COUNT := 8
const RUNE_PLATE_SIZE := 34.0
const TALISMAN_COUNT := 6
const TALISMAN_SIZE := Vector2(17.0, 34.0)
const HALO_LAYERS := 3
const PHASE_WRAP_SEC := 3600.0

# 회전 쿼드 UV 는 항상 정규화 0..1 이다(GRT-033: 비정규화 UV = 보이지 않는 쿼드).
# PackedVector2Array 생성자는 상수식이 아니라 static var 로 둔다.
static var QUAD_UVS := PackedVector2Array([
	Vector2(0.0, 0.0),
	Vector2(1.0, 0.0),
	Vector2(1.0, 1.0),
	Vector2(0.0, 1.0),
])

const WARD_HALO_TINTS: Array[Color] = [
	Color(0.46, 0.40, 1.0),
	Color(0.26, 0.84, 1.0),
	Color(0.86, 0.98, 1.0),
]
const WARD_HALO_EXTENT_SCALES: Array[float] = [3.05, 1.92, 0.96]
const WARD_HALO_ALPHAS: Array[float] = [0.085, 0.125, 0.185]
# 파열광은 "선"이 아니라 빛기둥이다. 바깥 겹이 얇고 어두우면 밝은 코어만 남아
# 싸구려 스트로크로 읽힌다(1차 캡처 반려 사유) — 폭·알파를 실체 있는 값으로 올린다.
const PARRY_BEAM_WIDTHS: Array[float] = [74.0, 44.0, 23.0, 9.5]
const PARRY_BEAM_ALPHAS: Array[float] = [0.15, 0.33, 0.62, 0.94]
const PARRY_BEAM_TINTS: Array[Color] = [
	Color(0.50, 0.42, 1.0),
	Color(0.38, 0.60, 1.0),
	Color(0.44, 0.94, 1.0),
	Color(0.94, 0.99, 1.0),
]

var _remaining_sec := 0.0
var _activation_flash_sec := 0.0
var _parry_flash_sec := 0.0
var _elapsed_sec := 0.0
var _player_center := Vector2(380.0, 700.0)
var _last_parry_pos := Vector2.ZERO
var _last_roll_unit := -1.0
var _last_skill_id := ""
var _last_skill_label := ""
var _trigger_count := 0
var _parry_count := 0
var _quad_points := PackedVector2Array([
	Vector2.ZERO,
	Vector2.ZERO,
	Vector2.ZERO,
	Vector2.ZERO,
])
var _quad_colors := PackedColorArray([
	Color.WHITE,
	Color.WHITE,
	Color.WHITE,
	Color.WHITE,
])


func try_activate(owned_ids: Variant, roll_unit: float, player_center: Vector2) -> Dictionary:
	var result := {
		"rolled": false,
		"triggered": false,
		"chance": TRIGGER_CHANCE,
		"duration_sec": DURATION_SEC,
	}
	if not _owns_byproduct(owned_ids) or is_active():
		return result
	_last_roll_unit = clampf(roll_unit, 0.0, 1.0)
	result["rolled"] = true
	result["roll_unit"] = _last_roll_unit
	if _last_roll_unit >= TRIGGER_CHANCE:
		return result
	_remaining_sec = DURATION_SEC
	_activation_flash_sec = ACTIVATION_FLASH_SEC
	_player_center = player_center
	_trigger_count += 1
	result["triggered"] = true
	return result


func advance(delta: float, owner: Object = null) -> void:
	var safe_delta := maxf(0.0, delta)
	_remaining_sec = maxf(0.0, _remaining_sec - safe_delta)
	if _remaining_sec <= 0.0001:
		_remaining_sec = 0.0
	_activation_flash_sec = maxf(0.0, _activation_flash_sec - safe_delta)
	_parry_flash_sec = maxf(0.0, _parry_flash_sec - safe_delta)
	if has_visible_effects():
		_elapsed_sec = fposmod(_elapsed_sec + safe_delta, PHASE_WRAP_SEC)
	if owner != null:
		_player_center = _read_player_center(owner)


func is_active() -> bool:
	return _remaining_sec > 0.0


func try_parry(skill_id: String, skill_label: String, impact_pos: Vector2) -> Dictionary:
	var result := {
		"parried": false,
		"remaining_sec": _remaining_sec,
	}
	if not is_active():
		return result
	_last_skill_id = skill_id.strip_edges()
	_last_skill_label = skill_label.strip_edges()
	_last_parry_pos = impact_pos if impact_pos != Vector2.ZERO else _player_center
	_parry_flash_sec = PARRY_FLASH_SEC
	_parry_count += 1
	result["parried"] = true
	result["remaining_sec"] = _remaining_sec
	result["skill_id"] = _last_skill_id
	return result


func reset_round() -> void:
	_remaining_sec = 0.0
	_activation_flash_sec = 0.0
	_parry_flash_sec = 0.0
	_last_parry_pos = Vector2.ZERO
	_last_roll_unit = -1.0
	_last_skill_id = ""
	_last_skill_label = ""


func reset_all() -> void:
	reset_round()
	_trigger_count = 0
	_parry_count = 0
	_elapsed_sec = 0.0


func has_visible_effects() -> bool:
	return is_active() or _activation_flash_sec > 0.0 or _parry_flash_sec > 0.0


# 분리형 셰이더·파티클 호스트가 읽는 프레임 스냅샷. 논리 가시성이 false 여도
# 드로어는 이 스냅샷을 매 프레임 보내 호스트를 끈다.
func get_ward_fx_snapshot() -> Dictionary:
	return {
		"active": is_active(),
		"visible_effects": has_visible_effects(),
		"ward_center": _player_center,
		"ward_radius": WARD_RADIUS,
		"elapsed_seconds": _elapsed_sec,
		"spin": _elapsed_sec * SIGIL_OUTER_SPIN,
		"life_ratio": clampf(_remaining_sec / DURATION_SEC, 0.0, 1.0),
		"intensity": 0.86 + 0.34 * clampf(_parry_flash_sec / PARRY_FLASH_SEC, 0.0, 1.0),
		"activation_serial": _trigger_count,
		"parry_serial": _parry_count,
		"visual_route": get_visual_route(),
	}


# 조각이 프리웜되지 않은 환경(프리웜 소유자 부재·테스트 강제 실패)에서는
# 결계가 통째로 사라지면 안 되므로 최소 프리미티브 폴백을 남긴다. 생산 경로는
# 항상 baked_fragments 여야 하고, 씰이 그것을 확인한다(GRT-063).
func get_visual_route() -> String:
	if _has_baked_fragments():
		return "baked_fragments"
	return "fallback_primitives"


func draw(canvas: CanvasItem, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if canvas == null or not has_visible_effects():
		return
	var center := _player_center + shake_offset
	if not _has_baked_fragments():
		_draw_fallback(canvas, center)
		return
	var life_ratio := clampf(_remaining_sec / DURATION_SEC, 0.0, 1.0)
	# 결계가 꺼진 뒤에도 파열 잔광은 남는다. 유지 겹은 그때 알파 0 이다.
	var body_gain: float = 0.0
	if is_active():
		body_gain = clampf(life_ratio * 3.4, 0.0, 1.0)
	if body_gain > 0.0:
		_draw_ward_halo(canvas, center, body_gain)
		_draw_sigil_discs(canvas, center, body_gain)
		_draw_rune_plates(canvas, center, body_gain)
		_draw_talisman_orbit(canvas, center, body_gain)
	if _activation_flash_sec > 0.0:
		_draw_activation_burst(canvas, center)
	if _parry_flash_sec > 0.0:
		_draw_parry_break(canvas, center, _last_parry_pos + shake_offset)


func get_snapshot() -> Dictionary:
	return {
		"spellbreaker_guard_active": is_active(),
		"spellbreaker_guard_remaining_sec": _remaining_sec,
		"spellbreaker_guard_last_roll_unit": _last_roll_unit,
		"spellbreaker_guard_last_skill_id": _last_skill_id,
		"spellbreaker_guard_last_skill_label": _last_skill_label,
		"spellbreaker_guard_trigger_count": _trigger_count,
		"spellbreaker_guard_parry_count": _parry_count,
		"spellbreaker_guard_vfx_active": has_visible_effects(),
		"spellbreaker_guard_visual_route": get_visual_route(),
	}


# ---------------------------------------------------------------------------
# 마법진 겹
# ---------------------------------------------------------------------------

# 광대 후광 3겹(자수정 -> 청록 -> 백금). 채움만 쓰고 둘레선은 긋지 않는다.
func _draw_ward_halo(canvas: CanvasItem, center: Vector2, gain: float) -> void:
	var halo: Texture2D = WardTextureCache.get_texture("halo")
	if halo == null:
		return
	var breath := 0.90 + 0.10 * sin(_elapsed_sec * 2.05)
	for layer_index in range(HALO_LAYERS):
		var tint: Color = WARD_HALO_TINTS[layer_index]
		var extent: float = WARD_RADIUS * WARD_HALO_EXTENT_SCALES[layer_index] * breath
		var alpha: float = WARD_HALO_ALPHAS[layer_index] * gain
		_draw_piece(
			canvas,
			halo,
			center,
			Vector2(extent, extent),
			0.0,
			Color(tint.r, tint.g, tint.b, alpha)
		)


# 진법 원반 두 겹이 서로 반대로 돈다. 조각 자체가 팔괘 효·방사 쐐기·채움 띠를
# 이미 품고 있으므로 여기서는 회전 쿼드와 밝기만 맡는다.
func _draw_sigil_discs(canvas: CanvasItem, center: Vector2, gain: float) -> void:
	var disc: Texture2D = WardTextureCache.get_texture("sigil_disc")
	if disc == null:
		return
	var pulse := 0.5 + 0.5 * sin(_elapsed_sec * 3.1)
	var outer_extent := WARD_RADIUS * SIGIL_OUTER_EXTENT * (0.985 + 0.015 * pulse)
	var inner_extent := WARD_RADIUS * SIGIL_INNER_EXTENT * (1.01 - 0.02 * pulse)
	_draw_piece(
		canvas,
		disc,
		center,
		Vector2(outer_extent, outer_extent),
		_elapsed_sec * SIGIL_OUTER_SPIN,
		Color(0.62, 0.92, 1.0, (0.52 + 0.10 * pulse) * gain)
	)
	_draw_piece(
		canvas,
		disc,
		center,
		Vector2(inner_extent, inner_extent),
		_elapsed_sec * SIGIL_INNER_SPIN,
		Color(0.80, 0.86, 1.0, (0.60 + 0.12 * pulse) * gain)
	)


# 결계 부호판 8자리. 파도처럼 순서대로 밝아져 진법이 "돌고 있다"를 읽힌다.
func _draw_rune_plates(canvas: CanvasItem, center: Vector2, gain: float) -> void:
	var plate: Texture2D = WardTextureCache.get_texture("rune_plate")
	if plate == null:
		return
	var ring_radius := WARD_RADIUS * 0.90
	var drift := _elapsed_sec * 0.17
	for plate_index in range(RUNE_PLATE_COUNT):
		var angle := -PI * 0.5 + TAU * float(plate_index) / float(RUNE_PLATE_COUNT) + drift
		var wave := pow(
			maxf(0.0, sin(_elapsed_sec * 2.35 - float(plate_index) * 0.78)),
			3.0
		)
		var alpha := (0.30 + 0.52 * wave) * gain
		var size := RUNE_PLATE_SIZE * (0.92 + 0.14 * wave)
		_draw_piece(
			canvas,
			plate,
			center + Vector2(cos(angle), sin(angle)) * ring_radius,
			Vector2(size, size),
			angle + PI * 0.5,
			Color(0.74, 0.96, 1.0, alpha)
		)


# 부적 6장이 눕힌 타원 궤도를 돈다. 앞쪽(아래로 오는 쪽)은 크고 밝게, 뒤쪽은
# 작고 어둡게 그려 결계가 몸을 감싼 입체로 읽힌다.
func _draw_talisman_orbit(canvas: CanvasItem, center: Vector2, gain: float) -> void:
	var talisman: Texture2D = WardTextureCache.get_texture("talisman")
	if talisman == null:
		return
	var orbit_x := WARD_RADIUS * 1.24
	var orbit_y := WARD_RADIUS * 0.40
	for talisman_index in range(TALISMAN_COUNT):
		var angle := TAU * float(talisman_index) / float(TALISMAN_COUNT) + _elapsed_sec * 0.62
		var depth := sin(angle)
		var bob := sin(_elapsed_sec * 2.6 + float(talisman_index) * 1.4) * 5.0
		var depth_scale := 0.82 + 0.26 * (depth * 0.5 + 0.5)
		var alpha := (0.34 + 0.42 * (depth * 0.5 + 0.5)) * gain
		_draw_piece(
			canvas,
			talisman,
			center + Vector2(cos(angle) * orbit_x, depth * orbit_y - 6.0 + bob),
			TALISMAN_SIZE * depth_scale,
			sin(_elapsed_sec * 1.9 + float(talisman_index)) * 0.22,
			Color(1.0, 0.97, 0.90, alpha)
		)


# 발동 순간: 결계가 바깥으로 한 번 펼쳐진다. 확장하는 후광 두 겹 + 부호 섬광.
func _draw_activation_burst(canvas: CanvasItem, center: Vector2) -> void:
	var halo: Texture2D = WardTextureCache.get_texture("halo")
	if halo == null:
		return
	var t := clampf(1.0 - _activation_flash_sec / ACTIVATION_FLASH_SEC, 0.0, 1.0)
	var fade := pow(1.0 - t, 1.35)
	var wide := lerpf(WARD_RADIUS * 0.90, WARD_RADIUS * 3.30, t)
	var tight := lerpf(WARD_RADIUS * 0.30, WARD_RADIUS * 1.70, t)
	_draw_piece(
		canvas,
		halo,
		center,
		Vector2(wide, wide),
		0.0,
		Color(0.50, 0.86, 1.0, 0.40 * fade)
	)
	_draw_piece(
		canvas,
		halo,
		center,
		Vector2(tight, tight),
		0.0,
		Color(0.92, 0.99, 1.0, 0.62 * fade)
	)
	var plate: Texture2D = WardTextureCache.get_texture("rune_plate")
	if plate == null:
		return
	var plate_ring := lerpf(WARD_RADIUS * 0.42, WARD_RADIUS * 1.16, t)
	for plate_index in range(RUNE_PLATE_COUNT):
		var angle := -PI * 0.5 + TAU * float(plate_index) / float(RUNE_PLATE_COUNT)
		_draw_piece(
			canvas,
			plate,
			center + Vector2(cos(angle), sin(angle)) * plate_ring,
			Vector2(RUNE_PLATE_SIZE, RUNE_PLATE_SIZE) * (1.0 + t * 0.35),
			angle + PI * 0.5,
			Color(0.88, 0.98, 1.0, 0.72 * fade)
		)


# 파열: 결계에서 쳐낸 스킬 원점까지 뻗는 빛기둥(캡 있는 조각 3겹) + 착탄 후광 +
# 파편 로제트. draw_line 은 캡이 없어 못 쓴다(GRT-055).
func _draw_parry_break(canvas: CanvasItem, center: Vector2, target: Vector2) -> void:
	var beam: Texture2D = WardTextureCache.get_texture("beam")
	var halo: Texture2D = WardTextureCache.get_texture("halo")
	var shard: Texture2D = WardTextureCache.get_texture("shard")
	if beam == null or halo == null or shard == null:
		return
	var t := clampf(1.0 - _parry_flash_sec / PARRY_FLASH_SEC, 0.0, 1.0)
	var fade := pow(1.0 - t, 1.25)
	var span := target - center
	var distance := span.length()
	if distance > 6.0:
		var angle := span.angle()
		var midpoint := center + span * 0.5
		var beam_length := distance + 26.0
		for beam_index in range(PARRY_BEAM_WIDTHS.size()):
			var width: float = PARRY_BEAM_WIDTHS[beam_index] * lerpf(1.0, 0.34, t)
			var tint: Color = PARRY_BEAM_TINTS[beam_index]
			_draw_piece(
				canvas,
				beam,
				midpoint,
				Vector2(beam_length, width),
				angle,
				Color(tint.r, tint.g, tint.b, PARRY_BEAM_ALPHAS[beam_index] * fade)
			)
	var impact := lerpf(WARD_RADIUS * 0.24, WARD_RADIUS * 1.02, t)
	_draw_piece(
		canvas,
		halo,
		target,
		Vector2(impact, impact),
		0.0,
		Color(0.72, 0.62, 1.0, 0.70 * fade)
	)
	_draw_piece(
		canvas,
		halo,
		target,
		Vector2(impact * 0.52, impact * 0.52),
		0.0,
		Color(0.94, 0.99, 1.0, 0.88 * fade)
	)
	var rosette := lerpf(6.0, 52.0, t)
	for shard_index in range(7):
		var shard_angle := TAU * float(shard_index) / 7.0 + t * 0.6
		_draw_piece(
			canvas,
			shard,
			target + Vector2(cos(shard_angle), sin(shard_angle)) * rosette,
			Vector2(30.0, 11.0) * (1.0 - t * 0.42),
			shard_angle,
			Color(0.86, 0.98, 1.0, 0.90 * fade)
		)


# 조각 쿼드 하나. 회전은 정점에서 처리하므로 draw_set_transform 을 건드리지
# 않는다(캔버스 변환 누수 금지). UV 는 정규화 0..1 이다(GRT-033).
func _draw_piece(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	size: Vector2,
	rotation_rad: float,
	color: Color
) -> void:
	if texture == null or color.a <= 0.002:
		return
	var half_x := size.x * 0.5
	var half_y := size.y * 0.5
	var cs := cos(rotation_rad)
	var sn := sin(rotation_rad)
	var axis_x := Vector2(cs, sn) * half_x
	var axis_y := Vector2(-sn, cs) * half_y
	_quad_points[0] = center - axis_x - axis_y
	_quad_points[1] = center + axis_x - axis_y
	_quad_points[2] = center + axis_x + axis_y
	_quad_points[3] = center - axis_x + axis_y
	_quad_colors[0] = color
	_quad_colors[1] = color
	_quad_colors[2] = color
	_quad_colors[3] = color
	# draw_colored_polygon 은 호출마다 폴리곤을 삼각분할한다(실측 12.7us/쿼드).
	# draw_primitive 는 4점을 쿼드로 바로 올려 분할이 없다.
	canvas.draw_primitive(_quad_points, _quad_colors, QUAD_UVS, texture)


# 프리웜 미완 안전망. 생산 경로에서는 절대 여기 오면 안 된다.
func _draw_fallback(canvas: CanvasItem, center: Vector2) -> void:
	if is_active():
		var pulse := 0.5 + 0.5 * sin(_remaining_sec * 7.4)
		var radius := WARD_RADIUS - 5.0 + pulse * 4.0
		canvas.draw_circle(center, radius, Color(0.20, 0.94, 1.0, 0.10 + 0.05 * pulse))
		canvas.draw_circle(center, radius * 0.42, Color(0.72, 0.96, 1.0, 0.30 + 0.10 * pulse))
	if _activation_flash_sec > 0.0:
		var activation_t := 1.0 - _activation_flash_sec / ACTIVATION_FLASH_SEC
		canvas.draw_circle(
			center,
			lerpf(34.0, 94.0, activation_t),
			Color(0.72, 0.96, 1.0, 0.34 * (1.0 - activation_t))
		)
	if _parry_flash_sec > 0.0:
		var parry_t := 1.0 - _parry_flash_sec / PARRY_FLASH_SEC
		canvas.draw_circle(
			_last_parry_pos,
			lerpf(12.0, 48.0, parry_t),
			Color(0.86, 0.68, 1.0, 0.60 * (1.0 - parry_t))
		)


func _has_baked_fragments() -> bool:
	return (
		WardTextureCache.get_texture("sigil_disc") != null
		and WardTextureCache.get_texture("rune_plate") != null
		and WardTextureCache.get_texture("talisman") != null
		and WardTextureCache.get_texture("halo") != null
		and WardTextureCache.get_texture("shard") != null
		and WardTextureCache.get_texture("beam") != null
	)


func _read_player_center(owner: Object) -> Vector2:
	var size := Vector2(
		maxf(1.0, float(BattleSceneOwnerReader.get_value(owner, "player_paddle_width", PLAYER_SIZE_FALLBACK.x))),
		maxf(1.0, float(BattleSceneOwnerReader.get_value(owner, "player_paddle_height", PLAYER_SIZE_FALLBACK.y)))
	)
	var pos := BattleSceneOwnerReader.get_vector2(owner, "player_pos", _player_center - size * 0.5)
	return pos + size * 0.5


func _owns_byproduct(owned_ids: Variant) -> bool:
	match typeof(owned_ids):
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY:
			return BYPRODUCT_ID in owned_ids
		TYPE_DICTIONARY:
			var lookup: Dictionary = owned_ids as Dictionary
			return lookup.has(BYPRODUCT_ID) and bool(lookup.get(BYPRODUCT_ID, false))
	return false
