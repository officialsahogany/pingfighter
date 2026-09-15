extends Node2D

# 필러 HUD 구슬 내부 액체 셰이더 호스트 (피드백23-E1).
#
# 왜 오프스크린인가 (중요):
#   배틀 씬은 단일 Node2D `_draw` 다. 액체는 그 즉시 드로우의 중간 단계 —
#   아틀라스 셀 위, 유리 하이라이트 / 종 / 개수 글자 아래 — 에 들어가야 한다.
#   그런데 셰이더는 CanvasItem 의 material 로만 걸리므로 `canvas.draw_*` 한 줄에
#   붙일 수 없고, 별도 노드로 띄우면 z 를 어떻게 잡아도 그 사이에 끼지 못한다.
#   아틀라스와 개수 글자가 같은 캔버스 아이템의 커맨드라서, 아틀라스보다 위인
#   z 는 글자보다도 위다 (= 글자를 덮는다).
#   그래서 액체를 오프스크린 SubViewport 에 그리고, 렌더러가 원래 그리던 그
#   자리에서 `draw_texture_rect_region` 으로 블릿한다. 드로우 순서가 정확히
#   보존되고, 셰이더도 그대로 쓴다.
#
# 비용: 렌더 타깃 1개(슬롯 4칸 스트립). 이전 CPU 경로는 구슬당 폴리곤 1 +
# 폴리라인 3 + 원 2 였고, 이제 구슬당 블릿 1회다.
#
# 슬롯 상태는 인덱스가 아니라 `slot_key` 로 기억한다. 출렁임(sloshing)은 채움이
# 떨어진 순간을 잡아 0.4초 감쇠시키는 표시 전용 상태라서, 호출 순서가 바뀌어도
# 플레이어 / 보스 / 기력이 서로의 출렁임을 물려받으면 안 된다.
#
# 한 프레임 지연: 뷰포트 내용은 다음 프레임 블릿에 반영될 수 있다. 액체는 느리게
# 움직이는 표시 전용 요소라 감지되지 않으며, 게임플레이 상태를 읽지 않는다.

const LIQUID_SHADER := preload("res://shaders/hud/pillar_orb_liquid.gdshader")
const PillarOrbLiquidRouteReceipt := preload("res://scripts/hud/pillar_orb_liquid_route_receipt.gd")

const MAX_SLOTS := 4
# 슬롯 한 칸의 오프스크린 해상도. 라이브 최대 구슬 반경(1440p 에서 약 121px)에
# 쿼드 여유 1.08 을 곱한 262px 보다 크게 잡아 업스케일이 생기지 않게 한다.
const SLOT_RESOLUTION := 288
# 쿼드 반폭 = 액체 반경 * QUAD_RADIUS_FACTOR. 프레넬 림과 표면 하이라이트가
# 쿼드 가장자리에 잘리지 않을 만큼만 여유를 둔다.
const QUAD_RADIUS_FACTOR := 1.08
# 토큰 소비 출렁임 길이 (지시문 E1-3).
const SLOSH_DURATION_SEC := 0.4
# 이만큼 넘게 채움이 줄면 출렁임을 시작한다. 게이지의 부드러운 하강 램프가
# 매 프레임 출렁임을 재점화하지 않도록 하는 문턱이다.
const SLOSH_TRIGGER_DROP := 0.06

static var _prewarmed: bool = false
static var _shader_ready: bool = false
static var _white_texture: Texture2D = null

var _viewport: SubViewport = null
var _slots: Array[Sprite2D] = []
var _slot_count: int = 0
# GRT-030: 슬롯 인덱스는 안정한 신원이 아니다. 청구 순서로 배정하면
# 비어 있는 구슬이 청구를 건너뛴 프레임에 다음 구슬이 그 자리를 물려받고,
# 오프스크린은 캔버스 블릿보다 먼저 렌더되므로 한 프레임 동안 남의 액체가
# 보인다. 키마다 인덱스를 고정한다.
var _slot_index_by_key: Dictionary = {}
var _frame_keys: Dictionary = {}
var _slot_state: Dictionary = {}
var _slot_regions: Dictionary = {}
# 외부 요청 출렁임(HUD 범퍼 눌림 방출 등): 다음 sync_slot 의 표시 시계에서 시작한다.
var _pending_slosh: Dictionary = {}


# 채움 변화와 무관하게 슬롯 액체를 한 번 출렁이게 한다. 표시 전용.
func request_slosh(slot_key: String) -> void:
	_pending_slosh[slot_key] = true


# 부트 / 로딩 프리웜에서 호출한다. 셰이더 리소스와 흰 텍스처를 미리 확보해
# 첫 전투 프레임에서 동기 로드가 일어나지 않게 한다 (GRT-063 소유자 등록).
static func prewarm_assets() -> void:
	if _prewarmed:
		return
	_shader_ready = LIQUID_SHADER is Shader
	_get_or_create_white_texture()
	_prewarmed = true


static func build_pipeline_status() -> Dictionary:
	prewarm_assets()
	return {
		"pillar_orb_liquid_shader_ready": _shader_ready,
		"pillar_orb_liquid_max_slots": MAX_SLOTS,
		"pillar_orb_liquid_white_texture_ready": _white_texture != null,
		"pillar_orb_liquid_slosh_duration_sec": SLOSH_DURATION_SEC,
		"pillar_orb_liquid_slot_resolution": SLOT_RESOLUTION,
	}


static func is_shader_ready() -> bool:
	prewarm_assets()
	return _shader_ready


static func _get_or_create_white_texture() -> Texture2D:
	if _white_texture != null:
		return _white_texture
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_white_texture = ImageTexture.create_from_image(img)
	return _white_texture


func _ready() -> void:
	# 호스트 자체는 아무것도 그리지 않는다. 오프스크린 뷰포트만 소유하므로
	# 캔버스 드로우 순서에 개입하지 않는다.
	_build_slot_pool()


func begin_frame() -> void:
	_frame_keys.clear()


# 한 구슬의 액체를 오프스크린 슬롯에 그린다. 슬롯을 잡았으면 true 를 돌려주며,
# 호출자는 이어서 `get_slot_draw_spec(slot_key)` 로 블릿한다. false 면 호출자가
# 기존 CPU 경로를 그린다.
func sync_slot(
	slot_key: String,
	_center: Vector2,
	window_radius: float,
	fill_ratio: float,
	elapsed: float,
	palette: Dictionary,
	detail_scale: float
) -> bool:
	if not is_shader_ready():
		return false
	if _slot_count == 0:
		_build_slot_pool()
	if _viewport == null:
		return false
	var slot_index: int = _claim_slot_index(slot_key)
	if slot_index < 0:
		return false
	var slot: Sprite2D = _slots[slot_index]
	if slot == null:
		return false
	var clamped_fill: float = clampf(fill_ratio, 0.0, 1.0)
	var safe_radius: float = maxf(2.0, window_radius)
	var slosh: float = _advance_slosh(slot_key, clamped_fill, elapsed)
	var mat: ShaderMaterial = slot.material as ShaderMaterial
	if mat == null:
		return false
	slot.visible = clamped_fill > 0.0
	_slot_regions[slot_key] = Rect2(
		float(slot_index * SLOT_RESOLUTION),
		0.0,
		float(SLOT_RESOLUTION),
		float(SLOT_RESOLUTION)
	)
	mat.set_shader_parameter("fill_ratio", clamped_fill)
	mat.set_shader_parameter("elapsed", elapsed)
	mat.set_shader_parameter("window_radius_norm", 1.0 / QUAD_RADIUS_FACTOR)
	mat.set_shader_parameter("top_color", _palette_color(palette, "top", Color(0.98, 0.46, 0.36, 1.0)))
	mat.set_shader_parameter("bottom_color", _palette_color(palette, "bottom", Color(0.42, 0.10, 0.12, 1.0)))
	mat.set_shader_parameter("glow_color", _palette_color(palette, "glow", Color(1.0, 0.78, 0.70, 1.0)))
	mat.set_shader_parameter("wave_amp_norm", 0.10)
	mat.set_shader_parameter("detail_scale", clampf(detail_scale, 0.0, 1.0))
	mat.set_shader_parameter("bubble_count", 3.0 + 2.0 * clampf(detail_scale, 0.0, 1.0))
	mat.set_shader_parameter("slosh_amount", slosh)
	mat.set_shader_parameter("slosh_tilt", 0.22)
	mat.set_shader_parameter("rim_gain", 1.0)
	# 알리아싱 폭은 화면에 찍히는 반경 기준으로 잡는다. 오프스크린 해상도가
	# 아니라 블릿 대상 크기가 최종 픽셀 밀도를 정하기 때문이다.
	mat.set_shader_parameter("pixel_norm", clampf(1.0 / safe_radius, 0.0005, 0.2))
	_frame_keys[slot_key] = true
	PillarOrbLiquidRouteReceipt.record_shader(slot_key)
	return true


# 렌더러가 원래 액체를 그리던 자리에서 이걸로 블릿한다. 드로우 순서 보존.
func get_slot_draw_spec(slot_key: String) -> Dictionary:
	if _viewport == null:
		return {}
	var region_value: Variant = _slot_regions.get(slot_key, null)
	if not (region_value is Rect2):
		return {}
	var texture: Texture2D = _viewport.get_texture()
	if texture == null:
		return {}
	return {"texture": texture, "region": region_value}


func end_frame() -> void:
	# 이번 프레임에 동기화되지 않은 키의 슬롯만 숨긴다. 인덱스 범위로 자르면
	# 키-인덱스 고정과 어긋난다.
	for key_variant in _slot_index_by_key.keys():
		var key: String = str(key_variant)
		if _frame_keys.has(key):
			continue
		var index: int = int(_slot_index_by_key[key])
		if index >= 0 and index < _slot_count and _slots[index] != null:
			_slots[index].visible = false


func set_active(value: bool) -> void:
	visible = value
	if _viewport != null:
		_viewport.render_target_update_mode = (
			SubViewport.UPDATE_ALWAYS if value else SubViewport.UPDATE_DISABLED
		)
	if not value:
		_slot_regions.clear()
		for slot in _slots:
			if slot != null:
				slot.visible = false


func tear_down(_deferred: bool = true) -> void:
	_slot_state.clear()
	_slot_regions.clear()
	_slot_index_by_key.clear()
	_frame_keys.clear()
	# `deferred` 는 호환용으로 남기지만 동기 해제는 하지 않는다. 자기 메서드
	# 안에서 self 를 free 하면 그 호출 동안 객체가 잠겨 있어 Godot 이 거부한다
	# ("Object is locked and can't be freed" / "Attempted to free a locked
	# object"). 실제로 씰과 캡처 도구 양쪽에서 났다. 동기 해제가 필요한 호출자는
	# 직접 remove_child 후 free 한다.
	queue_free()


func get_slot_debug_state(slot_key: String) -> Dictionary:
	var entry: Variant = _slot_state.get(slot_key, null)
	return (entry as Dictionary).duplicate() if entry is Dictionary else {}


func get_offscreen_debug_state() -> Dictionary:
	return {
		"viewport_ready": _viewport != null,
		"viewport_size": _viewport.size if _viewport != null else Vector2i.ZERO,
		"slot_count": _slot_count,
		"claimed_this_frame": _frame_keys.size(),
		"slot_index_by_key": _slot_index_by_key.duplicate(),
	}


func _build_slot_pool() -> void:
	if _slot_count > 0:
		return
	_viewport = SubViewport.new()
	_viewport.name = "OrbLiquidOffscreen"
	_viewport.size = Vector2i(SLOT_RESOLUTION * MAX_SLOTS, SLOT_RESOLUTION)
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	var tex: Texture2D = _get_or_create_white_texture()
	var tex_w: float = float(tex.get_width()) if tex != null else 4.0
	for i in range(MAX_SLOTS):
		var slot := Sprite2D.new()
		slot.name = "OrbLiquidSlot%d" % i
		slot.texture = tex
		slot.centered = true
		slot.visible = false
		# 슬롯 칸 정중앙에 칸 크기로 배치한다. 블릿이 이 칸을 대상 사각형으로
		# 늘리므로 오프스크린 해상도와 화면 크기가 분리된다.
		slot.position = Vector2(
			float(i) * float(SLOT_RESOLUTION) + float(SLOT_RESOLUTION) * 0.5,
			float(SLOT_RESOLUTION) * 0.5
		)
		if tex_w > 0.0:
			slot.scale = Vector2.ONE * (float(SLOT_RESOLUTION) / tex_w)
		var mat := ShaderMaterial.new()
		mat.shader = LIQUID_SHADER
		slot.material = mat
		_viewport.add_child(slot)
		_slots.append(slot)
	_slot_count = MAX_SLOTS


# 키마다 오프스크린 슬롯 인덱스를 한 번 배정하고 그대로 유지한다 (GRT-030).
func _claim_slot_index(slot_key: String) -> int:
	var stored: Variant = _slot_index_by_key.get(slot_key, null)
	if stored is int and int(stored) >= 0 and int(stored) < _slot_count:
		return int(stored)
	var used: Dictionary = {}
	for value in _slot_index_by_key.values():
		used[int(value)] = true
	for index in range(_slot_count):
		if not used.has(index):
			_slot_index_by_key[slot_key] = index
			return index
	return -1


# 채움이 SLOSH_TRIGGER_DROP 넘게 떨어진 프레임에 출렁임을 재점화하고,
# 그 뒤 SLOSH_DURATION_SEC 동안 1 -> 0 으로 감쇠시킨다.
func _advance_slosh(slot_key: String, fill_ratio: float, elapsed: float) -> float:
	var entry: Dictionary = {}
	var stored: Variant = _slot_state.get(slot_key, null)
	if stored is Dictionary:
		entry = stored
	var last_fill: float = float(entry.get("fill", fill_ratio))
	var slosh_start: float = float(entry.get("slosh_start", -1000.0))
	if last_fill - fill_ratio > SLOSH_TRIGGER_DROP or _pending_slosh.has(slot_key):
		slosh_start = elapsed
		_pending_slosh.erase(slot_key)
	entry["fill"] = fill_ratio
	entry["slosh_start"] = slosh_start
	_slot_state[slot_key] = entry
	var age: float = elapsed - slosh_start
	if age < 0.0 or age >= SLOSH_DURATION_SEC:
		return 0.0
	return clampf(1.0 - age / SLOSH_DURATION_SEC, 0.0, 1.0)


func _palette_color(palette: Dictionary, key: String, fallback: Color) -> Color:
	var value: Variant = palette.get(key, fallback)
	return value if value is Color else fallback
