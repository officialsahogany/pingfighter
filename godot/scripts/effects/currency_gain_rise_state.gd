extends RefCounted

# 피드백28 D2(2026-09-17): 무혼·금화·불씨를 얻는 순간 캐릭터(플레이어 패들) 주변에서 가는 빛줄기가 위로 솟구치고
# 잔별이 반짝이는 획득 연출(참고 영상: 세로 광선 막대 + 4각 반짝임). 색은 종류별: 무혼 보라·금화 노랑·불씨 파랑.
# 피드백29-13(2026-09-18) v2: "직선 몇 개" 로 읽히던 것을 고급스럽게 —
#  - 몸을 감싸는 오오라: 프리베이크 소프트 글로우 텍스처 3겹(바깥 옅은 타원·안쪽 밝은 타원·발치 고리)이 부풀며 떠오르다 사라진다.
#  - 줄기 16개: 폭·높이가 제각각인 그라데이션 띠(아래 밝은 심 → 위 투명) + 뒤의 넓은 발광 띠 + 머리의 반짝이는 글린트.
#  - 더 빠르게: 수명 0.95→0.62초, 상승 150~280→330~600px/s, 지연 0.28→0.16초, 잔별 상승도 3배.
# 순수 표시 모델(전장 좌표, 벽시계 기준). 게임플레이 RNG 를 건드리지 않는다(독립 RandomNumberGenerator).
# 컨테이너는 고정 풀(PackedArray)이라 그리기/재생 경로에서 할당이 없다. 라운드 리셋·서브 대기에서 clear().
# 텍스처는 부트 프리웜(impact_flare_texture_cache)에서 온 것만 쓴다 — 드로우 경로에서 굽지 않는다(GRT-003).
# 코덱스 리뷰 P2(2026-09-18): 가산 합성은 재질을 유지하는 전용 CanvasItem(currency_gain_rise_fx_host)이 담당한다.
# 줄기·잔별·글린트(앞 겹)는 호스트 레이어가 draw(..., false, true) 로 그리고, 오오라(뒤 겹)는 즉시 드로우 캔버스의
# lingpet_body_draw 훅 자리에서 draw_aura 로 그린다. 이 모듈은 캔버스 재질을 만지지 않는다.

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const FxHost := preload("res://scripts/effects/currency_gain_rise_fx_host.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const FX_HOST_NAME := FxHost.HOST_NAME

const KIND_MUHON := "muhon"
const KIND_GOLD := "gold"
const KIND_EMBER := "ember"
const COLORS := {
	KIND_MUHON: Color(0.74, 0.46, 1.0),
	KIND_GOLD: Color(1.0, 0.86, 0.36),
	KIND_EMBER: Color(0.46, 0.80, 1.0),
}
const STREAKS_PER_EVENT := 16
const SPARKLES_PER_EVENT := 9
const AURA_QUADS_PER_EVENT := 3
const MAX_EVENTS := 6
const MAX_STREAKS := STREAKS_PER_EVENT * MAX_EVENTS
const MAX_SPARKLES := SPARKLES_PER_EVENT * MAX_EVENTS
const EVENT_LIFETIME_SEC := 0.62
const STREAK_SPREAD_X := 66.0
const STREAK_HEIGHT_MIN := 36.0
const STREAK_HEIGHT_MAX := 140.0
const STREAK_RISE_MIN := 330.0
const STREAK_RISE_MAX := 600.0
const STREAK_DELAY_MAX := 0.16
const STREAK_WIDTH_MIN := 2.0
const STREAK_WIDTH_MAX := 4.5
# 줄기 뒤 넓은 흐린 빛(발광 느낌, 선 금지 규칙: 빛으로). 폭 배수·알파.
const STREAK_GLOW_WIDTH_RATIO := 3.2
const STREAK_GLOW_ALPHA := 0.42
const STREAK_HEAD_GLINT_SIZE := 11.0
const SPARKLE_SPREAD := Vector2(84.0, 44.0)
const SPARKLE_SIZE_MIN := 3.0
const SPARKLE_SIZE_MAX := 7.5
const SPARKLE_RISE_MIN := 60.0
const SPARKLE_RISE_MAX := 160.0
# 오오라: 패들 중심 기준 몸통 중심 오프셋·크기(전장 px). 바깥 겹은 옅고 크고, 안쪽 겹은 밝고 작다. 발치 고리는 납작.
const AURA_BODY_OFFSET_Y := -62.0
# 프리베이크 글로우는 가장자리가 빨리 꺼져 눈에 보이는 반경이 크기의 절반쯤이다 → 몸(약 100px)을 감싸려면 이 정도 크기가 필요.
const AURA_OUTER_SIZE := Vector2(300.0, 360.0)
const AURA_INNER_SIZE := Vector2(190.0, 240.0)
const AURA_RING_SIZE := Vector2(230.0, 64.0)
const AURA_OUTER_ALPHA := 0.58
const AURA_INNER_ALPHA := 0.72
const AURA_RING_ALPHA := 0.6
const AURA_RISE_PX := 26.0
const AURA_SCALE_START := 0.72
const AURA_SCALE_END := 1.18
const AURA_ATTACK_SEC := 0.06
const PRESENTATION_SEED := 0x0D2C01A5

var _rng := RandomNumberGenerator.new()
# 이벤트별: 종류(색)·시작 msec·기준점.
var _event_kind: PackedStringArray = PackedStringArray()
var _event_start_msec: PackedInt64Array = PackedInt64Array()
var _event_anchor: PackedVector2Array = PackedVector2Array()
# 줄기: x, 시작 y, 높이, 상승 속도, 지연, 폭.
var _streak_x: PackedFloat32Array = PackedFloat32Array()
var _streak_y: PackedFloat32Array = PackedFloat32Array()
var _streak_height: PackedFloat32Array = PackedFloat32Array()
var _streak_rise: PackedFloat32Array = PackedFloat32Array()
var _streak_delay: PackedFloat32Array = PackedFloat32Array()
var _streak_width: PackedFloat32Array = PackedFloat32Array()
# 잔별: 위치·크기·반짝임 위상·상승 속도.
var _sparkle_pos: PackedVector2Array = PackedVector2Array()
var _sparkle_size: PackedFloat32Array = PackedFloat32Array()
var _sparkle_phase: PackedFloat32Array = PackedFloat32Array()
var _sparkle_rise: PackedFloat32Array = PackedFloat32Array()
var _event_count := 0
var _next_slot := 0
var _play_count := 0
var _fx_host: Node = null
var _fx_host_add_pending := false


func _init() -> void:
	_rng.seed = PRESENTATION_SEED
	_event_kind.resize(MAX_EVENTS)
	_event_start_msec.resize(MAX_EVENTS)
	_event_anchor.resize(MAX_EVENTS)
	_streak_x.resize(MAX_STREAKS)
	_streak_y.resize(MAX_STREAKS)
	_streak_height.resize(MAX_STREAKS)
	_streak_rise.resize(MAX_STREAKS)
	_streak_delay.resize(MAX_STREAKS)
	_streak_width.resize(MAX_STREAKS)
	_sparkle_pos.resize(MAX_SPARKLES)
	_sparkle_size.resize(MAX_SPARKLES)
	_sparkle_phase.resize(MAX_SPARKLES)
	_sparkle_rise.resize(MAX_SPARKLES)
	clear()
	# 부트 소유자(GRT-063): 오오라·글린트 텍스처와 호스트의 가산 재질은 여기서 확보한다(이미 준비됐으면 즉시 반환).
	ImpactFlareTextureCache.prewarm()
	FxHost.prewarm_material()


# 부트 프리웜 훅(battle_boot_resource_prewarm_controller 가 선택 캐릭터 공용 모듈로 부른다).
func prewarm_assets_step() -> bool:
	ImpactFlareTextureCache.prewarm()
	return FxHost.prewarm_assets_step()


# 부트에서 호스트 노드 그래프까지 만들어 둔다(첫 획득 프레임에 노드 생성 없음, GRT-003/063).
func prewarm_runtime_nodes(owner: Object) -> void:
	FxHost.prewarm_assets()
	if not (owner is Node):
		return
	var host := _get_or_create_fx_host_for_prewarm(owner as Node)
	if host != null and host.has_method("prewarm_runtime_nodes"):
		host.prewarm_runtime_nodes()


static func prewarm_material() -> ShaderMaterial:
	return FxHost.prewarm_material()


static func color_for(kind: String) -> Color:
	return COLORS.get(kind, COLORS[KIND_MUHON])


static func is_known_kind(kind: String) -> bool:
	return COLORS.has(kind)


# 획득 1회 = 이벤트 1개(오오라 3 + 줄기 16 + 잔별 9). 슬롯이 다 차면 가장 오래된 것을 덮어쓴다(할당 없음).
func play(kind: String, anchor: Vector2, now_msec: int = Time.get_ticks_msec()) -> int:
	if not is_known_kind(kind):
		return -1
	var slot := _next_slot
	_next_slot = (_next_slot + 1) % MAX_EVENTS
	_event_count = mini(MAX_EVENTS, _event_count + 1)
	_event_kind[slot] = kind
	_event_start_msec[slot] = now_msec
	_event_anchor[slot] = anchor
	var base := slot * STREAKS_PER_EVENT
	for index in range(STREAKS_PER_EVENT):
		var spread := float(index) / float(STREAKS_PER_EVENT - 1) * 2.0 - 1.0
		_streak_x[base + index] = spread * STREAK_SPREAD_X + _rng.randf_range(-7.0, 7.0)
		_streak_y[base + index] = _rng.randf_range(-6.0, 18.0)
		_streak_height[base + index] = _rng.randf_range(STREAK_HEIGHT_MIN, STREAK_HEIGHT_MAX)
		_streak_rise[base + index] = _rng.randf_range(STREAK_RISE_MIN, STREAK_RISE_MAX)
		_streak_delay[base + index] = _rng.randf_range(0.0, STREAK_DELAY_MAX)
		_streak_width[base + index] = _rng.randf_range(STREAK_WIDTH_MIN, STREAK_WIDTH_MAX)
	var sparkle_base := slot * SPARKLES_PER_EVENT
	for index in range(SPARKLES_PER_EVENT):
		_sparkle_pos[sparkle_base + index] = Vector2(_rng.randf_range(-SPARKLE_SPREAD.x, SPARKLE_SPREAD.x), _rng.randf_range(-SPARKLE_SPREAD.y, SPARKLE_SPREAD.y))
		_sparkle_size[sparkle_base + index] = _rng.randf_range(SPARKLE_SIZE_MIN, SPARKLE_SIZE_MAX)
		_sparkle_phase[sparkle_base + index] = _rng.randf_range(0.0, TAU)
		_sparkle_rise[sparkle_base + index] = _rng.randf_range(SPARKLE_RISE_MIN, SPARKLE_RISE_MAX)
	_play_count += 1
	return slot


func clear() -> void:
	_event_count = 0
	_next_slot = 0
	for slot in range(MAX_EVENTS):
		_event_kind[slot] = ""
		_event_start_msec[slot] = -1
		_event_anchor[slot] = Vector2.ZERO
	hide_fx_host()


# 드로어가 앞 겹 패스에서 프레임당 1회 부른다. 살아 있는 이벤트가 없으면 호스트를 내린다(정리 경계).
# canvas 가 노드가 아니면(기록기 씰) 호스트를 만들 수 없어 false — 호출자는 직접 draw 로 대체한다.
func sync_fx_host(canvas: Object, layout: Dictionary, shake_offset: Vector2, now_msec: int = Time.get_ticks_msec()) -> bool:
	if not (canvas is Node):
		return false
	var host := _get_or_create_fx_host(canvas as Node)
	if host == null or not host.has_method("sync"):
		return false
	host.sync(self, layout, shake_offset, now_msec, has_visible_work(now_msec))
	return true


func hide_fx_host() -> void:
	if _is_valid_fx_host() and _fx_host.has_method("set_active"):
		_fx_host.set_active(false)


func get_fx_host() -> Node:
	return _fx_host if _is_valid_fx_host() else null


func _is_valid_fx_host() -> bool:
	return _fx_host != null and is_instance_valid(_fx_host) and not _fx_host.is_queued_for_deletion()


# 드로우 경로: 이미 있으면 재사용, 없으면 지연 부착(같은 프레임 트리 변경 금지). 부트 프리웜이 먼저 만들어 두는 게 정상이다.
func _get_or_create_fx_host(parent: Node) -> Node:
	if _is_valid_fx_host():
		return _fx_host
	_fx_host = null
	_fx_host_add_pending = false
	var existing: Node = BattleFxRegistry.find_host(parent, FX_HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		_fx_host = existing
		return _fx_host
	_fx_host = FxHost.new()
	_fx_host.name = FX_HOST_NAME
	_fx_host.visible = false
	if not _fx_host_add_pending:
		_fx_host_add_pending = true
		_fx_host.attach_to_canvas(parent, true)
	return _fx_host


func _get_or_create_fx_host_for_prewarm(parent: Node) -> Node:
	if _is_valid_fx_host():
		return _fx_host
	_fx_host = null
	_fx_host_add_pending = false
	var existing: Node = BattleFxRegistry.find_host(parent, FX_HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		_fx_host = existing
		return _fx_host
	_fx_host = FxHost.new()
	_fx_host.name = FX_HOST_NAME
	_fx_host.visible = false
	_fx_host.attach_to_canvas(parent, false)
	return _fx_host


func reset() -> void:
	clear()


func get_play_count() -> int:
	return _play_count


func event_age_sec(slot: int, now_msec: int) -> float:
	var start := int(_event_start_msec[slot])
	if start < 0:
		return -1.0
	return float(now_msec - start) / 1000.0


func is_event_live(slot: int, now_msec: int) -> bool:
	var age := event_age_sec(slot, now_msec)
	return age >= 0.0 and age < EVENT_LIFETIME_SEC


func has_visible_work(now_msec: int = Time.get_ticks_msec()) -> bool:
	for slot in range(MAX_EVENTS):
		if is_event_live(slot, now_msec):
			return true
	return false


func live_event_count(now_msec: int = Time.get_ticks_msec()) -> int:
	var count := 0
	for slot in range(MAX_EVENTS):
		if is_event_live(slot, now_msec):
			count += 1
	return count


func event_kind(slot: int) -> String:
	return _event_kind[slot]


func event_anchor(slot: int) -> Vector2:
	return _event_anchor[slot]


# 오오라 포락: (알파 배율, 크기 배율, 상승 px). 0.06초 안에 켜지고 35% 지점부터 서서히 꺼진다.
static func aura_envelope(age_sec: float) -> Vector3:
	var progress := clampf(age_sec / EVENT_LIFETIME_SEC, 0.0, 1.0)
	var attack := clampf(age_sec / AURA_ATTACK_SEC, 0.0, 1.0)
	var alpha := attack * (1.0 - smoothstep(0.35, 1.0, progress))
	var eased := 1.0 - pow(1.0 - progress, 2.0)
	return Vector3(alpha, lerpf(AURA_SCALE_START, AURA_SCALE_END, eased), -AURA_RISE_PX * eased)


# 그리기(전장 좌표, 흔들림 오프셋 포함). 오오라 = 글로우 텍스처 쿼드 3장, 줄기 = 발광 띠 + 세로 그라디언트 심 + 머리 글린트,
# 잔별 = 4각 별(가로·세로 마름모 2장). draw_primitive 4점 쿼드(GRT-066). 프레임당 할당 없음: 점/색 배열은 재사용한다.
var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _quad_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
var _empty_uvs := PackedVector2Array()
var _last_draw_streaks := 0
var _last_draw_sparkles := 0
var _last_draw_aura := 0


# canvas 는 CanvasItem(실전: 호스트 레이어 / 훅 캔버스) 또는 draw_primitive 를 가진 기록기(씰). 정적 타입은 Object.
# include_aura / include_streaks: 오오라는 캐릭터 뒤(훅 캔버스, 일반 합성), 줄기·잔별은 캐릭터 앞(가산 호스트 레이어).
# 캔버스의 재질은 만지지 않는다 — 합성은 명령을 내는 노드의 재질로 정해진다.
func draw(canvas: Object, shake_offset: Vector2 = Vector2.ZERO, now_msec: int = Time.get_ticks_msec(), include_aura: bool = true, include_streaks: bool = true) -> int:
	_last_draw_streaks = 0
	_last_draw_sparkles = 0
	_last_draw_aura = 0
	if canvas == null:
		return 0
	var glow_texture: Texture2D = ImpactFlareTextureCache.peek_glow_texture()
	var sparkle_texture: Texture2D = ImpactFlareTextureCache.peek_sparkle_texture()
	for slot in range(MAX_EVENTS):
		var age := event_age_sec(slot, now_msec)
		if age < 0.0 or age >= EVENT_LIFETIME_SEC:
			continue
		var color := color_for(_event_kind[slot])
		var anchor: Vector2 = _event_anchor[slot] + shake_offset
		if include_aura:
			_draw_aura(canvas, glow_texture, anchor, color, age)
		if not include_streaks:
			continue
		var base := slot * STREAKS_PER_EVENT
		for index in range(STREAKS_PER_EVENT):
			var at := base + index
			var local := age - float(_streak_delay[at])
			if local <= 0.0:
				continue
			var span := EVENT_LIFETIME_SEC - float(_streak_delay[at])
			var progress := clampf(local / maxf(0.05, span), 0.0, 1.0)
			var fade_in := clampf(local / 0.07, 0.0, 1.0)
			var alpha := fade_in * (1.0 - smoothstep(0.45, 1.0, progress))
			if alpha <= 0.01:
				continue
			var x := anchor.x + float(_streak_x[at])
			var bottom := anchor.y + float(_streak_y[at]) - float(_streak_rise[at]) * local
			var top := bottom - float(_streak_height[at]) * (0.55 + 0.45 * fade_in)
			var width := float(_streak_width[at])
			var half := width * 0.5
			var head := Color(color.r, color.g, color.b, 0.0)
			# 뒤: 넓고 흐린 발광 띠.
			var glow := Color(color.r, color.g, color.b, alpha * STREAK_GLOW_ALPHA)
			var glow_half := width * STREAK_GLOW_WIDTH_RATIO * 0.5
			_set_quad(Vector2(x - glow_half, top), Vector2(x + glow_half, top), Vector2(x + glow_half, bottom), Vector2(x - glow_half, bottom))
			_set_colors(head, head, glow, glow)
			canvas.draw_primitive(_quad_points, _quad_colors, _empty_uvs)
			# 앞: 가는 밝은 심. 가산 합성이 밝기를 더하므로 심은 종류 색을 거의 그대로 두어 색이 흰빛으로 날아가지 않게 한다.
			var tail := Color(minf(1.0, color.r * 0.85 + 0.15), minf(1.0, color.g * 0.85 + 0.15), minf(1.0, color.b * 0.85 + 0.15), alpha)
			_set_quad(Vector2(x - half, top), Vector2(x + half, top), Vector2(x + half, bottom), Vector2(x - half, bottom))
			_set_colors(head, head, tail, tail)
			canvas.draw_primitive(_quad_points, _quad_colors, _empty_uvs)
			# 머리: 반짝이는 글린트(텍스처가 준비된 경우만).
			if sparkle_texture != null:
				var twinkle := 0.6 + 0.4 * sin(local * 26.0 + float(_streak_delay[at]) * 40.0)
				var glint_size := STREAK_HEAD_GLINT_SIZE * (0.7 + 0.6 * width / STREAK_WIDTH_MAX) * twinkle
				_draw_textured_quad(canvas, sparkle_texture, Vector2(x, top + glint_size * 0.2), Vector2(glint_size, glint_size), Color(minf(1.0, color.r + 0.15), minf(1.0, color.g + 0.15), minf(1.0, color.b + 0.15), alpha * 0.9))
			_last_draw_streaks += 1
		var sparkle_base := slot * SPARKLES_PER_EVENT
		for index in range(SPARKLES_PER_EVENT):
			var at := sparkle_base + index
			var progress := clampf(age / EVENT_LIFETIME_SEC, 0.0, 1.0)
			var twinkle := 0.5 + 0.5 * sin(age * 22.0 + float(_sparkle_phase[at]))
			var alpha := clampf(age / 0.1, 0.0, 1.0) * (1.0 - smoothstep(0.55, 1.0, progress)) * (0.35 + 0.65 * twinkle)
			if alpha <= 0.02:
				continue
			var pos: Vector2 = anchor + _sparkle_pos[at] + Vector2(0.0, -float(_sparkle_rise[at]) * age)
			var size := float(_sparkle_size[at]) * (0.5 + 0.5 * twinkle)
			var core := Color(minf(1.0, color.r + 0.2), minf(1.0, color.g + 0.2), minf(1.0, color.b + 0.2), alpha)
			var rim := Color(color.r, color.g, color.b, 0.0)
			# 세로 마름모
			_set_quad(pos + Vector2(0.0, -size), pos + Vector2(size * 0.28, 0.0), pos + Vector2(0.0, size), pos + Vector2(-size * 0.28, 0.0))
			_set_colors(rim, core, rim, core)
			canvas.draw_primitive(_quad_points, _quad_colors, _empty_uvs)
			# 가로 마름모
			_set_quad(pos + Vector2(-size, 0.0), pos + Vector2(0.0, -size * 0.28), pos + Vector2(size, 0.0), pos + Vector2(0.0, size * 0.28))
			canvas.draw_primitive(_quad_points, _quad_colors, _empty_uvs)
			_last_draw_sparkles += 1
	return _last_draw_streaks + _last_draw_sparkles + _last_draw_aura


# 캐릭터 뒤에 까는 오오라 겹만(드로어의 액터 패스 앞).
func draw_aura(canvas: Object, shake_offset: Vector2 = Vector2.ZERO, now_msec: int = Time.get_ticks_msec()) -> int:
	return draw(canvas, shake_offset, now_msec, true, false)


# 몸을 감싸는 오오라 3겹. 텍스처가 없으면(프리웜 전) 이 프레임은 건너뛴다 — 드로우 경로에서 굽지 않는다.
func _draw_aura(canvas: Object, glow_texture: Texture2D, anchor: Vector2, color: Color, age: float) -> void:
	if glow_texture == null:
		return
	var envelope := aura_envelope(age)
	var alpha: float = envelope.x
	if alpha <= 0.01:
		return
	var scale: float = envelope.y
	var body := anchor + Vector2(0.0, AURA_BODY_OFFSET_Y + envelope.z)
	var outer := Color(color.r, color.g, color.b, alpha * AURA_OUTER_ALPHA)
	var inner := Color(minf(1.0, color.r * 0.7 + 0.4), minf(1.0, color.g * 0.7 + 0.4), minf(1.0, color.b * 0.7 + 0.4), alpha * AURA_INNER_ALPHA)
	var ring := Color(color.r, color.g, color.b, alpha * AURA_RING_ALPHA)
	_draw_textured_quad(canvas, glow_texture, body, AURA_OUTER_SIZE * scale, outer)
	_draw_textured_quad(canvas, glow_texture, body + Vector2(0.0, 6.0), AURA_INNER_SIZE * scale, inner)
	_draw_textured_quad(canvas, glow_texture, anchor + Vector2(0.0, 4.0), AURA_RING_SIZE * (0.6 + 0.8 * (scale - AURA_SCALE_START) / (AURA_SCALE_END - AURA_SCALE_START)), ring)
	_last_draw_aura += AURA_QUADS_PER_EVENT


func _draw_textured_quad(canvas: Object, texture: Texture2D, center: Vector2, size: Vector2, color: Color) -> void:
	var half := size * 0.5
	_set_quad(center - half, center + Vector2(half.x, -half.y), center + half, center + Vector2(-half.x, half.y))
	_set_colors(color, color, color, color)
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)


func _set_quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	_quad_points[0] = a
	_quad_points[1] = b
	_quad_points[2] = c
	_quad_points[3] = d


func _set_colors(a: Color, b: Color, c: Color, d: Color) -> void:
	_quad_colors[0] = a
	_quad_colors[1] = b
	_quad_colors[2] = c
	_quad_colors[3] = d


func get_last_draw_counts() -> Dictionary:
	return {"streaks": _last_draw_streaks, "sparkles": _last_draw_sparkles, "aura": _last_draw_aura}
