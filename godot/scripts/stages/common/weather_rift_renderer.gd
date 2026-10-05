extends RefCounted

# 혼란의 틈 연출(절차): 가운데 귀문(鬼門) 틈 + 혼불 소용돌이 + 먹안개, 틈의 공 세 개와 꼬리,
# 발사·패들·벽·놓침·흩어짐 섬광.
#
# 아트 방향(docs/art/art_direction.md §11): 네온·SF 포털 금지. 영기·안개·혼불·붓 여운으로 읽히고,
# 공은 게임플레이 가독성이 먼저다. 선(스트로크)으로 두른 둘레 없이 빛(낮은 알파 면)의 겹으로만 그린다.
# 필드를 어둡게 덮지 않는다(그 위로 공이 지나간다). 어두운 것은 틈 속 공허 하나뿐이다.
# 틈은 공을 다 뱉으면 닫힌다(사용자 2026-10-05 "공만 뱉고 다시 사라져야"): 닫힘 포락은 틈 상태의
# 입 닫힘 시각(mouth_closing_msec)을 읽는다. 공은 계속 날아간다.
# 틈의 공은 일반 공과 같은 공이다(사용자 2026-10-05 "일반 공과 동일한 물리타격"): 틈 물리 공은 본 공
# 몸통 겹(energy_ball_renderer 와 같은 텍스처 캐시·색·비율)으로 그리고, 본 공 자리를 넘겨받은 공은
# 본 공 렌더러가 그린다. 세 공 모두에 틈의 표지(옥빛 혼불 두 점 + 옅은 보랏빛 기운)를 얹어 자리를
# 넘겨도 같은 공으로 읽힌다. 본 공 자리 공의 표지는 보간된 본 공 그리기 위치(main_render_pos)를 따른다.
#
# 텍스처 4장은 부트 프리웜(weather_event_renderer.prewarm_assets_step → bake_texture)에서 한 번 굽고
# 날씨 렌더러의 공유 캐시가 소유한다(결정적 해시 노이즈, RNG 없음). 공 몸통 텍스처는 본 공 렌더러의
# 부트 프리웜이 굽는다. draw 는 굽기·할당 없이 쿼드만 제출한다. 하위 즉시 렌더러라
# draw_set_transform 을 쓰지 않는다(GRT-061): 회전 쿼드는 draw_primitive.
# 표시 시계는 벽시계(msec) 하나다(GRT-007). 틈 상태는 읽기만 한다.

const RiftState := preload("res://scripts/stages/common/weather_rift_state.gd")
const RenderBudget := preload("res://scripts/stages/common/weather_event_render_budget.gd")
const EnergyBallTextureCache := preload("res://scripts/ball/energy_ball_texture_cache.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

const TEXTURE_KEYS := ["rift_glow", "rift_tear", "rift_rim", "rift_mist"]
const GLOW_SIZE := 64
const TEAR_WIDTH := 48
const TEAR_HEIGHT := 160
const RIM_WIDTH := 80
const RIM_HEIGHT := 192
const MIST_SIZE := 64
const NOISE_SEED := 20261005

# 팔레트: 중저채도 보라·옥빛, 포인트는 흰 연보라 코어. 공허만 어둡다.
const COLOR_VOID := Color(0.11, 0.06, 0.21)
# 틈 둘레의 보랏빛 그늘(먹빛 공간): 밝은 바닥(1층 모래)에서도 찢긴 자리가 읽히게 국소 대비만 준다.
const COLOR_VEIL := Color(0.24, 0.12, 0.40)
# 혼구 바깥 먹빛 테두리: 밝은 배경에서 공의 윤곽을 세운다(선이 아니라 넓고 옅은 그늘).
const COLOR_ORB_INK := Color(0.17, 0.07, 0.30)
const COLOR_RIM := Color(0.92, 0.86, 1.0)
const COLOR_AURA := Color(0.58, 0.44, 0.94)
const COLOR_JADE := Color(0.56, 0.94, 0.82)
const COLOR_MIST := Color(0.52, 0.40, 0.84)
const COLOR_ORB_CORE := Color(1.0, 0.97, 1.0)
const COLOR_ORB_BODY := Color(0.74, 0.58, 1.0)
const COLOR_ORB_AURA := Color(0.50, 0.36, 0.92)
const COLOR_PLAYER_SPARK := Color(0.80, 0.95, 1.0)
const COLOR_BOSS_SPARK := Color(1.0, 0.80, 0.62)

# 본 공 몸통(energy_ball_renderer 와 같은 값, 씰이 대조): 반지름·밝기·바깥/속/코어 색·색수차 두 겹.
const ENERGY_BALL_RADIUS := 16.9 * 1.575
const ENERGY_BALL_BRIGHTNESS := 0.72
const ENERGY_OUTER_COLOR := Color(135.0 / 255.0, 205.0 / 255.0, 255.0 / 255.0)
const ENERGY_INNER_COLOR := Color(225.0 / 255.0, 248.0 / 255.0, 255.0 / 255.0)
const ENERGY_CORE_MAIN := Color(0.78, 0.96, 1.0, 0.96)
const ENERGY_CHROMA_CYAN := Color(0.58, 1.0, 0.94, 0.34)
const ENERGY_CHROMA_VIOLET := Color(0.80, 0.72, 1.0, 0.32)
# 본 공의 노드 FX(입자·광륜)가 없는 몫을 채우는 바깥 빛 한 겹.
const ENERGY_HALO_ALPHA := 0.30

# 틈 크기(게임 좌표). 틈은 공보다 크게 읽혀야 하지만 필드 가운데를 다 가리면 안 된다.
const TEAR_DRAW_SIZE := Vector2(56.0, 196.0)
const RIM_DRAW_SIZE := Vector2(104.0, 240.0)
const AURA_DRAW_SIZE := Vector2(330.0, 360.0)
const VEIL_DRAW_SIZE := Vector2(250.0, 330.0)
const OPEN_MSEC := 560.0
const CLOSE_MSEC := 720.0
const ORB_EMERGE_MSEC := 180.0
const RESOLVED_FADE_MSEC := 260.0
const BURST_LIFE_MSEC := [440.0, 360.0, 260.0, 520.0, 380.0]

var last_draw_count := 0
var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _quad_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])


# textures: TEXTURE_KEYS 순서의 4장(날씨 렌더러 캐시). 하나라도 없으면 그리지 않는다.
func draw(
	rift: Object,
	canvas: CanvasItem,
	textures: Array,
	shake_offset: Vector2 = Vector2.ZERO,
	effect_lod_scale: float = 1.0,
	now_msec: int = -1
) -> int:
	last_draw_count = 0
	if rift == null or canvas == null or textures.size() < TEXTURE_KEYS.size() or not bool(rift.is_active()):
		return 0
	var glow: Texture2D = textures[0]
	var tear: Texture2D = textures[1]
	var rim: Texture2D = textures[2]
	var mist: Texture2D = textures[3]
	if glow == null or tear == null or rim == null or mist == null:
		return 0
	var now := now_msec if now_msec >= 0 else Time.get_ticks_msec()
	var lod := RenderBudget.is_lod_active(effect_lod_scale)
	var severe := RenderBudget.is_severe_lod_active(effect_lod_scale)
	_draw_rift(rift, canvas, glow, tear, rim, mist, shake_offset, now, lod, severe)
	_draw_balls(rift, canvas, glow, shake_offset, now, lod, severe)
	_draw_bursts(rift, canvas, glow, shake_offset, now, severe)
	return last_draw_count


# 틈 크기 포락: 열림(튀어나오듯 벌어짐) × 닫힘(오므라들며 사라짐). 0 이면 그리지 않는다.
# 닫힘은 입 닫힘 시각부터다: 마지막 공을 뱉은 직후, 또는 그 전에 라운드가 끝나 공이 흩어진 때.
static func get_rift_envelope(rift: Object, now_msec: int) -> float:
	if rift == null or not bool(rift.is_active()):
		return 0.0
	var opened := float(now_msec - int(rift.opened_msec))
	var envelope := _ease_out_back(clampf(opened / OPEN_MSEC, 0.0, 1.0))
	var mouth_close := int(rift.mouth_closing_msec)
	if mouth_close > 0 and now_msec >= mouth_close:
		var closing := clampf(float(now_msec - mouth_close) / CLOSE_MSEC, 0.0, 1.0)
		envelope *= 1.0 - closing * closing * (3.0 - 2.0 * closing)
	return maxf(0.0, envelope)


func _draw_rift(
	rift: Object, canvas: CanvasItem, glow: Texture2D, tear: Texture2D, rim: Texture2D, mist: Texture2D,
	shake_offset: Vector2, now: int, lod: bool, severe: bool
) -> void:
	var envelope := get_rift_envelope(rift, now)
	if envelope <= 0.01:
		return
	var center: Vector2 = rift.center + shake_offset
	var t := float(now) * 0.001
	var breath := 1.0 + 0.07 * sin(t * 2.3)
	var mouth_close := int(rift.mouth_closing_msec)
	var closing := mouth_close > 0 and now >= mouth_close
	var flare := _launch_flare(rift, now)
	# 0) 찢긴 자리의 보랏빛 그늘: 틈 둘레만 국소로 가라앉혀 밝은 바닥에서도 틈이 선다(필드 전체는 손대지 않는다).
	_quad(canvas, glow, center, VEIL_DRAW_SIZE * (0.70 + 0.30 * envelope), 0.0, Color(COLOR_VEIL, 0.36 * envelope))
	# 1) 영기 후광: 넓은 보라 빛.
	_quad(canvas, glow, center, AURA_DRAW_SIZE * (0.75 + 0.25 * envelope) * (1.0 + 0.10 * flare), 0.0,
		Color(COLOR_AURA, (0.26 + 0.12 * flare) * envelope))
	# 2) 먹안개 덩이: 틈 둘레를 천천히 도는 보랏빛 안개. 서로 다른 방향으로 돌아 소용돌이로 읽힌다.
	var mist_count := 3 if severe else (4 if lod else 5)
	for index in mist_count:
		var fi := float(index)
		var direction := 1.0 if index % 2 == 0 else -1.0
		var angle := fi * TAU / float(mist_count) + t * 0.32 * direction
		var radius := (50.0 + 12.0 * fi) * envelope
		var offset := Vector2(cos(angle) * radius, sin(angle) * radius * 1.35)
		var puff := Vector2(150.0, 170.0) * (0.85 + 0.08 * fi) * envelope
		_quad(canvas, mist, center + offset, puff, angle * 0.6, Color(COLOR_MIST, 0.24 * envelope))
	# 3) 틈 뒤 옥빛: 세로로 긴 빛이 틈의 실루엣을 받친다.
	_quad(canvas, glow, center, Vector2(124.0, 286.0) * envelope * breath, 0.0,
		Color(COLOR_JADE, (0.30 + 0.18 * flare) * envelope))
	# 4) 틈 본체(공허 + 밝은 가장자리)와 5) 가장자리 광대. 숨쉬듯 폭이 변하고 발사 때 벌어진다.
	var widen := breath * (1.0 + 0.35 * flare)
	var tear_size := Vector2(TEAR_DRAW_SIZE.x * widen, TEAR_DRAW_SIZE.y) * envelope
	_quad(canvas, rim, center, Vector2(RIM_DRAW_SIZE.x * widen, RIM_DRAW_SIZE.y) * envelope, 0.0,
		Color(COLOR_RIM, (0.70 + 0.20 * sin(t * 3.1) + 0.30 * flare) * envelope))
	_quad(canvas, tear, center, tear_size, 0.0, Color(1.0, 1.0, 1.0, minf(1.0, 0.96 * envelope + 0.04)))
	# 5b) 틈 끝의 균열 빛: 위아래 끝에서 바깥으로 뻗는 가는 빛 갈래(열린 방사 빛, 둘레를 두르는 선 아님).
	var fissure_count := 2 if severe else 4
	for index in fissure_count:
		var up := index % 2 == 0
		var lean := (0.30 if index < 2 else -0.42) * (1.0 if up else -1.0)
		var flicker := 0.55 + 0.45 * sin(t * (5.0 + float(index)) + float(index) * 1.7)
		var tip := center + Vector2(0.0, (-1.0 if up else 1.0) * tear_size.y * 0.47)
		var reach := (34.0 + 10.0 * float(index)) * envelope
		var streak_center := tip + Vector2(sin(lean), (-1.0 if up else 1.0) * cos(lean)) * reach * 0.5
		_quad(canvas, glow, streak_center, Vector2(9.0, reach * 1.25), lean if up else -lean,
			Color(COLOR_RIM, (0.40 + 0.35 * flicker) * envelope))
	# 6) 혼불: 틈을 타원으로 도는 불빛(후광 + 코어)과 짧은 꼬리. 닫힐 때는 안으로 빨려 든다.
	var wisp_count := 5 if severe else (6 if lod else 7)
	var spiral := 1.0
	if closing:
		spiral = envelope
	for index in wisp_count:
		var fi := float(index)
		var speed := 1.1 + 0.18 * float(index % 3)
		var radius_x := (52.0 + 9.0 * float(index % 3)) * spiral
		var radius_y := (96.0 + 10.0 * float(index % 2)) * spiral
		var color := COLOR_JADE if index % 2 == 0 else COLOR_RIM
		var shimmer := 0.8 + 0.2 * sin(t * 4.0 + fi)
		for tail in 3:
			var lag := float(tail) * 0.11
			var angle := fi * TAU / float(wisp_count) + (t - lag) * speed
			var pos := center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y)
			if tail == 0:
				_quad(canvas, glow, pos, Vector2.ONE * 46.0 * shimmer, 0.0, Color(color, 0.30 * envelope))
			var size := (20.0 - 5.0 * float(tail)) * shimmer
			_quad(canvas, glow, pos, Vector2.ONE * size, 0.0, Color(color, (0.92 - 0.28 * float(tail)) * envelope))


# 발사 직후 0.3초 동안 틈이 벌어지며 밝아진다(0..1).
func _launch_flare(rift: Object, now: int) -> float:
	var flare := 0.0
	for burst: Dictionary in rift.bursts:
		if not bool(burst.active) or int(burst.kind) != RiftState.BURST_LAUNCH:
			continue
		var age := float(now - int(burst.msec))
		if age >= 0.0 and age < 300.0:
			flare = maxf(flare, 1.0 - age / 300.0)
	return flare


func _draw_balls(
	rift: Object, canvas: CanvasItem, glow: Texture2D, shake_offset: Vector2, now: int, lod: bool, severe: bool
) -> void:
	var trail_points: PackedVector2Array = rift.trail_points
	var trail_limit := 9 if severe else (12 if lod else RiftState.TRAIL_LENGTH)
	var t := float(now) * 0.001
	for slot: Dictionary in rift.balls:
		var state := int(slot.state)
		if state == RiftState.SLOT_MAIN:
			# 본 공 자리 공은 본 공 렌더러가 그렸다(이 층이 그 위다). 틈의 표지만 보간된 그리기 위치에 얹는다.
			var main_pos: Vector2 = rift.main_render_pos if bool(rift.main_render_valid) else slot.pos
			_draw_rift_mark(canvas, glow, main_pos + shake_offset, 1.0, 1.0, now, int(slot.serial), severe, true)
			continue
		var fade := 1.0
		if state == RiftState.SLOT_RESOLVED or state == RiftState.SLOT_DISSOLVED:
			fade = 1.0 - float(now - int(slot.resolved_msec)) / RESOLVED_FADE_MSEC
			if fade <= 0.0:
				continue
		elif state != RiftState.SLOT_FLYING:
			continue
		var pos: Vector2 = slot.pos + shake_offset
		var emerge := clampf(float(now - int(slot.launched_msec)) / ORB_EMERGE_MSEC, 0.0, 1.0)
		var scale := lerpf(0.35, 1.0, _ease_out_back(emerge))
		if state == RiftState.SLOT_DISSOLVED:
			scale *= fade
		# 꼬리: 지난 위치를 새 것부터 차례로, 작아지고 옅어지는 빛점(선이 아니다). 본 공 빛에서 틈의 보랏빛으로 식는다.
		var count := mini(int(slot.trail_count), trail_limit)
		var head := int(slot.trail_head)
		var base := int(slot.index) * RiftState.TRAIL_LENGTH
		for step in range(1, count):
			var ring := (head - 1 - step + RiftState.TRAIL_LENGTH * 2) % RiftState.TRAIL_LENGTH
			var trail_pos: Vector2 = trail_points[base + ring] + shake_offset
			var k := float(step) / float(maxi(1, count))
			_quad(canvas, glow, trail_pos, Vector2.ONE * lerpf(46.0, 10.0, k) * scale, 0.0,
				Color(ENERGY_OUTER_COLOR.lerp(COLOR_ORB_AURA, k), 0.46 * (1.0 - k) * fade))
		_draw_energy_body(canvas, glow, pos, scale, fade, t, int(slot.serial), lod)
		_draw_rift_mark(canvas, glow, pos, scale, fade, now, int(slot.serial), severe, false)


# 본 공 몸통 겹(energy_ball_renderer.draw 의 몸통: 바깥 빛·속 빛·색수차 두 겹·코어 두 겹·하이라이트·반짝임).
# 밝은 바닥에서도 윤곽이 서도록 본 공의 가독성 배경처럼 옅은 먹빛 그늘을 먼저 깐다.
func _draw_energy_body(
	canvas: CanvasItem, glow: Texture2D, pos: Vector2, scale: float, fade: float, t: float, serial: int, lod: bool
) -> void:
	var radius := ENERGY_BALL_RADIUS * scale
	var phase := float(serial) * 1.3
	var pulse := 1.0 + 0.08 * sin(t * 7.5 + phase)
	var pulse2 := 1.0 + 0.06 * sin(t * 10.0 + phase)
	var core_pulse := 1.0 + 0.012 * sin(t * 9.0 + phase)
	var bright := ENERGY_BALL_BRIGHTNESS * fade
	_quad(canvas, glow, pos, Vector2.ONE * radius * 2.9, 0.0, Color(COLOR_ORB_INK, 0.30 * fade))
	_quad(canvas, glow, pos, Vector2.ONE * radius * 2.6 * pulse, 0.0, Color(ENERGY_OUTER_COLOR, ENERGY_HALO_ALPHA * fade))
	ImpactFlareTextureCache.draw_glow(canvas, pos, radius * 0.88 * pulse, ENERGY_OUTER_COLOR, 0.11 * bright)
	ImpactFlareTextureCache.draw_glow(canvas, pos, radius * 0.52 * pulse2, ENERGY_INNER_COLOR, 0.30 * bright)
	last_draw_count += 2
	var core_size := radius * 0.75
	if not lod:
		var chroma := Vector2(cos(t * 2.1 + phase), sin(t * 1.7 + phase)) * core_size * 0.12
		ImpactFlareTextureCache.draw_glow(canvas, pos + chroma, core_size * 0.70, ENERGY_CHROMA_CYAN, ENERGY_CHROMA_CYAN.a * bright)
		ImpactFlareTextureCache.draw_glow(canvas, pos - chroma * 0.75, core_size * 0.56, ENERGY_CHROMA_VIOLET, ENERGY_CHROMA_VIOLET.a * bright)
		last_draw_count += 2
	EnergyBallTextureCache.draw_core(canvas, pos, radius * 0.64 * core_pulse, ENERGY_INNER_COLOR, 0.86 * bright)
	EnergyBallTextureCache.draw_core(canvas, pos, radius * 0.64 * 0.64 * core_pulse, ENERGY_CORE_MAIN, 0.98 * bright)
	EnergyBallTextureCache.draw_highlight(canvas, pos + Vector2(-radius * 0.16, -radius * 0.16), radius * 0.36 * core_pulse, Color.WHITE, 0.50 * bright)
	ImpactFlareTextureCache.draw_sparkle(canvas, pos, maxf(4.0, core_size * 0.82), ENERGY_CORE_MAIN, 0.94 * bright)
	last_draw_count += 4


# 틈의 공 표지: 옅은 보랏빛 기운 + 공을 도는 옥빛 혼불 두 점. 본 공 자리 공 위에서는 기운을 줄여
# 본 공의 초식 빛(천뢰격·벽력타 색)을 가리지 않는다.
func _draw_rift_mark(
	canvas: CanvasItem, glow: Texture2D, pos: Vector2, scale: float, fade: float, now: int, serial: int,
	severe: bool, over_main: bool
) -> void:
	var aura_alpha := 0.12 if over_main else 0.20
	_quad(canvas, glow, pos, Vector2.ONE * 92.0 * scale, 0.0, Color(COLOR_ORB_AURA, aura_alpha * fade))
	var mote_count := 1 if severe else 2
	for mote in mote_count:
		var orbit := float(now) * 0.0062 + float(mote) * PI + float(serial) * 0.9
		var mote_pos := pos + Vector2(cos(orbit), sin(orbit) * 0.8) * 33.0 * scale
		_quad(canvas, glow, mote_pos, Vector2.ONE * 26.0 * scale, 0.0, Color(COLOR_JADE, 0.32 * fade))
		_quad(canvas, glow, mote_pos, Vector2.ONE * 11.0 * scale, 0.0, Color(COLOR_JADE.lerp(Color.WHITE, 0.4), 0.95 * fade))


func _draw_bursts(rift: Object, canvas: CanvasItem, glow: Texture2D, shake_offset: Vector2, now: int, severe: bool) -> void:
	var spark_count := 3 if severe else 5
	for burst: Dictionary in rift.bursts:
		if not bool(burst.active):
			continue
		var kind := int(burst.kind)
		var life: float = BURST_LIFE_MSEC[clampi(kind, 0, BURST_LIFE_MSEC.size() - 1)]
		var age := float(now - int(burst.msec))
		if age < 0.0 or age >= life:
			continue
		var t := age / life
		var fade := (1.0 - t) * (1.0 - t)
		var pos: Vector2 = burst.pos + shake_offset
		var direction: Vector2 = burst.dir
		var tint := COLOR_RIM
		var side := str(burst.side)
		if side == "player":
			tint = COLOR_PLAYER_SPARK
		elif side == "boss":
			tint = COLOR_BOSS_SPARK
		if kind == RiftState.BURST_LAUNCH:
			_quad(canvas, glow, pos, Vector2.ONE * lerpf(80.0, 280.0, t), 0.0, Color(COLOR_RIM, 0.80 * fade))
			_quad(canvas, glow, pos, Vector2.ONE * lerpf(40.0, 120.0, t), 0.0, Color(COLOR_ORB_CORE, 0.70 * fade))
			_draw_sparks(canvas, glow, pos, direction, t, fade, spark_count + 1, 190.0, 0.55, COLOR_JADE)
		elif kind == RiftState.BURST_PADDLE:
			_quad(canvas, glow, pos, Vector2.ONE * lerpf(30.0, 120.0, t), 0.0, Color(tint, 0.70 * fade))
			_quad(canvas, glow, pos, Vector2.ONE * lerpf(20.0, 60.0, t), 0.0, Color(COLOR_ORB_CORE, 0.60 * fade))
			_draw_sparks(canvas, glow, pos, direction, t, fade, spark_count, 90.0, 0.85, tint)
		elif kind == RiftState.BURST_WALL:
			_quad(canvas, glow, pos, Vector2.ONE * lerpf(22.0, 80.0, t), 0.0, Color(COLOR_ORB_BODY, 0.55 * fade))
		elif kind == RiftState.BURST_MISS:
			_quad(canvas, glow, pos, Vector2.ONE * lerpf(50.0, 190.0, t), 0.0, Color(COLOR_AURA, 0.50 * fade))
			_draw_sparks(canvas, glow, pos, direction, t, fade, spark_count, 120.0, 1.10, COLOR_ORB_BODY)
		elif kind == RiftState.BURST_DISSOLVE:
			# 흩어짐: 안으로 오므라드는 빛과 바깥으로 풀리는 영기.
			_quad(canvas, glow, pos, Vector2.ONE * lerpf(90.0, 12.0, t), 0.0, Color(COLOR_ORB_BODY, 0.80 * (1.0 - t)))
			_quad(canvas, glow, pos, Vector2.ONE * lerpf(40.0, 150.0, t), 0.0, Color(COLOR_MIST, 0.30 * fade))


# 방향 주변 부채꼴로 튀는 혼불 조각(빛점). 방향이 0 이면 사방으로.
func _draw_sparks(
	canvas: CanvasItem, glow: Texture2D, origin: Vector2, direction: Vector2, t: float, fade: float,
	count: int, reach: float, spread: float, tint: Color
) -> void:
	var base_angle := direction.angle() if direction.length_squared() > 0.0001 else 0.0
	var arc := spread if direction.length_squared() > 0.0001 else PI
	for index in count:
		var fi := float(index)
		var offset := (fi / float(maxi(1, count - 1)) - 0.5) * 2.0 * arc
		var angle := base_angle + offset
		var travel := reach * (1.0 - (1.0 - t) * (1.0 - t)) * (0.75 + 0.25 * fmod(fi * 0.618, 1.0))
		var pos := origin + Vector2(cos(angle), sin(angle)) * travel
		_quad(canvas, glow, pos, Vector2.ONE * (14.0 * (1.0 - t) + 4.0), 0.0, Color(tint, 0.85 * fade))


func _quad(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, rotation: float, color: Color) -> void:
	if color.a <= 0.004 or size.x <= 0.5 or size.y <= 0.5:
		return
	if is_zero_approx(rotation):
		canvas.draw_texture_rect(texture, Rect2(center - size * 0.5, size), false, color)
		last_draw_count += 1
		return
	var axis_x := Vector2(cos(rotation), sin(rotation)) * size.x * 0.5
	var axis_y := Vector2(-sin(rotation), cos(rotation)) * size.y * 0.5
	_quad_points[0] = center - axis_x - axis_y
	_quad_points[1] = center + axis_x - axis_y
	_quad_points[2] = center + axis_x + axis_y
	_quad_points[3] = center - axis_x + axis_y
	for index in 4:
		_quad_colors[index] = color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)
	last_draw_count += 1


static func _ease_out_back(t: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	var u := t - 1.0
	return 1.0 + c3 * u * u * u + c1 * u * u


# --- 굽기(부트 프리웜 전용) -----------------------------------------------------------------

static func bake_texture(key: String) -> Texture2D:
	match key:
		"rift_glow":
			return _bake_glow(GLOW_SIZE)
		"rift_tear":
			return _bake_tear(TEAR_WIDTH, TEAR_HEIGHT)
		"rift_rim":
			return _bake_rim(RIM_WIDTH, RIM_HEIGHT)
		"rift_mist":
			return _bake_mist(MIST_SIZE)
	return null


# 흰 원형 빛: 가운데가 찬 밝은 겹(GRT-047: 발광 정체성은 속이 찬 밝은 레이어). 그릴 때 색을 입힌다.
static func _bake_glow(size: int) -> Texture2D:
	var bytes := PackedByteArray()
	bytes.resize(size * size * 4)
	var half := float(size) * 0.5
	var index := 0
	for y in size:
		for x in size:
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var r := minf(1.0, sqrt(dx * dx + dy * dy))
			var falloff := 1.0 - r
			var alpha := falloff * falloff * (3.0 - 2.0 * falloff)
			bytes[index] = 255
			bytes[index + 1] = 255
			bytes[index + 2] = 255
			bytes[index + 3] = int(round(clampf(alpha, 0.0, 1.0) * 255.0))
			index += 4
	return ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, bytes))


# 렌즈꼴 틈: 끝이 뾰족한 세로 틈. 속은 어두운 공허, 가장자리로 갈수록 연보라로 밝아지고 가장자리는
# 노이즈로 살짝 찢겨 있다. 공허 속에 옅은 영기 줄이 흐른다. 색까지 구워 흰색으로 그린다.
static func _bake_tear(width: int, height: int) -> Texture2D:
	var bytes := PackedByteArray()
	bytes.resize(width * height * 4)
	var index := 0
	for y in height:
		var v := (float(y) + 0.5) / float(height) * 2.0 - 1.0
		var half_width := pow(maxf(0.0, 1.0 - v * v), 0.85)
		half_width *= 1.0 + 0.16 * (_value_noise(0.0, float(y) * 0.11, 3) - 0.5)
		for x in width:
			var u := (float(x) + 0.5) / float(width) * 2.0 - 1.0
			var d := absf(u) / maxf(0.001, half_width)
			var alpha := 1.0 - _smoothstep(0.80, 1.0, d)
			var rim_mix := pow(_smoothstep(0.40, 0.96, d), 1.4)
			var streak := _smoothstep(0.66, 0.92, _value_noise(float(x) * 0.35, float(y) * 0.045, 7)) * (1.0 - rim_mix)
			var color := COLOR_VOID.lerp(COLOR_RIM, rim_mix).lerp(COLOR_MIST, streak * 0.35)
			bytes[index] = int(round(clampf(color.r, 0.0, 1.0) * 255.0))
			bytes[index + 1] = int(round(clampf(color.g, 0.0, 1.0) * 255.0))
			bytes[index + 2] = int(round(clampf(color.b, 0.0, 1.0) * 255.0))
			bytes[index + 3] = int(round(clampf(alpha * (0.94 + 0.06 * rim_mix), 0.0, 1.0) * 255.0))
			index += 4
	return ImageTexture.create_from_image(Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, bytes))


# 틈 가장자리 광대: 렌즈 경계에서 가장 밝고 안팎으로 부드럽게 잦아드는 넓은 빛 띠(폭을 키우고 알파를
# 내린 후광, 얇은 선 아님). 위아래 끝은 한 번 더 밝다. 흰색으로 구워 그릴 때 연보라를 입힌다.
static func _bake_rim(width: int, height: int) -> Texture2D:
	var bytes := PackedByteArray()
	bytes.resize(width * height * 4)
	var lens_w := float(TEAR_WIDTH) / float(width)
	var lens_h := float(TEAR_HEIGHT) / float(height)
	var index := 0
	for y in height:
		var v := ((float(y) + 0.5) / float(height) * 2.0 - 1.0) / lens_h
		var half_width := pow(maxf(0.0, 1.0 - minf(1.0, v * v)), 0.85) * lens_w
		var tip := maxf(0.0, 1.0 - absf(absf(v) - 1.0) * 3.0)
		for x in width:
			var u := (float(x) + 0.5) / float(width) * 2.0 - 1.0
			var edge := absf(u) - half_width
			if absf(v) > 1.0:
				edge = maxf(absf(u), (absf(v) - 1.0) * lens_h * 0.6)
			var band := exp(-pow(edge / 0.16, 2.0))
			var alpha := clampf(band * 0.9 + tip * 0.35 * exp(-pow(absf(u) / 0.20, 2.0)), 0.0, 1.0)
			bytes[index] = 255
			bytes[index + 1] = 255
			bytes[index + 2] = 255
			bytes[index + 3] = int(round(alpha * 255.0))
			index += 4
	return ImageTexture.create_from_image(Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, bytes))


# 안개 덩이: 둥근 감쇠 × 두 옥타브 값 노이즈. 흰색으로 구워 그릴 때 연보라를 입힌다.
static func _bake_mist(size: int) -> Texture2D:
	var bytes := PackedByteArray()
	bytes.resize(size * size * 4)
	var half := float(size) * 0.5
	var index := 0
	for y in size:
		for x in size:
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var falloff := maxf(0.0, 1.0 - sqrt(dx * dx + dy * dy))
			var noise := 0.65 * _value_noise(float(x) * 0.09, float(y) * 0.09, 11) + 0.35 * _value_noise(float(x) * 0.21, float(y) * 0.21, 13)
			var alpha := falloff * falloff * (0.45 + 0.55 * noise)
			bytes[index] = 255
			bytes[index + 1] = 255
			bytes[index + 2] = 255
			bytes[index + 3] = int(round(clampf(alpha, 0.0, 1.0) * 255.0))
			index += 4
	return ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, bytes))


static func _smoothstep(edge0: float, edge1: float, value: float) -> float:
	var t := clampf((value - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _hash01(n: int) -> float:
	var h := (n * 374761393 + NOISE_SEED * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


static func _value_noise(x: float, y: float, salt: int) -> float:
	var xi := floori(x)
	var yi := floori(y)
	var fx := x - float(xi)
	var fy := y - float(yi)
	var sx := fx * fx * (3.0 - 2.0 * fx)
	var sy := fy * fy * (3.0 - 2.0 * fy)
	var a := _hash01(xi * 73856093 ^ yi * 19349663 ^ salt * 83492791)
	var b := _hash01((xi + 1) * 73856093 ^ yi * 19349663 ^ salt * 83492791)
	var c := _hash01(xi * 73856093 ^ (yi + 1) * 19349663 ^ salt * 83492791)
	var d := _hash01((xi + 1) * 73856093 ^ (yi + 1) * 19349663 ^ salt * 83492791)
	return lerpf(lerpf(a, b, sx), lerpf(c, d, sx), sy)
