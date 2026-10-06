extends RefCounted

# 거미각시(2층) 거미줄 발사·실공묶기 연출 그림책 (2026-10-06).
# 사용자 2026-10-06 "거미각시가 거미줄발사할때 거미줄디자인도 허접한거같지않나" → "함께 손보자": 3px 흰 직선 + 7px 원(비행),
# 크기만 커지는 착지, 하늘색 가산 점선 눈송이(자리 잡은 덫), 2px 직선 8개 별표(끊김), 선·원·마름모로 그린 실공묶기를 걷어 낸다.
#
# 거미줄 발사(발동 → 0.58 s 비행 → 덫, 판정은 stage2_arachne_boss_state 그대로):
#   비행  실샘(보스 몸 아래)에서 비단실이 뽑혀 나간다. 두세 가닥이 꼬이며 살짝 처졌다 팽팽해지고, 끝의 뭉친 거미줄 덩이가
#         구르며 날아간다(덩이 = 승인 거미줄 그림을 작게 말아 돌린 것). 덩이 뒤로 풀린 실 몇 가닥이 나부끼고 옅은 요기
#         (보랏빛, 분노는 검붉은 연기)가 따라간다. 끝 무렵 덩이에서 바퀴살 실이 먼저 비어져 나온다.
#   착지  덩이가 바닥에 붙으며 섬광, 바퀴살 실이 튀어 나가고 실 먼지가 인다. 그물은 탄성 있게 확 펼쳐졌다(살짝 넘침)
#         자리 잡는다(호스트 Sprite2D 배율). 보스와 이어졌던 실 토막이 위에서 말리며 떨어진다.
#   덫    승인 그림(가산 하이라이트, DD1)은 은백색으로, 아래에 옅은 바닥 그림자. 이슬 반짝임이 실을 타고 천천히 번진다.
#   끊김  별표 선 대신 그물 그림 자체를 쐐기 조각으로 찢어 튕겨 내고(UV 조각), 실 가닥이 말리며 흩어진다.
#         덫이 없던 자리(연기 속 덩이·끊긴 실공묶기 줄)는 실 뭉치가 터지는 꼴.
# 실공묶기(구출, 판정 그대로): 쏘기 0.25 s 실이 공에 닿아 올가미로 감긴다 → 묶어 두기 1 s 고치(열린 감김 띠 여러 겹 +
#   비단 막)가 떨고 실은 팽팽 → 끌기 0.83 s 실이 떨며 당겨지고 실 부스러기가 떨어진다 → 매달기 1 s 보스 아래 고치가 돈다
#   → 내리치기 0.13 s 고치가 터지며 실 조각이 아래(플레이어 쪽)로 흩어진다(호스트가 그 뒤 0.5 s 이어 그린다).
#
# 아트 방향(docs/art/art_direction.md §11): 실·요기·이슬 어휘. 선으로 두른 닫힌 둘레 금지(감김 띠는 열린 호),
# 실은 가는 텍스처 띠(밝은 코어)다. 그리기는 게임 좌표, draw_set_transform 없음(GRT-061), 난수 없음(위치·시각 해시).
# 색: 은백 비단(혼합 몸 + 가산 광택), 금빛·핏빛 변형, 요기는 낮은 알파 보라.

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

# ---------------------------------------------------------------- 박자(초) · 치수(게임 좌표)
const WEB_EXPAND_SEC := 0.2
const LANDING_SEC := 0.40
const BURST_SEC := 0.55
const RESCUE_BURST_SEC := 0.50
const WEB_ALPHA_LONG_DIAMETER_RATIO := 1053.0 / 1254.0
const BUNDLE_RADIUS := 18.0
const BALL_RADIUS := 14.3
const THREAD_SEGMENTS := 18
const THREAD_SEGMENTS_LOD := 11
const BAND_SEGMENTS := 20
const BAND_SEGMENTS_LOD := 12
# 짧은 실(바퀴살·짧은 매달린 실)과 풀린 가닥의 마디 수.
const SHORT_SEGMENTS := 4
const LOOSE_SEGMENTS := 6
const EMPTY_INFO := {}
const LOD_QUALITY := 0.75
const DEW_PER_TRAP := 5
const DEW_PER_GOLDEN_TRAP := 8
const TEAR_WEDGES := 7
const BURST_FIBERS := 10
const BURST_FIBERS_LOD := 7
const RESCUE_FIBERS := 14
const RESCUE_FIBERS_LOD := 9

# ---------------------------------------------------------------- 색
const SILK := Color(0.93, 0.94, 0.98)
const SILK_SHADOW := Color(0.03, 0.04, 0.03)
const MIST := Color(0.36, 0.22, 0.46)
const GOLD := Color(1.0, 0.82, 0.36)
const RAGE := Color(0.95, 0.26, 0.22)
const RAGE_SMOKE := Color(0.20, 0.04, 0.05)
const DEW := Color(0.86, 0.95, 1.0)
const DUST := Color(0.80, 0.82, 0.78)

const TEXTURE_KEYS := ["thread", "fiber", "soft"]
const THREAD_W := 64
const THREAD_H := 16
const FIBER_SIZE := 32
const SOFT_SIZE := 64
const NOISE_SEED := 20261016

static var _textures: Dictionary = {}


# 한 프레임에 그릴 거미줄 상태(게임 좌표, 셰이크 제외). 호스트·즉시 그리기 폴백이 하나씩 들고 제자리에서 고친다.
class WebView extends RefCounted:
	var projectiles: Array = []
	var traps: Array = []
	var bursts: Array = []
	# 덫 중심(Vector2) → {rotation, radius, golden, rage, phase0, warped}: 끊김 쐐기가 그물 방향을 이어받고 착지 뒤 시간을 잰다.
	var trap_info: Dictionary = {}
	var rescue_phase := ""
	var rescue_progress := 0.0
	var rescue_ball := Vector2.ZERO
	var boss_anchor := Vector2.ZERO
	# 내리치기 뒤 실 조각(호스트가 물리 시계로 이어 그린다). 나이 < 0 이면 없음.
	var rescue_burst_pos := Vector2.ZERO
	var rescue_burst_age := -1.0
	var web_texture: Texture2D = null
	var quality := 1.0
	# 즉시 그리기 폴백에서만 더하는 배우 셰이크(호스트는 겹 위치가 셰이크를 진다).
	var offset := Vector2.ZERO

	func is_empty() -> bool:
		return projectiles.is_empty() and traps.is_empty() and bursts.is_empty() and rescue_phase == "" and rescue_burst_age < 0.0


var last_draw_count := 0
var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _quad_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
var _poly_uvs := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _strip_points := PackedVector2Array()
var _strip_colors := PackedColorArray()
var _strip_uvs := PackedVector2Array()
var _strip_index_cache: Dictionary = {}
var _no_bones := PackedInt32Array()
var _no_weights := PackedFloat32Array()


func _init() -> void:
	var most := maxi(THREAD_SEGMENTS, BAND_SEGMENTS)
	_strip_points.resize((most + 1) * 2)
	_strip_colors.resize((most + 1) * 2)
	_strip_uvs.resize((most + 1) * 2)
	for segments in [THREAD_SEGMENTS, THREAD_SEGMENTS_LOD, BAND_SEGMENTS, BAND_SEGMENTS_LOD, SHORT_SEGMENTS, LOOSE_SEGMENTS]:
		_strip_index_cache[segments] = _build_strip_indices(segments)


# ---------------------------------------------------------------- 프리웜

static func prewarm_textures() -> void:
	if is_prewarmed():
		return
	ImpactFlareTextureCache.get_glow_texture()
	ImpactFlareTextureCache.get_sparkle_texture()
	var data := _blank(THREAD_W, THREAD_H)
	_fill_thread(data, THREAD_W, THREAD_H)
	_textures["thread"] = _make_texture(THREAD_W, THREAD_H, data)
	data = _blank(FIBER_SIZE, FIBER_SIZE)
	_fill_fiber(data, FIBER_SIZE, FIBER_SIZE)
	_textures["fiber"] = _make_texture(FIBER_SIZE, FIBER_SIZE, data)
	data = _blank(SOFT_SIZE, SOFT_SIZE)
	_fill_soft(data, SOFT_SIZE, SOFT_SIZE)
	_textures["soft"] = _make_texture(SOFT_SIZE, SOFT_SIZE, data)


static func is_prewarmed() -> bool:
	for key in TEXTURE_KEYS:
		if not _textures.has(key) or _textures[key] == null:
			return false
	return ImpactFlareTextureCache.peek_glow_texture() != null and ImpactFlareTextureCache.peek_sparkle_texture() != null


static func get_texture(key: String) -> Texture2D:
	return _textures.get(key, null) as Texture2D


static func reset_for_test() -> void:
	_textures.clear()


# ---------------------------------------------------------------- 박자 함수(정적, 결정적)

static func window(t: float, from_t: float, to_t: float) -> float:
	return clampf((t - from_t) / maxf(0.0001, to_t - from_t), 0.0, 1.0)


static func ease_out_cubic(t: float) -> float:
	var k := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - k * k * k


static func ease_out_quad(t: float) -> float:
	var k := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - k * k


# 판정과 같은 비행 이징(stage2_arachne_boss_state._get_projectile_pos).
static func projectile_head(projectile: Dictionary) -> Vector2:
	var start := _as_vector2(projectile.get("start", Vector2.ZERO))
	var target := _as_vector2(projectile.get("target", Vector2.ZERO))
	return start.lerp(target, ease_out_quad(projectile_ratio(projectile)))


static func projectile_ratio(projectile: Dictionary) -> float:
	return clampf(float(projectile.get("age", 0.0)) / maxf(0.001, float(projectile.get("duration", 0.58))), 0.0, 1.0)


# 착지 펼침 배율: 펼쳐지는 0.2 s 동안 탄성 있게 넘쳤다(약 1.17) 자리 잡고, 그 뒤 0.25 s 잔떨림.
static func open_scale(expand: float, settled_age: float) -> float:
	var o := 1.0 - clampf(expand / WEB_EXPAND_SEC, 0.0, 1.0)
	if o < 1.0:
		return maxf(0.0, 1.0 - pow(1.0 - o, 2.2) * cos(o * 5.0))
	return 1.0 + 0.03 * sin(settled_age * 30.0) * exp(-settled_age * 12.0)


# 착지(펼침 시작) 뒤 시간: 덫 phase 는 물리 틱마다 step × 3 씩 오른다(stage2_arachne_boss_state._update_web_traps).
static func trap_age(trap: Dictionary, info: Dictionary) -> float:
	return maxf(0.0, (float(trap.get("phase", 0.0)) - float(info.get("phase0", trap.get("phase", 0.0)))) / 3.0)


static func tint_for(golden: bool, rage: bool) -> Color:
	if golden:
		return GOLD
	if rage:
		return RAGE
	return SILK


# 그물 그림이 판정 반지름 r 을 덮는 화면 폭(게임 좌표): 승인 그림의 긴 지름이 2r 이 되게.
static func web_span(radius: float) -> float:
	return radius * 2.0 / WEB_ALPHA_LONG_DIAMETER_RATIO


static func hash01(x: int, y: int, seed_value: int) -> float:
	var h := (x * 374761393 + y * 668265263 + seed_value * 1274126177) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65535.0


static func position_seed(pos: Vector2) -> int:
	return int(roundf(pos.x * 7.0)) * 92821 + int(roundf(pos.y * 11.0)) * 68917


# ---------------------------------------------------------------- 겹 그리기
# 혼합(아래): 그림자·실 몸통·요기·실 먼지·쐐기 조각 몸통·고치 막.
func draw_body_layer(canvas: CanvasItem, view: WebView) -> int:
	last_draw_count = 0
	var thread := get_texture("thread")
	var fiber := get_texture("fiber")
	var soft := get_texture("soft")
	if canvas == null or view == null or thread == null or fiber == null or soft == null:
		return 0
	var lod := view.quality < LOD_QUALITY
	for value in view.projectiles:
		if value is Dictionary:
			_draw_projectile(canvas, view, value, thread, fiber, soft, true, 1.0, lod)
	for value in view.traps:
		if value is Dictionary:
			_draw_trap_body(canvas, view, value, thread, soft, lod)
	for value in view.bursts:
		if value is Dictionary:
			_draw_burst(canvas, view, value, fiber, soft, true, 1.0, lod)
	_draw_rescue(canvas, view, thread, fiber, soft, true, 1.0, lod)
	return last_draw_count


# 가산(위): 실 광택 코어·덩이 하이라이트·착지 섬광·이슬·쐐기 하이라이트·고치 반짝임.
func draw_glow_layer(canvas: CanvasItem, view: WebView, alpha_scale: float = 1.0) -> int:
	last_draw_count = 0
	var thread := get_texture("thread")
	var fiber := get_texture("fiber")
	var glow := ImpactFlareTextureCache.peek_glow_texture()
	var sparkle := ImpactFlareTextureCache.peek_sparkle_texture()
	var soft := get_texture("soft")
	if canvas == null or view == null or thread == null or fiber == null or glow == null or sparkle == null or soft == null:
		return 0
	var lod := view.quality < LOD_QUALITY
	for value in view.projectiles:
		if value is Dictionary:
			_draw_projectile(canvas, view, value, thread, fiber, soft, false, alpha_scale, lod)
	for value in view.traps:
		if value is Dictionary:
			_draw_trap_glow(canvas, view, value, thread, glow, soft, sparkle, alpha_scale, lod)
	for value in view.bursts:
		if value is Dictionary:
			_draw_burst(canvas, view, value, fiber, glow, false, alpha_scale, lod)
	_draw_rescue(canvas, view, thread, fiber, soft, false, alpha_scale, lod)
	return last_draw_count


# ---------------------------------------------------------------- 비행

func _draw_projectile(
	canvas: CanvasItem, view: WebView, projectile: Dictionary, thread: Texture2D, fiber: Texture2D,
	glow: Texture2D, body: bool, alpha_scale: float, lod: bool
) -> void:
	var start := _as_vector2(projectile.get("start", Vector2.ZERO)) + view.offset
	var ratio := projectile_ratio(projectile)
	var head := projectile_head(projectile) + view.offset
	var age := float(projectile.get("age", 0.0))
	var golden := bool(projectile.get("golden", false))
	var rage := bool(projectile.get("rage", false))
	var tint := tint_for(golden, rage)
	var seed_value := position_seed(_as_vector2(projectile.get("target", Vector2.ZERO)))
	var axis := head - start
	var length := axis.length()
	if length < 2.0:
		return
	var normal := Vector2(-axis.y, axis.x) / length
	# 실이 처졌다가(초반) 팽팽해진다(끝). 옆으로 휘는 쪽은 발사마다 다르다.
	var side := 1.0 if hash01(1, 1, seed_value) > 0.5 else -1.0
	var sag := normal * side * (16.0 + length * 0.11) * (1.0 - ease_out_quad(ratio)) + normal * 2.5 * sin(age * 16.0)
	var control := (start + head) * 0.5 + sag
	var segments := THREAD_SEGMENTS_LOD if lod else THREAD_SEGMENTS
	var spin := age * 9.0 + hash01(2, 1, seed_value) * TAU
	if body:
		# 요기 꼬리: 덩이 뒤 실 위에 옅은 보랏빛(분노는 검붉은 연기) 덩어리.
		var mist_color := RAGE_SMOKE if rage else MIST
		for index in 4:
			var t := 1.0 - 0.10 * float(index + 1)
			var p := _bezier(start, control, head, t)
			_quad(canvas, glow, p, Vector2.ONE * (46.0 + 14.0 * float(index)), 0.0, Color(mist_color, 0.24 * (1.0 - 0.18 * float(index)) * window(ratio, 0.0, 0.15)))
		_thread(canvas, thread, start + Vector2(2.0, 3.0), control + Vector2(2.0, 3.0), head + Vector2(2.0, 3.0), 5.0, Color(SILK_SHADOW, 0.22), segments, 0.0, 0.0, 0.0)
		for strand in 3:
			var lateral := (float(strand) - 1.0) * 3.0
			_thread(canvas, thread, start, control, head, 2.8, Color(tint, 0.66), segments, lateral, 11.0, float(strand) * 2.1 + age * 6.0)
		# 덩이: 뭉친 실타래가 구르며 날아간다(끝 무렵 조금 커지며 그물이 비어져 나온다).
		var unfurl := window(ratio, 0.72, 1.0)
		var bundle := BUNDLE_RADIUS * (1.0 + 0.30 * unfurl)
		_quad(canvas, glow, head + Vector2(2.0, 3.0), Vector2.ONE * bundle * 2.4, 0.0, Color(SILK_SHADOW, 0.30))
		_yarn(canvas, thread, glow, head, bundle * 0.85, 1.0, spin, spin * 0.5, 1.0, tint, true, 1.0, lod)
		# 실 보풀: 실타래에서 비어져 나온 가는 실(끝 무렵 더 크게). 승인 그물 그림은 밉맵이 없어 이 크기로 줄이면
		# 반짝이 잡음이 되므로 덩이에는 쓰지 않는다.
		var tufts := 4 if lod else 6
		for index in tufts:
			var h := hash01(index, 4, seed_value)
			var angle := spin * 0.7 + TAU * (float(index) + h * 0.5) / float(tufts)
			var tuft := head + Vector2(cos(angle), sin(angle)) * bundle * (0.75 + 0.35 * unfurl)
			_quad(canvas, fiber, tuft, Vector2.ONE * (12.0 + 8.0 * unfurl), angle + h * 2.0, Color(tint, 0.70))
		# 풀린 실: 덩이 뒤로 나부끼는 가는 가닥.
		var back := -axis / length
		for index in 5:
			var h := hash01(index, 3, seed_value)
			var dir := back.rotated((h - 0.5) * 1.6)
			var tip := head + dir * (14.0 + 12.0 * h) + normal * 4.0 * sin(age * 22.0 + float(index) * 1.7)
			var mid := (head + tip) * 0.5 + normal * 3.0 * sin(age * 17.0 + float(index))
			_thread(canvas, thread, head, mid, tip, 1.6, Color(tint, 0.50), LOOSE_SEGMENTS, 0.0, 0.0, 0.0)
		return
	# 가산: 실 광택 코어 + 넓은 옅은 광대, 덩이 하이라이트, 끝 무렵 비어져 나오는 바퀴살.
	_thread(canvas, thread, start, control, head, 14.0, Color(tint, 0.14 * alpha_scale), segments, 0.0, 0.0, 0.0)
	_thread(canvas, thread, start, control, head, 1.5, Color(tint.lightened(0.3), 0.70 * alpha_scale), segments, 0.0, 0.0, 0.0)
	var unfurl := window(ratio, 0.72, 1.0)
	var size := (BUNDLE_RADIUS * 2.0) * (1.0 + 0.30 * unfurl)
	_quad(canvas, glow, head, Vector2.ONE * size * 1.3, 0.0, Color(tint, 0.18 * alpha_scale))
	_yarn(canvas, thread, glow, head, size * 0.425, 1.0, spin, spin * 0.5, 1.0, tint, false, alpha_scale, lod)
	if view.web_texture != null:
		if unfurl > 0.0:
			for spoke in 8:
				var angle := spin + TAU * float(spoke) / 8.0
				var tip := head + Vector2(cos(angle), sin(angle)) * (size * 0.5 + 16.0 * unfurl)
				_thread(canvas, thread, head, (head + tip) * 0.5, tip, 1.4, Color(tint, 0.55 * unfurl * alpha_scale), SHORT_SEGMENTS, 0.0, 0.0, 0.0)
	if golden:
		for index in 4:
			var t := 1.0 - 0.14 * float(index + 1)
			var p := _bezier(start, control, head, t)
			_quad(canvas, ImpactFlareTextureCache.peek_sparkle_texture(), p, Vector2.ONE * (16.0 - 2.0 * float(index)), age * 3.0 + float(index), Color(GOLD, 0.6 * alpha_scale))


# ---------------------------------------------------------------- 덫(자리 잡은 그물은 호스트 Sprite2D, 여기서는 둘레만)

func _draw_trap_body(canvas: CanvasItem, view: WebView, trap: Dictionary, thread: Texture2D, glow: Texture2D, lod: bool) -> void:
	var center := _as_vector2(trap.get("pos", Vector2.ZERO))
	var info: Dictionary = view.trap_info.get(center, EMPTY_INFO)
	var pos := center + view.offset
	var radius := float(trap.get("radius", 50.0))
	var rotation := float(info.get("rotation", trap.get("visual_rotation", 0.0)))
	var age := trap_age(trap, info)
	var golden := bool(trap.get("golden", false))
	var rage := bool(trap.get("rage", false))
	var tint := tint_for(golden, rage)
	var scale := open_scale(float(trap.get("expand", 0.0)), maxf(0.0, age - WEB_EXPAND_SEC))
	var seed_value := position_seed(center)
	# 바닥 그림자: 어느 층 바닥에서도 그물이 떠 보이지 않게. 패들이 휘게 만드는 동안은 옅게(그림자는 휘지 않는다).
	if view.web_texture != null and scale > 0.02:
		var shadow_alpha := 0.26 * (0.35 if bool(info.get("warped", false)) else 1.0)
		_quad(canvas, view.web_texture, pos + Vector2(2.5, 3.5), Vector2.ONE * web_span(radius) * scale, rotation, Color(SILK_SHADOW, shadow_alpha))
	if age < LANDING_SEC:
		# 실 먼지: 테두리 둘레로 퍼지며 사라진다.
		for index in 7:
			var h := hash01(index, 5, seed_value)
			var angle := rotation + TAU * (float(index) + h * 0.6) / 7.0
			var spread := ease_out_cubic(age / LANDING_SEC)
			var dust_pos := pos + Vector2(cos(angle), sin(angle)) * radius * (0.55 + 0.55 * spread)
			_quad(canvas, glow, dust_pos, Vector2.ONE * (18.0 + 22.0 * spread), 0.0, Color(DUST, 0.30 * (1.0 - spread)))
		# 바퀴살 실이 튀어 나간다(몸통).
		var shot := ease_out_cubic(window(age, 0.0, 0.12))
		var fade := 1.0 - window(age, 0.14, 0.34)
		if fade > 0.0:
			for spoke in 8:
				var angle := rotation + TAU * float(spoke) / 8.0 + (hash01(spoke, 6, seed_value) - 0.5) * 0.2
				var tip := pos + Vector2(cos(angle), sin(angle)) * radius * 1.15 * shot
				_thread(canvas, thread, pos, (pos + tip) * 0.5, tip, 2.2, Color(tint, 0.65 * fade), SHORT_SEGMENTS, 0.0, 0.0, 0.0)
		# 보스와 이어졌던 실 토막이 위에서 말리며 떨어진다.
		var drop := window(age, 0.0, 0.32)
		if drop < 1.0:
			var top := pos + Vector2(6.0 * sin(age * 9.0), -120.0 * (1.0 - drop) - 20.0)
			var curl := pos + Vector2(18.0 * drop, -30.0 - 40.0 * (1.0 - drop))
			_thread(canvas, thread, top, curl, pos, 1.8, Color(tint, 0.55 * (1.0 - drop)), THREAD_SEGMENTS_LOD if lod else THREAD_SEGMENTS, 0.0, 0.0, 0.0)
	if rage:
		# 분노 그물: 검붉은 연기가 천천히 피어오른다.
		var phase := float(trap.get("phase", 0.0))
		for index in 2:
			var cycle := fposmod(phase * 0.16 + hash01(index, 7, seed_value), 1.0)
			var smoke_pos := pos + Vector2((hash01(index, 8, seed_value) - 0.5) * radius, -radius * 0.2 - 50.0 * cycle)
			_quad(canvas, glow, smoke_pos, Vector2.ONE * (26.0 + 20.0 * cycle), 0.0, Color(RAGE_SMOKE, 0.22 * sin(cycle * PI)))


func _draw_trap_glow(
	canvas: CanvasItem, view: WebView, trap: Dictionary, thread: Texture2D, glow: Texture2D,
	soft: Texture2D, sparkle: Texture2D, alpha_scale: float, lod: bool
) -> void:
	var center := _as_vector2(trap.get("pos", Vector2.ZERO))
	var info: Dictionary = view.trap_info.get(center, EMPTY_INFO)
	var pos := center + view.offset
	var radius := float(trap.get("radius", 50.0))
	var rotation := float(info.get("rotation", trap.get("visual_rotation", 0.0)))
	var age := trap_age(trap, info)
	var golden := bool(trap.get("golden", false))
	var rage := bool(trap.get("rage", false))
	var tint := tint_for(golden, rage)
	var seed_value := position_seed(center)
	if age < LANDING_SEC:
		# 착지 섬광과 바퀴살 광택.
		_quad(canvas, glow, pos, Vector2.ONE * radius * 2.6, 0.0, Color(tint, 0.50 * (1.0 - window(age, 0.0, 0.14)) * alpha_scale))
		var shot := ease_out_cubic(window(age, 0.0, 0.12))
		var fade := 1.0 - window(age, 0.14, 0.34)
		if fade > 0.0:
			for spoke in 8:
				var angle := rotation + TAU * float(spoke) / 8.0 + (hash01(spoke, 6, seed_value) - 0.5) * 0.2
				var tip := pos + Vector2(cos(angle), sin(angle)) * radius * 1.15 * shot
				_thread(canvas, thread, pos, (pos + tip) * 0.5, tip, 1.3, Color(tint.lightened(0.3), 0.60 * fade * alpha_scale), SHORT_SEGMENTS, 0.0, 0.0, 0.0)
	if age < WEB_EXPAND_SEC * 0.5:
		return
	var settle := window(age, WEB_EXPAND_SEC, WEB_EXPAND_SEC + 0.3)
	# 옅은 은빛 후광: 가는 실 그물이 바닥 위에서 존재감을 갖게(판정 반지름 밖으로 번지지 않게 약하게).
	_quad(canvas, soft, pos, Vector2.ONE * radius * 2.4, 0.0, Color(tint, 0.10 * settle * alpha_scale))
	# 이슬: 실을 타고 천천히 바깥으로 번지며 반짝인다.
	var phase := float(trap.get("phase", 0.0))
	var count := DEW_PER_GOLDEN_TRAP if golden else DEW_PER_TRAP
	if lod:
		count = maxi(3, count - 2)
	for index in count:
		var h1 := hash01(index, 9, seed_value)
		var h2 := hash01(index, 10, seed_value)
		var angle := rotation + TAU * (float(index) + h1 * 0.5) / float(count)
		var crawl := fposmod(phase * 0.035 + h2, 1.0)
		var dew_pos := pos + Vector2(cos(angle), sin(angle)) * radius * (0.22 + 0.70 * crawl)
		var twinkle := 0.5 + 0.5 * sin(phase * 2.3 + h1 * TAU)
		var dew_color := GOLD if golden else (RAGE.lightened(0.35) if rage else DEW)
		_quad(canvas, sparkle, dew_pos, Vector2.ONE * (11.0 + 8.0 * twinkle), h2 * TAU, Color(dew_color, (0.35 + 0.60 * twinkle) * settle * alpha_scale))


# ---------------------------------------------------------------- 끊김

func _draw_burst(
	canvas: CanvasItem, view: WebView, burst: Dictionary, fiber: Texture2D, glow: Texture2D,
	body: bool, alpha_scale: float, lod: bool
) -> void:
	var center := _as_vector2(burst.get("pos", Vector2.ZERO))
	var pos := center + view.offset
	var age := float(burst.get("age", 0.0))
	var t := clampf(age / BURST_SEC, 0.0, 1.0)
	var golden := bool(burst.get("golden", false))
	var rage := bool(burst.get("rage", false))
	var tint := tint_for(golden, rage)
	var seed_value := position_seed(center)
	var info: Dictionary = view.trap_info.get(center, EMPTY_INFO)
	var fade := 1.0 - smoothstep(0.30, 1.0, t)
	if not body:
		_quad(canvas, glow, pos, Vector2.ONE * 110.0 * (0.8 + 0.4 * t), 0.0, Color(tint, 0.45 * (1.0 - window(t, 0.0, 0.18)) * alpha_scale))
	if not info.is_empty() and view.web_texture != null:
		# 그물 그림 자체를 쐐기로 찢어 튕겨 낸다(쐐기마다 같은 UV 조각, 그물 방향 그대로).
		var radius := float(info.get("radius", 50.0))
		var rotation := float(info.get("rotation", 0.0))
		var half_span := web_span(radius) * 0.5
		for wedge in TEAR_WEDGES:
			var h := hash01(wedge, 11, seed_value)
			var a0 := TAU * float(wedge) / float(TEAR_WEDGES)
			var a1 := TAU * float(wedge + 1) / float(TEAR_WEDGES)
			var am := (a0 + a1) * 0.5
			var bisector := Vector2(cos(am + rotation), sin(am + rotation))
			var shift := bisector * (radius * 0.12 + 64.0 * ease_out_cubic(t)) + Vector2(0.0, 30.0 * t * t)
			var twist := (h - 0.5) * 1.8 * t
			var shrink := 1.0 - 0.18 * t
			var hub := pos + shift
			var color := Color(tint.darkened(0.08), 0.80 * fade) if body else Color(tint, 0.55 * alpha_scale * fade)
			_wedge(canvas, view.web_texture, hub, a0, am, a1, rotation + twist, half_span * shrink, color)
	# 실 가닥이 말리며 흩어진다(덫이 없던 자리는 실 뭉치가 터진다).
	var fiber_count := BURST_FIBERS_LOD if lod else BURST_FIBERS
	if info.is_empty():
		fiber_count += 4
	for index in fiber_count:
		var h1 := hash01(index, 12, seed_value)
		var h2 := hash01(index, 13, seed_value)
		var dir := Vector2.from_angle(TAU * (float(index) + h1 * 0.7) / float(fiber_count))
		var travel := (36.0 + 50.0 * h2) * ease_out_cubic(t)
		var fiber_pos := pos + dir * (10.0 + travel) + Vector2(0.0, 24.0 * t * t)
		var color := Color(tint, (0.75 if body else 0.45 * alpha_scale) * fade)
		_quad(canvas, fiber, fiber_pos, Vector2.ONE * (16.0 + 8.0 * h2), h1 * TAU + (h2 - 0.5) * 7.0 * t, color)


# ---------------------------------------------------------------- 실공묶기

func _draw_rescue(
	canvas: CanvasItem, view: WebView, thread: Texture2D, fiber: Texture2D, glow: Texture2D,
	body: bool, alpha_scale: float, lod: bool
) -> void:
	var boss := view.boss_anchor + view.offset
	var ball := view.rescue_ball + view.offset
	var p := view.rescue_progress
	var segments := THREAD_SEGMENTS_LOD if lod else THREAD_SEGMENTS
	match view.rescue_phase:
		"shoot":
			var head := boss.lerp(ball, ease_out_quad(p))
			var control := (boss + head) * 0.5 + _side_normal(boss, head) * 12.0 * (1.0 - p)
			_rescue_thread(canvas, thread, boss, control, head, body, alpha_scale, segments, 0.0)
			if p < 0.9:
				# 실 끝 실타래(거미줄 발사 덩이와 같은 그림).
				var spin := p * 14.0
				if not body:
					_quad(canvas, glow, head, Vector2.ONE * BUNDLE_RADIUS * 2.4, 0.0, Color(SILK, 0.35 * alpha_scale))
				_yarn(canvas, thread, glow, head, BUNDLE_RADIUS * 0.6, 1.0, spin, spin * 0.5, 1.0, SILK, body, alpha_scale, lod)
			# 올가미: 닿는 순간부터 공을 감는다.
			var wrap := window(p, 0.65, 1.0)
			if wrap > 0.0:
				_cocoon(canvas, thread, glow, ball, wrap, p * 3.0, 0.0, body, alpha_scale, lod)
			if not body:
				_quad(canvas, glow, ball, Vector2.ONE * 70.0, 0.0, Color(SILK, 0.40 * window(p, 0.7, 1.0) * alpha_scale))
		"hold_wait":
			var tremble := Vector2(sin(p * 71.0), cos(p * 53.0)) * 1.2
			_rescue_thread(canvas, thread, boss, (boss + ball) * 0.5 + Vector2(0.0, 2.0 * sin(p * 40.0)), ball + tremble, body, alpha_scale, segments, 0.0)
			_cocoon(canvas, thread, glow, ball + tremble, 1.0, 0.6 + p * 1.2, 0.0, body, alpha_scale, lod)
			_mist(canvas, glow, boss, body, 0.14)
		"pull":
			var vibrate := 2.6 * sin(p * 120.0)
			var control := (boss + ball) * 0.5 + _side_normal(boss, ball) * vibrate
			_rescue_thread(canvas, thread, boss, control, ball, body, alpha_scale, segments, 1.0)
			var lean := (boss - ball).angle() + PI * 0.5
			_cocoon(canvas, thread, glow, ball, 1.0, 1.8 + p * 2.0, lean * 0.35, body, alpha_scale, lod)
			_mist(canvas, glow, boss, body, 0.18)
			# 당겨지는 실에서 실 부스러기가 떨어진다.
			for index in (3 if lod else 5):
				var h := hash01(index, 14, 77)
				var along := fposmod(h + p * 1.3, 1.0)
				var fiber_pos := boss.lerp(ball, along) + Vector2(10.0 * (h - 0.5), 26.0 * fposmod(p * 2.0 + h, 1.0))
				var color := Color(SILK, (0.55 if body else 0.30 * alpha_scale) * (1.0 - fposmod(p * 2.0 + h, 1.0)))
				_quad(canvas, fiber, fiber_pos, Vector2.ONE * 13.0, h * TAU + p * 6.0, color)
			if not body:
				_quad(canvas, glow, boss, Vector2.ONE * 46.0, 0.0, Color(SILK, 0.30 * alpha_scale))
		"hold":
			var swing := 0.25 * sin(p * TAU * 1.5)
			var pulse := 1.0 + 0.06 * sin(p * TAU * 3.0)
			_rescue_thread(canvas, thread, boss, (boss + ball) * 0.5, ball, body, alpha_scale, LOOSE_SEGMENTS, 0.0)
			_cocoon(canvas, thread, glow, ball, pulse, 2.4 + p * 2.5, swing, body, alpha_scale, lod)
			_mist(canvas, glow, ball, body, 0.12)
		"strike":
			var burst := ease_out_cubic(p)
			_cocoon(canvas, thread, glow, ball, 1.0 + 0.6 * burst, 3.0, 0.0, body, alpha_scale * (1.0 - p), lod)
			if not body:
				_quad(canvas, glow, ball, Vector2.ONE * (60.0 + 60.0 * burst), 0.0, Color(SILK, 0.70 * (1.0 - p) * alpha_scale))
	if view.rescue_burst_age >= 0.0:
		_rescue_shreds(canvas, view, fiber, glow, body, alpha_scale, lod)


func _rescue_thread(
	canvas: CanvasItem, thread: Texture2D, a: Vector2, c: Vector2, b: Vector2, body: bool,
	alpha_scale: float, segments: int, tension: float
) -> void:
	if body:
		_thread(canvas, thread, a + Vector2(2.0, 3.0), c + Vector2(2.0, 3.0), b + Vector2(2.0, 3.0), 4.6, Color(SILK_SHADOW, 0.22), segments, 0.0, 0.0, 0.0)
		for strand in 2:
			_thread(canvas, thread, a, c, b, 2.4, Color(SILK, 0.62), segments, (float(strand) - 0.5) * 2.0, 9.0, float(strand) * 2.4)
		return
	_thread(canvas, thread, a, c, b, 13.0 + 5.0 * tension, Color(SILK, (0.13 + 0.06 * tension) * alpha_scale), segments, 0.0, 0.0, 0.0)
	_thread(canvas, thread, a, c, b, 1.5, Color(SILK.lightened(0.3), (0.70 + 0.2 * tension) * alpha_scale), segments, 0.0, 0.0, 0.0)


# 고치: 공을 감싼 방추형 실타래(세로로 1.35 배, 위아래 끝에 실 꼬리). amount 0..1 은 감긴 정도, 1 보다 크면 그만큼 부푼다.
func _cocoon(
	canvas: CanvasItem, thread: Texture2D, soft: Texture2D, center: Vector2, amount: float,
	spin: float, lean: float, body: bool, alpha_scale: float, lod: bool
) -> void:
	if amount <= 0.01:
		return
	_yarn(canvas, thread, soft, center, (BALL_RADIUS + 2.0) * maxf(1.0, amount), 1.35, spin, lean,
		clampf(amount, 0.0, 1.0), SILK, body, alpha_scale, lod)


# 실타래: 양감 있는 비단 몸통(바깥 은회색 → 안쪽 흰색) 위에 대각으로 엇갈려 감긴 실(앞면 반 바퀴씩, 닫힌 고리 아님).
# elongation > 1 이면 위아래가 가는 방추형이 되고 끝에 실 꼬리가 달린다. cover 0..1 은 감긴 정도.
func _yarn(
	canvas: CanvasItem, thread: Texture2D, soft: Texture2D, center: Vector2, radius: float, elongation: float,
	spin: float, lean: float, cover: float, tint: Color, body: bool, alpha_scale: float, lod: bool
) -> void:
	if cover <= 0.01 or radius <= 0.5:
		return
	var segments := BAND_SEGMENTS_LOD if lod else BAND_SEGMENTS
	var long_axis := Vector2(-sin(lean), cos(lean))
	var across := Vector2(cos(lean), sin(lean))
	var size := Vector2(radius * 2.5, radius * 2.5 * elongation)
	if body:
		_quad(canvas, soft, center, size * 1.15, lean, Color(tint.darkened(0.25), 0.55 * cover * alpha_scale))
		_quad(canvas, soft, center - long_axis * radius * 0.18 - across * radius * 0.12, size * 0.72, lean, Color(tint, 0.75 * cover * alpha_scale))
	var strokes := 5 if lod else 7
	var half_length := radius * elongation
	for stroke in strokes:
		var h := hash01(stroke, 18, 53)
		var along := ((float(stroke) + 0.5) / float(strokes) - 0.5) * 2.0 * half_length * 0.86
		var k := along / maxf(0.001, half_length)
		var rx := radius * sqrt(maxf(0.0, 1.0 - k * k)) + 2.0
		var ry := 2.5 + 2.0 * h
		var diagonal := 0.5 if stroke % 2 == 0 else -0.5
		var rotation := lean + diagonal + (h - 0.5) * 0.4 + 0.12 * sin(spin + float(stroke) * 1.3)
		var band_center := center + long_axis * along
		var span := PI * 0.92 * cover
		if body:
			_ellipse_band(canvas, thread, band_center, rx, ry, rotation, 0.04 * PI, span, 2.0, Color(tint, 0.85 * alpha_scale), segments)
		else:
			_ellipse_band(canvas, thread, band_center, rx, ry, rotation, 0.04 * PI, span, 1.0, Color(tint.lightened(0.3), 0.55 * alpha_scale), segments)
	if elongation > 1.05 and cover > 0.6:
		var tail_alpha := (0.70 if body else 0.40) * alpha_scale * window(cover, 0.6, 1.0)
		var tail_width := 1.6 if body else 0.9
		var wave := across * 3.0 * sin(spin * 2.0)
		var top := center - long_axis * half_length * 0.95
		var top_end := center - long_axis * half_length * 1.55 + wave
		_thread(canvas, thread, top, (top + top_end) * 0.5, top_end, tail_width, Color(tint, tail_alpha), SHORT_SEGMENTS, 0.0, 0.0, 0.0)
		var bottom := center + long_axis * half_length * 0.95
		var bottom_end := center + long_axis * half_length * 1.55 - wave
		_thread(canvas, thread, bottom, (bottom + bottom_end) * 0.5, bottom_end, tail_width, Color(tint, tail_alpha), SHORT_SEGMENTS, 0.0, 0.0, 0.0)


func _mist(canvas: CanvasItem, glow: Texture2D, center: Vector2, body: bool, alpha: float) -> void:
	if body:
		_quad(canvas, glow, center + Vector2(0.0, 6.0), Vector2.ONE * 80.0, 0.0, Color(MIST, alpha))


func _rescue_shreds(canvas: CanvasItem, view: WebView, fiber: Texture2D, glow: Texture2D, body: bool, alpha_scale: float, lod: bool) -> void:
	var t := clampf(view.rescue_burst_age / RESCUE_BURST_SEC, 0.0, 1.0)
	if t >= 1.0:
		return
	var pos := view.rescue_burst_pos + view.offset
	var fade := 1.0 - smoothstep(0.25, 1.0, t)
	if not body:
		_quad(canvas, glow, pos, Vector2.ONE * 90.0 * (1.0 + t), 0.0, Color(SILK, 0.35 * (1.0 - window(t, 0.0, 0.2)) * alpha_scale))
	for index in (RESCUE_FIBERS_LOD if lod else RESCUE_FIBERS):
		var h1 := hash01(index, 15, 91)
		var h2 := hash01(index, 16, 91)
		# 아래(플레이어 쪽)로 쏠린 부채.
		var angle := PI * 0.5 + (h1 - 0.5) * 2.6
		var dir := Vector2(cos(angle), sin(angle))
		var shred_pos := pos + dir * (12.0 + (40.0 + 70.0 * h2) * ease_out_cubic(t)) + Vector2(0.0, 20.0 * t * t)
		var color := Color(SILK, (0.80 if body else 0.45 * alpha_scale) * fade)
		_quad(canvas, fiber, shred_pos, Vector2.ONE * (14.0 + 10.0 * h2), h1 * TAU + (h2 - 0.5) * 9.0 * t, color)
	if view.web_texture != null:
		for index in 3:
			var h := hash01(index, 17, 91)
			var dir := Vector2.from_angle(PI * 0.5 + (h - 0.5) * 2.0)
			var tuft := pos + dir * (20.0 + 60.0 * ease_out_cubic(t))
			var color := Color(SILK, (0.75 if body else 0.40 * alpha_scale) * fade)
			_quad(canvas, view.web_texture, tuft, Vector2.ONE * 20.0 * (1.0 - 0.3 * t), h * TAU + t * 5.0, color)


static func _side_normal(a: Vector2, b: Vector2) -> Vector2:
	var axis := b - a
	if axis.length_squared() < 0.0001:
		return Vector2.RIGHT
	axis = axis.normalized()
	return Vector2(-axis.y, axis.x)


# ---------------------------------------------------------------- 그리기 도구

static func _bezier(a: Vector2, c: Vector2, b: Vector2, t: float) -> Vector2:
	var k := 1.0 - t
	return a * (k * k) + c * (2.0 * k * t) + b * (t * t)


# 2차 베지어를 따라 늘인 실 띠(삼각형 배열 한 번). lateral·twist 로 가닥이 꼬인다.
func _thread(
	canvas: CanvasItem, texture: Texture2D, a: Vector2, c: Vector2, b: Vector2, width: float, color: Color,
	segments: int, lateral: float, twist: float, twist_phase: float
) -> void:
	if color.a <= 0.003 or width <= 0.2 or a.distance_squared_to(b) < 1.0:
		return
	for step in segments + 1:
		var t := float(step) / float(segments)
		var p := _bezier(a, c, b, t)
		var tangent := (c - a) * (2.0 * (1.0 - t)) + (b - c) * (2.0 * t)
		if tangent.length_squared() < 0.0001:
			tangent = b - a
		tangent = tangent.normalized()
		var normal := Vector2(-tangent.y, tangent.x)
		var center := p + normal * lateral * sin(twist * t + twist_phase)
		var half := width * 0.5
		_strip_points[step * 2] = center + normal * half
		_strip_points[step * 2 + 1] = center - normal * half
		_strip_uvs[step * 2] = Vector2(t, 0.0)
		_strip_uvs[step * 2 + 1] = Vector2(t, 1.0)
		_strip_colors[step * 2] = color
		_strip_colors[step * 2 + 1] = color
	_submit_strip(canvas, texture, segments)


# 기울어진 타원의 열린 호 띠(감김 띠).
func _ellipse_band(
	canvas: CanvasItem, texture: Texture2D, center: Vector2, rx: float, ry: float, rotation: float,
	start: float, span: float, width: float, color: Color, segments: int
) -> void:
	if color.a <= 0.003 or span <= 0.05:
		return
	var axis_x := Vector2(cos(rotation), sin(rotation))
	var axis_y := Vector2(-sin(rotation), cos(rotation))
	for step in segments + 1:
		var k := float(step) / float(segments)
		var theta := start + span * k
		var p := center + axis_x * (cos(theta) * rx) + axis_y * (sin(theta) * ry)
		var d := (axis_x * (-sin(theta) * rx) + axis_y * (cos(theta) * ry)).normalized()
		var normal := Vector2(-d.y, d.x)
		# 띠 양 끝은 가늘게(실 끝).
		var half := width * 0.5 * (0.35 + 0.65 * sin(k * PI))
		_strip_points[step * 2] = p + normal * half
		_strip_points[step * 2 + 1] = p - normal * half
		_strip_uvs[step * 2] = Vector2(k, 0.0)
		_strip_uvs[step * 2 + 1] = Vector2(k, 1.0)
		_strip_colors[step * 2] = color
		_strip_colors[step * 2 + 1] = color
	_submit_strip(canvas, texture, segments)


func _submit_strip(canvas: CanvasItem, texture: Texture2D, segments: int) -> void:
	# count 인자는 삼각형 수다(정점 수가 아니다). 이 세그먼트 수 전용 인덱스 배열을 통째로 쓴다(-1).
	var indices: PackedInt32Array = _strip_index_cache[segments]
	RenderingServer.canvas_item_add_triangle_array(
		canvas.get_canvas_item(), indices, _strip_points, _strip_colors, _strip_uvs,
		_no_bones, _no_weights, texture.get_rid(), -1
	)
	last_draw_count += 1


# 4점 텍스처 쿼드(GRT-066): 미리 만든 배열만 고쳐 제출한다.
func _quad(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, rotation: float, color: Color) -> void:
	if texture == null or color.a <= 0.003 or size.x <= 0.1 or size.y <= 0.1:
		return
	var half_x := Vector2(cos(rotation), sin(rotation)) * size.x * 0.5
	var half_y := Vector2(-sin(rotation), cos(rotation)) * size.y * 0.5
	_quad_points[0] = center - half_x - half_y
	_quad_points[1] = center + half_x - half_y
	_quad_points[2] = center + half_x + half_y
	_quad_points[3] = center - half_x + half_y
	for index in 4:
		_quad_colors[index] = color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)
	last_draw_count += 1


# 그물 쐐기 한 조각: 그물 중심 hub, 그물 좌표계 각 a0..a1(가운데 am), 반 폭 half_span, 그물 회전 rotation.
# 꼭짓점 = 중심·바깥 셋, UV 는 그물 그림의 같은 자리(조각이 그림 그대로 찢어져 나간다).
func _wedge(
	canvas: CanvasItem, texture: Texture2D, hub: Vector2, a0: float, am: float, a1: float,
	rotation: float, half_span: float, color: Color
) -> void:
	if color.a <= 0.003:
		return
	_quad_points[0] = hub
	_poly_uvs[0] = Vector2(0.5, 0.5)
	for index in 3:
		var angle := a0 if index == 0 else (am if index == 1 else a1)
		var local := Vector2(cos(angle), sin(angle))
		_quad_points[index + 1] = hub + local.rotated(rotation) * half_span
		_poly_uvs[index + 1] = Vector2(0.5, 0.5) + local * 0.5
	for index in 4:
		_quad_colors[index] = color
	canvas.draw_primitive(_quad_points, _quad_colors, _poly_uvs, texture)
	last_draw_count += 1


static func _build_strip_indices(segments: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	indices.resize(segments * 6)
	for step in segments:
		var a := step * 2
		indices[step * 6] = a
		indices[step * 6 + 1] = a + 1
		indices[step * 6 + 2] = a + 2
		indices[step * 6 + 3] = a + 1
		indices[step * 6 + 4] = a + 3
		indices[step * 6 + 5] = a + 2
	return indices


static func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	if value is Vector2i:
		return Vector2(value)
	return Vector2.ZERO


# ---------------------------------------------------------------- 텍스처 굽기(흰색 + 알파, 그릴 때 색을 입힌다)

static func _blank(width: int, height: int) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(width * height * 4)
	data.fill(255)
	return data


static func _make_texture(width: int, height: int, data: PackedByteArray) -> ImageTexture:
	var image := Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, data)
	return ImageTexture.create_from_image(image)


static func _alpha_byte(alpha: float) -> int:
	return int(clampf(alpha * 255.0 + 0.5, 0.0, 255.0))


# 비단실: 가로(실 방향)로 결이 약간 일렁이고 세로로 밝은 코어가 가늘게 모인다.
static func _fill_thread(data: PackedByteArray, width: int, height: int) -> void:
	for x in width:
		var fiber := 0.82 + 0.18 * sin(float(x) * 0.9 + 1.3) * sin(float(x) * 0.37)
		for y in height:
			var v := (float(y) / float(height - 1) - 0.5) / 0.20
			var core := exp(-v * v)
			data[(y * width + x) * 4 + 3] = _alpha_byte(core * fiber)


# 실 부스러기: 물결치며 끝이 가늘어지는 실오라기 한 가닥(S 자, 가로로 놓임).
static func _fill_fiber(data: PackedByteArray, width: int, height: int) -> void:
	for x in width:
		var u := float(x) / float(width - 1)
		var center := 0.5 + 0.24 * sin(u * TAU * 1.15 + 0.5) * sin(u * PI)
		var half := 0.055 * sin(u * PI) + 0.01
		for y in height:
			var v := float(y) / float(height - 1)
			var alpha := 1.0 - smoothstep(half * 0.45, half, absf(v - center))
			data[(y * width + x) * 4 + 3] = _alpha_byte(alpha * smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.92, 1.0, u)))


# 부드러운 덩어리: 테두리 고리 없이 가운데서 바깥으로 사그라드는 가우스(요기·먼지·비단 막·후광).
static func _fill_soft(data: PackedByteArray, width: int, height: int) -> void:
	for y in height:
		for x in width:
			var p := Vector2(float(x) / float(width - 1) - 0.5, float(y) / float(height - 1) - 0.5) * 2.0
			var r := p.length()
			data[(y * width + x) * 4 + 3] = _alpha_byte(exp(-r * r * 4.0) * (1.0 - smoothstep(0.85, 1.0, r)))
