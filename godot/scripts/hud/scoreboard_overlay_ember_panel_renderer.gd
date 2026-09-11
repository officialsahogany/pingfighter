extends RefCounted

# The scroll timer owns this one-shot. No serve-wait or top-row envelope coupling.
const Cache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const SHAKE_START := 0.50
const EVAPORATE_START := 0.70
const BODY_END := 1.00
const SMOKE_END := 1.45
const SETTLE_TIME := 1.50
const MAX_COLUMNS := 6


static func is_ready() -> bool:
	return Cache.get_texture(Cache.PIECE_FLAME_PANEL) != null and Cache.get_texture(Cache.PIECE_FLAME_PANEL_CORE) != null and Cache.get_texture(Cache.PIECE_HALO) != null


static func draw(
	canvas: Object, player_rect: Rect2, boss_rect: Rect2, payload: Dictionary,
	timer: float, player_alpha: float, boss_alpha: float, static_lod: bool
) -> void:
	var size := shared_flame_size(player_rect, boss_rect, payload)
	_draw_side(canvas, player_rect, int(payload.player), "player", payload, timer, player_alpha, static_lod, size)
	_draw_side(canvas, boss_rect, int(payload.boss), "boss", payload, timer, boss_alpha, static_lod, size)


static func display_count(payload: Dictionary, side: String) -> int:
	var event: Dictionary = payload.event
	return maxi(0, int(event.get("from", payload[side]))) if str(event.get("side", "")) == side else maxi(0, int(payload[side]))


static func shared_flame_size(player_rect: Rect2, boss_rect: Rect2, payload: Dictionary) -> Vector2:
	var field := Rect2(Vector2.ZERO, player_rect.size.min(boss_rect.size))
	return flame_size(field, maxi(display_count(payload, "player"), display_count(payload, "boss")))


static func row_count(count: int) -> int:
	return maxi(1, ceili(float(count) / MAX_COLUMNS))


static func flame_size(field: Rect2, count: int) -> Vector2:
	var rows := row_count(count)
	var columns := maxi(1, ceili(float(count) / rows))
	# Keep the whole group centered, below the fixed upper-right seal footprint.
	var body_height := field.size.y * (0.36 if rows == 1 else 0.22)
	var height := body_height / Cache.PANEL_FLAME_BODY_HEIGHT_RATIO
	var width_limit := field.size.x * 0.95 / (columns + 0.9)
	if rows == 1:
		# Width-fit the tall single row before its quad aspect falls below .45.
		height = minf(height, width_limit / 0.45)
	return Vector2(minf(height * Row.QUAD_ASPECT, width_limit), height)


static func flame_center(field: Rect2, count: int, index: int, size: Vector2 = Vector2.ZERO) -> Vector2:
	var rows := row_count(count)
	var columns := maxi(1, ceili(float(count) / rows))
	var extra := count % rows
	var base_count := floori(float(count) / rows)
	var row := 0
	var local_index := index
	var in_row := base_count + (1 if extra > 0 else 0)
	while local_index >= in_row and row < rows - 1:
		local_index -= in_row
		row += 1
		in_row = base_count + (1 if row < extra else 0)
	if size == Vector2.ZERO:
		size = flame_size(field, count)
	var pitch := minf(field.size.x * 0.95 / columns,
		(field.size.x * 0.95 - size.x * 1.9) / maxi(1, columns - 1))
	return field.get_center() + Vector2(
		(float(local_index) - float(in_row - 1) * 0.5) * pitch,
		(float(row) - float(rows - 1) * 0.5) * size.y * 1.05
		+ (field.size.y * 0.06 if rows > 1 else 0.0)) # Clear the fixed seal including the wider halo.


static func _draw_side(
	canvas: Object, field: Rect2, current: int, side: String, payload: Dictionary,
	timer: float, alpha: float, static_lod: bool, size: Vector2
) -> void:
	var event: Dictionary = payload.event
	var losing := str(event.get("side", "")) == side
	var count := maxi(0, int(event.get("from", current))) if losing else maxi(0, current)
	var core: Color = Row.PLAYER_CORE_COLOR if side == "player" else Row.BOSS_CORE_COLOR
	var halo: Color = Row.PLAYER_HALO_COLOR if side == "player" else Row.BOSS_HALO_COLOR
	var winner_pulse := 0.0
	if not event.is_empty() and not losing and timer >= SHAKE_START and timer < EVAPORATE_START:
		winner_pulse = sin((timer - SHAKE_START) / (EVAPORATE_START - SHAKE_START) * PI)
	for index in count:
		var center := flame_center(field, count, index, size)
		var last := losing and index == count - 1
		var body_alpha := alpha
		var body_size := size
		var body_center := center
		var rotation := 0.0
		var heat := winner_pulse * 0.35
		if last:
			if timer >= BODY_END:
				body_alpha = 0.0
			elif timer >= EVAPORATE_START:
				var progress := (timer - EVAPORATE_START) / (BODY_END - EVAPORATE_START)
				body_alpha *= 1.0 - progress
				body_size *= Vector2(lerpf(1.0, 0.55, progress), lerpf(1.0, 1.60, progress))
				# Anchor the foot: the evaporating silhouette stretches upwards.
				body_center.y -= (body_size.y - size.y) * 0.5
			elif timer >= SHAKE_START:
				heat = sin((timer - SHAKE_START) / (EVAPORATE_START - SHAKE_START) * PI) * 0.65
				if not static_lod:
					body_center.x += sin((timer - SHAKE_START) * TAU * 24.0) * size.x * 0.065
					rotation = sin((timer - SHAKE_START) * TAU * 19.0) * 0.055
		# Three independently tinted fills preserve saturated bodies and a hot core.
		var top := halo.lerp(core, 0.35).lerp(core, heat)
		var bottom := halo.lerp(core, heat)
		top.a = body_alpha
		bottom.a = body_alpha
		var glow := halo
		glow.a = body_alpha * 0.36
		Cache.draw_quad(canvas, Cache.get_texture(Cache.PIECE_HALO), body_center,
			body_size * Vector2(1.9, 1.5), rotation, glow, glow)
		Cache.draw_quad(canvas, Cache.get_texture(Cache.PIECE_FLAME_PANEL), body_center,
			body_size, rotation, top, bottom, Cache.flame_frame_uv(index % Cache.FLAME_FRAMES))
		var wick := core
		wick.a = body_alpha
		Cache.draw_quad(canvas, Cache.get_texture(Cache.PIECE_FLAME_PANEL_CORE), body_center,
			body_size, rotation, wick, wick, Cache.flame_frame_uv(index % Cache.FLAME_FRAMES))
		if last and timer >= EVAPORATE_START and timer < SETTLE_TIME and not static_lod:
			_draw_evaporation(canvas, center, size, timer, alpha, core, halo)


static func _draw_evaporation(
	canvas: Object, center: Vector2, size: Vector2, timer: float,
	alpha: float, core: Color, halo: Color
) -> void:
	if timer < BODY_END:
		var flash := sin((timer - EVAPORATE_START) / (BODY_END - EVAPORATE_START) * PI)
		var wash := core
		wash.a = alpha * flash * 0.48
		Cache.draw_quad(canvas, Cache.get_texture(Cache.PIECE_HALO), center,
			size * Vector2(1.20, 0.90), 0.0, wash, wash)
	if timer < SMOKE_END:
		for index in 3:
			var phase := clampf((timer - EVAPORATE_START - index * 0.045) / (SMOKE_END - EVAPORATE_START - index * 0.045), 0.0, 1.0)
			var smoke := core.lerp(halo, 0.24)
			smoke.a = alpha * sin(phase * PI) * 0.56
			var drift := Vector2(sin(phase * PI + index * 2.1) * size.x * 0.22,
				-size.y * (0.08 + phase * 0.63))
			Cache.draw_quad(canvas, Cache.get_texture(Cache.PIECE_SMOKE), center + drift,
				size * Vector2(0.34 + phase * 0.16, 0.40 + phase * 0.22),
				sin(index * 2.1) * phase * 0.20, smoke, smoke)
	var progress := (timer - EVAPORATE_START) / (SETTLE_TIME - EVAPORATE_START)
	for index in 4:
		var direction := (float(index) - 1.5) / 1.5
		var spark := core
		spark.a = alpha * (1.0 - progress) * sin(minf(1.0, progress * 6.0) * PI * 0.5)
		var travel := Vector2(direction * size.x * progress * 0.42,
			size.y * (-1.10 * progress + 0.65 * progress * progress))
		Cache.draw_quad(canvas, Cache.get_texture(Cache.PIECE_SPARK), center + travel,
			size * Vector2(0.055, 0.065) * (1.0 - progress * 0.45), direction * progress, spark, spark)
