extends RefCounted

# 상단 미니판 양옆의 상시 불씨 줄. 상태 수집/시간 전이는 Presentation 단일 소유.
# 기존 베이크 조각만 조회하고 box_rect에서 모든 치수를 파생한다.
#
# 자리 하나 = 등잔 접시(도자기 조각, 편당 배치 1회) + 켜진 자리의 불꽃 쿼드. 꺼진 자리는
# 불꽃 없이 접시만 남는다(빈 자리는 알파가 아니라 형태로 읽힌다). 켜진 접시는 불빛 반사
# 편색이 정점색으로 얹히고, 꺼진 접시는 어둑한 회색으로 가라앉는다.
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const TextureCache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const EmberPresentationTextureCache := TextureCache
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")

const PLAYER_CORE_COLOR := Color(0.93, 0.99, 1.0)
const PLAYER_HALO_COLOR := Color(0.20, 0.62, 0.92)
const BOSS_CORE_COLOR := Color(1.0, 0.67, 0.43)
const BOSS_HALO_COLOR := Color(0.80, 0.17, 0.12)
# 폴백 레일(띠 크롬이 없을 때만)의 평면 판 색.
const SOCKET_SHADOW := Color(0.16, 0.12, 0.075)
const SOCKET_BODY := Color(0.29, 0.225, 0.13)
const SOCKET_RIM := Color(0.43, 0.36, 0.24)
# 접시 정점색(도자기 조각에 곱셈). 위 두 점 = 입술·안벽(불빛 반사), 아래 두 점 = 몸통.
const DISH_LIT_TOP_PLAYER := Color(0.86, 0.95, 1.0)
const DISH_LIT_TOP_BOSS := Color(1.0, 0.91, 0.74)
const DISH_LIT_BOTTOM := Color(1.0, 1.0, 1.0)
# 꺼진 접시: 어둑한 회색으로 가라앉되 형태는 남는다.
const DISH_UNLIT_TOP := Color(0.76, 0.77, 0.80)
const DISH_UNLIT_BOTTOM := Color(0.64, 0.64, 0.66)
const MAX_REVEAL_MSEC := 600.0
const MAX_REVEAL_COLOR := Color(0.85, 0.92, 1.0, 0.95)
# 접시 자리의 세로 구간(아이콘 높이 배율, socket_center_y 기준). 위 끝은 불꽃 쿼드가
# 겹쳐 앉는 자리, 아래 끝은 띠 홈 안쪽 여백에 맞춘다.
const SOCKET_TOP := -0.22
const SOCKET_BOTTOM := 0.20
# 불꽃 쿼드 밑변이 접시 위 끝보다 이만큼(아이콘 높이 배율) 아래로 내려와 접시에 앉는다.
# 조각의 밑동(HUD_FLAME_BASE_V)이 접시 입술 안쪽 약 30% 지점에 오는 값이다.
const FLAME_FOOT_OVERLAP := 0.36
# 접시 폭(피치 배율)과 조각 가로세로비.
const DISH_WIDTH_RATIO := 0.95
const DISH_ASPECT := float(TextureCache.DISH_WIDTH) / float(TextureCache.DISH_HEIGHT)

# 슬롯별 미세 변주: 자세 3종 순환·홀수 슬롯 좌우 반전·±3% 크기. 정지 픽셀은 슬롯 함수라 시간 불변.
const SLOT_SCALE_JITTER := 0.03

const QUAD_ASPECT := 0.76
const SPARK_COUNT := 4
const DRAW_BUDGET := 40
static var last_player_layout: Dictionary = {}
static var last_player_frame := -1


static func draw(
	canvas: Object, box_rect: Rect2, scale_factor: float,
	game_offset: Vector2, game_size: Vector2, payload: Dictionary,
	quality_scale: float = 1.0
) -> int:
	var wide := PlayfieldWidthPolicy.is_full_bleed(game_size.x * 750.0 / maxf(0.001, game_size.y))
	if canvas == null or (game_offset.y < 20.0 and not wide) or not bool(payload.get("rules_active", false)):
		return 0
	var flame: Texture2D = TextureCache.get_texture(TextureCache.PIECE_FLAME)
	var dish: Texture2D = TextureCache.get_texture(TextureCache.PIECE_DISH)
	if flame == null or dish == null:
		return 0
	var reduced: bool = quality_scale < 1.0 or BattleRenderQuality.is_high_refresh_lod_active()
	var count := 0
	for side: String in ["player", "boss"]:
		var layout: Dictionary = build_side_layout(box_rect, scale_factor, game_offset, game_size, payload, side)
		if side == "player":
			last_player_layout = layout
			last_player_frame = Engine.get_process_frames()
		# 편색이 구워진 HUD 전용 아틀라스. 프리웜 전이면 기존 회색 조각 + 정점 틴트로 폴백.
		var hud_role: String = TextureCache.PIECE_HUD_FLAME_BLUE if side == "player" else TextureCache.PIECE_HUD_FLAME_RED
		var hud_flame: Texture2D = TextureCache.get_texture(hud_role)
		count += _draw_side(canvas, hud_flame if hud_flame != null else flame, dish, layout, payload, side, reduced, hud_flame != null)
	return count


# 최대 슬롯 전체를 실제 플레이필드 양옆 안에 맞춘다.
# 피치/아이콘/간격은 미니판 높이에 비례하며 숫자는 중앙 LED만 소유한다.
static func build_side_layout(
	box_rect: Rect2, scale_factor: float, game_offset: Vector2,
	game_size: Vector2, payload: Dictionary, side: String
) -> Dictionary:
	var maximum: int = maxi(0, int(payload.get(side + "_max", 0)))
	var current: int = clampi(int(payload.get(side + "_current", 0)), 0, maximum)
	var slots: int = maximum
	var direction: float = -1.0 if side == "player" else 1.0
	var anchor := Vector2(box_rect.position.x if direction < 0.0 else box_rect.end.x, box_rect.get_center().y)
	var chrome: Dictionary = payload.get("top_bar_layout", {})
	var gap: float = box_rect.size.y * 0.24
	if not chrome.is_empty():
		# 띠의 고리 장식이 판 몸체 밖으로 나와 있다. 첫 불꽃은 그 장식 바깥에서 시작한다.
		gap = maxf(gap, float(chrome.get("flame_inset", gap)))
	var pitch: float = box_rect.size.y * 0.54
	var available: float = anchor.x - game_offset.x if direction < 0.0 else game_offset.x + game_size.x - anchor.x
	var edge: float = maxf(1.0, scale_factor * 4.0)
	var fit: float = minf(1.0, maxf(0.0, available - edge) / maxf(1.0, pitch * slots + gap * 2.0))
	pitch *= fit
	gap *= fit
	var height: float = box_rect.size.y * 0.62 * fit
	var socket_center_y: float = anchor.y + height * 0.40
	if not chrome.is_empty():
		# Quad + dish occupy the groove, leaving 4% above and 6% below. The quad's foot
		# overlaps the dish top by FLAME_FOOT_OVERLAP so the flame sits inside the rim.
		# Dish geometry spans [SOCKET_TOP, SOCKET_BOTTOM] * icon height.
		var groove_height: float = chrome.groove_height
		var socket_bottom: float = float(chrome.groove_center_y) + groove_height * 0.44
		height = groove_height * 0.90 / (1.0 / TextureCache.FLAME_BODY_HEIGHT_RATIO + (SOCKET_BOTTOM - SOCKET_TOP) - FLAME_FOOT_OVERLAP) * fit
		socket_center_y = socket_bottom - height * SOCKET_BOTTOM
		anchor.y = socket_center_y + height * (SOCKET_TOP + FLAME_FOOT_OVERLAP) - height / TextureCache.FLAME_BODY_HEIGHT_RATIO * 0.5
	return {
		"hide_rail": not chrome.is_empty(),
		"socket_center_y": socket_center_y,
		"maximum": maximum, "current": current, "slots": slots,
		"icon_slots": maximum,
		"anchor": anchor + Vector2(direction * gap, 0.0), "direction": direction,
		"pitch": pitch, "height": height,
	}


# 한쪽 불꽃 줄이 차지하는 화면 사각(불꽃 쿼드 위 끝 ~ 접시 아래 끝, 슬롯 전 폭). 호버 툴팁의
# 히트 사각으로 쓴다. build_side_layout 과 같은 치수식이라 그린 자리와 호버 자리가 갈라지지 않는다.
static func build_side_bounds(layout: Dictionary) -> Rect2:
	var slots: int = int(layout.get("icon_slots", 0))
	var height: float = float(layout.get("height", 0.0))
	if layout.is_empty() or slots <= 0 or height <= 0.0:
		return Rect2()
	var anchor: Vector2 = layout.anchor
	var direction: float = float(layout.direction)
	var pitch: float = float(layout.pitch)
	var quad_height: float = height / TextureCache.FLAME_BODY_HEIGHT_RATIO
	var top: float = anchor.y - quad_height * 0.5
	var bottom: float = float(layout.get("socket_center_y", anchor.y + height * 0.40)) + height * SOCKET_BOTTOM
	var start_x: float = anchor.x
	var end_x: float = anchor.x + direction * float(slots) * pitch
	return Rect2(Vector2(minf(start_x, end_x), top), Vector2(absf(end_x - start_x), bottom - top))


static func _draw_side(
	canvas: Object, flame: Texture2D, dish: Texture2D, layout: Dictionary, payload: Dictionary,
	side: String, reduced: bool, colored_atlas: bool = false
) -> int:
	var maximum: int = layout.maximum
	if maximum <= 0 or float(layout.height) <= 0.0:
		return 0
	var envelope: Dictionary = payload.get("envelope", {})
	var event: Dictionary = payload.get("event", {})
	var floor_glow: Dictionary = payload.get("floor_glow", Presentation.get_floor_glow())
	var charging: bool = bool(floor_glow.get("active", false)) and str(floor_glow.get("side", "")) == side
	var elapsed: float = float(envelope.get("elapsed", -1.0))
	var strength: float = float(envelope.get("strength", 0.0))
	var intro_elapsed: float = float(envelope.get("intro_elapsed", -1.0))
	var pickup_elapsed: float = float(envelope.get("pickup_elapsed", -1.0))
	var pickup_strength := 0.0
	if pickup_elapsed >= 0.0:
		if pickup_elapsed < Presentation.INTRO_SCALE_IN_MSEC:
			pickup_strength = maxf(0.06, Presentation._ease(pickup_elapsed / Presentation.INTRO_SCALE_IN_MSEC))
		else:
			pickup_strength = clampf(1.0 - (pickup_elapsed - Presentation.INTRO_SCALE_IN_MSEC) / Presentation.INTRO_FADE_MSEC, 0.0, 1.0)
	var final: bool = bool(payload.get("final", false))
	var shake: float = Presentation.FINAL_SHAKE_MSEC if final else Presentation.ROUND_SHAKE_MSEC
	var extinguish: float = Presentation.FINAL_EXTINGUISH_MSEC if final else Presentation.ROUND_EXTINGUISH_MSEC
	var losing: bool = elapsed >= 0.0 and str(event.get("side", "")) == side
	var event_to: int = int(event.get("to", layout.current))
	var lit: int = int(event.get("from", layout.current)) if losing and elapsed < shake + extinguish else int(layout.current)
	var core: Color = PLAYER_CORE_COLOR if side == "player" else BOSS_CORE_COLOR
	var halo: Color = PLAYER_HALO_COLOR if side == "player" else BOSS_HALO_COLOR
	var pulse := 0.0
	if intro_elapsed >= 0.0:
		pulse = strength * 0.35
	elif not losing and elapsed >= 0.0 and elapsed < Presentation.ROUND_WINNER_FLASH_MSEC:
		pulse = sin(PI * elapsed / Presentation.ROUND_WINNER_FLASH_MSEC) * 0.55
	core = core.lerp(Color.WHITE, pulse)
	halo = halo.lerp(Color.WHITE, pulse * 0.65)
	var scale_in: float = lerpf(0.06, 1.0, Presentation._ease(intro_elapsed / Presentation.INTRO_SCALE_IN_MSEC)) if intro_elapsed >= 0.0 and intro_elapsed < Presentation.INTRO_SCALE_IN_MSEC else 1.0
	var height: float = float(layout.height) * scale_in
	var quad_height: float = height / TextureCache.FLAME_BODY_HEIGHT_RATIO
	var quad_size := Vector2(quad_height * QUAD_ASPECT, quad_height)
	var anchor: Vector2 = layout.anchor
	var direction: float = layout.direction
	var pitch: float = layout.pitch
	var count := 0
	# 피드백26-8/9: 최대치 +1 공개 펄스. 새 접시가 커지며 잠깐 밝아진 뒤 제자리로.
	var reveal: Dictionary = payload.get("max_reveal", {})
	var reveal_slot: int = int(reveal.get("slot", -1)) if side == "player" else -1
	var reveal_msec: int = int(reveal.get("msec", 0))
	var reveal_strength: float = 0.0
	if reveal_slot >= 0 and reveal_msec > 0:
		var reveal_elapsed: float = float(Time.get_ticks_msec() - reveal_msec)
		if reveal_elapsed >= 0.0 and reveal_elapsed < MAX_REVEAL_MSEC:
			reveal_strength = sin(PI * reveal_elapsed / MAX_REVEAL_MSEC)
	# 접시 줄 먼저(편당 배치 1회), 불꽃은 그 위에 앉는다. 켜짐/꺼짐은 접시 정점색이 말한다.
	var lit_flags: Array[bool] = []
	for slot in range(int(layout.icon_slots)):
		lit_flags.append(is_slot_lit(slot, lit, payload, side))
	count += _draw_dish_rail(canvas, dish, layout, side, lit_flags, reveal_slot, reveal_strength)
	for slot in range(int(layout.icon_slots)):
		var center := anchor + Vector2(direction * (slot + 0.5) * pitch, 0.0)
		var alive: bool = is_slot_lit(slot, lit, payload, side)
		if not alive:
			continue
		var top: Color = core
		var bottom: Color = halo
		# 픽업 회복 강조(fb24-B): 새로 켜진 자리를 잠깐 밝힌다. 컬러 아틀라스는 곱셈이라 흰색으로 못 밝히니 크기 펄스로 보탄다.
		var slot_pulse: float = pulse
		if side == "player" and pickup_elapsed >= 0.0 and slot >= int(envelope.get("pickup_from", 0)) and slot < int(envelope.get("pickup_to", 0)):
			top = top.lerp(Color.WHITE, pickup_strength * 0.35)
			bottom = bottom.lerp(Color.WHITE, pickup_strength * 0.35 * 0.65)
			slot_pulse = maxf(slot_pulse, pickup_strength * 0.35)
		if colored_atlas:
			# 편색은 텍스처에 있다. 정점색은 흰색이고, 펄스는 곱셈으로 못 밝히니 크기로 보탄다.
			top = Color.WHITE
			bottom = Color.WHITE
		var alpha := 1.0
		if charging:
			top *= float(floor_glow.brightness)
			bottom *= float(floor_glow.brightness)
			alpha *= float(floor_glow.alpha)
		var size: Vector2 = _slot_size(quad_size, slot) * (1.0 + slot_pulse * 0.08)
		var rotation := 0.0
		# 시간은 포락(차감·인트로·픽업)이 열린 때만 사용. 정지 상태는 슬롯 함수(자세 3종 순환)라 시간 불변.
		var time_open: bool = elapsed >= 0.0 or intro_elapsed >= 0.0 or pickup_elapsed >= 0.0
		var frame: int = int((elapsed if elapsed >= 0.0 else (intro_elapsed if intro_elapsed >= 0.0 else pickup_elapsed)) * 0.006 + slot * 0.73) % TextureCache.FLAME_FRAMES if time_open and alive else slot % TextureCache.FLAME_FRAMES
		if losing and slot == event_to and alive:
			if elapsed < shake:
				if not reduced:
					center.x += height * 0.10 * sin(elapsed * 0.055 * TAU)
					rotation = 0.10 * sin(elapsed * 0.055 * TAU * 0.5)
				top = top.lerp(Color.WHITE, 0.25)
			elif elapsed < shake + extinguish:
				var dying: float = (elapsed - shake) / extinguish
				alpha = 1.0 - dying
				size *= 1.0 - 0.35 * sin(PI * dying)
		if TextureCache.draw_quad(canvas, flame, center, size, rotation,
			Color(top, alpha), Color(bottom, alpha), _slot_uv(slot, frame)):
			count += 1
	if losing and not reduced:
		var dying_slot: int = event_to
		count += _draw_extinguish_fx(canvas,
			anchor + Vector2(direction * (dying_slot + 0.5) * pitch, 0.0),
			height, elapsed, shake, extinguish, halo, strength)
	return count


static func is_slot_lit(slot: int, lit: int, payload: Dictionary, side: String) -> bool:
	var before := int(payload.get("floor_charge_from", -1))
	if side == "player" and before >= 0:
		return slot < before + int(payload.get("floor_charge_arrived", 0))
	return slot < lit


# 슬롯별 미세 변주. 홀수 슬롯은 좌우 반전(UV x 뒤집기), 크기는 ±SLOT_SCALE_JITTER.
# 전부 슬롯 인덱스의 결정적 함수라 정지 픽셀이 시간에 따라 변하지 않는다.
static func _slot_uv(slot: int, frame: int) -> Rect2:
	var uv: Rect2 = TextureCache.flame_frame_uv(frame)
	if slot % 2 == 1:
		return Rect2(uv.end.x, uv.position.y, -uv.size.x, uv.size.y)
	return uv


static func _slot_size(quad_size: Vector2, slot: int) -> Vector2:
	var jitter: float = SLOT_SCALE_JITTER * sin(float(slot) * 2.399 + 0.7)
	return quad_size * (1.0 + jitter)


# 접시 줄(과 크롬이 없을 때의 폴백 레일)을 텍스처 삼각형 한 묶음으로 낸다. 접시는
# 도자기 조각 쿼드, 레일 판은 조각의 앞 입술 하이라이트(거의 흰색) UV 에 고정한 평면 판이다. 신규 메시
# 리소스/캐시는 없다. 최대 12자리의 작은 기하만 리테인드 재발행 때 조립한다.
# 슬롯별 draw 폭증 없이 편당 명령 1회다.
static func _draw_dish_rail(
	canvas: Object, dish: Texture2D, layout: Dictionary, side: String,
	lit_flags: Array[bool], reveal_slot: int, reveal_strength: float
) -> int:
	var geometry: Dictionary = build_dish_geometry(layout, side, lit_flags, reveal_slot, reveal_strength)
	if geometry.indices.is_empty():
		return 0
	RenderingServer.canvas_item_add_triangle_array(
		canvas.get_canvas_item(), geometry.indices, geometry.points, geometry.colors,
		geometry.uvs, PackedInt32Array(), PackedFloat32Array(), dish.get_rid())
	return 1


# 접시 한 자리의 화면 사각(정점 색/UV 없이 치수만). 배치와 씰이 같은 식을 쓴다.
static func dish_rect(layout: Dictionary, slot: int) -> Rect2:
	var anchor: Vector2 = layout.anchor
	var direction: float = layout.direction
	var pitch: float = layout.pitch
	var height: float = layout.height
	var span: float = height * (SOCKET_BOTTOM - SOCKET_TOP)
	var width: float = minf(pitch * DISH_WIDTH_RATIO, span * DISH_ASPECT)
	var size := Vector2(width, width / DISH_ASPECT)
	var center := Vector2(anchor.x + direction * (slot + 0.5) * pitch,
		float(layout.get("socket_center_y", anchor.y + height * 0.40)) + height * (SOCKET_TOP + SOCKET_BOTTOM) * 0.5)
	return Rect2(center - size * 0.5, size)


static func build_dish_geometry(
	layout: Dictionary, side: String = "player", lit_flags: Array[bool] = [],
	reveal_slot: int = -1, reveal_strength: float = 0.0
) -> Dictionary:
	var geometry := {"points": PackedVector2Array(), "colors": PackedColorArray(),
		"uvs": PackedVector2Array(), "indices": PackedInt32Array()}
	var anchor: Vector2 = layout.anchor
	var direction: float = layout.direction
	var pitch: float = layout.pitch
	var height: float = layout.height
	var slots: int = layout.slots
	if slots <= 0 or height <= 0.0:
		return geometry
	var start: float = anchor.x - direction * height * 0.50
	var finish: float = anchor.x + direction * (slots * pitch + height * 0.08)
	var rail_center := Vector2((start + finish) * 0.5, anchor.y + height * 0.55)
	var rail_width: float = absf(finish - start)
	if not bool(layout.get("hide_rail", false)):
		_append_plate(geometry, rail_center, rail_width, rail_width, height * 0.18, SOCKET_SHADOW, SOCKET_BODY)
		_append_plate(geometry, rail_center - Vector2(0, height * 0.025), rail_width, rail_width, height * 0.055, SOCKET_RIM, SOCKET_BODY)
		# 바깥 레일 마감도 같은 삼각형 배치에 포함해 추가 draw 없이 연결한다.
		var cap_center := Vector2(finish, rail_center.y - height * 0.025)
		_append_plate(geometry, cap_center - Vector2(0, height * 0.06), 0.0, height * 0.22, height * 0.12, SOCKET_RIM, SOCKET_RIM)
		_append_plate(geometry, cap_center + Vector2(0, height * 0.06), height * 0.22, 0.0, height * 0.12, SOCKET_RIM, SOCKET_BODY)
	var lit_top: Color = DISH_LIT_TOP_PLAYER if side == "player" else DISH_LIT_TOP_BOSS
	for slot in range(slots):
		var rect: Rect2 = dish_rect(layout, slot)
		var alive: bool = slot < lit_flags.size() and lit_flags[slot]
		var top: Color = lit_top if alive else DISH_UNLIT_TOP
		var bottom: Color = DISH_LIT_BOTTOM if alive else DISH_UNLIT_BOTTOM
		if slot == reveal_slot and reveal_strength > 0.0:
			rect = rect.grow_individual(rect.size.x * 0.15 * reveal_strength, rect.size.y * 0.15 * reveal_strength,
				rect.size.x * 0.15 * reveal_strength, rect.size.y * 0.15 * reveal_strength)
			top = top.lerp(MAX_REVEAL_COLOR, reveal_strength * 0.8)
			bottom = bottom.lerp(MAX_REVEAL_COLOR, reveal_strength * 0.5)
		_append_dish(geometry, rect, top, bottom)
	return geometry


static func _append_dish(geometry: Dictionary, rect: Rect2, top: Color, bottom: Color) -> void:
	var index: int = geometry.points.size()
	geometry.points.append_array(PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]))
	geometry.colors.append_array(PackedColorArray([top, top, bottom, bottom]))
	geometry.uvs.append_array(PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]))
	geometry.indices.append_array(PackedInt32Array([index, index + 1, index + 2, index, index + 2, index + 3]))


static func _append_plate(geometry: Dictionary, center: Vector2, top_width: float, bottom_width: float,
	height: float, top: Color, bottom: Color) -> void:
	var index: int = geometry.points.size()
	geometry.points.append_array(PackedVector2Array([
		center + Vector2(-top_width, -height) * 0.5, center + Vector2(top_width, -height) * 0.5,
		center + Vector2(bottom_width, height) * 0.5, center + Vector2(-bottom_width, height) * 0.5]))
	geometry.colors.append_array(PackedColorArray([top, top, bottom, bottom]))
	var flat: Vector2 = TextureCache.DISH_FLAT_UV
	geometry.uvs.append_array(PackedVector2Array([flat, flat, flat, flat]))
	geometry.indices.append_array(PackedInt32Array([index, index + 1, index + 2, index, index + 2, index + 3]))


static func _draw_extinguish_fx(
	canvas: Object,
	center: Vector2,
	icon_height: float,
	elapsed: float,
	shake_msec: float,
	extinguish_msec: float,
	halo_color: Color,
	envelope: float
) -> int:
	if elapsed < shake_msec:
		return 0
	var since: float = elapsed - shake_msec
	var count := 0
	var halo: Texture2D = EmberPresentationTextureCache.get_texture(
		EmberPresentationTextureCache.PIECE_HALO
	)
	if halo != null and since < extinguish_msec:
		var flash: float = sin(PI * clampf(since / extinguish_msec, 0.0, 1.0))
		if EmberPresentationTextureCache.draw_quad(
			canvas,
			halo,
			center,
			Vector2.ONE * icon_height * (1.5 + 1.1 * flash),
			0.0,
			Color(1.0, 0.94, 0.86, 0.50 * flash * envelope),
			Color(halo_color.r, halo_color.g, halo_color.b, 0.34 * flash * envelope)
		):
			count += 1
	var smoke: Texture2D = EmberPresentationTextureCache.get_texture(
		EmberPresentationTextureCache.PIECE_SMOKE
	)
	if smoke != null and since < Presentation.ROUND_SMOKE_MSEC:
		var rise: float = clampf(since / Presentation.ROUND_SMOKE_MSEC, 0.0, 1.0)
		var smoke_height: float = icon_height * (1.1 + 1.5 * rise)
		if EmberPresentationTextureCache.draw_quad(
			canvas,
			smoke,
			center - Vector2(0.0, smoke_height * 0.42),
			Vector2(smoke_height * 0.66, smoke_height),
			0.0,
			Color(0.72, 0.72, 0.76, 0.30 * (1.0 - rise) * envelope),
			Color(0.58, 0.58, 0.62, 0.42 * (1.0 - rise * 0.6) * envelope)
		):
			count += 1
	var spark: Texture2D = EmberPresentationTextureCache.get_texture(
		EmberPresentationTextureCache.PIECE_SPARK
	)
	if spark != null and since < Presentation.ROUND_SPARK_MSEC:
		var travel: float = clampf(since / Presentation.ROUND_SPARK_MSEC, 0.0, 1.0)
		var spark_alpha: float = (1.0 - travel) * envelope
		for index in range(SPARK_COUNT):
			# 흩어짐은 고정 각도 + 프레젠테이션 시간이다(게임플레이 RNG 0).
			var angle: float = -PI * 0.5 + (float(index) - 1.5) * 0.42
			var offset := Vector2(cos(angle), sin(angle)) * icon_height * travel
			offset.y += icon_height * 0.31 * travel * travel
			if EmberPresentationTextureCache.draw_quad(
				canvas,
				spark,
				center + offset,
				Vector2.ONE * icon_height * 0.28 * (1.0 - 0.4 * travel),
				0.0,
				Color(1.0, 0.92, 0.74, spark_alpha),
				Color(halo_color.r, halo_color.g, halo_color.b, spark_alpha * 0.8)
			):
				count += 1
	return count
