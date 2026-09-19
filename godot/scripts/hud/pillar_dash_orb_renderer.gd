extends RefCounted

const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const BODY_FIELDS := ["center", "radius", "scale", "drawer", "atlas_texture", "atlas_column", "atlas_row", "tokens", "max_tokens", "static_lod"]
const GLASS_FIELDS := ["center", "radius", "scale", "drawer", "atlas", "frame_texture", "frame_spin_angle", "rim", "static_lod", "bell_texture", "glass_cache", "painted_orb", "bell_wobble"]
const COUNT_FIELDS := ["center", "radius", "scale", "drawer", "tokens", "max_tokens", "show_count", "static_lod", "font"]
const BLOCKED_FIELDS := ["center", "radius", "scale", "drawer", "atlas", "frame_texture", "blocked_alpha"]

const PillarDashOrbBodyRenderer := preload("res://scripts/hud/pillar_dash_orb_body_renderer.gd")
const PillarDashTokenRenderer := preload("res://scripts/hud/pillar_dash_token_renderer.gd")

const IDLE_RING_SEGMENTS := 14
const BOOST_RING_ARC_COUNT := 3
const BOOST_RING_ARC_COUNT_LOD := 2
const BOOST_RING_ARC_POINTS := 6
const BOOST_RING_ARC_POINTS_LOD := 4
const RECOVERY_INNER_LAYER_COUNT := 3
const RECOVERY_INNER_LAYER_COUNT_LOD := 1
const RECOVERY_SPARK_COUNT := 4
const RECOVERY_SPARK_COUNT_LOD := 2
const RECOVERY_SPARK_SEGMENTS := 3
const RECOVERY_SPARK_SEGMENTS_LOD := 2
const RECOVERY_PULL_RING_POINTS := 24
const RECOVERY_PULL_RING_POINTS_LOD := 14
const RECOVERY_CHAIN_ARC_COUNT := 3
const RECOVERY_CHAIN_ARC_COUNT_LOD := 1
const RECOVERY_CHAIN_ARC_POINTS := 9
const RECOVERY_CHAIN_ARC_POINTS_LOD := 6
const RECOVERY_SEAL_OUTER_POINTS := 20
const RECOVERY_SEAL_OUTER_POINTS_LOD := 12
const RECOVERY_SEAL_INNER_POINTS := 14
const RECOVERY_SEAL_INNER_POINTS_LOD := 10
const TEXTURED_FRAME_CONTENT_RADIUS_RATIO := 1.15
const TOKEN_INNER_RADIUS_RATIO := 50.0 / 55.0
# FB23-E1: the socket guard for the non-atlas paths. The accepted
# dash_token_frame_imagegen_v3 socket opens at a measured 63.50px draw radius
# for orb_radius 55 (720-ray alpha scan, min over rays); content_radius is
# 63.25px there, so half a pixel of guard keeps the fill inside the socket
# without reintroducing the old 5px ring of bare background.
const SOCKET_GUARD_BASE_PX := 0.5
# 피드백29-1: 토큰 충전 완료 플래시 동안 장식 방울이 고리를 축으로 감쇠 진자처럼 흔들린다.
# 피드백29-1 보강(2026-09-19): 0.26rad/4Hz/감쇠 3.2 는 플래시(0.55초) 안에서 죽어 눈에 안 들어왔다(실효 최대 약 11°) → 진폭
# 0.5rad, 3.2Hz, 감쇠 1.2(실효 최대 약 0.42rad = 24°, 플래시가 끝나는 0.55초에도 약 6°) 로 키우고 시계를 플래시와 분리
# (bell_wobble_timer, 1.0초). 플래시가 꺼진 뒤 0.45초 더 흔들리다 1.0초에 정적 방울로 이음새 없이 멎는다.
const BELL_WOBBLE_AMPLITUDE_RAD := 0.5
const BELL_WOBBLE_FREQUENCY_HZ := 3.2
const BELL_WOBBLE_DAMPING := 1.2

var body_renderer: Object = PillarDashOrbBodyRenderer.new()
var token_renderer: Object = PillarDashTokenRenderer.new()


func prewarm_caches(orb_radius: float, context: Dictionary = {}) -> void:
	var radius: float = max(16.0, orb_radius)
	var state_atlas_active := bool(body_renderer.get_state_atlas_selection(1, 1, context).get("uses_atlas", false))
	var content_radius: float = get_orb_content_radius(
		radius,
		context.get("frame_texture", null),
		state_atlas_active
	)
	# Content layers use the measured atlas window, while the reachable compact
	# fallback frame keeps the unchanged layout radius/cache key.
	body_renderer.prewarm_caches(content_radius, context, radius)
	token_renderer.prewarm_caches(
		get_orb_token_window_radius(radius, context.get("frame_texture", null), state_atlas_active),
		context
	)


func draw(canvas: CanvasItem, center: Vector2, orb_radius: float, t: float, scale_factor: float, context: Dictionary) -> void:
	if not RetainedHud.is_active(canvas):
		_draw_part(canvas, center, orb_radius, t, scale_factor, context, -1)
		return
	var base_slot := 70 if str(context.get("orb_liquid_slot_key", "")) == "boss_dash" else 60
	var max_tokens := maxi(1, int(context.get("max_tokens", 1)))
	var tokens := clampi(int(context.get("tokens", 0)), 0, max_tokens)
	var selection: Dictionary = body_renderer.get_state_atlas_selection(tokens, max_tokens, context)
	var atlas := bool(selection.get("uses_atlas", false))
	var drawer: Object = context.get("pillar_drawer", null)
	var frame_texture: Variant = context.get("frame_texture", null)
	var rim := _get_color(context, "glass_rim_color", Color(1.0, 0.56, 0.50, 1.0))
	var glass_key: Array = drawer.get_retained_glass_key(get_orb_content_radius(maxf(16.0, orb_radius), frame_texture, atlas), rim) if drawer != null and drawer.has_method("get_retained_glass_key") else []
	var geometry := [center, orb_radius, scale_factor, drawer]
	var host := RetainedHud.find_host(canvas)
	var snapshot := context.duplicate(true)
	for part in range(7):
		if part == 5 and not (bool(context.get("show_half_label", true)) and tokens <= 0 and float(context.get("dash_available_timer", 0.0)) <= 0.0 and not bool(context.get("dash_active", false))):
			continue
		if part == 6 and get_dash_block_tint_alpha(context) <= 0.0:
			continue
		var key: Array = []
		var fields: Array = []
		match part:
			0:
				key = geometry + [selection.get("texture", null), selection.get("column", -1), selection.get("row", -1), tokens, max_tokens, context.get("pillar_hud_static_lod", false)]
				fields = BODY_FIELDS
			2:
				key = geometry + [atlas, frame_texture, 0.0 if atlas else context.get("frame_spin_angle", 0.0), rim, context.get("pillar_hud_static_lod", false), context.get("bell_cell_texture", null), glass_key, context.get("painted_orb", false), is_bell_wobbling(context)]
				fields = GLASS_FIELDS
			4:
				key = geometry + [tokens, max_tokens, context.get("show_count_text", true), context.get("pillar_hud_static_lod", false), ThemeDB.fallback_font]
				fields = COUNT_FIELDS
			6:
				key = geometry + [atlas, frame_texture, get_dash_block_tint_alpha(context)]
				fields = BLOCKED_FIELDS
		var continuous := part == 1 or part == 3 or part == 5 or (part == 0 and not atlas)
		if not continuous and host.layers[base_slot + part].reuse(key, fields):
			continue
		host.layers[base_slot + part].submit_owned(Callable(self, "_draw_part"), [center, orb_radius, t, scale_factor, snapshot, part], key, continuous)


func _draw_part(canvas: CanvasItem, center: Vector2, orb_radius: float, t: float, scale_factor: float, context: Dictionary, part: int) -> void:
	if canvas == null:
		return

	var pillar_drawer = context.get("pillar_drawer", null)
	if pillar_drawer == null:
		return

	var radius: float = max(16.0, orb_radius)
	var frame_width_base: float = float(context.get("frame_width_base", 7.0))
	var frame_width: float = max(4.0, frame_width_base * scale_factor)
	var lod_active: bool = _is_hud_lod_active(context)
	var static_hud_lod := bool(context.get("pillar_hud_static_lod", false))
	var max_tokens: int = max(1, int(context.get("max_tokens", 1)))
	var available_tokens: int = clamp(int(context.get("tokens", 0)), 0, max_tokens)
	var recharge_frames: float = max(0.001, float(context.get("recharge_frames", 1.0)))
	var charge_progress: float = 0.0
	if context.has("charge_progress"):
		charge_progress = clamp(float(context.get("charge_progress", 0.0)), 0.0, 1.0)
	elif float(context.get("charge_timer", 0.0)) > 0.0 and available_tokens < max_tokens:
		charge_progress = clamp(1.0 - (float(context.get("charge_timer", 0.0)) / recharge_frames), 0.0, 1.0)

	var flash_duration: float = max(0.001, float(context.get("flash_duration", 1.0)))
	var flash_timer: float = max(0.0, float(context.get("flash_timer", 0.0)))
	var frame_texture = context.get("frame_texture", null)
	var atlas_selection: Dictionary = body_renderer.get_state_atlas_selection(
		available_tokens,
		max_tokens,
		context
	)
	var state_atlas_available := bool(atlas_selection.get("uses_atlas", false))
	var content_radius: float = get_orb_content_radius(radius, frame_texture, state_atlas_available)
	var state_atlas_drawn := state_atlas_available
	if part in [-1, 0]:
		state_atlas_drawn = bool(body_renderer.draw(
			canvas,
			pillar_drawer,
			center,
			radius,
			frame_width,
			t,
			available_tokens,
			max_tokens,
			flash_timer,
			flash_duration,
			frame_texture,
			context,
			content_radius
		))

	# FB23-E1: the liquid / sector window used to be
	# `content_radius * TOKEN_INNER_RADIUS_RATIO`, which stacked the atlas guard
	# inset (70 -> 65px source) on top of the legacy 50/55 dial ratio and left a
	# measured 24% radial gap between the fill and the rim in the live capture.
	# The window is now one measured socket constant. The decorative bell keeps
	# the legacy inner radius so its accepted size and anchor do not move.
	var token_window_radius: float = get_orb_token_window_radius(radius, frame_texture, state_atlas_available)
	var inner_radius: float = content_radius * TOKEN_INNER_RADIUS_RATIO
	var start_angle_offset: float = -PI * 0.5
	var sector_angle: float = TAU / float(max_tokens)

	if part in [-1, 1]:
		if should_draw_token_layers(context, state_atlas_drawn):
			token_renderer.draw_tokens(
				canvas,
				pillar_drawer,
				center,
				token_window_radius,
				max_tokens,
				available_tokens,
				charge_progress,
				t,
				scale_factor,
				float(context.get("dash_divider_anim_progress", 1.0)),
				start_angle_offset,
				sector_angle,
				context
			)

	if part in [-1, 2]:
		if should_draw_legacy_frame(frame_texture, state_atlas_drawn):
			var texture: Texture2D = frame_texture
			var spin_angle: float = _get_frame_spin_angle(context)
			pillar_drawer.draw_rotating_orb_frame_texture(canvas, texture, center, radius, spin_angle)

		var glass_rim_color: Color = _get_color(context, "glass_rim_color", Color(1.0, 0.56, 0.50, 1.0))
		if not bool(context.get("painted_orb", false)):
			if static_hud_lod and pillar_drawer.has_method("draw_pillar_orb_glass_lod"):
				pillar_drawer.draw_pillar_orb_glass_lod(canvas, center, content_radius, glass_rim_color)
			else:
				pillar_drawer.draw_pillar_orb_glass(canvas, center, content_radius, glass_rim_color)
		if not is_bell_wobbling(context):
			token_renderer.draw_decorative_bell_overlay(
				canvas,
				center,
				inner_radius,
				context,
				content_radius if state_atlas_drawn else -1.0
			)
	if part in [-1, 3]:
		# The rainbow ring + sector + half-ready overlays migrated to the GPU shader
		# host. When the host is wired into the context
		# we hand it the current state and skip the legacy CPU draws. The CPU paths
		# stay as a runtime fallback if the host is absent (e.g. during early boot
		# frames before deferred add_child lands, or in headless tests).
		var boost_fx_host: Object = context.get("boost_fx_host", null) as Object
		var fx_host_owns_boost := _sync_boost_fx_host(boost_fx_host, center, radius, t, scale_factor, context)
		if not fx_host_owns_boost and _has_boost_charging_visual(context) and not static_hud_lod:
			_draw_boost_charging_rainbow_ring(canvas, center, radius, t, scale_factor, lod_active)

		if flash_timer > 0.0 and not static_hud_lod:
			token_renderer.draw_flash(canvas, center, radius, flash_timer / flash_duration, scale_factor, context)
		if is_bell_wobbling(context):
			# 피드백29-1: 흔들리는 동안의 방울은 연속 파트에서 그린다(정적 유리 파트는 그 동안 방울을 비운다).
			token_renderer.draw_decorative_bell_overlay(
				canvas,
				center,
				inner_radius,
				context,
				content_radius if state_atlas_drawn else -1.0,
				get_bell_wobble_angle(_bell_wobble_timer(context), _bell_wobble_duration(context))
			)

		var ring_phase: float = fmod(t * 0.9, 1.0)
		var ring_r: float = radius * (0.5 + ring_phase * 0.5)
		var ring_alpha: float = 0.0 if static_hud_lod else 0.10 * (1.0 - ring_phase)
		if ring_alpha > 0.01:
			var ring_color: Color = _get_color(context, "idle_ring_color", Color(1.0, 0.50, 0.40, 1.0))
			var idle_ring_segments: int = 14 if _is_hud_lod_active(context) else IDLE_RING_SEGMENTS
			canvas.draw_arc(center, ring_r, 0.0, TAU, idle_ring_segments, Color(ring_color.r, ring_color.g, ring_color.b, ring_alpha), 1.5)

	if part in [-1, 4]:
		if bool(context.get("show_count_text", true)):
			var count_text := "%d/%d" % [available_tokens, max_tokens]
			var count_font_size: int = int(round(16.0 * scale_factor))
			if static_hud_lod and pillar_drawer.has_method("draw_pillar_text_centered_lod"):
				pillar_drawer.draw_pillar_text_centered_lod(canvas, center, count_text, count_font_size, Color.WHITE)
			else:
				pillar_drawer.draw_pillar_text_centered(canvas, center, count_text, count_font_size, Color.WHITE)
	if part in [-1, 5]:
		if bool(context.get("show_half_label", true)) and available_tokens <= 0 and float(context.get("dash_available_timer", 0.0)) <= 0.0 and not bool(context.get("dash_active", false)):
			var half_alpha: float = 0.50 + 0.30 * sin(t * 8.0)
			pillar_drawer.draw_pillar_text_centered(canvas, center + Vector2(0.0, radius + 20.0 * scale_factor), "HALF", int(round(10.0 * scale_factor)), Color(0.72, 0.76, 1.0, half_alpha))
	if part in [-1, 6]:
		var dash_block_tint_alpha := get_dash_block_tint_alpha(context)
		if dash_block_tint_alpha > 0.0:
			_draw_dash_blocked_tint(canvas, center, content_radius, scale_factor, dash_block_tint_alpha)


# 피드백29-1: 충전 완료 뒤 방울 흔들림 시계가 살아 있는 동안(정적 LOD 제외) 방울이 흔들린다.
# 시계 키(bell_wobble_timer)가 없는 문맥(보스 구슬 등)은 예전처럼 플래시 시계를 따른다.
func is_bell_wobbling(context: Dictionary) -> bool:
	return _bell_wobble_timer(context) > 0.0 and not bool(context.get("pillar_hud_static_lod", false))


func _bell_wobble_timer(context: Dictionary) -> float:
	if context.has("bell_wobble_timer"):
		return float(context.get("bell_wobble_timer", 0.0))
	return float(context.get("flash_timer", 0.0))


func _bell_wobble_duration(context: Dictionary) -> float:
	if context.has("bell_wobble_timer"):
		return maxf(0.001, float(context.get("bell_wobble_duration", 1.0)))
	return maxf(0.001, float(context.get("flash_duration", 0.55)))


# 감쇠 진자: 플래시 시작에서 0 으로 출발해 흔들리다 플래시 끝에서 다시 0 (정적 방울로 이음새 없이 복귀).
func get_bell_wobble_angle(flash_timer: float, flash_duration: float) -> float:
	var duration: float = maxf(0.001, flash_duration)
	var remaining: float = clampf(flash_timer, 0.0, duration)
	if remaining <= 0.0:
		return 0.0
	var elapsed: float = duration - remaining
	return BELL_WOBBLE_AMPLITUDE_RAD * sin(elapsed * TAU * BELL_WOBBLE_FREQUENCY_HZ) * exp(-BELL_WOBBLE_DAMPING * elapsed) * (remaining / duration)


func get_dash_block_tint_alpha(context: Dictionary) -> float:
	if bool(context.get("dash_blocked", false)):
		var selection: Dictionary = body_renderer.get_state_atlas_selection(
			int(context.get("tokens", 0)),
			int(context.get("max_tokens", 1)),
			context
		)
		if bool(selection.get("uses_atlas", false)):
			return 0.0
	return 0.64 if bool(context.get("dash_blocked", false)) else 0.0


func _draw_dash_blocked_tint(canvas: CanvasItem, center: Vector2, content_radius: float, scale_factor: float, tint_alpha: float) -> void:
	canvas.draw_circle(center, content_radius + 3.0 * scale_factor, Color(0.015, 0.022, 0.04, tint_alpha))
	canvas.draw_arc(center, content_radius, 0.0, TAU, 28, Color(0.34, 0.42, 0.54, 0.70), maxf(1.0, 1.5 * scale_factor))


func get_orb_content_radius(orb_radius: float, frame_texture, state_atlas_active: bool = false) -> float:
	var radius: float = max(16.0, orb_radius)
	if state_atlas_active:
		return radius * PillarDashOrbBodyRenderer.STATE_ATLAS_INNER_WINDOW_RATIO
	if frame_texture is Texture2D:
		return radius * TEXTURED_FRAME_CONTENT_RADIUS_RATIO
	return radius


# The radius the token liquid / charge sectors / dividers fill, in draw pixels.
# Production draw and prewarm both read this, so the seal can assert the live
# value instead of recomputing the old expression (GRT-031: a seal that
# recomputes what it is meant to guard goes green on a half landing).
func get_orb_token_window_radius(orb_radius: float, frame_texture, state_atlas_active: bool = false) -> float:
	var radius: float = max(16.0, orb_radius)
	if state_atlas_active:
		return radius * PillarDashOrbBodyRenderer.STATE_ATLAS_LIQUID_WINDOW_RATIO
	var content_radius: float = get_orb_content_radius(radius, frame_texture, false)
	var guard: float = SOCKET_GUARD_BASE_PX * (radius / PillarDashOrbBodyRenderer.ORB_RADIUS_BASE)
	return maxf(2.0, content_radius - guard)


func should_draw_token_layers(context: Dictionary, state_atlas_drawn: bool) -> bool:
	return not (state_atlas_drawn and bool(context.get("dash_blocked", false)))


func should_draw_legacy_frame(frame_texture, state_atlas_drawn: bool) -> bool:
	return frame_texture is Texture2D and not state_atlas_drawn


func _is_dash_recovering(context: Dictionary) -> bool:
	return bool(context.get("dash_recovering", false)) or float(context.get("dash_stun_timer", 0.0)) > 0.0


func _has_boost_charging_visual(context: Dictionary) -> bool:
	return (
		bool(context.get("boost_charging_pending_dash_refund", false))
		or bool(context.get("boost_charging_active", false))
		or int(context.get("boost_charging_token_index", -1)) >= 0
	)


func _get_color(context: Dictionary, key: String, fallback: Color) -> Color:
	var value: Variant = context.get(key, fallback)
	if value is Color:
		return value
	return fallback


func _is_hud_lod_active(context: Dictionary) -> bool:
	return float(context.get("hud_lod_scale", 1.0)) < 0.85


func _get_frame_spin_angle(context: Dictionary) -> float:
	# Static HUD LOD keeps costly ornamentals off, while preserving the cheap
	# event-triggered frame texture rotation for dash-token feedback.
	return float(context.get("frame_spin_angle", 0.0))


# Push the orb's boost / half-ready state into the shader FX host. Returns true
# if the host is valid and consumed the state (so the CPU rainbow ring path can
# be skipped). The slot ordering is driven by the call order from
# stage1_pillar_ui_renderer (player dash, then boss dash).
func _sync_boost_fx_host(
	boost_fx_host: Object,
	center: Vector2,
	radius: float,
	t: float,
	scale_factor: float,
	context: Dictionary
) -> bool:
	if boost_fx_host == null or not is_instance_valid(boost_fx_host):
		return false
	if not boost_fx_host.has_method("sync_slot"):
		return false
	var static_hud_lod := bool(context.get("pillar_hud_static_lod", false))
	if static_hud_lod or bool(context.get("dash_blocked", false)):
		# Static LOD path keeps the orb visible but suppresses heavy overlays.
		boost_fx_host.sync_slot(center, radius, scale_factor, {
			"elapsed": t,
			"sector_intensity": 0.0,
			"rainbow_intensity": 0.0,
			"half_ready_intensity": 0.0,
		})
		return true
	var max_tokens: int = max(1, int(context.get("max_tokens", 1)))
	var available_tokens: int = clamp(int(context.get("tokens", 0)), 0, max_tokens)
	var recharge_frames: float = max(0.001, float(context.get("recharge_frames", 1.0)))
	var charge_progress: float = 0.0
	if context.has("charge_progress"):
		charge_progress = clamp(float(context.get("charge_progress", 0.0)), 0.0, 1.0)
	elif float(context.get("charge_timer", 0.0)) > 0.0 and available_tokens < max_tokens:
		charge_progress = clamp(1.0 - (float(context.get("charge_timer", 0.0)) / recharge_frames), 0.0, 1.0)
	var has_boost: bool = _has_boost_charging_visual(context)
	var sector_intensity := 0.0
	var sector_start := 0.0
	var sector_end := TAU
	var sector_progress := 0.0
	if has_boost and charge_progress > 0.0 and available_tokens < max_tokens:
		sector_intensity = 1.0
		sector_progress = charge_progress
		if max_tokens == 1:
			sector_start = 0.0
			sector_end = TAU
		else:
			var slot_angle: float = TAU / float(max_tokens)
			sector_start = -PI * 0.5 + slot_angle * float(available_tokens)
			sector_end = sector_start + slot_angle
	var rainbow_intensity := 0.0
	var rainbow_rotation := 0.0
	if has_boost:
		rainbow_intensity = 1.0
		rainbow_rotation = t * 2.4
	# The retired recovery plasma/line effect must remain off. Recovery is
	# already communicated by token depletion and recharge progress; driving the
	# old shader branch here reintroduced moving bars inside the dash orb.
	var plasma_ball_intensity := 0.0
	# Half-ready blink mirrors the existing "HALF" label gating: empty tokens,
	# no half-dash already running, no active dash, and the renderer expects the
	# HALF label to be on.
	var half_ready_intensity := 0.0
	if (
		bool(context.get("show_half_label", true))
		and available_tokens <= 0
		and float(context.get("dash_available_timer", 0.0)) <= 0.0
		and not bool(context.get("dash_active", false))
		and not _is_dash_recovering(context)
	):
		half_ready_intensity = 1.0
	var base_token_color: Color = _get_color(context, "token_full_color", Color(0.78, 0.16, 0.20, 1.0))
	var plasma_core_color: Color = _get_color(context, "plasma_core_color", Color(1.0, 0.86, 1.0, 1.0))
	var plasma_tendril_color: Color = _get_color(context, "plasma_tendril_color", Color(0.96, 0.40, 1.0, 1.0))
	var plasma_tendril_count: int = clamp(int(context.get("plasma_tendril_count", 5)), 2, 8)
	boost_fx_host.sync_slot(center, radius, scale_factor, {
		"elapsed": t,
		"sector_intensity": sector_intensity,
		"sector_progress": sector_progress,
		"sector_start_angle": sector_start,
		"sector_end_angle": sector_end,
		"rainbow_intensity": rainbow_intensity,
		"rainbow_rotation": rainbow_rotation,
		"half_ready_intensity": half_ready_intensity,
		"plasma_ball_intensity": plasma_ball_intensity,
		"plasma_core_color": plasma_core_color,
		"plasma_tendril_color": plasma_tendril_color,
		"plasma_tendril_count": plasma_tendril_count,
		"base_token_color": base_token_color,
	})
	return true


func _draw_boost_charging_rainbow_ring(canvas: CanvasItem, center: Vector2, radius: float, t: float, scale_factor: float, lod_active: bool) -> void:
	var rotation: float = t * 2.4
	var ring_radius: float = radius + max(2.0, 2.0 * scale_factor)
	var arc_count: int = BOOST_RING_ARC_COUNT_LOD if lod_active else BOOST_RING_ARC_COUNT
	var arc_points: int = BOOST_RING_ARC_POINTS_LOD if lod_active else BOOST_RING_ARC_POINTS
	for i in range(arc_count):
		var start_angle: float = rotation + TAU * float(i) / float(arc_count)
		var end_angle: float = start_angle + TAU / 8.0
		var arc_color: Color = _rainbow_color(t * 0.45 + float(i) / 6.0, 0.58)
		canvas.draw_arc(center, ring_radius, start_angle, end_angle, arc_points, arc_color, max(1.5, 2.8 * scale_factor), true)
	var glow_layers: int = 1 if lod_active else 2
	for layer in range(glow_layers):
		var glow_radius: float = radius + 10.0 * scale_factor + float(layer) * 5.0 * scale_factor
		var glow_color: Color = _rainbow_color(t * 0.35 + float(layer) * 0.22, 0.10 - float(layer) * 0.03)
		canvas.draw_circle(center, glow_radius, glow_color)


func _rainbow_color(phase: float, alpha: float = 1.0) -> Color:
	var h: float = fmod(phase, 1.0)
	if h < 0.0:
		h += 1.0
	var scaled: float = h * 6.0
	var c: float = 1.0
	var x: float = c * (1.0 - abs(fmod(scaled, 2.0) - 1.0))
	var rgb := Color(c, x, 0.0, alpha)
	if scaled < 1.0:
		rgb = Color(c, x, 0.0, alpha)
	elif scaled < 2.0:
		rgb = Color(x, c, 0.0, alpha)
	elif scaled < 3.0:
		rgb = Color(0.0, c, x, alpha)
	elif scaled < 4.0:
		rgb = Color(0.0, x, c, alpha)
	elif scaled < 5.0:
		rgb = Color(x, 0.0, c, alpha)
	else:
		rgb = Color(c, 0.0, x, alpha)
	return Color(
		clamp(rgb.r * 0.84 + 0.16, 0.0, 1.0),
		clamp(rgb.g * 0.84 + 0.16, 0.0, 1.0),
		clamp(rgb.b * 0.84 + 0.16, 0.0, 1.0),
		alpha
	)


func _draw_recovery_lock_effect(canvas: CanvasItem, center: Vector2, radius: float, scale_factor: float, lod_active: bool) -> void:
	var now_msec: float = float(Time.get_ticks_msec())
	var stun_pulse: float = 0.5 + 0.5 * sin(now_msec * 0.012)
	var stun_pulse_fast: float = 0.5 + 0.5 * sin(now_msec * 0.025)

	var inner_layers: int = RECOVERY_INNER_LAYER_COUNT_LOD if lod_active else RECOVERY_INNER_LAYER_COUNT
	for i in range(inner_layers):
		var inner_alpha: float = ((40.0 + 30.0 * stun_pulse) * (1.0 - float(i) * 0.15)) / 255.0
		var inner_radius: float = radius - 5.0 * scale_factor - float(i) * 6.0 * scale_factor
		if inner_radius > 0.0:
			canvas.draw_circle(center, inner_radius, Color(60.0 / 255.0, 20.0 / 255.0, 40.0 / 255.0, inner_alpha))

	_draw_recovery_sparks(canvas, center, radius, scale_factor, now_msec, stun_pulse_fast, lod_active)
	_draw_recovery_pull_ring(canvas, center, radius, scale_factor, now_msec, lod_active)
	_draw_recovery_chain_arcs(canvas, center, radius, scale_factor, now_msec, lod_active)
	_draw_recovery_seal(canvas, center, radius, scale_factor, stun_pulse, lod_active)


func _draw_recovery_sparks(
	canvas: CanvasItem,
	center: Vector2,
	radius: float,
	scale_factor: float,
	now_msec: float,
	stun_pulse_fast: float,
	lod_active: bool
) -> void:
	var spark_count: int = RECOVERY_SPARK_COUNT_LOD if lod_active else RECOVERY_SPARK_COUNT
	var spark_segments: int = RECOVERY_SPARK_SEGMENTS_LOD if lod_active else RECOVERY_SPARK_SEGMENTS
	for i in range(spark_count):
		var spark_angle: float = fmod(now_msec * 0.4 + float(i) * 60.0, 360.0)
		var spark_rad: float = deg_to_rad(spark_angle)
		var spark_points := PackedVector2Array([center])
		var spark_length: float = max(1.0, radius - 10.0 * scale_factor)
		for segment_index in range(spark_segments):
			var progress: float = float(segment_index + 1) / float(spark_segments)
			var offset_angle: float = spark_rad + deg_to_rad(90.0) * (1.0 if segment_index % 2 == 0 else -1.0)
			var offset_dist: float = 8.0 * scale_factor * (1.0 - progress) * stun_pulse_fast
			var point := center + Vector2(cos(spark_rad), sin(spark_rad)) * spark_length * progress
			point += Vector2(cos(offset_angle), sin(offset_angle)) * offset_dist
			spark_points.append(point)
		var spark_alpha: float = (120.0 + 80.0 * stun_pulse_fast) / 255.0
		canvas.draw_polyline(spark_points, Color(1.0, 150.0 / 255.0, 200.0 / 255.0, spark_alpha * 0.5), max(1.0, 4.0 * scale_factor), true)
		canvas.draw_polyline(spark_points, Color(1.0, 220.0 / 255.0, 1.0, spark_alpha), max(1.0, 2.0 * scale_factor), true)


func _draw_recovery_pull_ring(canvas: CanvasItem, center: Vector2, radius: float, scale_factor: float, now_msec: float, lod_active: bool) -> void:
	var ring_phase: float = fmod(now_msec, 1500.0) / 1500.0
	var ring_radius: float = radius * (1.3 - ring_phase * 0.4)
	var ring_alpha: float = (150.0 * (1.0 - ring_phase * 0.7)) / 255.0
	if ring_alpha > 0.0:
		var point_count: int = RECOVERY_PULL_RING_POINTS_LOD if lod_active else RECOVERY_PULL_RING_POINTS
		canvas.draw_arc(center, ring_radius, 0.0, TAU, point_count, Color(200.0 / 255.0, 80.0 / 255.0, 120.0 / 255.0, ring_alpha), max(1.0, 2.0 * scale_factor), true)


func _draw_recovery_chain_arcs(canvas: CanvasItem, center: Vector2, radius: float, scale_factor: float, now_msec: float, lod_active: bool) -> void:
	var chain_angle: float = fmod(now_msec * 0.15, 360.0)
	var arc_count: int = RECOVERY_CHAIN_ARC_COUNT_LOD if lod_active else RECOVERY_CHAIN_ARC_COUNT
	var arc_points: int = RECOVERY_CHAIN_ARC_POINTS_LOD if lod_active else RECOVERY_CHAIN_ARC_POINTS
	for j in range(2):
		var offset: float = float(j) * 180.0
		var alpha_mod: float = 1.0 if j == 0 else 0.7
		for i in range(arc_count):
			var start_deg: float = chain_angle + offset + float(i) * (360.0 / float(arc_count))
			var end_deg: float = start_deg + 60.0
			canvas.draw_arc(
				center,
				radius,
				deg_to_rad(start_deg),
				deg_to_rad(end_deg),
				arc_points,
				Color(180.0 / 255.0, 60.0 / 255.0, 100.0 / 255.0, (80.0 * alpha_mod) / 255.0),
				max(1.0, 5.0 * scale_factor),
				true
			)
			canvas.draw_arc(
				center,
				radius,
				deg_to_rad(start_deg),
				deg_to_rad(end_deg),
				arc_points,
				Color(1.0, 180.0 / 255.0, 200.0 / 255.0, (180.0 * alpha_mod) / 255.0),
				max(1.0, 2.0 * scale_factor),
				true
			)


func _draw_recovery_seal(canvas: CanvasItem, center: Vector2, radius: float, scale_factor: float, stun_pulse: float, lod_active: bool) -> void:
	var seal_alpha: float = (180.0 + 75.0 * stun_pulse) / 255.0
	var seal_radius: float = radius * 0.35
	var outer_points: int = RECOVERY_SEAL_OUTER_POINTS_LOD if lod_active else RECOVERY_SEAL_OUTER_POINTS
	var inner_points: int = RECOVERY_SEAL_INNER_POINTS_LOD if lod_active else RECOVERY_SEAL_INNER_POINTS
	canvas.draw_arc(center, seal_radius, 0.0, TAU, outer_points, Color(200.0 / 255.0, 100.0 / 255.0, 130.0 / 255.0, seal_alpha), max(1.0, 3.0 * scale_factor), true)
	canvas.draw_arc(center, seal_radius * 0.5, 0.0, TAU, inner_points, Color(1.0, 180.0 / 255.0, 200.0 / 255.0, seal_alpha), max(1.0, 2.0 * scale_factor), true)
	canvas.draw_circle(center, max(1.0, 3.0 * scale_factor), Color(1.0, 220.0 / 255.0, 230.0 / 255.0, seal_alpha))
