extends RefCounted

# 상단 미니판 양옆의 상시 불씨 줄. 상태 수집/시간 전이는 Presentation 단일 소유.
# 기존 베이크 조각만 조회하고 box_rect에서 모든 치수를 파생한다.
const TextureCache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const EmberPresentationTextureCache := TextureCache
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")

const PLAYER_CORE_COLOR := Color(0.93, 0.99, 1.0)
const PLAYER_HALO_COLOR := Color(0.20, 0.62, 0.92)
const BOSS_CORE_COLOR := Color(1.0, 0.67, 0.43)
const BOSS_HALO_COLOR := Color(0.80, 0.17, 0.12)
# 빈 자리는 불꽃의 저알파 복제가 아니라 불을 받치는 금속 소켓이다.
const SOCKET_SHADOW := Color(0.16, 0.12, 0.075)
const SOCKET_BODY := Color(0.29, 0.225, 0.13)
const SOCKET_RIM := Color(0.43, 0.36, 0.24)
const SOCKET_WELL := Color(0.10, 0.078, 0.05)
const NUMBER_STRENGTH := 0.62


const QUAD_ASPECT := 0.86
const SPARK_COUNT := 4
const DRAW_BUDGET := 30


static func draw(
	canvas: Object, box_rect: Rect2, scale_factor: float,
	game_offset: Vector2, game_size: Vector2, payload: Dictionary,
	quality_scale: float = 1.0
) -> int:
	if canvas == null or game_offset.y < 20.0 or not bool(payload.get("rules_active", false)):
		return 0
	var flame: Texture2D = TextureCache.get_texture(TextureCache.PIECE_FLAME)
	if flame == null:
		return 0
	var reduced: bool = quality_scale < 1.0 or BattleRenderQuality.is_high_refresh_lod_active()
	var count := 0
	for side: String in ["player", "boss"]:
		var layout: Dictionary = build_side_layout(box_rect, scale_factor, game_offset, game_size, payload, side)
		count += _draw_side(canvas, flame, layout, payload, side, reduced)
	return count


# 줄 숫자를 포함한 폭을 실제 플레이필드 양옆 안에 맞춘다.
# 최대 10칸(9 + 칩), 피치/아이콘/글자/간격 모두 미니판 높이에 비례한다.
static func build_side_layout(
	box_rect: Rect2, scale_factor: float, game_offset: Vector2,
	game_size: Vector2, payload: Dictionary, side: String
) -> Dictionary:
	var maximum: int = maxi(0, int(payload.get(side + "_max", 0)))
	var current: int = clampi(int(payload.get(side + "_current", 0)), 0, maximum)
	var compressed: bool = maximum > 10
	var slots: int = 10 if compressed else maximum
	var envelope: Dictionary = payload.get("envelope", {})
	var displayed: int = int(envelope.get(side + "_display", current))
	var text: String = "%d/%d" % [displayed, maximum] if compressed else str(displayed)
	var direction: float = -1.0 if side == "player" else 1.0
	var anchor := Vector2(box_rect.position.x if direction < 0.0 else box_rect.end.x, box_rect.get_center().y)
	var font: Font = ThemeDB.fallback_font
	var font_size: int = maxi(1, roundi(box_rect.size.y * 0.34))
	var number_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x if font != null else 0.0
	# 12 -> 11 같은 롤다운으로 폭이 흔들리지 않도록 최대 표기 폭을 예약한다.
	if compressed and font != null:
		number_width = maxf(number_width, font.get_string_size("%d/%d" % [maximum, maximum], HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
	var gap: float = box_rect.size.y * 0.24
	var pitch: float = box_rect.size.y * 0.54
	var available: float = anchor.x - game_offset.x if direction < 0.0 else game_offset.x + game_size.x - anchor.x
	var edge: float = maxf(1.0, scale_factor * 4.0)
	var fit: float = minf(1.0, maxf(0.0, available - edge) / maxf(1.0, pitch * slots + number_width + gap * 2.0))
	pitch *= fit
	gap *= fit
	return {
		"maximum": maximum, "current": current, "compressed": compressed, "slots": slots,
		"icon_slots": 9 if compressed else maximum,
		"anchor": anchor + Vector2(direction * gap, 0.0), "direction": direction,
		"pitch": pitch, "height": box_rect.size.y * 0.62 * fit,
		"font_size": maxi(1, roundi(font_size * fit)), "text": text,
		"number_center": anchor + Vector2(direction * (gap * 2.0 + slots * pitch + number_width * fit * 0.5), 0.0),
	}


static func _draw_side(
	canvas: Object, flame: Texture2D, layout: Dictionary, payload: Dictionary,
	side: String, reduced: bool
) -> int:
	var maximum: int = layout.maximum
	if maximum <= 0 or float(layout.height) <= 0.0:
		return 0
	var envelope: Dictionary = payload.get("envelope", {})
	var event: Dictionary = payload.get("event", {})
	var elapsed: float = float(envelope.get("elapsed", -1.0))
	var strength: float = float(envelope.get("strength", 0.0))
	var intro_elapsed: float = float(envelope.get("intro_elapsed", -1.0))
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
	var count: int = _draw_socket_rail(canvas, layout)
	for slot in range(int(layout.icon_slots)):
		var center := anchor + Vector2(direction * (slot + 0.5) * pitch, 0.0)
		var alive: bool = slot < lit
		if not alive:
			continue # 받침은 남고 불꽃 자체가 없어져 색 없이도 손실을 읽는다.
		var top: Color = core
		var bottom: Color = halo
		var alpha := 1.0
		var size: Vector2 = quad_size
		var rotation := 0.0
		# 시간은 포락이 열린 때만 사용. 정지 상태는 슬롯에 상관없이 frame 0.
		var frame: int = int((elapsed if elapsed >= 0.0 else intro_elapsed) * 0.006 + slot * 0.73) % TextureCache.FLAME_FRAMES if bool(envelope.get("animating", false)) and alive else 0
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
			Color(top, alpha), Color(bottom, alpha), TextureCache.flame_frame_uv(frame)):
			count += 1
	if bool(layout.compressed):
		var chip_center := anchor + Vector2(direction * 9.5 * pitch, float(layout.height) * 0.10)
		var chip_lit: bool = int(layout.current) > 9
		var chip_color: Color = Color(core * 0.78, 1.0) if chip_lit else SOCKET_RIM
		if losing and event_to >= 9 and elapsed < shake:
			if not reduced:
				chip_center.x += height * 0.10 * sin(elapsed * 0.055 * TAU)
			chip_color = core.lerp(Color.WHITE, 0.25)
		# 10 -> 9는 칩 꺼짐. 12 -> 11/11 -> 10은 켜짐 유지, 외곽 FX만 같은 자리.
		if losing and event_to == 9 and elapsed < shake + extinguish:
			var dying: float = clampf((elapsed - shake) / extinguish, 0.0, 1.0)
			chip_color = core.lerp(SOCKET_RIM, dying)
		count += _draw_text(canvas, chip_center, str(maximum - 9), int(layout.font_size), chip_color, false)
	if losing and not reduced:
		var dying_slot: int = mini(event_to, 9) if bool(layout.compressed) else event_to
		count += _draw_extinguish_fx(canvas,
			anchor + Vector2(direction * (dying_slot + 0.5) * pitch, 0.0),
			height, elapsed, shake, extinguish, halo, strength)
	count += _draw_text(canvas, layout.number_center, str(layout.text), int(layout.font_size), Color(core * NUMBER_STRENGTH, 1.0))
	return count


# 레일과 소켓의 바닥/몸통/입술/속 홈을 채운 삼각형 한 묶음으로 낸다.
# 닫힌 선 윤곽, 신규 베이크/메시 리소스/캐시는 없다. 최대 10자리의 작은 기하만
# 리테인드 재발행 때 조립한다. 슬롯별 draw 폭증 없이 편당 명령 1회다.
static func _draw_socket_rail(canvas: Object, layout: Dictionary) -> int:
	var geometry: Dictionary = build_socket_geometry(layout)
	if geometry.indices.is_empty():
		return 0
	RenderingServer.canvas_item_add_triangle_array(
		canvas.get_canvas_item(), geometry.indices, geometry.points, geometry.colors)
	return 1


static func build_socket_geometry(layout: Dictionary) -> Dictionary:
	var geometry := {"points": PackedVector2Array(), "colors": PackedColorArray(), "indices": PackedInt32Array()}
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
	_append_plate(geometry, rail_center, rail_width, rail_width, height * 0.18, SOCKET_SHADOW, SOCKET_BODY)
	_append_plate(geometry, rail_center - Vector2(0, height * 0.025), rail_width, rail_width, height * 0.055, SOCKET_RIM, SOCKET_BODY)
	for slot in range(slots):
		var center := anchor + Vector2(direction * (slot + 0.5) * pitch, height * 0.40)
		_append_plate(geometry, center + Vector2(0, height * 0.10), pitch * 0.56, pitch * 0.70, height * 0.20, SOCKET_BODY, SOCKET_SHADOW)
		_append_plate(geometry, center, pitch * 0.78, pitch * 0.50, height * 0.30, SOCKET_RIM, SOCKET_BODY)
		_append_plate(geometry, center - Vector2(0, height * 0.13), pitch * 0.82, pitch * 0.76, height * 0.09, SOCKET_RIM, SOCKET_BODY)
		_append_plate(geometry, center - Vector2(0, height * 0.15), pitch * 0.56, pitch * 0.46, height * 0.055, SOCKET_WELL, SOCKET_SHADOW)
	return geometry


static func _append_plate(geometry: Dictionary, center: Vector2, top_width: float, bottom_width: float,
	height: float, top: Color, bottom: Color) -> void:
	var index: int = geometry.points.size()
	geometry.points.append_array(PackedVector2Array([
		center + Vector2(-top_width, -height) * 0.5, center + Vector2(top_width, -height) * 0.5,
		center + Vector2(bottom_width, height) * 0.5, center + Vector2(-bottom_width, height) * 0.5]))
	geometry.colors.append_array(PackedColorArray([top, top, bottom, bottom]))
	geometry.indices.append_array(PackedInt32Array([index, index + 1, index + 2, index, index + 2, index + 3]))


static func _draw_text(canvas: Object, center: Vector2, text: String, font_size: int, color: Color, shadow: bool = true) -> int:
	var font: Font = ThemeDB.fallback_font
	if font == null or not canvas.has_method("draw_string"):
		return 0
	var size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var baseline := Vector2(center.x - size.x * 0.5, center.y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
	if shadow:
		canvas.draw_string(font, baseline + Vector2.ONE * maxf(1.0, font_size * 0.05), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.0, 0.0, 0.0, 0.68))
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
	return 2 if shadow else 1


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
