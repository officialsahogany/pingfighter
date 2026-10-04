extends RefCounted

# Round-result scroll: Ember rows drawn from the painted flame atlas, plus the
# lost flame's burn-out. The scroll timer owns this one-shot. No serve-wait or
# top-row envelope coupling. When the atlas is not in the loader cache (cold
# boot, headless fixtures) the procedural three-quad flame path below is used.
const Cache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")

# The painted/procedural timelines below run on a local clock; the overlay hands this
# drawer `scroll timer - BURN_OUT_DELAY`, so the burn-out starts half a second after the
# scroll would otherwise have shown it (user request 2026-09-12). scoreboard_state extends
# the Ember-round scroll hold by the same amount and raises the sound cue at SHAKE_START.
const BURN_OUT_DELAY := 0.5
const SHAKE_START := 0.50
const EVAPORATE_START := 0.70
const BODY_END := 1.00
const SMOKE_END := 1.45
const SETTLE_TIME := 1.50
const MAX_COLUMNS := 6
# 혼란의 틈(날씨)은 한 라운드에 한쪽에서 여러 불씨를 끈다. 전광판은 그 쪽별 from→to(payload.burns)를
# 받아 오른쪽 불씨부터 이 간격으로 차례로 태운다. 평소 득점은 한 개라 지연 0(기존과 같은 시간표).
const BURN_STAGGER := 0.24
const EMPTY_BURNS: Dictionary = {}

# Painted-atlas burn-out timeline (scroll timer seconds).
const FLARE_START := SHAKE_START
const RIBBON_START := EVAPORATE_START
const RIBBON_DURATION := 0.38
const RIBBON_STAGGER := 0.025
const EMBER_START := 0.72
const SMOKE_START := 0.78
const SMOKE_V2_END := 1.58
const SCORCH_START := 0.74
const SCORCH_END := 1.68
const SETTLE_V2 := SCORCH_END
const RIBBON_COUNT := 8
const EMBER_COUNT := 10
const SMOKE_COUNT := 4
# Every transient stays inside its own field: the tallest rise (top ribbon,
# smoke puff, ember mote) is bounded by the flame cell height.
const RIBBON_RISE_BASE := 0.22
const RIBBON_RISE_EXTRA := 0.22
const EMBER_RISE := 0.75
const SMOKE_RISE := 0.55
# Smoke on bright hanji must be darker than the paper to read at all.
const SMOKE_ASH := Color(0.50, 0.47, 0.45)

# Atlas regions (fractions of the 1024 atlas; tools/render_ember_panel_flame_atlas.py).
const ATLAS_FLAME_PLAYER := Rect2(0.0, 0.0, 0.5, 0.5)
const ATLAS_FLAME_BOSS := Rect2(0.5, 0.0, 0.5, 0.5)
const ATLAS_SMOKE := Rect2(0.0, 0.5, 0.25, 0.25)
const ATLAS_EMBER_PLAYER := Rect2(0.25, 0.5, 0.125, 0.125)
const ATLAS_EMBER_BOSS := Rect2(0.375, 0.5, 0.125, 0.125)
const ATLAS_SCORCH := Rect2(0.5, 0.5, 0.25, 0.25)
# Flame body occupies this fraction of the square cell; the foot sits at BASE_V from the bottom.
const ATLAS_BODY_SPAN := 0.78
const ATLAS_BASE_V := 0.10
# Neighbouring cells may overlap by their glow margin; the painted body is ~62% of the cell
# and the wisps/sparkles reach ~80%, so a pitch of .62 cells lets bodies just touch.
const ATLAS_MIN_PITCH_RATIO := 0.62
# Body height as a fraction of the field height for one row / two rows of painted cells.
const ATLAS_BODY_ONE_ROW := 0.36
const ATLAS_BODY_TWO_ROWS := 0.26

# 피드백28 C7: 불씨가 모두 사라진 쪽은 마지막 한 개의 소멸 연출이 끝난 뒤 패배 엠블럼(해골)을 그 자리에
# 찍는다. 엠블럼은 불씨 한 개가 차지하는 rect(flame_size(field, 1) / flame_center(field, 1, 0))를 그대로
# 쓴다(해골 본체 높이 76.8% = 불씨 셀 본체 0.78). 인장처럼 살짝 크게 나타나 제자리로 가라앉는다.
# 전광판은 그만큼 더 머문다(scoreboard_state.get_total_duration + DEFEAT_EMBLEM_HOLD).
const DEFEAT_EMBLEM_FADE := 0.35
const DEFEAT_EMBLEM_HOLD := 1.0
const DEFEAT_EMBLEM_ENTRY_SCALE := 1.18

static var _last_mode := "none"


static func atlas_texture() -> Texture2D:
	return Loader.get_cached_texture(Paths.EMBER_PANEL_FLAMES_TEXTURE_PATH)


static func defeat_emblem_texture() -> Texture2D:
	return Loader.get_cached_texture(Paths.EMBER_PANEL_DEFEAT_EMBLEM_TEXTURE_PATH)


# 엠블럼이 나타나기 시작하는 burn-out 로컬 시각: 그림 아틀라스는 그을음이 걷힌 뒤, 절차 폴백은 정착 뒤.
static func defeat_emblem_start() -> float:
	return SCORCH_END if atlas_texture() != null else SETTLE_TIME


# 이번 스크롤의 소멸이 한쪽을 비우는가(event.to == 0). 전광판 체류 연장의 근거.
static func empties_a_side(event: Dictionary) -> bool:
	return not event.is_empty() and str(event.get("kind", "")) == "round" and int(event.get("to", -1)) == 0


# 라운드 요약(혼란의 틈)으로 어느 쪽이든 0 이 되는가.
static func burns_empty_a_side(burns: Dictionary) -> bool:
	for side: String in ["player", "boss"]:
		var entry: Dictionary = burns.get(side, EMPTY_BURNS)
		if not entry.is_empty() and int(entry.get("from", 0)) > 0 and int(entry.get("to", -1)) == 0:
			return true
	return false


# 차례로 태우는 데 더 드는 시간(불씨 n 개면 (n-1) × 간격).
static func burn_stagger_span(burn_count: int) -> float:
	return BURN_STAGGER * float(maxi(0, burn_count - 1))


# 불씨 index 의 소멸 지연(초). 타지 않는 불씨는 -1. 오른쪽 끝(count-1)부터 0, 간격, 간격×2.. 순서로 탄다.
# 그림 아틀라스·절차 폴백 두 경로가 이 한 함수로 시간표를 정한다.
static func burn_delay(count: int, index: int, burn_to: int, losing: bool) -> float:
	if not losing or index < maxi(0, burn_to) or index >= count:
		return -1.0
	return BURN_STAGGER * float(count - 1 - index)


# 한쪽의 소멸 구간 Vector2i(from, to). 태울 불씨가 없으면 (-1, -1). 라운드 요약이 있으면 그것만 본다
# (마지막 득점의 단일 사건도 요약 안에 들어 있다).
static func resolve_side_burn(payload: Dictionary, side: String) -> Vector2i:
	var burns: Dictionary = payload.get("burns", EMPTY_BURNS)
	if not burns.is_empty():
		var entry: Dictionary = burns.get(side, EMPTY_BURNS)
		if entry.is_empty():
			return Vector2i(-1, -1)
		var from_value := maxi(0, int(entry.get("from", 0)))
		var to_value := clampi(int(entry.get("to", from_value)), 0, from_value)
		return Vector2i(from_value, to_value) if from_value > to_value else Vector2i(-1, -1)
	var event: Dictionary = payload.get("event", EMPTY_BURNS)
	if str(event.get("side", "")) != side:
		return Vector2i(-1, -1)
	var from_count := maxi(0, int(event.get("from", int(payload.get(side, 0)))))
	return Vector2i(from_count, maxi(0, from_count - 1)) if from_count > 0 else Vector2i(-1, -1)


static func is_ready() -> bool:
	if atlas_texture() != null:
		return true
	return Cache.get_texture(Cache.PIECE_FLAME_PANEL) != null and Cache.get_texture(Cache.PIECE_FLAME_PANEL_CORE) != null and Cache.get_texture(Cache.PIECE_HALO) != null


static func get_last_mode() -> String:
	return _last_mode


static func draw(
	canvas: Object, player_rect: Rect2, boss_rect: Rect2, payload: Dictionary,
	timer: float, player_alpha: float, boss_alpha: float, static_lod: bool
) -> void:
	var atlas := atlas_texture()
	_last_mode = "atlas" if atlas != null else "procedural"
	var size := shared_flame_size(player_rect, boss_rect, payload)
	_draw_side(canvas, atlas, player_rect, int(payload.player), "player", payload, timer, player_alpha, static_lod, size)
	_draw_side(canvas, atlas, boss_rect, int(payload.boss), "boss", payload, timer, boss_alpha, static_lod, size)


static func display_count(payload: Dictionary, side: String) -> int:
	var burn := resolve_side_burn(payload, side)
	return burn.x if burn.x >= 0 else maxi(0, int(payload[side]))


static func shared_flame_size(player_rect: Rect2, boss_rect: Rect2, payload: Dictionary) -> Vector2:
	var field := Rect2(Vector2.ZERO, player_rect.size.min(boss_rect.size))
	return flame_size(field, maxi(display_count(payload, "player"), display_count(payload, "boss")))


static func row_count(count: int) -> int:
	return maxi(1, ceili(float(count) / MAX_COLUMNS))


static func flame_size(field: Rect2, count: int) -> Vector2:
	var rows := row_count(count)
	var columns := maxi(1, ceili(float(count) / rows))
	if atlas_texture() != null:
		# Square painted cell: body height first, then fit the row width allowing glow overlap.
		var body_height := field.size.y * (ATLAS_BODY_ONE_ROW if rows == 1 else ATLAS_BODY_TWO_ROWS)
		var quad := body_height / ATLAS_BODY_SPAN
		var available := field.size.x * 0.95
		var needed := quad * ATLAS_MIN_PITCH_RATIO * float(columns - 1) + quad * 0.80
		if needed > available:
			quad *= available / needed
		return Vector2(quad, quad)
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
	var pitch: float
	var row_gap: float
	if atlas_texture() != null:
		pitch = minf(field.size.x * 0.95 / columns, size.x * 0.96)
		pitch = maxf(pitch, size.x * ATLAS_MIN_PITCH_RATIO)
		row_gap = size.y * 0.86
	else:
		pitch = minf(field.size.x * 0.95 / columns,
			(field.size.x * 0.95 - size.x * 1.9) / maxi(1, columns - 1))
		row_gap = size.y * 1.05
	return field.get_center() + Vector2(
		(float(local_index) - float(in_row - 1) * 0.5) * pitch,
		(float(row) - float(rows - 1) * 0.5) * row_gap
		+ (field.size.y * 0.06 if rows > 1 else 0.0)) # Clear the fixed seal including the wider halo.


static func _draw_side(
	canvas: Object, atlas: Texture2D, field: Rect2, current: int, side: String, payload: Dictionary,
	timer: float, alpha: float, static_lod: bool, size: Vector2
) -> void:
	var event: Dictionary = payload.event
	var burns: Dictionary = payload.get("burns", EMPTY_BURNS)
	var burn := resolve_side_burn(payload, side)
	var losing := burn.x >= 0
	var count := burn.x if losing else maxi(0, current)
	# 꺼지는 불씨 구간 [burn_to, count): 평소 득점은 맨 끝 하나, 혼란의 틈 요약은 여러 개.
	var burn_to := burn.y if losing else count
	var winner_pulse := 0.0
	if (not event.is_empty() or not burns.is_empty()) and not losing and timer >= SHAKE_START and timer < EVAPORATE_START:
		winner_pulse = sin((timer - SHAKE_START) / (EVAPORATE_START - SHAKE_START) * PI)
	if atlas != null:
		_draw_side_atlas(canvas, atlas, field, count, side, losing, timer, alpha, static_lod, size, winner_pulse, burn_to)
	else:
		_draw_side_procedural(canvas, field, count, side, losing, timer, alpha, static_lod, size, winner_pulse, burn_to)
	if current <= 0:
		# 패배 엠블럼은 마지막으로 꺼지는 불씨의 소멸이 끝난 뒤에 찍힌다.
		var emblem_delay := burn_stagger_span(count - burn_to) if losing else 0.0
		_draw_defeat_emblem(canvas, field, losing, timer - emblem_delay, alpha, static_lod)


# 피드백28 C7: 비워진 쪽의 패배 엠블럼. 이번 스크롤에 비워졌으면(losing) 소멸 연출 뒤 페이드인,
# 이미 비어 있던 쪽(이벤트 없음)은 처음부터 고정.
static func _draw_defeat_emblem(
	canvas: Object, field: Rect2, losing: bool, timer: float, alpha: float, static_lod: bool
) -> void:
	var texture := defeat_emblem_texture()
	if texture == null:
		return
	var progress := 1.0
	if losing:
		progress = clampf((timer - defeat_emblem_start()) / DEFEAT_EMBLEM_FADE, 0.0, 1.0)
		if progress <= 0.0:
			return
	var eased := _ease_out(progress)
	var size := flame_size(field, 1)
	var center := flame_center(field, 1, 0, size)
	var quad := size
	if not static_lod:
		quad *= lerpf(DEFEAT_EMBLEM_ENTRY_SCALE, 1.0, eased)
	var tint := Color(1.0, 1.0, 1.0, alpha * eased)
	Cache.draw_quad(canvas, texture, center, quad, 0.0, tint, tint)


# ---------------------------------------------------------------------------
# Painted atlas path
# ---------------------------------------------------------------------------

static func _flame_region(side: String) -> Rect2:
	return ATLAS_FLAME_PLAYER if side == "player" else ATLAS_FLAME_BOSS


static func _ember_region(side: String) -> Rect2:
	return ATLAS_EMBER_PLAYER if side == "player" else ATLAS_EMBER_BOSS


static func _ease_out(p: float) -> float:
	return 1.0 - (1.0 - p) * (1.0 - p)


static func _draw_side_atlas(
	canvas: Object, atlas: Texture2D, field: Rect2, count: int, side: String, losing: bool,
	timer: float, alpha: float, static_lod: bool, size: Vector2, winner_pulse: float, burn_to: int = -1
) -> void:
	var region := _flame_region(side)
	var white := Color(1.0, 1.0, 1.0, alpha)
	var first_burn := burn_to if burn_to >= 0 else count - 1
	for index in count:
		var center := flame_center(field, count, index, size)
		var delay := burn_delay(count, index, first_burn, losing)
		if delay >= 0.0:
			_draw_burn_out(canvas, atlas, center, size, side, timer - delay, alpha, static_lod)
			continue
		var quad := size
		if winner_pulse > 0.0:
			quad *= 1.0 + 0.06 * winner_pulse
		Cache.draw_quad(canvas, atlas, center, quad, 0.0, white, white, region)


# Flare -> ribbons tear upward -> embers and smoke -> a scorch fades on the paper.
static func _draw_burn_out(
	canvas: Object, atlas: Texture2D, center: Vector2, size: Vector2, side: String,
	timer: float, alpha: float, static_lod: bool
) -> void:
	var region := _flame_region(side)
	var halo: Color = Row.PLAYER_HALO_COLOR if side == "player" else Row.BOSS_HALO_COLOR
	var white := Color(1.0, 1.0, 1.0, alpha)
	if timer < FLARE_START:
		Cache.draw_quad(canvas, atlas, center, size, 0.0, white, white, region)
		return
	if timer < RIBBON_START:
		# Flare-up: the flame swells, shivers and whitens before it tears apart.
		var phase := (timer - FLARE_START) / (RIBBON_START - FLARE_START)
		var swell := 1.0 + 0.16 * sin(phase * PI)
		var quad := size * swell
		var body_center := center - Vector2(0.0, (quad.y - size.y) * 0.5)
		var rotation := 0.0
		if not static_lod:
			body_center.x += sin(phase * TAU * 5.0) * size.x * 0.04
			rotation = sin(phase * TAU * 4.0) * 0.05
		Cache.draw_quad(canvas, atlas, body_center, quad, rotation, white, white, region)
		if not static_lod:
			var flash := Color(1.0, 1.0, 1.0, alpha * 0.55 * sin(phase * PI))
			Cache.draw_quad(canvas, atlas, body_center, quad * 1.05, rotation, flash, flash, region)
		return
	if static_lod:
		# Reduced LOD: a plain upward fade, no particles.
		if timer < BODY_END:
			var progress := (timer - RIBBON_START) / (BODY_END - RIBBON_START)
			var faded := Color(1.0, 1.0, 1.0, alpha * (1.0 - progress))
			var quad := size * Vector2(1.0 - 0.3 * progress, 1.0 + 0.4 * progress)
			Cache.draw_quad(canvas, atlas, center - Vector2(0.0, (quad.y - size.y) * 0.5), quad, 0.0, faded, faded, region)
		return
	# Ribbons: the cell is cut into horizontal bands that lift off top-first. Bands
	# stretch past their neighbours so the tear reads as a dissolving flame, not slices.
	var band_h := size.y / float(RIBBON_COUNT)
	var top_y := center.y - size.y * 0.5
	for band in RIBBON_COUNT:
		var delay := RIBBON_STAGGER * float(band) + (0.08 if band == RIBBON_COUNT - 1 else 0.0)
		var p := clampf((timer - RIBBON_START - delay) / RIBBON_DURATION, 0.0, 1.0)
		if p >= 1.0:
			continue
		var eased := _ease_out(p)
		var rise := size.y * (RIBBON_RISE_BASE + RIBBON_RISE_EXTRA * float(RIBBON_COUNT - 1 - band) / float(RIBBON_COUNT - 1)) * eased
		var drift := size.x * 0.10 * sin(p * PI * 1.4 + float(band) * 1.3) * p
		var scale := Vector2(1.0 - 0.45 * p, 1.5 + 0.5 * p)
		var band_uv := Rect2(region.position.x, region.position.y + region.size.y * float(band) / float(RIBBON_COUNT),
			region.size.x, region.size.y / float(RIBBON_COUNT))
		var band_center := Vector2(center.x + drift, top_y + band_h * (float(band) + 0.5) - rise)
		var tint := Color(1.0, 1.0, 1.0, alpha * pow(1.0 - p, 1.15))
		var rotation := 0.08 * sin(float(band) * 2.1) * p
		Cache.draw_quad(canvas, atlas, band_center, Vector2(size.x * scale.x, band_h * scale.y), rotation, tint, tint, band_uv)
	# Embers: ten glowing motes scatter upward with a flicker.
	var ember_region := _ember_region(side)
	for index in EMBER_COUNT:
		var fi := float(index)
		var delay := 0.03 * float(index % 4)
		var life := 0.52 + 0.22 * fmod(fi * 0.37, 1.0)
		var p := clampf((timer - EMBER_START - delay) / life, 0.0, 1.0)
		if p <= 0.0 or p >= 1.0:
			continue
		var angle := fi / float(EMBER_COUNT) * TAU + 0.7
		var radius := size.x * (0.06 + 0.16 * fmod(fi * 0.618, 1.0))
		var start := center + Vector2(cos(angle) * radius, sin(angle) * radius * 0.5)
		var pos := start + Vector2(size.x * 0.17 * sin(p * TAU * 0.9 + fi),
			-size.y * EMBER_RISE * (0.6 + 0.4 * fmod(fi * 0.53, 1.0)) * _ease_out(p))
		var mote := size.x * (0.15 + 0.07 * fmod(fi * 0.29, 1.0)) * (1.0 - 0.55 * p)
		var flicker := 0.78 + 0.22 * sin(p * TAU * 3.0 + fi)
		var tint := Color(1.0, 1.0, 1.0, alpha * (1.0 - p * p) * flicker)
		Cache.draw_quad(canvas, atlas, pos, Vector2.ONE * mote, 0.0, tint, tint, ember_region)
	# Smoke: four ash-grey puffs rise, spread and thin out.
	for index in SMOKE_COUNT:
		var fi := float(index)
		var p := clampf((timer - SMOKE_START - 0.05 * fi) / (SMOKE_V2_END - SMOKE_START - 0.05 * fi), 0.0, 1.0)
		if p <= 0.0 or p >= 1.0:
			continue
		var pos := center + Vector2(size.x * 0.18 * sin(p * PI + fi * 1.7), -size.y * (0.06 + SMOKE_RISE * _ease_out(p)))
		var puff := size.x * (0.34 + 0.40 * p)
		var rotation := (fi - 1.5) * 0.3 + p * 0.5 * (1.0 if index % 2 == 0 else -1.0)
		var smoke := SMOKE_ASH.lerp(halo, 0.12)
		smoke.a = alpha * 0.50 * pow(sin(p * PI), 0.7) * (1.0 - 0.12 * fi)
		Cache.draw_quad(canvas, atlas, pos, Vector2(puff, puff * 0.9), rotation, smoke, smoke, ATLAS_SMOKE)
	# Scorch: a faint dark smudge lingers on the paper where the foot stood, then fades.
	if timer >= SCORCH_START and timer < SCORCH_END:
		var foot := center + Vector2(0.0, size.y * (0.5 - ATLAS_BASE_V) - size.y * 0.02)
		var fade_in := clampf((timer - SCORCH_START) / 0.12, 0.0, 1.0)
		var fade_out := 1.0 - clampf((timer - 1.15) / (SCORCH_END - 1.15), 0.0, 1.0)
		var scorch := Color(1.0, 1.0, 1.0, alpha * 0.34 * fade_in * fade_out * fade_out)
		Cache.draw_quad(canvas, atlas, foot, Vector2(size.x * 0.62, size.y * 0.22), 0.0, scorch, scorch, ATLAS_SCORCH)


# ---------------------------------------------------------------------------
# Procedural fallback (rev2 three-quad flame); byte-preserved behaviour.
# ---------------------------------------------------------------------------

static func _draw_side_procedural(
	canvas: Object, field: Rect2, count: int, side: String, losing: bool,
	timer_base: float, alpha: float, static_lod: bool, size: Vector2, winner_pulse: float, burn_to: int = -1
) -> void:
	var core: Color = Row.PLAYER_CORE_COLOR if side == "player" else Row.BOSS_CORE_COLOR
	var halo: Color = Row.PLAYER_HALO_COLOR if side == "player" else Row.BOSS_HALO_COLOR
	var first_burn := burn_to if burn_to >= 0 else count - 1
	for index in count:
		var center := flame_center(field, count, index, size)
		var delay := burn_delay(count, index, first_burn, losing)
		var last := delay >= 0.0
		# 꺼지지 않는 불씨는 지연 없이 같은 시계.
		var timer := timer_base - maxf(0.0, delay)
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
